import Foundation
import GotMindModel

/// Generates Zen sounds as raw samples: soundscapes, a singing bowl and breathing cues.
///
/// Everything is synthesized from noise and sine waves, so there are no recordings to license
/// or download. Soundscapes are rendered once as seamless loops and then replayed.
nonisolated enum ZenSynth {
    static let sampleRate: Double = 44_100
    /// Long enough that the loop isn't obvious.
    static let loopSeconds: Double = 24

    // MARK: - Soundscapes

    static func render(_ soundscape: Soundscape) -> [Float] {
        let count = Int(loopSeconds * sampleRate)
        let fade = Int(1.5 * sampleRate)
        var noise = Noise(seed: soundscape.rawValue.unicodeScalars.reduce(UInt64(0x9E37_79B9)) { $0 &* 31 &+ UInt64($1.value) })
        var samples = [Float](repeating: 0, count: count + fade)

        switch soundscape {
        case .ocean: ocean(&samples, &noise)
        case .rain: rain(&samples, &noise, dropsPerSecond: 45, level: 1)
        case .rainfall: rain(&samples, &noise, dropsPerSecond: 12, level: 0.55)
        case .forest: forest(&samples, &noise)
        case .stream: stream(&samples, &noise)
        case .night: night(&samples, &noise)
        }

        // Crossfade the tail into the head so the loop has no seam.
        for i in 0..<fade {
            let t = Float(i) / Float(fade)
            samples[i] = samples[i] * t + samples[count + i] * (1 - t)
        }
        samples.removeLast(fade)
        normalize(&samples, peak: 0.6)
        return samples
    }

    /// Low rumble that swells and breaks every eight seconds, brighter at each crest.
    private static func ocean(_ out: inout [Float], _ noise: inout Noise) {
        var low: Float = 0, brown: Float = 0
        for i in out.indices {
            let t = Double(i) / sampleRate
            let phase = sin(.pi * t / 8)
            let swell = Float(0.12 + 0.88 * pow(phase * phase, 1.6))
            brown = (brown + noise.next() * 0.02) * 0.998
            let cutoff: Float = 0.01 + 0.08 * swell
            low += cutoff * (noise.next() - low)
            out[i] = (low * 2.2 + brown * 3) * swell
        }
    }

    /// Steady hiss plus individual drops.
    private static func rain(_ out: inout [Float], _ noise: inout Noise, dropsPerSecond: Double, level: Float) {
        var low: Float = 0, lower: Float = 0
        for i in out.indices {
            let white = noise.next()
            low += 0.35 * (white - low)
            lower += 0.03 * (white - lower)
            out[i] = (low - lower) * 0.5 * level
        }
        addEvents(&out, &noise, perSecond: dropsPerSecond) { out, start, noise in
            let length = Int(sampleRate * Double(noise.uniform(0.004, 0.014)))
            let amplitude = noise.uniform(0.08, 0.35) * level
            var smooth: Float = 0
            for j in 0..<length where start + j < out.count {
                smooth += 0.5 * (noise.next() - smooth)
                out[start + j] += smooth * amplitude * exp(-Float(j) / Float(length) * 5)
            }
        }
    }

    /// Soft wind with birds now and then.
    private static func forest(_ out: inout [Float], _ noise: inout Noise) {
        var wind: Float = 0
        for i in out.indices {
            let t = Double(i) / sampleRate
            let gust = Float(0.5 + 0.3 * sin(t * 0.7) + 0.2 * sin(t * 1.9 + 1))
            wind += 0.006 * (noise.next() - wind)
            out[i] = wind * 3.5 * gust
        }
        addEvents(&out, &noise, perSecond: 0.45) { out, start, noise in
            // A bird: a few quick upward chirps.
            let base = Double(noise.uniform(2_200, 3_600))
            let chirps = Int(noise.uniform(2, 5))
            let amplitude = noise.uniform(0.05, 0.12)
            for c in 0..<chirps {
                let offset = start + Int(Double(c) * 0.16 * sampleRate)
                let length = Int(0.09 * sampleRate)
                var phase = 0.0
                for j in 0..<length where offset + j < out.count {
                    let p = Double(j) / Double(length)
                    phase += 2 * .pi * base * (1 + 0.35 * p) / sampleRate
                    out[offset + j] += Float(sin(phase) * sin(.pi * p)) * amplitude
                }
            }
        }
    }

    /// Babbling water: mid-range noise with a quick, irregular flutter.
    private static func stream(_ out: inout [Float], _ noise: inout Noise) {
        var low: Float = 0, lower: Float = 0
        let rates = (0..<4).map { _ in Double(noise.uniform(3, 9)) }
        for i in out.indices {
            let t = Double(i) / sampleRate
            let white = noise.next()
            low += 0.18 * (white - low)
            lower += 0.02 * (white - lower)
            let flutter = rates.enumerated().reduce(0.0) { $0 + sin(2 * .pi * $1.element * t + Double($1.offset)) } / 4
            out[i] = (low - lower) * Float(0.65 + 0.35 * flutter)
        }
    }

    /// A quiet low hush with crickets.
    private static func night(_ out: inout [Float], _ noise: inout Noise) {
        var brown: Float = 0
        for i in out.indices {
            brown = (brown + noise.next() * 0.02) * 0.997
            out[i] = brown * 1.6
        }
        for (pitch, interval, level) in [(4_600.0, 0.85, Float(0.05)), (5_200.0, 1.3, Float(0.03))] {
            var start = Double(noise.uniform(0, 0.5))
            while start < Double(out.count) / sampleRate {
                for pulse in 0..<3 {
                    let offset = Int((start + Double(pulse) * 0.035) * sampleRate)
                    let length = Int(0.018 * sampleRate)
                    for j in 0..<length where offset + j < out.count {
                        let p = Double(j) / Double(length)
                        out[offset + j] += Float(sin(2 * .pi * pitch * Double(j) / sampleRate) * sin(.pi * p)) * level
                    }
                }
                start += interval * Double(noise.uniform(0.85, 1.15))
            }
        }
    }

    private static func addEvents(_ out: inout [Float], _ noise: inout Noise, perSecond: Double,
                                  _ event: (inout [Float], Int, inout Noise) -> Void) {
        var t = 0.0
        let end = Double(out.count) / sampleRate
        while true {
            // Exponential gaps give a natural, random rhythm.
            t += -log(Double(max(noise.uniform(0, 1), 1e-6))) / perSecond
            guard t < end else { break }
            event(&out, Int(t * sampleRate), &noise)
        }
    }

    // MARK: - Bell and cues

    /// A singing bowl: inharmonic partials that ring and fade, with a gentle beat.
    static func bell(fundamental: Double = 196) -> [Float] {
        let seconds = 7.0
        let partials: [(ratio: Double, level: Double, decay: Double)] = [
            (1, 1, 5.5), (1.004, 0.6, 5.5), (2.71, 0.45, 3.5), (5.15, 0.22, 2), (8.5, 0.1, 1.2),
        ]
        let samples = (0..<Int(seconds * sampleRate)).map { i -> Float in
            let t = Double(i) / sampleRate
            let attack = min(1, t / 0.006)
            let value = partials.reduce(0.0) { sum, p in
                sum + sin(2 * .pi * fundamental * p.ratio * t) * p.level * exp(-t / p.decay * 2.2)
            }
            return Float(value * attack)
        }
        var out = samples
        normalize(&out, peak: 0.5)
        return out
    }

    /// A soft tone that glides up for breathing in, and down for breathing out.
    static func breathCue(rising: Bool) -> [Float] {
        let seconds = 0.9
        let (from, to) = rising ? (293.66, 392.0) : (392.0, 293.66)
        var phase = 0.0
        var out = (0..<Int(seconds * sampleRate)).map { i -> Float in
            let p = Double(i) / (seconds * sampleRate)
            phase += 2 * .pi * (from + (to - from) * p) / sampleRate
            return Float(sin(phase) * sin(.pi * p))
        }
        normalize(&out, peak: 0.25)
        return out
    }

    private static func normalize(_ samples: inout [Float], peak: Float) {
        let maximum = samples.reduce(0) { max($0, abs($1)) }
        guard maximum > 0 else { return }
        let gain = peak / maximum
        for i in samples.indices { samples[i] *= gain }
    }
}

/// Fast, repeatable white noise (xorshift).
nonisolated struct Noise {
    private var state: UInt64

    init(seed: UInt64) { state = seed == 0 ? 0x2545_F491_4F6C_DD1D : seed }

    /// -1 to 1.
    mutating func next() -> Float {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Float(Int64(bitPattern: state) >> 40) / Float(1 << 23)
    }

    mutating func uniform(_ low: Float, _ high: Float) -> Float {
        low + (next() * 0.5 + 0.5) * (high - low)
    }
}

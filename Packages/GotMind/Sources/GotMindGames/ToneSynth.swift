import AVFoundation
import GotMindModel

/// Plays short, soft tones for the games.
///
/// Each tone is rendered once into a buffer and replayed through a small pool of player nodes,
/// so quick taps can overlap without clicks. The `.ambient` audio session respects the silent
/// switch and mixes with whatever else is playing.
final class ToneSynth {
    private let engine = AVAudioEngine()
    private let players: [AVAudioPlayerNode]
    private let format: AVAudioFormat
    private var buffers: [Double: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var isConfigured = false

    init() {
        format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        players = (0..<4).map { _ in AVAudioPlayerNode() }
    }

    /// The tone for one MindWave pad.
    func play(node: Int) {
        play(frequency: MindWaveGame.frequency(of: node), duration: 0.45)
    }

    /// A low buzz for a wrong answer.
    func playError() {
        play(frequency: 130.81, duration: 0.5, brightness: 0.6)
    }

    /// A rising two-note chime.
    func playSuccess() {
        play(frequency: 659.25, duration: 0.25)
        Task {
            try? await Task.sleep(for: .milliseconds(110))
            play(frequency: 987.77, duration: 0.35)
        }
    }

    /// A short tick, for flipping a tile.
    func playTick() {
        play(frequency: 880, duration: 0.06, volume: 0.25)
    }

    func stop() {
        players.forEach { $0.stop() }
        engine.pause()
    }

    private func play(frequency: Double, duration: Double, volume: Float = 0.5, brightness: Double = 0.25) {
        guard startIfNeeded() else { return }
        let buffer = buffer(frequency: frequency, duration: duration, brightness: brightness)
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.stop()
        player.volume = volume
        player.scheduleBuffer(buffer)
        player.play()
    }

    /// Starts the engine on first use, and again after an interruption such as a phone call.
    private func startIfNeeded() -> Bool {
        if !isConfigured {
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            for player in players {
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: format)
            }
            isConfigured = true
        }
        guard !engine.isRunning else { return true }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            return true
        } catch {
            return false
        }
    }

    /// A sine with a touch of its second harmonic, a quick attack and an exponential fade.
    private func buffer(frequency: Double, duration: Double, brightness: Double) -> AVAudioPCMBuffer {
        let key = frequency * 1_000 + duration
        if let cached = buffers[key] { return cached }

        let sampleRate = format.sampleRate
        let frames = AVAudioFrameCount(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let samples = buffer.floatChannelData![0]
        let attack = 0.008 * sampleRate
        for frame in 0..<Int(frames) {
            let t = Double(frame) / sampleRate
            let phase = 2 * Double.pi * frequency * t
            let wave = sin(phase) + brightness * sin(2 * phase)
            let rise = min(1, Double(frame) / attack)
            let fall = exp(-4 * t / duration)
            // Fade the last few milliseconds to zero so the tone never ends with a click.
            let tail = min(1, Double(Int(frames) - frame) / attack)
            samples[frame] = Float(wave / (1 + brightness) * rise * fall * tail)
        }
        buffers[key] = buffer
        return buffer
    }
}

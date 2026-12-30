import AVFoundation
import Observation
import GotMindModel

/// Plays Zen soundscapes (mixable, with a sleep timer), the singing bowl and breathing cues.
///
/// Soundscapes keep playing with the screen locked (the app has the audio background mode),
/// fade in and out gently, and mix with other apps' audio.
@Observable
public final class ZenAudio {
    public private(set) var playing: Set<Soundscape> = []
    public private(set) var loading: Set<Soundscape> = []
    public private(set) var volumes: [Soundscape: Float] = Dictionary(uniqueKeysWithValues: Soundscape.allCases.map { ($0, 0.7) })
    /// When the sleep timer will fade everything out.
    public private(set) var sleepTimerEnd: Date?

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let format = AVAudioFormat(standardFormatWithSampleRate: ZenSynth.sampleRate, channels: 1)!
    @ObservationIgnored private var players: [Soundscape: AVAudioPlayerNode] = [:]
    @ObservationIgnored private var loops: [Soundscape: AVAudioPCMBuffer] = [:]
    @ObservationIgnored private let effects = AVAudioPlayerNode()
    @ObservationIgnored private var bell: AVAudioPCMBuffer?
    @ObservationIgnored private var cues: [Bool: AVAudioPCMBuffer] = [:]
    @ObservationIgnored private var fades: [Soundscape: Task<Void, Never>] = [:]
    @ObservationIgnored private var sleepTimer: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var effectsAttached = false

    public init() {}

    public var isPlaying: Bool { !playing.isEmpty }

    // MARK: - Soundscapes

    public func toggle(_ soundscape: Soundscape) {
        playing.contains(soundscape) ? stop(soundscape) : play(soundscape)
    }

    public func play(_ soundscape: Soundscape) {
        guard !playing.contains(soundscape), !loading.contains(soundscape) else { return }
        if let loop = loops[soundscape] {
            start(soundscape, loop: loop)
            return
        }
        loading.insert(soundscape)
        Task {
            // Rendering a loop takes a moment, so it happens off the main thread.
            let samples = await Task.detached(priority: .userInitiated) { ZenSynth.render(soundscape) }.value
            loading.remove(soundscape)
            let loop = makeBuffer(samples)
            loops[soundscape] = loop
            start(soundscape, loop: loop)
        }
    }

    public func stop(_ soundscape: Soundscape) {
        guard playing.contains(soundscape), let player = players[soundscape] else { return }
        playing.remove(soundscape)
        fade(soundscape, player: player, to: 0, over: 1.2) { player.stop() }
        if playing.isEmpty { cancelSleepTimer() }
    }

    public func stopAll() {
        playing.forEach(stop)
    }

    public func setVolume(_ volume: Float, for soundscape: Soundscape) {
        volumes[soundscape] = volume
        guard playing.contains(soundscape) else { return }
        fades[soundscape]?.cancel()
        players[soundscape]?.volume = volume
    }

    /// Fades everything out after `minutes`; `nil` cancels.
    public func setSleepTimer(minutes: Int?) {
        cancelSleepTimer()
        guard let minutes else { return }
        let end = Date.now.addingTimeInterval(Double(minutes) * 60)
        sleepTimerEnd = end
        sleepTimer = Task {
            try? await Task.sleep(for: .seconds(end.timeIntervalSinceNow))
            guard !Task.isCancelled else { return }
            sleepTimerEnd = nil
            stopAll()
        }
    }

    private func cancelSleepTimer() {
        sleepTimer?.cancel()
        sleepTimer = nil
        sleepTimerEnd = nil
    }

    private func start(_ soundscape: Soundscape, loop: AVAudioPCMBuffer) {
        guard startEngine() else { return }
        let player = players[soundscape] ?? attachPlayer(for: soundscape)
        player.stop()
        player.volume = 0
        player.scheduleBuffer(loop, at: nil, options: .loops)
        player.play()
        playing.insert(soundscape)
        fade(soundscape, player: player, to: volumes[soundscape] ?? 0.7, over: 1.5)
    }

    private func attachPlayer(for soundscape: Soundscape) -> AVAudioPlayerNode {
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        players[soundscape] = player
        return player
    }

    private func fade(_ soundscape: Soundscape, player: AVAudioPlayerNode, to target: Float, over seconds: Double,
                      then completion: (() -> Void)? = nil) {
        fades[soundscape]?.cancel()
        let start = player.volume
        let steps = 30
        fades[soundscape] = Task {
            for step in 1...steps {
                try? await Task.sleep(for: .seconds(seconds / Double(steps)))
                guard !Task.isCancelled else { return }
                player.volume = start + (target - start) * Float(step) / Float(steps)
            }
            completion?()
        }
    }

    // MARK: - Bell and cues

    /// The singing bowl, for the start and end of a session.
    public func playBell() {
        if bell == nil { bell = makeBuffer(ZenSynth.bell()) }
        playEffect(bell)
    }

    /// A soft rising tone for breathing in, falling for breathing out.
    public func playBreathCue(rising: Bool) {
        if cues[rising] == nil { cues[rising] = makeBuffer(ZenSynth.breathCue(rising: rising)) }
        playEffect(cues[rising])
    }

    private func playEffect(_ buffer: AVAudioPCMBuffer?) {
        guard let buffer, startEngine() else { return }
        effects.scheduleBuffer(buffer, at: nil, options: .interrupts)
        effects.play()
    }

    // MARK: - Engine

    private func makeBuffer(_ samples: [Float]) -> AVAudioPCMBuffer {
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))!
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            buffer.floatChannelData![0].update(from: source.baseAddress!, count: samples.count)
        }
        return buffer
    }

    private func startEngine() -> Bool {
        if !effectsAttached {
            engine.attach(effects)
            engine.connect(effects, to: engine.mainMixerNode, format: format)
            effectsAttached = true
        }
        if observers.isEmpty { observeInterruptions() }
        guard !engine.isRunning else { return true }
        do {
            // `.playback` keeps sounds going with the screen locked; mixing leaves the user's music alone.
            try AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            return true
        } catch {
            return false
        }
    }

    /// After a phone call or a route change the engine stops; start it again and resume the loops.
    private func observeInterruptions() {
        let center = NotificationCenter.default
        let resume: @Sendable (Notification) -> Void = { [weak self] note in
            let ended: Bool
            if note.name == AVAudioSession.interruptionNotification {
                let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                ended = raw == AVAudioSession.InterruptionType.ended.rawValue
            } else {
                ended = true
            }
            guard ended else { return }
            MainActor.assumeIsolated { self?.resumeLoops() }
        }
        observers = [
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main, using: resume),
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main, using: resume),
        ]
    }

    private func resumeLoops() {
        let current = playing
        guard !current.isEmpty, startEngine() else { return }
        for soundscape in current {
            guard let player = players[soundscape], let loop = loops[soundscape] else { continue }
            player.stop()
            player.volume = volumes[soundscape] ?? 0.7
            player.scheduleBuffer(loop, at: nil, options: .loops)
            player.play()
        }
    }

    /// Stops all sound and releases the audio session, when leaving Zen.
    public func shutDown() {
        cancelSleepTimer()
        fades.values.forEach { $0.cancel() }
        players.values.forEach { $0.stop() }
        effects.stop()
        playing.removeAll()
        engine.stop()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

import SwiftUI
import GotMindModel
import GotMindData

/// Runs a paced breathing session: watches the clock for step changes (for cues and haptics)
/// and for the end.
@Observable
final class BreathingSession {
    let pattern: BreathingPattern
    let title: String
    /// Rounded up to whole breaths, so a session never stops mid-breath.
    let duration: TimeInterval
    private(set) var clock = ZenClock()
    private(set) var isFinished = false
    /// Counts step changes, to trigger haptics.
    private(set) var stepChanges = 0

    private var lastStep: BreathingPattern.Step?
    private var loop: Task<Void, Never>?
    private let audio: ZenAudio
    private let cues: Bool

    init(pattern: BreathingPattern, title: String, minutes: Int, audio: ZenAudio, cues: Bool) {
        self.pattern = pattern
        self.title = title
        duration = (Double(minutes) * 60 / pattern.cycleLength).rounded(.up) * pattern.cycleLength
        self.audio = audio
        self.cues = cues
    }

    func start() {
        clock.start()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    func pause() { clock.pause() }
    func resume() { clock.start() }

    func stop() {
        loop?.cancel()
        clock.pause()
    }

    private func tick() {
        guard clock.isRunning, !isFinished else { return }
        let elapsed = clock.elapsed()
        if elapsed >= duration {
            isFinished = true
            stop()
            return
        }
        let step = pattern.moment(at: elapsed).step
        guard step != lastStep else { return }
        lastStep = step
        stepChanges += 1
        if cues, step == .inhale || step == .exhale {
            audio.playBreathCue(rising: step == .inhale)
        }
    }
}

/// Breathing: choose a technique and length, then follow the circle.
struct BreathingScreen: View {
    @Environment(ZenAudio.self) private var audio
    @Environment(ZenRepository.self) private var history
    @AppStorage(GotMindSettingsKeys.breathingTechnique) private var technique: BreathingTechnique = .relaxing
    @AppStorage(GotMindSettingsKeys.breathingMinutes) private var minutes = 3
    @AppStorage(GotMindSettingsKeys.breathingCustomInhale) private var customInhale = 4
    @AppStorage(GotMindSettingsKeys.breathingCustomExhale) private var customExhale = 6
    @AppStorage(GotMindSettingsKeys.breathingCues) private var cues = true
    @AppStorage(GotMindSettingsKeys.hapticsEnabled) private var haptics = true
    @State private var session: BreathingSession?

    var body: some View {
        Group {
            if let session {
                BreathingSessionView(session: session, haptics: haptics) { end(session) }
            } else {
                setup
            }
        }
        .navigationTitle("Breathing")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(session == nil ? nil : .dark, for: .navigationBar)
        .onDisappear { session.map(end) }
    }

    private var setup: some View {
        Form {
            Section {
                ForEach(BreathingTechnique.allCases) { option in
                    ZenChoice(title: option.title,
                              detail: "\(option.pattern(customInhale: customInhale, customExhale: customExhale).summary)\n\(option.detail)",
                              selected: technique == option) { technique = option }
                }
            } header: {
                Text("Technique")
            } footer: {
                Text("There's no need to hold your breath. Stop or return to natural breathing whenever you like.")
            }

            if technique == .custom {
                Section("Custom Pace") {
                    Stepper("Breathe in: \(customInhale)s", value: $customInhale, in: 2...10)
                    Stepper("Breathe out: \(customExhale)s", value: $customExhale, in: 2...12)
                }
            }

            Section("Length") {
                Picker("Minutes", selection: $minutes) {
                    ForEach([1, 3, 5, 10], id: \.self) { Text("\($0) min").tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Sound Cues", isOn: $cues)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                begin()
            } label: {
                Label("Begin", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(ZenPalette.button)
            .controlSize(.large)
            .padding()
        }
    }

    private func begin() {
        let new = BreathingSession(
            pattern: technique.pattern(customInhale: customInhale, customExhale: customExhale),
            title: technique.title, minutes: minutes, audio: audio, cues: cues
        )
        withAnimation { session = new }
        new.start()
    }

    private func end(_ session: BreathingSession) {
        session.stop()
        history.record(ZenSession(activity: .breathing, title: String(localized: "\(session.title) breathing"),
                                  duration: min(session.clock.elapsed(), session.duration)))
        withAnimation { self.session = nil }
    }
}

private struct BreathingSessionView: View {
    let session: BreathingSession
    let haptics: Bool
    let finish: () -> Void
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            ZenPalette.sessionBackground.ignoresSafeArea()

            TimelineView(.animation(paused: !session.clock.isRunning)) { context in
                let elapsed = min(session.clock.elapsed(at: context.date), session.duration)
                let moment = session.pattern.moment(at: elapsed)
                VStack(spacing: 28) {
                    Text(clockText(session.duration - elapsed))
                        .font(.title3.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.7))
                        .accessibilityLabel(Text("\(clockText(session.duration - elapsed)) left"))
                    Spacer()
                    BreathCircle(fullness: eased(moment.fullness))
                        .overlay {
                            VStack(spacing: 6) {
                                Text(moment.step.title)
                                    .font(.title.weight(.semibold))
                                Text("\(moment.secondsLeft)")
                                    .font(.largeTitle.monospacedDigit().weight(.light))
                                    .contentTransition(.numericText(countsDown: true))
                            }
                            .foregroundStyle(.white)
                            .animation(.snappy, value: moment.secondsLeft)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(moment.step.title))
                        .accessibilityValue(Text("^[\(moment.secondsLeft) second](inflect: true)"))
                        .accessibilityAddTraits(.updatesFrequently)
                    Spacer()
                    Text("^[\(moment.breathCount) breath](inflect: true)")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
            .padding()
            .padding(.bottom, 80)
            .opacity(session.isFinished ? 0.3 : 1)
            .accessibilityHidden(session.isFinished)

            if session.isFinished {
                SessionDoneCard(title: "Well Done",
                                detail: Text("\(clockText(session.duration)) of \(session.title.lowercased()) breathing."),
                                done: finish)
            }
        }
        .overlay(alignment: .bottom) {
            if !session.isFinished {
                controls
            }
        }
        .environment(\.colorScheme, .dark)
        .keepsScreenAwake(session.clock.isRunning)
        .sensoryFeedback(trigger: session.stepChanges) { _, _ in haptics ? .impact(weight: .light, intensity: 0.6) : nil }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { session.pause() }
        }
        .animation(.snappy, value: session.isFinished)
    }

    private var controls: some View {
        GlassEffectContainer {
            HStack(spacing: 12) {
                if session.clock.isRunning {
                    Button("Pause", systemImage: "pause.fill") { session.pause() }
                } else {
                    Button("Resume", systemImage: "play.fill") { session.resume() }
                }
                Button("End", systemImage: "stop.fill", action: finish)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
        }
        .padding(.bottom, 24)
    }

    /// Breathing isn't linear: ease in and out so the circle moves like lungs do.
    private func eased(_ value: Double) -> Double {
        (1 - cos(.pi * value)) / 2
    }
}

/// Soft concentric rings that grow with the breath.
private struct BreathCircle: View {
    let fullness: Double

    var body: some View {
        let scale = 0.45 + 0.55 * fullness
        ZStack {
            ForEach(0..<3) { ring in
                Circle()
                    .fill(Color(red: 0.55, green: 0.6, blue: 1).opacity(0.18 - Double(ring) * 0.04))
                    .scaleEffect(scale * (1 + Double(ring) * 0.12))
            }
            Circle()
                .fill(RadialGradient(colors: [Color(red: 0.6, green: 0.65, blue: 1), Color(red: 0.31, green: 0.27, blue: 0.9)],
                                     center: .center, startRadius: 10, endRadius: 160))
                .scaleEffect(scale)
                .shadow(color: Color(red: 0.5, green: 0.55, blue: 1).opacity(0.6), radius: 30 * fullness)
        }
        .frame(width: 280, height: 280)
    }
}

#Preview {
    NavigationStack { BreathingScreen() }
        .environment(ZenAudio())
        .environment(ZenRepository.preview())
}

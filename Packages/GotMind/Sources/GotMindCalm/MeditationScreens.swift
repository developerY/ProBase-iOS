import AVFoundation
import SwiftUI
import GotMindModel
import GotMindData

/// Plays a guided meditation: moves through its prompts on time, speaks them if voice guidance
/// is on, and rings the bowl at the start and end.
@Observable
final class MeditationSession {
    let meditation: Meditation
    private(set) var clock = ZenClock()
    private(set) var stepIndex = 0
    private(set) var isFinished = false

    private var loop: Task<Void, Never>?
    private let audio: ZenAudio
    private let voice: Bool
    @ObservationIgnored private let speech = AVSpeechSynthesizer()

    init(meditation: Meditation, audio: ZenAudio, voice: Bool) {
        self.meditation = meditation
        self.audio = audio
        self.voice = voice
    }

    func start() {
        audio.playBell()
        clock.start()
        speak(0)
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                self?.tick()
            }
        }
    }

    func pause() {
        clock.pause()
        speech.pauseSpeaking(at: .word)
    }

    func resume() {
        clock.start()
        speech.continueSpeaking()
    }

    func stop() {
        loop?.cancel()
        clock.pause()
        speech.stopSpeaking(at: .immediate)
    }

    private func tick() {
        guard clock.isRunning, !isFinished else { return }
        let elapsed = clock.elapsed()
        if elapsed >= meditation.duration {
            isFinished = true
            stop()
            audio.playBell()
            return
        }
        let index = meditation.stepIndex(at: elapsed)
        if index != stepIndex {
            stepIndex = index
            speak(index)
        }
    }

    private func speak(_ index: Int) {
        guard voice, meditation.steps.indices.contains(index) else { return }
        let utterance = AVSpeechUtterance(string: meditation.steps[index])
        // A little slower and softer than normal speech.
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85
        utterance.volume = 0.9
        utterance.preUtteranceDelay = index == 0 ? 2 : 0.3
        speech.speak(utterance)
    }
}

/// Guided meditations, grouped by what they're for.
struct MeditationsScreen: View {
    var body: some View {
        List {
            ForEach(MeditationCategory.allCases) { category in
                Section {
                    ForEach(Meditation.sessions(in: category)) { meditation in
                        NavigationLink {
                            MeditationPlayerScreen(meditation: meditation)
                        } label: {
                            MeditationRow(meditation: meditation)
                        }
                    }
                } header: {
                    Label(category.title, systemImage: category.systemImage)
                        .font(.headline)
                        .foregroundStyle(ZenPalette.accent)
                        .textCase(nil)
                } footer: {
                    Text(category.detail)
                }
            }
        }
        .navigationTitle("Meditations")
    }
}

struct MeditationRow: View {
    let meditation: Meditation

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(meditation.title).font(.headline)
                Spacer()
                Text("\(meditation.minutes) min")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(meditation.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// One guided meditation: an intro, then the session.
struct MeditationPlayerScreen: View {
    let meditation: Meditation
    @Environment(ZenAudio.self) private var audio
    @Environment(ZenRepository.self) private var history
    @AppStorage(GotMindSettingsKeys.voiceGuidance) private var voice = true
    @State private var session: MeditationSession?

    var body: some View {
        ZStack {
            if let session {
                MeditationSessionView(session: session) { end(session) }
            } else {
                intro
            }
        }
        .navigationTitle(meditation.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(session == nil ? nil : .dark, for: .navigationBar)
        .onDisappear { session.map(end) }
    }

    private var intro: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: meditation.category.systemImage)
                    .font(.system(size: 44))
                    .foregroundStyle(ZenPalette.accent)
                    .frame(width: 96, height: 96)
                    .background(ZenPalette.accent.opacity(0.12), in: .circle)
                VStack(spacing: 6) {
                    Text(meditation.title).font(.title.bold())
                    Text("\(meditation.category.title) · \(meditation.minutes) min")
                        .foregroundStyle(.secondary)
                }
                Text(meditation.summary)
                    .multilineTextAlignment(.center)
                Toggle("Voice Guidance", isOn: $voice)
                    .padding()
                    .background(.fill.quaternary, in: .rect(cornerRadius: 14))
                Text(voice
                     ? "Each prompt is read aloud by your iPhone's voice. Headphones help."
                     : "Prompts appear on screen. A bell marks the start and the end.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                let new = MeditationSession(meditation: meditation, audio: audio, voice: voice)
                withAnimation { session = new }
                new.start()
            } label: {
                Label("Begin", systemImage: "play.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(ZenPalette.button)
            .controlSize(.large)
            .padding()
        }
    }

    private func end(_ session: MeditationSession) {
        session.stop()
        history.record(ZenSession(activity: .meditation, title: meditation.title,
                                  duration: min(session.clock.elapsed(), meditation.duration)))
        withAnimation { self.session = nil }
    }
}

private struct MeditationSessionView: View {
    let session: MeditationSession
    let finish: () -> Void

    private var meditation: Meditation { session.meditation }

    var body: some View {
        ZStack {
            ZenPalette.sessionBackground.ignoresSafeArea()

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let elapsed = min(session.clock.elapsed(at: context.date), meditation.duration)
                VStack(spacing: 32) {
                    ZStack {
                        Circle().stroke(.white.opacity(0.12), lineWidth: 6)
                        Circle()
                            .trim(from: 0, to: elapsed / meditation.duration)
                            .stroke(Color(red: 0.6, green: 0.65, blue: 1), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 1), value: elapsed)
                        Text(clockText(meditation.duration - elapsed))
                            .font(.title.monospacedDigit().weight(.light))
                    }
                    .frame(width: 150, height: 150)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(clockText(meditation.duration - elapsed)) left"))

                    Text(meditation.steps[session.stepIndex])
                        .font(.title2)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 520, minHeight: 140)
                        .id(session.stepIndex)
                        .transition(.opacity)
                        .accessibilityAddTraits(.updatesFrequently)

                    HStack(spacing: 6) {
                        ForEach(meditation.steps.indices, id: \.self) { index in
                            Circle()
                                .fill(.white.opacity(index <= session.stepIndex ? 0.9 : 0.25))
                                .frame(width: 6, height: 6)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Prompt \(session.stepIndex + 1) of \(meditation.steps.count)"))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 28)
                .animation(.easeInOut(duration: 1.2), value: session.stepIndex)
            }
            .opacity(session.isFinished ? 0.3 : 1)
            .accessibilityHidden(session.isFinished)

            if session.isFinished {
                SessionDoneCard(title: "Session Complete",
                                detail: Text("^[\(meditation.minutes) minute](inflect: true) of \(meditation.title)."),
                                done: finish)
            }
        }
        .overlay(alignment: .bottom) {
            if !session.isFinished {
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
        }
        .environment(\.colorScheme, .dark)
        .keepsScreenAwake(session.clock.isRunning)
        .animation(.snappy, value: session.isFinished)
    }
}

#Preview {
    NavigationStack { MeditationsScreen() }
        .environment(ZenAudio())
        .environment(ZenRepository.preview())
}

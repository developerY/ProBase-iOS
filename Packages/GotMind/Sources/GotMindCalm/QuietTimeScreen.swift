import SwiftUI
import GotMindModel
import GotMindData

/// Runs an unguided meditation timer, with optional bells and background sound.
@Observable
final class QuietSession {
    let duration: TimeInterval
    private(set) var clock = ZenClock()
    private(set) var isFinished = false

    private var loop: Task<Void, Never>?
    private let audio: ZenAudio
    private let endBell: Bool
    /// The sound this session started, so it can stop it again (but not one already playing).
    private var startedSound: Soundscape?

    init(minutes: Int, audio: ZenAudio, startBell: Bool, endBell: Bool, sound: Soundscape?) {
        duration = Double(minutes) * 60
        self.audio = audio
        self.endBell = endBell
        if startBell { audio.playBell() }
        if let sound, !audio.playing.contains(sound) {
            audio.play(sound)
            startedSound = sound
        }
    }

    func start() {
        clock.start()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                self?.tick()
            }
        }
    }

    func pause() { clock.pause() }
    func resume() { clock.start() }

    func stop() {
        loop?.cancel()
        clock.pause()
        if let startedSound { audio.stop(startedSound) }
        startedSound = nil
    }

    private func tick() {
        guard clock.isRunning, !isFinished, clock.elapsed() >= duration else { return }
        isFinished = true
        if endBell { audio.playBell() }
        stop()
    }
}

/// Quiet Time: an open meditation timer. No voice, no instructions.
struct QuietTimeScreen: View {
    @Environment(ZenAudio.self) private var audio
    @Environment(ZenRepository.self) private var history
    @AppStorage(GotMindSettingsKeys.quietMinutes) private var minutes = 10
    @AppStorage(GotMindSettingsKeys.quietStartBell) private var startBell = true
    @AppStorage(GotMindSettingsKeys.quietEndBell) private var endBell = true
    @AppStorage(GotMindSettingsKeys.quietSoundscape) private var soundRaw = ""
    @State private var session: QuietSession?

    private let lengths = [1, 5, 10, 15, 20, 30, 45]

    var body: some View {
        ZStack {
            if let session {
                QuietSessionView(session: session) { end(session) }
            } else {
                setup
            }
        }
        .navigationTitle("Quiet Time")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(session == nil ? nil : .dark, for: .navigationBar)
        .onDisappear { session.map(end) }
    }

    private var setup: some View {
        Form {
            Section("Length") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8)], spacing: 8) {
                    ForEach(lengths, id: \.self) { length in
                        Button {
                            minutes = length
                        } label: {
                            Text("\(length)")
                                .font(.title3.weight(.semibold).monospacedDigit())
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .foregroundStyle(minutes == length ? .white : .primary)
                                .background(minutes == length ? AnyShapeStyle(ZenPalette.button) : AnyShapeStyle(.fill.tertiary),
                                            in: .rect(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("^[\(length) minute](inflect: true)"))
                        .accessibilityAddTraits(minutes == length ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            }
            Section {
                Toggle("Starting Bell", isOn: $startBell)
                Toggle("Ending Bell", isOn: $endBell)
                Picker("Background Sound", selection: $soundRaw) {
                    Text("Silence").tag("")
                    ForEach(Soundscape.allCases) { Text($0.title).tag($0.rawValue) }
                }
            } footer: {
                Text("The screen stays on and dims after a few seconds. Tap it to see the time.")
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                let new = QuietSession(minutes: minutes, audio: audio, startBell: startBell, endBell: endBell,
                                       sound: Soundscape(rawValue: soundRaw))
                withAnimation { session = new }
                new.start()
            } label: {
                Label {
                    Text("Begin ^[\(minutes) Minute](inflect: true)")
                } icon: {
                    Image(systemName: "play.fill")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(ZenPalette.button)
            .controlSize(.large)
            .padding()
        }
    }

    private func end(_ session: QuietSession) {
        session.stop()
        history.record(ZenSession(activity: .quietTime, title: String(localized: "Quiet Time"),
                                  duration: min(session.clock.elapsed(), session.duration)))
        withAnimation { self.session = nil }
    }
}

private struct QuietSessionView: View {
    let session: QuietSession
    let finish: () -> Void
    @State private var dimmed = false
    @State private var lastTouch = Date.now

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let elapsed = min(session.clock.elapsed(at: context.date), session.duration)
                VStack(spacing: 16) {
                    Text(clockText(session.duration - elapsed))
                        .font(.system(size: 64, weight: .ultraLight, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText(countsDown: true))
                    ProgressView(value: elapsed, total: session.duration)
                        .tint(Color(red: 0.6, green: 0.65, blue: 1))
                        .frame(maxWidth: 220)
                }
                .foregroundStyle(.white)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(clockText(session.duration - elapsed)) left"))
                .onChange(of: context.date) { _, now in
                    // Dim after a few quiet seconds, like a candle turned down.
                    if !dimmed, now.timeIntervalSince(lastTouch) > 8, session.clock.isRunning {
                        withAnimation(.easeInOut(duration: 2)) { dimmed = true }
                    }
                }
            }
            .opacity(session.isFinished ? 0.3 : dimmed ? 0.25 : 1)
            .accessibilityHidden(session.isFinished)

            if session.isFinished {
                SessionDoneCard(title: "Time's Up",
                                detail: Text("^[\(Int(session.duration / 60)) quiet minute](inflect: true), just for you."),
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
                .opacity(dimmed ? 0.3 : 1)
            }
        }
        .contentShape(.rect)
        .onTapGesture {
            lastTouch = .now
            withAnimation { dimmed = false }
        }
        .environment(\.colorScheme, .dark)
        .toolbarVisibility(dimmed ? .hidden : .automatic, for: .navigationBar)
        .keepsScreenAwake(session.clock.isRunning)
        .animation(.snappy, value: session.isFinished)
    }
}

#Preview {
    NavigationStack { QuietTimeScreen() }
        .environment(ZenAudio())
        .environment(ZenRepository.preview())
}

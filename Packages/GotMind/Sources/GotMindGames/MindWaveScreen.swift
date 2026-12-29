import SwiftUI
import GotMindModel
import GotMindData

/// Drives a `MindWaveGame`: plays each sequence with lights and tones, then takes the player's taps.
@Observable
final class MindWaveSession {
    private(set) var game: MindWaveGame
    /// The pad lit by playback.
    private(set) var litNode: Int?
    /// How many notes of the sequence playback has reached, for the staff.
    private(set) var shownCount = 0
    /// The pad the player just pressed.
    private(set) var pressedNode: Int?
    /// After a mistake: what was tapped, and what was expected.
    private(set) var wrongNode: Int?
    private(set) var expectedNode: Int?
    private(set) var isPaused = false
    private(set) var isFinished = false
    /// Change counters that trigger haptics.
    private(set) var taps = 0
    private(set) var levels = 0

    private var playback: Task<Void, Never>?
    private var rng = SystemRandomNumberGenerator()
    private let synth = ToneSynth()
    private let onFinish: (MindWaveGame) -> Void

    init(mode: MindWaveGame.Mode, onFinish: @escaping (MindWaveGame) -> Void) {
        var rng = SystemRandomNumberGenerator()
        game = MindWaveGame(mode: mode, using: &rng)
        self.onFinish = onFinish
    }

    func start() { playSequence(after: 0.8) }

    func stop() {
        playback?.cancel()
        synth.stop()
    }

    func pause() {
        guard !game.isOver, !isPaused else { return }
        isPaused = true
        if game.phase == .showing {
            playback?.cancel()
            litNode = nil
        }
    }

    /// Resuming in the middle of a sequence plays it again from the start.
    func resume() {
        isPaused = false
        if game.phase == .showing { playSequence(after: 0.5) }
    }

    private func playSequence(after delay: Double) {
        playback?.cancel()
        playback = Task { [weak self] in
            guard let self else { return }
            shownCount = 0
            guard await Self.wait(delay) else { return }
            for (index, node) in game.sequence.enumerated() {
                litNode = node
                shownCount = index + 1
                if Self.soundEnabled { synth.play(node: node) }
                let lit = await Self.wait(game.flashDuration)
                litNode = nil
                guard lit, await Self.wait(0.12) else { return }
            }
            game.finishShowing()
        }
    }

    func tap(_ node: Int) {
        guard !isPaused, game.phase == .listening else { return }
        let outcome = game.input(node)
        guard outcome != .ignored else { return }
        flash(node)
        taps += 1

        switch outcome {
        case .ignored:
            break
        case .correct:
            if Self.soundEnabled { synth.play(node: node) }
        case .levelComplete:
            if Self.soundEnabled { synth.play(node: node) }
            levels += 1
            Task {
                try? await Task.sleep(for: .milliseconds(700))
                game.nextLevel(using: &rng)
                // If paused meanwhile, `resume()` plays the new sequence.
                if !isPaused { playSequence(after: 0.3) }
            }
        case .stageCleared, .victory:
            levels += 1
            if Self.soundEnabled {
                synth.play(node: node)
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    synth.playSuccess()
                }
            }
            if outcome == .victory { finish() }
        case .wrong(let expected):
            if Self.soundEnabled { synth.playError() }
            wrongNode = node
            expectedNode = expected
            finish()
        }
    }

    func nextStage() {
        game.nextStage(using: &rng)
        playSequence(after: 0.5)
    }

    private func flash(_ node: Int) {
        pressedNode = node
        Task {
            try? await Task.sleep(for: .milliseconds(180))
            if pressedNode == node { pressedNode = nil }
        }
    }

    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        onFinish(game)
    }

    /// Leaving mid-game still keeps the points scored so far.
    func leave() {
        stop()
        guard !isFinished, game.score > 0 else { return }
        isFinished = true
        onFinish(game)
    }

    /// Sleeps, and reports whether playback should carry on.
    private static func wait(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }

    static var soundEnabled: Bool { MemBloxSession.soundEnabled }
}

/// MindWave: watch and listen as pads light up, then play the sequence back.
public struct MindWaveScreen: View {
    @Environment(ScoreRepository.self) private var scores
    @AppStorage(GotMindSettingsKeys.mindWaveMode) private var mode: MindWaveGame.Mode = .classic
    @AppStorage(GotMindSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(GotMindSettingsKeys.soundEnabled) private var soundEnabled = true
    @State private var session: MindWaveSession?

    public init() {}

    public var body: some View {
        ZStack {
            if let session {
                MindWavePlayView(session: session, hapticsEnabled: hapticsEnabled,
                                 playAgain: { begin() }, changeMode: { end() })
            } else {
                startCard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("MindWave")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let session, !session.game.isOver {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Pause", systemImage: "pause.fill") { session.pause() }
                        .disabled(session.isPaused)
                }
            }
        }
        .pausesInBackground { session?.pause() }
        .onDisappear { session?.leave() }
    }

    private var startCard: some View {
        GameCard(
            systemImage: Game.mindWave.systemImage,
            tint: Game.mindWave.tint,
            title: "MindWave",
            message: Text(mode == .classic
                          ? "Watch and listen as the pads light up, then tap them back in the same order. Each level adds a note."
                          : "Each stage teaches a tune a few notes at a time. Listen, then play it back.")
        ) {
            Picker("Mode", selection: $mode) {
                ForEach(MindWaveGame.Mode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if !soundEnabled {
                Label("Sound is off in Settings", systemImage: "speaker.slash")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let best = scores.best(for: .mindWave) {
                Text("Best: \(best.points, format: .number)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Game.mindWave.tint)
            }
            Button("Play", systemImage: "play.fill") { begin() }
                .buttonStyle(.glassProminent)
                .tint(Game.mindWave.buttonTint)
        }
    }

    private func begin() {
        session?.leave()
        let new = MindWaveSession(mode: mode) { game in
            guard game.score > 0 else { return }
            scores.record(GameScore(game: .mindWave, points: game.score, stage: game.stage))
        }
        withAnimation { session = new }
        new.start()
    }

    private func end() {
        session?.leave()
        withAnimation { session = nil }
    }
}

private struct MindWavePlayView: View {
    let session: MindWaveSession
    let hapticsEnabled: Bool
    let playAgain: () -> Void
    let changeMode: () -> Void

    private var game: MindWaveGame { session.game }
    private var isCovered: Bool {
        if session.isPaused { return true }
        if case .stageCleared = game.phase { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 16) {
            if !game.isOver {
                GlassEffectContainer {
                    HStack(spacing: 8) {
                        HUDStat(title: "Score", value: game.score.formatted()).glassEffect()
                        HUDStat(title: "Stage", value: "\(game.stage)").glassEffect()
                        HUDStat(title: "Level", value: "\(game.level)").glassEffect()
                    }
                }
                .animation(.snappy, value: game.score)
            }

            status

            StaffView(entries: staffEntries, focusIndex: staffFocus)
                .padding(.horizontal, 4)
                .animation(.snappy, value: staffEntries)

            PadGrid(session: session)
                .blur(radius: isCovered ? 12 : 0)
                .accessibilityHidden(isCovered)
                .frame(maxHeight: game.isOver ? 200 : .infinity)

            if game.isOver {
                endCard
            }
        }
        .padding()
        .overlay { overlayCard }
        .animation(.snappy, value: session.isPaused)
        .animation(.snappy, value: game.phase)
        .sensoryFeedback(trigger: session.taps) { _, _ in hapticsEnabled ? .impact(weight: .light) : nil }
        .sensoryFeedback(trigger: session.levels) { _, _ in hapticsEnabled ? .success : nil }
        .sensoryFeedback(trigger: session.isFinished) { _, finished in
            hapticsEnabled && finished && game.phase == .gameOver ? .error : nil
        }
    }

    /// While the sequence plays, notes appear as they sound. On your turn they're hidden again and
    /// fill in as you tap, so the staff teaches note reading without giving the answer away.
    private var staffEntries: [StaffView.Entry] {
        let sequence = game.sequence
        switch game.phase {
        case .showing:
            return sequence.prefix(session.shownCount).enumerated().map { index, node in
                .init(index: index, node: node,
                      style: index == session.shownCount - 1 && session.litNode != nil ? .current : .normal)
            }
        case .listening:
            return sequence.enumerated().map { index, node in
                .init(index: index, node: node, style: index < game.progress ? .normal : .pending)
            }
        case .gameOver:
            // The wrong note (red) gets its own slot straight after the expected one (green).
            let mistake = game.progress
            let shift = session.wrongNode == nil ? 0 : 1
            var entries = sequence.enumerated().map { index, node in
                StaffView.Entry(index: index > mistake ? index + shift : index, node: node,
                                style: index == mistake ? .expected : .normal)
            }
            if let wrong = session.wrongNode {
                entries.append(.init(index: mistake + 1, node: wrong, style: .wrong))
            }
            return entries
        case .stageCleared, .victory:
            return sequence.enumerated().map { .init(index: $0.offset, node: $0.element, style: .normal) }
        }
    }

    private var staffFocus: Int {
        game.phase == .showing ? max(0, session.shownCount - 1) : game.progress
    }

    private var status: some View {
        VStack(spacing: 4) {
            if let melody = game.melody {
                Label(melody.title, systemImage: "music.note")
                    .font(.headline)
                    .foregroundStyle(Game.mindWave.tint)
            }
            Group {
                switch game.phase {
                case .showing: Text("Watch and listen")
                case .listening: Text("Your turn · \(game.progress) of \(game.sequence.count)")
                case .stageCleared: Text("Stage cleared")
                case .gameOver:
                    if let expected = session.expectedNode {
                        Text("The right note was \(MindWaveGame.noteName(of: expected))")
                    } else {
                        Text("Game over")
                    }
                case .victory: Text("Every stage cleared")
                }
            }
            .font(.title3.weight(.semibold))
            .monospacedDigit()
            .contentTransition(.numericText())
        }
        .animation(.snappy, value: game.progress)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder
    private var overlayCard: some View {
        if session.isPaused {
            GameCard(systemImage: "pause.circle.fill", tint: Game.mindWave.tint, title: "Paused",
                     message: Text("The sequence plays again when you resume.")) {
                Button("Resume", systemImage: "play.fill") { session.resume() }
                    .buttonStyle(.glassProminent)
                    .tint(Game.mindWave.buttonTint)
            }
        } else {
            switch game.phase {
            case .showing, .listening, .gameOver, .victory:
                EmptyView()
            case .stageCleared(let bonus):
                GameCard(systemImage: "star.circle.fill", tint: .yellow, title: "Stage \(game.stage) Cleared",
                         message: stageMessage(bonus: bonus)) {
                    Button("Stage \(game.stage + 1)", systemImage: "arrow.right") { session.nextStage() }
                        .buttonStyle(.glassProminent)
                        .tint(Game.mindWave.buttonTint)
                }
            }
        }
    }

    private var endCard: some View {
        GameCard(
            systemImage: game.phase == .victory ? "trophy.fill" : "waveform.slash",
            tint: game.phase == .victory ? .yellow : Game.mindWave.tint,
            title: game.phase == .victory ? "You Won!" : "Game Over",
            message: Text("\(game.score, format: .number) points · stage \(game.stage) · level \(game.level)"),
            isModal: false
        ) {
            Button("Play Again", systemImage: "arrow.clockwise", action: playAgain)
                .buttonStyle(.glassProminent)
                .tint(Game.mindWave.buttonTint)
            Button("Change Mode", action: changeMode)
                .buttonStyle(.glass)
        }
    }

    private func stageMessage(bonus: Int) -> Text {
        if let melody = game.melody {
            return Text("You played \(melody.title)! +\(bonus, format: .number) bonus.")
        }
        return Text("+\(bonus, format: .number) bonus. The next stage plays a little faster.")
    }
}

/// The 4×4 pads, low notes at the bottom right and high notes at the top left.
private struct PadGrid: View {
    let session: MindWaveSession

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(0..<MindWaveGame.nodeCount, id: \.self) { node in
                Pad(
                    node: node,
                    lit: session.litNode == node || session.pressedNode == node,
                    wrong: session.wrongNode == node,
                    expected: session.expectedNode == node
                ) {
                    session.tap(node)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .allowsHitTesting(session.game.phase == .listening && !session.isPaused)
    }
}

struct Pad: View {
    let node: Int
    let lit: Bool
    let wrong: Bool
    let expected: Bool
    let action: () -> Void

    private var color: Color { Self.color(of: node) }

    private var noteLabel: some View {
        Text(MindWaveGame.noteName(of: node))
            .font(.caption.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(.regularMaterial, in: .capsule)
            .padding(4)
    }

    /// A rainbow from violet (high notes) to red (low notes).
    static func color(of node: Int) -> Color {
        Color(hue: 0.8 - Double(node) / Double(MindWaveGame.nodeCount) * 0.8, saturation: 0.7, brightness: 0.9)
    }

    var body: some View {
        // Drawn as one accessibility element rather than a Button, so the marks and name capsule
        // inside aren't read separately: the label and value already say everything.
        RoundedRectangle(cornerRadius: 18)
                .fill(color.gradient)
                .opacity(lit || expected ? 1 : 0.35)
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(.white.opacity(lit ? 0.3 : 0))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(wrong ? Color.red : .white, lineWidth: wrong || expected ? 4 : 0)
                }
                .overlay {
                    if expected || wrong {
                        Image(systemName: expected ? "checkmark" : "xmark")
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .padding(8)
                            .background(expected ? Color.green : .red, in: .circle)
                            .accessibilityHidden(true)
                    }
                }
                .overlay(alignment: .bottom) {
                    if !expected && !wrong {
                        noteLabel
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .scaleEffect(lit ? 1.08 : 1)
                .shadow(color: lit ? color.opacity(0.8) : .clear, radius: lit ? 14 : 0)
                .animation(.easeOut(duration: 0.12), value: lit)
        .contentShape(.rect(cornerRadius: 18))
        .onTapGesture(perform: action)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
        .accessibilityLabel(Text("Note \(MindWaveGame.noteName(of: node))"))
        .accessibilityValue(expected ? Text("Correct note") : wrong ? Text("Wrong note") : Text(""))
        .accessibilityAddTraits(lit ? .isSelected : [])
    }
}

#Preview {
    NavigationStack { MindWaveScreen() }
        .environment(ScoreRepository.preview())
}

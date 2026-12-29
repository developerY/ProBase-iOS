import SwiftUI
import GotMindModel
import GotMindData

/// Drives a `MemBloxGame` in real time: drops tiles on a timer, ends peeks, and resolves pairs.
///
/// The game runs on its own clock, which stops while paused, so pausing also pauses
/// Freeze, peeks and the combo window.
@Observable
final class MemBloxSession {
    private(set) var game: MemBloxGame
    private(set) var isPaused = false
    private(set) var isResolving = false
    /// Change counters that trigger haptics.
    private(set) var flips = 0
    private(set) var matches = 0
    private(set) var misses = 0
    private(set) var stagesCleared = 0
    private(set) var isFinished = false

    private var clock: Double = 0
    private var nextSpawnAt: Double = 0.6
    private var peekEnds: [Int: Double] = [:]
    private var peekAllEndsAt: Double?
    private var loop: Task<Void, Never>?
    private var rng = SystemRandomNumberGenerator()
    private let synth = ToneSynth()
    private let onFinish: (MemBloxGame) -> Void

    init(difficulty: MemBloxGame.Difficulty, onFinish: @escaping (MemBloxGame) -> Void) {
        game = MemBloxGame(difficulty: difficulty)
        self.onFinish = onFinish
    }

    private var now: Date { Date(timeIntervalSinceReferenceDate: clock) }

    /// Seconds of Freeze left, for the HUD.
    var freezeRemaining: Double {
        guard let until = game.frozenUntil else { return 0 }
        return max(0, until.timeIntervalSinceReferenceDate - clock)
    }

    func start() {
        let step = 0.1
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(step))
                self?.tick(step)
            }
        }
    }

    func stop() {
        loop?.cancel()
        synth.stop()
    }

    func pause() {
        guard !game.isOver else { return }
        isPaused = true
    }

    func resume() { isPaused = false }

    private func tick(_ step: Double) {
        guard !isPaused, game.phase == .playing else { return }
        clock += step

        for (id, end) in peekEnds where end <= clock {
            game.endPeek(id)
            peekEnds[id] = nil
        }
        if let end = peekAllEndsAt, end <= clock {
            game.endPeekAll()
            peekEnds.removeAll()
            peekAllEndsAt = nil
        }

        if game.isFrozen(at: now) {
            nextSpawnAt += step
        } else if clock >= nextSpawnAt {
            if let id = game.spawn(using: &rng) {
                peekEnds[id] = clock + MemBloxGame.peekDuration
            }
            // The first few tiles come quickly so there is something to match straight away.
            nextSpawnAt = clock + (game.tiles.count < 4 ? 0.8 : game.spawnInterval)
            if game.isOver { finish() }
        }
    }

    func tap(_ tile: MemBloxGame.Tile) {
        guard !isPaused, !isResolving else { return }
        switch game.tap(tile.id) {
        case .ignored:
            return
        case .flipped:
            flips += 1
            if Self.soundEnabled { synth.playTick() }
        case .pairSelected:
            flips += 1
            if Self.soundEnabled { synth.playTick() }
            isResolving = true
            // Leave both tiles showing for a moment so a miss can be remembered.
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                resolve()
            }
        }
    }

    private func resolve() {
        defer { isResolving = false }
        switch game.resolveSelection(at: now) {
        case .match:
            matches += 1
            if Self.soundEnabled { synth.playSuccess() }
        case .miss:
            misses += 1
            if Self.soundEnabled { synth.playError() }
        case nil:
            return
        }
        if case .stageCleared = game.phase { stagesCleared += 1 }
        if game.isOver { finish() }
    }

    func use(_ powerUp: MemBloxGame.PowerUp) {
        guard !isPaused, game.use(powerUp, at: now) else { return }
        if powerUp == .peek { peekAllEndsAt = clock + MemBloxGame.peekDuration }
    }

    func nextStage() {
        game.nextStage()
        nextSpawnAt = clock + 1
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

    static var soundEnabled: Bool {
        UserDefaults.standard.object(forKey: GotMindSettingsKeys.soundEnabled) as? Bool ?? true
    }
}

/// MemBlox: emoji tiles drop into columns and turn face down after a moment. Match pairs from
/// memory before any column reaches the top.
public struct MemBloxScreen: View {
    @Environment(ScoreRepository.self) private var scores
    @AppStorage(GotMindSettingsKeys.memBloxDifficulty) private var difficulty: MemBloxGame.Difficulty = .easy
    @AppStorage(GotMindSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @State private var session: MemBloxSession?

    public init() {}

    public var body: some View {
        ZStack {
            if let session {
                MemBloxPlayView(session: session, hapticsEnabled: hapticsEnabled,
                                playAgain: { begin() }, changeDifficulty: { end() })
            } else {
                startCard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("MemBlox")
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
            systemImage: Game.memBlox.systemImage,
            tint: Game.memBlox.tint,
            title: "MemBlox",
            message: Text("Tiles show their emoji as they land, then turn face down. Tap two that match to clear them. Don't let a column reach the top.")
        ) {
            Picker("Difficulty", selection: $difficulty) {
                ForEach(MemBloxGame.Difficulty.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            if let best = scores.best(for: .memBlox) {
                Text("Best: \(best.points, format: .number)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Game.memBlox.tint)
            }
            Button("Play", systemImage: "play.fill") { begin() }
                .buttonStyle(.glassProminent)
                .tint(Game.memBlox.buttonTint)
        }
    }

    private func begin() {
        session?.leave()
        let new = MemBloxSession(difficulty: difficulty) { game in
            guard game.score > 0 else { return }
            scores.record(GameScore(game: .memBlox, points: game.score, stage: game.stage, rank: game.rank))
        }
        withAnimation { session = new }
        new.start()
    }

    private func end() {
        session?.leave()
        withAnimation { session = nil }
    }
}

/// The board, the floating HUD and power-up bar, and the cards between stages.
private struct MemBloxPlayView: View {
    let session: MemBloxSession
    let hapticsEnabled: Bool
    let playAgain: () -> Void
    let changeDifficulty: () -> Void

    private var game: MemBloxGame { session.game }
    private var isCovered: Bool { session.isPaused || game.phase != .playing }

    var body: some View {
        VStack(spacing: 12) {
            hud
            MemBloxBoard(session: session, isCovered: isCovered)
                .blur(radius: isCovered ? 12 : 0)
                .allowsHitTesting(!isCovered)
            powerUpBar
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .overlay { overlayCard }
        .animation(.snappy, value: session.isPaused)
        .animation(.snappy, value: game.phase)
        .sensoryFeedback(trigger: session.flips) { _, _ in hapticsEnabled ? .selection : nil }
        .sensoryFeedback(trigger: session.matches) { _, _ in hapticsEnabled ? .success : nil }
        .sensoryFeedback(trigger: session.misses) { _, _ in hapticsEnabled ? .error : nil }
        .sensoryFeedback(trigger: session.isFinished) { _, finished in
            hapticsEnabled && finished ? .warning : nil
        }
    }

    private var hud: some View {
        GlassEffectContainer {
            HStack(spacing: 8) {
                HUDStat(title: "Score", value: game.score.formatted())
                    .glassEffect()
                HUDStat(title: "Stage", value: "\(game.stage)")
                    .glassEffect()
                HUDStat(title: "Pairs", value: "\(game.pairsInStage)/\(MemBloxGame.pairsPerStage)")
                    .glassEffect()
                HUDStat(title: "Combo", value: game.combo > 1 ? "×\(game.combo)" : "–")
                    .glassEffect(.regular.tint(game.combo > 1 ? .orange.opacity(0.4) : .clear))
            }
        }
        .animation(.snappy, value: game.score)
    }

    private var powerUpBar: some View {
        GlassEffectContainer {
            HStack(spacing: 10) {
                ForEach(MemBloxGame.PowerUp.allCases) { powerUp in
                    let count = game.powerUps[powerUp] ?? 0
                    Button {
                        session.use(powerUp)
                    } label: {
                        VStack(spacing: 2) {
                            HStack(spacing: 4) {
                                Image(systemName: powerUp.systemImage)
                                Text(count, format: .number).monospacedDigit()
                            }
                            .font(.headline)
                            Text(powerUp.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .tint(powerUp == .freeze && session.freezeRemaining > 0 ? .cyan : nil)
                    .disabled(count == 0 || session.isPaused || game.phase != .playing)
                    .accessibilityLabel(powerUp.title)
                    .accessibilityValue(Text("\(count) remaining"))
                }
            }
        }
        .controlSize(.large)
    }

    @ViewBuilder
    private var overlayCard: some View {
        if session.isPaused {
            GameCard(systemImage: "pause.circle.fill", tint: Game.memBlox.tint, title: "Paused",
                     message: Text("The tiles stop falling until you come back.")) {
                Button("Resume", systemImage: "play.fill") { session.resume() }
                    .buttonStyle(.glassProminent)
                    .tint(Game.memBlox.buttonTint)
            }
        } else {
            switch game.phase {
            case .playing:
                EmptyView()
            case .stageCleared(let bonus):
                GameCard(systemImage: "star.circle.fill", tint: .yellow, title: "Stage \(game.stage) Cleared",
                         message: Text("+\(bonus, format: .number) bonus. Tiles fall faster from here, and each power-up gets one more use.")) {
                    Button("Stage \(game.stage + 1)", systemImage: "arrow.right") { session.nextStage() }
                        .buttonStyle(.glassProminent)
                        .tint(Game.memBlox.buttonTint)
                }
            case .gameOver, .victory:
                GameCard(
                    systemImage: game.phase == .victory ? "trophy.fill" : "square.stack.3d.up.slash.fill",
                    tint: game.phase == .victory ? .yellow : Game.memBlox.tint,
                    title: game.phase == .victory ? "You Won!" : "Game Over",
                    message: Text("\(game.score, format: .number) points · stage \(game.stage) · rank \(game.rank)\nBest combo ×\(game.bestCombo) · \(game.accuracy, format: .percent.precision(.fractionLength(0))) accuracy")
                ) {
                    Button("Play Again", systemImage: "arrow.clockwise", action: playAgain)
                        .buttonStyle(.glassProminent)
                        .tint(Game.memBlox.buttonTint)
                    Button("Change Difficulty", action: changeDifficulty)
                        .buttonStyle(.glass)
                }
            }
        }
    }
}

/// The columns of tiles. Tiles are placed by row and column, so gravity animates as a fall.
private struct MemBloxBoard: View {
    let session: MemBloxSession
    /// A card is showing over the board, so its tiles are hidden from VoiceOver.
    let isCovered: Bool

    var body: some View {
        let game = session.game
        let columns = game.difficulty.columns
        let rows = game.difficulty.rows
        GeometryReader { geometry in
            let spacing: CGFloat = 5
            let side = min(
                (geometry.size.width - spacing * CGFloat(columns - 1)) / CGFloat(columns),
                (geometry.size.height - spacing * CGFloat(rows - 1)) / CGFloat(rows)
            )
            let boardWidth = side * CGFloat(columns) + spacing * CGFloat(columns - 1)
            let boardHeight = side * CGFloat(rows) + spacing * CGFloat(rows - 1)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 16)
                    .fill(game.fill > 0.75 ? Color.red.opacity(0.12) : Color(.secondarySystemGroupedBackground))
                    .padding(-6)
                    .animation(.easeInOut, value: game.fill > 0.75)
                ForEach(game.tiles) { tile in
                    TileView(tile: tile, hinted: game.hintedIDs.contains(tile.id), side: side) {
                        session.tap(tile)
                    }
                    .accessibilityHidden(isCovered)
                    .position(
                        x: CGFloat(tile.column) * (side + spacing) + side / 2,
                        y: CGFloat(tile.row) * (side + spacing) + side / 2
                    )
                    .transition(.offset(y: -boardHeight).combined(with: .opacity))
                }
            }
            .frame(width: boardWidth, height: boardHeight)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(duration: 0.45, bounce: 0.2), value: game.tiles)
        }
        .padding(6)
    }
}

private struct TileView: View {
    let tile: MemBloxGame.Tile
    let hinted: Bool
    let side: CGFloat
    let action: () -> Void

    private var showsSymbol: Bool { tile.isFaceUp || tile.isPeeking }

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: side * 0.22)
                    .fill(showsSymbol
                          ? AnyShapeStyle(Color(.systemBackground))
                          : AnyShapeStyle(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing)))
                if showsSymbol {
                    Text(tile.symbol)
                        .font(.system(size: side * 0.6))
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: side * 0.22)
                    .strokeBorder(borderColor, lineWidth: tile.isFaceUp || hinted ? 3 : 0)
            }
            .frame(width: side, height: side)
            .scaleEffect(tile.isFaceUp ? 1.06 : 1)
            .animation(.snappy(duration: 0.2), value: showsSymbol)
            .animation(.snappy(duration: 0.2), value: tile.isFaceUp)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showsSymbol ? Text(Self.spokenName(of: tile.symbol)) : Text("Face-down tile"))
        .accessibilityValue(hinted ? Text("Hinted pair, column \(tile.column + 1)") : Text("Column \(tile.column + 1)"))
        .accessibilityAddTraits(tile.isFaceUp ? .isSelected : [])
    }

    private var borderColor: Color {
        tile.isFaceUp ? .orange : (hinted ? .yellow : .clear)
    }

    /// "grinning face" from 😀, for VoiceOver.
    static func spokenName(of symbol: String) -> String {
        symbol.unicodeScalars.first?.properties.name?.lowercased() ?? symbol
    }
}

#Preview {
    NavigationStack { MemBloxScreen() }
        .environment(ScoreRepository.preview())
}

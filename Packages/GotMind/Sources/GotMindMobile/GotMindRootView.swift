import SwiftUI
import GotMindModel
import GotMindData
import GotMindGames
import GotMindLearn
import GotMindCalm
import GotMindSettings

/// Typed navigation destinations.
public enum GotMindRoute: String, Hashable {
    case games
    case learn
    case zen
    case settings
}

/// Root of the GotMind app: the front page plus a single typed back stack.
public struct GotMindRootView: View {
    @State private var path: [GotMindRoute] = []
    @State private var scores: ScoreRepository
    @State private var zen: ZenRepository
    @State private var learn: LearnRepository
    @State private var zenAudio = ZenAudio()
    private let isTemporary: Bool

    /// - Parameter store: The app's one SwiftData store, shared by scores, Zen and Learn.
    public init(store: GotMindStore? = nil) {
        var store = store ?? GotMindStore()
        var sampleData = false
        var startRoute: GotMindRoute?
        #if DEBUG
        // Screenshot switches, read from launch arguments or the environment
        // (`simctl launch` passes `SIMCTL_CHILD_` variables). Never in Release builds.
        let environment = ProcessInfo.processInfo.environment
        let arguments = ProcessInfo.processInfo.arguments
        if environment["GotMindSampleData"] == "1" || arguments.contains("-GotMindSampleData") {
            store = GotMindStore(inMemory: true)
            sampleData = true
        }
        startRoute = environment["GotMindScreen"].flatMap(GotMindRoute.init(rawValue:))
        #endif
        let scores = ScoreRepository(store: store)
        let zen = ZenRepository(store: store)
        let learn = LearnRepository(store: store)
        #if DEBUG
        if sampleData { Self.addSamples(scores: scores, zen: zen, learn: learn) }
        #endif
        _scores = State(initialValue: scores)
        _zen = State(initialValue: zen)
        _learn = State(initialValue: learn)
        _path = State(initialValue: startRoute.map { [$0] } ?? [])
        isTemporary = store.isTemporary
    }

    init(scores: ScoreRepository, zen: ZenRepository, learn: LearnRepository) {
        _scores = State(initialValue: scores)
        _zen = State(initialValue: zen)
        _learn = State(initialValue: learn)
        isTemporary = false
    }

    public var body: some View {
        NavigationStack(path: $path) {
            FrontPageScreen { path.append($0) }
                .navigationDestination(for: GotMindRoute.self) { route in
                    switch route {
                    case .games: GamesScreen()
                    case .learn: LearnScreen()
                    case .zen: CalmScreen()
                    case .settings: SettingsScreen(isTemporary: isTemporary)
                    }
                }
        }
        .environment(scores)
        .environment(zen)
        .environment(learn)
        .environment(zenAudio)
        .onChange(of: path) { _, path in
            // Zen sounds play while you're anywhere in Zen, and stop when you leave it.
            if !path.contains(.zen) { zenAudio.shutDown() }
        }
        .alert(problemTitle, isPresented: showingProblem) {
            Button("OK") {}
        } message: {
            Text(problemMessage)
        }
    }

    /// The most important storage problem any repository has reported.
    private var problem: StorageProblem? {
        let all = [scores.problem, zen.problem, learn.problem]
        return all.contains(.couldNotOpen) ? .couldNotOpen : all.compactMap(\.self).first
    }

    private var showingProblem: Binding<Bool> {
        Binding {
            problem != nil
        } set: { showing in
            if !showing {
                scores.problem = nil
                zen.problem = nil
                learn.problem = nil
            }
        }
    }

    private var problemTitle: LocalizedStringKey {
        problem == .couldNotOpen ? "Couldn't Open Your Saved Data" : "Couldn't Save"
    }

    private var problemMessage: LocalizedStringKey {
        problem == .couldNotOpen
            ? "GotMind couldn't open your scores, Zen sessions and learning progress. They haven't been deleted. Until you restart GotMind, anything new won't be kept. If this keeps happening, email Developer@ZoeWave.com."
            : "Your last change couldn't be saved. Your device may be low on storage."
    }

    #if DEBUG
    /// Sample scores, sessions and progress for screenshots.
    private static func addSamples(scores: ScoreRepository, zen: ZenRepository, learn: LearnRepository) {
        let day: TimeInterval = 86_400
        let now = Date.now
        scores.record(GameScore(game: .memBlox, points: 2_480, date: now.addingTimeInterval(-day), stage: 8, rank: "S"))
        scores.record(GameScore(game: .memBlox, points: 1_920, date: now.addingTimeInterval(-3 * day), stage: 7, rank: "A"))
        scores.record(GameScore(game: .memBlox, points: 1_250, date: now.addingTimeInterval(-5 * day), stage: 6, rank: "A"))
        scores.record(GameScore(game: .memBlox, points: 980, date: now.addingTimeInterval(-6 * day), stage: 5, rank: "B"))
        scores.record(GameScore(game: .memBlox, points: 410, date: now.addingTimeInterval(-8 * day), stage: 3, rank: "C"))
        scores.record(GameScore(game: .mindWave, points: 1_340, date: now.addingTimeInterval(-2 * day), stage: 9))
        scores.record(GameScore(game: .mindWave, points: 860, date: now.addingTimeInterval(-4 * day), stage: 6))
        scores.record(GameScore(game: .mindWave, points: 520, date: now.addingTimeInterval(-7 * day), stage: 4))
        zen.record(ZenSession(activity: .meditation, title: "A Moment of Calm", date: now.addingTimeInterval(-3_600), duration: 600))
        zen.record(ZenSession(activity: .breathing, title: "Relaxing", date: now.addingTimeInterval(-day), duration: 300))
        zen.record(ZenSession(activity: .quietTime, title: "Quiet Time", date: now.addingTimeInterval(-2 * day), duration: 900))
        zen.record(ZenSession(activity: .mindfulness, title: "5-4-3-2-1", date: now.addingTimeInterval(-3 * day), duration: 240))
        for (offset, id) in ["solar_system", "stars_born", "neurons", "memory", "ocean_tides"].enumerated() {
            learn.answer(id, correctly: id != "neurons")
            learn.finish(id, at: now.addingTimeInterval(-Double(4 - offset) * day))
        }
        learn.toggleSaved("black_holes")
        learn.toggleSaved("japanese_chado")
    }
    #endif
}

/// Front page: Games, Learn and Zen, and a glance at today.
struct FrontPageScreen: View {
    let navigate: (GotMindRoute) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let wide = sizeClass == .regular
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: wide ? 3 : 1), spacing: 16) {
                    FeatureCard(
                        title: "Games",
                        subtitle: "MemBlox and MindWave brain training",
                        systemImage: "gamecontroller.fill",
                        palette: colorScheme == .dark ? .gamesDark : .gamesLight
                    ) { navigate(.games) }
                    FeatureCard(
                        title: "Learn",
                        subtitle: "Short lessons, learning paths and a word a day",
                        systemImage: "book.fill",
                        palette: colorScheme == .dark ? .learnDark : .learnLight
                    ) { navigate(.learn) }
                    FeatureCard(
                        title: "Zen",
                        subtitle: "Breathing, meditation and soundscapes",
                        systemImage: "leaf.fill",
                        palette: colorScheme == .dark ? .zenDark : .zenLight
                    ) { navigate(.zen) }
                }
                TodaySection(columns: wide ? 4 : 2, navigate: navigate)
                    .padding(.top, 12)
            }
            .padding()
        }
        .navigationTitle("GotMind")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Settings", systemImage: "gearshape") { navigate(.settings) }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "brain.head.profile")
                .font(.title)
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(Color(hex: colorScheme == .dark ? 0x15803D : 0x16A34A), in: .circle)
                .accessibilityHidden(true)
            Text("Train, learn and unwind.")
                .font(.title3.weight(.semibold))
            Spacer()
        }
        .padding(.bottom, 8)
    }
}

/// Today at a glance: the lesson and word of the day, best score and Zen minutes.
private struct TodaySection: View {
    let columns: Int
    let navigate: (GotMindRoute) -> Void
    @Environment(ScoreRepository.self) private var scores
    @Environment(ZenRepository.self) private var zen
    @Environment(LearnRepository.self) private var learn

    var body: some View {
        let library = LearnLibrary.bundled
        let today = Date.now
        let lesson = library.lessonOfTheDay(today)
        let word = library.wordOfTheDay(today)
        let best = Game.allCases.compactMap { scores.best(for: $0) }.max { $0.points < $1.points }
        let suggestion = Meditation.suggestion(for: today)

        VStack(alignment: .leading, spacing: 12) {
            Text("Today")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
                if let lesson {
                    GlanceTile(label: "Today's Lesson", value: lesson.title,
                               detail: learn.isFinished(lesson.id) ? "Finished" : "\(lesson.minutes) min read",
                               systemImage: "book.fill", tint: Color(hex: 0x059669)) { navigate(.learn) }
                }
                if let word {
                    GlanceTile(label: "Word of the Day", value: word.word, detail: "\(word.partOfSpeech)",
                               systemImage: "character.book.closed.fill", tint: .purple) { navigate(.learn) }
                }
                if let best {
                    GlanceTile(label: "Best Score", value: best.points.formatted(), detail: "\(best.game.title)",
                               systemImage: "trophy.fill", tint: .orange) { navigate(.games) }
                } else {
                    GlanceTile(label: "Games", value: String(localized: "Play MemBlox"), detail: "Set your first score",
                               systemImage: "gamecontroller.fill", tint: .orange) { navigate(.games) }
                }
                GlanceTile(label: "Zen", value: suggestion.title,
                           detail: zen.stats.totalMinutes > 0
                               ? "^[\(zen.stats.totalMinutes) mindful minute](inflect: true)"
                               : "^[\(suggestion.minutes) minute](inflect: true) meditation",
                           systemImage: "leaf.fill", tint: Color(hex: 0x6366F1)) { navigate(.zen) }
            }
        }
    }
}

private struct GlanceTile: View {
    let label: LocalizedStringKey
    let value: String
    let detail: LocalizedStringKey
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Label(label, systemImage: systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                Text(value)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.fill.quinary, in: .rect(cornerRadius: 18))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// GotMind brand colors for the front-page cards, in light and dark variants.
struct CardPalette {
    let background: Color
    let border: Color
    let iconBackground: Color
    let iconTint: Color
    let subtitle: Color

    static let gamesLight = CardPalette(background: Color(hex: 0xFFF8F2), border: Color(hex: 0xFFE0B2),
                                        iconBackground: Color(hex: 0xFFB74D), iconTint: Color(hex: 0x4E2600),
                                        subtitle: Color(hex: 0xE65100))
    static let gamesDark = CardPalette(background: Color(hex: 0x2A1B0E), border: Color(hex: 0x4A2A0C),
                                       iconBackground: Color(hex: 0x6E3B00), iconTint: Color(hex: 0xFFE082),
                                       subtitle: Color(hex: 0xFFB74D))
    static let learnLight = CardPalette(background: Color(hex: 0xECFDF5), border: Color(hex: 0xA7F3D0),
                                        iconBackground: Color(hex: 0xD1FAE5), iconTint: Color(hex: 0x047857),
                                        subtitle: Color(hex: 0x059669))
    static let learnDark = CardPalette(background: Color(hex: 0x064E3B), border: Color(hex: 0x047857),
                                       iconBackground: Color(hex: 0x022C22), iconTint: Color(hex: 0x6EE7B7),
                                       subtitle: Color(hex: 0xA7F3D0))
    static let zenLight = CardPalette(background: Color(hex: 0xEEF2FF), border: Color(hex: 0xC7D2FE),
                                      iconBackground: Color(hex: 0x6366F1), iconTint: .white,
                                      subtitle: Color(hex: 0x4338CA))
    static let zenDark = CardPalette(background: Color(hex: 0x1E1B4B), border: Color(hex: 0x312E81),
                                     iconBackground: Color(hex: 0x4338CA), iconTint: Color(hex: 0xE0E7FF),
                                     subtitle: Color(hex: 0xA5B4FC))
}

struct FeatureCard: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let systemImage: String
    let palette: CardPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(palette.iconTint)
                    .frame(width: 52, height: 52)
                    .background(palette.iconBackground, in: .rect(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title3.weight(.bold)).foregroundStyle(.primary)
                    Text(subtitle).font(.subheadline).foregroundStyle(palette.subtitle)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.background, in: .rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(palette.border))
        }
        .buttonStyle(.plain)
    }
}

extension Color {
    /// Creates a color from a 0xRRGGBB value.
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

#Preview {
    GotMindRootView(scores: .preview(), zen: .preview(), learn: .preview())
}

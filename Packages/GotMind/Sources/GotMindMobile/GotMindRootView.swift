import SwiftUI
import GotMindData
import GotMindGames
import GotMindLearn
import GotMindCalm
import GotMindSettings

/// Typed navigation destinations.
public enum GotMindRoute: Hashable {
    case games
    case learn
    case zen
    case settings
}

/// Root of the GotMind iPhone app: the front page plus a single typed back stack.
public struct GotMindRootView: View {
    @State private var path: [GotMindRoute] = []
    @State private var scores: ScoreRepository
    @State private var zen: ZenRepository
    @State private var zenAudio = ZenAudio()

    /// - Parameter store: The app's one SwiftData store, shared by scores and Zen history.
    public init(store: GotMindStore = GotMindStore()) {
        _scores = State(initialValue: ScoreRepository(store: store))
        _zen = State(initialValue: ZenRepository(store: store))
    }

    init(scores: ScoreRepository, zen: ZenRepository) {
        _scores = State(initialValue: scores)
        _zen = State(initialValue: zen)
    }

    public var body: some View {
        NavigationStack(path: $path) {
            FrontPageScreen { path.append($0) }
                .navigationDestination(for: GotMindRoute.self) { route in
                    switch route {
                    case .games: GamesScreen()
                    case .learn: LearnScreen()
                    case .zen: CalmScreen()
                    case .settings: SettingsScreen()
                    }
                }
        }
        .environment(scores)
        .environment(zen)
        .environment(zenAudio)
        .onChange(of: path) { _, path in
            // Zen sounds play while you're anywhere in Zen, and stop when you leave it.
            if !path.contains(.zen) { zenAudio.shutDown() }
        }
    }
}

/// Front page with Games, Learn and Zen cards.
struct FrontPageScreen: View {
    let navigate: (GotMindRoute) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                FeatureCard(
                    title: "Games",
                    subtitle: "MemBlox and MindWave brain training",
                    systemImage: "gamecontroller.fill",
                    palette: colorScheme == .dark ? .gamesDark : .gamesLight
                ) { navigate(.games) }
                FeatureCard(
                    title: "Learn",
                    subtitle: "Short lessons and learning paths",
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
            Text("Train, learn and unwind.")
                .font(.title3.weight(.semibold))
            Spacer()
        }
        .padding(.bottom, 8)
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
            .frame(maxWidth: .infinity)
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
    GotMindRootView(scores: .preview(), zen: .preview())
}

import SwiftUI
import GotMindModel
import GotMindData

/// Zen home: today's suggestion and the ways to unwind.
///
/// Expects a `ZenAudio` in the environment. The root view owns it, so soundscapes keep playing
/// while you move between Zen screens, and stops it when you leave Zen.
public struct CalmScreen: View {
    @State private var showingSoundscapes = false

    public init() {}

    public var body: some View {
        ZenHome(openSoundscapes: { showingSoundscapes = true })
            .navigationDestination(isPresented: $showingSoundscapes) { SoundscapesScreen() }
    }
}

private struct ZenHome: View {
    let openSoundscapes: () -> Void
    @Environment(ZenAudio.self) private var audio
    @Environment(ZenRepository.self) private var history

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        let suggestion = Meditation.suggestion(for: .now)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Find your calm.")
                        .font(.largeTitle.bold())
                    Text("Take a moment for yourself.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

                NavigationLink {
                    MeditationPlayerScreen(meditation: suggestion)
                } label: {
                    SuggestionCard(meditation: suggestion)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Explore Zen").font(.title2.bold())
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(CalmActivity.allCases) { activity in
                            NavigationLink {
                                destination(for: activity)
                            } label: {
                                ActivityTile(title: activity.title, subtitle: activity.subtitle,
                                             systemImage: activity.systemImage)
                            }
                            .buttonStyle(.plain)
                        }
                        NavigationLink {
                            ZenProgressScreen()
                        } label: {
                            ActivityTile(title: String(localized: "Progress"),
                                         subtitle: String(AttributedString(localized: "^[\(history.stats.totalMinutes) minute](inflect: true) so far").characters),
                                         systemImage: "chart.bar")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Zen")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if audio.isPlaying {
                NowPlayingBar(open: openSoundscapes)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: audio.isPlaying)
    }

    @ViewBuilder
    private func destination(for activity: CalmActivity) -> some View {
        switch activity {
        case .breathing: BreathingScreen()
        case .meditation: MeditationsScreen()
        case .soundscapes: SoundscapesScreen()
        case .quietTime: QuietTimeScreen()
        case .mindfulness: MindfulnessScreen()
        }
    }
}

private struct SuggestionCard: View {
    let meditation: Meditation

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TODAY'S SUGGESTION")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.8))
            Text(meditation.title)
                .font(.title.bold())
            Text(meditation.summary)
                .foregroundStyle(.white.opacity(0.9))
            Label {
                Text("^[\(meditation.minutes) minute](inflect: true)")
            } icon: {
                Image(systemName: "play.circle.fill")
            }
                .font(.headline)
                .padding(.top, 4)
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ZenPalette.sessionBackground, in: .rect(cornerRadius: 24))
        .overlay(alignment: .topTrailing) {
            Image(systemName: meditation.category.systemImage)
                .font(.system(size: 64))
                .foregroundStyle(.white.opacity(0.12))
                .padding(16)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Starts a guided meditation"))
    }
}

private struct ActivityTile: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(ZenPalette.accent)
                .frame(width: 44, height: 44)
                .background(ZenPalette.accent.opacity(0.12), in: .rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
        .background(.background.secondary, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { CalmScreen() }
        .environment(ZenAudio())
        .environment(ZenRepository.preview())
}

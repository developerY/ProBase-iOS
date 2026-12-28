import SwiftUI
import GotMindModel
import GotMindData
import CoreUI

/// Game picker with best scores.
public struct GamesScreen: View {
    @Environment(ScoreRepository.self) private var scores

    public init() {}

    public var body: some View {
        List {
            Section {
                ForEach(Game.allCases) { game in
                    NavigationLink {
                        ComingSoonView(LocalizedStringKey(game.title))
                            .navigationTitle(game.title)
                    } label: {
                        GameRow(game: game, best: scores.best(for: game))
                    }
                }
            }
            Section {
                NavigationLink {
                    LeaderboardScreen()
                } label: {
                    Label("Leaderboard", systemImage: "trophy")
                }
            }
        }
        .navigationTitle("Games")
    }
}

private struct GameRow: View {
    let game: Game
    let best: GameScore?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: game.systemImage)
                .font(.title2)
                .foregroundStyle(.orange)
                .frame(width: 44, height: 44)
                .background(.orange.opacity(0.15), in: .rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(game.title).font(.headline)
                Text(game.subtitle).font(.subheadline).foregroundStyle(.secondary)
                if let best {
                    Text("Best: \(best.points)").font(.caption).foregroundStyle(.orange)
                }
            }
        }
    }
}

/// All recorded scores, highest first.
public struct LeaderboardScreen: View {
    @Environment(ScoreRepository.self) private var scores

    public init() {}

    public var body: some View {
        Group {
            if scores.scores.isEmpty {
                ContentUnavailableView("No Scores Yet", systemImage: "trophy",
                                       description: Text("Play a game to see your scores here."))
            } else {
                List(scores.scores) { score in
                    LabeledContent {
                        Text(score.points, format: .number).monospacedDigit()
                    } label: {
                        Text(score.game.title)
                        Text(score.date, format: .dateTime.day().month().year())
                    }
                }
            }
        }
        .navigationTitle("Leaderboard")
    }
}

#Preview {
    NavigationStack { GamesScreen() }
        .environment(ScoreRepository.preview())
}

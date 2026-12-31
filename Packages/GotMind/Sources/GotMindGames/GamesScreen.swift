import SwiftUI
import GotMindModel
import GotMindData

/// Game picker with best scores.
public struct GamesScreen: View {
    @Environment(ScoreRepository.self) private var scores

    public init() {}

    public var body: some View {
        List {
            Section {
                ForEach(Game.allCases) { game in
                    NavigationLink {
                        switch game {
                        case .memBlox: MemBloxScreen()
                        case .mindWave: MindWaveScreen()
                        }
                    } label: {
                        GameRow(game: game, best: scores.best(for: game))
                    }
                }
            }
            Section {
                NavigationLink {
                    HallOfFameScreen()
                } label: {
                    Label("Hall of Fame", systemImage: "trophy")
                }
            }
        }
        .navigationTitle("Games")
    }
}

extension Game {
    /// For text and icons: darker in light mode so it stays readable on white.
    var tint: Color {
        switch self {
        case .memBlox: Color(light: UIColor(red: 0.75, green: 0.33, blue: 0, alpha: 1), dark: .systemOrange)
        case .mindWave: Color(light: UIColor(red: 0.5, green: 0.2, blue: 0.75, alpha: 1), dark: .systemPurple)
        }
    }

    /// For filled buttons with white text, in both modes.
    var buttonTint: Color {
        switch self {
        case .memBlox: Color(red: 0.75, green: 0.33, blue: 0)
        case .mindWave: Color(red: 0.5, green: 0.2, blue: 0.75)
        }
    }
}

extension Color {
    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: dynamicColor(light: light, dark: dark))
    }
}

/// A color that switches between light and dark values.
///
/// The UI modules default to the main actor, but UIKit can ask for the color from SwiftUI's
/// render thread. Building the provider in a `nonisolated` function keeps it free of main-actor
/// checks, which would otherwise crash the app.
private nonisolated func dynamicColor(light: UIColor, dark: UIColor) -> UIColor {
    UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light }
}

private struct GameRow: View {
    let game: Game
    let best: GameScore?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: game.systemImage)
                .font(.title2)
                .foregroundStyle(game.tint)
                .frame(width: 44, height: 44)
                .background(game.tint.opacity(0.15), in: .rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(game.title).font(.headline)
                Text(game.subtitle).font(.subheadline).foregroundStyle(.secondary)
                if let best {
                    Text("Best: \(best.points, format: .number)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(game.tint)
                }
            }
        }
    }
}

/// Each game's top ten, with medals for the top three.
public struct HallOfFameScreen: View {
    @Environment(ScoreRepository.self) private var scores
    @State private var game: Game = .memBlox
    @State private var confirmingClear = false

    public init() {}

    public var body: some View {
        let top = scores.top(for: game)
        List {
            Section {
                Picker("Game", selection: $game) {
                    ForEach(Game.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            if top.isEmpty {
                ContentUnavailableView("No Scores Yet", systemImage: "trophy",
                                       description: Text("Finish a game of \(game.title) to see it here."))
                    .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(Array(top.enumerated()), id: \.element.id) { place, score in
                        ScoreRow(place: place + 1, score: score, tint: game.tint)
                    }
                }
            }
        }
        .navigationTitle("Hall of Fame")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Clear Scores", systemImage: "trash") { confirmingClear = true }
                    .disabled(top.isEmpty)
                    .confirmationDialog("Clear all \(game.title) scores?", isPresented: $confirmingClear,
                                        titleVisibility: .visible) {
                        Button("Clear Scores", role: .destructive) { scores.clear(game) }
                    } message: {
                        Text("This can't be undone.")
                    }
            }
        }
    }
}

private struct ScoreRow: View {
    let place: Int
    let score: GameScore
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            placeBadge
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(score.points, format: .number)
                    .font(.headline.monospacedDigit())
                Text(details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let rank = score.rank {
                Text(rank)
                    .font(.title3.bold())
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                    .background(tint.opacity(0.15), in: .circle)
                    .accessibilityLabel(Text("Rank \(rank)"))
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var placeBadge: some View {
        if let medal = medalColor {
            Image(systemName: "medal.fill")
                .font(.title2)
                .foregroundStyle(medal)
                .accessibilityLabel(Text("Place \(place)"))
        } else {
            Text("\(place)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text("Place \(place)"))
        }
    }

    private var medalColor: Color? {
        switch place {
        case 1: Color(red: 0.95, green: 0.75, blue: 0.1)
        case 2: Color(white: 0.65)
        case 3: Color(red: 0.75, green: 0.48, blue: 0.25)
        default: nil
        }
    }

    private var details: String {
        let date = score.date.formatted(.dateTime.day().month(.abbreviated).year())
        if let stage = score.stage {
            return String(localized: "Stage \(stage) · \(date)")
        }
        return date
    }
}

#Preview {
    NavigationStack { GamesScreen() }
        .environment(ScoreRepository.preview())
}

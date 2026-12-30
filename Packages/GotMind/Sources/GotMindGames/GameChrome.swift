import SwiftUI

/// One value in a game's floating heads-up display.
struct HUDStat: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        VStack(spacing: 0) {
            Text(value)
                .font(.headline.monospacedDigit())
                .contentTransition(.numericText())
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 52)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// The card shown over the board between stages and at the end of a game.
struct GameCard<Actions: View>: View {
    let systemImage: String
    let tint: Color
    let title: LocalizedStringKey
    let message: Text
    /// Over the board, VoiceOver stays on the card. Set `false` when the card sits beside the board.
    var isModal = true
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(tint)
                .symbolEffect(.bounce, options: .nonRepeating)
            Text(title)
                .font(.title.bold())
            message
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            VStack(spacing: 10) { actions }
                .controlSize(.large)
                .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: 340)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        // VoiceOver stays on the card, not the board behind it.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isModal ? .isModal : [])
        .padding()
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }
}

extension View {
    /// Calls `pause` when the app leaves the foreground: a game shouldn't run on while you're away.
    func pausesInBackground(_ pause: @escaping () -> Void) -> some View {
        modifier(BackgroundPause(pause: pause))
    }
}

private struct BackgroundPause: ViewModifier {
    let pause: () -> Void
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.onChange(of: scenePhase) { _, phase in
            if phase != .active { pause() }
        }
    }
}

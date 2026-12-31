import SwiftUI
import UIKit
import GotMindModel

/// Zen's indigo palette, matching its card on the front page.
enum ZenPalette {
    static let accent = Color(light: UIColor(red: 0.26, green: 0.22, blue: 0.79, alpha: 1),   // #4338CA
                              dark: UIColor(red: 0.65, green: 0.71, blue: 0.99, alpha: 1))    // #A5B4FC
    /// For filled buttons with white text.
    static let button = Color(red: 0.31, green: 0.27, blue: 0.9)                                // #4F46E5

    /// The deep, calm background behind a running session.
    static let sessionBackground = LinearGradient(
        colors: [Color(red: 0.07, green: 0.07, blue: 0.2), Color(red: 0.12, green: 0.11, blue: 0.29)],
        startPoint: .top, endPoint: .bottom
    )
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

/// Elapsed time that can pause. Based on the wall clock, so it stays right while the app is in
/// the background.
struct ZenClock: Equatable {
    private var startedAt: Date?
    private var banked: TimeInterval = 0

    var isRunning: Bool { startedAt != nil }

    func elapsed(at now: Date = .now) -> TimeInterval {
        banked + (startedAt.map { now.timeIntervalSince($0) } ?? 0)
    }

    mutating func start(at now: Date = .now) {
        if startedAt == nil { startedAt = now }
    }

    mutating func pause(at now: Date = .now) {
        banked = elapsed(at: now)
        startedAt = nil
    }
}

/// "4:05" for a countdown.
func clockText(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds.rounded(.up)))
    return String(format: "%d:%02d", total / 60, total % 60)
}

extension View {
    /// Keeps the screen on while a session runs, so it isn't interrupted by auto-lock.
    func keepsScreenAwake(_ awake: Bool) -> some View {
        onChange(of: awake, initial: true) { _, awake in
            UIApplication.shared.isIdleTimerDisabled = awake
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

/// Shown when a session finishes: a calm acknowledgement, never a score.
struct SessionDoneCard: View {
    let title: LocalizedStringKey
    let detail: Text
    let done: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 40))
                .foregroundStyle(ZenPalette.accent)
                .symbolEffect(.bounce, options: .nonRepeating)
            Text(title)
                .font(.title2.bold())
            detail
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Done", action: done)
                .buttonStyle(.glassProminent)
                .tint(ZenPalette.button)
                .controlSize(.large)
        }
        .padding(24)
        .frame(maxWidth: 340)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        // VoiceOver stays on the card, not the finished session behind it.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .padding()
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }
}

/// A large, labeled choice in a setup screen: a technique, a duration, a sound.
struct ZenChoice: View {
    let title: String
    var detail: String?
    var systemImage: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.title3)
                        .frame(width: 28)
                        .foregroundStyle(ZenPalette.accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if let detail {
                        Text(detail).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? ZenPalette.accent : Color.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

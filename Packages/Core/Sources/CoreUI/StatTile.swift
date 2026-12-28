import SwiftUI

/// A compact labeled value, used for ride stats and game scores.
public struct StatTile: View {
    private let title: LocalizedStringKey
    private let value: String
    private let systemImage: String

    public init(_ title: LocalizedStringKey, value: String, systemImage: String) {
        self.title = title
        self.value = value
        self.systemImage = systemImage
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.fill.tertiary, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

/// Placeholder for a feature that isn't built yet.
public struct ComingSoonView: View {
    private let feature: LocalizedStringKey

    public init(_ feature: LocalizedStringKey) {
        self.feature = feature
    }

    public var body: some View {
        ContentUnavailableView(
            feature,
            systemImage: "hammer",
            description: Text("This feature is coming soon.")
        )
    }
}

#Preview {
    StatTile("Distance", value: "12.3 km", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
        .padding()
}

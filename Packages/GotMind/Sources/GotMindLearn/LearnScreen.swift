import SwiftUI
import CoreUI

/// Learn hub: Discover, Paths, My Learning and Saved. Lesson content is coming soon.
public struct LearnScreen: View {
    private enum Section: String, CaseIterable, Identifiable {
        case discover, paths, myLearning, saved
        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .discover: "Discover"
            case .paths: "Paths"
            case .myLearning: "My Learning"
            case .saved: "Saved"
            }
        }

        var systemImage: String {
            switch self {
            case .discover: "sparkles"
            case .paths: "point.topleft.down.to.point.bottomright.curvepath"
            case .myLearning: "book"
            case .saved: "bookmark"
            }
        }
    }

    public init() {}

    public var body: some View {
        List(Section.allCases) { section in
            NavigationLink {
                ComingSoonView(section.title)
            } label: {
                Label(section.title, systemImage: section.systemImage)
            }
        }
        .navigationTitle("Learn")
    }
}

#Preview {
    NavigationStack { LearnScreen() }
}

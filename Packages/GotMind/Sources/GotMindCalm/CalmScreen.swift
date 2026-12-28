import SwiftUI
import GotMindModel
import CoreUI

/// Zen hub.
public struct CalmScreen: View {
    public init() {}

    public var body: some View {
        List(CalmActivity.allCases) { activity in
            NavigationLink {
                ComingSoonView(LocalizedStringKey(activity.title))
                    .navigationTitle(activity.title)
            } label: {
                Label(activity.title, systemImage: activity.systemImage)
            }
        }
        .navigationTitle("Zen")
    }
}

#Preview {
    NavigationStack { CalmScreen() }
}

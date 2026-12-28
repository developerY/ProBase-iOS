import SwiftUI
import WidgetKit
import AshBikeLiveActivity

/// Thin extension shell: the Live Activity UI lives in the AshBikeLiveActivity package module.
@main
struct AshBikeWidgetsBundle: WidgetBundle {
    var body: some Widget {
        RideLiveActivityWidget()
    }
}

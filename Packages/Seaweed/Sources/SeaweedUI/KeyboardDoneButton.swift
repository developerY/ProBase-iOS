import SwiftUI

/// A Done button above the keyboard. The decimal pad has no return key, so without this
/// there's no obvious way to put the keyboard away.
public struct KeyboardDoneButton: ToolbarContent {
    public init() {}

    public var body: some ToolbarContent {
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Done") {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
            .fontWeight(.semibold)
        }
    }
}

/// Runs `focus` once a sheet has finished presenting.
///
/// Focusing a field in `onAppear`, while the sheet is still animating in, raises the keyboard
/// without its toolbar, so the Done button never appears.
public func focusAfterPresentation(_ focus: @MainActor () -> Void) async {
    try? await Task.sleep(for: .milliseconds(450))
    guard !Task.isCancelled else { return }
    focus()
}

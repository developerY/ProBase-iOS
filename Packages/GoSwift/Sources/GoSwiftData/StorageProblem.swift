/// Storage failures that could lose someone's log, so the UI must tell them.
public enum StorageProblem: Equatable, Sendable {
    /// The saved log couldn't be opened. GoSwift is using a temporary store until it restarts.
    case couldNotOpen
    /// A change couldn't be saved.
    case couldNotSave
}

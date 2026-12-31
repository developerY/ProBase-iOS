/// Storage failures that could lose someone's scores, sessions or progress, so the UI must tell them.
public enum StorageProblem: Equatable, Sendable {
    /// The saved data couldn't be opened. GotMind is using a temporary store until it restarts.
    case couldNotOpen
    /// A change couldn't be saved.
    case couldNotSave
}

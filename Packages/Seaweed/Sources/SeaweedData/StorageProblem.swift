/// Storage failures that could lose someone's entries, so the UI must tell them.
public enum StorageProblem: Equatable, Sendable {
    /// The saved budget couldn't be opened or read. Seaweed is on a temporary store, or shows less
    /// than was saved.
    case couldNotOpen
    /// A change couldn't be saved.
    case couldNotSave
}

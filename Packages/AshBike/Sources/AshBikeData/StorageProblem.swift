/// Storage failures that could lose someone's rides, so the UI must tell them.
public enum StorageProblem: Equatable, Sendable {
    /// The saved rides couldn't be opened or read. AshBike is on a temporary store, or shows fewer
    /// rides than were saved.
    case couldNotOpen
    /// A change couldn't be saved.
    case couldNotSave
}

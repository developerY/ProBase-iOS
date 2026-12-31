/// Storage failures that could lose someone's projects or photos, so the UI must tell them.
public enum StorageProblem: Equatable, Sendable {
    /// The saved projects couldn't be opened or read. PhotoDo is on a temporary store, or shows
    /// fewer projects than were saved.
    case couldNotOpen
    /// A change couldn't be saved.
    case couldNotSave
}

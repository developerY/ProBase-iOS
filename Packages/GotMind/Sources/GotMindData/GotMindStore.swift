import Foundation
import SwiftData

/// The one SwiftData store for everything GotMind saves: game scores and Zen sessions.
///
/// Repositories share it so there's a single database file. New model types are added to
/// `schema`; new attributes are optional so existing stores migrate automatically.
public final class GotMindStore: Sendable {
    let container: ModelContainer
    /// Set if the on-disk store couldn't be opened and an in-memory one is used instead.
    public let openError: String?

    static let schema = Schema([ScoreRecord.self, ZenSessionRecord.self])

    /// - Parameter inMemory: Use `true` for previews and tests.
    public init(inMemory: Bool = false) {
        do {
            container = try ModelContainer(
                for: Self.schema, configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory)
            )
            openError = nil
        } catch {
            // Keep the app usable with an in-memory store and report the failure.
            container = try! ModelContainer(
                for: Self.schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
            openError = error.localizedDescription
        }
    }
}

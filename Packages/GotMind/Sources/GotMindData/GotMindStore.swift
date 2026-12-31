import Foundation
import SwiftData

/// The one SwiftData store for everything GotMind saves: game scores, Zen sessions and
/// learning progress.
///
/// Repositories share it so there's a single database file. New model types are added to
/// `schema`; new attributes are optional so existing stores migrate automatically.
public final class GotMindStore: Sendable {
    let container: ModelContainer
    /// `true` when the saved data couldn't be opened and a temporary, in-memory store is used
    /// instead. Nothing saved now is kept after GotMind closes, and the saved data isn't touched.
    public let isTemporary: Bool

    static let schema = Schema([ScoreRecord.self, ZenSessionRecord.self, LessonProgressRecord.self])

    /// - Parameters:
    ///   - inMemory: Use `true` for previews and tests.
    ///   - url: Where to keep the store. `nil` uses the default location; tests pass their own.
    public init(inMemory: Bool = false, url: URL? = nil) {
        let configuration = if let url, !inMemory {
            ModelConfiguration(url: url)
        } else {
            ModelConfiguration(isStoredInMemoryOnly: inMemory)
        }
        do {
            container = try ModelContainer(for: Self.schema, configurations: configuration)
            isTemporary = false
        } catch {
            // Keep the app usable with an in-memory store, and let the repositories report it.
            // An in-memory container has no file to fail on.
            container = try! ModelContainer(for: Self.schema,
                                            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            isTemporary = true
        }
    }
}

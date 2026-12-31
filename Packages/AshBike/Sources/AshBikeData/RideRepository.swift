import Foundation
import Observation
import SwiftData
import AshBikeModel

/// Ride storage used by feature modules.
/// Features depend on this type, never on SwiftData directly.
@MainActor
@Observable
public final class RideRepository {
    public private(set) var rides: [BikeRide] = []
    /// A storage failure the rider should hear about. The UI shows it, then sets it back to `nil`.
    public var problem: StorageProblem?
    /// `true` when the saved rides couldn't be opened and AshBike is running on a temporary,
    /// in-memory store. Rides recorded in this state don't survive quitting the app.
    public private(set) var isTemporary = false

    private let context: ModelContext

    /// - Parameter inMemory: Use `true` for previews and tests.
    public convenience init(inMemory: Bool = false) {
        self.init(inMemory: inMemory, storeURL: nil)
    }

    /// - Parameter storeURL: Where to keep the database; `nil` uses the default location. Tests use
    ///   it to make opening fail.
    init(inMemory: Bool, storeURL: URL?) {
        let configuration = if inMemory {
            ModelConfiguration(isStoredInMemoryOnly: true)
        } else if let storeURL {
            ModelConfiguration(url: storeURL)
        } else {
            ModelConfiguration()
        }
        do {
            let container = try ModelContainer(for: RideRecord.self, configurations: configuration)
            context = ModelContext(container)
        } catch {
            // Keep the app usable on a temporary store, and leave the saved file alone so the rides
            // can come back on a later launch. The UI must tell the rider nothing is being kept.
            let fallback = try! ModelContainer(
                for: RideRecord.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
            context = ModelContext(fallback)
            isTemporary = true
            problem = .couldNotOpen
        }
        reload()
    }

    /// Repository pre-filled with sample rides, for SwiftUI previews.
    public static func preview() -> RideRepository {
        let repository = RideRepository(inMemory: true)
        for ride in BikeRide.samples { repository.save(ride) }
        return repository
    }

    /// - Returns: `false` if the ride couldn't be written to storage.
    @discardableResult
    public func save(_ ride: BikeRide) -> Bool {
        context.insert(RideRecord(ride))
        return persist()
    }

    public func delete(_ ride: BikeRide) {
        let id = ride.id
        do {
            try context.delete(model: RideRecord.self, where: #Predicate { $0.id == id })
        } catch {
            report(.couldNotSave)
        }
        persist()
    }

    @discardableResult
    private func persist() -> Bool {
        defer { reload() }
        do {
            try context.save()
            return true
        } catch {
            report(.couldNotSave)
            return false
        }
    }

    private func reload() {
        let descriptor = FetchDescriptor<RideRecord>(sortBy: [SortDescriptor(\.startTime, order: .reverse)])
        do {
            rides = try context.fetch(descriptor).map(\.ride)
        } catch {
            report(.couldNotOpen)
        }
    }

    /// Records a problem without hiding a more serious one that hasn't been shown yet.
    private func report(_ new: StorageProblem) {
        if problem != .couldNotOpen { problem = new }
    }
}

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
    public private(set) var lastError: String?

    private let context: ModelContext

    /// - Parameter inMemory: Use `true` for previews and tests.
    public init(inMemory: Bool = false) {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        do {
            let container = try ModelContainer(for: RideRecord.self, configurations: configuration)
            context = ModelContext(container)
        } catch {
            // Fall back to memory so the app still launches; surface the problem to the UI.
            let fallback = try! ModelContainer(
                for: RideRecord.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
            context = ModelContext(fallback)
            lastError = error.localizedDescription
        }
        reload()
    }

    /// Repository pre-filled with sample rides, for SwiftUI previews.
    public static func preview() -> RideRepository {
        let repository = RideRepository(inMemory: true)
        BikeRide.samples.forEach(repository.save)
        return repository
    }

    public func save(_ ride: BikeRide) {
        context.insert(RideRecord(ride))
        persist()
    }

    public func delete(_ ride: BikeRide) {
        let id = ride.id
        do {
            try context.delete(model: RideRecord.self, where: #Predicate { $0.id == id })
        } catch {
            lastError = error.localizedDescription
        }
        persist()
    }

    private func persist() {
        do {
            try context.save()
        } catch {
            lastError = error.localizedDescription
        }
        reload()
    }

    private func reload() {
        let descriptor = FetchDescriptor<RideRecord>(sortBy: [SortDescriptor(\.startTime, order: .reverse)])
        do {
            rides = try context.fetch(descriptor).map(\.ride)
        } catch {
            lastError = error.localizedDescription
        }
    }
}

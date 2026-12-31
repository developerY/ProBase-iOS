import Foundation
import Testing
@testable import AshBikeData
import AshBikeModel

@MainActor
struct RideRepositoryTests {
    private func ride(_ minutes: Double = 30) -> BikeRide {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        return BikeRide(startTime: start, endTime: start.addingTimeInterval(minutes * 60),
                        totalDistance: 10_000, averageSpeed: 5.5, maxSpeed: 9)
    }

    @Test func savesAndDeletesRides() {
        let repository = RideRepository(inMemory: true)
        let first = ride()
        #expect(repository.save(first))
        #expect(repository.save(ride(45)))
        #expect(repository.rides.count == 2)

        repository.delete(first)
        #expect(repository.rides.count == 1)
        #expect(repository.problem == nil)
        #expect(!repository.isTemporary)
    }

    @Test func unopenableStoreFallsBackAndReportsIt() throws {
        // A regular file where the database's folder should be makes opening fail.
        let blocker = FileManager.default.temporaryDirectory.appending(path: "ashbike-blocker-\(UUID())")
        try Data("x".utf8).write(to: blocker)
        defer { try? FileManager.default.removeItem(at: blocker) }

        let repository = RideRepository(inMemory: false, storeURL: blocker.appending(path: "AshBike.store"))

        #expect(repository.problem == .couldNotOpen)
        #expect(repository.isTemporary)

        // Still usable, so a ride in progress can finish; the open failure stays the one to show.
        #expect(repository.save(ride()))
        #expect(repository.rides.count == 1)
        #expect(repository.problem == .couldNotOpen)
    }
}

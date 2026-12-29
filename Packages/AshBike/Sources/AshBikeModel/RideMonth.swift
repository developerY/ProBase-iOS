import Foundation

/// Rides from one calendar month, with totals for the section header.
public struct RideMonth: Identifiable, Hashable, Sendable {
    /// The first moment of the month.
    public var start: Date
    /// Newest first.
    public var rides: [BikeRide]

    public var id: Date { start }

    /// Meters.
    public var totalDistance: Double { rides.reduce(0) { $0 + $1.totalDistance } }
    public var totalDuration: Duration { rides.reduce(.zero) { $0 + $1.duration } }

    public init(start: Date, rides: [BikeRide]) {
        self.start = start
        self.rides = rides
    }

    /// Groups rides by the month they started in, newest month and newest ride first.
    public static func group(_ rides: [BikeRide], calendar: Calendar = .current) -> [RideMonth] {
        let byMonth = Dictionary(grouping: rides) { ride in
            calendar.dateInterval(of: .month, for: ride.startTime)?.start ?? ride.startTime
        }
        return byMonth
            .map { RideMonth(start: $0.key, rides: $0.value.sorted { $0.startTime > $1.startTime }) }
            .sorted { $0.start > $1.start }
    }
}

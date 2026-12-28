import Charts
import SwiftUI
import AshBikeModel
import AshBikeUI
import CoreUI
import CoreUtil

/// One ride: route map with a glass summary, stats, and elevation and speed charts.
public struct RideDetailScreen: View {
    let ride: BikeRide
    @AppStorage(AppSettingsKeys.units) private var units: UnitSystem = .metric

    public init(ride: BikeRide) {
        self.ride = ride
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                map
                stats
                RideProfileCharts(profile: ride.profile(), units: units)
            }
            .padding()
        }
        .navigationTitle(ride.notes ?? ride.startTime.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var map: some View {
        RideMapView(points: ride.locations, mode: .review)
            // Frame the route below the glass summary so it never hides the start or finish.
            .safeAreaPadding(.top, 56)
            .frame(height: 320)
            .clipShape(.rect(cornerRadius: 28))
            .overlay(alignment: .topLeading) {
                if !ride.locations.isEmpty {
                    // A floating Liquid Glass summary, readable over any map. Top corner so it
                    // never covers the map's legal attribution at the bottom.
                    HStack(spacing: 14) {
                        Label(Formatters.distance(meters: ride.totalDistance, units: units),
                              systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                        Label(Formatters.duration(ride.duration), systemImage: "timer")
                    }
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                    .padding(12)
                }
            }
    }

    private var stats: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                StatTile("Distance", value: Formatters.distance(meters: ride.totalDistance, units: units),
                         systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                StatTile("Duration", value: Formatters.duration(ride.duration), systemImage: "timer")
            }
            GridRow {
                StatTile("Avg Speed", value: Formatters.speed(metersPerSecond: ride.averageSpeed, units: units),
                         systemImage: "speedometer")
                StatTile("Max Speed", value: Formatters.speed(metersPerSecond: ride.maxSpeed, units: units),
                         systemImage: "gauge.with.dots.needle.100percent")
            }
            GridRow {
                StatTile("Climb", value: Formatters.elevation(meters: ride.elevationGain, units: units),
                         systemImage: "mountain.2")
                StatTile("Calories", value: ride.caloriesBurned.formatted(), systemImage: "flame")
            }
        }
    }
}

/// Elevation and speed plotted against distance, in the rider's units.
private struct RideProfileCharts: View {
    let profile: [RideProfileSample]
    let units: UnitSystem

    private var distanceUnit: UnitLength { units == .metric ? .kilometers : .miles }
    private var elevationUnit: UnitLength { units == .metric ? .meters : .feet }
    private var speedUnit: UnitSpeed { units == .metric ? .kilometersPerHour : .milesPerHour }

    private func x(_ sample: RideProfileSample) -> Double {
        Measurement(value: sample.distance, unit: UnitLength.meters).converted(to: distanceUnit).value
    }

    var body: some View {
        let elevation = profile.compactMap { sample in
            sample.altitude.map { (x(sample), Measurement(value: $0, unit: UnitLength.meters).converted(to: elevationUnit).value) }
        }
        let speed = profile.compactMap { sample in
            sample.speed.map { (x(sample), Measurement(value: $0, unit: UnitSpeed.metersPerSecond).converted(to: speedUnit).value) }
        }

        if elevation.count > 1 {
            chartCard("Elevation", unit: elevationUnit.symbol) {
                let low = elevation.map(\.1).min() ?? 0
                Chart(elevation, id: \.0) { point in
                    AreaMark(x: .value("Distance", point.0), yStart: .value("Base", low), yEnd: .value("Elevation", point.1))
                        .foregroundStyle(.linearGradient(colors: [.green.opacity(0.5), .green.opacity(0.05)],
                                                         startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Distance", point.0), y: .value("Elevation", point.1))
                        .foregroundStyle(.green)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXScale(domain: 0...(elevation.last?.0 ?? 1))
            }
        }
        if speed.count > 1 {
            chartCard("Speed", unit: speedUnit.symbol) {
                Chart(speed, id: \.0) { point in
                    LineMark(x: .value("Distance", point.0), y: .value("Speed", point.1))
                        .foregroundStyle(.blue)
                        .interpolationMethod(.monotone)
                }
                .chartXScale(domain: 0...(speed.last?.0 ?? 1))
            }
        }
    }

    private func chartCard(_ title: LocalizedStringKey, unit: String, @ViewBuilder chart: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Text("\(unit) · by \(distanceUnit.symbol)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            chart()
                .frame(height: 160)
        }
        .padding()
        .background(.fill.tertiary, in: .rect(cornerRadius: 20))
    }
}

/// A winding sample ride with rolling hills, for previews.
private func previewRide() -> BikeRide {
    let start = Date.now.addingTimeInterval(-1_800)
    var locations: [LocationPoint] = []
    for i in 0..<120 {
        let step = Double(i)
        let latitude: Double = 37.3349 + step * 0.0003
        let longitude: Double = -122.0090 + sin(step / 12) * 0.003
        let altitude: Double = 40 + sin(step / 15) * 25
        let speed: Double = 5 + sin(step / 8) * 2
        locations.append(LocationPoint(latitude: latitude, longitude: longitude, altitude: altitude,
                                       timestamp: start.addingTimeInterval(step * 15), speed: speed))
    }
    return BikeRide(startTime: start, endTime: .now, totalDistance: 4_100, averageSpeed: 5.2,
                    maxSpeed: 8.1, elevationGain: 62, caloriesBurned: 180, notes: "Morning loop",
                    locations: locations)
}

#Preview {
    NavigationStack { RideDetailScreen(ride: previewRide()) }
}

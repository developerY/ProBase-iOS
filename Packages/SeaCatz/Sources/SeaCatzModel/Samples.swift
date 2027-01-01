import Foundation

extension Spot {
    /// Well-known spots to start from. IDs are fixed so saved choices survive updates.
    public static let featured: [Spot] = [
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-000000000001")!, name: "Tarifa", region: "Cádiz, Spain", latitude: 36.03, longitude: -5.62),
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-000000000002")!, name: "Kanaha Beach", region: "Maui, Hawaii", latitude: 20.90, longitude: -156.44),
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-000000000003")!, name: "Big Bay", region: "Cape Town, South Africa", latitude: -33.79, longitude: 18.45),
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-000000000004")!, name: "Ocean Beach", region: "San Francisco, California", latitude: 37.76, longitude: -122.52),
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-000000000005")!, name: "Hossegor", region: "Landes, France", latitude: 43.67, longitude: -1.45),
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-000000000006")!, name: "Cabarete", region: "Dominican Republic", latitude: 19.76, longitude: -70.41),
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-000000000007")!, name: "Jericoacoara", region: "Ceará, Brazil", latitude: -2.79, longitude: -40.51),
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-000000000008")!, name: "Bells Beach", region: "Victoria, Australia", latitude: -38.37, longitude: 144.28),
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-000000000009")!, name: "Sylt", region: "Schleswig-Holstein, Germany", latitude: 54.91, longitude: 8.29),
        Spot(id: UUID(uuidString: "5EA0CA72-0001-4000-8000-00000000000A")!, name: "Dakhla", region: "Morocco", latitude: 23.78, longitude: -15.93),
    ]
}

extension ConditionsReport {
    /// A believable, repeatable report for previews, tests and screenshots: a building afternoon
    /// breeze, a mid-size swell and a twice-daily tide. Not real data.
    public static func sample(spot: Spot = Spot.featured[0], now: Date = .now, calendar: Calendar = .current) -> ConditionsReport {
        let hourStart = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        let dayStart = calendar.startOfDay(for: now)
        func conditions(at time: Date) -> Conditions {
            let hoursFromMidnight = time.timeIntervalSince(dayStart) / 3600
            let hourOfDay = hoursFromMidnight.truncatingRemainder(dividingBy: 24)
            let day = floor(hoursFromMidnight / 24)
            // Wind builds through the afternoon and eases at night; day two is windier.
            let thermal = max(0, sin((hourOfDay - 8) / 12 * .pi))
            let wind = 4.2 + 6.0 * thermal + (day == 1 ? 1.5 : 0) - (day >= 3 ? 2.0 : 0)
            let tideLevel = 0.9 * sin(hoursFromMidnight / 12.42 * 2 * .pi + 0.6)
            let wave = 0.8 + 0.2 * sin(hoursFromMidnight / 20) + 0.03 * wind
            return Conditions(
                time: time,
                windSpeed: wind, windGust: wind * 1.32, windDirection: 255 + 10 * sin(hoursFromMidnight / 6),
                airTemperature: 16 + 4 * thermal,
                weatherCode: day == 2 && hourOfDay > 14 ? 61 : (thermal > 0.5 ? 1 : 2),
                precipitation: 0, precipitationChance: day == 2 && hourOfDay > 12 ? 60 : 5,
                uvIndex: max(0, 5 * sin((hourOfDay - 7) / 11 * .pi)),
                waveHeight: wave, wavePeriod: 8.5 + sin(hoursFromMidnight / 30),
                waveDirection: 265, swellHeight: wave * 0.8, swellPeriod: 10,
                swellDirection: 270, waterTemperature: 17.4, currentSpeed: 0.35 + 0.2 * abs(cos(hoursFromMidnight / 12.42 * 2 * .pi)),
                currentDirection: 90, seaLevel: tideLevel, isDay: hourOfDay >= 8 && hourOfDay < 17.5)
        }
        let hourly = (0..<(7 * 24)).map { conditions(at: dayStart.addingTimeInterval(Double($0) * 3600)) }
        var current = conditions(at: now)
        current.time = hourStart
        return ConditionsReport(
            spot: spot, fetchedAt: now.addingTimeInterval(-6 * 60), timeZoneID: calendar.timeZone.identifier,
            current: current, hourly: hourly, hasMarineData: true,
            gridLatitude: spot.latitude - 0.02, gridLongitude: spot.longitude + 0.01)
    }
}

import Foundation
import Testing
@testable import SeaCatzData
@testable import SeaCatzModel

private let weatherJSON = """
{"latitude":36.03,"longitude":-5.57,"timezone":"Europe/Madrid",
 "current":{"time":1798761600,"interval":900,"temperature_2m":11.3,"wind_speed_10m":8.5,"wind_gusts_10m":11.0,
            "wind_direction_10m":270,"weather_code":1,"precipitation":0.0},
 "hourly":{"time":[1798758000,1798761600,1798765200],
           "temperature_2m":[11,11.3,12],"wind_speed_10m":[8,8.5,null],"wind_gusts_10m":[10,11,12],
           "wind_direction_10m":[260,270,280],"weather_code":[1,1,2],"precipitation_probability":[0,5,10],
           "uv_index":[0,0,1.5]}}
""".data(using: .utf8)!

private let marineJSON = """
{"latitude":35.92,"longitude":-5.58,
 "current":{"time":1798761600,"wave_height":0.64,"wave_period":6.1,"wave_direction":296,
            "swell_wave_height":0.52,"swell_wave_period":4.3,"swell_wave_direction":280,
            "sea_surface_temperature":17.4,"ocean_current_velocity":3.6,"ocean_current_direction":87,
            "sea_level_height_msl":-0.65},
 "hourly":{"time":[1798758000,1798761600,1798765200],"wave_height":[0.6,0.64,0.7],"wave_period":[6,6.1,6.2],
           "wave_direction":[290,296,300],"sea_level_height_msl":[-0.7,-0.65,-0.5],"ocean_current_velocity":[1.8,3.6,7.2]}}
""".data(using: .utf8)!

@Suite("Open-Meteo decoding")
struct OpenMeteoTests {
    let spot = Spot.featured[0]

    @Test func mergesWeatherAndMarine() throws {
        let report = try OpenMeteoClient.decodeReport(spot: spot, weather: weatherJSON, marine: marineJSON, fetchedAt: .now)
        #expect(report.timeZoneID == "Europe/Madrid")
        #expect(report.hasMarineData)
        #expect(report.current.windSpeed == 8.5)
        #expect(report.current.weatherCode == 1)
        #expect(report.current.waveHeight == 0.64)
        #expect(report.current.precipitationChance == 5)
        #expect(report.hourly.count == 3)
        #expect(report.hourly[2].windSpeed == nil)
        #expect(report.hourly[2].seaLevel == -0.5)
    }

    @Test func currentsAreConvertedFromKilometersPerHour() throws {
        let report = try OpenMeteoClient.decodeReport(spot: spot, weather: weatherJSON, marine: marineJSON, fetchedAt: .now)
        #expect(abs((report.current.currentSpeed ?? 0) - 1.0) < 0.0001)
        #expect(abs((report.hourly[2].currentSpeed ?? 0) - 2.0) < 0.0001)
    }

    @Test func missingMarineStillGivesWeather() throws {
        let report = try OpenMeteoClient.decodeReport(spot: spot, weather: weatherJSON, marine: nil, fetchedAt: .now)
        #expect(!report.hasMarineData)
        #expect(report.current.windSpeed == 8.5)
        #expect(report.current.waveHeight == nil)
    }

    @Test func unreadableWeatherThrows() {
        #expect(throws: ConditionsError.unreadable) {
            try OpenMeteoClient.decodeReport(spot: spot, weather: Data("{}".utf8), marine: nil, fetchedAt: .now)
        }
    }

    @Test func requestsSendOnlyCoordinates() {
        let url = OpenMeteoClient.weatherURL(for: spot).absoluteString
        #expect(url.hasPrefix("https://api.open-meteo.com/v1/forecast?latitude=36.0300&longitude=-5.6200"))
        #expect(OpenMeteoClient.marineURL(for: spot).absoluteString.contains("cell_selection=sea"))
    }
}

private struct FailingAlerts: AlertsProvider {
    func alerts(for spot: Spot) async throws -> AlertStatus { throw ConditionsError.offline }
    func attribution() async -> AlertsAttribution { .fallback }
}

private struct FailingProvider: ConditionsProvider {
    func report(for spot: Spot) async throws -> ConditionsReport { throw ConditionsError.offline }
}

@MainActor
@Suite("Spot store")
struct SpotStoreTests {
    private func makeStore(_ provider: any ConditionsProvider = SampleConditionsProvider(), alerts: (any AlertsProvider)? = nil) -> (SpotStore, UserDefaults, URL) {
        let name = "seacatz-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        let cache = FileManager.default.temporaryDirectory.appending(path: name).appending(path: "reports.json")
        return (SpotStore(provider: provider, alertsProvider: alerts, defaults: defaults, cacheURL: cache), defaults, cache)
    }

    @Test func startsWithFeaturedSpots() {
        let (store, _, _) = makeStore()
        #expect(store.spots.count == 4)
        #expect(store.selectedSpot == Spot.featured[0])
    }

    @Test func addingANearbySpotSelectsTheExistingOne() {
        let (store, _, _) = makeStore()
        store.add(Spot(name: "Tarifa beach", latitude: 36.031, longitude: -5.621))
        #expect(store.spots.count == 4)
        store.add(Spot(name: "Somewhere", latitude: 10, longitude: 10))
        #expect(store.spots.count == 5)
        #expect(store.selectedSpot.name == "Somewhere")
    }

    @Test func spotsAndSelectionPersist() {
        let (store, defaults, cache) = makeStore()
        let spot = Spot(name: "Home Break", latitude: 1, longitude: 2)
        store.add(spot)
        let reopened = SpotStore(provider: SampleConditionsProvider(), alertsProvider: nil, defaults: defaults, cacheURL: cache)
        #expect(reopened.spots.contains(spot))
        #expect(reopened.selectedID == spot.id)
    }

    @Test func theLastSpotCantBeRemoved() {
        let (store, _, _) = makeStore()
        for spot in store.spots { store.remove(spot) }
        #expect(store.spots.count == 1)
    }

    @Test func refreshCachesTheReport() async {
        let (store, defaults, cache) = makeStore()
        await store.refresh()
        #expect(store.selectedReport != nil)
        let reopened = SpotStore(provider: FailingProvider(), alertsProvider: nil, defaults: defaults, cacheURL: cache)
        #expect(reopened.selectedReport != nil)
        reopened.clearCache()
        #expect(reopened.selectedReport == nil)
    }

    @Test func failuresAreReportedAndKeepCachedData() async {
        let (store, _, _) = makeStore(FailingProvider())
        await store.refresh()
        #expect(store.errors[store.selectedID] == ConditionsError.offline.localizedDescription)
        #expect(store.loading.isEmpty)
    }

    @Test func renameKeepsTheNameInLaterReports() async {
        let (store, _, _) = makeStore()
        store.rename(store.selectedSpot, to: "  My Spot ")
        await store.refresh(force: true)
        #expect(store.selectedReport?.spot.name == "My Spot")
    }

    @Test func refreshChecksAlerts() async {
        let (store, _, _) = makeStore(alerts: SampleAlertsProvider(alert: SampleAlertsProvider.smallCraftAdvisory))
        #expect(store.selectedAlerts == .notChecked)
        await store.refresh()
        #expect(store.selectedAlerts.alerts.map(\.summary) == ["Small Craft Advisory"])
    }

    @Test func failedAlertChecksSayUnavailable() async {
        let (store, _, _) = makeStore(alerts: FailingAlerts())
        await store.refresh()
        #expect(store.selectedAlerts == .unavailable)
        #expect(store.selectedReport != nil)
    }
}

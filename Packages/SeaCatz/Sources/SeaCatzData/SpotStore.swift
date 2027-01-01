import Foundation
import Observation
import os
import SeaCatzModel

/// Keys for settings kept in UserDefaults.
public enum SeaCatzSettingsKeys {
    public static let sport = "seacatz.sport"
    public static let speedUnit = "seacatz.speedUnit"
    public static let heightUnit = "seacatz.heightUnit"
    public static let temperatureUnit = "seacatz.temperatureUnit"
    public static let acceptedNotice = "seacatz.acceptedNotice"
    static let spots = "seacatz.spots"
    static let selectedSpot = "seacatz.selectedSpot"
}

/// The person's spots, the selected spot, and the latest report for each.
///
/// Spots are kept in UserDefaults. Reports are cached in the Caches folder so the last
/// conditions still show when offline; the system may clear that folder at any time.
@MainActor
@Observable
public final class SpotStore {
    public private(set) var spots: [Spot]
    public var selectedID: UUID {
        didSet { defaults.set(selectedID.uuidString, forKey: SeaCatzSettingsKeys.selectedSpot) }
    }
    public private(set) var reports: [UUID: ConditionsReport] = [:]
    /// Spots with a request in flight.
    public private(set) var loading: Set<UUID> = []
    /// The last error for each spot, cleared by the next successful fetch.
    public private(set) var errors: [UUID: String] = [:]

    private let provider: any ConditionsProvider
    private let defaults: UserDefaults
    private let cacheURL: URL?
    private let clock: @Sendable () -> Date
    private static let logger = Logger(subsystem: "com.zoewave.probase.seacatz", category: "SpotStore")

    public init(
        provider: any ConditionsProvider = OpenMeteoClient(),
        defaults: UserDefaults = .standard,
        cacheURL: URL? = SpotStore.defaultCacheURL,
        clock: @escaping @Sendable () -> Date = { .now }
    ) {
        self.provider = provider
        self.defaults = defaults
        self.cacheURL = cacheURL
        self.clock = clock
        let saved = defaults.data(forKey: SeaCatzSettingsKeys.spots).flatMap { try? JSONDecoder().decode([Spot].self, from: $0) }
        let spots = saved ?? Array(Spot.featured.prefix(4))
        self.spots = spots
        let selected = defaults.string(forKey: SeaCatzSettingsKeys.selectedSpot).flatMap(UUID.init(uuidString:))
        self.selectedID = spots.first { $0.id == selected }?.id ?? spots[0].id
        loadCache()
    }

    public static var defaultCacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appending(path: "SeaCatz", directoryHint: .isDirectory)
            .appending(path: "reports.json")
    }

    public var selectedSpot: Spot {
        spots.first { $0.id == selectedID } ?? spots[0]
    }

    public var selectedReport: ConditionsReport? { reports[selectedID] }

    // MARK: Spots

    /// Adds a spot (or selects it if a spot already sits within about a kilometer) and selects it.
    public func add(_ spot: Spot) {
        if let existing = spots.first(where: { abs($0.latitude - spot.latitude) < 0.01 && abs($0.longitude - spot.longitude) < 0.01 }) {
            selectedID = existing.id
            return
        }
        spots.append(spot)
        selectedID = spot.id
        saveSpots()
    }

    public func rename(_ spot: Spot, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = spots.firstIndex(where: { $0.id == spot.id }) else { return }
        spots[index].name = trimmed
        saveSpots()
    }

    /// Removes a spot. The last spot can't be removed, so there's always something to show.
    public func remove(_ spot: Spot) {
        guard spots.count > 1 else { return }
        spots.removeAll { $0.id == spot.id }
        reports[spot.id] = nil
        errors[spot.id] = nil
        if selectedID == spot.id { selectedID = spots[0].id }
        saveSpots()
        saveCache()
    }

    public func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        // Same result as SwiftUI's `move(fromOffsets:toOffset:)`, without importing SwiftUI here.
        let moving = source.map { spots[$0] }
        let insertAt = destination - source.filter { $0 < destination }.count
        for index in source.reversed() { spots.remove(at: index) }
        spots.insert(contentsOf: moving, at: insertAt)
        saveSpots()
    }

    public var canRemoveSpots: Bool { spots.count > 1 }

    /// Puts back the starting spots and removes the person's own.
    public func resetSpots() {
        spots = Array(Spot.featured.prefix(4))
        selectedID = spots[0].id
        reports = reports.filter { id, _ in spots.contains { $0.id == id } }
        errors = [:]
        saveSpots()
        saveCache()
    }

    // MARK: Reports

    /// Fetches a new report unless the cached one is still fresh.
    public func refresh(_ spot: Spot? = nil, force: Bool = false) async {
        let spot = spot ?? selectedSpot
        if !force, let cached = reports[spot.id], !cached.isStale(at: clock()) { return }
        guard !loading.contains(spot.id) else { return }
        loading.insert(spot.id)
        defer { loading.remove(spot.id) }
        do {
            var report = try await provider.report(for: spot)
            // Keep the person's name for the spot, even if they renamed it while loading.
            report.spot = spots.first { $0.id == spot.id } ?? spot
            reports[spot.id] = report
            errors[spot.id] = nil
            saveCache()
        } catch is CancellationError {
            // The screen went away; nothing to report.
        } catch {
            errors[spot.id] = error.localizedDescription
            Self.logger.error("Fetch failed for a spot: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Deletes cached reports. They come back the next time a spot is opened.
    public func clearCache() {
        reports = [:]
        errors = [:]
        if let cacheURL { try? FileManager.default.removeItem(at: cacheURL) }
    }

    // MARK: Persistence

    private func saveSpots() {
        if let data = try? JSONEncoder().encode(spots) {
            defaults.set(data, forKey: SeaCatzSettingsKeys.spots)
        }
    }

    private func loadCache() {
        guard let cacheURL, let data = try? Data(contentsOf: cacheURL),
              let cached = try? JSONDecoder().decode([ConditionsReport].self, from: data) else { return }
        for report in cached where spots.contains(where: { $0.id == report.spot.id }) {
            reports[report.spot.id] = report
        }
    }

    private func saveCache() {
        guard let cacheURL else { return }
        do {
            try FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(Array(reports.values)).write(to: cacheURL, options: .atomic)
        } catch {
            // A cache is only a convenience; the next fetch will fill it again.
            Self.logger.notice("Couldn't cache reports: \(error.localizedDescription, privacy: .public)")
        }
    }
}

/// Always returns the built-in sample report. For previews and screenshots.
public struct SampleConditionsProvider: ConditionsProvider {
    public init() {}

    public func report(for spot: Spot) async throws -> ConditionsReport {
        .sample(spot: spot)
    }
}

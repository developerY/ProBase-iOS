import MapKit
import SwiftUI
import SeaCatzModel
import SeaCatzData
import SeaCatzUI

/// A map of saved spots. Search for a place, drop a pin, or use your location to add a spot.
public struct SpotsScreen: View {
    @Environment(SpotStore.self) private var store
    @AppStorage(SeaCatzSettingsKeys.sport) private var sport = Sport.wingFoiling
    @State private var position: MapCameraPosition = .automatic
    @State private var searchText = ""
    @State private var results: [Spot] = []
    @State private var pendingSpot: Spot?
    @State private var showsList = false
    @State private var locating = false
    @State private var findingPlace = false
    @State private var searching = false
    @State private var locationError: String?
    @State private var visibleRegion: MKCoordinateRegion?
    private let showConditions: () -> Void

    public init(showConditions: @escaping () -> Void) {
        self.showConditions = showConditions
    }

    public var body: some View {
        MapReader { proxy in
            Map(position: $position, selection: Binding(get: { store.selectedID }, set: { if let id = $0 { store.selectedID = id } })) {
                ForEach(store.spots) { spot in
                    Marker(spot.name, systemImage: "water.waves", coordinate: spot.coordinate)
                        .tint(markerTint(spot))
                        .tag(spot.id)
                }
                if let pendingSpot {
                    Marker(pendingSpot.name, systemImage: "mappin", coordinate: pendingSpot.coordinate)
                        .tint(.gray)
                }
                UserAnnotation()
            }
            .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .including([.beach, .marina, .park])))
            .mapControls {
                MapCompass()
                MapScaleView()
            }
            .onMapCameraChange(frequency: .onEnd) { visibleRegion = $0.region }
            .onAppear {
                if position.positionedByUser == false, visibleRegion == nil {
                    position = .region(MKCoordinateRegion(center: store.selectedSpot.coordinate, latitudinalMeters: 60_000, longitudinalMeters: 60_000))
                }
            }
            .onChange(of: store.selectedID) {
                position = .region(MKCoordinateRegion(center: store.selectedSpot.coordinate, latitudinalMeters: 60_000, longitudinalMeters: 60_000))
            }
            .onTapGesture { point in
                guard let coordinate = proxy.convert(point, from: .local), !findingPlace else { return }
                Task {
                    findingPlace = true
                    defer { findingPlace = false }
                    pendingSpot = await PlaceFinder.spot(at: coordinate)
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomControls }
        .navigationTitle("Spots")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, isPresented: $searching, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search beaches and towns")
        .searchSuggestions {
            ForEach(results) { spot in
                Button {
                    pendingSpot = spot
                    searchText = ""
                    searching = false
                    position = .region(MKCoordinateRegion(center: spot.coordinate, latitudinalMeters: 20_000, longitudinalMeters: 20_000))
                } label: {
                    VStack(alignment: .leading) {
                        Text(spot.name).foregroundStyle(Color(.label))
                        if !spot.region.isEmpty {
                            Text(spot.region).font(.footnote).foregroundStyle(Color(.secondaryLabel))
                        }
                    }
                }
            }
        }
        .task(id: searchText) { await search() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Saved Spots", systemImage: "list.bullet") { showsList = true }
            }
        }
        .sheet(isPresented: $showsList) {
            SavedSpotsSheet(showConditions: showConditions)
        }
        .sheet(item: $pendingSpot) { spot in
            AddSpotSheet(spot: spot) { saved in
                store.add(saved)
                pendingSpot = nil
                position = .region(MKCoordinateRegion(center: saved.coordinate, latitudinalMeters: 30_000, longitudinalMeters: 30_000))
            }
            .presentationDetents([.medium])
            .presentationBackground(Color(.systemGroupedBackground))
        }
        .alert("Location", isPresented: Binding(get: { locationError != nil }, set: { if !$0 { locationError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(locationError ?? "")
        }
    }

    /// Floating Liquid Glass controls over the map: the selected spot and your location.
    private var bottomControls: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button(action: showConditions) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.selectedSpot.name)
                            .font(.headline)
                            .lineLimit(1)
                        if findingPlace {
                            Text("Finding this place…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else if let report = store.selectedReport {
                            let match = Assessor().assess(report, sport: sport, now: .now).match
                            Text("\(match.name) for \(sport.phrase)")
                                .font(.subheadline)
                                .foregroundStyle(SeaCatzPalette.color(for: match))
                        } else {
                            Text("View conditions")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .accessibilityHint("Shows conditions for this spot")

                Button {
                    Task { await addMyLocation() }
                } label: {
                    Group {
                        if locating {
                            ProgressView()
                        } else {
                            Image(systemName: "location.fill")
                        }
                    }
                    .font(.title3)
                    .frame(width: 52, height: 52)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("Add a Spot at My Location")
                .disabled(locating)
            }
        }
        .frame(maxWidth: 560)
        .padding(.horizontal)
        .padding(.bottom, 8)
        .task(id: store.selectedID) { await store.refresh() }
    }

    private func markerTint(_ spot: Spot) -> Color {
        guard let report = store.reports[spot.id] else { return SeaCatzPalette.button }
        let match = Assessor().assess(report, sport: sport, now: .now).match
        return match.isRated ? SeaCatzPalette.color(for: match) : SeaCatzPalette.button
    }

    private func search() async {
        let text = searchText.trimmingCharacters(in: .whitespaces)
        guard text.count >= 2 else {
            results = []
            return
        }
        // Wait for typing to pause before searching.
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        results = (try? await PlaceFinder.search(text, near: visibleRegion)) ?? []
    }

    private func addMyLocation() async {
        locating = true
        defer { locating = false }
        do {
            let location = try await PlaceFinder.currentLocation()
            pendingSpot = await PlaceFinder.spot(at: location.coordinate, fallbackName: "My Spot")
            position = .region(MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 20_000, longitudinalMeters: 20_000))
        } catch {
            locationError = error.localizedDescription
        }
    }
}

extension Spot {
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// Confirms a new spot and lets the person name it.
private struct AddSpotSheet: View {
    @State private var spot: Spot
    let save: (Spot) -> Void
    @Environment(\.dismiss) private var dismiss

    init(spot: Spot, save: @escaping (Spot) -> Void) {
        _spot = State(initialValue: spot)
        self.save = save
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $spot.name)
                        .textInputAutocapitalization(.words)
                } footer: {
                    Text(spot.region.isEmpty ? coordinates : "\(spot.region) · \(coordinates)")
                }
                Section {
                    Text("Conditions for this spot come from the nearest forecast point at sea. Spots far inland, on lakes or in narrow harbors may have wind and weather but no waves, tide or current.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Add Spot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { save(spot) }
                        .disabled(spot.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private var coordinates: String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(3))
        return "\(spot.latitude.formatted(style)), \(spot.longitude.formatted(style))"
    }
}

/// The saved spots: choose, rename, reorder and delete.
private struct SavedSpotsSheet: View {
    @Environment(SpotStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var renaming: Spot?
    @State private var newName = ""
    let showConditions: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.spots) { spot in
                        Button {
                            store.selectedID = spot.id
                            dismiss()
                            showConditions()
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(spot.name).foregroundStyle(Color(.label))
                                    if !spot.region.isEmpty {
                                        Text(spot.region).font(.footnote).foregroundStyle(Color(.secondaryLabel))
                                    }
                                }
                                Spacer()
                                if spot.id == store.selectedID {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(SeaCatzPalette.sea)
                                        .accessibilityLabel("Selected")
                                }
                            }
                        }
                        .swipeActions {
                            if store.canRemoveSpots {
                                Button("Delete", systemImage: "trash", role: .destructive) { store.remove(spot) }
                            }
                            Button("Rename", systemImage: "pencil") {
                                newName = spot.name
                                renaming = spot
                            }
                            .tint(SeaCatzPalette.button)
                        }
                    }
                    .onMove { store.move(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    Text("Swipe left on a spot to rename or delete it.")
                }
                let suggestions = Spot.featured.filter { featured in !store.spots.contains { $0.id == featured.id } }
                if !suggestions.isEmpty {
                    Section("Popular Spots") {
                        ForEach(suggestions) { spot in
                            Button {
                                store.add(spot)
                            } label: {
                                Label {
                                    VStack(alignment: .leading) {
                                        Text(spot.name).foregroundStyle(Color(.label))
                                        Text(spot.region).font(.footnote).foregroundStyle(Color(.secondaryLabel))
                                    }
                                } icon: {
                                    Image(systemName: "plus.circle.fill").foregroundStyle(SeaCatzPalette.sea)
                                }
                            }
                            .accessibilityLabel("Add \(spot.name)")
                        }
                    }
                }
            }
            .navigationTitle("Saved Spots")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Rename Spot", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Name", text: $newName)
                Button("Cancel", role: .cancel) {}
                Button("Save") {
                    if let renaming { store.rename(renaming, to: newName) }
                }
            }
        }
    }
}

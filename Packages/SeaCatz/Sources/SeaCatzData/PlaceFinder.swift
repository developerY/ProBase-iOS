import CoreLocation
import Foundation
import MapKit
import SeaCatzModel

/// Finds places: the device's location (only when asked), place search and place names.
/// Location and search go through Apple's services; SeaCatz never stores the device location
/// except as a spot the person chooses to save.
public enum PlaceFinder {
    public enum LocationError: LocalizedError {
        case denied
        case unavailable

        public var errorDescription: String? {
            switch self {
            case .denied: "SeaCatz doesn't have permission to use your location. You can allow it in Settings, or search for a spot instead."
            case .unavailable: "Your location isn't available right now. Try again, or search for a spot instead."
            }
        }
    }

    /// Asks for the device's location once (requesting When In Use permission if needed).
    public static func currentLocation() async throws -> CLLocation {
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        let timeout = Date.now.addingTimeInterval(20)
        for try await update in CLLocationUpdate.liveUpdates() {
            if let location = update.location { return location }
            if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
                throw LocationError.denied
            }
            if Date.now > timeout { throw LocationError.unavailable }
        }
        throw LocationError.unavailable
    }

    /// A spot for a coordinate, named after the nearest place Apple Maps knows.
    public static func spot(at coordinate: CLLocationCoordinate2D, fallbackName: String = "Dropped Pin") async -> Spot {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        var name = fallbackName
        var region = ""
        if let request = MKReverseGeocodingRequest(location: location), let item = try? await request.mapItems.first {
            name = item.name ?? item.addressRepresentations?.cityName ?? fallbackName
            region = item.addressRepresentations?.cityWithContext ?? ""
            if region == name { region = item.addressRepresentations?.regionName ?? "" }
        }
        return Spot(name: name, region: region, latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    /// Places matching a search, such as a beach or town name.
    public static func search(_ text: String, near region: MKCoordinateRegion? = nil) async throws -> [Spot] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        request.resultTypes = [.address, .pointOfInterest]
        if let region { request.region = region }
        let response = try await MKLocalSearch(request: request).start()
        return response.mapItems.map { item in
            let coordinate = item.location.coordinate
            return Spot(name: item.name ?? text,
                        region: item.addressRepresentations?.cityWithContext
                            ?? item.addressRepresentations?.regionName ?? "",
                        latitude: coordinate.latitude, longitude: coordinate.longitude)
        }
    }
}

import MapKit
import SwiftUI
import AshBikeModel

/// A ride's GPS track on a map.
///
/// - `.live`: follows the rider and draws the track so far.
/// - `.review`: frames the whole finished route, with start and finish markers.
public struct RideMapView: View {
    public enum Mode: Sendable {
        case live
        case review
    }

    private let points: [LocationPoint]
    private let mode: Mode
    /// When set, the map draws no controls of its own. The caller places `MapUserLocationButton`
    /// and `MapCompass` with this scope inside its own layout, so they stay clear of the status
    /// bar when the map fills the screen. The caller must apply `.mapScope(scope)` to a container.
    private let scope: Namespace.ID?
    @State private var position: MapCameraPosition

    public init(points: [LocationPoint], mode: Mode, scope: Namespace.ID? = nil) {
        self.points = points
        self.mode = mode
        self.scope = scope
        _position = State(initialValue: mode == .live
            ? .userLocation(followsHeading: false, fallback: .automatic)
            : .automatic)
    }

    private var coordinates: [CLLocationCoordinate2D] {
        points.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
    }

    public var body: some View {
        if mode == .review && points.isEmpty {
            ContentUnavailableView(
                "No Route",
                systemImage: "map",
                description: Text("This ride has no GPS track.")
            )
        } else {
            map
        }
    }

    private var map: some View {
        let coordinates = coordinates
        // The review map sits in a scroll view, so it's static: swipes scroll the page instead.
        return Map(position: $position, interactionModes: mode == .review ? [] : .all, scope: scope) {
            if coordinates.count > 1 {
                MapPolyline(coordinates: coordinates)
                    .stroke(.blue, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            if mode == .review {
                if let start = coordinates.first {
                    Marker("Start", systemImage: "flag", coordinate: start)
                        .tint(.green)
                }
                if coordinates.count > 1, let end = coordinates.last {
                    Marker("Finish", systemImage: "flag.checkered", coordinate: end)
                        .tint(.red)
                }
            } else {
                UserAnnotation()
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControls {
            if scope == nil {
                if mode == .live {
                    MapUserLocationButton()
                    MapCompass()
                }
                MapScaleView()
            }
        }
    }
}

#Preview("Review") {
    let start = Date.now
    let points = (0..<40).map { i in
        LocationPoint(
            latitude: 37.3349 + Double(i) * 0.0004,
            longitude: -122.0090 + sin(Double(i) / 6) * 0.002,
            timestamp: start.addingTimeInterval(Double(i) * 5)
        )
    }
    return RideMapView(points: points, mode: .review)
        .frame(height: 300)
        .clipShape(.rect(cornerRadius: 16))
        .padding()
}

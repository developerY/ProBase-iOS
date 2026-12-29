import MapKit
import SwiftUI
import UIKit
import AshBikeModel

/// A small static map of a ride's route, for list rows.
///
/// A live `Map` in every row is expensive, so this renders an image with `MKMapSnapshotter`,
/// draws the route on it, and caches it per ride and color scheme.
public struct RouteThumbnail: View {
    private let rideID: UUID
    private let points: [LocationPoint]
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    public init(ride: BikeRide) {
        rideID = ride.id
        points = ride.locations
    }

    public var body: some View {
        GeometryReader { geometry in
            ZStack {
                Rectangle().fill(.fill.tertiary)
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                } else {
                    Image(systemName: points.count > 1 ? "map" : "bicycle")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
            }
            .task(id: TaskKey(rideID: rideID, scheme: colorScheme, size: geometry.size)) {
                await load(size: geometry.size)
            }
        }
        .accessibilityHidden(true)
    }

    private struct TaskKey: Equatable {
        let rideID: UUID
        let scheme: ColorScheme
        let size: CGSize
    }

    private func load(size: CGSize) async {
        guard points.count > 1, size.width > 0, size.height > 0 else { return }
        let key = "\(rideID)-\(colorScheme == .dark ? "dark" : "light")-\(Int(size.width))x\(Int(size.height))" as NSString
        if let cached = Self.cache.object(forKey: key) {
            image = cached
            return
        }
        let coordinates = points.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        guard let rendered = try? await Self.render(
            coordinates: coordinates, size: size, scale: displayScale, dark: colorScheme == .dark
        ) else { return }
        Self.cache.setObject(rendered, forKey: key)
        withAnimation(.easeIn(duration: 0.2)) { image = rendered }
    }

    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 200
        return cache
    }()

    /// Snapshots the map around the route and strokes the route on top.
    private nonisolated static func render(
        coordinates: [CLLocationCoordinate2D], size: CGSize, scale: CGFloat, dark: Bool
    ) async throws -> UIImage {
        let routeRect = MKPolyline(coordinates: coordinates, count: coordinates.count).boundingMapRect
        // Pad around the route, with a minimum span so short rides aren't zoomed into one street.
        let minimumSide = MKMapPointsPerMeterAtLatitude(coordinates[0].latitude) * 400
        let side = max(routeRect.width, routeRect.height, minimumSide) * 1.3
        let mapRect = MKMapRect(
            x: routeRect.midX - side / 2, y: routeRect.midY - side / 2, width: side, height: side
        )

        let options = MKMapSnapshotter.Options()
        options.mapRect = mapRect
        options.size = size
        options.scale = scale
        options.traitCollection = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        options.pointOfInterestFilter = .excludingAll

        let snapshot = try await MKMapSnapshotter(options: options).start()
        let renderer = UIGraphicsImageRenderer(size: size, format: {
            let format = UIGraphicsImageRendererFormat()
            format.scale = scale
            return format
        }())
        return renderer.image { context in
            snapshot.image.draw(at: .zero)
            let path = UIBezierPath()
            for (index, coordinate) in coordinates.enumerated() {
                let point = snapshot.point(for: coordinate)
                index == 0 ? path.move(to: point) : path.addLine(to: point)
            }
            path.lineWidth = 3
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            UIColor.systemBlue.setStroke()
            path.stroke()

            // Start and finish dots.
            for (coordinate, color) in [(coordinates[0], UIColor.systemGreen), (coordinates[coordinates.count - 1], UIColor.systemRed)] {
                let center = snapshot.point(for: coordinate)
                let dot = UIBezierPath(ovalIn: CGRect(x: center.x - 3.5, y: center.y - 3.5, width: 7, height: 7))
                color.setFill()
                dot.fill()
                UIColor.white.setStroke()
                dot.lineWidth = 1.5
                dot.stroke()
            }
            _ = context
        }
    }
}

#Preview {
    let start = Date.now
    let points = (0..<40).map { i in
        LocationPoint(latitude: 37.3349 + Double(i) * 0.0004,
                      longitude: -122.0090 + sin(Double(i) / 6) * 0.002,
                      timestamp: start.addingTimeInterval(Double(i) * 5))
    }
    let ride = BikeRide(startTime: start, endTime: start.addingTimeInterval(200),
                        totalDistance: 1_800, averageSpeed: 5, maxSpeed: 8, locations: points)
    return RouteThumbnail(ride: ride)
        .frame(width: 88, height: 88)
        .clipShape(.rect(cornerRadius: 14))
        .padding()
}

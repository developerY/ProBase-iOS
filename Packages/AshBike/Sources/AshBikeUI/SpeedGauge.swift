import SwiftUI
import CoreUtil

/// Speedometer dial: a 270° arc that fills green → red, a needle, tick labels, and the
/// current speed and compass heading in the middle.
///
/// Draws no background, so it can sit on Liquid Glass: `.glassEffect(in: .circle)`.
public struct SpeedGauge: View {
    /// Meters per second; `nil` shows an idle dial ("—").
    private let speed: Double?
    /// Degrees from true north, if known.
    private let heading: Double?
    private let units: UnitSystem

    private static let startAngle = 135.0
    private static let sweep = 270.0
    private static let colors: [Color] = [.green, .yellow, .orange, .red]

    public init(speed: Double?, heading: Double? = nil, units: UnitSystem) {
        self.speed = speed
        self.heading = heading
        self.units = units
    }

    /// Top of the dial in the display unit: 60 km/h or 40 mph.
    private var dialMax: Double { units == .metric ? 60 : 40 }
    private var unitLabel: String { units == .metric ? "km/h" : "mph" }

    private var displaySpeed: Double {
        guard let speed else { return 0 }
        return Measurement(value: speed, unit: UnitSpeed.metersPerSecond)
            .converted(to: units == .metric ? .kilometersPerHour : .milesPerHour)
            .value
    }

    private var progress: Double { min(max(displaySpeed / dialMax, 0), 1) }

    public var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let radius = size / 2
            ZStack {
                arc(radius: radius)
                ticks(radius: radius)
                needle(radius: radius)
                centerReadout(radius: radius)
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.smooth(duration: 0.6), value: progress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Speed")
        .accessibilityValue(speed == nil ? Text("Not riding") : Text("\(Int(displaySpeed.rounded())) \(unitLabel)"))
    }

    // MARK: - Layers

    private func arc(radius: CGFloat) -> some View {
        let lineWidth = radius * 0.14
        let inset = radius * 0.12
        let gradient = AngularGradient(
            colors: Self.colors,
            center: .center,
            startAngle: .degrees(Self.startAngle),
            endAngle: .degrees(Self.startAngle + Self.sweep)
        )
        return ZStack {
            DialArc()
                .stroke(.fill.tertiary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            DialArc()
                .trim(from: 0, to: progress)
                .stroke(gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .shadow(color: color(at: progress).opacity(0.6), radius: radius * 0.06)
        }
        .padding(inset)
    }

    private func ticks(radius: CGFloat) -> some View {
        let count = 7
        return ZStack {
            ForEach(0..<count, id: \.self) { index in
                let fraction = Double(index) / Double(count - 1)
                let angle = Angle.degrees(Self.startAngle + Self.sweep * fraction)
                let value = dialMax * fraction
                Text(value.formatted(.number.precision(.fractionLength(0))))
                    .font(.system(size: radius * 0.09, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .position(point(at: angle, distance: radius * 0.62, radius: radius))
            }
        }
        .frame(width: radius * 2, height: radius * 2)
    }

    private func needle(radius: CGFloat) -> some View {
        let angle = Angle.degrees(Self.startAngle + Self.sweep * progress)
        return ZStack {
            NeedleShape()
                .fill(.primary)
                .frame(width: radius * 0.06, height: radius * 0.78)
                .offset(y: -radius * 0.39)
                .rotationEffect(angle + .degrees(90))
                .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
            Circle()
                .fill(.background)
                .overlay(Circle().stroke(.secondary, lineWidth: 2))
                .frame(width: radius * 0.14, height: radius * 0.14)
        }
        .opacity(speed == nil ? 0.3 : 1)
    }

    private func centerReadout(radius: CGFloat) -> some View {
        VStack(spacing: radius * 0.02) {
            Spacer()
            Text(speed == nil ? "—" : displaySpeed.formatted(.number.precision(.fractionLength(0))))
                .font(.system(size: radius * 0.36, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: displaySpeed))
                // Primary color keeps the number readable on glass at every speed; the arc carries the color.
                .foregroundStyle(speed == nil ? Color.secondary : Color.primary)
            Text(unitLabel)
                .font(.system(size: radius * 0.11, weight: .semibold))
                .foregroundStyle(.secondary)
            if let heading, speed != nil {
                Text(Self.compassText(heading))
                    .font(.system(size: radius * 0.09, weight: .medium))
                    .monospacedDigit()
                    .padding(.horizontal, radius * 0.06)
                    .padding(.vertical, radius * 0.025)
                    .background(.fill.tertiary, in: .capsule)
            }
        }
        .padding(.bottom, radius * 0.18)
    }

    // MARK: - Helpers

    private func point(at angle: Angle, distance: CGFloat, radius: CGFloat) -> CGPoint {
        CGPoint(
            x: radius + distance * cos(CGFloat(angle.radians)),
            y: radius + distance * sin(CGFloat(angle.radians))
        )
    }

    /// The gradient color at a point along the arc, for the readout text and glow.
    private func color(at fraction: Double) -> Color {
        let scaled = fraction * Double(Self.colors.count - 1)
        let index = min(Int(scaled), Self.colors.count - 2)
        return Self.colors[index].mix(with: Self.colors[index + 1], by: scaled - Double(index))
    }

    private static let compassPoints = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
                                        "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]

    /// e.g. "270° W".
    static func compassText(_ degrees: Double) -> String {
        let normalized = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let index = Int((normalized + 11.25) / 22.5) % 16
        return "\(Int(normalized.rounded()))° \(compassPoints[index])"
    }
}

/// The 270° dial track, open at the bottom.
nonisolated private struct DialArc: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addArc(
                center: CGPoint(x: rect.midX, y: rect.midY),
                radius: min(rect.width, rect.height) / 2,
                startAngle: .degrees(135),
                endAngle: .degrees(45),
                clockwise: false
            )
        }
    }
}

nonisolated private struct NeedleShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

#Preview("Riding") {
    SpeedGauge(speed: 7.5, heading: 268, units: .metric)
        .padding(12)
        .glassEffect(in: .circle)
        .frame(width: 300)
        .padding()
        .background(.blue.gradient)
}

#Preview("Idle, imperial") {
    SpeedGauge(speed: nil, units: .imperial)
        .frame(width: 320)
        .padding()
}

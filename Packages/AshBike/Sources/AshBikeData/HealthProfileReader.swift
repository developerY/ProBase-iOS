import Foundation
import HealthKit

/// Reads the rider's most recent weight and height from Apple Health, so they don't have to
/// type them into AshBike.
public struct HealthProfileReader: Sendable {
    public struct Measurements: Sendable, Equatable {
        public var weightKg: Double?
        public var heightCm: Double?
    }

    public enum ReadError: Error {
        case healthUnavailable
    }

    private let store = HKHealthStore()

    public init() {}

    /// Asks for read access to weight and height (first time only), then returns the latest values.
    /// Either value is `nil` if Health has none or the rider declined access. HealthKit doesn't say
    /// which, for privacy.
    public func latest() async throws -> Measurements {
        guard HKHealthStore.isHealthDataAvailable() else { throw ReadError.healthUnavailable }

        let weight = HKQuantityType(.bodyMass)
        let height = HKQuantityType(.height)
        try await store.requestAuthorization(toShare: [], read: [weight, height])

        async let weightKg = latestValue(of: weight, unit: .gramUnit(with: .kilo))
        async let heightCm = latestValue(of: height, unit: .meterUnit(with: .centi))
        return try await Measurements(weightKg: weightKg, heightCm: heightCm)
    }

    private func latestValue(of type: HKQuantityType, unit: HKUnit) async throws -> Double? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        return try await descriptor.result(for: store).first?.quantity.doubleValue(for: unit)
    }
}

import Foundation

/// A paced breathing pattern: the steps of one breath, repeated.
public struct BreathingPattern: Sendable, Equatable {
    public enum Step: String, Sendable, Equatable {
        case inhale, holdIn, exhale, holdOut

        public var title: String {
            switch self {
            case .inhale: String(localized: "Breathe in")
            case .holdIn, .holdOut: String(localized: "Hold")
            case .exhale: String(localized: "Breathe out")
            }
        }
    }

    /// Where a session is at a moment in time.
    public struct Moment: Sendable, Equatable {
        public let step: Step
        /// 0 to 1 through the current step.
        public let stepProgress: Double
        /// Whole seconds left in the step, for the countdown.
        public let secondsLeft: Int
        /// The guide circle's size, 0 (empty lungs) to 1 (full).
        public let fullness: Double
        /// Completed breaths so far.
        public let breathCount: Int
    }

    public let inhale: Double
    public let holdIn: Double
    public let exhale: Double
    public let holdOut: Double

    public init(inhale: Double, holdIn: Double = 0, exhale: Double, holdOut: Double = 0) {
        self.inhale = inhale
        self.holdIn = holdIn
        self.exhale = exhale
        self.holdOut = holdOut
    }

    /// Seconds in one full breath.
    public var cycleLength: Double { inhale + holdIn + exhale + holdOut }

    /// "4s in · 6s out".
    public var summary: String {
        var parts = [String(localized: "\(Int(inhale))s in")]
        if holdIn > 0 { parts.append(String(localized: "\(Int(holdIn))s hold")) }
        parts.append(String(localized: "\(Int(exhale))s out"))
        if holdOut > 0 { parts.append(String(localized: "\(Int(holdOut))s hold")) }
        return parts.joined(separator: " · ")
    }

    public func moment(at elapsed: TimeInterval) -> Moment {
        let elapsed = max(0, elapsed)
        let breaths = Int(elapsed / cycleLength)
        var t = elapsed - Double(breaths) * cycleLength
        let steps: [(Step, Double)] = [(.inhale, inhale), (.holdIn, holdIn), (.exhale, exhale), (.holdOut, holdOut)]
        for (step, length) in steps where length > 0 {
            if t < length {
                let progress = t / length
                let fullness: Double = switch step {
                case .inhale: progress
                case .holdIn: 1
                case .exhale: 1 - progress
                case .holdOut: 0
                }
                return Moment(step: step, stepProgress: progress, secondsLeft: Int((length - t).rounded(.up)),
                              fullness: fullness, breathCount: breaths)
            }
            t -= length
        }
        // Exactly at a cycle boundary.
        return Moment(step: .inhale, stepProgress: 0, secondsLeft: Int(inhale), fullness: 0, breathCount: breaths + 1)
    }
}

/// The breathing techniques on offer. None needs a breath hold except Box, which is optional.
public enum BreathingTechnique: String, CaseIterable, Codable, Sendable, Identifiable {
    case relaxing, slow, equal, box, custom

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .relaxing: String(localized: "Relaxing")
        case .slow: String(localized: "Slow")
        case .equal: String(localized: "Equal")
        case .box: String(localized: "Box")
        case .custom: String(localized: "Custom")
        }
    }

    public var detail: String {
        switch self {
        case .relaxing: String(localized: "A longer breath out helps the body settle.")
        case .slow: String(localized: "About six breaths a minute, a calm, steady rhythm.")
        case .equal: String(localized: "In and out for the same count. Good for focus.")
        case .box: String(localized: "Four equal sides with short holds. Skip the holds if they feel uncomfortable.")
        case .custom: String(localized: "Set your own pace.")
        }
    }

    /// - Parameters: inhale and exhale are used only by `.custom`.
    public func pattern(customInhale: Int = 4, customExhale: Int = 6) -> BreathingPattern {
        switch self {
        case .relaxing: BreathingPattern(inhale: 4, exhale: 6)
        case .slow: BreathingPattern(inhale: 5, exhale: 5)
        case .equal: BreathingPattern(inhale: 4, exhale: 4)
        case .box: BreathingPattern(inhale: 4, holdIn: 4, exhale: 4, holdOut: 4)
        case .custom: BreathingPattern(inhale: Double(min(max(customInhale, 2), 10)),
                                       exhale: Double(min(max(customExhale, 2), 12)))
        }
    }
}

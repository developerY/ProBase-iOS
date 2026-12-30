import Foundation

/// A short, step-by-step mindfulness exercise. You move through the steps at your own pace.
public struct MindfulnessExercise: Identifiable, Sendable, Hashable {
    public struct Step: Sendable, Hashable {
        public let title: String
        public let body: String
    }

    public let id: String
    public let title: String
    public let summary: String
    public let systemImage: String
    public let steps: [Step]

    public static let library: [MindfulnessExercise] = [
        MindfulnessExercise(
            id: "54321", title: String(localized: "5-4-3-2-1"),
            summary: String(localized: "Ground yourself through your senses."), systemImage: "hand.raised",
            steps: [
                Step(title: String(localized: "5 things you can see"),
                     body: String(localized: "Look around slowly. Name five things you can see, like a shadow, a color or a shape.")),
                Step(title: String(localized: "4 things you can feel"),
                     body: String(localized: "Notice four things you can feel: your feet on the floor, the air, your clothes, your hands.")),
                Step(title: String(localized: "3 things you can hear"),
                     body: String(localized: "Listen for three sounds, near or far. Let them come to you.")),
                Step(title: String(localized: "2 things you can smell"),
                     body: String(localized: "Notice two scents. If nothing stands out, notice the air itself.")),
                Step(title: String(localized: "1 thing you can taste"),
                     body: String(localized: "Notice one taste, or simply the inside of your mouth.")),
                Step(title: String(localized: "Back to now"),
                     body: String(localized: "Take a slow breath. You're here, in this moment.")),
            ]),
        MindfulnessExercise(
            id: "body-scan", title: String(localized: "Body Scan"),
            summary: String(localized: "Move your attention gently through the body."), systemImage: "figure.stand",
            steps: [
                Step(title: String(localized: "Settle"), body: String(localized: "Sit or lie comfortably. Take three slow breaths.")),
                Step(title: String(localized: "Head and face"), body: String(localized: "Notice your forehead, eyes and jaw. Let them soften.")),
                Step(title: String(localized: "Shoulders and arms"), body: String(localized: "Notice any tightness in your shoulders. Let your arms grow heavy.")),
                Step(title: String(localized: "Chest and belly"), body: String(localized: "Feel the breath moving here. No need to change it.")),
                Step(title: String(localized: "Hips and legs"), body: String(localized: "Notice the weight of your legs, and where they touch the ground or the bed.")),
                Step(title: String(localized: "Feet"), body: String(localized: "Notice your feet: warmth, coolness, pressure, tingling.")),
                Step(title: String(localized: "Whole body"), body: String(localized: "Feel your whole body breathing at once, for a few breaths.")),
            ]),
        MindfulnessExercise(
            id: "thoughts", title: String(localized: "Thought Watching"),
            summary: String(localized: "Notice thoughts without following them."), systemImage: "cloud",
            steps: [
                Step(title: String(localized: "Sit and breathe"), body: String(localized: "Close your eyes and rest your attention on the breath for a moment.")),
                Step(title: String(localized: "Notice a thought"), body: String(localized: "When a thought appears, notice it. You might silently label it 'planning', 'remembering' or 'worrying'.")),
                Step(title: String(localized: "Let it pass"), body: String(localized: "Picture the thought as a leaf on a stream, floating by. You don't need to hold on to it.")),
                Step(title: String(localized: "Return"), body: String(localized: "Come back to the breath until the next thought arrives. Repeat as long as you like.")),
                Step(title: String(localized: "Reflect"), body: String(localized: "Notice that thoughts come and go on their own. You are the one watching them.")),
            ]),
        MindfulnessExercise(
            id: "listening", title: String(localized: "Mindful Listening"),
            summary: String(localized: "Pay full attention to the sounds around you."), systemImage: "ear",
            steps: [
                Step(title: String(localized: "Pause"), body: String(localized: "Stop what you're doing and close your eyes if you can.")),
                Step(title: String(localized: "Closest sound"), body: String(localized: "Find the closest sound to you, perhaps your own breathing.")),
                Step(title: String(localized: "Farthest sound"), body: String(localized: "Now reach out for the farthest sound you can hear.")),
                Step(title: String(localized: "All at once"), body: String(localized: "Let all the sounds be heard together, like music, without naming them.")),
                Step(title: String(localized: "Silence"), body: String(localized: "Notice the quiet between sounds.")),
            ]),
        MindfulnessExercise(
            id: "gratitude", title: String(localized: "Gratitude Moment"),
            summary: String(localized: "Reflect on three things you appreciate."), systemImage: "heart",
            steps: [
                Step(title: String(localized: "Something simple"), body: String(localized: "Think of something simple you're glad of today, like a meal, the weather or a quiet minute.")),
                Step(title: String(localized: "Someone"), body: String(localized: "Think of a person who made things a little better, recently or long ago.")),
                Step(title: String(localized: "Yourself"), body: String(localized: "Think of something you did well, or a quality you value in yourself.")),
                Step(title: String(localized: "Feel it"), body: String(localized: "Take a slow breath and let that appreciation settle in.")),
            ]),
        MindfulnessExercise(
            id: "walking", title: String(localized: "Mindful Walking"),
            summary: String(localized: "Bring attention to each step as you walk."), systemImage: "figure.walk",
            steps: [
                Step(title: String(localized: "Stand still"), body: String(localized: "Before you start, feel your feet on the ground and your weight balanced between them.")),
                Step(title: String(localized: "Walk slowly"), body: String(localized: "Begin walking a little slower than usual. Notice your heel, then the ball of your foot, then your toes.")),
                Step(title: String(localized: "Match your breath"), body: String(localized: "If it feels natural, take a few steps on each breath in, and a few on each breath out.")),
                Step(title: String(localized: "Look around"), body: String(localized: "Notice what you see, hear and feel as you walk: light, air, sounds.")),
                Step(title: String(localized: "Come to rest"), body: String(localized: "Slow to a stop. Stand for a breath, and notice how you feel.")),
            ]),
    ]
}

/// Ambient sounds, generated on the device.
public enum Soundscape: String, CaseIterable, Codable, Sendable, Identifiable {
    case ocean, rain, forest, rainfall, stream, night

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ocean: String(localized: "Ocean Waves")
        case .rain: String(localized: "Rain")
        case .forest: String(localized: "Forest")
        case .rainfall: String(localized: "Gentle Rainfall")
        case .stream: String(localized: "Water Stream")
        case .night: String(localized: "Night Ambience")
        }
    }

    public var systemImage: String {
        switch self {
        case .ocean: "water.waves"
        case .rain: "cloud.heavyrain"
        case .forest: "tree"
        case .rainfall: "cloud.drizzle"
        case .stream: "drop"
        case .night: "moon.stars"
        }
    }
}

/// A finished Zen session, for progress.
public struct ZenSession: Identifiable, Sendable, Hashable {
    public var id: UUID
    public var activity: CalmActivity
    public var title: String
    public var date: Date
    public var duration: TimeInterval

    public init(id: UUID = UUID(), activity: CalmActivity, title: String, date: Date = .now, duration: TimeInterval) {
        self.id = id
        self.activity = activity
        self.title = title
        self.date = date
        self.duration = duration
    }

    /// Sessions shorter than this aren't saved, so a quick look doesn't count as practice.
    public static let minimumDuration: TimeInterval = 30
}

/// A gentle summary of practice. Deliberately no streaks: missing a day isn't a failure.
public struct ZenStats: Sendable, Equatable {
    public struct Day: Sendable, Equatable, Identifiable {
        public let date: Date
        public let minutes: Double
        public var id: Date { date }
    }

    public let totalMinutes: Int
    public let sessionCount: Int
    public let favorite: CalmActivity?
    /// Minutes per day for the last seven days, oldest first, including today.
    public let lastSevenDays: [Day]

    public init(sessions: [ZenSession], now: Date = .now, calendar: Calendar = .current) {
        totalMinutes = Int((sessions.reduce(0) { $0 + $1.duration } / 60).rounded())
        sessionCount = sessions.count
        let counts = Dictionary(grouping: sessions, by: \.activity).mapValues(\.count)
        favorite = counts.max { $0.value == $1.value ? $0.key.rawValue > $1.key.rawValue : $0.value < $1.value }?.key

        let today = calendar.startOfDay(for: now)
        lastSevenDays = (0..<7).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let minutes = sessions
                .filter { calendar.isDate($0.date, inSameDayAs: day) }
                .reduce(0) { $0 + $1.duration } / 60
            return Day(date: day, minutes: minutes)
        }
    }
}

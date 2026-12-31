import Foundation

/// A short lesson: a question to wonder about, a few key points and a knowledge check.
public struct Lesson: Identifiable, Hashable, Sendable, Codable {
    public var id: String
    /// The `LearnSubject` this lesson belongs to.
    public var subject: String
    public var title: String
    /// The question the lesson answers, shown at the top.
    public var question: String
    /// About how long it takes to read.
    public var minutes: Int
    public var points: [KeyPoint]
    public var check: KnowledgeCheck

    public struct KeyPoint: Hashable, Sendable, Codable {
        public var title: String
        public var body: String
    }
}

/// One multiple-choice question at the end of a lesson.
public struct KnowledgeCheck: Hashable, Sendable, Codable {
    public var question: String
    /// Choices in the order they're shown.
    public var choices: [String]
    /// Index of the correct choice.
    public var answer: Int
    /// Why the answer is right, shown after choosing.
    public var explanation: String
}

/// A topic that groups lessons, like Science or Language.
public struct LearnSubject: Identifiable, Hashable, Sendable, Codable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var systemImage: String
}

/// Lessons meant to be read in order.
public struct LearningPath: Identifiable, Hashable, Sendable, Codable {
    public var id: String
    public var title: String
    public var summary: String
    public var systemImage: String
    /// Lesson IDs, in reading order.
    public var lessons: [String]
}

/// An interesting word with where it comes from.
public struct LearnWord: Identifiable, Hashable, Sendable, Codable {
    public var id: String
    public var word: String
    public var pronunciation: String
    public var partOfSpeech: String
    public var definition: String
    public var example: String
    public var origin: String
}

/// Every lesson, path and word. GotMind bundles its library in the app, so Learn works offline
/// and nothing is downloaded.
public struct LearnLibrary: Sendable, Codable {
    public var subjects: [LearnSubject]
    public var paths: [LearningPath]
    public var lessons: [Lesson]
    public var words: [LearnWord]

    /// The library that ships with the app.
    public static let bundled: LearnLibrary = {
        guard let url = Bundle.module.url(forResource: "LearnLibrary", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let library = try? JSONDecoder().decode(LearnLibrary.self, from: data)
        else {
            // The file is part of the app, and tests check it decodes, so this can't happen in a
            // shipped build. An empty library still keeps the app running.
            assertionFailure("LearnLibrary.json is missing or invalid")
            return LearnLibrary(subjects: [], paths: [], lessons: [], words: [])
        }
        return library
    }()

    public func lesson(id: Lesson.ID) -> Lesson? {
        lessons.first { $0.id == id }
    }

    public func subject(id: LearnSubject.ID) -> LearnSubject? {
        subjects.first { $0.id == id }
    }

    public func lessons(in subject: LearnSubject) -> [Lesson] {
        lessons.filter { $0.subject == subject.id }
    }

    /// A path's lessons, in order.
    public func lessons(in path: LearningPath) -> [Lesson] {
        path.lessons.compactMap(lesson(id:))
    }

    /// The lesson after `lesson` in `path`, or `nil` at the end.
    public func lesson(after lesson: Lesson, in path: LearningPath) -> Lesson? {
        guard let index = path.lessons.firstIndex(of: lesson.id), index + 1 < path.lessons.count else { return nil }
        return self.lesson(id: path.lessons[index + 1])
    }

    /// Today's lesson. It changes at midnight and works through every lesson in turn.
    public func lessonOfTheDay(_ date: Date, calendar: Calendar = .current) -> Lesson? {
        lessons.isEmpty ? nil : lessons[Self.dayIndex(date, count: lessons.count, calendar: calendar)]
    }

    /// Today's word. It changes at midnight and works through every word in turn.
    public func wordOfTheDay(_ date: Date, calendar: Calendar = .current) -> LearnWord? {
        words.isEmpty ? nil : words[Self.dayIndex(date, count: words.count, calendar: calendar)]
    }

    /// Days since a fixed start date, wrapped to `count`, so every day picks the next item.
    static func dayIndex(_ date: Date, count: Int, calendar: Calendar) -> Int {
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? .distantPast
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        return ((days % count) + count) % count
    }
}

/// How far someone has got with one lesson.
public struct LessonProgress: Hashable, Sendable {
    public var lessonID: Lesson.ID
    /// When the lesson was first finished.
    public var finishedAt: Date?
    /// When the lesson was saved for later, or `nil` if it isn't saved.
    public var savedAt: Date?
    /// Whether the first answer to the knowledge check was right, or `nil` if not answered.
    public var answeredCorrectly: Bool?

    public init(lessonID: Lesson.ID, finishedAt: Date? = nil, savedAt: Date? = nil, answeredCorrectly: Bool? = nil) {
        self.lessonID = lessonID
        self.finishedAt = finishedAt
        self.savedAt = savedAt
        self.answeredCorrectly = answeredCorrectly
    }
}

/// Learning totals for My Learning.
public struct LearnStats: Equatable, Sendable {
    public var finished: Int
    public var correctAnswers: Int
    /// Days in a row, up to today or yesterday, with at least one lesson finished.
    public var streak: Int

    public init(progress: some Collection<LessonProgress>, today: Date = .now, calendar: Calendar = .current) {
        let finishDates = progress.compactMap(\.finishedAt)
        finished = finishDates.count
        correctAnswers = progress.count { $0.answeredCorrectly == true }

        let days = Set(finishDates.map { calendar.startOfDay(for: $0) })
        var day = calendar.startOfDay(for: today)
        // A streak isn't broken until a whole day passes without a lesson.
        if !days.contains(day), let yesterday = calendar.date(byAdding: .day, value: -1, to: day) {
            day = yesterday
        }
        var streak = 0
        while days.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        self.streak = streak
    }
}

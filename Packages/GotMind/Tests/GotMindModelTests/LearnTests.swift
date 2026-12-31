import Foundation
import Testing
@testable import GotMindModel

@Suite("Learn library")
struct LearnLibraryTests {
    let library = LearnLibrary.bundled

    @Test func bundledLibraryLoads() {
        #expect(library.lessons.count >= 16)
        #expect(!library.paths.isEmpty)
        #expect(!library.subjects.isEmpty)
        #expect(library.words.count >= 10)
    }

    @Test func idsAreUnique() {
        #expect(Set(library.lessons.map(\.id)).count == library.lessons.count)
        #expect(Set(library.subjects.map(\.id)).count == library.subjects.count)
        #expect(Set(library.paths.map(\.id)).count == library.paths.count)
        #expect(Set(library.words.map(\.id)).count == library.words.count)
    }

    @Test func everyPathLessonExistsOnce() {
        for path in library.paths {
            #expect(library.lessons(in: path).count == path.lessons.count, "\(path.id) lists a missing lesson")
            #expect(Set(path.lessons).count == path.lessons.count, "\(path.id) repeats a lesson")
        }
    }

    @Test func everyLessonHasASubjectAndEverySubjectHasLessons() {
        for lesson in library.lessons {
            #expect(library.subject(id: lesson.subject) != nil, "\(lesson.id) has no subject")
        }
        for subject in library.subjects {
            #expect(!library.lessons(in: subject).isEmpty, "\(subject.id) has no lessons")
        }
    }

    @Test func everyLessonIsComplete() {
        for lesson in library.lessons {
            #expect(!lesson.title.isEmpty && !lesson.question.isEmpty)
            #expect(lesson.minutes > 0)
            #expect(lesson.points.count >= 3, "\(lesson.id) has too few points")
            #expect(lesson.check.choices.count >= 2)
            #expect(lesson.check.choices.indices.contains(lesson.check.answer), "\(lesson.id) answer is out of range")
            #expect(Set(lesson.check.choices).count == lesson.check.choices.count)
            #expect(!lesson.check.explanation.isEmpty)
        }
    }

    @Test func correctAnswersAreNotAlwaysFirst() {
        #expect(library.lessons.contains { $0.check.answer != 0 })
    }

    @Test func dailyPicksChangeEachDayAndCoverEverything() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let start = try #require(calendar.date(from: DateComponents(year: 2027, month: 3, day: 1, hour: 9)))
        let days = (0..<library.lessons.count).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        let lessons = days.compactMap { library.lessonOfTheDay($0, calendar: calendar)?.id }
        #expect(Set(lessons).count == library.lessons.count)

        // Morning and night of the same day pick the same lesson.
        let night = try #require(calendar.date(bySettingHour: 23, minute: 30, second: 0, of: start))
        #expect(library.lessonOfTheDay(start, calendar: calendar) == library.lessonOfTheDay(night, calendar: calendar))
        #expect(library.wordOfTheDay(start, calendar: calendar) == library.wordOfTheDay(night, calendar: calendar))
    }

    @Test func nextLessonFollowsThePath() throws {
        let path = try #require(library.paths.first)
        let first = try #require(library.lesson(id: path.lessons[0]))
        let last = try #require(library.lesson(id: path.lessons[path.lessons.count - 1]))
        #expect(library.lesson(after: first, in: path)?.id == path.lessons[1])
        #expect(library.lesson(after: last, in: path) == nil)
    }
}

@Suite("Learn stats")
struct LearnStatsTests {
    let calendar = Calendar(identifier: .gregorian)

    private func day(_ offset: Int, from today: Date) -> Date {
        calendar.date(byAdding: .day, value: offset, to: today)!
    }

    @Test func countsFinishedAndCorrect() {
        let progress = [
            LessonProgress(lessonID: "a", finishedAt: .now, answeredCorrectly: true),
            LessonProgress(lessonID: "b", answeredCorrectly: false),
            LessonProgress(lessonID: "c", savedAt: .now),
        ]
        let stats = LearnStats(progress: progress, calendar: calendar)
        #expect(stats.finished == 1)
        #expect(stats.correctAnswers == 1)
    }

    @Test func streakCountsDaysInARow() {
        let today = Date.now
        let progress = [0, -1, -2, -4].enumerated().map { index, offset in
            LessonProgress(lessonID: "\(index)", finishedAt: day(offset, from: today))
        }
        #expect(LearnStats(progress: progress, today: today, calendar: calendar).streak == 3)
    }

    @Test func streakSurvivesUntilADayIsMissed() {
        let today = Date.now
        let yesterdayOnly = [LessonProgress(lessonID: "a", finishedAt: day(-1, from: today))]
        #expect(LearnStats(progress: yesterdayOnly, today: today, calendar: calendar).streak == 1)
        let twoDaysAgo = [LessonProgress(lessonID: "a", finishedAt: day(-2, from: today))]
        #expect(LearnStats(progress: twoDaysAgo, today: today, calendar: calendar).streak == 0)
    }

    @Test func severalLessonsInOneDayCountOnce() {
        let today = Date.now
        let progress = ["a", "b", "c"].map { LessonProgress(lessonID: $0, finishedAt: today) }
        #expect(LearnStats(progress: progress, today: today, calendar: calendar).streak == 1)
    }
}

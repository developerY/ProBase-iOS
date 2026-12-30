import Foundation
import Testing
@testable import GotMindModel

struct BreathingTests {
    @Test func relaxingBreathGoesInThenOut() {
        let pattern = BreathingTechnique.relaxing.pattern()
        #expect(pattern.cycleLength == 10)

        let start = pattern.moment(at: 0)
        #expect(start.step == .inhale)
        #expect(start.fullness == 0)
        #expect(start.secondsLeft == 4)

        let midIn = pattern.moment(at: 2)
        #expect(midIn.step == .inhale)
        #expect(midIn.fullness == 0.5)

        let full = pattern.moment(at: 4)
        #expect(full.step == .exhale)
        #expect(full.fullness == 1)
        #expect(full.secondsLeft == 6)

        let nextBreath = pattern.moment(at: 11)
        #expect(nextBreath.step == .inhale)
        #expect(nextBreath.breathCount == 1)
    }

    @Test func boxBreathingHoldsBetweenSteps() {
        let pattern = BreathingTechnique.box.pattern()
        #expect(pattern.cycleLength == 16)
        #expect(pattern.moment(at: 5).step == .holdIn)
        #expect(pattern.moment(at: 5).fullness == 1)
        #expect(pattern.moment(at: 9).step == .exhale)
        #expect(pattern.moment(at: 13).step == .holdOut)
        #expect(pattern.moment(at: 13).fullness == 0)
        #expect(pattern.summary == "4s in · 4s hold · 4s out · 4s hold")
    }

    @Test func customPaceIsClamped() {
        let pattern = BreathingTechnique.custom.pattern(customInhale: 1, customExhale: 30)
        #expect(pattern.inhale == 2)
        #expect(pattern.exhale == 12)
    }
}

struct MeditationTests {
    @Test func promptsAreSpreadEvenly() throws {
        let session = try #require(Meditation.library.first { $0.id == "calm-moment" })
        #expect(session.steps.count == 7)
        #expect(session.stepIndex(at: 0) == 0)
        #expect(session.stepIndex(at: session.duration / 7 + 1) == 1)
        #expect(session.stepIndex(at: session.duration + 100) == 6)
    }

    @Test func everyCategoryHasSessions() {
        for category in MeditationCategory.allCases {
            #expect(!Meditation.sessions(in: category).isEmpty, "\(category)")
        }
        #expect(Set(Meditation.library.map(\.id)).count == Meditation.library.count)
    }

    @Test func eveningSuggestionIsForSleep() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let evening = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 22)))
        let morning = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 9)))
        #expect(Meditation.suggestion(for: evening, calendar: calendar).category == .sleep)
        #expect(Meditation.suggestion(for: morning, calendar: calendar).category != .sleep)
    }
}

struct ZenStatsTests {
    @Test func summarisesSessions() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 12)))
        let yesterday = now.addingTimeInterval(-86_400)
        let lastMonth = now.addingTimeInterval(-30 * 86_400)
        let sessions = [
            ZenSession(activity: .breathing, title: "Relaxing", date: now, duration: 180),
            ZenSession(activity: .breathing, title: "Box", date: yesterday, duration: 120),
            ZenSession(activity: .meditation, title: "A Moment of Calm", date: lastMonth, duration: 300),
        ]
        let stats = ZenStats(sessions: sessions, now: now, calendar: calendar)
        #expect(stats.totalMinutes == 10)
        #expect(stats.sessionCount == 3)
        #expect(stats.favorite == .breathing)
        #expect(stats.lastSevenDays.count == 7)
        #expect(stats.lastSevenDays.last?.minutes == 3)
        #expect(stats.lastSevenDays[5].minutes == 2)
        #expect(stats.lastSevenDays.dropLast(2).allSatisfy { $0.minutes == 0 })
    }

    @Test func emptyHistory() {
        let stats = ZenStats(sessions: [])
        #expect(stats.totalMinutes == 0)
        #expect(stats.favorite == nil)
        #expect(stats.lastSevenDays.allSatisfy { $0.minutes == 0 })
    }
}

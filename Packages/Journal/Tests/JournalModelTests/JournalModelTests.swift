import Foundation
import Testing
@testable import JournalModel

@Suite struct JournalEntryTests {
    @Test func headlineUsesTitleThenFirstLine() {
        #expect(JournalEntry(title: "  Hike  ", body: "Long day").headline == "Hike")
        #expect(JournalEntry(body: "\n  First line\nSecond").headline == "First line")
        #expect(JournalEntry(body: "   ").headline == nil)
    }

    @Test func snippetDoesNotRepeatHeadline() {
        let untitled = JournalEntry(body: "First line\nSecond line")
        #expect(untitled.snippet == "Second line")
        let titled = JournalEntry(title: "Title", body: "Body text")
        #expect(titled.snippet == "Body text")
    }

    @Test func emptyEntries() {
        #expect(JournalEntry(title: " ", body: "\n").isEmpty)
        #expect(!JournalEntry(photos: [JournalPhoto(data: Data([1]))]).isEmpty)
    }

    @Test func searchIsCaseAndAccentInsensitiveAndMatchesAllTerms() {
        let entry = JournalEntry(title: "Café morning", body: "Rain over the bay", mood: .great)
        #expect(entry.matches(""))
        #expect(entry.matches("cafe"))
        #expect(entry.matches("RAIN bay"))
        #expect(entry.matches("great"))
        #expect(!entry.matches("rain snow"))
    }

    @Test func wordCountSkipsTitle() {
        #expect(JournalEntry(title: "Two words", body: "and\nthree more").wordCount == 3)
    }
}

@Suite struct ReflectionTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    @Test func onThisDayFindsEarlierYearsOnly() {
        let entries = [
            JournalEntry(title: "today", date: date(2026, 12, 29)),
            JournalEntry(title: "last year", date: date(2025, 12, 29)),
            JournalEntry(title: "two years", date: date(2024, 12, 29)),
            JournalEntry(title: "other day", date: date(2025, 12, 28)),
        ]
        let found = onThisDay(entries, on: date(2026, 12, 29), calendar: calendar).map(\.title)
        #expect(found == ["last year", "two years"])
    }

    @Test func statsCountDaysNotEntries() {
        let entries = [
            JournalEntry(body: "one two", date: date(2026, 12, 1)),
            JournalEntry(body: "three", date: date(2026, 12, 1)),
            JournalEntry(body: "four", date: date(2026, 12, 5)),
            JournalEntry(body: "old", date: date(2026, 11, 30)),
        ]
        let stats = JournalStats(entries: entries, on: date(2026, 12, 29), calendar: calendar)
        #expect(stats.entriesThisMonth == 3)
        #expect(stats.daysWrittenThisMonth == 2)
        #expect(stats.totalEntries == 4)
        #expect(stats.totalWords == 5)
    }

    @Test func promptIsStableForADayAndChangesNextDay() {
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 1))!
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 23))!
        let first = WritingPrompt.prompt(for: morning, calendar: calendar)
        #expect(first == WritingPrompt.prompt(for: evening, calendar: calendar))
        #expect(first != WritingPrompt.prompt(for: date(2026, 12, 30), calendar: calendar))
    }
}

import Foundation

public enum JournalSettingsKeys {
    /// Bool: ask for Face ID or the passcode when the app opens.
    public static let requiresUnlock = "journal.requiresUnlock"
}

/// Entries written on today's date in earlier years, newest year first.
public func onThisDay(_ entries: [JournalEntry], on date: Date = .now, calendar: Calendar = .current) -> [JournalEntry] {
    let today = calendar.dateComponents([.year, .month, .day], from: date)
    return entries
        .filter {
            let parts = calendar.dateComponents([.year, .month, .day], from: $0.date)
            return parts.month == today.month && parts.day == today.day && (parts.year ?? 0) < (today.year ?? 0)
        }
        .sorted { $0.date > $1.date }
}

/// A gentle look at the current month. No streaks: missing a day is fine.
public struct JournalStats: Equatable, Sendable {
    public let entriesThisMonth: Int
    public let daysWrittenThisMonth: Int
    public let totalEntries: Int
    public let totalWords: Int

    public init(entries: [JournalEntry], on date: Date = .now, calendar: Calendar = .current) {
        let month = entries.filter { calendar.isDate($0.date, equalTo: date, toGranularity: .month) }
        entriesThisMonth = month.count
        daysWrittenThisMonth = Set(month.map { calendar.startOfDay(for: $0.date) }).count
        totalEntries = entries.count
        totalWords = entries.reduce(0) { $0 + $1.wordCount }
    }
}

/// Something to write about when the page is blank.
public enum WritingPrompt {
    public static let library: [String] = [
        String(localized: "What made you smile today?"),
        String(localized: "What's on your mind right now?"),
        String(localized: "Describe a small moment you want to remember."),
        String(localized: "What are three things you're grateful for?"),
        String(localized: "What did you learn today?"),
        String(localized: "Who made a difference to your day, and how?"),
        String(localized: "What would make tomorrow a good day?"),
        String(localized: "What's something you're looking forward to?"),
        String(localized: "What drained your energy today, and what restored it?"),
        String(localized: "Write about a place where you feel at home."),
        String(localized: "What's a worry you can let go of tonight?"),
        String(localized: "What did you do today that you're proud of?"),
        String(localized: "Describe today in five words, then explain one of them."),
        String(localized: "What's a conversation that stayed with you?"),
        String(localized: "If today were a chapter, what would its title be?"),
        String(localized: "What did you notice outside today?"),
        String(localized: "What's something kind you could do for yourself this week?"),
        String(localized: "What would you tell yourself from a year ago?"),
        String(localized: "What surprised you recently?"),
        String(localized: "What's a habit you'd like to start, or stop?"),
        String(localized: "Write about a meal you enjoyed."),
    ]

    /// The same prompt all day, a different one tomorrow.
    public static func prompt(for date: Date = .now, calendar: Calendar = .current) -> String {
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return library[day % library.count]
    }
}

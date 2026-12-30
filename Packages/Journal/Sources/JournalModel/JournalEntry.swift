import Foundation

/// How the day felt. Optional on every entry.
public enum Mood: String, CaseIterable, Identifiable, Codable, Sendable {
    case great, good, okay, low, rough

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .great: String(localized: "Great")
        case .good: String(localized: "Good")
        case .okay: String(localized: "Okay")
        case .low: String(localized: "Low")
        case .rough: String(localized: "Rough")
        }
    }

    public var systemImage: String {
        switch self {
        case .great: "sun.max.fill"
        case .good: "cloud.sun.fill"
        case .okay: "cloud.fill"
        case .low: "cloud.drizzle.fill"
        case .rough: "cloud.bolt.rain.fill"
        }
    }
}

/// A photo attached to an entry, stored as JPEG data.
public struct JournalPhoto: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var data: Data

    public init(id: UUID = UUID(), data: Data) {
        self.id = id
        self.data = data
    }
}

/// One journal entry.
public struct JournalEntry: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var body: String
    public var date: Date
    public var mood: Mood?
    public var photos: [JournalPhoto]

    public init(id: UUID = UUID(), title: String = "", body: String = "", date: Date = .now,
                mood: Mood? = nil, photos: [JournalPhoto] = []) {
        self.id = id
        self.title = title
        self.body = body
        self.date = date
        self.mood = mood
        self.photos = photos
    }

    /// Nothing worth saving: no words and no photos.
    public var isEmpty: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && photos.isEmpty
    }

    /// The title, or the first line of the text, or `nil` if neither has words.
    public var headline: String? {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { return title }
        return body.split(whereSeparator: \.isNewline)
            .lazy
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty }
    }

    /// The text to preview under the headline, without repeating it.
    public var snippet: String {
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let headline else { return text }
        return String(text.dropFirst(headline.count)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Words in the text, not counting the title.
    public var wordCount: Int {
        body.split { $0.isWhitespace || $0.isNewline }.count
    }

    /// Case- and accent-insensitive match on the title and text. An empty query matches everything.
    public func matches(_ query: String) -> Bool {
        let terms = query.split(whereSeparator: \.isWhitespace)
        guard !terms.isEmpty else { return true }
        let text = title + "\n" + body + "\n" + (mood?.title ?? "")
        return terms.allSatisfy { text.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }
}

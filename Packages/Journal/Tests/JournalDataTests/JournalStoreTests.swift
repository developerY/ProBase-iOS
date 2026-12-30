import Foundation
import Testing
@testable import JournalData
import JournalModel

@MainActor
@Suite struct JournalStoreTests {
    @Test func savesUpdatesAndSortsNewestFirst() {
        let store = JournalStore(inMemory: true)
        var older = JournalEntry(title: "Older", date: .now.addingTimeInterval(-86_400))
        store.save(older)
        store.save(JournalEntry(title: "Newer"))
        #expect(store.entries.map(\.title) == ["Newer", "Older"])

        older.title = "Edited"
        older.mood = .low
        store.save(older)
        let edited = store.entry(id: older.id)
        #expect(edited?.title == "Edited")
        #expect(edited?.mood == .low)
        #expect(store.entries.count == 2)
    }

    @Test func emptyEntriesAreNotSaved() {
        let store = JournalStore(inMemory: true)
        store.save(JournalEntry(title: "  "))
        #expect(store.entries.isEmpty)
    }

    @Test func photosKeepOrderAndCanBeRemoved() throws {
        let store = JournalStore(inMemory: true)
        let a = JournalPhoto(data: Data([1])), b = JournalPhoto(data: Data([2])), c = JournalPhoto(data: Data([3]))
        var entry = JournalEntry(title: "Trip", photos: [a, b])
        store.save(entry)
        let saved = try #require(store.entry(id: entry.id))
        #expect(saved.photos.map(\.id) == [a.id, b.id])

        entry.photos = [c, b]
        store.save(entry)
        let updated = try #require(store.entry(id: entry.id))
        #expect(updated.photos.map(\.id) == [c.id, b.id])
        #expect(updated.photos.map(\.data) == [Data([3]), Data([2])])
    }

    @Test func deleteAndDeleteAll() {
        let store = JournalStore(inMemory: true)
        let first = JournalEntry(title: "One", photos: [JournalPhoto(data: Data([1]))])
        store.save(first)
        store.save(JournalEntry(title: "Two"))
        store.delete(first)
        #expect(store.entries.map(\.title) == ["Two"])
        store.deleteAll()
        #expect(store.entries.isEmpty)
        #expect(store.lastError == nil)
    }
}

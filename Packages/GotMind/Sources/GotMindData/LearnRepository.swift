import Foundation
import Observation
import SwiftData
import GotMindModel

/// SwiftData entity for one lesson's progress.
@Model
final class LessonProgressRecord {
    @Attribute(.unique) var lessonID: String
    var finishedAt: Date?
    var savedAt: Date?
    var answeredCorrectly: Bool?

    init(lessonID: String) {
        self.lessonID = lessonID
    }

    var progress: LessonProgress {
        LessonProgress(lessonID: lessonID, finishedAt: finishedAt, savedAt: savedAt, answeredCorrectly: answeredCorrectly)
    }
}

/// Which lessons have been finished, answered or saved. Stays on the device.
@MainActor
@Observable
public final class LearnRepository {
    /// Progress by lesson ID. Lessons with no entry haven't been opened in a way that's saved.
    public private(set) var progress: [Lesson.ID: LessonProgress] = [:]
    /// A storage failure to tell the person about. The UI clears it once it's been shown.
    public var problem: StorageProblem?

    private let context: ModelContext

    public init(store: GotMindStore) {
        context = ModelContext(store.container)
        if store.isTemporary { problem = .couldNotOpen }
        reload()
    }

    /// A repository with its own store. Use `true` for previews and tests.
    public convenience init(inMemory: Bool = false) {
        self.init(store: GotMindStore(inMemory: inMemory))
    }

    public static func preview() -> LearnRepository {
        let repository = LearnRepository(inMemory: true)
        let day: TimeInterval = 86_400
        repository.answer("solar_system", correctly: true)
        repository.finish("solar_system", at: .now.addingTimeInterval(-2 * day))
        repository.answer("stars_born", correctly: true)
        repository.finish("stars_born", at: .now.addingTimeInterval(-day))
        repository.answer("neurons", correctly: false)
        repository.finish("neurons")
        repository.toggleSaved("memory")
        return repository
    }

    public var stats: LearnStats { LearnStats(progress: progress.values) }

    public func isFinished(_ id: Lesson.ID) -> Bool { progress[id]?.finishedAt != nil }
    public func isSaved(_ id: Lesson.ID) -> Bool { progress[id]?.savedAt != nil }

    /// Saved lesson IDs, most recently saved first.
    public var savedLessonIDs: [Lesson.ID] {
        progress.values.filter { $0.savedAt != nil }
            .sorted { ($0.savedAt ?? .distantPast) > ($1.savedAt ?? .distantPast) }
            .map(\.lessonID)
    }

    /// Finished lesson IDs, most recently finished first.
    public var finishedLessonIDs: [Lesson.ID] {
        progress.values.filter { $0.finishedAt != nil }
            .sorted { ($0.finishedAt ?? .distantPast) > ($1.finishedAt ?? .distantPast) }
            .map(\.lessonID)
    }

    /// Marks a lesson finished. Finishing it again keeps the first date.
    public func finish(_ id: Lesson.ID, at date: Date = .now) {
        update(id) { record in
            if record.finishedAt == nil { record.finishedAt = date }
        }
    }

    /// Records the first answer to a lesson's knowledge check. Later answers don't change it.
    public func answer(_ id: Lesson.ID, correctly: Bool) {
        update(id) { record in
            if record.answeredCorrectly == nil { record.answeredCorrectly = correctly }
        }
    }

    public func toggleSaved(_ id: Lesson.ID) {
        update(id) { record in
            record.savedAt = record.savedAt == nil ? .now : nil
        }
    }

    /// Forgets all learning progress, including saved lessons.
    public func deleteAll() {
        do {
            try context.delete(model: LessonProgressRecord.self)
            try context.save()
        } catch {
            report(.couldNotSave)
        }
        reload()
    }

    private func update(_ id: Lesson.ID, _ change: (LessonProgressRecord) -> Void) {
        let descriptor = FetchDescriptor<LessonProgressRecord>(predicate: #Predicate { $0.lessonID == id })
        let record: LessonProgressRecord
        if let existing = try? context.fetch(descriptor).first {
            record = existing
        } else {
            record = LessonProgressRecord(lessonID: id)
            context.insert(record)
        }
        change(record)
        do {
            try context.save()
        } catch {
            report(.couldNotSave)
        }
        reload()
    }

    /// Records a problem without hiding an unshown `couldNotOpen`, which matters more.
    private func report(_ new: StorageProblem) {
        if problem != .couldNotOpen { problem = new }
    }

    private func reload() {
        do {
            let records = try context.fetch(FetchDescriptor<LessonProgressRecord>())
            progress = Dictionary(records.map { ($0.lessonID, $0.progress) }, uniquingKeysWith: { first, _ in first })
        } catch {
            report(.couldNotOpen)
        }
    }
}

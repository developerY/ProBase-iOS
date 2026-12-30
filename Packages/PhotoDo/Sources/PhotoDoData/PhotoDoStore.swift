import Foundation
import Observation
import SwiftData
import PhotoDoModel

@Model
final class CategoryRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorRaw: String
    var systemImage: String
    var created: Date

    init(_ category: ProjectCategory, created: Date = .now) {
        id = category.id
        name = category.name
        colorRaw = category.color.rawValue
        systemImage = category.systemImage
        self.created = created
    }

    func update(from category: ProjectCategory) {
        name = category.name
        colorRaw = category.color.rawValue
        systemImage = category.systemImage
    }

    var category: ProjectCategory {
        ProjectCategory(id: id, name: name, color: TagColor(rawValue: colorRaw) ?? .gray, systemImage: systemImage)
    }
}

@Model
final class ProjectRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var notes: String
    var categoryID: UUID?
    var isFavorite: Bool
    var isUrgent: Bool
    var isArchived: Bool
    var created: Date
    /// Decimal as a string, so no precision is lost.
    var budgetText: String?
    /// The checklist and expenses as JSON: small, ordered, and always loaded with the project.
    var tasksData: Data
    var expensesData: Data

    init(_ project: Project) {
        id = project.id
        name = ""
        notes = ""
        isFavorite = false
        isUrgent = false
        isArchived = false
        created = project.created
        tasksData = Data()
        expensesData = Data()
        update(from: project)
    }

    func update(from project: Project) {
        name = project.name
        notes = project.notes
        categoryID = project.categoryID
        isFavorite = project.isFavorite
        isUrgent = project.isUrgent
        isArchived = project.isArchived
        budgetText = project.budget.map { "\($0)" }
        tasksData = (try? JSONEncoder().encode(project.tasks)) ?? Data()
        expensesData = (try? JSONEncoder().encode(project.expenses)) ?? Data()
    }

    func project(photos: [PhotoInfo]) -> Project {
        Project(id: id, name: name, notes: notes, categoryID: categoryID, isFavorite: isFavorite,
                isUrgent: isUrgent, isArchived: isArchived, created: created,
                budget: budgetText.flatMap { Decimal(string: $0, locale: Locale(identifier: "en_US_POSIX")) },
                tasks: (try? JSONDecoder().decode([ProjectTask].self, from: tasksData)) ?? [],
                expenses: (try? JSONDecoder().decode([ProjectExpense].self, from: expensesData)) ?? [],
                photos: photos)
    }
}

@Model
final class PhotoRecord {
    @Attribute(.unique) var id: UUID
    var projectID: UUID
    var caption: String
    var date: Date
    /// Photos can be large, so SwiftData keeps them in files next to the store.
    @Attribute(.externalStorage) var data: Data

    init(id: UUID, projectID: UUID, caption: String, date: Date, data: Data) {
        self.id = id
        self.projectID = projectID
        self.caption = caption
        self.date = date
        self.data = data
    }

    var info: PhotoInfo { PhotoInfo(id: id, caption: caption, date: date) }
}

/// Categories, projects and photos for every screen. Features depend on this type, never on
/// SwiftData directly. Everything stays on the device.
@MainActor
@Observable
public final class PhotoDoStore {
    /// In the order they were made.
    public private(set) var categories: [ProjectCategory] = []
    /// Newest first, including archived ones.
    public private(set) var projects: [Project] = []
    public private(set) var lastError: String?

    private let context: ModelContext

    /// - Parameters:
    ///   - inMemory: Use `true` for previews and tests.
    ///   - seed: Add the starter categories when the store is empty.
    public init(inMemory: Bool = false, seed: Bool = true) {
        let schema = Schema([CategoryRecord.self, ProjectRecord.self, PhotoRecord.self])
        do {
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory))
            context = ModelContext(container)
        } catch {
            // Fall back to memory so the app still launches; surface the problem to the UI.
            let fallback = try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            context = ModelContext(fallback)
            lastError = error.localizedDescription
        }
        reload()
        if seed && categories.isEmpty && projects.isEmpty {
            for (index, category) in ProjectCategory.starters.enumerated() {
                // Spread creation times so the starters keep their order.
                context.insert(CategoryRecord(category, created: .now.addingTimeInterval(Double(index))))
            }
            persist()
        }
    }

    public func project(id: Project.ID) -> Project? {
        projects.first { $0.id == id }
    }

    public func category(id: ProjectCategory.ID?) -> ProjectCategory? {
        guard let id else { return nil }
        return categories.first { $0.id == id }
    }

    /// Projects that aren't archived.
    public var activeProjects: [Project] { projects.filter { !$0.isArchived } }

    // MARK: - Projects

    /// Adds the project, or updates it if one with the same ID exists. Photos are saved separately.
    public func save(_ project: Project) {
        if let existing = record(ProjectRecord.self, id: project.id) {
            existing.update(from: project)
        } else {
            context.insert(ProjectRecord(project))
        }
        persist()
    }

    /// Deletes the project and its photos.
    public func delete(_ project: Project) {
        let id = project.id
        do {
            try context.delete(model: PhotoRecord.self, where: #Predicate { $0.projectID == id })
            try context.delete(model: ProjectRecord.self, where: #Predicate { $0.id == id })
        } catch {
            lastError = error.localizedDescription
        }
        persist()
    }

    /// Checks or unchecks one task.
    public func toggle(_ task: ProjectTask, in projectID: Project.ID, doneToBottom: Bool = false) {
        guard var project = project(id: projectID),
              let index = project.tasks.firstIndex(where: { $0.id == task.id }) else { return }
        project.tasks[index].isDone.toggle()
        if doneToBottom { project.sortDoneToBottom() }
        save(project)
    }

    // MARK: - Photos

    /// Attaches a JPEG to a project.
    @discardableResult
    public func addPhoto(_ data: Data, caption: String = "", to projectID: Project.ID, date: Date = .now) -> PhotoInfo {
        let info = PhotoInfo(caption: caption, date: date)
        context.insert(PhotoRecord(id: info.id, projectID: projectID, caption: caption, date: date, data: data))
        persist()
        return info
    }

    public func updateCaption(_ caption: String, for photoID: PhotoInfo.ID) {
        record(PhotoRecord.self, id: photoID)?.caption = caption
        persist()
    }

    public func deletePhoto(_ photoID: PhotoInfo.ID) {
        if let photo = record(PhotoRecord.self, id: photoID) { context.delete(photo) }
        persist()
    }

    /// The JPEG for a photo, read from disk on demand.
    public func imageData(for photoID: PhotoInfo.ID) -> Data? {
        record(PhotoRecord.self, id: photoID)?.data
    }

    // MARK: - Categories

    public func save(_ category: ProjectCategory) {
        if let existing = record(CategoryRecord.self, id: category.id) {
            existing.update(from: category)
        } else {
            context.insert(CategoryRecord(category))
        }
        persist()
    }

    /// Deletes the category. Its projects stay, without a category.
    public func delete(_ category: ProjectCategory) {
        let id: UUID? = category.id
        if let projects = try? context.fetch(FetchDescriptor<ProjectRecord>(predicate: #Predicate { $0.categoryID == id })) {
            projects.forEach { $0.categoryID = nil }
        }
        if let record = record(CategoryRecord.self, id: category.id) { context.delete(record) }
        persist()
    }

    /// Deletes every project and photo, and puts back the starter categories.
    public func deleteAll() {
        do {
            try context.delete(model: PhotoRecord.self)
            try context.delete(model: ProjectRecord.self)
            try context.delete(model: CategoryRecord.self)
        } catch {
            lastError = error.localizedDescription
        }
        for (index, category) in ProjectCategory.starters.enumerated() {
            context.insert(CategoryRecord(category, created: .now.addingTimeInterval(Double(index))))
        }
        persist()
    }

    // MARK: - Plumbing

    private func record<T: PersistentModel>(_ type: T.Type, id: UUID) -> T? {
        // Each model has its own `id`, so build the predicate per type.
        switch type {
        case is ProjectRecord.Type:
            return try? context.fetch(FetchDescriptor<ProjectRecord>(predicate: #Predicate { $0.id == id })).first as? T
        case is CategoryRecord.Type:
            return try? context.fetch(FetchDescriptor<CategoryRecord>(predicate: #Predicate { $0.id == id })).first as? T
        case is PhotoRecord.Type:
            return try? context.fetch(FetchDescriptor<PhotoRecord>(predicate: #Predicate { $0.id == id })).first as? T
        default:
            return nil
        }
    }

    private func persist() {
        do {
            try context.save()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        reload()
    }

    private func reload() {
        do {
            categories = try context.fetch(FetchDescriptor<CategoryRecord>(sortBy: [SortDescriptor(\.created)])).map(\.category)
            // Photo details only; the image data stays on disk until a view asks for it.
            var photoInfo = FetchDescriptor<PhotoRecord>(sortBy: [SortDescriptor(\.date)])
            photoInfo.propertiesToFetch = [\.id, \.projectID, \.caption, \.date]
            let photos = Dictionary(grouping: try context.fetch(photoInfo), by: \.projectID)
            projects = try context.fetch(FetchDescriptor<ProjectRecord>(sortBy: [SortDescriptor(\.created, order: .reverse)]))
                .map { $0.project(photos: photos[$0.id]?.map(\.info) ?? []) }
        } catch {
            lastError = error.localizedDescription
        }
    }
}

extension PhotoDoStore {
    /// A store with sample projects, for previews.
    public static func preview() -> PhotoDoStore {
        let store = PhotoDoStore(inMemory: true)
        let home = store.categories.first { $0.name == String(localized: "Home") }
        store.save(Project(name: "Paint the fence", notes: "Sage green, two coats.", categoryID: home?.id,
                           isUrgent: true, created: .now.addingTimeInterval(-86_400 * 3), budget: 120,
                           tasks: [ProjectTask(text: "Buy paint", isDone: true), ProjectTask(text: "Sand the boards", isDone: true),
                                   ProjectTask(text: "First coat"), ProjectTask(text: "Second coat")],
                           expenses: [ProjectExpense(title: "Paint", amount: 64.5), ProjectExpense(title: "Brushes", amount: 18)]))
        for template in ProjectTemplate.library.prefix(2) {
            var project = template.makeProject(categories: store.categories)
            project.isFavorite = template.id == "grocery"
            store.save(project)
        }
        return store
    }
}

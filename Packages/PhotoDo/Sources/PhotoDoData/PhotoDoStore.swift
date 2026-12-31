import Foundation
import ImageIO
import Observation
import SwiftData
import UniformTypeIdentifiers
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
    /// A storage failure the person should hear about. The UI shows it, then sets it back to `nil`.
    public var problem: StorageProblem?
    /// `true` when the saved projects couldn't be opened and PhotoDo is running on a temporary,
    /// in-memory store. Anything added in this state doesn't survive quitting the app.
    public private(set) var isTemporary = false

    private let context: ModelContext

    /// - Parameters:
    ///   - inMemory: Use `true` for previews and tests.
    ///   - seed: Add the starter categories when the store is empty.
    public convenience init(inMemory: Bool = false, seed: Bool = true) {
        self.init(inMemory: inMemory, seed: seed, storeURL: nil)
    }

    /// - Parameter storeURL: Where to keep the database; `nil` uses the default location. Tests use
    ///   it to make opening fail.
    init(inMemory: Bool, seed: Bool, storeURL: URL?) {
        let schema = Schema([CategoryRecord.self, ProjectRecord.self, PhotoRecord.self])
        let configuration = if inMemory {
            ModelConfiguration(isStoredInMemoryOnly: true)
        } else if let storeURL {
            ModelConfiguration(url: storeURL)
        } else {
            ModelConfiguration()
        }
        do {
            let container = try ModelContainer(for: schema, configurations: configuration)
            context = ModelContext(container)
        } catch {
            // Keep the app usable on a temporary store, and leave the saved file alone so the
            // projects can come back on a later launch. The UI must tell the person nothing is kept.
            let fallback = try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            context = ModelContext(fallback)
            isTemporary = true
            problem = .couldNotOpen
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
            report(.couldNotSave)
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
            report(.couldNotSave)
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

    @discardableResult
    private func persist() -> Bool {
        defer { reload() }
        do {
            try context.save()
            return true
        } catch {
            report(.couldNotSave)
            return false
        }
    }

    /// Records a problem without hiding a more serious one that hasn't been shown yet.
    private func report(_ new: StorageProblem) {
        if problem != .couldNotOpen { problem = new }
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
            report(.couldNotOpen)
        }
    }
}

extension PhotoDoStore {
    /// A store with sample projects, for previews and App Store screenshots. Nothing is saved.
    ///
    /// - Parameter photoFolder: Optional folder of JPEG or HEIC photos. A photo whose file name
    ///   starts with a sample project's key (`fence`, `garden`, `trip`, `faucet`) is attached to
    ///   that project, so screenshots can show real photos without shipping any.
    public static func preview(photoFolder: URL? = nil) -> PhotoDoStore {
        let store = PhotoDoStore(inMemory: true)
        func category(_ name: String) -> ProjectCategory.ID? {
            store.categories.first { $0.name == String(localized: String.LocalizationValue(name)) }?.id
        }
        let day: TimeInterval = 86_400

        let samples: [(key: String, project: Project)] = [
            ("garden", Project(
                name: String(localized: "Spring garden"), notes: String(localized: "Front bed by the walk. Sun until 2 pm."),
                categoryID: category("Home"), isFavorite: true, created: .now.addingTimeInterval(-day * 6), budget: 200,
                tasks: [ProjectTask(text: String(localized: "Pull the weeds"), isDone: true),
                        ProjectTask(text: String(localized: "Buy seedlings"), isDone: true),
                        ProjectTask(text: String(localized: "Plant the flower bed")),
                        ProjectTask(text: String(localized: "Set up drip watering")),
                        ProjectTask(text: String(localized: "Spread mulch"))],
                expenses: [ProjectExpense(title: String(localized: "Seedlings"), amount: Decimal(string: "46.80")!, date: .now.addingTimeInterval(-day * 2)),
                           ProjectExpense(title: String(localized: "Garden soil"), amount: 32, date: .now.addingTimeInterval(-day * 2))])),
            ("fence", Project(
                name: String(localized: "Paint the fence"), notes: String(localized: "Sage green, two coats."),
                categoryID: category("Home"), isUrgent: true, created: .now.addingTimeInterval(-day * 3), budget: 120,
                tasks: [ProjectTask(text: String(localized: "Buy paint"), isDone: true),
                        ProjectTask(text: String(localized: "Sand the boards"), isDone: true),
                        ProjectTask(text: String(localized: "First coat")),
                        ProjectTask(text: String(localized: "Second coat"))],
                expenses: [ProjectExpense(title: String(localized: "Paint"), amount: Decimal(string: "64.50")!),
                           ProjectExpense(title: String(localized: "Brushes"), amount: 18)])),
            ("trip", Project(
                name: String(localized: "Weekend in the mountains"), categoryID: category("Family"),
                created: .now.addingTimeInterval(-day * 5), budget: 600,
                tasks: [ProjectTask(text: String(localized: "Book the cabin"), isDone: true),
                        ProjectTask(text: String(localized: "Pack rain jackets")),
                        ProjectTask(text: String(localized: "Download offline maps")),
                        ProjectTask(text: String(localized: "Fill up the car"))],
                expenses: [ProjectExpense(title: String(localized: "Cabin"), amount: 420)])),
            ("offsite", Project(
                name: String(localized: "Team offsite"), categoryID: category("Work"),
                created: .now.addingTimeInterval(-day * 4),
                tasks: [ProjectTask(text: String(localized: "Pick a date"), isDone: true),
                        ProjectTask(text: String(localized: "Reserve a room")),
                        ProjectTask(text: String(localized: "Order lunch"))])),
            ("faucet", Project(
                name: String(localized: "Fix the kitchen faucet"), categoryID: category("Home"),
                created: .now.addingTimeInterval(-day * 9), budget: 40,
                tasks: [ProjectTask(text: String(localized: "Photograph the leak"), isDone: true),
                        ProjectTask(text: String(localized: "Buy a cartridge"), isDone: true),
                        ProjectTask(text: String(localized: "Replace it"), isDone: true)],
                expenses: [ProjectExpense(title: String(localized: "Cartridge"), amount: Decimal(string: "23.99")!)])),
        ]
        for sample in samples { store.save(sample.project) }
        if let template = ProjectTemplate.library.first(where: { $0.id == "grocery" }) {
            var grocery = template.makeProject(categories: store.categories)
            grocery.isFavorite = true
            grocery.created = .now.addingTimeInterval(-day)
            store.save(grocery)
        }

        if let photoFolder,
           let files = try? FileManager.default.contentsOfDirectory(at: photoFolder, includingPropertiesForKeys: nil) {
            for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                let name = file.lastPathComponent.lowercased()
                guard let sample = samples.first(where: { name.hasPrefix($0.key) }),
                      let jpeg = SamplePhoto.jpeg(from: file) else { continue }
                store.addPhoto(jpeg, to: sample.project.id, date: sample.project.created)
            }
        }
        return store
    }
}


/// Turns a photo file into a JPEG no larger than the app keeps, for sample data.
private enum SamplePhoto {
    static func jpeg(from url: URL, maxPixels: Int = 2_048) -> Data? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: maxPixels,
              ] as CFDictionary) else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}

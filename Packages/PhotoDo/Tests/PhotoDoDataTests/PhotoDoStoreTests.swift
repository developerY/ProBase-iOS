import Foundation
import Testing
@testable import PhotoDoData
import PhotoDoModel

@MainActor
@Suite struct PhotoDoStoreTests {
    @Test func seedsStarterCategoriesOnce() {
        let store = PhotoDoStore(inMemory: true)
        #expect(store.categories.map(\.name) == ProjectCategory.starters.map(\.name))
        #expect(PhotoDoStore(inMemory: true, seed: false).categories.isEmpty)
    }

    @Test func projectRoundTripKeepsTasksExpensesAndBudget() throws {
        let store = PhotoDoStore(inMemory: true, seed: false)
        let project = Project(name: "Deck", budget: Decimal(string: "250.75")!,
                              tasks: [ProjectTask(text: "Sand"), ProjectTask(text: "Stain", isDone: true)],
                              expenses: [ProjectExpense(title: "Stain", amount: Decimal(string: "42.10")!)])
        store.save(project)
        let saved = try #require(store.project(id: project.id))
        #expect(saved.budget == Decimal(string: "250.75")!)
        #expect(saved.tasks == project.tasks)
        #expect(saved.expenses.map(\.amount) == [Decimal(string: "42.10")!])
    }

    @Test func toggleMovesDoneTaskDown() throws {
        let store = PhotoDoStore(inMemory: true, seed: false)
        let first = ProjectTask(text: "First")
        let project = Project(name: "P", tasks: [first, ProjectTask(text: "Second")])
        store.save(project)
        store.toggle(first, in: project.id, doneToBottom: true)
        let saved = try #require(store.project(id: project.id))
        #expect(saved.tasks.map(\.text) == ["Second", "First"])
        #expect(saved.tasks.last?.isDone == true)
    }

    @Test func photosLoadOnDemandAndGoWithTheProject() throws {
        let store = PhotoDoStore(inMemory: true, seed: false)
        let project = Project(name: "Fix")
        store.save(project)
        let photo = store.addPhoto(Data([1, 2, 3]), caption: "Before", to: project.id)
        store.addPhoto(Data([4]), to: project.id, date: .now.addingTimeInterval(10))

        let saved = try #require(store.project(id: project.id))
        #expect(saved.photos.count == 2)
        #expect(saved.photos.first?.caption == "Before")
        #expect(store.imageData(for: photo.id) == Data([1, 2, 3]))

        store.updateCaption("After", for: photo.id)
        #expect(store.project(id: project.id)?.photos.first?.caption == "After")

        store.deletePhoto(photo.id)
        #expect(store.project(id: project.id)?.photos.count == 1)

        store.delete(saved)
        #expect(store.projects.isEmpty)
        #expect(store.imageData(for: photo.id) == nil)
    }

    @Test func deletingACategoryKeepsItsProjects() throws {
        let store = PhotoDoStore(inMemory: true)
        let home = try #require(store.categories.first)
        let project = Project(name: "Shelves", categoryID: home.id)
        store.save(project)
        store.delete(home)
        #expect(!store.categories.contains { $0.id == home.id })
        #expect(store.project(id: project.id)?.categoryID == nil)
    }

    @Test func deleteAllRestoresStarters() {
        let store = PhotoDoStore(inMemory: true)
        store.save(ProjectCategory(name: "Garden"))
        store.save(Project(name: "Weed"))
        store.deleteAll()
        #expect(store.projects.isEmpty)
        #expect(store.categories.map(\.name) == ProjectCategory.starters.map(\.name))
        #expect(store.problem == nil)
    }

    @Test func unopenableStoreFallsBackAndReportsIt() throws {
        // A regular file where the database's folder should be makes opening fail.
        let blocker = FileManager.default.temporaryDirectory.appending(path: "photodo-blocker-\(UUID())")
        try Data("x".utf8).write(to: blocker)
        defer { try? FileManager.default.removeItem(at: blocker) }

        let store = PhotoDoStore(inMemory: false, seed: true, storeURL: blocker.appending(path: "PhotoDo.store"))

        #expect(store.problem == .couldNotOpen)
        #expect(store.isTemporary)
        // Still usable, and the open failure stays the one to show.
        store.save(Project(name: "Shelves"))
        #expect(store.projects.count == 1)
        #expect(store.problem == .couldNotOpen)
    }

    @Test func sampleDataHasProjectsAndNoProblem() {
        let store = PhotoDoStore.preview()
        #expect(store.projects.count == 6)
        #expect(store.projects.allSatisfy { $0.categoryID != nil })
        #expect(store.problem == nil)
        #expect(!store.isTemporary)
    }
}

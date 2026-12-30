import Foundation
import Testing
@testable import PhotoDoModel

@Suite struct ProjectTests {
    @Test func progressAndCompletion() {
        var project = Project(name: "Fence")
        #expect(project.progress == nil)
        #expect(!project.isComplete)

        project.tasks = [ProjectTask(text: "a", isDone: true), ProjectTask(text: "b"), ProjectTask(text: "c"), ProjectTask(text: "d", isDone: true)]
        #expect(project.progress == 0.5)
        #expect(project.openCount == 2)

        for index in project.tasks.indices { project.tasks[index].isDone = true }
        #expect(project.isComplete)
    }

    @Test func budgetMath() {
        var project = Project(name: "Paint", budget: 100,
                              expenses: [ProjectExpense(title: "Paint", amount: Decimal(string: "64.50")!),
                                         ProjectExpense(title: "Brush", amount: 18)])
        #expect(project.spent == Decimal(string: "82.50")!)
        #expect(project.remaining == Decimal(string: "17.50")!)
        #expect(!project.isOverBudget)
        #expect(abs((project.budgetUsed ?? 0) - 0.825) < 0.0001)

        project.expenses.append(ProjectExpense(title: "Tape", amount: 30))
        #expect(project.isOverBudget)
        #expect(project.budgetUsed == 1)

        project.budget = nil
        #expect(project.remaining == nil)
        #expect(project.budgetUsed == nil)
        #expect(!project.isOverBudget)
    }

    @Test func doneTasksMoveDownKeepingOrder() {
        var project = Project(name: "List", tasks: [
            ProjectTask(text: "1", isDone: true), ProjectTask(text: "2"), ProjectTask(text: "3", isDone: true), ProjectTask(text: "4"),
        ])
        project.sortDoneToBottom()
        #expect(project.tasks.map(\.text) == ["2", "4", "1", "3"])
    }

    @Test func searchCoversNameNotesAndTasks() {
        let project = Project(name: "Garage", notes: "Before winter", tasks: [ProjectTask(text: "Buy shelving")])
        #expect(project.matches(""))
        #expect(project.matches("garage"))
        #expect(project.matches("WINTER"))
        #expect(project.matches("shelving garage"))
        #expect(!project.matches("kitchen"))
    }

    @Test func templateFilesIntoMatchingCategory() {
        let categories = ProjectCategory.starters
        let template = ProjectTemplate.library.first { $0.id == "grocery" }!
        let project = template.makeProject(categories: categories)
        #expect(project.categoryID == categories.first { $0.name == "Errands" }?.id)
        #expect(project.tasks.count == template.tasks.count)
        #expect(project.tasks.allSatisfy { !$0.isDone })
        #expect(project.budget == 150)

        let loose = template.makeProject(categories: [])
        #expect(loose.categoryID == nil)
    }
}

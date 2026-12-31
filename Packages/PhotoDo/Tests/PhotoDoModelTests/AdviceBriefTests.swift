import Foundation
import Testing
import PhotoDoModel

@Suite struct AdviceBriefTests {
    private func money(_ amount: Decimal) -> String { "$\(amount)" }

    @Test func briefDescribesTheProject() {
        let project = Project(
            name: "Paint the fence", notes: "Sage green", isUrgent: true, budget: 100,
            tasks: [ProjectTask(text: "Buy paint", isDone: true), ProjectTask(text: "First coat")],
            expenses: [ProjectExpense(title: "Paint", amount: 60)],
            photos: [PhotoInfo(), PhotoInfo()]
        )
        let brief = project.adviceBrief(categoryName: "Home", money: money)
        #expect(brief.contains("Project: Paint the fence"))
        #expect(brief.contains("Category: Home"))
        #expect(brief.contains("Marked urgent"))
        #expect(brief.contains("Notes: Sage green"))
        #expect(brief.contains("Checklist (1 of 2 done):"))
        #expect(brief.contains("- [done] Buy paint"))
        #expect(brief.contains("- [to do] First coat"))
        #expect(brief.contains("Total budget: $100"))
        #expect(brief.contains("Spent so far: $60"))
        #expect(brief.contains("Still available: $40"))
        #expect(brief.contains("- Paint: $60"))
        #expect(brief.contains("Photos attached: 2"))
    }

    @Test func briefSaysWhenOverBudgetOrEmpty() {
        let over = Project(name: "Deck", budget: 50, expenses: [ProjectExpense(title: "Wood", amount: 80)])
        #expect(over.adviceBrief(categoryName: nil, money: money).contains("Over budget by: $30"))

        let empty = Project(name: "Idea")
        let brief = empty.adviceBrief(categoryName: nil, money: money)
        #expect(brief.contains("Checklist: empty"))
        #expect(brief.contains("Total budget: none"))
        #expect(!brief.contains("Category:"))
    }

    @Test func briefClipsLongChecklistsAndNotes() {
        let tasks = (1...40).map { ProjectTask(text: "Step \($0)") }
        let project = Project(name: "Big", notes: String(repeating: "a", count: 2_000), tasks: tasks)
        let brief = project.adviceBrief(categoryName: nil, money: money)
        #expect(brief.contains("- [to do] Step 30"))
        #expect(!brief.contains("Step 31\n"))
        #expect(brief.contains("- and 10 more"))
        #expect(brief.contains(String(repeating: "a", count: Project.adviceNotesLimit) + "…"))
    }

    @Test func addTasksSkipsDuplicatesAndGoesAboveDoneOnes() {
        var project = Project(name: "P", tasks: [ProjectTask(text: "Open"), ProjectTask(text: "Done", isDone: true)])
        let added = project.addTasks(["New one", "open", "  ", "Another", "new ONE"], doneToBottom: true)
        #expect(added == 2)
        #expect(project.tasks.map(\.text) == ["Open", "New one", "Another", "Done"])

        var appended = Project(name: "P", tasks: [ProjectTask(text: "Done", isDone: true)])
        appended.addTasks(["Last"], doneToBottom: false)
        #expect(appended.tasks.map(\.text) == ["Done", "Last"])
    }
}

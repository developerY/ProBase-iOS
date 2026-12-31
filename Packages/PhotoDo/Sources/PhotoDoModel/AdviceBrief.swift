import Foundation

extension Project {
    /// The most checklist items and expenses an advice brief lists. The on-device model has a
    /// small context window, and the first items say enough about a project.
    public static let adviceItemLimit = 30
    /// The longest notes an advice brief includes, in characters.
    public static let adviceNotesLimit = 800

    /// A plain-text description of the project for Smart Advice: name, category, notes,
    /// checklist, budget and expenses. Photos are only counted; they're never described or sent.
    ///
    /// - Parameters:
    ///   - categoryName: The project's category, or `nil` when it has none.
    ///   - money: Formats an amount in the user's currency.
    public func adviceBrief(categoryName: String?, money: (Decimal) -> String) -> String {
        var lines = ["Project: \(name)"]
        if let categoryName { lines.append("Category: \(categoryName)") }
        if isUrgent { lines.append("Marked urgent") }

        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNotes.isEmpty {
            let clipped = trimmedNotes.count > Self.adviceNotesLimit
                ? String(trimmedNotes.prefix(Self.adviceNotesLimit)) + "…"
                : trimmedNotes
            lines.append("Notes: \(clipped)")
        }

        if tasks.isEmpty {
            lines.append("Checklist: empty")
        } else {
            lines.append("Checklist (\(doneCount) of \(tasks.count) done):")
            for task in tasks.prefix(Self.adviceItemLimit) {
                lines.append("- [\(task.isDone ? "done" : "to do")] \(task.text)")
            }
            if tasks.count > Self.adviceItemLimit {
                lines.append("- and \(tasks.count - Self.adviceItemLimit) more")
            }
        }

        if let budget {
            let left = remaining ?? 0
            lines.append("Total budget: \(money(budget))")
            lines.append("Spent so far: \(money(spent))")
            lines.append(left < 0 ? "Over budget by: \(money(-left))" : "Still available: \(money(left))")
        } else {
            lines.append("Total budget: none")
            if !expenses.isEmpty { lines.append("Spent so far: \(money(spent))") }
        }
        if !expenses.isEmpty {
            lines.append("Expenses:")
            for expense in expenses.prefix(Self.adviceItemLimit) {
                lines.append("- \(expense.title): \(money(expense.amount))")
            }
            if expenses.count > Self.adviceItemLimit {
                lines.append("- and \(expenses.count - Self.adviceItemLimit) more")
            }
        }

        if !photos.isEmpty { lines.append("Photos attached: \(photos.count)") }
        return lines.joined(separator: "\n")
    }

    /// Adds tasks that aren't already on the checklist (ignoring case), above any finished ones
    /// when `doneToBottom` is on. Returns how many were added.
    @discardableResult
    public mutating func addTasks(_ texts: [String], doneToBottom: Bool) -> Int {
        var existing = Set(tasks.map { $0.text.lowercased() })
        var insertAt = doneToBottom ? (tasks.firstIndex(where: \.isDone) ?? tasks.count) : tasks.count
        var added = 0
        for text in texts {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, existing.insert(trimmed.lowercased()).inserted else { continue }
            tasks.insert(ProjectTask(text: trimmed), at: insertAt)
            insertAt += 1
            added += 1
        }
        return added
    }
}

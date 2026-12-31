import FoundationModels
import OSLog
import SwiftUI
import PhotoDoModel
import PhotoDoData
import PhotoDoUI

/// Advice about one project, written by the on-device Apple Intelligence model.
/// Properties are in the order they stream in, so the summary appears first.
@Generable
struct ProjectAdvice {
    @Guide(description: "One or two sentences on where the project stands and the most useful next step.")
    var summary: String

    @Guide(description: "Practical, specific tips for finishing this project. One sentence each.", .maximumCount(4))
    var tips: [String]

    @Guide(description: "Things that could go wrong or be forgotten. One sentence each.", .maximumCount(3))
    var risks: [String]

    @Guide(description: "One sentence of advice about spending for this project, without repeating any amounts. An empty string when the project has no budget and no expenses.")
    var budget: String

    @Guide(description: "New steps that are missing from the checklist, each a short action of 2 to 7 words. Never repeat or reword a step that's already on the checklist. Empty when nothing is missing.", .maximumCount(5))
    var suggestedTasks: [String]
}

/// Asks the on-device model for advice. Nothing leaves the device.
enum ProjectAdvisor {
    static let logger = Logger(subsystem: "com.zoewave.probase.photodo", category: "SmartAdvice")

    /// Whether to offer Smart Advice at all: hidden only on devices that can't run Apple Intelligence.
    static var isSupported: Bool {
        if case .unavailable(.deviceNotEligible) = SystemLanguageModel.default.availability { return false }
        return true
    }

    /// Why advice can't be written right now, or `nil` when the model is ready.
    static var unavailableMessage: LocalizedStringResource? {
        switch SystemLanguageModel.default.availability {
        case .available:
            nil
        case .unavailable(.appleIntelligenceNotEnabled):
            "Turn on Apple Intelligence in Settings to get Smart Advice."
        case .unavailable(.modelNotReady):
            "Apple Intelligence is still getting ready on this device. Try again in a little while."
        case .unavailable:
            "Smart Advice isn't available on this device."
        }
    }

    static func makeSession() -> LanguageModelSession {
        // Fixed, trusted instructions. The project's details only go in the prompt.
        LanguageModelSession {
            """
            You are a practical project helper in PhotoDo, a checklist app. The user shares one \
            of their projects: its name, category, notes, checklist, budget and expenses. Give \
            short, specific, encouraging advice that helps them finish it. Base your advice on the \
            project's details. Don't invent prices, dates or facts about the user, and don't restate \
            the budget figures. Write in the same language as the project's details.
            """
        }
    }

    /// Streams advice for the brief, calling `update` with each partial result.
    static func stream(
        brief: String,
        session: LanguageModelSession,
        update: (ProjectAdvice.PartiallyGenerated) -> Void
    ) async throws {
        let stream = session.streamResponse(generating: ProjectAdvice.self) {
            "Here is my project. What advice do you have?"
            brief
        }
        for try await snapshot in stream {
            update(snapshot.content)
        }
    }

    /// Whether a failed request is worth repeating on its own. The first request after launch can
    /// fail while Apple Intelligence's safety checks are still loading, and a second try works.
    /// Errors about the project itself (guardrails, refusals, language, length) aren't retried.
    static func isWorthRetrying(_ error: Error) -> Bool {
        if error is CancellationError { return false }
        if #available(iOS 27.0, *), let error = error as? LanguageModelError {
            switch error {
            case .guardrailViolation, .refusal, .unsupportedLanguageOrLocale, .contextSizeExceeded:
                return false
            default:
                return true
            }
        }
        if let error = error as? LanguageModelSession.GenerationError {
            switch error {
            case .guardrailViolation, .refusal, .unsupportedLanguageOrLocale, .exceededContextWindowSize:
                return false
            default:
                return true
            }
        }
        return true
    }

    /// A message for an error, written for the person using the app.
    static func message(for error: Error) -> LocalizedStringResource {
        logger.error("Smart Advice failed: \(String(describing: error), privacy: .public)")
        if #available(iOS 27.0, *), let error = error as? LanguageModelError {
            switch error {
            case .guardrailViolation, .refusal:
                return "Apple Intelligence can't give advice about this project."
            case .unsupportedLanguageOrLocale:
                return "Smart Advice doesn't support this project's language yet."
            case .contextSizeExceeded:
                return "This project is too long for Smart Advice. Try shortening its notes."
            case .rateLimited:
                return "Apple Intelligence is busy. Try again in a moment."
            default:
                return "Smart Advice couldn't finish. Try again."
            }
        }
        if let error = error as? LanguageModelSession.GenerationError {
            switch error {
            case .guardrailViolation, .refusal:
                return "Apple Intelligence can't give advice about this project."
            case .unsupportedLanguageOrLocale:
                return "Smart Advice doesn't support this project's language yet."
            case .exceededContextWindowSize:
                return "This project is too long for Smart Advice. Try shortening its notes."
            case .rateLimited:
                return "Apple Intelligence is busy. Try again in a moment."
            default:
                break
            }
        }
        return "Smart Advice couldn't finish. Try again."
    }
}

/// Smart Advice for one project, with one-tap adding of suggested tasks.
struct SmartAdviceSheet: View {
    let projectID: Project.ID
    @Environment(PhotoDoStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PhotoDoSettingsKeys.doneToBottom) private var doneToBottom = true

    @State private var advice: ProjectAdvice.PartiallyGenerated?
    @State private var working = false
    @State private var failure: LocalizedStringResource?
    @State private var run = 0
    /// Checklist items when this advice was requested, lowercased. Suggestions matching them are
    /// hidden, while ones the person adds from this sheet stay visible with a checkmark.
    @State private var startingTasks: Set<String> = []

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Smart Advice")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", role: .confirm) { dismiss() }
                    }
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Try Again", systemImage: "arrow.clockwise") { run += 1 }
                            .disabled(working || ProjectAdvisor.unavailableMessage != nil)
                    }
                }
        }
        .task(id: run) { await generate() }
        // Pulling the sheet down mid-way would throw away advice that's still being written.
        .interactiveDismissDisabled(working)
        // On iPad, a page-sized sheet shows the whole answer instead of a narrow form.
        .presentationSizing(.page)
    }

    @ViewBuilder private var content: some View {
        if let message = ProjectAdvisor.unavailableMessage {
            ContentUnavailableView {
                Label("Smart Advice Unavailable", systemImage: "sparkles")
            } description: {
                Text(message)
            }
        } else if let failure, advice == nil {
            ContentUnavailableView {
                Label("No Advice", systemImage: "exclamationmark.bubble")
            } description: {
                Text(failure)
            } actions: {
                Button("Try Again") { run += 1 }
            }
        } else if let advice {
            adviceList(advice)
        } else {
            ProgressView("Reading your project…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func adviceList(_ advice: ProjectAdvice.PartiallyGenerated) -> some View {
        let project = store.project(id: projectID)
        let existing = Set((project?.tasks ?? []).map { $0.text.lowercased() })
        // Checklist items don't end in a period, so drop one if the model adds it.
        let suggestions = (advice.suggestedTasks ?? [])
            .map { $0.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "."))) }
            .filter { !$0.isEmpty && !startingTasks.contains($0.lowercased()) }
        let addable = suggestions.filter { !existing.contains($0.lowercased()) }

        return List {
            if let summary = advice.summary, !summary.isEmpty {
                Section {
                    Text(summary)
                        .font(.body.weight(.medium))
                        .padding(.vertical, 2)
                } header: {
                    if let project { Text(project.name) }
                }
            }

            points(advice.tips, title: "Tips", systemImage: "lightbulb.fill", tint: .yellow)
            points(advice.risks, title: "Watch Out For", systemImage: "exclamationmark.triangle.fill", tint: .orange)

            if let project, project.budget != nil || !project.expenses.isEmpty {
                Section("Budget") {
                    // The figures come from the project, never from the model.
                    budgetFigures(project)
                    if let budget = advice.budget, !budget.isEmpty {
                        Label {
                            Text(budget)
                        } icon: {
                            Image(systemName: "banknote.fill")
                                .foregroundStyle(.green)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }

            if !suggestions.isEmpty {
                Section {
                    ForEach(suggestions, id: \.self) { text in
                        let added = existing.contains(text.lowercased())
                        Button {
                            add([text])
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: added ? "checkmark.circle.fill" : "plus.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(added ? Color.green : Color.accentColor)
                                    .contentTransition(.symbolEffect(.replace))
                                    .accessibilityHidden(true)
                                Text(text)
                                    .foregroundStyle(added ? .secondary : .primary)
                                Spacer(minLength: 0)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .disabled(added || working)
                        .accessibilityLabel(Text(text))
                        .accessibilityValue(added ? Text("On the checklist") : Text("Not added"))
                        .accessibilityHint(added ? Text("") : Text("Adds this task to the checklist"))
                    }
                    if addable.count > 1 && !working {
                        Button("Add All to Checklist", systemImage: "text.badge.plus") { add(addable) }
                    }
                } header: {
                    Text("Suggested Tasks")
                }
            }

            Section {
                if working {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Writing advice…").foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("Written on this device by Apple Intelligence. Your project never leaves your device. Advice can be wrong, so check anything important.")
            }
        }
    }

    @ViewBuilder
    private func points(_ items: [String]?, title: LocalizedStringKey, systemImage: String, tint: Color) -> some View {
        let items = (items ?? []).filter { !$0.isEmpty }
        if !items.isEmpty {
            Section(title) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    Label {
                        Text(item)
                    } icon: {
                        Image(systemName: systemImage)
                            .foregroundStyle(tint)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }

    private func budgetFigures(_ project: Project) -> some View {
        Group {
            if let budget = project.budget {
                LabeledContent("Spent", value: "\(Money.text(project.spent)) of \(Money.text(budget))")
                LabeledContent(project.isOverBudget ? "Over Budget" : "Left to Spend") {
                    Text(Money.text(abs(project.remaining ?? 0)))
                        .foregroundStyle(project.isOverBudget ? .red : .secondary)
                }
            } else {
                LabeledContent("Spent", value: Money.text(project.spent))
            }
        }
        .monospacedDigit()
    }

    private func add(_ texts: [String]) {
        guard var project = store.project(id: projectID) else { return }
        withAnimation(.snappy) {
            if project.addTasks(texts, doneToBottom: doneToBottom) > 0 {
                store.save(project)
            }
        }
    }

    private func generate() async {
        guard ProjectAdvisor.unavailableMessage == nil,
              let project = store.project(id: projectID) else { return }
        let brief = project.adviceBrief(categoryName: store.category(id: project.categoryID)?.name,
                                        money: Money.text)
        startingTasks = Set(project.tasks.map { $0.text.trimmingCharacters(in: .whitespaces).lowercased() })
        advice = nil
        failure = nil
        working = true
        defer { working = false }

        // Try twice: the first request after launch can fail while the model is still loading.
        for attempt in 1...2 {
            do {
                let session = ProjectAdvisor.makeSession()
                session.prewarm()
                try await ProjectAdvisor.stream(brief: brief, session: session) { snapshot in
                    advice = snapshot
                }
                return
            } catch is CancellationError {
                // The sheet closed or Try Again started a new run.
                return
            } catch {
                guard attempt == 1, advice == nil, ProjectAdvisor.isWorthRetrying(error) else {
                    failure = ProjectAdvisor.message(for: error)
                    return
                }
                ProjectAdvisor.logger.notice("Smart Advice retrying after: \(String(describing: error), privacy: .public)")
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
            }
        }
    }
}

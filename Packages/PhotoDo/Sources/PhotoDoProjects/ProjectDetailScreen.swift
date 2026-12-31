import PhotosUI
import SwiftUI
import PhotoDoModel
import PhotoDoData
import PhotoDoUI

/// One project: checklist, photos and budget. Always shows the latest saved version.
struct ProjectDetailScreen: View {
    let id: Project.ID
    @Environment(PhotoDoStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PhotoDoSettingsKeys.doneToBottom) private var doneToBottom = true

    @State private var newTask = ""
    @FocusState private var addingTask: Bool
    @State private var renaming: ProjectTask?
    @State private var renameText = ""
    @State private var editing: Project?
    @State private var addingExpense = false
    @State private var viewing: PhotoInfo?
    @State private var picked: [PhotosPickerItem] = []
    @State private var showingCamera = false
    @State private var showingLibrary = false
    @State private var importing = false
    @State private var confirmingDelete = false
    @State private var advising = false

    var body: some View {
        if let project = store.project(id: id) {
            content(project)
        } else {
            ContentUnavailableView("Project Deleted", systemImage: "trash")
        }
    }

    private func content(_ project: Project) -> some View {
        let category = store.category(id: project.categoryID)
        return List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        CategoryBadge(category: category, size: 26)
                        Text(category?.name ?? String(localized: "No Category"))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if project.isUrgent {
                            Label("Urgent", systemImage: "exclamationmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.red)
                        }
                        if project.isArchived {
                            Label("Archived", systemImage: "archivebox.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.indigo)
                        }
                    }
                    Text(project.name)
                        .font(.title.bold())
                        .accessibilityAddTraits(.isHeader)
                    if !project.notes.isEmpty {
                        Text(project.notes)
                            .foregroundStyle(.secondary)
                    }
                    if !project.tasks.isEmpty {
                        HStack {
                            TaskProgressBar(project: project)
                            Text(taskSummary(project))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(project.isComplete ? .green : .secondary)
                                .fixedSize()
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            if ProjectAdvisor.isSupported {
                Section {
                    Button {
                        advising = true
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Smart Advice")
                                    .foregroundStyle(Color.primary)
                                Text("Tips, risks and missing tasks for this project")
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                            }
                        } icon: {
                            Image(systemName: "sparkles")
                                .foregroundStyle(.purple)
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityHint(Text("Written on this device by Apple Intelligence"))
                }
            }

            checklist(project)
            photos(project)
            budget(project)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(project.isFavorite ? "Unfavorite" : "Favorite",
                       systemImage: project.isFavorite ? "star.fill" : "star") {
                    var changed = project
                    changed.isFavorite.toggle()
                    store.save(changed)
                }
                .tint(project.isFavorite ? .yellow : nil)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu("More", systemImage: "ellipsis") {
                    Button("Edit Project", systemImage: "pencil") { editing = project }
                    Button(project.isUrgent ? "Not Urgent" : "Mark Urgent",
                           systemImage: project.isUrgent ? "exclamationmark.circle" : "exclamationmark.circle.fill") {
                        var changed = project
                        changed.isUrgent.toggle()
                        store.save(changed)
                    }
                    Button(project.isArchived ? "Restore from Archive" : "Archive",
                           systemImage: project.isArchived ? "tray.and.arrow.up" : "archivebox") {
                        var changed = project
                        changed.isArchived.toggle()
                        store.save(changed)
                    }
                    Divider()
                    Button("Delete Project", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                }
            }
        }
        .confirmationDialog("Delete “\(project.name)”?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Project", role: .destructive) {
                store.delete(project)
                dismiss()
            }
        } message: {
            Text("Its tasks, photos and expenses are deleted too. This can't be undone.")
        }
        .sheet(item: $editing) { project in
            ProjectEditor(project: project, isNew: false)
        }
        .sheet(isPresented: $advising) {
            SmartAdviceSheet(projectID: project.id)
        }
        .sheet(isPresented: $addingExpense) {
            ExpenseEditor { expense in
                var changed = project
                changed.expenses.append(expense)
                store.save(changed)
            }
        }
        .sheet(item: $viewing) { photo in
            PhotoViewer(projectID: project.id, startAt: photo.id)
        }
        .fullScreenCover(isPresented: $showingCamera) {
            CameraPicker { image in
                Task {
                    if let data = await PhotoImport.shrink(image) {
                        store.addPhoto(data, to: project.id)
                    }
                }
            }
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showingLibrary, selection: $picked, maxSelectionCount: 10, matching: .images)
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            importing = true
            Task {
                for data in await PhotoImport.load(items) {
                    store.addPhoto(data, to: project.id)
                }
                picked = []
                importing = false
            }
        }
        .alert("Rename Task", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Task", text: $renameText)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                guard let task = renaming else { return }
                let text = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty, var changed = store.project(id: id),
                      let index = changed.tasks.firstIndex(where: { $0.id == task.id }) else { return }
                changed.tasks[index].text = text
                store.save(changed)
            }
        }
    }

    // MARK: - Checklist

    private func checklist(_ project: Project) -> some View {
        Section("Checklist") {
            ForEach(project.tasks) { task in
                Button {
                    withAnimation(.snappy) { store.toggle(task, in: project.id, doneToBottom: doneToBottom) }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(task.isDone ? Color.green : Color.secondary)
                            .contentTransition(.symbolEffect(.replace))
                        Text(task.text)
                            .strikethrough(task.isDone)
                            .foregroundStyle(task.isDone ? .secondary : .primary)
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(task.isDone ? .isSelected : [])
                .accessibilityValue(task.isDone ? Text("Done") : Text("Not done"))
                .contextMenu {
                    Button("Rename", systemImage: "pencil") {
                        renameText = task.text
                        renaming = task
                    }
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        var changed = project
                        changed.tasks.removeAll { $0.id == task.id }
                        store.save(changed)
                    }
                }
            }
            .onDelete { offsets in
                var changed = project
                changed.tasks.remove(atOffsets: offsets)
                store.save(changed)
            }
            .onMove { from, to in
                var changed = project
                changed.tasks.move(fromOffsets: from, toOffset: to)
                store.save(changed)
            }

            HStack(spacing: 12) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                TextField("Add a task", text: $newTask)
                    .focused($addingTask)
                    .submitLabel(.done)
                    .onSubmit { addTask(to: project) }
            }
        }
    }

    private func addTask(to project: Project) {
        let text = newTask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        var changed = project
        // New tasks go above finished ones.
        let firstDone = doneToBottom ? (changed.tasks.firstIndex(where: \.isDone) ?? changed.tasks.count) : changed.tasks.count
        withAnimation { changed.tasks.insert(ProjectTask(text: text), at: firstDone) }
        store.save(changed)
        newTask = ""
        // Keep the keyboard up to add several in a row.
        addingTask = true
    }

    // MARK: - Photos

    private func photos(_ project: Project) -> some View {
        Section {
            if !project.photos.isEmpty || importing {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 6)], spacing: 6) {
                    ForEach(Array(project.photos.enumerated()), id: \.element.id) { index, photo in
                        Button {
                            viewing = photo
                        } label: {
                            StoredPhoto(id: photo.id, pixels: 300)
                                .aspectRatio(1, contentMode: .fit)
                                .clipShape(.rect(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Photo \(index + 1) of \(project.photos.count)"))
                        .accessibilityValue(Text(photo.caption))
                    }
                    if importing {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .aspectRatio(1, contentMode: .fit)
                            .background(.fill.tertiary, in: .rect(cornerRadius: 10))
                    }
                }
                .padding(.vertical, 6)
            }
            HStack(spacing: 10) {
                if CameraPicker.isAvailable {
                    Button {
                        showingCamera = true
                    } label: {
                        Label("Camera", systemImage: "camera.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                Button {
                    showingLibrary = true
                } label: {
                    Label("Library", systemImage: "photo.on.rectangle").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(Text("Choose from Library"))
            }
            .lineLimit(1)
            .listRowSeparator(.hidden)
        } header: {
            Text("Photos")
        } footer: {
            if project.photos.isEmpty {
                Text("Photograph the problem, the progress and the result.")
            }
        }
    }

    // MARK: - Budget

    private func budget(_ project: Project) -> some View {
        Section {
            if let budget = project.budget {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(project.isOverBudget ? "Over Budget" : "Left to Spend")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(project.isOverBudget ? .red : .secondary)
                            Text(Money.text(abs(project.remaining ?? 0)))
                                .font(.title2.bold().monospacedDigit())
                                .foregroundStyle(project.isOverBudget ? .red : .primary)
                        }
                        Spacer()
                        Text("\(Money.text(project.spent)) of \(Money.text(budget))")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: project.budgetUsed ?? 0)
                        .tint(project.isOverBudget ? .red : (project.budgetUsed ?? 0) > 0.85 ? .orange : .green)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            } else if !project.expenses.isEmpty {
                LabeledContent("Spent", value: Money.text(project.spent))
            }

            ForEach(project.expenses) { expense in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(expense.title)
                        Text(expense.date, format: .dateTime.day().month())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(Money.text(expense.amount))
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
            .onDelete { offsets in
                var changed = project
                changed.expenses.remove(atOffsets: offsets)
                store.save(changed)
            }

            Button("Add Expense", systemImage: "plus") { addingExpense = true }
            if project.budget == nil {
                Button("Set a Budget", systemImage: "banknote") { editing = project }
            }
        } header: {
            Text("Budget")
        }
    }
}

#Preview {
    let store = PhotoDoStore.preview()
    NavigationStack { ProjectDetailScreen(id: store.projects.last!.id) }
        .environment(store)
}

import SwiftUI
import PhotoDoModel
import PhotoDoData
import PhotoDoUI

/// Makes or edits a project's name, category, notes, budget and flags.
struct ProjectEditor: View {
    @Environment(PhotoDoStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Project
    private let isNew: Bool
    private let saved: (Project.ID) -> Void
    @FocusState private var focused: Bool
    @FocusState private var budgetFocused: Bool
    @State private var confirmingDiscard = false
    private let original: Project

    init(project: Project, isNew: Bool, saved: @escaping (Project.ID) -> Void = { _ in }) {
        _draft = State(initialValue: project)
        original = project
        self.isNew = isNew
        self.saved = saved
    }

    private var canSave: Bool {
        !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Project Name", text: $draft.name)
                        .font(.headline)
                        .focused($focused)
                    Picker("Category", selection: $draft.categoryID) {
                        Text("None").tag(ProjectCategory.ID?.none)
                        ForEach(store.categories) { category in
                            Label(category.name, systemImage: category.systemImage)
                                .tag(Optional(category.id))
                        }
                    }
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .lineLimit(2...6)
                }

                Section {
                    TextField("No Budget", value: $draft.budget, format: .currency(code: Money.currencyCode))
                        .keyboardType(.decimalPad)
                        .focused($budgetFocused)
                } header: {
                    Text("Budget")
                } footer: {
                    Text("Optional. Expenses you add are taken off it.")
                }

                Section {
                    Toggle("Favorite", systemImage: "star", isOn: $draft.isFavorite)
                    Toggle("Urgent", systemImage: "flag", isOn: $draft.isUrgent)
                }

                if isNew && !draft.tasks.isEmpty {
                    Section("Checklist") {
                        ForEach(draft.tasks) { task in
                            Text(task.text)
                        }
                        .onDelete { draft.tasks.remove(atOffsets: $0) }
                    }
                }
            }
            .navigationTitle(isNew ? "New Project" : "Edit Project")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(KeyboardDoneButton(focused: $budgetFocused))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) {
                        if draft != original { confirmingDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog(isNew ? "Discard this project?" : "Discard your changes?",
                                        isPresented: $confirmingDiscard, titleVisibility: .visible) {
                        Button("Discard", role: .destructive) { dismiss() }
                        Button("Keep Editing", role: .cancel) {}
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", role: .confirm) {
                        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.save(draft)
                        dismiss()
                        if isNew { saved(draft.id) }
                    }
                    .disabled(!canSave)
                }
            }
            .interactiveDismissDisabled(draft != original)
            .task { if isNew && draft.name.isEmpty { focused = true } }
        }
    }
}

/// Adds money spent on a project.
struct ExpenseEditor: View {
    @Environment(\.dismiss) private var dismiss
    let add: (ProjectExpense) -> Void
    @State private var title = ""
    @State private var amount: Decimal?
    @State private var date = Date.now
    @FocusState private var amountFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("Amount", value: $amount, format: .currency(code: Money.currencyCode))
                    .keyboardType(.decimalPad)
                    .font(.title2.bold())
                    .focused($amountFocused)
                TextField("What was it for?", text: $title)
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
            }
            .navigationTitle("Add Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", role: .confirm) {
                        guard let amount, amount > 0 else { return }
                        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        add(ProjectExpense(title: name.isEmpty ? String(localized: "Expense") : name, amount: amount, date: date))
                        dismiss()
                    }
                    .disabled((amount ?? 0) <= 0)
                }
            }
            .task { amountFocused = true }
        }
        .presentationDetents([.medium])
    }
}

/// Swipe through a project's photos, add captions, or delete them.
struct PhotoViewer: View {
    @Environment(PhotoDoStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let projectID: Project.ID
    @State private var current: PhotoInfo.ID
    @State private var caption = ""
    @State private var confirmingDelete = false

    init(projectID: Project.ID, startAt: PhotoInfo.ID) {
        self.projectID = projectID
        _current = State(initialValue: startAt)
    }

    var body: some View {
        let photos = store.project(id: projectID)?.photos ?? []
        NavigationStack {
            TabView(selection: $current) {
                ForEach(photos) { photo in
                    StoredPhoto(id: photo.id, pixels: 2000, contentMode: .fit)
                        .background(.black)
                        .tag(photo.id)
                        .accessibilityLabel(photo.caption.isEmpty ? Text("Photo") : Text(photo.caption))
                }
            }
            .tabViewStyle(.page(indexDisplayMode: photos.count > 1 ? .always : .never))
            .background(.black)
            .safeAreaInset(edge: .bottom) {
                TextField("Add a caption", text: $caption)
                    .padding(12)
                    .glassEffect(.regular, in: .capsule)
                    .padding()
                    .onSubmit { store.updateCaption(caption, for: current) }
            }
            .navigationTitle(photos.firstIndex { $0.id == current }.map { "\($0 + 1) of \(photos.count)" } ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    // Plain, not a filled confirm button: on the dark viewer the accent turns pale pink,
                    // and white text on it is hard to read.
                    Button("Done") {
                        store.updateCaption(caption, for: current)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Delete Photo", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                        .confirmationDialog("Delete this photo?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                            Button("Delete Photo", role: .destructive) {
                                let index = photos.firstIndex { $0.id == current } ?? 0
                                store.deletePhoto(current)
                                let remaining = store.project(id: projectID)?.photos ?? []
                                if remaining.isEmpty {
                                    dismiss()
                                } else {
                                    current = remaining[min(index, remaining.count - 1)].id
                                }
                            }
                        }
                }
            }
            .toolbarColorScheme(.dark, for: .navigationBar)
            .environment(\.colorScheme, .dark)
            .onChange(of: current, initial: true) { old, new in
                // Save the caption of the photo you swiped away from.
                if old != new { store.updateCaption(caption, for: old) }
                caption = photos.first { $0.id == new }?.caption ?? ""
            }
        }
    }
}

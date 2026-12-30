import SwiftUI
import PhotoDoModel
import PhotoDoData
import PhotoDoUI

public struct SettingsScreen: View {
    @Environment(PhotoDoStore.self) private var store
    @AppStorage(PhotoDoSettingsKeys.doneToBottom) private var doneToBottom = true
    @State private var editing: ProjectCategory?
    @State private var confirmingDeleteAll = false

    public init() {}

    public var body: some View {
        let tasks = store.projects.flatMap(\.tasks)
        Form {
            Section {
                ForEach(store.categories) { category in
                    Button {
                        editing = category
                    } label: {
                        HStack(spacing: 12) {
                            CategoryBadge(category: category, size: 30)
                            Text(category.name).foregroundStyle(.primary)
                            Spacer()
                            Text("\(store.projects.filter { $0.categoryID == category.id }.count)")
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(Text("^[\(store.projects.filter { $0.categoryID == category.id }.count) project](inflect: true)"))
                        }
                    }
                    .tint(.primary)
                }
                .onDelete { offsets in
                    offsets.map { store.categories[$0] }.forEach(store.delete)
                }
                Button("New Category", systemImage: "plus") {
                    editing = ProjectCategory(name: "")
                }
            } header: {
                Text("Categories")
            } footer: {
                Text("Deleting a category keeps its projects.")
            }

            Section {
                Toggle("Move Checked Tasks to Bottom", isOn: $doneToBottom)
            }

            Section("Totals") {
                LabeledContent("Projects", value: store.projects.count.formatted())
                LabeledContent("Tasks Done", value: "\(tasks.filter(\.isDone).count.formatted()) of \(tasks.count.formatted())")
                LabeledContent("Photos", value: store.projects.reduce(0) { $0 + $1.photos.count }.formatted())
            }

            Section {
                Button("Delete All Projects", role: .destructive) { confirmingDeleteAll = true }
                    .disabled(store.projects.isEmpty)
                    .confirmationDialog("Delete all projects, photos and categories?",
                                        isPresented: $confirmingDeleteAll, titleVisibility: .visible) {
                        Button("Delete Everything", role: .destructive) { store.deleteAll() }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("The starter categories come back. This can't be undone.")
                    }
            } footer: {
                Text("Projects and photos are stored only on this iPhone. PhotoDo has no account, no servers and no analytics.")
            }

            if let error = store.lastError {
                Section("Problem") {
                    Text(error).foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Settings")
        .sheet(item: $editing) { category in
            CategoryEditor(category: category, isNew: !store.categories.contains { $0.id == category.id })
        }
    }
}

private struct CategoryEditor: View {
    @Environment(PhotoDoStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProjectCategory
    @FocusState private var nameFocused: Bool
    let isNew: Bool

    init(category: ProjectCategory, isNew: Bool) {
        _draft = State(initialValue: category)
        self.isNew = isNew
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        CategoryBadge(category: draft, size: 44)
                        TextField("Name", text: $draft.name)
                            .font(.headline)
                            .focused($nameFocused)
                    }
                }
                Section("Color") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 40), spacing: 12)], spacing: 12) {
                        ForEach(TagColor.allCases) { color in
                            Button {
                                draft.color = color
                            } label: {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 34, height: 34)
                                    .overlay {
                                        if draft.color == color {
                                            Image(systemName: "checkmark")
                                                .font(.caption.bold())
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(color.title))
                            .accessibilityAddTraits(draft.color == color ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section("Symbol") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
                        ForEach(ProjectCategory.symbols, id: \.self) { symbol in
                            Button {
                                draft.systemImage = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(draft.systemImage == symbol ? .white : draft.color.color)
                                    .background(draft.systemImage == symbol ? AnyShapeStyle(draft.color.color) : AnyShapeStyle(.fill.quaternary),
                                                in: .rect(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(symbol.replacingOccurrences(of: ".fill", with: "").replacingOccurrences(of: ".", with: " ")))
                            .accessibilityAddTraits(draft.systemImage == symbol ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .task { if isNew { nameFocused = true } }
            .navigationTitle(isNew ? "New Category" : "Edit Category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", role: .confirm) {
                        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.save(draft)
                        dismiss()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

#Preview {
    NavigationStack { SettingsScreen() }
        .environment(PhotoDoStore.preview())
}

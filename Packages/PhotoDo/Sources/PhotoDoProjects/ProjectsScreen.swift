import SwiftUI
import PhotoDoModel
import PhotoDoData
import PhotoDoUI

/// Every project, grouped by category, with search and an archive.
public struct ProjectsScreen: View {
    @Environment(PhotoDoStore.self) private var store
    @State private var query = ""
    @State private var showingArchive = false
    @State private var editing: Project?
    @State private var created: ProjectLink?

    public init() {}

    public var body: some View {
        let shown = store.projects.filter { $0.isArchived == showingArchive && $0.matches(query) }
        let groups = sections(shown)
        List {
            ForEach(groups, id: \.id) { group in
                Section {
                    ForEach(group.projects) { project in
                        NavigationLink(value: ProjectLink(id: project.id)) {
                            ProjectRow(project: project)
                        }
                        .swipeActions(edge: .leading) {
                            Button(project.isFavorite ? "Unfavorite" : "Favorite",
                                   systemImage: project.isFavorite ? "star.slash" : "star") {
                                var changed = project
                                changed.isFavorite.toggle()
                                store.save(changed)
                            }
                            .tint(.orange)
                        }
                        .swipeActions(edge: .trailing) {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                withAnimation { store.delete(project) }
                            }
                            Button(project.isArchived ? "Restore" : "Archive",
                                   systemImage: project.isArchived ? "tray.and.arrow.up" : "archivebox") {
                                var changed = project
                                changed.isArchived.toggle()
                                withAnimation { store.save(changed) }
                            }
                            .tint(.indigo)
                        }
                    }
                } header: {
                    HStack(spacing: 8) {
                        CategoryBadge(category: group.category, size: 22)
                        Text(group.category?.name ?? String(localized: "No Category"))
                    }
                }
            }
        }
        .overlay {
            if shown.isEmpty {
                if !query.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else if showingArchive {
                    ContentUnavailableView("No Archived Projects", systemImage: "archivebox",
                                           description: Text("Swipe left on a project to archive it."))
                } else {
                    ContentUnavailableView("No Projects", systemImage: "checklist",
                                           description: Text("Tap + to make your first project."))
                }
            }
        }
        .navigationTitle(showingArchive ? "Archive" : "Projects")
        .searchable(text: $query, prompt: "Projects and tasks")
        .projectDestinations(opening: $created)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(showingArchive ? "Show Active" : "Show Archive",
                       systemImage: showingArchive ? "tray.full" : "archivebox") {
                    withAnimation { showingArchive.toggle() }
                }
            }
            if !showingArchive {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New Project", systemImage: "plus") { editing = Project(name: "") }
                }
            }
        }
        .sheet(item: $editing) { project in
            ProjectEditor(project: project, isNew: true) { created = ProjectLink(id: $0) }
        }
    }

    private struct Group {
        let id: String
        let category: ProjectCategory?
        let projects: [Project]
    }

    /// Category order, with uncategorized projects last.
    private func sections(_ projects: [Project]) -> [Group] {
        var groups = store.categories.compactMap { category -> Group? in
            let matching = projects.filter { $0.categoryID == category.id }
            return matching.isEmpty ? nil : Group(id: category.id.uuidString, category: category, projects: matching)
        }
        let known = Set(store.categories.map(\.id))
        let loose = projects.filter { $0.categoryID.map { !known.contains($0) } ?? true }
        if !loose.isEmpty { groups.append(Group(id: "none", category: nil, projects: loose)) }
        return groups
    }
}

#Preview {
    NavigationStack { ProjectsScreen() }
        .environment(PhotoDoStore.preview())
}

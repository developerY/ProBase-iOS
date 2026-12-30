import SwiftUI
import PhotoDoModel
import PhotoDoData
import PhotoDoUI

/// What needs doing: urgent and favorite projects, recent ones, and templates to start from.
public struct HomeScreen: View {
    @Environment(PhotoDoStore.self) private var store
    @State private var editing: Project?
    @State private var created: ProjectLink?

    public init() {}

    public var body: some View {
        let active = store.activeProjects
        let urgent = active.filter { $0.isUrgent && !$0.isComplete }
        let favorites = active.filter(\.isFavorite)
        let openTasks = active.reduce(0) { $0 + $1.openCount }

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if active.isEmpty {
                    ContentUnavailableView {
                        Label("Snap It, Then Do It", systemImage: "camera.viewfinder")
                    } description: {
                        Text("Make a project for anything you need to get done, then add a checklist and photos. Start blank or from a template below.")
                    }
                } else {
                    // Text with a literal key, so the ^[…](inflect: true) plurals are applied.
                    Group {
                        if openTasks == 0 {
                            Text("Everything's done. Nice work.")
                        } else {
                            Text("^[\(openTasks) open task](inflect: true) across ^[\(active.filter { $0.openCount > 0 }.count) project](inflect: true)")
                        }
                    }
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.secondary)
                }

                if !urgent.isEmpty {
                    carousel("Urgent", systemImage: "exclamationmark.circle.fill", tint: .red, projects: urgent)
                }
                if !favorites.isEmpty {
                    carousel("Favorites", systemImage: "star.fill", tint: .yellow, projects: favorites)
                }

                if !active.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        header("Recent", systemImage: "clock.fill", tint: .accentColor)
                        VStack(spacing: 0) {
                            ForEach(active.prefix(5)) { project in
                                NavigationLink(value: ProjectLink(id: project.id)) {
                                    ProjectRow(project: project)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                if project.id != active.prefix(5).last?.id {
                                    Divider().padding(.leading, 78)
                                }
                            }
                        }
                        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    header("Start from a Template", systemImage: "square.grid.2x2.fill", tint: .accentColor)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                        ForEach(ProjectTemplate.library) { template in
                            Button {
                                editing = template.makeProject(categories: store.categories)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Image(systemName: template.systemImage)
                                        .font(.title2)
                                        .foregroundStyle(Color.accentColor)
                                    Text(template.name)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text("^[\(template.tasks.count) task](inflect: true)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(Text("Starts a new project from this template"))
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("PhotoDo")
        .projectDestinations(opening: $created)
        .safeAreaInset(edge: .bottom) {
            Button {
                editing = Project(name: "")
            } label: {
                Label("New Project", systemImage: "plus")
                    .font(.headline)
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.glassProminent)
            .tint(PhotoDoPalette.button)
            .controlSize(.large)
            .padding(.bottom, 8)
        }
        .sheet(item: $editing) { project in
            ProjectEditor(project: project, isNew: true) { created = ProjectLink(id: $0) }
        }
    }

    private func header(_ title: LocalizedStringKey, systemImage: String, tint: Color) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: systemImage).foregroundStyle(tint)
        }
        .font(.title3.bold())
        .accessibilityAddTraits(.isHeader)
    }

    private func carousel(_ title: LocalizedStringKey, systemImage: String, tint: Color, projects: [Project]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            header(title, systemImage: systemImage, tint: tint)
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(projects) { project in
                        NavigationLink(value: ProjectLink(id: project.id)) {
                            ProjectCard(project: project)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }
}

#Preview {
    NavigationStack { HomeScreen() }
        .environment(PhotoDoStore.preview())
}

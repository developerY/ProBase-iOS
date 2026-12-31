import SwiftUI
import PhotoDoModel
import PhotoDoData
import PhotoDoUI

/// Opens a project from any list.
public struct ProjectLink: Hashable, Identifiable {
    public let id: Project.ID
    public init(id: Project.ID) { self.id = id }
}

extension View {
    /// Registers the project detail screen for `ProjectLink` values in this navigation stack.
    func projectDestinations(opening created: Binding<ProjectLink?>) -> some View {
        navigationDestination(for: ProjectLink.self) { ProjectDetailScreen(id: $0.id) }
            .navigationDestination(item: created) { ProjectDetailScreen(id: $0.id) }
    }
}

/// A thin progress bar with a label for VoiceOver.
struct TaskProgressBar: View {
    let project: Project

    var body: some View {
        if let progress = project.progress {
            ProgressView(value: progress)
                .tint(project.isComplete ? .green : .accentColor)
                .accessibilityLabel(Text("Tasks"))
                .accessibilityValue(Text("\(project.doneCount) of \(project.tasks.count) done"))
        }
    }
}

/// "3 of 5 done", "All done" or "No tasks yet".
func taskSummary(_ project: Project) -> String {
    if project.tasks.isEmpty { return String(localized: "No tasks yet") }
    if project.isComplete { return String(localized: "All done") }
    return String(localized: "\(project.doneCount) of \(project.tasks.count) done")
}

/// A list row: cover photo or category badge, name, progress and flags.
struct ProjectRow: View {
    @Environment(PhotoDoStore.self) private var store
    let project: Project

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let cover = project.photos.first {
                    StoredPhoto(id: cover.id, pixels: 150)
                } else {
                    CategoryBadge(category: store.category(id: project.categoryID), size: 52)
                }
            }
            .frame(width: 52, height: 52)
            .clipShape(.rect(cornerRadius: 12))
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(project.name)
                        .font(.headline)
                        .lineLimit(1)
                    if project.isUrgent {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(.red)
                            .accessibilityLabel(Text("Urgent"))
                    }
                    if project.isFavorite {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                            .accessibilityLabel(Text("Favorite"))
                    }
                }
                .font(.caption)
                Text(taskSummary(project))
                    .font(.subheadline)
                    .foregroundStyle(project.isComplete ? .green : .secondary)
                TaskProgressBar(project: project)
                    .frame(maxWidth: 160)
            }
            Spacer(minLength: 0)
            if !project.photos.isEmpty {
                Label("\(project.photos.count)", systemImage: "photo")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("^[\(project.photos.count) photo](inflect: true)"))
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// A large card for the home screen's carousels.
struct ProjectCard: View {
    @Environment(PhotoDoStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    let project: Project

    /// Bigger on iPad, where iPhone-sized cards leave most of the width empty.
    private var isWide: Bool { sizeClass == .regular }

    var body: some View {
        let category = store.category(id: project.categoryID)
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                if let cover = project.photos.first {
                    StoredPhoto(id: cover.id, pixels: isWide ? 800 : 500)
                } else {
                    LinearGradient(colors: [(category?.color.color ?? .gray).opacity(0.55), (category?.color.color ?? .gray).opacity(0.2)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: category?.systemImage ?? "tray.fill")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .frame(height: isWide ? 190 : 110)
            .clipped()
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(project.name)
                    .font(.headline)
                    .lineLimit(1)
                Text(taskSummary(project))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TaskProgressBar(project: project)
            }
            .padding(12)
        }
        .frame(width: isWide ? 320 : 200)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

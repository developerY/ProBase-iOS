import SwiftUI
import JournalModel
import JournalData

public enum JournalPalette {
    /// Deep amber for filled buttons with white text; the accent turns pale gold in Dark Mode.
    public static let button = Color(red: 0.71, green: 0.33, blue: 0.04) // #B45309
}

/// Opens an entry from any list.
public struct EntryLink: Hashable {
    public let id: JournalEntry.ID
    public init(id: JournalEntry.ID) { self.id = id }
}

extension View {
    /// Registers the entry detail screen for `EntryLink` values in this navigation stack.
    public func entryDestinations() -> some View {
        navigationDestination(for: EntryLink.self) { link in
            EntryDetailScreen(id: link.id)
        }
    }
}

/// What the editor sheet is open for.
enum EditorTarget: Identifiable {
    case new(prompt: String)
    case edit(JournalEntry)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let entry): entry.id.uuidString
        }
    }
}

/// All entries, newest first, grouped by month, with today's prompt and "On This Day".
public struct TimelineScreen: View {
    @Environment(JournalStore.self) private var store
    @State private var editor: EditorTarget?

    public init() {}

    public var body: some View {
        let prompt = WritingPrompt.prompt()
        let memories = onThisDay(store.entries)
        List {
            Section {
                PromptCard(prompt: prompt) { editor = .new(prompt: prompt) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                ForEach(memories) { entry in
                    NavigationLink(value: EntryLink(id: entry.id)) {
                        OnThisDayRow(entry: entry)
                    }
                }
            }

            ForEach(monthSections(store.entries), id: \.month) { section in
                Section {
                    ForEach(section.entries) { entry in
                        NavigationLink(value: EntryLink(id: entry.id)) {
                            EntryRow(entry: entry)
                        }
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                withAnimation { store.delete(entry) }
                            }
                        }
                    }
                } header: {
                    Text(section.month, format: .dateTime.month(.wide).year())
                }
            }
        }
        .overlay {
            if store.entries.isEmpty {
                ContentUnavailableView {
                    Label("Your Journal", systemImage: "book.closed")
                } description: {
                    Text("Entries you write appear here. They stay on this iPhone.")
                }
                .padding(.top, 160)
            }
        }
        .navigationTitle("Journal")
        .entryDestinations()
        .safeAreaInset(edge: .bottom) {
            Button {
                editor = .new(prompt: prompt)
            } label: {
                Label("New Entry", systemImage: "square.and.pencil")
                    .font(.headline)
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.glassProminent)
            .tint(JournalPalette.button)
            .controlSize(.large)
            .padding(.bottom, 8)
        }
        .sheet(item: $editor) { target in
            switch target {
            case .new(let prompt): EntryEditor(prompt: prompt)
            case .edit(let entry): EntryEditor(entry: entry)
            }
        }
    }
}

struct MonthSection {
    let month: Date
    let entries: [JournalEntry]
}

/// Entries are already newest first, so sections come out newest first too.
func monthSections(_ entries: [JournalEntry], calendar: Calendar = .current) -> [MonthSection] {
    var sections: [MonthSection] = []
    for entry in entries {
        let month = calendar.dateInterval(of: .month, for: entry.date)?.start ?? entry.date
        if let last = sections.last, last.month == month {
            sections[sections.count - 1] = MonthSection(month: month, entries: last.entries + [entry])
        } else {
            sections.append(MonthSection(month: month, entries: [entry]))
        }
    }
    return sections
}

private struct PromptCard: View {
    let prompt: String
    let write: () -> Void

    var body: some View {
        Button(action: write) {
            VStack(alignment: .leading, spacing: 8) {
                Label("Today's Prompt", systemImage: "lightbulb.max")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Text(prompt)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Tap to write")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.accentColor.opacity(0.12), in: .rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Starts a new entry"))
    }
}

private struct OnThisDayRow: View {
    let entry: JournalEntry

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text("On This Day, \(entry.date, format: .dateTime.year())")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(entry.headline ?? String(localized: "Photos"))
                    .font(.headline)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A list row: the day, the headline, a snippet, and the first photo.
struct EntryRow: View {
    let entry: JournalEntry

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Text(entry.date, format: .dateTime.weekday(.abbreviated))
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(Color.accentColor)
                Text(entry.date, format: .dateTime.day())
                    .font(.title2.weight(.semibold).monospacedDigit())
            }
            .frame(width: 40)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.headline ?? String(localized: "Photos"))
                        .font(.headline)
                        .lineLimit(1)
                    if let mood = entry.mood {
                        Image(systemName: mood.systemImage)
                            .symbolRenderingMode(.multicolor)
                            .font(.subheadline)
                            .accessibilityLabel(Text("Mood: \(mood.title)"))
                    }
                }
                if !entry.snippet.isEmpty {
                    Text(entry.snippet)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Text(entry.date, format: .dateTime.hour().minute())
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let photo = entry.photos.first {
                PhotoThumbnail(photo: photo, side: 64)
                    .frame(width: 64, height: 64)
                    .clipShape(.rect(cornerRadius: 10))
                    .overlay(alignment: .bottomTrailing) {
                        if entry.photos.count > 1 {
                            Text("\(entry.photos.count)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 5)
                                .background(.black.opacity(0.55), in: .capsule)
                                .foregroundStyle(.white)
                                .padding(4)
                        }
                    }
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityValue(entry.photos.isEmpty ? Text("") : Text("^[\(entry.photos.count) photo](inflect: true)"))
    }
}

#Preview {
    NavigationStack { TimelineScreen() }
        .environment(JournalStore.preview())
}

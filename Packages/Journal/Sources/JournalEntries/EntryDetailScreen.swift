import SwiftUI
import JournalModel
import JournalData

/// Reads one entry. Always shows the latest saved version.
struct EntryDetailScreen: View {
    let id: JournalEntry.ID
    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editing: JournalEntry?
    @State private var confirmingDelete = false

    var body: some View {
        if let entry = store.entry(id: id) {
            content(entry)
        } else {
            ContentUnavailableView("Entry Deleted", systemImage: "trash")
        }
    }

    private func content(_ entry: JournalEntry) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !entry.photos.isEmpty {
                    PhotoGallery(photos: entry.photos)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.date, format: .dateTime.weekday(.wide).day().month(.wide).year().hour().minute())
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if !entry.title.trimmingCharacters(in: .whitespaces).isEmpty {
                        Text(entry.title)
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                    }
                    if let mood = entry.mood {
                        Label(mood.title, systemImage: mood.systemImage)
                            .symbolRenderingMode(.multicolor)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.fill.tertiary, in: .capsule)
                            .accessibilityLabel(Text("Mood: \(mood.title)"))
                    }
                }

                Text(entry.body)
                    .font(.body)
                    .lineSpacing(4)
                    .textSelection(.enabled)

                Text("^[\(entry.wordCount) word](inflect: true)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareText(entry))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Delete", systemImage: "trash") { confirmingDelete = true }
                    .confirmationDialog("Delete this entry?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                        Button("Delete Entry", role: .destructive) {
                            store.delete(entry)
                            dismiss()
                        }
                    } message: {
                        Text("This can't be undone.")
                    }
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editing = entry }
            }
        }
        .sheet(item: $editing) { entry in
            EntryEditor(entry: entry)
        }
    }

    private func shareText(_ entry: JournalEntry) -> String {
        let date = entry.date.formatted(date: .long, time: .omitted)
        return [entry.title, date, entry.body]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }
}

#Preview {
    let store = JournalStore.preview()
    NavigationStack { EntryDetailScreen(id: store.entries[0].id) }
        .environment(store)
}

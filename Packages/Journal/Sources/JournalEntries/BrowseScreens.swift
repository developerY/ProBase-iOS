import SwiftUI
import JournalModel
import JournalData

/// Every photo in the journal, newest first. Tap one to open its entry.
public struct PhotosScreen: View {
    @Environment(JournalStore.self) private var store

    public init() {}

    public var body: some View {
        let items = store.entries.flatMap { entry in entry.photos.map { (entry: entry, photo: $0) } }
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 2)], spacing: 2) {
                ForEach(items, id: \.photo.id) { item in
                    NavigationLink(value: EntryLink(id: item.entry.id)) {
                        PhotoThumbnail(photo: item.photo, side: 130)
                            .aspectRatio(1, contentMode: .fill)
                    }
                    .accessibilityLabel(Text("Photo from \(item.entry.date, format: .dateTime.day().month().year())"))
                }
            }
        }
        .overlay {
            if items.isEmpty {
                ContentUnavailableView("No Photos Yet", systemImage: "photo.on.rectangle",
                                       description: Text("Photos you add to entries appear here."))
            }
        }
        .navigationTitle("Photos")
        .entryDestinations()
    }
}

/// Finds entries by their words or mood.
public struct SearchScreen: View {
    @Environment(JournalStore.self) private var store
    @State private var query = ""

    public init() {}

    public var body: some View {
        let results = store.entries.filter { $0.matches(query) }
        List(results) { entry in
            NavigationLink(value: EntryLink(id: entry.id)) {
                EntryRow(entry: entry)
            }
        }
        .overlay {
            if store.entries.isEmpty {
                ContentUnavailableView("Nothing to Search", systemImage: "magnifyingglass",
                                       description: Text("Write an entry first."))
            } else if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .navigationTitle("Search")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Words or a mood")
        .entryDestinations()
    }
}

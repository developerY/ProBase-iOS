import PhotosUI
import SwiftUI
import JournalModel
import JournalData

/// Writes a new entry or edits one. Saves only when you tap Save.
public struct EntryEditor: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let original: JournalEntry?
    private let prompt: String
    @State private var draft: JournalEntry
    @State private var picked: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var confirmingDiscard = false
    @FocusState private var bodyFocused: Bool
    @FocusState private var titleFocused: Bool

    /// - Parameters:
    ///   - entry: The entry to edit, or `nil` for a new one.
    ///   - prompt: Shown in an empty page to help you start.
    public init(entry: JournalEntry? = nil, prompt: String = WritingPrompt.prompt()) {
        original = entry
        self.prompt = prompt
        _draft = State(initialValue: entry ?? JournalEntry())
    }

    private var hasChanges: Bool {
        original.map { $0 != draft } ?? !draft.isEmpty
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    DatePicker("Date", selection: $draft.date, in: ...Date.now.addingTimeInterval(86_400))
                        .labelsHidden()
                        .fixedSize()

                    TextField("Title", text: $draft.title, axis: .vertical)
                        .font(.title2.bold())
                        .focused($titleFocused)
                        .submitLabel(.next)
                        .onSubmit { bodyFocused = true }

                    MoodPicker(mood: $draft.mood)

                    if !draft.photos.isEmpty || importing {
                        photoStrip
                    }

                    if original == nil && draft.body.isEmpty {
                        Label(prompt, systemImage: "lightbulb.max")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.opacity)
                    }

                    TextField("Start writing…", text: $draft.body, axis: .vertical)
                        .font(.body)
                        .lineSpacing(4)
                        .focused($bodyFocused)
                        .frame(minHeight: 240, alignment: .top)
                }
                .padding()
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(original == nil ? "New Entry" : "Edit Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) {
                        if hasChanges { confirmingDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog(original == nil ? "Discard this entry?" : "Discard your changes?", isPresented: $confirmingDiscard, titleVisibility: .visible) {
                        Button("Discard Changes", role: .destructive) { dismiss() }
                        Button("Keep Writing", role: .cancel) {}
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", role: .confirm) {
                        store.save(draft)
                        dismiss()
                    }
                    .disabled(draft.isEmpty || importing)
                }
                ToolbarItem(placement: .bottomBar) { photosButton }
                // The bottom bar hides behind the keyboard, so offer the same tools above it.
                ToolbarItemGroup(placement: .keyboard) {
                    photosButton
                    Spacer()
                    Button("Done") { bodyFocused = false; titleFocused = false }
                }
            }
            .interactiveDismissDisabled(hasChanges)
            .onChange(of: picked) { _, items in
                guard !items.isEmpty else { return }
                importing = true
                Task {
                    let photos = await PhotoImport.load(items)
                    withAnimation { draft.photos += photos }
                    picked = []
                    importing = false
                }
            }
            .task {
                // Start typing straight away in a new entry.
                if original == nil { bodyFocused = true }
            }
        }
    }

    private var photosButton: some View {
        PhotosPicker(selection: $picked, maxSelectionCount: 10, matching: .images) {
            Label("Add Photos", systemImage: "photo.badge.plus")
        }
    }

    private var photoStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(draft.photos) { photo in
                    PhotoThumbnail(photo: photo, side: 96)
                        .frame(width: 96, height: 96)
                        .clipShape(.rect(cornerRadius: 12))
                        .overlay(alignment: .topTrailing) {
                            Button("Remove Photo", systemImage: "xmark.circle.fill") {
                                withAnimation { draft.photos.removeAll { $0.id == photo.id } }
                            }
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, .black.opacity(0.55))
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                        }
                }
                if importing {
                    ProgressView()
                        .frame(width: 96, height: 96)
                        .background(.fill.tertiary, in: .rect(cornerRadius: 12))
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

/// Five weather-style moods. Tap the selected one again to clear it.
struct MoodPicker: View {
    @Binding var mood: Mood?

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Mood.allCases) { option in
                let selected = mood == option
                Button {
                    withAnimation(.snappy) { mood = selected ? nil : option }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: option.systemImage)
                            .font(.title3)
                            .symbolRenderingMode(.multicolor)
                            .frame(height: 26)
                        Text(option.title)
                            .font(.caption2.weight(.medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(selected ? AnyShapeStyle(Color.accentColor.opacity(0.18)) : AnyShapeStyle(.fill.quaternary),
                                in: .rect(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 1.5)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Mood: \(option.title)"))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

#Preview {
    EntryEditor()
        .environment(JournalStore.preview())
}

import PhotosUI
import SwiftUI
import UIKit
import KoColorModel
import KoColorData
import KoColorUI

/// Adds or edits an item. Pick a photo and KoColor suggests its main colors.
struct ItemEditor: View {
    @Environment(VanityStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: VanityItem
    private let original: VanityItem
    private let isNew: Bool
    private let saved: (VanityItem.ID) -> Void

    /// A newly chosen photo, saved with the item. `removePhoto` clears the old one.
    @State private var newPhoto: UIImage?
    @State private var removePhoto = false
    @State private var suggestions: [RGBColor] = []
    @State private var picked: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var saving = false
    @State private var confirmingDiscard = false
    @FocusState private var nameFocused: Bool

    private let paoChoices = [3, 6, 9, 12, 18, 24, 36]

    init(item: VanityItem, isNew: Bool, saved: @escaping (VanityItem.ID) -> Void = { _ in }) {
        _draft = State(initialValue: item)
        original = item
        self.isNew = isNew
        self.saved = saved
    }

    private var hasChanges: Bool { draft != original || newPhoto != nil || removePhoto }

    var body: some View {
        NavigationStack {
            Form {
                photoSection

                Section {
                    TextField("Name", text: $draft.name)
                        .font(.headline)
                        .focused($nameFocused)
                    TextField("Brand", text: $draft.brand)
                    Picker("Type", selection: $draft.group) {
                        Section("Beauty") {
                            ForEach(ItemGroup.beauty) { Label($0.title, systemImage: $0.systemImage).tag($0) }
                        }
                        Section("Wardrobe") {
                            ForEach(ItemGroup.wardrobe) { Label($0.title, systemImage: $0.systemImage).tag($0) }
                        }
                    }
                    .onChange(of: draft.group) { _, group in
                        // Suggest the usual shelf life for a new product; it can still be changed below.
                        if isNew { draft.paoMonths = group.typicalPAOMonths }
                    }
                }

                colorSection

                if !draft.group.isWardrobe {
                    freshnessSection
                }

                Section {
                    TextField("Price", value: $draft.price, format: .currency(code: Money.currencyCode))
                        .keyboardType(.decimalPad)
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .lineLimit(2...5)
                } footer: {
                    Text("With a price, KoColor shows the cost per use.")
                }
            }
            .navigationTitle(isNew ? "Add Item" : "Edit Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) {
                        if hasChanges { confirmingDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog(isNew ? "Discard this item?" : "Discard your changes?",
                                        isPresented: $confirmingDiscard, titleVisibility: .visible) {
                        Button("Discard", role: .destructive) { dismiss() }
                        Button("Keep Editing", role: .cancel) {}
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", role: .confirm) { Task { await save() } }
                        .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || saving)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { hideKeyboard() }
                }
            }
            .interactiveDismissDisabled(hasChanges)
            .task {
                if isNew { draft.paoMonths = draft.paoMonths ?? draft.group.typicalPAOMonths }
                if isNew { nameFocused = true }
            }
            .onChange(of: picked) { _, item in
                guard let item else { return }
                Task {
                    if let image = await PhotoTools.load(item) { await use(image) }
                    picked = nil
                }
            }
            .fullScreenCover(isPresented: $showingCamera) {
                CameraPicker { image in Task { await use(image) } }
                    .ignoresSafeArea()
            }
        }
    }

    // MARK: Sections

    private var photoSection: some View {
        Section {
            HStack(spacing: 14) {
                Group {
                    if let newPhoto {
                        Image(uiImage: newPhoto).resizable().scaledToFill()
                    } else if draft.hasPhoto && !removePhoto {
                        ItemImage(item: draft, pixels: 240)
                    } else {
                        Image(systemName: "photo.badge.plus")
                            .font(.title)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.fill.tertiary)
                    }
                }
                .frame(width: 88, height: 88)
                .clipShape(.rect(cornerRadius: 14))
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 8) {
                    if CameraPicker.isAvailable {
                        Button("Take Photo", systemImage: "camera") { showingCamera = true }
                    }
                    PhotosPicker(selection: $picked, matching: .images) {
                        Label("Choose Photo", systemImage: "photo.on.rectangle")
                    }
                    if newPhoto != nil || (draft.hasPhoto && !removePhoto) {
                        Button("Remove Photo", systemImage: "trash", role: .destructive) {
                            newPhoto = nil
                            removePhoto = true
                            suggestions = []
                        }
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        } footer: {
            Text("Photos stay on this iPhone. KoColor reads their colors on the device.")
        }
    }

    private var colorSection: some View {
        Section {
            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("From the Photo")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    SwatchPicker(colors: suggestions, selection: $draft.color)
                }
            }
            ColorPicker(selection: Binding(
                get: { draft.color?.color ?? .gray },
                set: { draft.color = RGBColor($0) }
            ), supportsOpacity: false) {
                HStack(spacing: 10) {
                    Swatch(draft.color, size: 28)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(draft.color?.name ?? String(localized: "No Color"))
                        if let color = draft.color {
                            Text("\(color.temperature.title) · \(color.hex)")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if draft.color != nil {
                Button("No Color", systemImage: "circle.slash") { draft.color = nil }
            }
        } header: {
            Text("Color")
        } footer: {
            Text("Used to find what goes with what.")
        }
    }

    private var freshnessSection: some View {
        Section {
            Toggle("Opened", isOn: Binding(
                get: { draft.opened != nil },
                set: { draft.opened = $0 ? (original.opened ?? .now) : nil }
            ))
            if let opened = draft.opened {
                DatePicker("Opened On", selection: Binding(get: { opened }, set: { draft.opened = $0 }),
                           in: ...Date.now, displayedComponents: .date)
            }
            Picker("Use Within", selection: $draft.paoMonths) {
                Text("Not Set").tag(Int?.none)
                ForEach(paoChoices, id: \.self) { months in
                    Text("^[\(months) month](inflect: true)").tag(Optional(months))
                }
            }
            Toggle("Expiry Date on Package", isOn: Binding(
                get: { draft.bestBefore != nil },
                set: { draft.bestBefore = $0 ? (original.bestBefore ?? Calendar.current.date(byAdding: .year, value: 1, to: .now)) : nil }
            ))
            if let bestBefore = draft.bestBefore {
                DatePicker("Expires", selection: Binding(get: { bestBefore }, set: { draft.bestBefore = $0 }),
                           displayedComponents: .date)
            }
        } header: {
            Text("Freshness")
        } footer: {
            Text("“Use Within” is the open-jar symbol on the package, like 12M. The clock starts when you open it.")
        }
    }

    // MARK: Actions

    private func use(_ image: UIImage) async {
        newPhoto = image
        removePhoto = false
        suggestions = await PhotoTools.dominantColors(in: image)
        // Fill in the most common color if none was chosen yet.
        if draft.color == nil { draft.color = suggestions.first }
    }

    private func save() async {
        saving = true
        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.brand = draft.brand.trimmingCharacters(in: .whitespacesAndNewlines)
        store.save(draft)
        if let newPhoto, let data = await PhotoTools.jpeg(newPhoto) {
            store.setPhoto(data, for: draft.id)
        } else if removePhoto {
            store.setPhoto(nil, for: draft.id)
        }
        dismiss()
        if isNew { saved(draft.id) }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

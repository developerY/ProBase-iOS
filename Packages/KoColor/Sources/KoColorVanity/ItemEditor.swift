import PhotosUI
import SwiftUI
import UIKit
import KoColorModel
import KoColorData
import KoColorUI

/// Adds or edits an item. Pick a photo and KoColor suggests its main colors, and reads the
/// label on the device to fill in the details.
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
    /// Bumped to read the new photo's label; the read is cancelled when the editor closes.
    @State private var readRequest = 0
    @State private var reading = false
    @State private var readResult: LocalizedStringResource?
    @State private var labelSetGroup = false
    /// The type the editor opened with. The label may only change it while it's unchanged.
    private let startingGroup: ItemGroup
    @FocusState private var nameFocused: Bool

    private let paoChoices = [3, 6, 9, 12, 18, 24, 36]

    init(item: VanityItem, isNew: Bool, saved: @escaping (VanityItem.ID) -> Void = { _ in }) {
        _draft = State(initialValue: item)
        original = item
        startingGroup = item.group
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
                        // A type read from the label comes with its own shelf life, so keep that one.
                        if isNew && !labelSetGroup { draft.paoMonths = group.typicalPAOMonths }
                        labelSetGroup = false
                    }
                }

                colorSection

                if !draft.group.isWardrobe {
                    freshnessSection
                }

                Section {
                    TextField("Price", value: $draft.price, format: .currency(code: Money.currencyCode))
                        .keyboardType(.decimalPad)
                } footer: {
                    Text("With a price, KoColor shows the cost per use.")
                }

                Section("Notes") {
                    TextField("Shade, size, where you bought it…", text: $draft.notes, axis: .vertical)
                        .lineLimit(2...5)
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
                if isNew { ProductReader.prewarm() }
            }
            .onChange(of: picked) { _, item in
                guard let item else { return }
                Task {
                    if let image = await PhotoTools.load(item) { await use(image) }
                    picked = nil
                }
            }
            .task(id: readRequest) { await readLabel() }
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
                    if newPhoto != nil {
                        Button("Read Label", systemImage: "text.viewfinder") { readRequest += 1 }
                            .disabled(reading)
                    }
                    if newPhoto != nil || (draft.hasPhoto && !removePhoto) {
                        Button("Remove Photo", systemImage: "trash", role: .destructive) {
                            newPhoto = nil
                            removePhoto = true
                            suggestions = []
                            readResult = nil
                        }
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            if reading {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Reading the label…").foregroundStyle(.secondary)
                }
            } else if let readResult {
                Label {
                    Text(readResult)
                } icon: {
                    Image(systemName: "sparkles").foregroundStyle(KoColorPalette.button)
                }
                .font(.subheadline)
            }
        } footer: {
            Text("Photos stay on this device. KoColor reads their colors and labels here, with nothing uploaded.")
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
        // Fill in the item's color if none was chosen yet, skipping the background.
        if draft.color == nil {
            draft.color = await PhotoTools.subjectColor(in: image) ?? suggestions.first
            if let color = draft.color, !suggestions.contains(color) { suggestions.insert(color, at: 0) }
        }
        // A new item's photo is usually of its label, so read it straight away.
        readResult = nil
        if isNew {
            // Put the keyboard away so the details can be seen filling in.
            nameFocused = false
            readRequest += 1
        }
    }

    private func readLabel() async {
        guard readRequest > 0, let photo = newPhoto else { return }
        reading = true
        defer { reading = false }
        let details: ProductDetails
        do {
            details = try await ProductReader.read(photo)
        } catch {
            return  // Cancelled: the editor closed or another photo was chosen.
        }
        let before = draft.group
        let filled = withAnimation(.snappy) { details.fill(&draft, canChangeGroup: draft.group == startingGroup) }
        labelSetGroup = draft.group != before
        readResult = if filled {
            ProductReader.canUseModel
                ? "Filled in from the label with Apple Intelligence. Check the details."
                : "Filled in from the label. Check the details."
        } else {
            ProductReader.canUseModel
                ? "Nothing new to fill in from this photo."
                : "Nothing to fill in. Without Apple Intelligence, KoColor reads the open-jar symbol, expiry date and size."
        }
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

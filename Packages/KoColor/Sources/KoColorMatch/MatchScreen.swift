import PhotosUI
import SwiftUI
import UIKit
import KoColorModel
import KoColorData
import KoColorUI

/// "I'm wearing this. What goes with it?" Pick a color from a photo, the camera, the color
/// picker or your own collection, and see what you own that goes with it.
public struct MatchScreen: View {
    @Environment(VanityStore.self) private var store
    @State private var target: RGBColor? = MatchScreen.launchColor
    /// The item whose color is being matched, so it isn't listed as its own match.
    @State private var sourceItem: VanityItem.ID?
    @State private var photo: UIImage?
    @State private var suggestions: [RGBColor] = []
    @State private var picked: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var reading = false

    public init() {}

    /// Debug builds can start with a color with `KoColorMatchColor` (for screenshots).
    private static var launchColor: RGBColor? {
        #if DEBUG
        ProcessInfo.processInfo.environment["KoColorMatchColor"].flatMap(RGBColor.init(hex:))
        #else
        nil
        #endif
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                sources

                if let photo {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 180)
                            .frame(maxWidth: .infinity)
                            .clipShape(.rect(cornerRadius: 18))
                            .accessibilityLabel(Text("Your photo"))
                        if reading {
                            ProgressView("Reading colors…")
                        } else if !suggestions.isEmpty {
                            Text("Tap the color you want to match")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            SwatchPicker(colors: suggestions, selection: $target)
                        }
                    }
                }

                if let target {
                    TargetCard(color: target)
                    results(for: target)
                } else if photo == nil {
                    ContentUnavailableView {
                        Label("What Goes With It?", systemImage: "paintpalette")
                    } description: {
                        Text("Photograph an outfit or pick a color, and KoColor finds what you own that goes with it. Photos are read on this device and not kept.")
                    }
                }
            }
            .padding()
            .animation(.snappy, value: target)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Match")
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                if let image = await PhotoTools.load(item) { await read(image) }
                picked = nil
            }
        }
        .fullScreenCover(isPresented: $showingCamera) {
            CameraPicker { image in Task { await read(image) } }
                .ignoresSafeArea()
        }
    }

    private var sources: some View {
        GlassEffectContainer {
            HStack(spacing: 10) {
                if CameraPicker.isAvailable {
                    Button {
                        showingCamera = true
                    } label: {
                        SourceLabel("Camera", systemImage: "camera.fill")
                    }
                }
                PhotosPicker(selection: $picked, matching: .images) {
                    SourceLabel("Photo", systemImage: "photo.on.rectangle")
                }
                Menu {
                    ForEach(store.items.filter { $0.color != nil }) { item in
                        Button(item.name) {
                            photo = nil
                            suggestions = []
                            target = item.color
                            sourceItem = item.id
                        }
                    }
                } label: {
                    SourceLabel("Mine", systemImage: "square.stack.fill")
                }
                .disabled(!store.items.contains { $0.color != nil })
                .accessibilityLabel(Text("From My Collection"))
                ColorPicker(selection: Binding(
                    get: { target?.color ?? .pink },
                    set: { color in
                        photo = nil
                        suggestions = []
                        target = RGBColor(color)
                        sourceItem = nil
                    }
                ), supportsOpacity: false) {
                    EmptyView()
                }
                .labelsHidden()
                .frame(width: 44, height: 44)
                .contentShape(.rect)
                .accessibilityLabel(Text("Pick a Color"))
            }
            .buttonStyle(.glass)
            .lineLimit(1)
        }
    }

    @ViewBuilder
    private func results(for color: RGBColor) -> some View {
        let groups = matches(for: color, in: store.items.filter { $0.id != sourceItem })
        if store.items.isEmpty {
            Text("Add items to your Vanity to see matches here.")
                .foregroundStyle(.secondary)
        } else if groups.isEmpty {
            Text("Nothing you own goes with this color by these rules. Neutrals like black, white, navy and beige go with almost anything.")
                .foregroundStyle(.secondary)
        } else {
            ForEach(groups, id: \.harmony) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Label(group.harmony.title, systemImage: group.harmony.systemImage)
                        .font(.title3.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(group.harmony.detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    VStack(spacing: 0) {
                        ForEach(group.items) { item in
                            MatchRow(item: item)
                            if item.id != group.items.last?.id {
                                Divider().padding(.leading, 68)
                            }
                        }
                    }
                    .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
                }
            }
        }
    }

    private func read(_ image: UIImage) async {
        photo = image
        sourceItem = nil
        reading = true
        suggestions = await PhotoTools.dominantColors(in: image)
        target = suggestions.first
        reading = false
    }
}

/// An icon over a short word, so four sources fit across an iPhone.
private struct SourceLabel: View {
    let title: LocalizedStringKey
    let systemImage: String

    init(_ title: LocalizedStringKey, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: systemImage).font(.title3)
            Text(title).font(.caption.weight(.semibold))
        }
        .frame(maxWidth: .infinity, minHeight: 44)
    }
}

/// The chosen color, large, with its name and temperature.
private struct TargetCard: View {
    let color: RGBColor

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 14)
                .fill(color.color)
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.primary.opacity(0.15)))
                .frame(width: 72, height: 72)
            VStack(alignment: .leading, spacing: 3) {
                Text("Matching").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(color.name).font(.title2.bold())
                Text("\(color.temperature.title) · \(color.hex)")
                    .font(.subheadline.monospaced())
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

private struct MatchRow: View {
    let item: VanityItem

    var body: some View {
        HStack(spacing: 12) {
            ItemImage(item: item, pixels: 140)
                .frame(width: 44, height: 44)
                .clipShape(.rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.headline).lineLimit(1)
                Text("\(item.group.title) · \(item.color?.name ?? "")")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Swatch(item.color, size: 22)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { MatchScreen() }
        .environment(VanityStore.preview())
}

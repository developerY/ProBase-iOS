import PhotosUI
import SwiftUI
import UIKit
import PhotoDoModel
import PhotoDoData

public enum PhotoDoPalette {
    /// Rose for filled buttons with white text, in both light and dark mode.
    public static let button = Color(red: 0.88, green: 0.11, blue: 0.28) // #E11D48
}

extension TagColor {
    public var color: Color {
        switch self {
        case .rose: .pink
        case .orange: .orange
        case .amber: .yellow
        case .green: .green
        case .teal: .teal
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .gray: .gray
        }
    }

    public var title: String {
        switch self {
        case .rose: String(localized: "Rose")
        case .orange: String(localized: "Orange")
        case .amber: String(localized: "Amber")
        case .green: String(localized: "Green")
        case .teal: String(localized: "Teal")
        case .blue: String(localized: "Blue")
        case .indigo: String(localized: "Indigo")
        case .purple: String(localized: "Purple")
        case .gray: String(localized: "Gray")
        }
    }
}

/// Amounts in the person's own currency.
public enum Money {
    public static var currencyCode: String { Locale.current.currency?.identifier ?? "USD" }

    public static func text(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: currencyCode))
    }
}

/// A category's symbol on a tinted rounded square.
public struct CategoryBadge: View {
    let category: ProjectCategory?
    var size: CGFloat = 36

    public init(category: ProjectCategory?, size: CGFloat = 36) {
        self.category = category
        self.size = size
    }

    public var body: some View {
        let color = category?.color.color ?? .gray
        Image(systemName: category?.systemImage ?? "tray.fill")
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.16), in: .rect(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}

// MARK: - Photos

/// Turns picked or captured photos into JPEGs small enough to keep many of them.
public enum PhotoImport {
    /// Longest side of a stored photo, in pixels.
    nonisolated static let maxPixels: CGFloat = 2048

    public static func load(_ items: [PhotosPickerItem]) async -> [Data] {
        var photos: [Data] = []
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data),
                  let jpeg = await shrink(image) else { continue }
            photos.append(jpeg)
        }
        return photos
    }

    /// Resizing and encoding is slow, so it runs off the main actor.
    @concurrent
    public nonisolated static func shrink(_ image: UIImage) async -> Data? {
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let scale = min(1, maxPixels / max(pixelSize.width, pixelSize.height, 1))
        let size = CGSize(width: pixelSize.width * scale, height: pixelSize.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.82)
    }
}

/// A stored photo, read and decoded in the background at the size it's shown.
public struct StoredPhoto: View {
    @Environment(PhotoDoStore.self) private var store
    let id: PhotoInfo.ID
    var pixels: CGFloat
    var contentMode: ContentMode

    @State private var image: UIImage?

    public init(id: PhotoInfo.ID, pixels: CGFloat = 360, contentMode: ContentMode = .fill) {
        self.id = id
        self.pixels = pixels
        self.contentMode = contentMode
    }

    public var body: some View {
        Rectangle()
            .fill(.fill.tertiary)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .transition(.opacity)
                }
            }
            .clipped()
            .task(id: id) {
                guard let data = store.imageData(for: id) else { return }
                let pixels = pixels
                image = await Self.decode(data, pixels: pixels)
            }
    }

    @concurrent
    nonisolated static func decode(_ data: Data, pixels: CGFloat) async -> UIImage? {
        await UIImage(data: data)?.byPreparingThumbnail(ofSize: CGSize(width: pixels, height: pixels))
    }
}

/// The system camera, for taking a photo straight into a project.
public struct CameraPicker: UIViewControllerRepresentable {
    public static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    let captured: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    public init(captured: @escaping (UIImage) -> Void) {
        self.captured = captured
    }

    public func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    public func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    public func makeCoordinator() -> Coordinator { Coordinator(self) }

    public final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        public func imagePickerController(_ picker: UIImagePickerController,
                                          didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.captured(image) }
            parent.dismiss()
        }

        public func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

/// Shows a Done button above the keyboard for number pads, which have no return key.
public struct KeyboardDoneButton: ViewModifier {
    @FocusState.Binding var focused: Bool

    public init(focused: FocusState<Bool>.Binding) {
        _focused = focused
    }

    public func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = false }
            }
        }
    }
}

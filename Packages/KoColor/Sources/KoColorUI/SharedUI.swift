import PhotosUI
import SwiftUI
import Vision
import CoreImage
import UIKit
import KoColorModel
import KoColorData

public enum KoColorPalette {
    /// Deep fuchsia for filled buttons with white text, in light and dark mode.
    public static let button = Color(red: 0.64, green: 0.11, blue: 0.69) // #A21CAF
}

extension RGBColor {
    public var color: Color { Color(red: red, green: green, blue: blue) }

    /// The sRGB components of a SwiftUI color.
    public init(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(red: Double(r), green: Double(g), blue: Double(b))
    }
}

/// Amounts in the person's own currency.
public enum Money {
    public static var currencyCode: String { Locale.current.currency?.identifier ?? "USD" }
    public static func text(_ amount: Decimal) -> String { amount.formatted(.currency(code: currencyCode)) }
}

/// A round color chip with a hairline edge, so white and black still show.
public struct Swatch: View {
    let color: RGBColor?
    var size: CGFloat

    public init(_ color: RGBColor?, size: CGFloat = 28) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(color?.color ?? Color.clear)
            .overlay {
                if color == nil {
                    Image(systemName: "circle.slash")
                        .font(.system(size: size * 0.5))
                        .foregroundStyle(.secondary)
                }
            }
            .overlay(Circle().strokeBorder(.primary.opacity(0.15), lineWidth: 1))
            .frame(width: size, height: size)
            .accessibilityElement()
            .accessibilityLabel(color.map { Text($0.name) } ?? Text("No color"))
    }
}

extension Color {
    /// Readable on white in light mode and on black in dark mode.
    static let freshGreen = Color(uiColor: dynamicColor(
        light: UIColor(red: 0.08, green: 0.50, blue: 0.24, alpha: 1),   // #15803D
        dark: .systemGreen))
    static let soonOrange = Color(uiColor: dynamicColor(
        light: UIColor(red: 0.71, green: 0.33, blue: 0.04, alpha: 1),   // #B45309
        dark: .systemOrange))
}

/// A color that switches between light and dark values.
///
/// The UI modules default to the main actor, but UIKit can ask for the color from SwiftUI's
/// render thread. Building the provider in a `nonisolated` function keeps it free of main-actor
/// checks, which would otherwise crash the app.
private nonisolated func dynamicColor(light: UIColor, dark: UIColor) -> UIColor {
    UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light }
}

/// "Expires in 12 days", "Expired 3 months ago", with a matching color.
public struct FreshnessLabel: View {
    let freshness: Freshness

    public init(_ freshness: Freshness) {
        self.freshness = freshness
    }

    public var body: some View {
        switch freshness {
        case .unknown:
            EmptyView()
        case .fresh(let days):
            Label {
                days >= 60 ? Text("Good for ^[\(days / 30) more month](inflect: true)")
                           : Text("Good for ^[\(days) more day](inflect: true)")
            } icon: {
                Image(systemName: "checkmark.seal.fill")
            }
            .foregroundStyle(Color.freshGreen)
        case .soon(let days):
            Label {
                Text(days == 0 ? "Expires today" : "Expires in ^[\(days) day](inflect: true)")
            } icon: {
                Image(systemName: "clock.badge.exclamationmark.fill")
            }
            .foregroundStyle(Color.soonOrange)
        case .expired(let days):
            Label {
                if days == 0 {
                    Text("Expired today")
                } else if days >= 365 {
                    Text("Expired over a year ago")
                } else if days >= 60 {
                    Text("Expired ^[\(days / 30) month](inflect: true) ago")
                } else {
                    Text("Expired ^[\(days) day](inflect: true) ago")
                }
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
            }
            .foregroundStyle(.red)
        }
    }
}

// MARK: - Photos

public enum PhotoTools {
    nonisolated static let maxPixels: CGFloat = 1600

    public static func load(_ item: PhotosPickerItem) async -> UIImage? {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return UIImage(data: data)
    }

    /// A JPEG small enough to keep many of them. Runs off the main actor.
    @concurrent
    public nonisolated static func jpeg(_ image: UIImage) async -> Data? {
        render(image, longestSide: maxPixels).jpegData(compressionQuality: 0.82)
    }

    /// The main colors in a photo, most common first. Runs off the main actor.
    @concurrent
    public nonisolated static func dominantColors(in image: UIImage, count: Int = 6) async -> [RGBColor] {
        DominantColors.extract(from: pixels(of: image, side: 48), count: count)
    }

    /// The item's own color, not its background's: Vision lifts the subject out of the photo,
    /// as when you touch and hold a photo, and the subject's most common color is used.
    /// `nil` when there's no clear subject, such as a close-up of fabric that fills the frame.
    @concurrent
    public nonisolated static func subjectColor(in image: UIImage) async -> RGBColor? {
        guard let cgImage = render(image, longestSide: 512).cgImage else { return nil }
        do {
            let handler = ImageRequestHandler(cgImage)
            guard let mask = try await handler.perform(GenerateForegroundInstanceMaskRequest()),
                  !mask.allInstances.isEmpty else { return nil }
            let lifted = try mask.generateMaskedImage(for: mask.allInstances, imageFrom: handler,
                                                      croppedToInstancesExtent: true)
            let ciImage = CIImage(cvPixelBuffer: lifted)
            guard let subject = CIContext().createCGImage(ciImage, from: ciImage.extent) else { return nil }
            // Transparent pixels, the masked-out background, are skipped.
            return DominantColors.extract(from: pixels(of: UIImage(cgImage: subject), side: 48), count: 1).first
        } catch {
            return nil
        }
    }

    /// The pixels of a small, square-ish thumbnail.
    nonisolated static func pixels(of image: UIImage, side: Int) -> [RGBColor] {
        guard let cgImage = render(image, longestSide: CGFloat(side)).cgImage else { return [] }
        let width = cgImage.width, height = cgImage.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return [] }
        return stride(from: 0, to: bytes.count, by: 4).compactMap { index in
            // Skip transparent pixels, such as the background of a cut-out product shot.
            guard bytes[index + 3] > 200 else { return nil }
            return RGBColor(red: Double(bytes[index]) / 255, green: Double(bytes[index + 1]) / 255, blue: Double(bytes[index + 2]) / 255)
        }
    }

    nonisolated static func render(_ image: UIImage, longestSide: CGFloat) -> UIImage {
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let scale = min(1, longestSide / max(pixelSize.width, pixelSize.height, 1))
        let size = CGSize(width: max(1, (pixelSize.width * scale).rounded()), height: max(1, (pixelSize.height * scale).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

/// An item's photo, read and decoded in the background; its swatch or group symbol otherwise.
public struct ItemImage: View {
    @Environment(VanityStore.self) private var store
    let item: VanityItem
    var pixels: CGFloat

    @State private var image: UIImage?

    public init(item: VanityItem, pixels: CGFloat = 200) {
        self.item = item
        self.pixels = pixels
    }

    public var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Rectangle().fill(item.color?.color.gradient ?? Color.gray.opacity(0.2).gradient)
                Image(systemName: item.group.systemImage)
                    .font(.title2)
                    .foregroundStyle(placeholderSymbolStyle)
            }
        }
        .clipped()
        .accessibilityHidden(true)
        .task(id: "\(item.id)\(item.hasPhoto)") {
            guard item.hasPhoto, let data = store.photo(for: item.id) else {
                image = nil
                return
            }
            let pixels = pixels
            image = await Self.decode(data, pixels: pixels)
        }
    }

    /// Dark or light on the item's color; without a color, the system's secondary style,
    /// so the symbol stays visible on the gray placeholder in dark mode too.
    private var placeholderSymbolStyle: AnyShapeStyle {
        guard let color = item.color else { return AnyShapeStyle(.secondary) }
        return AnyShapeStyle(color.prefersDarkText ? Color.black.opacity(0.55) : Color.white.opacity(0.85))
    }

    @concurrent
    nonisolated static func decode(_ data: Data, pixels: CGFloat) async -> UIImage? {
        await UIImage(data: data)?.byPreparingThumbnail(ofSize: CGSize(width: pixels, height: pixels))
    }
}

/// The system camera.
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

/// A row of color chips to choose from, such as the main colors of a photo.
public struct SwatchPicker: View {
    let colors: [RGBColor]
    @Binding var selection: RGBColor?

    public init(colors: [RGBColor], selection: Binding<RGBColor?>) {
        self.colors = colors
        _selection = selection
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(colors, id: \.self) { color in
                    Button {
                        selection = color
                    } label: {
                        Swatch(color, size: 40)
                            .padding(3)
                            .overlay {
                                if selection == color {
                                    Circle().strokeBorder(Color.accentColor, lineWidth: 3)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(color.name))
                    .accessibilityAddTraits(selection == color ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }
}

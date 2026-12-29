import PhotosUI
import SwiftUI
import UIKit
import JournalModel

/// Turns picked photos into JPEGs small enough to keep many of them.
enum PhotoImport {
    /// Longest side of a stored photo, in pixels.
    nonisolated static let maxPixels: CGFloat = 2048

    static func load(_ items: [PhotosPickerItem]) async -> [JournalPhoto] {
        var photos: [JournalPhoto] = []
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let jpeg = await shrink(data) else { continue }
            photos.append(JournalPhoto(data: jpeg))
        }
        return photos
    }

    /// Decoding and re-encoding is slow, so it runs off the main actor.
    @concurrent
    nonisolated static func shrink(_ data: Data) async -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let longest = max(image.size.width * image.scale, image.size.height * image.scale)
        let scale = min(1, maxPixels / max(longest, 1))
        let size = CGSize(width: image.size.width * image.scale * scale, height: image.size.height * image.scale * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.82)
    }
}

/// A photo decoded in the background at the size it's shown, so lists scroll smoothly.
struct PhotoThumbnail: View {
    let photo: JournalPhoto
    var side: CGFloat = 120

    @State private var image: UIImage?

    var body: some View {
        Rectangle()
            .fill(.fill.tertiary)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipped()
            .task(id: photo.id) {
                let data = photo.data
                let pixels = side * 3
                image = await Self.thumbnail(data, pixels: pixels)
            }
            .accessibilityLabel(Text("Photo"))
    }

    @concurrent
    nonisolated static func thumbnail(_ data: Data, pixels: CGFloat) async -> UIImage? {
        await UIImage(data: data)?.byPreparingThumbnail(ofSize: CGSize(width: pixels, height: pixels))
    }
}

/// A full-width, swipeable gallery of an entry's photos.
struct PhotoGallery: View {
    let photos: [JournalPhoto]

    var body: some View {
        TabView {
            ForEach(photos) { photo in
                FullPhoto(photo: photo)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: photos.count > 1 ? .always : .never))
        .frame(height: 320)
        .clipShape(.rect(cornerRadius: 20))
    }
}

private struct FullPhoto: View {
    let photo: JournalPhoto
    @State private var image: UIImage?

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    ProgressView()
                }
            }
            .clipped()
            .task(id: photo.id) {
                let data = photo.data
                image = await PhotoThumbnail.thumbnail(data, pixels: 1600)
            }
            .accessibilityLabel(Text("Photo"))
    }
}

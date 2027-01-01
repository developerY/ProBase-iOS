import CoreGraphics
import Foundation
import FoundationModels
import ImageIO
import OSLog
import UIKit
import Vision
import KoColorModel

/// The kinds of item, for the model to choose from.
@Generable
enum ProductKind: String {
    case face, cheeks, eyes, lips, nails, skincare, hair, body, fragrance, tools
    case tops, bottoms, dresses, outerwear, shoes, accessories

    var group: ItemGroup { ItemGroup(rawValue: rawValue) ?? .accessories }
}

/// What the model reads from a product photo. Properties are in the order it fills them in.
@Generable
struct ProductFields {
    @Guide(description: "The product's name as printed, without the brand, such as 'Matte Lipstick' or 'Linen Shirt'. Empty if it isn't clear.")
    var name: String

    @Guide(description: "The brand as printed. Empty if no brand is visible.")
    var brand: String

    @Guide(description: """
        Where the item belongs. face: foundation, concealer, powder, primer. cheeks: blush, bronzer, highlighter. \
        eyes: mascara, eyeliner, eyeshadow, brows. lips: lipstick, gloss, lip balm. nails: polish. \
        skincare: cleanser, serum, moisturizer, sunscreen. hair: shampoo, styling. body: body care, deodorant, \
        oral care, shaving. fragrance: perfume. tools: brushes, sponges, devices. \
        Clothing: tops, bottoms, dresses, outerwear, shoes, accessories (bags, jewelry, scarves, hats).
        """)
    var kind: ProductKind

    @Guide(description: "The shade or color name as printed, such as 'Ruby Woo' or '220 Natural Beige'. Empty if none.")
    var shade: String

    @Guide(description: "The size or volume as printed, such as '30 ml' or 'Size M'. Empty if none.")
    var size: String

    @Guide(description: "For clothing, the fabric as printed on the label, such as '100% Cotton'. Empty otherwise.")
    var material: String
}

/// Reads a product photo on the device: Vision reads the printed text, then Apple Intelligence
/// picks out the name, brand, kind and shade. Without Apple Intelligence, KoColor's own rules
/// still read the open-jar symbol, the expiry date and the size. Nothing leaves the device.
enum ProductReader {
    nonisolated static let logger = Logger(subsystem: "com.zoewave.probase.kocolor", category: "ProductReader")

    /// Whether Apple Intelligence can help right now.
    nonisolated static var canUseModel: Bool { SystemLanguageModel.default.isAvailable }

    /// Whether the model can look at the photo itself, not just its text.
    nonisolated static var canSeeImages: Bool {
        if #available(iOS 27.0, *) { true } else { false }
    }

    /// Reads what it can. Errors only come from cancellation; anything else gives fewer details.
    nonisolated static func read(_ image: UIImage) async throws -> ProductDetails {
        guard let cgImage = image.cgImage else { return ProductDetails() }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)

        let text = (try? await recognizeText(in: cgImage, orientation: orientation)) ?? ""
        try Task.checkCancellation()
        let rules = LabelRules.read(text)

        // Before iOS 27 the model only reads text, so a photo without any has nothing for it.
        guard canUseModel, canSeeImages || !text.isEmpty else { return rules }
        // Try twice: the first request after launch can fail while Apple Intelligence is still loading.
        for attempt in 1...2 {
            do {
                let fields = try await ask(text: text, image: cgImage, orientation: orientation)
                return details(from: fields).merged(withRules: rules)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                logger.error("Apple Intelligence couldn't read the photo (try \(attempt)): \(String(describing: error), privacy: .public)")
                guard attempt == 1, isWorthRetrying(error) else { break }
                try await Task.sleep(for: .seconds(1))
            }
        }
        // Guardrails, an unsupported language, a busy model…: the rules still help.
        return rules
    }

    /// Errors about the photo itself aren't worth a second try.
    nonisolated static func isWorthRetrying(_ error: Error) -> Bool {
        if #available(iOS 27.0, *), let error = error as? LanguageModelError {
            switch error {
            case .guardrailViolation, .refusal, .unsupportedLanguageOrLocale, .contextSizeExceeded: return false
            default: return true
            }
        }
        if let error = error as? LanguageModelSession.GenerationError {
            switch error {
            case .guardrailViolation, .refusal, .unsupportedLanguageOrLocale, .exceededContextWindowSize: return false
            default: return true
            }
        }
        return true
    }

    /// Loads the model ahead of time, so reading the first photo is quicker.
    nonisolated static func prewarm() {
        guard canUseModel else { return }
        LanguageModelSession().prewarm()
    }

    /// The printed text, top to bottom.
    nonisolated static func recognizeText(in image: CGImage, orientation: CGImagePropertyOrientation) async throws -> String {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let observations = try await request.perform(on: image, orientation: orientation)
        // Vision's origin is at the bottom left, so the top of the photo has the largest y.
        let lines = observations
            .sorted { $0.boundingBox.origin.y > $1.boundingBox.origin.y }
            .map(\.transcript)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        // The on-device model's context is small; packaging rarely needs more than this.
        return lines.prefix(60).joined(separator: "\n")
    }

    private nonisolated static func ask(text: String, image: CGImage,
                                        orientation: CGImagePropertyOrientation) async throws -> ProductFields {
        // Fixed, trusted instructions. The photo and its text are untrusted, so they only go in the prompt.
        let session = LanguageModelSession {
            """
            You read photos of beauty products and clothing for a personal vanity app. The user shares \
            the text printed on the item, read by OCR, which can contain misread characters. Use only \
            what's printed or clearly visible. The brand is usually the largest word or logo, often at the top. \
            Don't guess a name or shade that isn't shown; leave that field empty instead.
            """
        }
        let printed = text.isEmpty ? "(No readable text.)" : text
        if #available(iOS 27.0, *) {
            // The model can also look at the photo itself, which helps most with clothing.
            let response = try await session.respond(generating: ProductFields.self,
                                                      options: GenerationOptions(samplingMode: .greedy)) {
                "Here is my item. Text printed on it:"
                printed
                Attachment(image, orientation: orientation)
            }
            return response.content
        } else {
            let response = try await session.respond(generating: ProductFields.self,
                                                      options: GenerationOptions(samplingMode: .greedy)) {
                "Here is my item. Text printed on it:"
                printed
            }
            return response.content
        }
    }

    nonisolated static func details(from fields: ProductFields) -> ProductDetails {
        func clean(_ text: String) -> String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'.")))
            // "MAC" stays; "VELVET MATTE LIPSTICK" reads better as "Velvet Matte Lipstick".
            return trimmed.count > 4 && trimmed == trimmed.uppercased() ? trimmed.capitalized(with: .current) : trimmed
        }
        return ProductDetails(name: clean(fields.name), brand: clean(fields.brand), group: fields.kind.group,
                              shade: clean(fields.shade), size: clean(fields.size), material: clean(fields.material))
    }
}

private extension CGImagePropertyOrientation {
    nonisolated init(_ orientation: UIImage.Orientation) {
        self = switch orientation {
        case .up: .up
        case .upMirrored: .upMirrored
        case .down: .down
        case .downMirrored: .downMirrored
        case .left: .left
        case .leftMirrored: .leftMirrored
        case .right: .right
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}

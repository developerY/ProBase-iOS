import CoreGraphics
import Foundation
import FoundationModels
import ImageIO
import OSLog
import SeaweedModel
import Vision

/// Turns receipt photos into a `ReceiptDraft`, entirely on the device:
/// Vision reads the text, then the on-device Apple Intelligence model picks out the details.
/// When Apple Intelligence isn't available, Seaweed's own rules do the job instead.
enum ReceiptReader {
    enum ReadError: Error {
        case noText
    }

    private nonisolated static let logger = Logger(subsystem: "com.zoewave.probase.seaweed", category: "ReceiptReader")

    // MARK: - Text

    /// Recognizes the text on each page and lays it out as rows, so an item and its price
    /// in separate columns end up on the same line.
    nonisolated static func text(from pages: [(image: CGImage, orientation: CGImagePropertyOrientation)]) async throws -> String {
        var pageTexts: [String] = []
        for page in pages {
            let observations = try await RecognizeDocumentsRequest().perform(on: page.image, orientation: page.orientation)
            guard let document = observations.first?.document else { continue }
            let rows = rows(from: document.text.lines, imageSize: CGSize(width: page.image.width, height: page.image.height))
            pageTexts.append(rows.isEmpty ? document.text.transcript : rows.joined(separator: "\n"))
        }
        let text = pageTexts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw ReadError.noText }
        return text
    }

    /// Groups recognized lines that sit on the same printed row, left to right, so an item and
    /// its price in separate columns end up together.
    ///
    /// Photos are rarely level: on a receipt tilted by 3°, a price on the right edge sits higher
    /// than its item by about a line. So the rows are found after undoing the tilt, which is
    /// measured from the slope of the recognized lines themselves.
    private nonisolated static func rows(from lines: [RecognizedTextObservation], imageSize: CGSize) -> [String] {
        func pixel(_ point: NormalizedPoint) -> CGPoint {
            CGPoint(x: point.x * imageSize.width, y: point.y * imageSize.height)
        }
        let slopes = lines.map { line -> Double in
            let left = pixel(line.topLeft), right = pixel(line.topRight)
            return atan2(right.y - left.y, right.x - left.x)
        }.sorted()
        let angle = slopes.isEmpty ? 0 : slopes[slopes.count / 2]
        let (sine, cosine) = (sin(angle), cos(angle))

        struct Box { let text: String; let x: Double; let y: Double; let height: Double }
        let boxes = lines.map { line -> Box in
            let corners = [line.topLeft, line.topRight, line.bottomLeft, line.bottomRight].map(pixel)
            let cx = corners.map(\.x).reduce(0, +) / 4
            let cy = corners.map(\.y).reduce(0, +) / 4
            let top = pixel(line.topLeft), bottom = pixel(line.bottomLeft)
            return Box(
                text: line.transcript,
                x: cosine * cx + sine * cy,
                y: -sine * cx + cosine * cy,
                height: hypot(top.x - bottom.x, top.y - bottom.y)
            )
        }
        // Vision's origin is bottom-left, so the top of the receipt has the largest y.
        .sorted { $0.y > $1.y }

        var rows: [[Box]] = []
        for box in boxes {
            if let first = rows.last?.first, abs(first.y - box.y) < min(first.height, box.height) * 0.6 {
                rows[rows.count - 1].append(box)
            } else {
                rows.append([box])
            }
        }
        return rows.map { row in row.sorted { $0.x < $1.x }.map(\.text).joined(separator: "   ") }
    }

    // MARK: - Understanding

    /// A session for one receipt, or `nil` when Apple Intelligence isn't available.
    ///
    /// Create it when the user starts scanning and call `prewarm()`: loading the model takes
    /// several seconds, and this way it happens while they're framing the receipt.
    nonisolated static func makeSession() -> LanguageModelSession? {
        guard SystemLanguageModel.default.isAvailable else { return nil }
        // Instructions are fixed and trusted; the receipt text is untrusted, so it only goes in the prompt.
        return LanguageModelSession {
            """
            You read the text of a shopping receipt and pull out the purchase details. \
            The text comes from OCR, so it can contain misread characters, and prices can be \
            separated from their items. Use only values printed on the receipt. Never invent items or prices.
            """
        }
    }

    /// Reads the details with Apple Intelligence if a session is given, otherwise with rules.
    nonisolated static func draft(from text: String, session: LanguageModelSession?, now: Date = .now) async -> ReceiptDraft {
        let rules = ReceiptTextParser.parse(text, now: now)
        guard let session else { return rules }
        do {
            let fields = try await extractFields(from: text, session: session)
            return merge(fields, with: rules, text: text, now: now)
        } catch {
            // Context too long, unsupported language, guardrails…: the rules still give a useful draft.
            logger.error("Apple Intelligence couldn't read the receipt, using rules: \(String(describing: error), privacy: .public)")
            return rules
        }
    }

    private nonisolated static func extractFields(from text: String, session: LanguageModelSession) async throws -> ReceiptFields {
        // The on-device model has a small context window; the details are near the top and bottom.
        let receipt = text.count > 5_000 ? String(text.prefix(3_500)) + "\n…\n" + String(text.suffix(1_500)) : text
        let response = try await session.respond(generating: ReceiptFields.self) {
            "Receipt text:"
            receipt
        }
        return response.content
    }

    /// Combines the model's answer with the rules, trusting the model only where the receipt agrees.
    nonisolated static func merge(_ fields: ReceiptFields, with rules: ReceiptDraft, text: String, now: Date) -> ReceiptDraft {
        let printed = ReceiptTextParser.allAmounts(in: text)

        // A total that isn't printed anywhere on the receipt is a guess, so prefer the rules.
        let aiTotal = decimal(fields.totalPaid)
        let total = aiTotal.flatMap { printed.contains($0) ? $0 : nil } ?? rules.total ?? aiTotal

        let items = fields.lineItems.compactMap { line -> ReceiptItem? in
            let name = line.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty, let price = decimal(line.price), printed.contains(price) else { return nil }
            return ReceiptItem(name: name, price: price)
        }

        var merchant = fields.merchantName.trimmingCharacters(in: .whitespaces)
        // "GREEN LEAF MARKET" reads better as "Green Leaf Market".
        if merchant == merchant.uppercased() { merchant = merchant.capitalized(with: .current) }
        return ReceiptDraft(
            merchant: merchant.isEmpty ? rules.merchant : merchant,
            total: total,
            date: purchaseDate(ai: date(fields.purchaseDate, now: now), rules: rules.date),
            category: fields.category.spendingCategory,
            items: items.isEmpty ? rules.items : items,
            source: .appleIntelligence
        )
    }

    /// The model gives a day; the rules also read the printed time. Use the rules' date and
    /// time when they agree on the day, so "10:14 AM" isn't lost.
    private nonisolated static func purchaseDate(ai: Date?, rules: Date?) -> Date? {
        guard let ai else { return rules }
        if let rules, Calendar.current.isDate(rules, inSameDayAs: ai) { return rules }
        return ai
    }

    private nonisolated static func decimal(_ value: Double) -> Decimal? {
        guard value > 0, value.isFinite else { return nil }
        return Decimal(string: String(format: "%.2f", value), locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Parses "2026-12-24", rejecting dates in the future or more than a year ago.
    private nonisolated static func date(_ string: String, now: Date) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        guard let day = formatter.date(from: string.trimmingCharacters(in: .whitespaces)) else { return nil }
        // Noon, so the day doesn't shift in other time zones.
        let date = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        guard date <= now.addingTimeInterval(86_400), date >= now.addingTimeInterval(-366 * 86_400) else { return nil }
        return min(date, now)
    }
}

// MARK: - Generable types

/// What the model fills in from a receipt.
@Generable
struct ReceiptFields {
    @Guide(description: "Business name, the first line of the receipt; not a slogan")
    var merchantName: String

    @Guide(description: "Final amount paid, including tax and tip")
    var totalPaid: Double

    @Guide(description: "Purchase date as YYYY-MM-DD, or empty if not printed")
    var purchaseDate: String

    var category: ReceiptCategory

    @Guide(description: "Purchased products, not totals, tax or payments", .maximumCount(25))
    var lineItems: [ReceiptLine]
}

@Generable
struct ReceiptLine {
    var name: String
    var price: Double
}

@Generable
enum ReceiptCategory {
    case groceries
    case eatingOut
    case transport
    case shopping
    case entertainment
    case health
    case home
    case gifts
    case other

    nonisolated var spendingCategory: SpendingCategory {
        switch self {
        case .groceries: .groceries
        case .eatingOut: .dining
        case .transport: .transport
        case .shopping: .shopping
        case .entertainment: .fun
        case .health: .health
        case .home: .home
        case .gifts: .gifts
        case .other: .other
        }
    }
}

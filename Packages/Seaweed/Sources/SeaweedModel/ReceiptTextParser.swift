import Foundation

/// Rule-based reading of OCR'd receipt text: total, date, merchant, items and category.
///
/// This is the fallback when Apple Intelligence isn't available, and it also checks the
/// AI's answer: a total the AI reports is only trusted if that amount is printed on the receipt.
public enum ReceiptTextParser {
    public static func parse(_ text: String, now: Date = .now, calendar: Calendar = .current) -> ReceiptDraft {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let merchant = merchant(in: lines)
        return ReceiptDraft(
            merchant: merchant,
            total: total(in: lines),
            date: date(in: text, now: now, calendar: calendar),
            category: category(for: (merchant ?? "") + "\n" + text),
            items: items(in: lines),
            source: .rules
        )
    }

    // MARK: - Amounts

    /// Money amounts in a line, in order: "12.99", "1,234.50", "12,99" (comma decimal), "$ 5.00".
    /// Whole numbers aren't treated as money; receipts print prices with two decimals.
    public static func amounts(in line: String) -> [Decimal] {
        // Whole tokens only, so dates, times, phone numbers and store numbers never match.
        line.split(whereSeparator: \.isWhitespace).compactMap { token -> Decimal? in
            let trimmed = token.trimmingCharacters(in: CharacterSet(charactersIn: "$€£¥-+()*"))
            guard let match = trimmed.wholeMatch(of: /(\d{1,3}(?:[.,]\d{3})+|\d+)[.,](\d{2})/) else { return nil }
            let whole = match.output.1.filter(\.isNumber)
            return Decimal(string: "\(whole).\(match.output.2)", locale: Locale(identifier: "en_US_POSIX"))
        }
    }

    /// Every amount printed anywhere on the receipt.
    public static func allAmounts(in text: String) -> Set<Decimal> {
        Set(text.components(separatedBy: .newlines).flatMap(amounts(in:)))
    }

    private static let totalWords = ["total", "amount due", "balance due", "to pay", "grand total", "summe", "total ttc"]
    private static let notTotalWords = ["subtotal", "sub total", "sub-total", "savings", "saved", "discount", "tax", "vat", "tip", "items", "points"]

    static func total(in lines: [String]) -> Decimal? {
        // Lines like "TOTAL 23.45". Take the largest, since "Total savings" style lines are smaller.
        let candidates = lines.enumerated().compactMap { index, line -> Decimal? in
            let lower = line.lowercased()
            guard totalWords.contains(where: lower.contains),
                  !notTotalWords.contains(where: lower.contains) else { return nil }
            // The amount is often printed on the next line, in a separate column.
            return amounts(in: line).last
                ?? (index + 1 < lines.count ? amounts(in: lines[index + 1]).first : nil)
        }
        if let best = candidates.max() { return best }
        // No total line: the largest amount on a receipt is almost always the total.
        // Payment lines ("Cash 50.00") are left out because they can exceed it.
        return lines
            .filter { line in !["cash", "change", "tendered"].contains(where: line.lowercased().contains) }
            .flatMap(amounts(in:))
            .max()
    }

    // MARK: - Date

    static func date(in text: String, now: Date, calendar: Calendar) -> Date? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        let earliest = calendar.date(byAdding: .year, value: -1, to: now) ?? .distantPast
        let latest = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        // Receipts print the purchase date first; later dates are often return-by dates.
        return detector.matches(in: text, range: range)
            .compactMap(\.date)
            .first { $0 >= earliest && $0 <= latest }
    }

    // MARK: - Merchant

    private static let notMerchantWords = ["receipt", "welcome", "thank", "tel", "phone", "www", "http", ".com", "store #", "invoice", "order"]

    /// The first line near the top that reads like a name.
    static func merchant(in lines: [String]) -> String? {
        for line in lines.prefix(6) {
            let letters = line.filter(\.isLetter).count
            let digits = line.filter(\.isNumber).count
            let lower = line.lowercased()
            guard letters >= 3, digits <= letters / 2,
                  !notMerchantWords.contains(where: lower.contains) else { continue }
            // "TRADER JOE'S" reads better as "Trader Joe's".
            return line == line.uppercased() ? line.capitalized(with: Locale.current) : line
        }
        return nil
    }

    // MARK: - Items

    private static let notItemWords = totalWords + notTotalWords + ["cash", "change", "visa", "mastercard", "amex", "card", "debit", "credit", "balance", "auth", "approved"]

    /// Lines with a name and one price, like "Oat milk   3.49".
    static func items(in lines: [String]) -> [ReceiptItem] {
        lines.compactMap { line -> ReceiptItem? in
            let lower = line.lowercased()
            guard !notItemWords.contains(where: lower.contains) else { return nil }
            let prices = amounts(in: line)
            guard prices.count == 1, let price = prices.first else { return nil }
            let name = line
                .replacing(/[$€£¥]?\s*\d[\d.,]*\d{2}\s*[A-Z]?$/, with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            guard name.filter(\.isLetter).count >= 2 else { return nil }
            return ReceiptItem(name: name, price: price)
        }
        .prefix(40)
        .map { $0 }
    }

    // MARK: - Category

    private static let categoryWords: [(SpendingCategory, [String])] = [
        (.groceries, ["grocery", "market", "supermarket", "foods", "trader joe", "whole foods", "safeway", "kroger", "aldi", "lidl", "costco", "produce"]),
        (.dining, ["restaurant", "cafe", "café", "coffee", "pizza", "burger", "grill", "bar ", "bistro", "kitchen", "starbucks", "server", "table", "gratuity"]),
        (.transport, ["fuel", "gas", "gallon", "petrol", "shell", "chevron", "parking", "transit", "uber", "lyft", "taxi"]),
        (.health, ["pharmacy", "drug", "rx", "cvs", "walgreens", "clinic", "medical"]),
        (.home, ["hardware", "home depot", "lowe's", "ikea", "furniture"]),
        (.fun, ["cinema", "theater", "theatre", "movie", "tickets", "museum", "games"]),
        (.shopping, ["apparel", "clothing", "store", "shop", "boutique", "electronics"]),
    ]

    static func category(for text: String) -> SpendingCategory? {
        let lower = text.lowercased()
        return categoryWords.first { _, words in words.contains(where: lower.contains) }?.0
    }
}

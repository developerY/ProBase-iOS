import Foundation

/// `UserDefaults` keys shared by Seaweed feature modules.
public enum SeaweedSettingsKeys {
    /// Monthly take-home income, stored as a `String` so `Decimal` round-trips exactly.
    public static let monthlyIncome = "seaweed.monthlyIncome"
    /// ISO 4217 currency code, e.g. "USD".
    public static let currencyCode = "seaweed.currencyCode"

    /// The device's currency, falling back to US dollars.
    public static var defaultCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }
}

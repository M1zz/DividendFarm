import Foundation

enum Fmt {
    /// Korean counts in 만 and 억; everyone else reads 10M.
    private static let korean = Bundle.main.preferredLocalizations.first == "ko"
    private static let locale = Locale(identifier: korean ? "ko_KR" : "en_US")

    /// Game money: 콩 at home, 솔 abroad. Small 콩 amounts (like the exchange rate) keep their decimals.
    static func money(_ value: Double, _ currency: CurrencyCode) -> String {
        if currency == .usd {
            let number = value.formatted(.number.precision(.fractionLength(2)).locale(locale))
            return String(localized: "\(number)솔")
        }
        let digits: ClosedRange<Int> = abs(value) < 100 && value != value.rounded() ? 1...2 : 0...0
        let number = value.formatted(.number.precision(.fractionLength(digits)).locale(locale))
        return String(localized: "\(number)콩")
    }

    static func krw(_ value: Double) -> String { money(value, .krw) }

    static func krwShort(_ value: Double) -> String {
        let a = abs(value)
        let short = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1)).locale(locale)
        guard korean else {
            let number = a >= 10_000 ? value.formatted(short.notation(.compactName)) : value.formatted(short.precision(.fractionLength(0)))
            return String(localized: "\(number)콩")
        }
        if a >= 100_000_000 { return "\((value / 100_000_000).formatted(short))억 콩" }
        if a >= 10_000 { return "\((value / 10_000).formatted(short))만 콩" }
        return krw(value.rounded())
    }

    static func units(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    static func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(1...2)))
    }
}

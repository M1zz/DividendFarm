import Foundation

enum Fmt {
    private static let korea = Locale(identifier: "ko_KR")

    /// Game money: 콩 at home, 솔 abroad. Small 콩 amounts (like the exchange rate) keep their decimals.
    static func money(_ value: Double, _ currency: CurrencyCode) -> String {
        let digits: ClosedRange<Int>
        if currency == .usd {
            digits = 2...2
        } else {
            digits = abs(value) < 100 && value != value.rounded() ? 1...2 : 0...0
        }
        return value.formatted(.number.precision(.fractionLength(digits)).locale(korea)) + currency.symbol
    }

    static func krw(_ value: Double) -> String { money(value, .krw) }

    static func krwShort(_ value: Double) -> String {
        let a = abs(value)
        if a >= 100_000_000 {
            return (value / 100_000_000).formatted(.number.precision(.fractionLength(0...1))) + "억 콩"
        }
        if a >= 10_000 {
            return (value / 10_000).formatted(.number.precision(.fractionLength(0...1))) + "만 콩"
        }
        return value.formatted(.number.precision(.fractionLength(0))) + "콩"
    }

    static func units(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    static func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(1...2)))
    }

    /// "약 4개월" / "약 2.5년"
    static func span(years: Double) -> String {
        guard years.isFinite, years > 0 else { return "-" }
        if years < 1 { return "약 \(max(1, Int((years * 12).rounded())))개월" }
        return "약 " + years.formatted(.number.precision(.fractionLength(0...1))) + "년"
    }
}

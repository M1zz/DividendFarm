import Foundation

enum Fmt {
    private static let korea = Locale(identifier: "ko_KR")

    static func money(_ value: Double, _ currency: CurrencyCode) -> String {
        value.formatted(
            .currency(code: currency.rawValue)
                .precision(.fractionLength(currency.fractionDigits))
                .locale(korea)
        )
    }

    static func krw(_ value: Double) -> String { money(value, .krw) }

    static func krwShort(_ value: Double) -> String {
        let a = abs(value)
        if a >= 100_000_000 {
            return (value / 100_000_000).formatted(.number.precision(.fractionLength(0...1))) + "억원"
        }
        if a >= 10_000 {
            return (value / 10_000).formatted(.number.precision(.fractionLength(0...1))) + "만원"
        }
        return value.formatted(.number.precision(.fractionLength(0))) + "원"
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

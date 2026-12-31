import Foundation

/// Everything the renderer needs to draw one plot.
struct PlotModel: Equatable {
    var kind: AnimalKind
    var units: Double
    /// Banked eggs measured in animals (eggPool / price). 1.0 = one hatch ready.
    var eggRatio: Double
    /// Banked + still-accruing (not yet paid) dividends, in animals.
    var estimatedRatio: Double
    var coinCount: Int
    var seed: Int
    var isNight: Bool

    var wholeAnimals: Int { kind == .well ? 0 : max(0, Int(units.rounded(.down))) }
    var hasYoung: Bool { kind != .well && units - units.rounded(.down) > 0.05 }
    var realEggs: Int { min(10, max(0, Int((eggRatio * 10).rounded(.down)))) }
    var estimatedEggs: Int { min(10, max(realEggs, Int((estimatedRatio * 10).rounded(.down)))) }
    var canHatch: Bool { kind.laysEggs && eggRatio >= 1 }

    static func isNight(at date: Date) -> Bool {
        let hour = Calendar.current.component(.hour, from: date)
        return hour < 6 || hour >= 19
    }
}

/// A frozen, Codable view of one holding. Shared by the app and the widget.
struct PlotSnapshot: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var ticker: String
    var kindRaw: String
    var currencyRaw: String
    var units: Double
    var price: Double
    var eggPool: Double
    var dailyIncome: Double
    var accruedAtCapture: Double
    var payoutCap: Double
    var coinCount: Int
    var seed: Int
    var capturedAt: Date
    /// Animals = invested money ÷ one animal's value. Optional so older widget snapshots still decode.
    var herd: Double? = nil
    /// Current price ÷ average cost (1 = break-even).
    var priceRatio: Double? = nil
    /// Latest dividend came in clearly below what was expected.
    var dividendCut: Bool? = nil
    /// Bond maturity (chickens).
    var maturity: Date? = nil

    enum Weather { case sunny, cloudy, rainy }

    /// Price only changes the sky over the pen; the animals themselves never get sick.
    var weather: Weather {
        let r = priceRatio ?? 1
        return r < 0.85 ? .rainy : (r < 0.97 ? .cloudy : .sunny)
    }

    var isMatured: Bool { maturity.map { $0 <= .now } ?? false }

    var kind: AnimalKind { AnimalKind(rawValue: kindRaw) ?? .duck }
    var currency: CurrencyCode { CurrencyCode(rawValue: currencyRaw) ?? .krw }

    /// Estimated dividend earned since the last payout, capped at one payout.
    func accrued(at date: Date) -> Double {
        guard kind.laysEggs else { return 0 }
        let days = max(0, date.timeIntervalSince(capturedAt) / 86_400)
        return min(payoutCap, accruedAtCapture + dailyIncome * days)
    }

    func model(at date: Date) -> PlotModel {
        let acc = accrued(at: date)
        let ratio = price > 0 ? eggPool / price : 0
        let estimated = price > 0 ? (eggPool + acc) / price : 0
        return PlotModel(kind: kind,
                         units: herd ?? units,
                         eggRatio: kind.laysEggs ? ratio : 0,
                         estimatedRatio: kind.laysEggs ? estimated : 0,
                         coinCount: coinCount,
                         seed: seed,
                         isNight: PlotModel.isNight(at: date))
    }
}

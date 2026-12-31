import Foundation
import SwiftData

@Model
final class Holding {
    var uid: UUID = UUID()
    var name: String = ""
    var ticker: String = ""
    var kindRaw: String = AnimalKind.duck.rawValue
    var currencyRaw: String = CurrencyCode.krw.rawValue
    /// Shares / units. For a cash well this is the amount of cash.
    var shares: Double = 0
    var price: Double = 0
    var annualDividendPerShare: Double = 0
    var frequencyRaw: Int = PayoutFrequency.quarterly.rawValue
    var createdAt: Date = Date()
    var sortIndex: Int = 0
    /// Average purchase price per share. 0 = unknown (treated as the current price).
    var avgCost: Double = 0
    /// Bond maturity (chickens only).
    var maturity: Date?

    @Relationship(deleteRule: .cascade, inverse: \DividendEntry.holding)
    var dividends: [DividendEntry] = []

    @Relationship(deleteRule: .cascade, inverse: \PurchaseEntry.holding)
    var purchases: [PurchaseEntry] = []

    init(name: String,
         ticker: String = "",
         kind: AnimalKind,
         currency: CurrencyCode = .krw,
         shares: Double,
         price: Double,
         annualDividendPerShare: Double = 0,
         frequency: PayoutFrequency = .quarterly,
         sortIndex: Int = 0,
         createdAt: Date = .now) {
        self.uid = UUID()
        self.name = name
        self.ticker = ticker
        self.kindRaw = kind.rawValue
        self.currencyRaw = currency.rawValue
        self.shares = shares
        self.price = price
        self.annualDividendPerShare = annualDividendPerShare
        self.frequencyRaw = frequency.rawValue
        self.sortIndex = sortIndex
        self.createdAt = createdAt
    }
}

/// A dividend that actually arrived = an egg.
@Model
final class DividendEntry {
    var uid: UUID = UUID()
    var amount: Double = 0
    var date: Date = Date()
    var holding: Holding?

    init(amount: Double, date: Date) {
        self.uid = UUID()
        self.amount = amount
        self.date = date
    }
}

/// A recorded buy. `eggsUsed` is the part paid from banked dividends (= a hatch).
@Model
final class PurchaseEntry {
    var uid: UUID = UUID()
    var shares: Double = 0
    var pricePerShare: Double = 0
    var eggsUsed: Double = 0
    var date: Date = Date()
    var holding: Holding?

    init(shares: Double, pricePerShare: Double, eggsUsed: Double, date: Date) {
        self.uid = UUID()
        self.shares = shares
        self.pricePerShare = pricePerShare
        self.eggsUsed = eggsUsed
        self.date = date
    }
}

// MARK: - Farm math

extension Holding {
    var kind: AnimalKind {
        get { AnimalKind(rawValue: kindRaw) ?? .duck }
        set { kindRaw = newValue.rawValue }
    }

    var currency: CurrencyCode {
        get { CurrencyCode(rawValue: currencyRaw) ?? .krw }
        set { currencyRaw = newValue.rawValue }
    }

    var frequency: PayoutFrequency {
        get { PayoutFrequency(rawValue: frequencyRaw) ?? .quarterly }
        set { frequencyRaw = newValue.rawValue }
    }

    var displayTicker: String { ticker.isEmpty ? name : ticker.uppercased() }

    var totalDividends: Double { dividends.reduce(0) { $0 + $1.amount } }
    var eggsSpent: Double { purchases.reduce(0) { $0 + $1.eggsUsed } }
    /// Dividends received but not yet reinvested.
    var eggPool: Double { max(0, totalDividends - eggsSpent) }

    var annualIncome: Double { kind.laysEggs ? shares * annualDividendPerShare : 0 }
    var payoutPerPeriod: Double { annualIncome / frequency.perYear }
    var dailyIncome: Double { annualIncome / 365 }
    var lastPayoutDate: Date { dividends.map(\.date).max() ?? createdAt }

    func accrued(at date: Date = .now) -> Double {
        let days = max(0, date.timeIntervalSince(lastPayoutDate) / 86_400)
        return min(payoutPerPeriod, dailyIncome * days)
    }

    var dividendYield: Double { price > 0 ? annualDividendPerShare / price : 0 }

    // MARK: Herd & weather

    var costPerShare: Double { kind == .well ? 1 : (avgCost > 0 ? avgCost : price) }
    /// Money put in. The herd is sized by this, so a falling price never shrinks it.
    var invested: Double { shares * costPerShare }
    /// Current price ÷ average cost. Drives the weather over the pen and the size of trees.
    var priceRatio: Double { kind == .well || costPerShare <= 0 ? 1 : price / costPerShare }

    /// Number of animals: invested money in KRW ÷ the value of one animal.
    func herd(unitKRW: Double, usdkrw: Double) -> Double {
        unitKRW > 0 ? invested * fx(usdkrw) / unitKRW : shares
    }

    /// True when the latest dividend came in clearly below the expected after-tax payout.
    func dividendCut(tax: Double) -> Bool {
        guard kind == .duck, payoutPerPeriod > 0,
              let last = dividends.max(by: { $0.date < $1.date }) else { return false }
        return last.amount < payoutPerPeriod * (1 - tax) * 0.85
    }

    /// Updates the average cost for a buy of `n` shares at `p`.
    func recordBuy(shares n: Double, price p: Double) {
        guard kind != .well, n > 0 else { return }
        let total = shares + n
        avgCost = total > 0 ? (shares * costPerShare + n * p) / total : p
    }
    var marketValue: Double { kind == .well ? shares : shares * price }
    /// One egg = 1/10 of a share's price.
    var eggValue: Double { price / 10 }

    var seed: Int {
        let u = uid.uuid
        return Int(u.0) << 16 | Int(u.1) << 8 | Int(u.2)
    }

    func fx(_ usdkrw: Double) -> Double { currency == .usd ? usdkrw : 1 }

    func coinCount(usdkrw: Double) -> Int {
        guard kind == .well else { return 0 }
        return min(12, max(1, Int(marketValue * fx(usdkrw) / 500_000)))
    }

    /// Years for the herd to double if every egg is hatched (constant price & dividend).
    func doublingYears(tax: Double) -> Double? {
        let r = dividendYield * (1 - tax)
        guard r > 0 else { return nil }
        let f = frequency.perYear
        return log(2) / (f * log(1 + r / f))
    }

    func snapshot(usdkrw: Double, at date: Date = .now) -> PlotSnapshot {
        let defaults = UserDefaults.standard
        let unit = defaults.object(forKey: AppKeys.herdUnit) as? Double ?? AppKeys.defaultHerdUnit
        let tax = defaults.object(forKey: AppKeys.taxRate) as? Double ?? AppKeys.defaultTax
        return PlotSnapshot(id: uid.uuidString,
                     name: name,
                     ticker: displayTicker,
                     kindRaw: kindRaw,
                     currencyRaw: currencyRaw,
                     units: shares,
                     price: kind == .well ? 1 : price,
                     eggPool: kind.laysEggs ? eggPool : 0,
                     dailyIncome: dailyIncome,
                     accruedAtCapture: kind.laysEggs ? accrued(at: date) : 0,
                     payoutCap: payoutPerPeriod,
                     coinCount: coinCount(usdkrw: usdkrw),
                     seed: seed,
                     capturedAt: date,
                     herd: kind == .well ? nil : herd(unitKRW: unit, usdkrw: usdkrw),
                     priceRatio: priceRatio,
                     dividendCut: dividendCut(tax: tax),
                     maturity: kind == .chicken ? maturity : nil)
    }
}

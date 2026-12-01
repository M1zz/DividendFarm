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

    /// Days until enough dividends exist to buy one more unit. 0 = ready now.
    func daysToHatch(at date: Date) -> Int? {
        guard kind.laysEggs, price > 0 else { return nil }
        if eggPool >= price { return 0 }
        guard dailyIncome > 0 else { return nil }
        let remaining = price - eggPool - accrued(at: date)
        return max(1, Int((remaining / dailyIncome).rounded(.up)))
    }

    func statusLine(at date: Date) -> String {
        let r = priceRatio ?? 1
        let change = (r >= 1 ? "+" : "") + Fmt.percent(r - 1)
        switch kind {
        case .tree, .hive, .hay, .wheat, .mushroom:
            let words = kind.growthWords
            return "\(r >= 1 ? words.up : words.down) \(change)"
        case .well:
            return "든든한 비상 우물"
        case .duck, .chicken:
            if kind == .chicken, let m = maturity, m <= date { return "🏁 만기 · 원금을 회수하세요" }
            var parts: [String] = []
            if dividendCut == true { parts.append("배당 줄었어요") }
            if price > 0, eggPool >= price {
                parts.append("🐣 부화 가능!")
            } else {
                let eggs = model(at: date).realEggs
                parts.append("알 \(eggs)/10")
                if price > 0 { parts.append("1주까지 \(Fmt.money(max(0, price - eggPool), currency))") }
                if let d = daysToHatch(at: date) { parts.append("D-\(d)") }
            }
            if kind == .chicken, let m = maturity {
                let days = Calendar.current.dateComponents([.day], from: date, to: m).day ?? 0
                parts.append("만기 D-\(max(0, days))")
            }
            switch weather {
            case .sunny: break
            case .cloudy: parts.append("☁️ \(change)")
            case .rainy: parts.append("🌧️ \(change)")
            }
            return parts.joined(separator: " · ")
        }
    }
}

/// Written by the app into the App Group container, read by the widget.
struct FarmSnapshot: Codable, Equatable {
    var farmName: String
    var capturedAt: Date
    var totalAnimals: Double
    var annualIncomeKRW: Double
    var eggPoolKRW: Double
    var plots: [PlotSnapshot]

    static let appGroupID = "group.com.devkoan.DividendFarm"

    static var fileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent("farm-snapshot.json")
    }

    static func load() -> FarmSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(FarmSnapshot.self, from: data)
    }

    func save() {
        guard let url = Self.fileURL, let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func nearestHatch(at date: Date) -> (plot: PlotSnapshot, days: Int)? {
        plots
            .compactMap { p in p.daysToHatch(at: date).map { (plot: p, days: $0) } }
            .min { $0.days < $1.days }
    }

    static let empty = FarmSnapshot(farmName: "배당 목장", capturedAt: .now,
                                    totalAnimals: 0, annualIncomeKRW: 0, eggPoolKRW: 0, plots: [])

    static let sample = FarmSnapshot(
        farmName: "나의 배당 목장",
        capturedAt: .now,
        totalAnimals: 163,
        annualIncomeKRW: 140_000,
        eggPoolKRW: 22_900,
        plots: [
            PlotSnapshot(id: "sample-1", name: "꽥꽥리츠", ticker: "QUACK", kindRaw: AnimalKind.duck.rawValue,
                         currencyRaw: CurrencyCode.krw.rawValue, units: 12, price: 5_000, eggPool: 3_700,
                         dailyIncome: 118, accruedAtCapture: 600, payoutCap: 3_600, coinCount: 0,
                         seed: 42, capturedAt: .now),
            PlotSnapshot(id: "sample-2", name: "국채 꼬꼬", ticker: "BOND", kindRaw: AnimalKind.chicken.rawValue,
                         currencyRaw: CurrencyCode.krw.rawValue, units: 8, price: 100_000, eggPool: 12_859,
                         dailyIncome: 83, accruedAtCapture: 5_000, payoutCap: 15_200, coinCount: 0,
                         seed: 7, capturedAt: .now),
            PlotSnapshot(id: "sample-3", name: "성장나무테크", ticker: "TREE", kindRaw: AnimalKind.tree.rawValue,
                         currencyRaw: CurrencyCode.usd.rawValue, units: 7.3, price: 180, eggPool: 0,
                         dailyIncome: 0, accruedAtCapture: 0, payoutCap: 0, coinCount: 0,
                         seed: 99, capturedAt: .now),
        ]
    )
}

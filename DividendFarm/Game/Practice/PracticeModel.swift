import Foundation
import Observation

/// One trading day: open, high, low, close.
struct Candle: Codable, Equatable {
    var o: Double
    var h: Double
    var l: Double
    var c: Double
}

/// A made-up asset in the practice market. Names and numbers are fictional on purpose:
/// the practice farm never mirrors or suggests a real security.
struct PracticeAsset: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    /// Market code shown on the quote board (optional so older saves still load).
    var ticker: String?
    var kindRaw: String
    var price: Double
    /// Annual dividend (or coupon) per share.
    var dps: Double
    /// Payments per year.
    var frequency: Int
    /// Yearly drift (already including volatility drag compensation) and volatility.
    var drift: Double
    var vol: Double
    /// How hard storms hit it (1 = like the market).
    var beta: Double
    /// Chance the dividend is cut when a storm starts.
    var cutRisk: Double
    /// Bonds: face value, term in months, and the absolute month it matures.
    var par: Double?
    var term: Int?
    var maturity: Int?
    /// Dividend was cut in the current storm.
    var wasCut: Bool?
    /// Daily candles (last ~1 year) and month-end closes (last 20 years).
    var candles: [Candle] = []
    var monthly: [Double] = []

    var kind: AnimalKind { AnimalKind(rawValue: kindRaw) ?? .duck }
    var code: String { ticker ?? id.uppercased() }
    var yield: Double { price > 0 ? dps / price : 0 }
    var dayChange: Double {
        guard candles.count >= 2 else { return 0 }
        return candles[candles.count - 1].c / candles[candles.count - 2].c - 1
    }
    var swingLabel: String { vol < 0.08 ? String(localized: "잔잔") : (vol < 0.25 ? String(localized: "보통") : String(localized: "출렁")) }
    var payEveryMonths: Int { max(1, 12 / max(1, frequency)) }
}

struct PracticePosition: Codable, Equatable {
    var shares: Double = 0
    var avgCost: Double = 0
    /// Dividends paid but not yet hatched or collected.
    var eggPool: Double = 0
    var hatches: Int = 0
}

struct PracticeNews: Codable, Equatable, Identifiable {
    var id: Int
    var day: Int
    var text: String
}

struct PracticeYearReport: Codable, Identifiable, Equatable {
    var year: Int
    var startValue: Double
    var endValue: Double
    var deposits: Double
    var dividends: Double
    var hatches: Int
    var stormSells: Int
    var stormMonths: Int
    /// Wages earned and money spent on the farm and on living (nil for years before budgets existed).
    var income: Double?
    var spending: Double?
    var id: Int { year }
    /// How much of the year's spending the eggs alone would have paid for.
    var eggCover: Double? {
        guard let spending, spending > 0 else { return nil }
        return dividends / spending
    }
    /// Growth not counting the money deposited during the year.
    var change: Double { startValue > 0 ? (endValue - deposits) / startValue - 1 : 0 }
}

struct PracticeSeason: Codable, Identifiable, Equatable {
    var number: Int
    var months: Int
    var seed: Double
    var deposit: Double
    var principal: Double
    var finalValue: Double
    var stormSells: Int
    var id: Int { number }
    var gain: Double { principal > 0 ? finalValue / principal - 1 : 0 }

    /// The season that grew the most. Nothing to compare until there are two.
    static func best(of seasons: [PracticeSeason]) -> PracticeSeason? {
        seasons.count > 1 ? seasons.max { $0.gain < $1.gain } : nil
    }
}

struct PracticeState: Codable, Equatable {
    static let daysPerMonth = 21

    var setupDone = false
    var season = 1
    var day = 0
    var startSeed = 10_000_000.0
    var monthlyDeposit = 500_000.0
    var principal = 10_000_000.0
    var cash = 10_000_000.0
    var assets: [PracticeAsset] = PracticeState.catalog
    var positions: [String: PracticePosition] = [:]

    // Market weather
    var storm = 0
    var recoveryLeft = 0
    var stormDepth = 0.0
    var recoveryBoost = 0.0
    var monthHit = 0.0
    var monthTail = 0.0
    var seed: UInt64 = UInt64.random(in: 1...UInt64.max / 2)
    // Real-history event in play (optional so older saves still load).
    // Household budget per month (optional so older saves still load; nil = the old flat deposit).
    var income: Double?
    var fixedCost: Double?
    var livingCost: Double?
    var yearIncome: Double?
    var yearSpending: Double?
    var eventID: String?
    /// Months left of an event that is not a storm (booms, single-sector shocks).
    var calmLeft: Int?
    /// Per-asset extra move this month, its running total, and the per-month recovery afterwards.
    var sectorHit: [String: Double]?
    var sectorDepth: [String: Double]?
    var sectorTail: [String: Double]?
    /// Bucket list (optional so older saves still load), the dream being chased, and the fewest months each one ever took.
    var goals: [PracticeGoal]?
    var pinnedGoal: String?
    var goalRecords: [String: Int]?

    // Records
    var valueHistory: [Double] = []
    var principalHistory: [Double] = []
    var news: [PracticeNews] = []
    var newsCounter = 0
    var totalDividends = 0.0
    var totalStormSells = 0
    var yearDividends = 0.0
    var yearDeposits = 0.0
    var yearHatches = 0
    var yearStormSells = 0
    var yearStormMonths = 0
    var yearStartValue = 10_000_000.0
    var reports: [PracticeYearReport] = []
    var seasons: [PracticeSeason] = []

    var month: Int { day / Self.daysPerMonth }
    var year: Int { month / 12 + 1 }
    var monthOfYear: Int { month % 12 + 1 }
    var dayOfMonth: Int { (day % Self.daysPerMonth) * 30 / Self.daysPerMonth + 1 }
    var dateLabel: String { String(localized: "\(year)년차 \(monthOfYear)월 \(dayOfMonth)일") }

    /// Every asset that exists in this world. Players pick from this list; nothing is typed in by hand.
    static let catalog: [PracticeAsset] = [
        asset("quack", "QQB", String(localized: "꽥꽥배당"), .duck, price: 20_000, yield: 0.05, freq: 4, drift: 0.035, vol: 0.18, beta: 0.9, cut: 0.15),
        asset("reit", "ORI", String(localized: "오리리츠"), .duck, price: 5_000, yield: 0.075, freq: 12, drift: 0.0, vol: 0.22, beta: 1.0, cut: 0.4),
        asset("etf", "OMO", String(localized: "오리모아 ETF"), .duck, price: 10_000, yield: 0.03, freq: 4, drift: 0.055, vol: 0.15, beta: 1.0, cut: 0.05),
        bond("gov", "DDG", String(localized: "든든국채"), coupon: 0.035, freq: 2, term: 36, vol: 0.02),
        bond("corp", "KKC", String(localized: "꼬꼬회사채"), coupon: 0.055, freq: 4, term: 24, vol: 0.05),
        asset("tech", "SSK", String(localized: "쑥쑥테크"), .tree, price: 50_000, yield: 0, freq: 1, drift: 0.08, vol: 0.35, beta: 1.4, cut: 0),
        asset("bio", "SSB", String(localized: "새싹바이오"), .tree, price: 8_000, yield: 0, freq: 1, drift: 0.05, vol: 0.5, beta: 1.6, cut: 0),
        // No payouts. Gold and the foreign currency lean against the market (negative beta), so they hold up in storms.
        asset("gold", "NRG", String(localized: "노랑꿀 금"), .hive, price: 80_000, yield: 0, freq: 1, drift: 0.04, vol: 0.15, beta: -0.15, cut: 0),
        // The exchange rate itself: one 솔 (the money across the sea) costs this many 콩.
        asset("usd", "SOL", String(localized: "건초 솔"), .hay, price: solStart, yield: 0, freq: 1, drift: 0.005, vol: 0.08, beta: -0.3, cut: 0),
        asset("grain", "HGM", String(localized: "황금밀 원자재"), .wheat, price: 15_000, yield: 0, freq: 1, drift: 0.02, vol: 0.28, beta: 0.5, cut: 0),
        asset("coin", "BJC", String(localized: "반짝버섯 코인"), .mushroom, price: 30_000, yield: 0, freq: 1, drift: 0.1, vol: 0.75, beta: 1.2, cut: 0),
    ]

    /// Starting exchange rate: 1솔 = 12콩.
    static let solStart = 12.0

    private static func asset(_ id: String, _ ticker: String, _ name: String, _ kind: AnimalKind, price: Double, yield: Double,
                              freq: Int, drift: Double, vol: Double, beta: Double, cut: Double) -> PracticeAsset {
        // `drift` is the long-run growth we want; add back volatility drag so it actually lands there.
        PracticeAsset(id: id, name: name, ticker: ticker, kindRaw: kind.rawValue, price: price, dps: price * yield, frequency: freq,
                      drift: drift + vol * vol / 2, vol: vol, beta: beta, cutRisk: cut)
    }

    private static func bond(_ id: String, _ ticker: String, _ name: String, coupon: Double, freq: Int, term: Int, vol: Double) -> PracticeAsset {
        PracticeAsset(id: id, name: name, ticker: ticker, kindRaw: AnimalKind.chicken.rawValue, price: 100_000, dps: 100_000 * coupon,
                      frequency: freq, drift: 0, vol: vol, beta: 0.15, cutRisk: 0, par: 100_000, term: term, maturity: term)
    }
}

/// The practice farm: fictional market, virtual money, one trading day per step (21 per month).
/// Saved to its own file, and nowhere else.
@Observable
final class PracticeStore {
    static let tax = 0.154
    static let herdUnit = 100_000.0

    /// The one market both islands look at.
    static let shared = PracticeStore()

    private(set) var state: PracticeState
    private let fileURL: URL

    /// `fileURL` is for tests; the app uses its own file in Application Support.
    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultURL
        if let data = try? Data(contentsOf: self.fileURL),
           let saved = try? JSONDecoder().decode(PracticeState.self, from: data) {
            state = saved
            migrate()
        } else {
            state = PracticeState()
        }
        publishRate()
    }

    /// The exchange rate (1솔 in 콩) is just the price of the 솔 asset; the rest of the app reads it from defaults.
    var solRate: Double { asset("usd")?.price ?? PracticeState.solStart }

    private func publishRate() {
        guard fileURL == Self.defaultURL else { return }
        UserDefaults.standard.set(solRate, forKey: AppKeys.usdkrw)
    }

    /// Brings an older save up to today's world: new assets, names and codes, and the 솔 at game scale.
    private func migrate() {
        addMissingAssets()
        if state.goals == nil { state.goals = PracticeGoal.presets }
        // Names follow the language the phone uses now.
        state.goals = goals.map { g in
            var g = g
            if let preset = PracticeGoal.presets.first(where: { $0.id == g.id }) { g.name = preset.name }
            return g
        }
        for i in state.assets.indices {
            guard let c = PracticeState.catalog.first(where: { $0.id == state.assets[i].id }) else { continue }
            state.assets[i].name = c.name
            state.assets[i].ticker = c.ticker
        }
        // The foreign currency used to be priced like a real-world rate (about 1,350).
        if let i = state.assets.firstIndex(where: { $0.id == "usd" }), state.assets[i].price > 200 {
            let k = PracticeState.solStart / 1_350
            state.assets[i].price *= k
            state.assets[i].candles = state.assets[i].candles.map { Candle(o: $0.o * k, h: $0.h * k, l: $0.l * k, c: $0.c * k) }
            state.assets[i].monthly = state.assets[i].monthly.map { $0 * k }
            if var p = state.positions["usd"] {
                p.shares /= k
                p.avgCost *= k
                state.positions["usd"] = p
            }
        }
    }

    /// Changes the monthly budget in the middle of a season.
    func setBudget(fixedCost: Double, livingCost: Double) {
        if state.income == nil { state.income = max(0, state.monthlyDeposit) }
        state.fixedCost = max(0, fixedCost)
        state.livingCost = max(0, livingCost)
        save()
    }

    /// What is left of the wages after the usual costs.
    var monthlyNet: Double {
        guard let income = state.income else { return state.monthlyDeposit }
        return income - (state.fixedCost ?? 0) - (state.livingCost ?? 0)
    }

    private static var defaultURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("practice-farm-v2.json")
    }

    func save() {
        if let data = try? JSONEncoder().encode(state) { try? data.write(to: fileURL, options: .atomic) }
    }

    // MARK: Seasons

    /// Starts a season with the chosen seed and household budget. Earlier seasons are kept.
    func start(seed: Double, income: Double, fixedCost: Double, livingCost: Double, goal: String? = nil) {
        var fresh = PracticeState()
        // Dreams the player wrote themselves and the best times carry over; progress starts again.
        fresh.goals = PracticeGoal.presets + goals.filter { $0.custom == true }.map {
            var g = $0
            g.reachedMonth = nil
            g.doneDay = nil
            return g
        }
        fresh.goalRecords = state.goalRecords
        fresh.pinnedGoal = goal
        fresh.setupDone = true
        fresh.season = state.seasons.count + 1
        fresh.seasons = state.seasons
        fresh.startSeed = seed
        fresh.income = income
        fresh.fixedCost = fixedCost
        fresh.livingCost = livingCost
        fresh.monthlyDeposit = income - fixedCost - livingCost
        fresh.principal = seed
        fresh.cash = seed
        fresh.yearStartValue = seed
        fresh.valueHistory = [seed]
        fresh.principalHistory = [seed]
        state = fresh
        warmUpCharts()
        addNews(String(localized: "🌱 \(state.season)번째 시즌 시작! 시드 \(Fmt.krw(seed)), 매달 품삯 \(Fmt.krw(income)) · 지출 \(Fmt.krw(fixedCost + livingCost))"))
        publishRate()
        save()
    }

    /// Records the current season and returns to the seed setup.
    func endSeason() {
        if state.setupDone && state.month > 0 {
            state.seasons.append(PracticeSeason(number: state.season, months: state.month, seed: state.startSeed,
                                                deposit: state.monthlyDeposit, principal: state.principal,
                                                finalValue: totalValue, stormSells: state.totalStormSells))
        }
        state.setupDone = false
        save()
    }

    /// A season saved before new assets existed gets them listed at their starting price.
    private func addMissingAssets() {
        let missing = PracticeState.catalog.filter { c in !state.assets.contains { $0.id == c.id } }
        guard !missing.isEmpty else { return }
        let first = state.assets.count
        state.assets += missing
        warmUpCharts(from: first)
    }

    /// Half a year of price history so charts are not empty on day one.
    private func warmUpCharts(from start: Int = 0) {
        var rng = SeededRandom(seed: state.seed ^ 0xC0FFEE ^ UInt64(start))
        for i in state.assets.indices where i >= start {
            var a = state.assets[i]
            var price = a.price
            var candles: [Candle] = []
            for _ in 0..<126 {
                let c = Self.dayCandle(from: price, asset: a, push: 0, rng: &rng)
                candles.append(c)
                price = c.c
            }
            // Shift so the last close equals the listing price.
            let k = a.price / price
            a.candles = candles.map { Candle(o: $0.o * k, h: $0.h * k, l: $0.l * k, c: $0.c * k) }
            a.monthly = stride(from: 20, to: 126, by: 21).map { a.candles[$0].c }
            state.assets[i] = a
        }
    }

    // MARK: Dreams

    var goals: [PracticeGoal] { state.goals ?? PracticeGoal.presets }
    var pinnedGoal: PracticeGoal? { goals.first { $0.id == state.pinnedGoal } }

    /// After-tax eggs a year from what is held today.
    var yearlyEggs: Double {
        state.assets.reduce(0) { $0 + position($1.id).shares * $1.dps * (1 - Self.tax) }
    }

    /// What the goal measures right now, and what it has to reach.
    func goalNow(_ g: PracticeGoal) -> Double {
        switch g.kind {
        case .buy, .worth: return totalValue
        case .eggsFixed, .eggsAll: return yearlyEggs
        }
    }

    func goalTarget(_ g: PracticeGoal) -> Double {
        switch g.kind {
        case .buy, .worth: return g.amount
        case .eggsFixed: return (state.fixedCost ?? 0) * 12
        case .eggsAll: return ((state.fixedCost ?? 0) + (state.livingCost ?? 0)) * 12
        }
    }

    func goalProgress(_ g: PracticeGoal) -> Double {
        if g.isReached { return 1 }
        let target = goalTarget(g)
        return target > 0 ? min(1, max(0, goalNow(g) / target)) : 0
    }

    /// Months it would take from the start of the season by saving alone, with no investing at all: the time to beat.
    func savingOnlyMonths(_ g: PracticeGoal) -> Int? {
        guard g.kind == .buy || g.kind == .worth, monthlyNet > 0 else { return nil }
        return max(0, Int(((g.amount - state.startSeed) / monthlyNet).rounded(.up)))
    }

    func pinGoal(_ id: String?) {
        state.pinnedGoal = id
        save()
    }

    func addGoal(name: String, amount: Double) {
        guard amount > 0 else { return }
        let id = "my-\(state.newsCounter)-\(Int(amount))-\(goals.count)"
        state.goals = goals + [PracticeGoal(id: id, emoji: "⭐️", name: name, kind: .buy, amount: amount, custom: true)]
        state.pinnedGoal = id
        checkGoals()
        save()
    }

    func removeGoal(_ id: String) {
        state.goals = goals.filter { $0.id != id }
        if state.pinnedGoal == id { state.pinnedGoal = nil }
        save()
    }

    /// Marks every dream the farm has grown into, keeps the best time, and returns what to announce.
    @discardableResult
    func checkGoals() -> [String] {
        guard state.setupDone else { return [] }
        var lines: [String] = []
        var list = goals
        for i in list.indices where !list[i].isReached {
            let g = list[i]
            let target = goalTarget(g)
            guard target > 0, goalNow(g) >= target else { continue }
            list[i].reachedMonth = state.month
            var line = String(localized: "🎯 \(g.title) 도달! \(PracticeGoal.span(months: state.month)) 걸렸어요")
            let best = state.goalRecords?[g.id]
            if best == nil || state.month < best! {
                var records = state.goalRecords ?? [:]
                records[g.id] = state.month
                state.goalRecords = records
                if best != nil { line += String(localized: " · 🏆 새 기록") }
            }
            if g.kind == .buy { line += String(localized: ". 집에서 꿈을 이룰 수 있어요") }
            lines.append(line)
        }
        if !lines.isEmpty {
            state.goals = list
            for l in lines { addNews(l) }
        }
        return lines
    }

    /// Pays for a dream from the well. The money leaves the farm for good.
    @discardableResult
    func buyGoal(_ id: String) -> Bool {
        guard let i = goals.firstIndex(where: { $0.id == id }), goals[i].kind == .buy, !goals[i].isBought else { return false }
        let g = goals[i]
        guard state.cash >= g.amount else { return false }
        // Taking money out lowers the money put in by the same share, so the profit rate stays what it was.
        let total = totalValue
        if total > 0 { state.principal *= max(0, 1 - g.amount / total) }
        state.cash -= g.amount
        state.yearDeposits -= g.amount
        var list = goals
        list[i].doneDay = state.day
        if list[i].reachedMonth == nil { list[i].reachedMonth = state.month }
        state.goals = list
        if state.pinnedGoal == id { state.pinnedGoal = nil }
        addNews(String(localized: "🎉 \(g.title) 꿈을 이뤘어요! \(Fmt.krw(g.amount))을 썼어요"))
        save()
        return true
    }

    // MARK: Queries

    func asset(_ id: String) -> PracticeAsset? { state.assets.first { $0.id == id } }
    func position(_ id: String) -> PracticePosition { state.positions[id] ?? PracticePosition() }

    var eggTotal: Double { state.positions.values.reduce(0) { $0 + $1.eggPool } }

    var totalValue: Double {
        state.cash + state.assets.reduce(0) { sum, a in
            let p = position(a.id)
            return sum + p.shares * a.price + p.eggPool
        }
    }

    /// Profit over the money put in (seed + deposits).
    var profit: Double { totalValue - state.principal }
    var profitRate: Double { state.principal > 0 ? profit / state.principal : 0 }

    var isStorm: Bool { state.storm > 0 }
    /// The real-history event playing out right now, if any.
    var activeEvent: MarketScenario? {
        guard state.storm > 0 || (state.calmLeft ?? 0) > 0 else { return nil }
        return MarketScenario.find(state.eventID)
    }
    var hasPositions: Bool { !state.positions.isEmpty }

    func monthsToMaturity(_ a: PracticeAsset) -> Int? { a.maturity.map { max(0, $0 - state.month) } }

    /// Trading days until the next payout of an asset.
    func daysToPayout(_ a: PracticeAsset) -> Int? {
        guard a.dps > 0 else { return nil }
        let every = a.payEveryMonths
        let nextMonthEnd = ((state.month / every) + 1) * every
        return nextMonthEnd * PracticeState.daysPerMonth - state.day
    }

    // MARK: Trading

    /// Buys `shares`, paying with that asset's eggs first when `useEggs` (a hatch), then cash.
    @discardableResult
    func buy(_ id: String, shares: Double, useEggs: Bool) -> Bool {
        guard let a = asset(id), shares > 0 else { return false }
        var p = position(id)
        let cost = shares * a.price
        let fromEggs = useEggs ? min(cost, p.eggPool) : 0
        let fromCash = cost - fromEggs
        guard fromCash <= state.cash + 0.5 else { return false }
        p.avgCost = (p.shares * p.avgCost + cost) / (p.shares + shares)
        p.shares += shares
        p.eggPool -= fromEggs
        if fromEggs > 0 {
            p.hatches += 1
            state.yearHatches += 1
        }
        state.cash -= fromCash
        state.positions[id] = p
        addNews(fromEggs > 0 ? String(localized: "🐣 \(a.name) \(Fmt.units(shares))주 부화") : String(localized: "🛒 \(a.name) \(Fmt.units(shares))주 들임 @\(Fmt.krw(a.price))"))
        save()
        return true
    }

    func sell(_ id: String, shares: Double) {
        guard let a = asset(id) else { return }
        var p = position(id)
        let n = min(shares, p.shares)
        guard n > 0 else { return }
        p.shares -= n
        state.cash += n * a.price
        if isStorm {
            state.yearStormSells += 1
            state.totalStormSells += 1
        }
        if p.shares < 0.0001 {
            state.cash += p.eggPool
            p = PracticePosition()
        }
        state.positions[id] = p.shares > 0 || p.eggPool > 0 ? p : nil
        addNews(String(localized: "🧺 \(a.name) \(Fmt.units(n))주 팔고 \(Fmt.krw(n * a.price)) 받음"))
        save()
    }

    /// Moves every nest's eggs into the well as cash (not reinvested).
    func collectEggs() {
        let total = eggTotal
        guard total > 0 else { return }
        for (id, var p) in state.positions {
            p.eggPool = 0
            state.positions[id] = p
        }
        state.cash += total
        addNews(String(localized: "🪣 알 \(Fmt.krw(total))을 우물에 부음"))
        save()
    }

    // MARK: Simulation

    struct StepResult {
        var events: [String] = []
        var paidDividends = false
        var stormStarted = false
        /// A real-history event began (storm or not): headline and story to show.
        var eventStarted: [String] = []
        var report: PracticeYearReport?
        var monthEnded = false
        /// Dreams the farm grew into this step.
        var goalReached: [String] = []
    }

    /// Advances `days` trading days; stops early at a storm or a year-end report so the player can react.
    func advance(days: Int) -> StepResult {
        var total = StepResult()
        for _ in 0..<max(1, days) {
            let r = stepDay()
            total.events += r.events
            total.paidDividends = total.paidDividends || r.paidDividends
            total.monthEnded = total.monthEnded || r.monthEnded
            if r.stormStarted { total.stormStarted = true }
            total.eventStarted += r.eventStarted
            if let report = r.report { total.report = report }
            total.goalReached += r.goalReached
            if r.stormStarted || !r.eventStarted.isEmpty || r.report != nil || !r.goalReached.isEmpty { break }
        }
        if total.monthEnded { save() }
        publishRate()
        return total
    }

    private static func gaussian(_ rng: inout SeededRandom) -> Double {
        let u1 = max(1e-9, rng.double()), u2 = rng.double()
        return sqrt(-2 * log(u1)) * cos(2 * .pi * u2)
    }

    /// One day's candle from yesterday's close. `push` is the market-wide move (scaled by beta), `extra` this asset's own.
    private static func dayCandle(from prev: Double, asset a: PracticeAsset, push: Double, extra: Double = 0, rng: inout SeededRandom) -> Candle {
        let dt = 1.0 / 252
        let daily = a.vol * sqrt(dt)
        var r: Double
        if let par = a.par {
            r = (par - prev) / prev * 0.012 + daily * 0.5 * gaussian(&rng) + push * a.beta + extra
        } else {
            r = a.drift * dt + daily * gaussian(&rng) + push * a.beta + extra
        }
        r = max(-0.3, min(0.3, r))
        let open = prev * (1 + daily * 0.25 * gaussian(&rng))
        let close = max(1, prev * (1 + r))
        let high = max(open, close) * (1 + abs(gaussian(&rng)) * daily * 0.45)
        let low = max(0.5, min(open, close) * (1 - abs(gaussian(&rng)) * daily * 0.45))
        return Candle(o: open, h: high, l: low, c: close)
    }

    private func stepDay() -> StepResult {
        var result = StepResult()
        var rng = SeededRandom(seed: state.seed &+ UInt64(state.day + 1) &* 0x9E37_79B9_7F4A_7C15)
        state.day += 1

        let push = (state.monthHit + state.monthTail) / Double(PracticeState.daysPerMonth)
        for i in state.assets.indices {
            var a = state.assets[i]
            let extra = ((state.sectorHit?[a.id] ?? 0) + (state.sectorTail?[a.id] ?? 0)) / Double(PracticeState.daysPerMonth)
            let c = Self.dayCandle(from: a.price, asset: a, push: push, extra: extra, rng: &rng)
            a.price = c.c
            a.candles.append(c)
            if a.candles.count > 260 { a.candles.removeFirst(a.candles.count - 260) }
            state.assets[i] = a
        }

        if state.day % PracticeState.daysPerMonth == 0 {
            result.monthEnded = true
            endOfMonth(&result, rng: &rng)
        }
        for e in result.events { addNews(e) }
        if result.monthEnded { result.goalReached = checkGoals() }
        return result
    }

    private func endOfMonth(_ result: inout StepResult, rng: inout SeededRandom) {
        let month = state.month   // months completed

        for i in state.assets.indices {
            var a = state.assets[i]
            a.monthly.append(a.price)
            if a.monthly.count > 240 { a.monthly.removeFirst(a.monthly.count - 240) }
            if state.monthOfYear == 1, a.kind == .duck, state.storm == 0 { a.dps *= 1.03 }
            state.assets[i] = a

            var p = position(a.id)
            if a.dps > 0, p.shares > 0, month % a.payEveryMonths == 0 {
                let net = p.shares * a.dps / Double(a.frequency) * (1 - Self.tax)
                p.eggPool += net
                state.totalDividends += net
                state.yearDividends += net
                result.paidDividends = true
                result.events.append(String(localized: "🥚 \(a.name) 알 \(Fmt.krw(net))"))
            }
            if let m = a.maturity, let par = a.par, let term = a.term, month >= m {
                if p.shares > 0 {
                    state.cash += p.shares * par + p.eggPool
                    result.events.append(String(localized: "🏁 \(a.name) 만기! 원금 \(Fmt.krw(p.shares * par))이 우물로"))
                    p = PracticePosition()
                }
                state.assets[i].maturity = m + term
                state.assets[i].price = par
            }
            state.positions[a.id] = p.shares > 0 || p.eggPool > 0 ? p : nil
        }

        // Payday: wages come in, the farm's running costs and living costs go out.
        if let income = state.income {
            let fixed = state.fixedCost ?? 0
            // Living costs never come out exactly the same two months in a row.
            let living = ((state.livingCost ?? 0) * (0.85 + rng.double() * 0.3) / 1_000).rounded() * 1_000
            let net = income - fixed - living
            state.cash += net
            state.principal += net
            state.yearDeposits += net
            state.yearIncome = (state.yearIncome ?? 0) + income
            state.yearSpending = (state.yearSpending ?? 0) + fixed + living
            result.events.append(String(localized: "💰 품삯 +\(Fmt.krw(income)) · 운영비 −\(Fmt.krw(fixed)) · 생활비 −\(Fmt.krw(living))"))
            if state.cash < 0 { coverShortfall(&result) }
            // Once a year wages go up a little, and so do prices.
            if month > 0 && month % 12 == 0 {
                state.income = (income * 1.03 / 1_000).rounded() * 1_000
                state.fixedCost = (fixed * 1.025 / 1_000).rounded() * 1_000
                state.livingCost = ((state.livingCost ?? 0) * 1.025 / 1_000).rounded() * 1_000
                state.goals = goals.map {
                    var g = $0
                    if !g.isReached && g.kind == .buy { g.amount = (g.amount * 1.025 / 10_000).rounded() * 10_000 }
                    return g
                }
                result.events.append(String(localized: "📈 새해예요. 품삯이 3% 오르고, 물가도 2.5% 올랐어요. 아직 못 이룬 꿈의 값도 올라요"))
            }
        } else if state.monthlyDeposit > 0 {
            state.cash += state.monthlyDeposit
            state.principal += state.monthlyDeposit
            state.yearDeposits += state.monthlyDeposit
            result.events.append(String(localized: "💰 월급날! 우물에 \(Fmt.krw(state.monthlyDeposit)) 적립"))
        }

        // Weather for the coming month: now and then something that really happened in markets happens here.
        if state.recoveryLeft > 0 {
            state.recoveryLeft -= 1
            if state.recoveryLeft == 0 { state.sectorTail = nil }
        }
        if state.storm > 0 || (state.calmLeft ?? 0) > 0 {
            let wasStorm = state.storm > 0
            if wasStorm { state.storm -= 1 } else { state.calmLeft = (state.calmLeft ?? 1) - 1 }
            if state.storm == 0 && (state.calmLeft ?? 0) == 0 {
                let sc = MarketScenario.find(state.eventID)
                state.calmLeft = nil
                state.recoveryLeft = sc.recovery.lowerBound + rng.int(sc.recovery.count)
                let months = Double(state.recoveryLeft)
                state.recoveryBoost = -state.stormDepth / months * sc.rebound
                state.sectorTail = (state.sectorDepth ?? [:]).mapValues { -$0 / months * sc.rebound }
                state.stormDepth = 0
                state.sectorDepth = nil
                for i in state.assets.indices { state.assets[i].wasCut = nil }
                if wasStorm {
                    result.events.append(sc.rebound >= 0.95 ? String(localized: "🌤️ 폭풍이 지나갔어요. 시장이 천천히 회복할 거예요")
                                                            : String(localized: "🌤️ 폭풍이 지나갔어요. 하지만 이번에는 다 회복되지 않을 수 있어요"))
                } else {
                    result.events.append(String(localized: "📰 \(sc.title) 같은 흐름이 끝났어요"))
                }
            }
        } else if month >= 6 && state.recoveryLeft == 0 && rng.double() < 0.04 {
            let sc = MarketScenario.pick(&rng, not: state.eventID)
            state.eventID = sc.id
            let months = sc.months.lowerBound + rng.int(sc.months.count)
            if sc.isStorm {
                state.storm = months
                result.stormStarted = true
            } else {
                state.calmLeft = months
            }
            result.eventStarted = ["\(sc.isStorm ? "🌩️" : "📰") \(sc.headline)", String(localized: "📚 실제로 있었던 일 · \(sc.title)\n\(sc.story)")]
            result.events += result.eventStarted
            if sc.cutBoost > 0 {
                for i in state.assets.indices
                where state.assets[i].kind == .duck && rng.double() < state.assets[i].cutRisk * sc.cutBoost {
                    let cut = 0.6 + rng.double() * 0.2
                    state.assets[i].dps *= cut
                    state.assets[i].wasCut = true
                    result.events.append(String(localized: "📉 \(state.assets[i].name) 배당을 \(Fmt.percent(1 - cut)) 줄인다고 발표했어요"))
                }
            }
        }
        if let sc = activeEvent {
            state.monthHit = sc.hit.lowerBound + rng.double() * (sc.hit.upperBound - sc.hit.lowerBound)
            state.sectorHit = sc.sector
            var depth = state.sectorDepth ?? [:]
            for (id, move) in sc.sector { depth[id, default: 0] += move }
            state.sectorDepth = depth
        } else {
            state.monthHit = 0
            state.sectorHit = nil
        }
        state.stormDepth += state.monthHit
        if state.storm > 0 { state.yearStormMonths += 1 }
        state.monthTail = state.recoveryLeft > 0 ? state.recoveryBoost : 0

        state.valueHistory.append(totalValue)
        state.principalHistory.append(state.principal)
        if state.valueHistory.count > 240 {
            state.valueHistory.removeFirst(state.valueHistory.count - 240)
            state.principalHistory.removeFirst(state.principalHistory.count - 240)
        }

        if month > 0 && month % 12 == 0 {
            let report = PracticeYearReport(year: month / 12, startValue: state.yearStartValue, endValue: totalValue,
                                            deposits: state.yearDeposits, dividends: state.yearDividends,
                                            hatches: state.yearHatches, stormSells: state.yearStormSells,
                                            stormMonths: state.yearStormMonths,
                                            income: state.yearIncome, spending: state.yearSpending)
            state.reports.append(report)
            result.report = report
            state.yearStartValue = totalValue
            state.yearDividends = 0
            state.yearDeposits = 0
            state.yearHatches = 0
            state.yearStormSells = 0
            state.yearStormMonths = 0
            if state.income != nil {
                state.yearIncome = 0
                state.yearSpending = 0
            }
        }
    }

    /// The well ran dry on payday: eggs go first, then the biggest holdings are sold at today's price.
    private func coverShortfall(_ result: inout StepResult) {
        let eggs = eggTotal
        if eggs > 0 {
            for id in state.positions.keys { state.positions[id]?.eggPool = 0 }
            state.cash += eggs
            result.events.append(String(localized: "🥚 우물이 말라서 알 \(Fmt.krw(eggs))을 생활비로 썼어요"))
        }
        while state.cash < 0 {
            let held = state.assets.filter { position($0.id).shares > 0 }
            guard let a = held.max(by: { position($0.id).shares * $0.price < position($1.id).shares * $1.price }) else { break }
            var p = position(a.id)
            let n = min(p.shares, (-state.cash / a.price).rounded(.up))
            p.shares -= n
            state.cash += n * a.price
            state.positions[a.id] = p.shares > 0.0001 ? p : nil
            result.events.append(String(localized: "💸 우물이 말라서 \(a.name) \(Fmt.units(n))주를 급하게 팔았어요"))
        }
        if state.cash < 0 {
            // Nothing left to sell: the unpaid part simply was not spent.
            state.principal -= state.cash
            state.yearDeposits -= state.cash
            state.cash = 0
            result.events.append(String(localized: "😢 돈이 모자라 이번 달 지출을 다 내지 못했어요"))
        }
        for id in state.positions.keys where (state.positions[id]?.shares ?? 0) <= 0 && (state.positions[id]?.eggPool ?? 0) <= 0 {
            state.positions[id] = nil
        }
    }

    private func addNews(_ text: String) {
        state.newsCounter += 1
        state.news.insert(PracticeNews(id: state.newsCounter, day: state.day, text: text), at: 0)
        if state.news.count > 80 { state.news.removeLast(state.news.count - 80) }
    }

    // MARK: Farm view

    /// Pens for the scene: every held asset, plus the cash well.
    func snapshots() -> [PlotSnapshot] {
        var out: [PlotSnapshot] = []
        for (i, a) in state.assets.enumerated() {
            guard let p = state.positions[a.id], p.shares > 0 || p.eggPool > 0 else { continue }
            let every = Double(a.payEveryMonths * PracticeState.daysPerMonth)
            let since = Double(state.day % Int(every))
            let payout = p.shares * a.dps / Double(a.frequency) * (1 - Self.tax)
            out.append(PlotSnapshot(id: a.id, name: a.name, ticker: a.code, kindRaw: a.kindRaw, currencyRaw: "KRW",
                                    units: p.shares, price: a.price,
                                    eggPool: a.kind.laysEggs ? p.eggPool : 0,
                                    dailyIncome: 0, accruedAtCapture: a.kind.laysEggs ? payout * since / every : 0,
                                    payoutCap: payout, coinCount: 0, seed: 1_000 + i * 7_919, capturedAt: .now,
                                    herd: p.shares * p.avgCost / Self.herdUnit,
                                    priceRatio: p.avgCost > 0 ? a.price / p.avgCost : 1,
                                    dividendCut: a.wasCut,
                                    maturity: nil))
        }
        out.append(PlotSnapshot(id: "cash", name: String(localized: "우물 (현금)"), ticker: "", kindRaw: AnimalKind.well.rawValue,
                                currencyRaw: "KRW", units: state.cash, price: 1, eggPool: 0, dailyIncome: 0,
                                accruedAtCapture: 0, payoutCap: 0,
                                coinCount: min(12, max(state.cash > 0 ? 1 : 0, Int(state.cash / 1_000_000))),
                                seed: 4_242, capturedAt: .now))
        return out
    }
}

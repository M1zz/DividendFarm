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
    var yield: Double { price > 0 ? dps / price : 0 }
    var dayChange: Double {
        guard candles.count >= 2 else { return 0 }
        return candles[candles.count - 1].c / candles[candles.count - 2].c - 1
    }
    var swingLabel: String { vol < 0.08 ? "잔잔" : (vol < 0.25 ? "보통" : "출렁") }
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
    var id: Int { year }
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
    var dateLabel: String { "\(year)년차 \(monthOfYear)월 \(dayOfMonth)일" }

    static let catalog: [PracticeAsset] = [
        asset("quack", "꽥꽥배당", .duck, price: 20_000, yield: 0.05, freq: 4, drift: 0.035, vol: 0.18, beta: 0.9, cut: 0.15),
        asset("reit", "오리리츠", .duck, price: 5_000, yield: 0.075, freq: 12, drift: 0.0, vol: 0.22, beta: 1.0, cut: 0.4),
        asset("etf", "오리모아 ETF", .duck, price: 10_000, yield: 0.03, freq: 4, drift: 0.055, vol: 0.15, beta: 1.0, cut: 0.05),
        bond("gov", "든든국채", coupon: 0.035, freq: 2, term: 36, vol: 0.02),
        bond("corp", "꼬꼬회사채", coupon: 0.055, freq: 4, term: 24, vol: 0.05),
        asset("tech", "쑥쑥테크", .tree, price: 50_000, yield: 0, freq: 1, drift: 0.08, vol: 0.35, beta: 1.4, cut: 0),
        asset("bio", "새싹바이오", .tree, price: 8_000, yield: 0, freq: 1, drift: 0.05, vol: 0.5, beta: 1.6, cut: 0),
    ]

    private static func asset(_ id: String, _ name: String, _ kind: AnimalKind, price: Double, yield: Double, freq: Int,
                              drift: Double, vol: Double, beta: Double, cut: Double) -> PracticeAsset {
        // `drift` is the long-run growth we want; add back volatility drag so it actually lands there.
        PracticeAsset(id: id, name: name, kindRaw: kind.rawValue, price: price, dps: price * yield, frequency: freq,
                      drift: drift + vol * vol / 2, vol: vol, beta: beta, cutRisk: cut)
    }

    private static func bond(_ id: String, _ name: String, coupon: Double, freq: Int, term: Int, vol: Double) -> PracticeAsset {
        PracticeAsset(id: id, name: name, kindRaw: AnimalKind.chicken.rawValue, price: 100_000, dps: 100_000 * coupon,
                      frequency: freq, drift: 0, vol: vol, beta: 0.15, cutRisk: 0, par: 100_000, term: term, maturity: term)
    }
}

/// The practice farm: fictional market, virtual money, one trading day per step (21 per month).
/// Saved to its own file, completely separate from the real farm's SwiftData store and the widget.
@Observable
final class PracticeStore {
    static let tax = 0.154
    static let herdUnit = 100_000.0

    private(set) var state: PracticeState
    private let fileURL: URL

    /// `fileURL` is for tests; the app uses its own file in Application Support.
    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultURL
        if let data = try? Data(contentsOf: self.fileURL),
           let saved = try? JSONDecoder().decode(PracticeState.self, from: data) {
            state = saved
        } else {
            state = PracticeState()
        }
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

    /// Starts a season with the chosen seed and monthly deposit. Earlier seasons are kept.
    func start(seed: Double, deposit: Double) {
        var fresh = PracticeState()
        fresh.setupDone = true
        fresh.season = state.seasons.count + 1
        fresh.seasons = state.seasons
        fresh.startSeed = seed
        fresh.monthlyDeposit = deposit
        fresh.principal = seed
        fresh.cash = seed
        fresh.yearStartValue = seed
        fresh.valueHistory = [seed]
        fresh.principalHistory = [seed]
        state = fresh
        warmUpCharts()
        addNews("🌱 \(state.season)번째 시즌 시작! 시드 \(Fmt.krw(seed)), 월급날마다 \(Fmt.krw(deposit))")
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

    /// Half a year of price history so charts are not empty on day one.
    private func warmUpCharts() {
        var rng = SeededRandom(seed: state.seed ^ 0xC0FFEE)
        for i in state.assets.indices {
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
        addNews(fromEggs > 0 ? "🐣 \(a.name) \(Fmt.units(shares))주 부화" : "🛒 \(a.name) \(Fmt.units(shares))주 들임 @\(Fmt.krw(a.price))")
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
        addNews("🧺 \(a.name) \(Fmt.units(n))주 팔고 \(Fmt.krw(n * a.price)) 받음")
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
        addNews("🪣 알 \(Fmt.krw(total))을 우물에 부음")
        save()
    }

    // MARK: Simulation

    struct StepResult {
        var events: [String] = []
        var paidDividends = false
        var stormStarted = false
        var report: PracticeYearReport?
        var monthEnded = false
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
            if let report = r.report { total.report = report }
            if r.stormStarted || r.report != nil { break }
        }
        if total.monthEnded { save() }
        return total
    }

    private static func gaussian(_ rng: inout SeededRandom) -> Double {
        let u1 = max(1e-9, rng.double()), u2 = rng.double()
        return sqrt(-2 * log(u1)) * cos(2 * .pi * u2)
    }

    /// One day's candle from yesterday's close.
    private static func dayCandle(from prev: Double, asset a: PracticeAsset, push: Double, rng: inout SeededRandom) -> Candle {
        let dt = 1.0 / 252
        let daily = a.vol * sqrt(dt)
        var r: Double
        if let par = a.par {
            r = (par - prev) / prev * 0.012 + daily * 0.5 * gaussian(&rng) + push * a.beta
        } else {
            r = a.drift * dt + daily * gaussian(&rng) + push * a.beta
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
            let c = Self.dayCandle(from: a.price, asset: a, push: push, rng: &rng)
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
                result.events.append("🥚 \(a.name) 알 \(Fmt.krw(net))")
            }
            if let m = a.maturity, let par = a.par, let term = a.term, month >= m {
                if p.shares > 0 {
                    state.cash += p.shares * par + p.eggPool
                    result.events.append("🏁 \(a.name) 만기! 원금 \(Fmt.krw(p.shares * par))이 우물로")
                    p = PracticePosition()
                }
                state.assets[i].maturity = m + term
                state.assets[i].price = par
            }
            state.positions[a.id] = p.shares > 0 || p.eggPool > 0 ? p : nil
        }

        // Payday
        if state.monthlyDeposit > 0 {
            state.cash += state.monthlyDeposit
            state.principal += state.monthlyDeposit
            state.yearDeposits += state.monthlyDeposit
            result.events.append("💰 월급날! 우물에 \(Fmt.krw(state.monthlyDeposit)) 적립")
        }

        // Weather for the coming month.
        if state.recoveryLeft > 0 { state.recoveryLeft -= 1 }
        if state.storm > 0 {
            state.storm -= 1
            if state.storm == 0 {
                state.recoveryLeft = 8 + rng.int(6)
                state.recoveryBoost = -state.stormDepth / Double(state.recoveryLeft) * 1.05
                state.stormDepth = 0
                for i in state.assets.indices { state.assets[i].wasCut = nil }
                result.events.append("🌤️ 폭풍이 지나갔어요. 시장이 천천히 회복할 거예요")
            }
        } else if month >= 6 && state.recoveryLeft == 0 && rng.double() < 0.025 {
            state.storm = 1 + rng.int(3)
            result.stormStarted = true
            result.events.append("🌩️ 폭풍 경보! 다음 몇 달 시장 전체가 흔들릴 거예요")
            for i in state.assets.indices where state.assets[i].kind == .duck && rng.double() < state.assets[i].cutRisk {
                let cut = 0.6 + rng.double() * 0.2
                state.assets[i].dps *= cut
                state.assets[i].wasCut = true
                result.events.append("📉 \(state.assets[i].name) 배당을 \(Fmt.percent(1 - cut)) 줄인다고 발표했어요")
            }
        }
        state.monthHit = state.storm > 0 ? -(0.045 + rng.double() * 0.035) : 0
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
                                            stormMonths: state.yearStormMonths)
            state.reports.append(report)
            result.report = report
            state.yearStartValue = totalValue
            state.yearDividends = 0
            state.yearDeposits = 0
            state.yearHatches = 0
            state.yearStormSells = 0
            state.yearStormMonths = 0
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
            out.append(PlotSnapshot(id: a.id, name: a.name, ticker: "", kindRaw: a.kindRaw, currencyRaw: "KRW",
                                    units: p.shares, price: a.price,
                                    eggPool: a.kind.laysEggs ? p.eggPool : 0,
                                    dailyIncome: 0, accruedAtCapture: a.kind.laysEggs ? payout * since / every : 0,
                                    payoutCap: payout, coinCount: 0, seed: 1_000 + i * 7_919, capturedAt: .now,
                                    herd: p.shares * p.avgCost / Self.herdUnit,
                                    priceRatio: p.avgCost > 0 ? a.price / p.avgCost : 1,
                                    dividendCut: a.wasCut,
                                    maturity: nil))
        }
        out.append(PlotSnapshot(id: "cash", name: "우물 (현금)", ticker: "", kindRaw: AnimalKind.well.rawValue,
                                currencyRaw: "KRW", units: state.cash, price: 1, eggPool: 0, dailyIncome: 0,
                                accruedAtCapture: 0, payoutCap: 0,
                                coinCount: min(12, max(state.cash > 0 ? 1 : 0, Int(state.cash / 1_000_000))),
                                seed: 4_242, capturedAt: .now))
        return out
    }
}

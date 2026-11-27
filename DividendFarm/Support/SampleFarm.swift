import Foundation
import SwiftData

/// Fictional sample holdings so the farm can be explored without real data.
enum SampleFarm {
    static func insert(into context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<Holding>())) ?? []
        var index = (existing.map(\.sortIndex).max() ?? -1) + 1
        let calendar = Calendar.current

        func daysAgo(_ days: Int) -> Date {
            calendar.date(byAdding: .day, value: -days, to: .now) ?? .now
        }

        func add(_ holding: Holding, avgCost: Double = 0, maturityInDays: Int? = nil,
                 dividends: [(amount: Double, daysAgo: Int)] = [],
                 purchases: [(shares: Double, price: Double, eggsUsed: Double, daysAgo: Int)] = []) {
            holding.sortIndex = index
            holding.avgCost = avgCost
            if let days = maturityInDays { holding.maturity = calendar.date(byAdding: .day, value: days, to: .now) }
            index += 1
            context.insert(holding)
            for d in dividends {
                let entry = DividendEntry(amount: d.amount, date: daysAgo(d.daysAgo))
                context.insert(entry)
                entry.holding = holding
            }
            for p in purchases {
                let entry = PurchaseEntry(shares: p.shares, pricePerShare: p.price,
                                          eggsUsed: p.eggsUsed, date: daysAgo(p.daysAgo))
                context.insert(entry)
                entry.holding = holding
            }
        }

        add(Holding(name: "꽥꽥리츠", ticker: "QUACK", kind: .duck, currency: .krw,
                    shares: 120, price: 5_000, annualDividendPerShare: 360,
                    frequency: .monthly, createdAt: daysAgo(130)),
            avgCost: 5_600,
            dividends: [(3_046, 100), (3_046, 70), (3_046, 40), (2_400, 10)])

        add(Holding(name: "오리전자우", ticker: "DUCKE", kind: .duck, currency: .krw,
                    shares: 35, price: 56_000, annualDividendPerShare: 1_450,
                    frequency: .quarterly, createdAt: daysAgo(150)),
            avgCost: 48_000,
            dividends: [(10_733, 40)])

        add(Holding(name: "Duck Dividend ETF", ticker: "DDIV", kind: .duck, currency: .usd,
                    shares: 42.5, price: 27.5, annualDividendPerShare: 1.0,
                    frequency: .quarterly, createdAt: daysAgo(200)),
            avgCost: 33.0,
            dividends: [(8.93, 95), (8.93, 5)],
            purchases: [(0.5, 27.0, 13.5, 4)])

        add(Holding(name: "국채 꼬꼬", ticker: "BOND", kind: .chicken, currency: .krw,
                    shares: 8, price: 100_000, annualDividendPerShare: 3_800,
                    frequency: .semiannual, createdAt: daysAgo(180)),
            avgCost: 100_000, maturityInDays: 420,
            dividends: [(12_859, 60)])

        add(Holding(name: "성장나무테크", ticker: "TREE", kind: .tree, currency: .usd,
                    shares: 7.3, price: 180, createdAt: daysAgo(90)),
            avgCost: 125)

        add(Holding(name: "비상금 우물", kind: .well, currency: .krw,
                    shares: 3_000_000, price: 1, createdAt: daysAgo(60)))

        try? context.save()
    }

    static func removeAll(from context: ModelContext) {
        for h in (try? context.fetch(FetchDescriptor<Holding>())) ?? [] { context.delete(h) }
        for d in (try? context.fetch(FetchDescriptor<DividendEntry>())) ?? [] { context.delete(d) }
        for p in (try? context.fetch(FetchDescriptor<PurchaseEntry>())) ?? [] { context.delete(p) }
        try? context.save()
    }
}

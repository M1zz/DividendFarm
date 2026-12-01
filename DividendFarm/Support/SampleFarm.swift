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

        // Listed assets only, in 콩. Prices are brought up to the market's as soon as the farm appears.
        add(Holding(name: "오리리츠", ticker: "ORI", kind: .duck,
                    shares: 120, price: 5_000, annualDividendPerShare: 375,
                    frequency: .monthly, createdAt: daysAgo(130)),
            avgCost: 5_600,
            dividends: [(3_173, 100), (3_173, 70), (3_173, 40), (2_400, 10)])

        add(Holding(name: "꽥꽥배당", ticker: "QQB", kind: .duck,
                    shares: 35, price: 20_000, annualDividendPerShare: 1_000,
                    frequency: .quarterly, createdAt: daysAgo(150)),
            avgCost: 18_000,
            dividends: [(7_403, 40)])

        add(Holding(name: "오리모아 ETF", ticker: "OMO", kind: .duck,
                    shares: 150, price: 10_000, annualDividendPerShare: 300,
                    frequency: .quarterly, createdAt: daysAgo(200)),
            avgCost: 11_000,
            dividends: [(9_518, 95), (9_518, 5)],
            purchases: [(1, 9_800, 9_800, 4)])

        add(Holding(name: "든든국채", ticker: "DDG", kind: .chicken,
                    shares: 8, price: 100_000, annualDividendPerShare: 3_500,
                    frequency: .semiannual, createdAt: daysAgo(180)),
            avgCost: 100_000, maturityInDays: 420,
            dividends: [(11_844, 60)])

        add(Holding(name: "쑥쑥테크", ticker: "SSK", kind: .tree,
                    shares: 7, price: 50_000, createdAt: daysAgo(90)),
            avgCost: 38_000)

        add(Holding(name: "노랑꿀 금", ticker: "NRG", kind: .hive,
                    shares: 4, price: 80_000, createdAt: daysAgo(75)),
            avgCost: 70_000)

        add(Holding(name: "비상금 우물", kind: .well,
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

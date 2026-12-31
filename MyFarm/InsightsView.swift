import SwiftUI
import SwiftData

struct InsightsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Holding.sortIndex) private var holdings: [Holding]
    @Query(sort: \DividendEntry.date) private var dividends: [DividendEntry]
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate
    @AppStorage(AppKeys.taxRate) private var taxRate = AppKeys.defaultTax
    @AppStorage(AppKeys.herdUnit) private var herdUnit = AppKeys.defaultHerdUnit
    @State private var years: Double = 20
    @State private var scope: UUID?

    private var egglayers: [Holding] { holdings.filter { $0.kind.laysEggs && $0.shares > 0 } }

    private var scoped: [Holding] {
        guard let scope else { return egglayers }
        return egglayers.filter { $0.uid == scope }
    }

    /// Herd size multiplier after `y` years of reinvesting every after-tax dividend.
    private func dripFactor(_ h: Holding, years y: Double) -> Double {
        let f = h.frequency.perYear
        let r = h.dividendYield * (1 - taxRate)
        return pow(1 + r / f, f * y)
    }

    private func herd(_ h: Holding) -> Double { h.herd(unitKRW: herdUnit, usdkrw: usdkrw) }

    private var dripSeries: [Double] {
        (0...Int(years)).map { y in scoped.reduce(0) { $0 + herd($1) * dripFactor($1, years: Double(y)) } }
    }

    private var holdSeries: [Double] {
        Array(repeating: scoped.reduce(0) { $0 + herd($1) }, count: Int(years) + 1)
    }

    private var monthly: [(month: Date, krw: Double)] {
        let cal = Calendar.current
        guard let thisMonth = cal.dateInterval(of: .month, for: .now)?.start,
              let start = cal.date(byAdding: .month, value: -11, to: thisMonth) else { return [] }
        var buckets: [Date: Double] = [:]
        for i in 0..<12 {
            if let m = cal.date(byAdding: .month, value: i, to: start) { buckets[m] = 0 }
        }
        for d in dividends where d.date >= start {
            guard let m = cal.dateInterval(of: .month, for: d.date)?.start else { continue }
            buckets[m, default: 0] += d.amount * (d.holding?.fx(usdkrw) ?? 1)
        }
        return buckets.map { (month: $0.key, krw: $0.value) }.sorted { $0.month < $1.month }
    }

    var body: some View {
        PixelScreen(title: "미래 목장", trailing: PixelBarButton(title: "닫기") { dismiss() }) {
            if egglayers.isEmpty {
                PixelSection {
                    Text("알을 낳는 동물이 아직 없어요").font(.pxHeadline)
                    Text("배당주(오리)나 채권(닭)을 들이면 미래 목장을 그려 드려요.")
                }
            } else {
                PixelSection {
                    PixelMenuPicker(label: "범위", selection: $scope,
                                    options: [(UUID?.none, "목장 전체")] + egglayers.map { (Optional($0.uid), $0.name) })
                    PixelStepper(label: "몇 년 뒤", value: $years, range: 5...40, step: 5) { "\(Int($0))년" }
                }
                projectionPanel
                summaryPanel
                unhatchedPanel
            }
            monthlyPanel
            Text("주가와 배당이 지금 그대로라고 가정한 단순 계산이에요. 미래 수익을 보장하지 않고, 투자 권유가 아니에요.")
                .foregroundStyle(Palette.outline.opacity(0.7))
        }
    }

    private var projectionPanel: some View {
        PixelSection(title: "\(Int(years))년 뒤 \(scope == nil ? "우리 목장" : (scoped.first?.name ?? ""))") {
            PixelLineChart(lines: [
                PixelChartLine(values: dripSeries, color: Palette.orange),
                PixelChartLine(values: holdSeries, color: Palette.stoneDark, dashed: true),
            ], height: 200, format: { "\(Fmt.units($0.rounded()))마리" })
            HStack(spacing: 14) {
                HStack(spacing: 4) { Rectangle().fill(Palette.orange).frame(width: 14, height: 3); Text("알을 부화시키면") }
                HStack(spacing: 4) { Rectangle().fill(Palette.stoneDark).frame(width: 14, height: 3); Text("모으기만 하면") }
            }
            .foregroundStyle(Palette.outline.opacity(0.8))
        }
    }

    private var summaryPanel: some View {
        let y = years
        let dripEnd = dripSeries.last ?? 0
        let holdEnd = holdSeries.last ?? 0
        let incomeNow = scoped.reduce(0) { $0 + $1.annualIncome * $1.fx(usdkrw) * (1 - taxRate) }
        let incomeDrip = scoped.reduce(0) { $0 + $1.annualIncome * $1.fx(usdkrw) * (1 - taxRate) * dripFactor($1, years: y) }
        let value = scoped.reduce(0) { $0 + $1.marketValue * $1.fx(usdkrw) }
        let blendedYield = value > 0 ? incomeNow / value : 0
        let doubling = blendedYield > 0 ? log(2) / log(1 + blendedYield) : 0

        return PixelSection(title: "비교해 보면") {
            PixelRow(label: "알을 부화시키면", value: "\(Fmt.units(dripEnd.rounded(.down)))마리", valueColor: Palette.orange)
            PixelRow(label: "모으기만 하면", value: "\(Fmt.units(holdEnd.rounded(.down)))마리")
            PixelDivider()
            Text("부화시키면 \(Int(y))년 뒤 1년에 받는 배당이 \(Fmt.krwShort(incomeNow)) → \(Fmt.krwShort(incomeDrip))로 늘어요.")
            Text("모으기만 하면 무리는 그대로이고, 알 바구니에 \(Fmt.krwShort(incomeNow * y))이 쌓여요.")
            if doubling > 0 {
                Text("세후 배당률 \(Fmt.percent(blendedYield)) 기준, 무리가 두 배가 되는 데 \(Fmt.span(years: doubling))이 걸려요. 복리는 느리게 시작해서 나중에 빨라져요.")
                    .foregroundStyle(Palette.outline.opacity(0.8))
            }
        }
    }

    private var unhatchedPanel: some View {
        let pool = scoped.reduce(0) { $0 + $1.eggPool * $1.fx(usdkrw) }
        let shares = scoped.reduce(0) { $0 + ($1.price > 0 ? $1.eggPool / $1.price : 0) }
        return PixelSection(fill: pool > 0 ? Color(hex: 0xFFF1B8) : Palette.cream) {
            HStack(spacing: 12) {
                SpriteIcon(sprite: Sprites.egg, pixel: 5)
                VStack(alignment: .leading, spacing: 4) {
                    Text("부화 안 한 알 \(Fmt.krw(pool))").font(.px(17, bold: true))
                    Text(pool > 0
                         ? "지금 재투자하면 \(Fmt.units(shares))주만큼이에요. 놀고 있는 알은 알을 낳지 않아요."
                         : "모든 알이 부화했어요. 깔끔한 목장이에요!")
                }
            }
        }
    }

    private var monthlyPanel: some View {
        let bars = monthly
        return PixelSection(title: "최근 12개월 알 (실수령 배당)") {
            PixelBarChart(values: bars.map(\.krw),
                          labels: bars.map { "\(Calendar.current.component(.month, from: $0.month))" })
            PixelRow(label: "12개월 합계", value: Fmt.krw(bars.reduce(0) { $0 + $1.krw }))
        }
    }
}

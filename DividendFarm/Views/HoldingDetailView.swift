import SwiftUI
import SwiftData

private enum LogItem: Identifiable {
    case dividend(DividendEntry)
    case purchase(PurchaseEntry)

    var id: PersistentIdentifier {
        switch self {
        case .dividend(let d): return d.persistentModelID
        case .purchase(let p): return p.persistentModelID
        }
    }

    var date: Date {
        switch self {
        case .dividend(let d): return d.date
        case .purchase(let p): return p.date
        }
    }
}

struct HoldingDetailView: View {
    let holding: Holding
    /// Pushed inside the ledger (back) rather than presented as a sheet (close).
    var pushed = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate
    @AppStorage(AppKeys.taxRate) private var taxRate = AppKeys.defaultTax
    @AppStorage(AppKeys.herdUnit) private var herdUnit = AppKeys.defaultHerdUnit
    @State private var showLay = false
    @State private var showHatch = false
    @State private var showEdit = false
    @State private var showSell = false
    @State private var celebration: String?

    var body: some View {
        let now = Date()
        let snap = holding.snapshot(usdkrw: usdkrw, at: now)
        let model = snap.model(at: now)
        PixelScreen(title: holding.name,
                    leading: PixelBarButton(title: pushed ? "◀ 뒤로" : "닫기") { dismiss() },
                    trailing: PixelBarButton(title: "편집") { showEdit = true }) {
                PlotSceneView(model: model)
                    .frame(height: sizeClass == .regular ? 320 : 240)
                    .overlay(alignment: .topLeading) { WoodSign(text: holding.displayTicker).padding(10) }
                    .overlay {
                        if let celebration {
                            HatchCelebration(message: celebration)
                                .transition(.opacity)
                        }
                    }
                    .pixelBorder()

                if holding.kind.laysEggs {
                    eggPanel(snap: snap, model: model, now: now)
                }
                actionButtons(model: model)
                statsGrid(now: now)
                historyPanel
        }
        .sheet(isPresented: $showLay) { LayEggSheet(holding: holding) }
        .sheet(isPresented: $showHatch) { HatchSheet(holding: holding) { celebrate() } }
        .sheet(isPresented: $showEdit) { HoldingEditor(holding: holding) }
        .sheet(isPresented: $showSell) { SellSheet(holding: holding) {} }
    }

    // MARK: Sections

    private func eggPanel(snap: PlotSnapshot, model: PlotModel, now: Date) -> some View {
        PixelPanel {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("알 바구니").font(.pixel(17))
                    Spacer()
                    Text("\(model.realEggs)/10").font(.pixel(17))
                }
                EggBar(real: model.realEggs, estimated: model.estimatedEggs, height: 14)
                Text(eggStatus(snap: snap, now: now)).font(.px(17, bold: true))
                Text("알 1개 = \(Fmt.money(holding.eggValue, holding.currency)) (1주 가격의 1/10) · 흐린 알은 아직 지급 전인 예상 배당이에요.")
                    .font(.px())
                    .foregroundStyle(Palette.outline.opacity(0.7))
            }
            .foregroundStyle(Palette.outline)
        }
    }

    private func eggStatus(snap: PlotSnapshot, now: Date) -> String {
        if holding.price > 0, holding.eggPool >= holding.price {
            let n = Int((holding.eggPool / holding.price).rounded(.down))
            return "🐣 알이 다 모였어요! 배당금으로 \(n)주를 살 수 있어요."
        }
        if let days = snap.daysToHatch(at: now) {
            return "다음 \(holding.kind.animalName)까지 약 \(days)일"
        }
        return "배당 정보를 넣으면 부화 시점을 계산해 드려요."
    }

    @ViewBuilder
    private func actionButtons(model: PlotModel) -> some View {
        HStack(spacing: 14) {
            if holding.kind.laysEggs {
                Button("🥚 배당 받음") { showLay = true }
                    .buttonStyle(PixelButtonStyle(color: Palette.cream))
                Button("🐣 부화시키기") { showHatch = true }
                    .buttonStyle(PixelButtonStyle(color: model.canHatch ? Palette.yellow : Palette.cream))
            } else {
                Button(holding.kind == .tree ? "🌱 더 심기" : "💧 우물 채우기") { showHatch = true }
                    .buttonStyle(PixelButtonStyle())
            }
        }
        if holding.shares > 0 {
            Button(sellTitle) { showSell = true }
                .buttonStyle(PixelButtonStyle(color: Palette.cream))
        }
    }

    private var sellTitle: String {
        if holding.kind == .chicken, let m = holding.maturity, m <= .now { return "🏁 만기 회수" }
        switch holding.kind {
        case .duck, .chicken: return "🧺 시장에 보내기 (팔기)"
        case .tree: return "🪓 열매 거두기 (팔기)"
        case .well: return "🪣 우물물 뜨기 (꺼내기)"
        }
    }

    private func statsGrid(now: Date) -> some View {
        var items: [StatItem] = []
        let c = holding.currency
        if holding.kind == .well {
            items.append(StatItem(title: "현금", value: Fmt.money(holding.shares, c)))
        } else {
            items.append(StatItem(title: "보유", value: "\(Fmt.units(holding.shares))주"))
            items.append(StatItem(title: "현재가", value: Fmt.money(holding.price, c)))
            items.append(StatItem(title: "평가액", value: Fmt.money(holding.marketValue, c)))
            items.append(StatItem(title: "평균 매수가", value: Fmt.money(holding.costPerShare, c)))
            let r = holding.priceRatio - 1
            items.append(StatItem(title: "매수가 대비", value: (r >= 0 ? "+" : "") + Fmt.percent(r)))
            items.append(StatItem(title: "무리 크기", value: "\(Fmt.units(holding.herd(unitKRW: herdUnit, usdkrw: usdkrw).rounded(.down)))\(holding.kind.unit)"))
            if let m = holding.maturity, holding.kind == .chicken {
                items.append(StatItem(title: "만기일", value: m.formatted(date: .abbreviated, time: .omitted)))
            }
        }
        if holding.kind.laysEggs {
            items.append(StatItem(title: "연 배당(세전 예상)", value: Fmt.money(holding.annualIncome, c)))
            items.append(StatItem(title: "배당률", value: Fmt.percent(holding.dividendYield)))
            items.append(StatItem(title: "알 바구니", value: Fmt.money(holding.eggPool, c)))
            items.append(StatItem(title: "쌓이는 중(예상)", value: Fmt.money(holding.accrued(at: now), c)))
            items.append(StatItem(title: "무리가 2배 되기까지",
                                  value: holding.doublingYears(tax: taxRate).map { Fmt.span(years: $0) } ?? "-"))
        }
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
            ForEach(items) { StatTile(title: $0.title, value: $0.value) }
        }
    }

    private var historyPanel: some View {
        let items: [LogItem] = (holding.dividends.map { LogItem.dividend($0) }
                                + holding.purchases.map { LogItem.purchase($0) })
            .sorted { $0.date > $1.date }
        return PixelPanel {
            VStack(alignment: .leading, spacing: 10) {
                Text("목장 일지").font(.pixel(17))
                if items.isEmpty {
                    Text("아직 기록이 없어요. 배당을 받으면 ‘배당 받음’을 눌러 알을 낳아 주세요.")
                        .font(.px())
                } else {
                    ForEach(items) { item in
                        row(item)
                            .contextMenu {
                                Button("기록 삭제", systemImage: "trash", role: .destructive) { delete(item) }
                            }
                        Divider()
                    }
                    Text("기록을 길게 눌러 삭제할 수 있어요.").font(.px()).foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(Palette.outline)
        }
    }

    @ViewBuilder
    private func row(_ item: LogItem) -> some View {
        let c = holding.currency
        HStack(alignment: .firstTextBaseline) {
            switch item {
            case .dividend(let d):
                Text("🥚 알 낳음")
                Spacer()
                Text("+\(Fmt.money(d.amount, c))").font(.pixel(17))
            case .purchase(let p):
                Text(p.shares < 0 ? "🧺 내보냄 \(Fmt.units(p.shares))"
                     : (p.eggsUsed > 0 ? "🐣 부화 +\(Fmt.units(p.shares))" : "🛒 새로 들임 +\(Fmt.units(p.shares))"))
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("@ \(Fmt.money(p.pricePerShare, c))").font(.pixel(17))
                    if p.eggsUsed > 0 {
                        Text("알 \(Fmt.money(p.eggsUsed, c)) 사용").font(.px())
                    }
                }
            }
            Text(item.date, format: .dateTime.year(.twoDigits).month().day())
                .font(.px())
                .foregroundStyle(.secondary)
                .frame(width: 74, alignment: .trailing)
        }
        .font(.px())
    }

    // MARK: Actions

    private func delete(_ item: LogItem) {
        switch item {
        case .dividend(let d):
            context.delete(d)
        case .purchase(let p):
            holding.shares = max(0, holding.shares - p.shares)
            context.delete(p)
        }
        try? context.save()
        WidgetSync.push(context: context)
    }

    private func celebrate() {
        let message: String
        switch holding.kind {
        case .duck: message = "새 오리가 부화했어요!"
        case .chicken: message = "새 닭이 부화했어요!"
        case .tree: message = "새 나무를 심었어요!"
        case .well: message = "우물이 차올랐어요!"
        }
        FarmAudio.shared.play(.hatch)
        withAnimation { celebration = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            withAnimation { celebration = nil }
        }
    }
}

struct HatchCelebration: View {
    let message: String
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            Canvas { ctx, size in
                let p: CGFloat = 5
                let cx = Int(size.width / p / 2) - 4
                let cy = Int(size.height / p / 2) - 6 - Int(abs(sin(t * 6)) * 3)
                Sprites.duckling.draw(in: ctx, x: cx, y: cy, pixel: p)
                for i in 0..<8 {
                    let a = Double(i) / 8 * 2 * .pi + t
                    let r = 8 + t * 7
                    Sprites.sparkle.draw(in: ctx,
                                         x: Int(Double(cx + 4) + cos(a) * r) - 2,
                                         y: Int(Double(cy + 3) + sin(a) * r * 0.6) - 2,
                                         pixel: p, opacity: max(0, 1 - t / 2.2))
                }
            }
        }
        .background(Palette.night.opacity(0.25))
        .overlay(alignment: .bottom) {
            Text(message)
                .font(.pixel(17))
                .foregroundStyle(Palette.outline)
                .padding(8)
                .background(Palette.cream)
                .pixelBorder(2, shadow: 3)
                .padding(14)
        }
        .allowsHitTesting(false)
    }
}

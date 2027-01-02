import LeeoKit
import SwiftUI

/// (asset id, buying, hatched)
typealias PracticeTradeCallback = (String, Bool, Bool) -> Void

/// A grid of pixel choice buttons.
struct PixelChoiceGrid<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]
    var columns = 2

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: columns), spacing: 10) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let on = option.0 == selection
                Button { selection = option.0 } label: {
                    Text(option.1)
                        .font(.px(17, bold: on))
                        .foregroundStyle(on ? Palette.cream : Palette.outline)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(on ? Palette.wood : Palette.cream)
                        .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
                        .background(Rectangle().fill(Palette.outline).offset(x: on ? 0 : 2, y: on ? 0 : 2))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// Every finished season, latest first.
private struct PastSeasons: View {
    let seasons: [PracticeSeason]
    /// 미리 써 보기: 가장 잘 키운 시즌. 정식으로 낼 때 스위치를 지운다.
    @AppStorage(LeeoPreview.key("season.best")) private var showsBest = false

    var body: some View {
        if !seasons.isEmpty {
            PixelSection(title: String(localized: "지난 시즌")) {
                if showsBest, let best = PracticeSeason.best(of: seasons) {
                    PixelRow(label: String(localized: "🏆 가장 잘 키운 \(best.number)시즌"),
                             value: MarketColor.signed(best.gain), valueColor: MarketColor.of(best.gain))
                    PixelDivider()
                }
                ForEach(seasons.reversed()) { s in
                    PixelRow(label: String(localized: "\(s.number)시즌 · \(s.months / 12)년 \(s.months % 12)개월"),
                             value: MarketColor.signed(s.gain), valueColor: MarketColor.of(s.gain))
                }
            }
        }
    }
}

// MARK: - Setup

struct PracticeSetupView: View {
    let store: PracticeStore
    var onStart: () -> Void

    private enum Seed: Hashable { case small, mid, big, custom }
    @State private var seed: Seed = .mid
    @State private var customSeed: Double = 20_000_000
    @State private var fixedCost: Double = 1_200_000
    @State private var livingCost: Double = 1_500_000
    @State private var goalID = "dog"

    /// Wages are set by the game: a farmhand's pay that grows a little every year.
    private let income = 3_500_000.0

    private var seedAmount: Double {
        switch seed {
        case .small: return 3_000_000
        case .mid: return 10_000_000
        case .big: return 50_000_000
        case .custom: return max(100_000, customSeed)
        }
    }

    private var net: Double { income - fixedCost - livingCost }

    var body: some View {
        PixelScreen(title: String(localized: "목장 시작"),
                    trailing: PixelBarButton(title: String(localized: "시작")) { start() }) {
            PixelSection(title: String(localized: "배당목장은")) {
                Text("콩이라는 돈과 이 세계의 종목으로 하는 투자 게임이에요. 시세판에서 골라 사고팔고, 시간을 빨리 흘려 몇 년을 몇 분 만에 겪어 봐요.")
                Text("실제 돈과 실제 종목은 하나도 없어요.")
                    .foregroundStyle(Palette.outline.opacity(0.7))
            }

            PixelSection(title: String(localized: "처음 시드")) {
                PixelChoiceGrid(selection: $seed, options: [(.small, String(localized: "300만 콩")), (.mid, String(localized: "1,000만 콩")), (.big, String(localized: "5,000만 콩")), (.custom, String(localized: "직접 입력"))])
                if seed == .custom {
                    PixelNumberField(label: String(localized: "시드"), value: $customSeed, suffix: String(localized: "콩"), integer: true)
                }
                PixelRow(label: String(localized: "시작 금액"), value: Fmt.krw(seedAmount))
            }

            PixelSection(title: String(localized: "매달 살림"),
                         footer: String(localized: "매달 말 품삯이 들어오고 운영비와 생활비가 나가요. 남은 돈이 우물(현금)에 쌓여요. 생활비는 달마다 조금씩 달라지고, 해마다 품삯은 3%, 물가는 2.5% 올라요. 우물이 마르면 알과 자산을 급하게 팔아야 해요. 집에서 언제든 바꿀 수 있어요.")) {
                PixelRow(label: String(localized: "품삯 (고정 수입)"), value: Fmt.krw(income))
                PixelNumberField(label: String(localized: "목장 운영비 (고정 지출)"), value: $fixedCost, suffix: String(localized: "콩"), integer: true)
                PixelNumberField(label: String(localized: "생활비 (지출)"), value: $livingCost, suffix: String(localized: "콩"), integer: true)
                PixelDivider()
                PixelRow(label: String(localized: "매달 남는 돈"), value: Fmt.krw(net), valueColor: net >= 0 ? Palette.outline : MarketColor.down)
            }

            PixelSection(title: String(localized: "이번 시즌의 꿈"),
                         footer: String(localized: "꿈마다 필요한 자산이 있어요. 목장 가치가 거기에 닿는 데 걸린 시간이 기록이에요. 가장 짧은 시간에 닿아 보세요. 집에서 다른 꿈으로 바꾸거나 내 꿈을 직접 적을 수 있어요.")) {
                PixelChoiceGrid(selection: $goalID,
                                options: store.goals.filter { $0.kind != .eggsFixed }.map { ($0.id, "\($0.title)\n\(goalNeed($0))") })
                if let g = store.goals.first(where: { $0.id == goalID }) {
                    if let best = store.state.goalRecords?[g.id] {
                        PixelRow(label: String(localized: "🏆 내 최고 기록"), value: PracticeGoal.span(months: best))
                    }
                    if g.kind != .eggsAll {
                        let months = net > 0 ? Int(((g.amount - seedAmount) / net).rounded(.up)) : nil
                        PixelRow(label: String(localized: "투자 없이 모으기만 하면"),
                                 value: months.map { $0 <= 0 ? String(localized: "이미 닿아 있어요") : PracticeGoal.span(months: $0) } ?? String(localized: "닿을 수 없어요"))
                    }
                }
            }

            PastSeasons(seasons: store.state.seasons)

            Button("🌱 이 조건으로 시작하기") { start() }
                .buttonStyle(PixelButtonStyle())
        }
    }

    private func goalNeed(_ g: PracticeGoal) -> String {
        g.kind == .eggsAll ? String(localized: "알 ≥ 지출") : Fmt.krwShort(g.amount)
    }

    private func start() {
        store.start(seed: seedAmount, income: income, fixedCost: max(0, fixedCost), livingCost: max(0, livingCost), goal: goalID)
        FarmAudio.shared.play(.coin)
        onStart()
    }
}

// MARK: - Market (quote board)

struct PracticeMarketView: View {
    let store: PracticeStore
    var onTraded: PracticeTradeCallback
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PixelScreen(title: String(localized: "시장 시세판"), leading: PixelBarButton(title: String(localized: "닫기")) { dismiss() }) {
            PixelSection {
                PixelRow(label: String(localized: "오늘"), value: store.state.dateLabel)
                PixelRow(label: String(localized: "우물(현금)"), value: Fmt.krw(store.state.cash))
                if store.isStorm {
                    Text("🌩️ 폭풍이 지나가는 중이에요. 시장 전체가 출렁여요.")
                        .foregroundStyle(MarketColor.down)
                }
            }

            if !store.state.news.isEmpty {
                PixelSection(title: String(localized: "소식")) {
                    ForEach(store.state.news.prefix(3)) { Text($0.text) }
                }
            }

            ForEach(AnimalKind.allCases.filter { $0 != .well }) { kind in
                let items = store.state.assets.filter { $0.kind == kind }
                if !items.isEmpty {
                    PixelSection(title: kind.title) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { i, a in
                            if i > 0 { PixelDivider() }
                            NavigationLink(value: a.id) { quoteRow(a) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }

            Text("이 세계에 있는 자산은 여기 있는 게 전부예요. 환율은 건초 솔(SOL)의 값이에요: 1솔 = \(Fmt.krw(store.solRate)). 모두 지어낸 것이고 실제 회사나 상품과 관계없어요.")
                .foregroundStyle(Palette.outline.opacity(0.7))
        }
    }

    private func quoteRow(_ a: PracticeAsset) -> some View {
        let held = store.position(a.id).shares
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                SpriteIcon(sprite: a.kind.sprite, pixel: 2)
                VStack(alignment: .leading, spacing: 0) {
                    Text(a.name).font(.px(17, bold: true))
                    Text(a.code).foregroundStyle(Palette.outline.opacity(0.6))
                }
                Spacer(minLength: 6)
                Text(Fmt.krw(a.price)).font(.pxMono()).fixedSize()
                Text("▶").foregroundStyle(Palette.outline.opacity(0.4))
            }
            HStack(spacing: 10) {
                PixelSparkline(values: a.candles.suffix(40).map(\.c))
                Text(MarketColor.signed(a.dayChange))
                    .font(.pxMono())
                    .foregroundStyle(MarketColor.of(a.dayChange))
                Spacer(minLength: 4)
                if a.dps > 0 { Text("배당 \(Fmt.percent(a.yield))") }
                Text(a.swingLabel).foregroundStyle(Palette.outline.opacity(0.7))
            }
            if held > 0 || a.wasCut == true || store.monthsToMaturity(a) != nil {
                HStack(spacing: 10) {
                    if held > 0 { PixelChip(text: String(localized: "보유 \(Fmt.units(held))주"), fill: Palette.yellow) }
                    if a.wasCut == true { PixelChip(text: String(localized: "📉 배당 줄었음")) }
                    if let m = store.monthsToMaturity(a) { PixelChip(text: String(localized: "만기 \(m)개월")) }
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Stock detail

struct PracticeStockView: View {
    let store: PracticeStore
    let assetID: String
    var pushed = false
    var onTraded: PracticeTradeCallback
    @Environment(\.dismiss) private var dismiss
    @State private var range = 63
    @State private var trade: TradeIntent?

    private struct TradeIntent: Identifiable {
        var buying: Bool
        var id: Bool { buying }
    }

    init(store: PracticeStore, assetID: String, pushed: Bool = false, onTraded: @escaping PracticeTradeCallback) {
        self.store = store
        self.assetID = assetID
        self.pushed = pushed
        self.onTraded = onTraded
    }

    var body: some View {
        if let a = store.asset(assetID) {
            let p = store.position(assetID)
            PixelScreen(title: a.name, leading: PixelBarButton(title: String(localized: "닫기")) { dismiss() }) {
                header(a)
                PixelSegmented(selection: $range, options: [(21, String(localized: "1달")), (63, String(localized: "3달")), (252, String(localized: "1년")), (0, String(localized: "전체"))])
                chart(a, p)
                legend(p)
                info(a)
                if p.shares > 0 || p.eggPool > 0 { mine(a, p) }
                PixelSection(title: String(localized: "\(a.kind.animalName)는요")) {
                    Text(a.kind.explainer)
                }
                HStack(spacing: 12) {
                    Button(a.kind.laysEggs && p.eggPool >= a.price ? String(localized: "🐣 들이기·부화") : String(localized: "➕ 들이기")) { trade = TradeIntent(buying: true) }
                        .buttonStyle(PixelButtonStyle())
                    Button("🧺 팔기") { trade = TradeIntent(buying: false) }
                        .buttonStyle(PixelButtonStyle(color: Palette.cream))
                        .disabled(p.shares <= 0)
                        .opacity(p.shares > 0 ? 1 : 0.5)
                }
            }
            .sheet(item: $trade) { t in
                PracticeTradeView(store: store, assetID: assetID, buying: t.buying) { hatched in
                    onTraded(assetID, t.buying, hatched)
                }
                .presentationDragIndicator(.visible)
            }
        }
    }

    private func header(_ a: PracticeAsset) -> some View {
        HStack(alignment: .center, spacing: 12) {
            SpriteIcon(sprite: a.kind.sprite, pixel: 4)
            VStack(alignment: .leading, spacing: 4) {
                Text(Fmt.krw(a.price)).font(.pxMono(26))
                Text("어제보다 \(MarketColor.signed(a.dayChange))")
                    .foregroundStyle(MarketColor.of(a.dayChange))
                HStack(spacing: 8) {
                    PixelChip(text: a.kind.assetLabel)
                    PixelChip(text: String(localized: "출렁임 \(a.swingLabel)"))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Palette.cream)
        .pixelBorder(3, shadow: 3)
    }

    @ViewBuilder
    private func chart(_ a: PracticeAsset, _ p: PracticePosition) -> some View {
        let refs: [(value: Double, color: Color)] = p.avgCost > 0 ? [(p.avgCost, Palette.outline.opacity(0.7))] : []
        if range == 0 {
            let values = a.monthly + [a.price]
            PixelLineChart(lines: [PixelChartLine(values: values, color: MarketColor.of((values.last ?? 0) - (values.first ?? 0)))],
                           reference: refs, height: 220)
        } else {
            PixelCandleChart(candles: Array(a.candles.suffix(range)), movingAverage: range >= 63 ? 20 : 5,
                             reference: refs, height: 220, pixel: range >= 252 ? 1 : 2)
        }
    }

    private func legend(_ p: PracticePosition) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: 4) { Rectangle().fill(MarketColor.up).frame(width: 10, height: 10); Text("오름") }
            HStack(spacing: 4) { Rectangle().fill(MarketColor.down).frame(width: 10, height: 10); Text("내림") }
            if range != 0 { HStack(spacing: 4) { Rectangle().fill(Palette.orange).frame(width: 14, height: 3); Text(range >= 63 ? String(localized: "20일 평균") : String(localized: "5일 평균")) } }
            if p.avgCost > 0 { Text("··· 평균 매수가") }
        }
        .foregroundStyle(Palette.outline.opacity(0.8))
    }

    private func info(_ a: PracticeAsset) -> some View {
        let year = a.candles.suffix(252)
        return PixelSection(title: String(localized: "정보")) {
            if a.dps > 0 {
                PixelRow(label: a.par == nil ? String(localized: "1주 연 배당(세전)") : String(localized: "1장 연 이자(세전)"), value: Fmt.krw(a.dps))
                PixelRow(label: String(localized: "배당률"), value: Fmt.percent(a.yield))
                PixelRow(label: String(localized: "지급"), value: String(localized: "\(a.payEveryMonths)개월마다"))
                if let d = store.daysToPayout(a) { PixelRow(label: String(localized: "다음 알까지"), value: String(localized: "\(d)거래일")) }
            } else {
                PixelRow(label: String(localized: "배당"), value: String(localized: "없음 (값만 자라요)"))
            }
            if let m = store.monthsToMaturity(a), let par = a.par {
                PixelRow(label: String(localized: "만기까지"), value: String(localized: "\(m)개월"))
                PixelRow(label: String(localized: "만기에 돌려받는 돈"), value: String(localized: "1장 \(Fmt.krw(par))"))
            }
            if let hi = year.map(\.h).max(), let lo = year.map(\.l).min() {
                PixelRow(label: String(localized: "최근 1년 최고"), value: Fmt.krw(hi), valueColor: MarketColor.up)
                PixelRow(label: String(localized: "최근 1년 최저"), value: Fmt.krw(lo), valueColor: MarketColor.down)
            }
            if a.wasCut == true { Text("📉 이번 폭풍 때 배당을 줄였어요.").foregroundStyle(MarketColor.down) }
        }
    }

    private func mine(_ a: PracticeAsset, _ p: PracticePosition) -> some View {
        let gain = p.shares * (a.price - p.avgCost)
        let rate = p.avgCost > 0 ? a.price / p.avgCost - 1 : 0
        return PixelSection(title: String(localized: "내 우리")) {
            PixelRow(label: String(localized: "보유"), value: String(localized: "\(Fmt.units(p.shares))주"))
            PixelRow(label: String(localized: "평균 매수가"), value: Fmt.krw(p.avgCost))
            PixelRow(label: String(localized: "평가액"), value: Fmt.krw(p.shares * a.price))
            PixelRow(label: String(localized: "평가 손익"), value: "\(Fmt.krw(gain)) (\(MarketColor.signed(rate)))", valueColor: MarketColor.of(gain))
            if a.kind.laysEggs { PixelRow(label: String(localized: "알 바구니"), value: Fmt.krw(p.eggPool)) }
        }
    }
}

// MARK: - Trade

struct PracticeTradeView: View {
    let store: PracticeStore
    let assetID: String
    let buying: Bool
    /// Called after a successful trade; `true` when eggs were used (a hatch).
    var onDone: (Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var shares: Double = 1
    @State private var useEggs = true
    @State private var didSetUp = false

    private var asset: PracticeAsset? { store.asset(assetID) }
    private var position: PracticePosition { store.position(assetID) }

    private var maxShares: Double {
        guard let a = asset, a.price > 0 else { return 0 }
        if !buying { return position.shares }
        let budget = store.state.cash + (useEggs ? position.eggPool : 0)
        return (budget / a.price).rounded(.down)
    }

    private var title: String {
        guard buying else { return String(localized: "팔기") }
        return useEggs && position.eggPool > 0 ? String(localized: "부화시키기") : String(localized: "들이기")
    }

    var body: some View {
        if let a = asset {
            PixelScreen(title: title,
                        leading: PixelBarButton(title: String(localized: "취소")) { dismiss() },
                        trailing: PixelBarButton(title: buying ? String(localized: "들이기") : String(localized: "팔기"),
                                                 enabled: shares > 0 && shares <= maxShares) { confirm() }) {
                HStack(spacing: 12) {
                    SpriteIcon(sprite: a.kind.sprite, pixel: 3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(a.name).font(.pxHeadline)
                        Text("1주 \(Fmt.krw(a.price)) · \(MarketColor.signed(a.dayChange))")
                            .foregroundStyle(MarketColor.of(a.dayChange))
                    }
                    Spacer(minLength: 0)
                }

                PixelSection(title: buying ? String(localized: "몇 주 들일까요?") : String(localized: "몇 주 팔까요?")) {
                    PixelStepper(label: String(localized: "수량"), value: $shares, range: 0...max(0, maxShares)) { String(localized: "\(Fmt.units($0))주") }
                    HStack(spacing: 8) {
                        ForEach([0.1, 0.25, 0.5, 1.0], id: \.self) { f in
                            Button(f == 1 ? String(localized: "최대") : "\(Int(f * 100))%") {
                                shares = max(buying ? 1 : 0, (maxShares * f).rounded(.down))
                            }
                            .buttonStyle(PixelButtonStyle(color: Palette.cream))
                        }
                    }
                    PixelDivider()
                    PixelRow(label: buying ? String(localized: "필요한 돈") : String(localized: "받는 돈"), value: Fmt.krw(shares * a.price))
                }

                if buying {
                    if a.kind.laysEggs && position.eggPool > 0 {
                        PixelSection(title: String(localized: "부화(재투자)"), footer: String(localized: "알(받은 배당)로 같은 동물을 다시 사는 게 부화예요. 무리가 커지면 다음 알도 많아져요.")) {
                            Toggle("이 우리의 알 먼저 쓰기", isOn: $useEggs).toggleStyle(PixelToggleStyle())
                            PixelRow(label: String(localized: "알 바구니"), value: Fmt.krw(position.eggPool))
                        }
                    }
                    PixelSection {
                        let fromEggs = useEggs ? min(shares * a.price, position.eggPool) : 0
                        PixelRow(label: String(localized: "우물(현금)"), value: Fmt.krw(store.state.cash))
                        PixelRow(label: String(localized: "거래 뒤 우물"), value: Fmt.krw(store.state.cash - (shares * a.price - fromEggs)))
                    }
                } else {
                    let gain = shares * (a.price - position.avgCost)
                    PixelSection(footer: store.isStorm
                                 ? String(localized: "지금은 폭풍이에요. 폭풍 때 팔면 떨어진 값이 손실로 굳어요. 성적표에 ‘폭풍 때 판 횟수’로 남아요.")
                                 : String(localized: "판 돈은 우물(현금)로 들어가요.")) {
                        PixelRow(label: String(localized: "평균 매수가"), value: Fmt.krw(position.avgCost))
                        PixelRow(label: gain >= 0 ? String(localized: "이익") : String(localized: "손실"), value: Fmt.krw(abs(gain)), valueColor: MarketColor.of(gain))
                    }
                }
            }
            .onAppear {
                guard !didSetUp else { return }
                didSetUp = true
                if buying {
                    useEggs = a.kind.laysEggs && position.eggPool > 0
                    let hatchable = (position.eggPool / a.price).rounded(.down)
                    shares = max(1, min(maxShares, useEggs && hatchable >= 1 ? hatchable : 1))
                } else {
                    shares = position.shares
                }
            }
        }
    }

    private func confirm() {
        if buying {
            let hatched = useEggs && position.eggPool > 0
            if store.buy(assetID, shares: shares, useEggs: useEggs) {
                dismiss()
                onDone(hatched)
            }
        } else {
            store.sell(assetID, shares: shares)
            dismiss()
            onDone(false)
        }
    }
}

// MARK: - Report

struct PracticeReportView: View {
    let store: PracticeStore
    /// Set when the sheet opened automatically at the end of a year.
    let yearEnd: Int?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let s = store.state
        PixelScreen(title: String(localized: "성적표"), trailing: PixelBarButton(title: String(localized: "닫기")) { dismiss() }) {
            if let y = yearEnd, let r = s.reports.first(where: { $0.year == y }) {
                PixelSection(title: String(localized: "🎉 \(y)년차 성적표"), fill: Color(hex: 0xFFF1B8)) { reportRows(r) }
            }

            PixelSection(title: String(localized: "\(s.season)시즌 지금")) {
                PixelRow(label: String(localized: "흐른 시간"), value: String(localized: "\(s.month / 12)년 \(s.month % 12)개월"))
                PixelRow(label: String(localized: "넣은 돈 (시드 + 남긴 품삯)"), value: Fmt.krw(s.principal))
                PixelRow(label: String(localized: "총 가치"), value: Fmt.krw(store.totalValue))
                PixelRow(label: String(localized: "수익"), value: "\(Fmt.krw(store.profit)) (\(MarketColor.signed(store.profitRate)))",
                         valueColor: MarketColor.of(store.profit))
                PixelRow(label: String(localized: "지금까지 받은 알"), value: Fmt.krw(s.totalDividends))
                PixelRow(label: String(localized: "폭풍 때 판 횟수"), value: String(localized: "\(s.totalStormSells)번"))
            }

            if s.valueHistory.count > 1 {
                PixelSection(title: String(localized: "목장 가치 (달마다)")) {
                    PixelLineChart(lines: [
                        PixelChartLine(values: s.valueHistory, color: Palette.leafDark),
                        PixelChartLine(values: s.principalHistory, color: Palette.outline.opacity(0.6), dashed: true),
                    ], height: 180)
                    HStack(spacing: 14) {
                        HStack(spacing: 4) { Rectangle().fill(Palette.leafDark).frame(width: 14, height: 3); Text("총 가치") }
                        HStack(spacing: 4) { Rectangle().fill(Palette.outline.opacity(0.6)).frame(width: 14, height: 3); Text("넣은 돈") }
                    }
                    .foregroundStyle(Palette.outline.opacity(0.8))
                }
            }

            ForEach(s.reports.reversed().filter { $0.year != yearEnd }) { r in
                PixelSection(title: String(localized: "\(r.year)년차")) { reportRows(r) }
            }

            PastSeasons(seasons: s.seasons)

            if !s.news.isEmpty {
                PixelSection(title: String(localized: "목장 일지")) {
                    ForEach(s.news.prefix(20)) { Text($0.text) }
                }
            }
        }
    }

    @ViewBuilder
    private func reportRows(_ r: PracticeYearReport) -> some View {
        PixelRow(label: String(localized: "한 해 변화 (적립 제외)"), value: MarketColor.signed(r.change), valueColor: MarketColor.of(r.change))
        PixelRow(label: String(localized: "받은 알 (세후 배당)"), value: Fmt.krw(r.dividends))
        if let income = r.income, let spending = r.spending {
            PixelRow(label: String(localized: "번 돈 (품삯)"), value: Fmt.krw(income))
            PixelRow(label: String(localized: "쓴 돈 (운영비 + 생활비)"), value: Fmt.krw(spending))
            PixelRow(label: String(localized: "남겨서 우물에 넣은 돈"), value: Fmt.krw(r.deposits))
            if let cover = r.eggCover {
                PixelRow(label: String(localized: "알이 지출을 덮은 정도"), value: Fmt.percent(cover))
            }
        } else {
            PixelRow(label: String(localized: "적립한 돈"), value: Fmt.krw(r.deposits))
        }
        PixelRow(label: String(localized: "부화 (재투자)"), value: String(localized: "\(r.hatches)번"))
        PixelRow(label: String(localized: "폭풍이 온 달"), value: String(localized: "\(r.stormMonths)개월"))
        PixelRow(label: String(localized: "폭풍 때 판 횟수"), value: String(localized: "\(r.stormSells)번"))
        PixelDivider()
        Text(lesson(r)).foregroundStyle(Palette.outline.opacity(0.8))
    }

    private func lesson(_ r: PracticeYearReport) -> String {
        if let cover = r.eggCover, cover >= 1 {
            return String(localized: "알만으로 한 해 지출을 모두 덮었어요. 일하지 않아도 목장이 굴러가는 상태, 이게 이 게임의 목표예요.")
        }
        if r.stormSells > 0 {
            return String(localized: "폭풍 때 팔면 떨어진 값이 손실로 굳고, 폭풍 뒤 회복도 놓치기 쉬워요. 다음 폭풍엔 버텨 보는 것도 방법이에요.")
        }
        if r.stormMonths > 0 {
            return String(localized: "폭풍을 버텼어요. 동물은 줄지 않았고, 알은 계속 나왔어요.")
        }
        if r.dividends > 0 && r.hatches == 0 {
            return String(localized: "알을 받기만 하고 부화시키지 않았어요. 부화(재투자)하면 다음 해 알이 더 많아져요.")
        }
        if r.hatches > 0 {
            return String(localized: "알을 부화시켜 무리를 키웠어요. 이게 복리예요.")
        }
        return String(localized: "아직 알을 낳는 동물이 없어요. 오리(배당)나 닭(채권)을 들여 보세요.")
    }
}

// MARK: - Help

struct PracticeHelpView: View {
    let store: PracticeStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppKeys.musicOn) private var musicOn = true
    @AppStorage(AppKeys.effectsOn) private var effectsOn = true
    @State private var confirmEnd = false
    @State private var showsSupport = false
    @State private var fixedCost = 0.0
    @State private var livingCost = 0.0
    @State private var budgetLoaded = false

    private func saveBudget() {
        guard budgetLoaded, store.state.setupDone,
              fixedCost != (store.state.fixedCost ?? 0) || livingCost != (store.state.livingCost ?? 0) else { return }
        store.setBudget(fixedCost: fixedCost, livingCost: livingCost)
    }

    var body: some View {
        PixelScreen(title: String(localized: "규칙과 설정"), trailing: PixelBarButton(title: String(localized: "닫기")) { dismiss() }) {
            PixelSection(title: String(localized: "배당목장은")) {
                Text("콩이라는 돈과 이 세계의 종목으로 하는 투자 게임이에요. 실제 돈과 실제 종목은 하나도 없고, 투자를 권하지도 않아요. 목장 기록은 개발자에게 보내지 않아요.")
                Text("시간은 저절로 흐르지 않아요. 날짜 옆 ▶︎ 흐르기를 누르면 하루씩 지나가고, ⏸ 멈춤을 누르면 멈춰요. +1주와 +1달은 그만큼 한 번에 건너뛰어요. 한 달은 거래일 21일이에요.")
            }
            PixelSection(title: String(localized: "살림 (매달)"),
                         footer: String(localized: "달마다 품삯이 들어오고 운영비와 생활비가 나가요. 남으면 우물에 쌓이고, 모자라면 우물에서 빠져요. 우물이 마르면 알부터 쓰고, 그래도 모자라면 가장 큰 자산을 그날 시세로 급하게 팔아요. 알이 지출을 다 덮는 날이 목표예요.")) {
                PixelRow(label: String(localized: "품삯 (고정 수입)"), value: Fmt.krw(store.state.income ?? store.state.monthlyDeposit))
                PixelNumberField(label: String(localized: "목장 운영비 (고정 지출)"), value: $fixedCost, suffix: String(localized: "콩"), integer: true)
                PixelNumberField(label: String(localized: "생활비 (지출)"), value: $livingCost, suffix: String(localized: "콩"), integer: true)
                PixelRow(label: String(localized: "매달 남는 돈"), value: Fmt.krw(store.monthlyNet),
                         valueColor: store.monthlyNet >= 0 ? Palette.outline : MarketColor.down)
            }
            .onAppear {
                fixedCost = store.state.fixedCost ?? 0
                livingCost = store.state.livingCost ?? 0
                budgetLoaded = true
            }
            .onChange(of: fixedCost) { _, _ in saveBudget() }
            .onChange(of: livingCost) { _, _ in saveBudget() }
            PixelSection(title: String(localized: "돈")) {
                Text("이 세계의 돈은 콩이에요. 바다 건너 돈은 솔이고, 1솔이 몇 콩인지(환율)는 시세처럼 매일 움직여요. 지금은 1솔 = \(Fmt.krw(store.solRate)).")
            }
            PixelSection(title: String(localized: "시세와 사건")) {
                Text("종목은 모두 지어낸 것이고, 시세는 매일 난수로 만들어져요. 종목마다 평균 성장과 출렁임 크기가 달라요.")
                Text("가끔 실제로 있었던 일이 일어나요. 1997년 외환위기, 2008년 금융위기, 2020년 팬데믹 같은 하락도, 인터넷 붐 같은 상승도 있어요. 언제 무엇이 올지는 알 수 없지만, 누가 얼마나 떨어지고 회복에 얼마나 걸리는지는 그때를 닮았어요.")
                Text("사건이 시작되면 시간이 멈추고 실제로 어떤 일이었는지 알려 줘요. 진행 중에는 날짜 아래 📚 표시를 누르면 다시 볼 수 있어요.")
            }
            PixelSection(title: String(localized: "동물과 자산")) {
                Text("🦆 오리(배당주)는 정해진 달마다 알(세후 배당)을 낳아요. 폭풍 때 배당을 줄일 수 있어요.")
                Text("🐔 닭(채권)은 정해진 이자를 낳고, 만기가 되면 원금이 우물로 돌아와요. 값이 잘 흔들리지 않아요.")
                Text("🌳 나무(성장주)는 알이 없고 값만 크게 오르내려요.")
                Text("🍯 벌통(금)은 알이 없지만 꿀처럼 썩지 않아요. 폭풍 때 버티거나 오히려 올라요.")
                Text("🧺 건초 더미(솔, 외국 돈)는 평소엔 잔잔하다가 위기가 오면 값이 뛰어요.")
                Text("🌾 밀밭(원자재)은 풍년과 흉년처럼 출렁이고, 물가가 뛸 때 올라요.")
                Text("🍄 버섯(암호화폐)은 하룻밤 새 솟았다가 사라져요. 가장 크게 출렁여요.")
                Text("🪣 우물은 현금이에요. 품삯에서 남은 돈도, 판 돈도, 걷은 알도 여기로 와요.")
            }
            PixelSection(title: String(localized: "시세판 읽기")) {
                Text("빨강은 오름, 파랑은 내림이에요. 캔들 하나가 하루예요. 주황 선은 최근 평균 가격, 점선은 내 평균 매수가예요.")
                Text("🐣 알로 같은 종목을 다시 사면 부화(재투자)예요. 무리가 커질수록 알이 더 많이 나와요.")
                Text("🌩️ 가끔 폭풍(하락장)이 와요. 버틸지 팔지는 직접 정해요. 해마다 성적표가 나와요.")
            }
            PixelSection(title: String(localized: "꿈 (목표)")) {
                Text("🎯 꿈마다 필요한 자산이 있어요. 목장 가치(우물 + 자산 + 알)가 거기에 닿으면 도달이고, 시즌 시작부터 걸린 시간이 기록으로 남아요. 더 짧은 시간에 닿는 게 목표예요.")
                Text("도달한 꿈은 집에서 우물의 돈으로 이룰 수 있어요. 쓴 돈은 목장에서 나가요. 못 이룬 꿈의 값은 해마다 물가만큼 올라요.")
            }
            PixelSection(title: String(localized: "소리"), footer: String(localized: "무음 모드에서는 소리가 나지 않고, 다른 앱에서 듣던 음악과 함께 들려요.")) {
                Toggle("배경 음악", isOn: $musicOn).toggleStyle(PixelToggleStyle())
                Toggle("효과음", isOn: $effectsOn).toggleStyle(PixelToggleStyle())
            }
            .onChange(of: musicOn) { _, _ in FarmAudio.shared.updateMusic() }
            .onChange(of: effectsOn) { _, on in if on { FarmAudio.shared.play(.egg) } }
            PixelSection(title: String(localized: "개발자에게")) {
                Button("의견과 지원") { showsSupport = true }
                    .buttonStyle(PixelButtonStyle())
            }
            .sheet(isPresented: $showsSupport) { SupportView() }
            PixelSection(title: String(localized: "시즌"), footer: String(localized: "끝낸 시즌은 기록으로 남고, 새 시드와 적립금으로 다시 시작해요.")) {
                PixelRow(label: String(localized: "지금 시즌"), value: String(localized: "\(store.state.season)시즌"))
                Button("🏁 이번 시즌 끝내기") { confirmEnd = true }
                    .buttonStyle(PixelButtonStyle(color: Palette.pink))
            }
        }
        .pixelConfirm(isPresented: $confirmEnd, title: String(localized: "이번 시즌을 끝낼까요?"),
                      message: String(localized: "지금 성적이 지난 시즌 기록으로 남고, 시드를 다시 골라 새 시즌을 시작해요."),
                      confirmTitle: String(localized: "끝내기")) {
            store.endSeason()
            dismiss()
        }
    }
}

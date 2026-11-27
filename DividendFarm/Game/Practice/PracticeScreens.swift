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
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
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

// MARK: - Setup

struct PracticeSetupView: View {
    let store: PracticeStore
    let realFarmValue: Double
    var onStart: () -> Void

    private enum Seed: Hashable { case small, mid, big, mine, custom }
    @State private var seed: Seed = .mid
    @State private var customSeed: Double = 20_000_000
    @State private var deposit: Double = 500_000
    @State private var customDeposit: Double = 700_000
    private let customDepositTag = -1.0

    private var seedAmount: Double {
        switch seed {
        case .small: return 3_000_000
        case .mid: return 10_000_000
        case .big: return 50_000_000
        case .mine: return max(1_000_000, realFarmValue.rounded())
        case .custom: return max(100_000, customSeed)
        }
    }

    private var depositAmount: Double { deposit == customDepositTag ? max(0, customDeposit) : deposit }

    var body: some View {
        PixelScreen(title: "연습 목장 시작",
                    trailing: PixelBarButton(title: "시작") { start() }) {
            PixelSection(title: "연습 목장은") {
                Text("가상의 돈과 지어낸 종목으로 하는 투자 연습 게임이에요. 시세판에서 사고팔고, 시간을 빨리 흘려 몇 년을 몇 분 만에 겪어 봐요.")
                Text("실제 돈과 실제 종목은 하나도 없어요. 내 목장(실제 기록)과도 완전히 따로예요.")
                    .foregroundStyle(Palette.outline.opacity(0.7))
            }

            PixelSection(title: "처음 시드", footer: "내 목장과 같게를 고르면, 지금 기록된 내 자산 규모로 연습할 수 있어요.") {
                var options: [(Seed, String)] = [(.small, "300만 원"), (.mid, "1,000만 원"), (.big, "5,000만 원")]
                if realFarmValue > 0 { options.append((.mine, "내 목장과 같게")) }
                options.append((.custom, "직접 입력"))
                return Group {
                    PixelChoiceGrid(selection: $seed, options: options)
                    if seed == .custom {
                        PixelNumberField(label: "시드", value: $customSeed, suffix: "원", integer: true)
                    }
                    PixelRow(label: "시작 금액", value: Fmt.krw(seedAmount))
                }
            }

            PixelSection(title: "월급날 적립금", footer: "매달 말 이 돈이 우물(현금)에 들어와요. 대부분은 목돈보다 매달 모아서 투자하니까, 적립식 투자를 연습하기 좋아요.") {
                PixelChoiceGrid(selection: $deposit, options: [
                    (0, "안 함"), (300_000, "30만 원"), (500_000, "50만 원"),
                    (1_000_000, "100만 원"), (customDepositTag, "직접 입력"),
                ])
                if deposit == customDepositTag {
                    PixelNumberField(label: "매달", value: $customDeposit, suffix: "원", integer: true)
                }
            }

            if !store.state.seasons.isEmpty {
                PixelSection(title: "지난 시즌") {
                    ForEach(store.state.seasons.reversed()) { s in
                        PixelRow(label: "\(s.number)시즌 · \(s.months / 12)년 \(s.months % 12)개월",
                                 value: MarketColor.signed(s.gain), valueColor: MarketColor.of(s.gain))
                    }
                }
            }

            Button("🌱 이 조건으로 시작하기") { start() }
                .buttonStyle(PixelButtonStyle())
        }
    }

    private func start() {
        store.start(seed: seedAmount, deposit: depositAmount)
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
        PixelScreen(title: "시장 시세판", leading: PixelBarButton(title: "닫기") { dismiss() }) {
            PixelSection {
                PixelRow(label: "오늘", value: store.state.dateLabel)
                PixelRow(label: "우물(현금)", value: Fmt.krw(store.state.cash))
                if store.isStorm {
                    Text("🌩️ 폭풍이 지나가는 중이에요. 시장 전체가 출렁여요.")
                        .foregroundStyle(MarketColor.down)
                }
            }

            if !store.state.news.isEmpty {
                PixelSection(title: "소식") {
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

            Text("모두 지어낸 종목이에요. 실제 회사나 상품과 관계없어요.")
                .foregroundStyle(Palette.outline.opacity(0.7))
        }
    }

    private func quoteRow(_ a: PracticeAsset) -> some View {
        let held = store.position(a.id).shares
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                SpriteIcon(sprite: a.kind.sprite, pixel: 2)
                Text(a.name).font(.px(17, bold: true))
                Spacer(minLength: 6)
                Text(Fmt.krw(a.price)).font(.pxMono())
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
                    if held > 0 { PixelChip(text: "보유 \(Fmt.units(held))주", fill: Palette.yellow) }
                    if a.wasCut == true { PixelChip(text: "📉 배당 줄었음") }
                    if let m = store.monthsToMaturity(a) { PixelChip(text: "만기 \(m)개월") }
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
            PixelScreen(title: a.name, leading: PixelBarButton(title: "닫기") { dismiss() }) {
                header(a)
                PixelSegmented(selection: $range, options: [(21, "1달"), (63, "3달"), (252, "1년"), (0, "전체")])
                chart(a, p)
                legend(p)
                info(a)
                if p.shares > 0 || p.eggPool > 0 { mine(a, p) }
                PixelSection(title: "\(a.kind.animalName)는요") {
                    Text(a.kind.explainer)
                }
                HStack(spacing: 12) {
                    Button(a.kind.laysEggs && p.eggPool >= a.price ? "🐣 들이기·부화" : "➕ 들이기") { trade = TradeIntent(buying: true) }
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
                    PixelChip(text: "출렁임 \(a.swingLabel)")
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
            if range != 0 { HStack(spacing: 4) { Rectangle().fill(Palette.orange).frame(width: 14, height: 3); Text(range >= 63 ? "20일 평균" : "5일 평균") } }
            if p.avgCost > 0 { Text("··· 평균 매수가") }
        }
        .foregroundStyle(Palette.outline.opacity(0.8))
    }

    private func info(_ a: PracticeAsset) -> some View {
        let year = a.candles.suffix(252)
        return PixelSection(title: "정보") {
            if a.dps > 0 {
                PixelRow(label: a.par == nil ? "1주 연 배당(세전)" : "1장 연 이자(세전)", value: Fmt.krw(a.dps))
                PixelRow(label: "배당률", value: Fmt.percent(a.yield))
                PixelRow(label: "지급", value: "\(a.payEveryMonths)개월마다")
                if let d = store.daysToPayout(a) { PixelRow(label: "다음 알까지", value: "\(d)거래일") }
            } else {
                PixelRow(label: "배당", value: "없음 (값만 자라요)")
            }
            if let m = store.monthsToMaturity(a), let par = a.par {
                PixelRow(label: "만기까지", value: "\(m)개월")
                PixelRow(label: "만기에 돌려받는 돈", value: "1장 \(Fmt.krw(par))")
            }
            if let hi = year.map(\.h).max(), let lo = year.map(\.l).min() {
                PixelRow(label: "최근 1년 최고", value: Fmt.krw(hi), valueColor: MarketColor.up)
                PixelRow(label: "최근 1년 최저", value: Fmt.krw(lo), valueColor: MarketColor.down)
            }
            if a.wasCut == true { Text("📉 이번 폭풍 때 배당을 줄였어요.").foregroundStyle(MarketColor.down) }
        }
    }

    private func mine(_ a: PracticeAsset, _ p: PracticePosition) -> some View {
        let gain = p.shares * (a.price - p.avgCost)
        let rate = p.avgCost > 0 ? a.price / p.avgCost - 1 : 0
        return PixelSection(title: "내 우리") {
            PixelRow(label: "보유", value: "\(Fmt.units(p.shares))주")
            PixelRow(label: "평균 매수가", value: Fmt.krw(p.avgCost))
            PixelRow(label: "평가액", value: Fmt.krw(p.shares * a.price))
            PixelRow(label: "평가 손익", value: "\(Fmt.krw(gain)) (\(MarketColor.signed(rate)))", valueColor: MarketColor.of(gain))
            if a.kind.laysEggs { PixelRow(label: "알 바구니", value: Fmt.krw(p.eggPool)) }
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
        guard buying else { return "팔기" }
        return useEggs && position.eggPool > 0 ? "부화시키기" : "들이기"
    }

    var body: some View {
        if let a = asset {
            PixelScreen(title: title,
                        leading: PixelBarButton(title: "취소") { dismiss() },
                        trailing: PixelBarButton(title: buying ? "들이기" : "팔기",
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

                PixelSection(title: buying ? "몇 주 들일까요?" : "몇 주 팔까요?") {
                    PixelStepper(label: "수량", value: $shares, range: 0...max(0, maxShares)) { "\(Fmt.units($0))주" }
                    HStack(spacing: 8) {
                        ForEach([0.1, 0.25, 0.5, 1.0], id: \.self) { f in
                            Button(f == 1 ? "최대" : "\(Int(f * 100))%") {
                                shares = max(buying ? 1 : 0, (maxShares * f).rounded(.down))
                            }
                            .buttonStyle(PixelButtonStyle(color: Palette.cream))
                        }
                    }
                    PixelDivider()
                    PixelRow(label: buying ? "필요한 돈" : "받는 돈", value: Fmt.krw(shares * a.price))
                }

                if buying {
                    if a.kind.laysEggs && position.eggPool > 0 {
                        PixelSection(title: "부화(재투자)", footer: "알(받은 배당)로 같은 동물을 다시 사는 게 부화예요. 무리가 커지면 다음 알도 많아져요.") {
                            Toggle("이 우리의 알 먼저 쓰기", isOn: $useEggs).toggleStyle(PixelToggleStyle())
                            PixelRow(label: "알 바구니", value: Fmt.krw(position.eggPool))
                        }
                    }
                    PixelSection {
                        let fromEggs = useEggs ? min(shares * a.price, position.eggPool) : 0
                        PixelRow(label: "우물(현금)", value: Fmt.krw(store.state.cash))
                        PixelRow(label: "거래 뒤 우물", value: Fmt.krw(store.state.cash - (shares * a.price - fromEggs)))
                    }
                } else {
                    let gain = shares * (a.price - position.avgCost)
                    PixelSection(footer: store.isStorm
                                 ? "지금은 폭풍이에요. 폭풍 때 팔면 떨어진 값이 손실로 굳어요. 성적표에 ‘폭풍 때 판 횟수’로 남아요."
                                 : "판 돈은 우물(현금)로 들어가요.") {
                        PixelRow(label: "평균 매수가", value: Fmt.krw(position.avgCost))
                        PixelRow(label: gain >= 0 ? "이익" : "손실", value: Fmt.krw(abs(gain)), valueColor: MarketColor.of(gain))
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
        PixelScreen(title: "성적표", trailing: PixelBarButton(title: "닫기") { dismiss() }) {
            if let y = yearEnd, let r = s.reports.first(where: { $0.year == y }) {
                PixelSection(title: "🎉 \(y)년차 성적표", fill: Color(hex: 0xFFF1B8)) { reportRows(r) }
            }

            PixelSection(title: "\(s.season)시즌 지금") {
                PixelRow(label: "흐른 시간", value: "\(s.month / 12)년 \(s.month % 12)개월")
                PixelRow(label: "넣은 돈 (시드+적립)", value: Fmt.krw(s.principal))
                PixelRow(label: "총 가치", value: Fmt.krw(store.totalValue))
                PixelRow(label: "수익", value: "\(Fmt.krw(store.profit)) (\(MarketColor.signed(store.profitRate)))",
                         valueColor: MarketColor.of(store.profit))
                PixelRow(label: "지금까지 받은 알", value: Fmt.krw(s.totalDividends))
                PixelRow(label: "폭풍 때 판 횟수", value: "\(s.totalStormSells)번")
            }

            if s.valueHistory.count > 1 {
                PixelSection(title: "목장 가치 (달마다)") {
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
                PixelSection(title: "\(r.year)년차") { reportRows(r) }
            }

            if !s.seasons.isEmpty {
                PixelSection(title: "지난 시즌") {
                    ForEach(s.seasons.reversed()) { season in
                        PixelRow(label: "\(season.number)시즌 · \(season.months / 12)년 \(season.months % 12)개월",
                                 value: MarketColor.signed(season.gain), valueColor: MarketColor.of(season.gain))
                    }
                }
            }

            if !s.news.isEmpty {
                PixelSection(title: "목장 일지") {
                    ForEach(s.news.prefix(20)) { Text($0.text) }
                }
            }
        }
    }

    @ViewBuilder
    private func reportRows(_ r: PracticeYearReport) -> some View {
        PixelRow(label: "한 해 변화 (적립 제외)", value: MarketColor.signed(r.change), valueColor: MarketColor.of(r.change))
        PixelRow(label: "받은 알 (세후 배당)", value: Fmt.krw(r.dividends))
        PixelRow(label: "적립한 돈", value: Fmt.krw(r.deposits))
        PixelRow(label: "부화 (재투자)", value: "\(r.hatches)번")
        PixelRow(label: "폭풍이 온 달", value: "\(r.stormMonths)개월")
        PixelRow(label: "폭풍 때 판 횟수", value: "\(r.stormSells)번")
        PixelDivider()
        Text(lesson(r)).foregroundStyle(Palette.outline.opacity(0.8))
    }

    private func lesson(_ r: PracticeYearReport) -> String {
        if r.stormSells > 0 {
            return "폭풍 때 팔면 떨어진 값이 손실로 굳고, 폭풍 뒤 회복도 놓치기 쉬워요. 다음 폭풍엔 버텨 보는 것도 방법이에요."
        }
        if r.stormMonths > 0 {
            return "폭풍을 버텼어요. 동물은 줄지 않았고, 알은 계속 나왔어요."
        }
        if r.dividends > 0 && r.hatches == 0 {
            return "알을 받기만 하고 부화시키지 않았어요. 부화(재투자)하면 다음 해 알이 더 많아져요."
        }
        if r.hatches > 0 {
            return "알을 부화시켜 무리를 키웠어요. 이게 복리예요."
        }
        return "아직 알을 낳는 동물이 없어요. 오리(배당)나 닭(채권)을 들여 보세요."
    }
}

// MARK: - Help

struct PracticeHelpView: View {
    let store: PracticeStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmEnd = false

    var body: some View {
        PixelScreen(title: "연습 규칙", trailing: PixelBarButton(title: "닫기") { dismiss() }) {
            PixelSection(title: "연습 목장은") {
                Text("가상의 돈과 지어낸 종목으로 하는 투자 연습 게임이에요. 내 목장(실제 기록)과 돈도 기록도 완전히 따로예요.")
                Text("▶︎는 하루씩 자동으로, 1주와 1달 버튼은 그만큼 한 번에 넘겨요. 한 달은 거래일 21일이에요.")
            }
            PixelSection(title: "동물과 자산") {
                Text("🦆 오리(배당주)는 정해진 달마다 알(세후 배당)을 낳아요. 폭풍 때 배당을 줄일 수 있어요.")
                Text("🐔 닭(채권)은 정해진 이자를 낳고, 만기가 되면 원금이 우물로 돌아와요. 값이 잘 흔들리지 않아요.")
                Text("🌳 나무(성장주)는 알이 없고 값만 크게 오르내려요.")
                Text("🪣 우물은 현금이에요. 월급날 적립금도, 판 돈도, 걷은 알도 여기로 와요.")
            }
            PixelSection(title: "시세판 읽기") {
                Text("빨강은 오름, 파랑은 내림이에요. 캔들 하나가 하루예요. 주황 선은 최근 평균 가격, 점선은 내 평균 매수가예요.")
                Text("🐣 알로 같은 종목을 다시 사면 부화(재투자)예요. 무리가 커질수록 알이 더 많이 나와요.")
                Text("🌩️ 가끔 폭풍(하락장)이 와요. 버틸지 팔지는 직접 정해요. 해마다 성적표가 나와요.")
            }
            PixelSection(title: "시즌", footer: "끝낸 시즌은 기록으로 남고, 새 시드와 적립금으로 다시 시작해요. 내 목장은 그대로예요.") {
                PixelRow(label: "지금 시즌", value: "\(store.state.season)시즌")
                Button("🏁 이번 시즌 끝내기") { confirmEnd = true }
                    .buttonStyle(PixelButtonStyle(color: Palette.pink))
            }
        }
        .pixelConfirm(isPresented: $confirmEnd, title: "이번 시즌을 끝낼까요?",
                      message: "지금 성적이 지난 시즌 기록으로 남고, 시드를 다시 골라 새 시즌을 시작해요.",
                      confirmTitle: "끝내기") {
            store.endSeason()
            dismiss()
        }
    }
}

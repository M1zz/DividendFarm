import SwiftUI
import SwiftData
import SpriteKit
import Combine

/// Switches between the real farm (mirror of the user's account) and the practice farm (virtual game).
struct IslandSwitch: View {
    @AppStorage(AppKeys.island) private var island = Island.real.rawValue
    @AppStorage(AppKeys.farmName) private var farmName = AppKeys.defaultFarmName

    var body: some View {
        HStack(spacing: 0) {
            segment(.real, "🏡", farmName)
            Rectangle().fill(Palette.outline).frame(width: 2)
            segment(.practice, "🏝️", "연습 목장")
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(Palette.cream)
        .pixelBorder(3, shadow: 3)
    }

    /// Only the island you are on spells out its name; the other one is just its icon.
    private func segment(_ value: Island, _ icon: String, _ name: String) -> some View {
        let on = island == value.rawValue
        return Button {
            guard !on else { return }
            island = value.rawValue
            FarmAudio.shared.play(.coin)
        } label: {
            Text(on ? "\(icon) \(name)" : icon)
                .font(.px(17, bold: on))
                .foregroundStyle(on ? Palette.cream : Palette.outline)
                .fixedSize()
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(on ? Palette.wood : Color.clear)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

enum Island: String { case real, practice }

/// The practice farm: virtual money, made-up market, one trading day per step.
struct PracticeGameView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Query private var holdings: [Holding]
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate
    @State private var store = PracticeStore.shared
    @State private var scene: FarmScene = {
        let s = FarmScene.make()
        s.titles = [.house: "집 · 연습 규칙", .barn: "시장 · 시세판", .board: "성적표", .lot: "빈 밭 · 시장에서 들이기"]
        return s
    }()
    @State private var target: FarmTarget?
    @State private var sheet: PracticeSheet?
    @State private var actionTick = 0
    @State private var autoPlay = false
    @AppStorage(AppKeys.didRunClock) private var didRunClock = false
    @State private var banner: [String] = []
    @State private var bannerID = 0
    @State private var pendingCelebration: String?
    @State private var pendingFarewell: String?

    private let ticker = Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()

    private var realFarmValue: Double {
        holdings.reduce(0) { $0 + $1.marketValue * $1.fx(usdkrw) }
    }

    var body: some View {
        ZStack {
            FarmStage(scene: scene)

            VStack(spacing: 10) {
                topBar
                timeBar
                if !didRunClock && store.state.setupDone { clockHint }
                if store.state.setupDone, let goal = store.pinnedGoal { goalChip(goal) }
                if !banner.isEmpty { bannerView } else if let event = store.activeEvent, !event.story.isEmpty { eventChip(event) }
                Spacer()
                WalkHint()
                controls
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .onAppear {
            scene.onTargetChange = { target = $0 }
            scene.onAction = { actionTick += 1 }
            #if DEBUG
            // Screenshot helpers: `-practiceDemo` starts a fresh season with a few buys and 14 months played,
            // `-practiceSheet <market|stock|report|setup|trade|help>` opens that screen.
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-practiceDemo") {
                store.start(seed: 10_000_000, income: 3_500_000, fixedCost: 1_200_000, livingCost: 1_500_000, goal: "trip")
                store.buy("quack", shares: 150, useEggs: false)
                store.buy("reit", shares: 300, useEggs: false)
                store.buy("gov", shares: 10, useEggs: false)
                store.buy("tech", shares: 30, useEggs: false)
                store.buy("gold", shares: 5, useEggs: false)
                store.buy("usd", shares: 300, useEggs: false)
                store.buy("grain", shares: 30, useEggs: false)
                store.buy("coin", shares: 15, useEggs: false)
                _ = store.advance(days: 21 * 14)
            }
            if let i = args.firstIndex(of: "-practiceSheet"), i + 1 < args.count {
                switch args[i + 1] {
                case "market": sheet = .market
                case "stock": sheet = .stock("quack")
                case "report": sheet = .report(yearEnd: nil)
                case "setup": sheet = .setup
                case "trade": sheet = .trade(id: "quack", buying: true)
                case "help": sheet = .help
                case "goals": sheet = .goals
                default: break
                }
            }
            #endif
            pushToScene()
            if !store.state.setupDone && sheet == nil { sheet = .setup }
        }
        .onChange(of: actionTick) { _, _ in performPrimary() }
        .onChange(of: sheet?.id) { _, id in
            scene.inputEnabled = id == nil
            scene.moveInput = .zero
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                autoPlay = false
                store.save()
            }
        }
        .onReceive(ticker) { _ in
            if autoPlay && sheet == nil { step(days: 1) }
        }
        .sheet(item: $sheet, onDismiss: afterSheet) { sheetView($0) }
    }

    // MARK: Scene

    private func pushToScene() {
        scene.storm = store.isStorm
        scene.configure(plots: store.snapshots(), isNight: false)
    }

    private func afterSheet() {
        pushToScene()
        if !store.state.setupDone {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { if sheet == nil { sheet = .setup } }
        }
        if let id = pendingCelebration {
            pendingCelebration = nil
            scene.celebrate(plotID: id)
        }
        if let id = pendingFarewell {
            pendingFarewell = nil
            scene.farewell(plotID: id)
        }
    }

    private func step(days: Int) {
        guard store.state.setupDone else {
            sheet = .setup
            return
        }
        if !didRunClock { withAnimation { didRunClock = true } }
        let wasStorm = store.isStorm
        let result = store.advance(days: days)
        if result.monthEnded || wasStorm != store.isStorm { pushToScene() }
        if result.paidDividends { FarmAudio.shared.play(.egg) }
        if !result.eventStarted.isEmpty {
            // A piece of real history: stop the clock and leave it up long enough to read.
            autoPlay = false
            showBanner(result.eventStarted, seconds: 14)
        } else if !result.events.isEmpty {
            showBanner(result.events)
        }
        if result.stormStarted { autoPlay = false }
        if !result.goalReached.isEmpty {
            // A dream came within reach: stop the clock and say how long it took.
            autoPlay = false
            FarmAudio.shared.play(.hatch)
            showBanner(result.goalReached, seconds: 8)
        }
        if let report = result.report {
            autoPlay = false
            sheet = .report(yearEnd: report.year)
        }
    }

    private func showBanner(_ lines: [String], seconds: Double = 3.2) {
        bannerID += 1
        let id = bannerID
        withAnimation { banner = Array(lines.prefix(4)) }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            if bannerID == id { withAnimation { banner = [] } }
        }
    }

    // MARK: Actions

    private struct Action {
        var title: String
        var run: () -> Void
    }

    private func actions(for target: FarmTarget?) -> (primary: Action, secondary: Action?)? {
        switch target {
        case nil:
            return nil
        case .house:
            return (Action(title: "🎯 꿈 목록") { sheet = .goals }, Action(title: "📖 규칙 · 살림") { sheet = .help })
        case .barn, .lot:
            return (Action(title: "📈 시세판 보기") { sheet = .market }, nil)
        case .board:
            return (Action(title: "📊 성적표 보기") { sheet = .report(yearEnd: nil) }, nil)
        case .plot(let id):
            if id == "cash" {
                let market = Action(title: "📈 시세판") { sheet = .market }
                if store.eggTotal > 0 {
                    return (Action(title: "🥚 알 모두 우물로 걷기") {
                        store.collectEggs()
                        FarmAudio.shared.play(.coin)
                        pushToScene()
                    }, market)
                }
                return (market, nil)
            }
            guard let a = store.asset(id) else { return nil }
            let chart = Action(title: "📈 시세·차트") { sheet = .stock(id) }
            if a.kind.laysEggs && store.position(id).eggPool >= a.price {
                return (Action(title: "🐣 알로 부화") { sheet = .trade(id: id, buying: true) }, chart)
            }
            return (Action(title: "➕ 더 들이기") { sheet = .trade(id: id, buying: true) }, chart)
        }
    }

    private func targetName(_ target: FarmTarget?) -> String? {
        switch target {
        case .plot(let id):
            if id == "cash" { return "우물 · 현금 \(Fmt.krw(store.state.cash))\n알 바구니 \(Fmt.krw(store.eggTotal))" }
            guard let a = store.asset(id) else { return nil }
            let p = store.position(id)
            let r = p.avgCost > 0 ? a.price / p.avgCost - 1 : 0
            var line = "\(Fmt.units(p.shares))주 · \(Fmt.krw(a.price)) \(MarketColor.signed(r))"
            if a.kind.laysEggs { line += " · 알 \(Fmt.krw(p.eggPool))" }
            return "\(a.name)\n\(line)"
        case .lot: return "빈 밭"
        case .house: return "집"
        case .barn: return "시장"
        case .board: return "성적표 게시판"
        case nil: return nil
        }
    }

    private func performPrimary() {
        guard sheet == nil, let action = actions(for: target)?.primary else { return }
        action.run()
    }

    // MARK: HUD

    /// Row 1: where you are + how the farm is doing. Cash and eggs live at the well.
    private var topBar: some View {
        HStack(spacing: 8) {
            IslandSwitch()
            Spacer(minLength: 4)
            HStack(spacing: 8) {
                Text(Fmt.krwShort(store.totalValue))
                    .font(.pxMono())
                    .foregroundStyle(Palette.cream)
                Text(MarketColor.signed(store.profitRate))
                    .font(.px(17, bold: true))
                    .foregroundStyle(store.profitRate >= 0 ? Color(hex: 0xFFB4A8) : Color(hex: 0xA8C8FF))
            }
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Palette.wood)
            .pixelBorder(3, shadow: 3)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("총 \(Fmt.krw(store.totalValue)), 수익 \(MarketColor.signed(store.profitRate))")
        }
    }

    /// Row 2: the clock. The date sits right next to the buttons that move it.
    private var timeBar: some View {
        ViewThatFits(in: .horizontal) {
            clockRow(wordy: true)
            clockRow(wordy: false)
        }
    }

    private func clockRow(wordy: Bool) -> some View {
        HStack(spacing: 8) {
            Text((store.isStorm ? "🌩️ " : "") + store.state.dateLabel)
                .font(.px(17, bold: true))
                .foregroundStyle(Palette.cream)
                .fixedSize()
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(store.isStorm ? Palette.outline : Palette.wood)
                .pixelBorder(3, shadow: 3)
            Spacer(minLength: 4)
            timeButton(autoPlay ? (wordy ? "⏸ 멈춤" : "⏸") : (wordy ? "▶︎ 흐르기" : "▶︎"),
                       label: autoPlay ? "시간 멈춤" : "시간 흐르게 하기",
                       fill: autoPlay ? Palette.yellow : Palette.cream) { autoPlay.toggle() }
            timeButton("+1주", label: "1주 건너뛰기", fill: Palette.cream) { step(days: 5) }
            timeButton("+1달", label: "1달 건너뛰기", fill: Palette.cream) { step(days: PracticeState.daysPerMonth) }
        }
    }

    /// Shown until the clock has moved once: time stands still until you start it.
    private var clockHint: some View {
        Text("시간은 멈춰 있어요. ▶︎ 흐르기를 누르면 하루씩 지나가고, +1주 · +1달은 한 번에 건너뛰어요.")
            .font(.px())
            .foregroundStyle(Palette.outline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Palette.cream)
            .pixelBorder(3, shadow: 3)
            .transition(.opacity)
    }

    /// The dream being chased: how far along, and how long it has taken so far. Tap for the bucket list.
    private func goalChip(_ goal: PracticeGoal) -> some View {
        let progress = store.goalProgress(goal)
        let text = goal.isReached
            ? "🎯 \(goal.title) · 도달! \(PracticeGoal.span(months: goal.reachedMonth ?? 0))"
            : "🎯 \(goal.title) · \(Int(progress * 100))% · \(PracticeGoal.span(months: store.state.month))째"
        return Button { sheet = .goals } label: {
            Text(text)
                .font(.px(17, bold: true))
                .foregroundStyle(Palette.outline)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(alignment: .leading) {
                    GeometryReader { geo in
                        Rectangle().fill(Palette.yellow).frame(width: geo.size.width * progress)
                    }
                }
                .background(Palette.cream)
                .pixelBorder(3, shadow: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("목표 \(goal.name), \(Fmt.percent(progress)) 도달")
        .accessibilityHint("누르면 꿈 목록을 열어요")
    }

    private func timeButton(_ title: String, label: String, fill: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.px(17, bold: true))
                .fixedSize()
                .frame(minWidth: 44, minHeight: 36)
                .padding(.horizontal, 4)
                .background(fill)
                .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
                .background(Rectangle().fill(Palette.outline).offset(x: 3, y: 3))
        }
        .buttonStyle(.plain)
        .foregroundStyle(Palette.outline)
        .accessibilityLabel(label)
    }

    private var bannerView: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(banner.enumerated()), id: \.offset) { Text($0.element) }
        }
        .font(.px())
        .foregroundStyle(Palette.outline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Palette.cream)
        .pixelBorder(3, shadow: 3)
        .transition(.move(edge: .top).combined(with: .opacity))
        .onTapGesture { withAnimation { banner = [] } }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("누르면 닫혀요")
    }

    /// While a real-history event is playing out: its name, and a tap brings the story back.
    private func eventChip(_ event: MarketScenario) -> some View {
        Button {
            showBanner(["\(event.isStorm ? "🌩️" : "📰") \(event.headline)", "📚 실제로 있었던 일 · \(event.title)\n\(event.story)"], seconds: 14)
        } label: {
            Text("📚 \(event.title) 같은 일이 진행 중")
                .font(.px(17, bold: true))
                .foregroundStyle(Palette.outline)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Palette.cream)
                .pixelBorder(3, shadow: 3)
        }
        .buttonStyle(.plain)
        .accessibilityHint("누르면 실제로 있었던 일을 보여줘요")
    }

    private var controls: some View {
        HStack(alignment: .bottom) {
            Spacer(minLength: 12)
            if let acts = actions(for: target) {
                VStack(alignment: .trailing, spacing: 8) {
                    if let name = targetName(target) {
                        Text(name)
                            .font(.px(17, bold: true))
                            .foregroundStyle(Palette.cream)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 260, alignment: .trailing)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Palette.outline.opacity(0.78))
                    }
                    if let second = acts.secondary {
                        Button(second.title, action: second.run)
                            .buttonStyle(PixelButtonStyle(color: Palette.cream))
                    }
                    Button(acts.primary.title, action: acts.primary.run)
                        .buttonStyle(PixelButtonStyle(color: Palette.yellow))
                }
                .fixedSize(horizontal: true, vertical: false)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.25), value: target)
    }

    // MARK: Sheets

    @ViewBuilder
    private func sheetView(_ s: PracticeSheet) -> some View {
        Group {
            switch s {
            case .setup:
                PracticeSetupView(store: store, realFarmValue: realFarmValue) { sheet = nil }
                    .interactiveDismissDisabled(!store.state.setupDone)
            case .market:
                NavigationStack {
                    PracticeMarketView(store: store, onTraded: traded)
                        .navigationDestination(for: String.self) { PracticeStockView(store: store, assetID: $0, onTraded: traded) }
                }
            case .stock(let id):
                NavigationStack { PracticeStockView(store: store, assetID: id, onTraded: traded) }
            case .trade(let id, let buying):
                PracticeTradeView(store: store, assetID: id, buying: buying) { traded(id, buying, $0) }
            case .report(let yearEnd):
                PracticeReportView(store: store, yearEnd: yearEnd)
            case .help:
                PracticeHelpView(store: store)
            case .goals:
                PracticeGoalsView(store: store)
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func traded(_ id: String, _ buying: Bool, _ hatched: Bool) {
        if buying {
            FarmAudio.shared.play(hatched ? .hatch : .coin)
            if hatched { pendingCelebration = id }
        } else {
            FarmAudio.shared.play(.coin)
            pendingFarewell = id
        }
        pushToScene()
    }
}

enum PracticeSheet: Identifiable {
    case setup
    case market
    case stock(String)
    case trade(id: String, buying: Bool)
    case report(yearEnd: Int?)
    case help
    case goals

    var id: String {
        switch self {
        case .setup: return "setup"
        case .market: return "market"
        case .stock(let id): return "stock-\(id)"
        case .trade(let id, let buying): return "trade-\(id)-\(buying)"
        case .report(let y): return "report-\(y ?? 0)"
        case .help: return "help"
        case .goals: return "goals"
        }
    }
}

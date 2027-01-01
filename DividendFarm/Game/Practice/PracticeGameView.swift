import LeeoKit
import SwiftUI
import SpriteKit
import Combine

/// The practice farm: virtual money, made-up market, one trading day per step.
struct PracticeGameView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var store = PracticeStore.shared
    @State private var scene: FarmScene = {
        let s = FarmScene.make()
        s.titles = [.house: String(localized: "집 · 꿈과 규칙"), .barn: String(localized: "시장 · 시세판"), .board: String(localized: "성적표"), .lot: String(localized: "빈 밭 · 시장에서 들이기")]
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
                // Dreams, storms and report cards stop the clock, so keep going until the day comes.
                while store.state.day < 21 * 14 { _ = store.advance(days: 21 * 14 - store.state.day) }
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
        if result.monthEnded { LeeoAnalyticsCenter.track(.coreAction("month")) }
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
            LeeoEngagement.shared.registerSignificantEvent()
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
            return (Action(title: String(localized: "🎯 꿈 목록")) { sheet = .goals }, Action(title: String(localized: "📖 규칙 · 살림")) { sheet = .help })
        case .barn, .lot:
            return (Action(title: String(localized: "📈 시세판 보기")) { sheet = .market }, nil)
        case .board:
            return (Action(title: String(localized: "📊 성적표 보기")) { sheet = .report(yearEnd: nil) }, nil)
        case .plot(let id):
            if id == "cash" {
                let market = Action(title: String(localized: "📈 시세판")) { sheet = .market }
                if store.eggTotal > 0 {
                    return (Action(title: String(localized: "🥚 알 모두 우물로 걷기")) {
                        store.collectEggs()
                        FarmAudio.shared.play(.coin)
                        pushToScene()
                    }, market)
                }
                return (market, nil)
            }
            guard let a = store.asset(id) else { return nil }
            let chart = Action(title: String(localized: "📈 시세·차트")) { sheet = .stock(id) }
            if a.kind.laysEggs && store.position(id).eggPool >= a.price {
                return (Action(title: String(localized: "🐣 알로 부화")) { sheet = .trade(id: id, buying: true) }, chart)
            }
            return (Action(title: String(localized: "➕ 더 들이기")) { sheet = .trade(id: id, buying: true) }, chart)
        }
    }

    private func targetName(_ target: FarmTarget?) -> String? {
        switch target {
        case .plot(let id):
            if id == "cash" { return String(localized: "우물 · 현금 \(Fmt.krw(store.state.cash))\n알 바구니 \(Fmt.krw(store.eggTotal))") }
            guard let a = store.asset(id) else { return nil }
            let p = store.position(id)
            let r = p.avgCost > 0 ? a.price / p.avgCost - 1 : 0
            var line = String(localized: "\(Fmt.units(p.shares))주 · \(Fmt.krw(a.price)) \(MarketColor.signed(r))")
            if a.kind.laysEggs { line += String(localized: " · 알 \(Fmt.krw(p.eggPool))") }
            return "\(a.name)\n\(line)"
        case .lot: return String(localized: "빈 밭")
        case .house: return String(localized: "집")
        case .barn: return String(localized: "시장")
        case .board: return String(localized: "성적표 게시판")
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
            Spacer(minLength: 4)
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
            timeButton(autoPlay ? (wordy ? String(localized: "⏸ 멈춤") : "⏸") : (wordy ? String(localized: "▶︎ 흐르기") : "▶︎"),
                       label: autoPlay ? String(localized: "시간 멈춤") : String(localized: "시간 흐르게 하기"),
                       fill: autoPlay ? Palette.yellow : Palette.cream) { autoPlay.toggle() }
            timeButton(String(localized: "+1주"), label: String(localized: "1주 건너뛰기"), fill: Palette.cream) { step(days: 5) }
            timeButton(String(localized: "+1달"), label: String(localized: "1달 건너뛰기"), fill: Palette.cream) { step(days: PracticeState.daysPerMonth) }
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
            ? String(localized: "🎯 \(goal.title) · 도달! \(PracticeGoal.span(months: goal.reachedMonth ?? 0))")
            : String(localized: "🎯 \(goal.title) · \(Int(progress * 100))% · \(PracticeGoal.span(months: store.state.month))째")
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
            showBanner(["\(event.isStorm ? "🌩️" : "📰") \(event.headline)", String(localized: "📚 실제로 있었던 일 · \(event.title)\n\(event.story)")], seconds: 14)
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
            if voiceOver && target == nil {
                // Walking needs sight: with VoiceOver every place opens from here instead.
                VStack(alignment: .trailing, spacing: 8) {
                    Button("📈 시세판 보기") { sheet = .market }
                    Button("🎯 꿈 목록") { sheet = .goals }
                    Button("📊 성적표 보기") { sheet = .report(yearEnd: nil) }
                    Button("📖 규칙 · 살림") { sheet = .help }
                }
                .buttonStyle(PixelButtonStyle(color: Palette.cream))
                .fixedSize(horizontal: true, vertical: false)
            } else if let acts = actions(for: target) {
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
                PracticeSetupView(store: store) { sheet = nil }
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

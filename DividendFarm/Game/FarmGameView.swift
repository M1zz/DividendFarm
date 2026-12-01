import SwiftUI
import SwiftData
import SpriteKit

/// The main screen: a walkable farm with a virtual joystick and a context action button.
struct FarmGameView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Holding.sortIndex) private var holdings: [Holding]
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate
    @AppStorage(AppKeys.herdUnit) private var herdUnit = AppKeys.defaultHerdUnit

    @State private var scene = FarmScene.make()
    @State private var target: FarmTarget?
    @State private var sheet: GameSheet?
    @State private var actionTick = 0
    @State private var pendingCelebration: String?
    @State private var pendingFarewell: String?

    var body: some View {
        ZStack {
            FarmStage(scene: scene)

            VStack(spacing: 12) {
                topBar
                if holdings.isEmpty { emptyCard }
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
            // Screenshot helper: `-realSheet <settings|ledger|insights|detail|editor|lay|hatch|sell>`.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-realSheet"), i + 1 < args.count {
                let first = holdings.first(where: { $0.kind == .duck }) ?? holdings.first
                switch args[i + 1] {
                case "settings": sheet = .settings
                case "ledger": sheet = .ledger
                case "insights": sheet = .insights
                case "editor": sheet = .add
                case "detail": if let h = first { sheet = .detail(h) }
                case "lay": if let h = first { sheet = .lay(h) }
                case "hatch": if let h = first { sheet = .hatch(h) }
                case "sell": if let h = first { sheet = .sell(h) }
                default: break
                }
            }
            #endif
            syncPrices()
            pushToScene()
        }
        .onChange(of: signature) { _, _ in pushToScene() }
        .onChange(of: actionTick) { _, _ in performPrimary() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { pushToScene() } }
        .onChange(of: sheet?.id) { _, id in
            scene.inputEnabled = id == nil
            scene.moveInput = .zero
        }
        .sheet(item: $sheet, onDismiss: afterSheet) { sheetView($0) }
    }

    // MARK: Scene data

    /// The farm's assets are priced by the market, not typed in.
    private func syncPrices() {
        if MarketSync.refresh(holdings) {
            try? context.save()
            WidgetSync.push(context: context)
        }
    }

    /// Changes whenever anything the farm draws changes (shares, eggs, names, …).
    private var signature: String {
        holdings.map { h in
            "\(h.uid)|\(h.name)|\(h.kindRaw)|\(h.shares)|\(h.price)|\(h.eggPool)|\(h.annualDividendPerShare)|\(h.dividends.count)|\(h.purchases.count)|\(h.avgCost)|\(String(describing: h.maturity))"
        }.joined(separator: ";") + "|\(usdkrw)|\(herdUnit)"
    }

    private func pushToScene() {
        let now = Date()
        scene.configure(plots: holdings.map { $0.snapshot(usdkrw: usdkrw, at: now) },
                        isNight: PlotModel.isNight(at: now))
    }

    private func afterSheet() {
        pushToScene()
        WidgetSync.push(context: context)
        if let id = pendingCelebration {
            pendingCelebration = nil
            scene.celebrate(plotID: id)
        }
        if let id = pendingFarewell {
            pendingFarewell = nil
            scene.farewell(plotID: id)
        }
    }

    private func holding(for id: String) -> Holding? {
        holdings.first { $0.uid.uuidString == id }
    }

    // MARK: Actions

    private struct Action {
        var title: String
        var sheet: GameSheet
    }

    private func actions(for target: FarmTarget?) -> (primary: Action, secondary: Action?)? {
        switch target {
        case nil:
            return nil
        case .house:
            return (Action(title: "🏠 설정", sheet: .settings), nil)
        case .barn:
            return (Action(title: "📒 장부 보기", sheet: .ledger), nil)
        case .board:
            return (Action(title: "🔭 미래 목장", sheet: .insights), nil)
        case .lot:
            return (Action(title: "＋ 새 자산 들이기", sheet: .add), nil)
        case .plot(let id):
            guard let h = holding(for: id) else { return nil }
            let look = Action(title: "살펴보기", sheet: .detail(h))
            switch h.kind {
            case .duck, .chicken:
                if h.kind == .chicken, let m = h.maturity, m <= .now, h.shares > 0 {
                    return (Action(title: "🏁 만기 회수", sheet: .sell(h)), look)
                }
                let ready = h.price > 0 && h.eggPool >= h.price
                return ready
                    ? (Action(title: "🐣 부화시키기", sheet: .hatch(h)), look)
                    : (Action(title: "🥚 배당 받음", sheet: .lay(h)), look)
            case .tree, .hive, .hay, .wheat, .mushroom, .well:
                return (Action(title: h.kind.addTitle, sheet: .hatch(h)), look)
            }
        }
    }

    private func targetName(_ target: FarmTarget?) -> String? {
        switch target {
        case .plot(let id):
            guard let h = holding(for: id) else { return nil }
            let snap = h.snapshot(usdkrw: usdkrw)
            let herd = h.herd(unitKRW: herdUnit, usdkrw: usdkrw).rounded(.down)
            let count = h.kind == .well ? Fmt.money(h.shares, h.currency)
                                        : "\(h.kind.animalName) \(Fmt.units(herd))\(h.kind.unit) · \(Fmt.units(h.shares))주"
            return "\(h.name)\n\(count) · \(snap.statusLine(at: .now))"
        case .lot: return "빈 밭"
        case .house: return "집"
        case .barn: return "헛간"
        case .board: return "미래 목장 게시판"
        case nil: return nil
        }
    }

    private func performPrimary() {
        guard sheet == nil, let action = actions(for: target)?.primary else { return }
        open(action.sheet)
    }

    private func open(_ s: GameSheet) {
        scene.moveInput = .zero
        sheet = s
    }

    // MARK: HUD

    private var topBar: some View {
        HStack(alignment: .top, spacing: 8) {
            IslandSwitch()
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                SpriteIcon(sprite: Sprites.egg, pixel: 3)
                Text(Fmt.krw(holdings.reduce(0) { $0 + $1.eggPool * $1.fx(usdkrw) }))
                    .font(.pxMono())
                    .foregroundStyle(Palette.outline)
                    .fixedSize()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Palette.cream)
            .pixelBorder(3, shadow: 3)
            .layoutPriority(1)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("알 바구니 \(Fmt.krw(holdings.reduce(0) { $0 + $1.eggPool * $1.fx(usdkrw) }))")
        }
    }

    private var emptyCard: some View {
        VStack(spacing: 12) {
            Text("아직 목장이 비어 있어요")
                .font(.pxHeadline)
            Text("화면을 누른 채 끌어 걸어가, + 팻말이 있는 빈 밭에서 첫 자산을 들여 보세요.")
                .font(.px())
                .multilineTextAlignment(.center)
            Button("샘플 목장 구경하기") {
                SampleFarm.insert(into: context)
                WidgetSync.push(context: context)
                FarmAudio.shared.play(.coin)
            }
            .buttonStyle(PixelButtonStyle(color: Palette.cream))
        }
        .foregroundStyle(Palette.outline)
        .padding(16)
        .frame(maxWidth: 420)
        .background(Palette.paper)
        .pixelBorder()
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
                            .background(Palette.outline.opacity(0.75))
                    }
                    if let second = acts.secondary {
                        Button(second.title) { open(second.sheet) }
                            .buttonStyle(PixelButtonStyle(color: Palette.cream))
                    }
                    Button(acts.primary.title) { open(acts.primary.sheet) }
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
    private func sheetView(_ s: GameSheet) -> some View {
        Group {
            switch s {
            case .detail(let h):
                NavigationStack { HoldingDetailView(holding: h) }
            case .lay(let h):
                LayEggSheet(holding: h)
            case .hatch(let h):
                HatchSheet(holding: h) {
                    FarmAudio.shared.play(.hatch)
                    pendingCelebration = h.uid.uuidString
                }
            case .sell(let h):
                SellSheet(holding: h) { pendingFarewell = h.uid.uuidString }
            case .add:
                HoldingEditor(holding: nil)
            case .ledger:
                LedgerView()
            case .insights:
                InsightsView()
            case .settings:
                SettingsView()
            }
        }
        .presentationDragIndicator(.visible)
    }
}

enum GameSheet: Identifiable {
    case detail(Holding)
    case lay(Holding)
    case hatch(Holding)
    case sell(Holding)
    case add
    case ledger
    case insights
    case settings

    var id: String {
        switch self {
        case .detail(let h): return "detail-\(h.uid)"
        case .lay(let h): return "lay-\(h.uid)"
        case .hatch(let h): return "hatch-\(h.uid)"
        case .sell(let h): return "sell-\(h.uid)"
        case .add: return "add"
        case .ledger: return "ledger"
        case .insights: return "insights"
        case .settings: return "settings"
        }
    }
}

/// The farm itself, edge to edge. Drag anywhere to walk (a thumbstick appears under the finger and
/// disappears on release, so nothing sits on top of the farm), pinch to zoom.
struct FarmStage: View {
    let scene: FarmScene
    @AppStorage(AppKeys.didWalk) private var didWalk = false
    @GestureState private var drag: DragGesture.Value?
    @GestureState private var pinching = false

    private let reach: CGFloat = 52

    /// Knob offset from where the finger went down, capped at `reach`.
    private var push: CGSize {
        guard let t = drag?.translation, !pinching else { return .zero }
        let length = hypot(t.width, t.height)
        let k = length > reach ? reach / length : 1
        return CGSize(width: t.width * k, height: t.height * k)
    }

    var body: some View {
        ZStack {
            SpriteView(scene: scene, preferredFramesPerSecond: 60, options: [.ignoresSiblingOrder])
            if let start = drag?.startLocation, !pinching {
                stick.position(start)
            }
        }
        .gesture(DragGesture(minimumDistance: 0).updating($drag) { value, state, _ in state = value })
        .simultaneousGesture(
            MagnifyGesture()
                .updating($pinching) { _, state, _ in state = true }
                .onChanged { scene.pinch($0.magnification) }
        )
        .ignoresSafeArea()
        .onChange(of: push) { _, p in
            scene.moveInput = CGVector(dx: p.width / reach, dy: -p.height / reach)
        }
        .onChange(of: pinching) { _, on in if !on { scene.endPinch() } }
        .onAppear { scene.onWalk = { if !didWalk { didWalk = true } } }
    }

    private var stick: some View {
        ZStack {
            Circle()
                .fill(Palette.outline.opacity(0.18))
                .overlay(Circle().strokeBorder(Palette.outline.opacity(0.5), lineWidth: 3))
                .frame(width: reach * 2 + 56, height: reach * 2 + 56)
            Circle()
                .fill(Palette.cream.opacity(0.9))
                .overlay(Circle().strokeBorder(Palette.outline, lineWidth: 3))
                .frame(width: 56, height: 56)
                .offset(push)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One-line tip that goes away for good after the first steps.
struct WalkHint: View {
    @AppStorage(AppKeys.didWalk) private var didWalk = false

    var body: some View {
        if !didWalk {
            Text("화면을 누른 채 끌면 걸어요")
                .font(.px(17, bold: true))
                .foregroundStyle(Palette.outline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Palette.cream)
                .pixelBorder(3, shadow: 3)
        }
    }
}

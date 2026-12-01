import SpriteKit
import SwiftUI
import GameController

/// Something the farmer can walk up to and use.
enum FarmTarget: Hashable {
    case plot(String)   // PlotSnapshot.id == Holding.uid
    case lot            // empty field: add a new holding
    case house          // settings
    case barn           // ledger
    case board          // future farm
}

/// The walkable isometric farm. Each holding is a fenced pen; buildings open the other screens.
/// Input: on-screen joystick (`moveInput`), hardware keyboard (WASD / arrows / space) or a game controller.
final class FarmScene: SKScene {
    // MARK: Input / callbacks (main thread)

    /// Joystick vector in screen space, -1...1, y up.
    var moveInput = CGVector.zero
    /// False while a sheet is up, so typing into a form never walks the farmer.
    var inputEnabled = true
    var onTargetChange: ((FarmTarget?) -> Void)?
    var onAction: (() -> Void)?
    var onWalk: (() -> Void)?
    /// Sign text for the buildings and the empty field. The practice island renames them.
    var titles: [FarmTarget: String] = [
        .house: "집 · 설정", .barn: "헛간 · 장부", .board: "미래 목장", .lot: "빈 밭 · 새 자산 들이기",
    ]
    /// Market-wide storm (practice island): grey sky and lightning; animals are unaffected.
    var storm = false

    // MARK: Constants

    /// Points per art pixel before camera zoom.
    private let art: CGFloat = 2
    /// Walking speed in art pixels per second (screen space).
    private let walkSpeed = 64.0
    private let zGround: CGFloat = -1_000_000
    private let zShadow: CGFloat = -900_000
    private let zClouds: CGFloat = 900_000
    private let zNight: CGFloat = 950_000
    private let zGlow: CGFloat = 960_000
    private let zMarker: CGFloat = 990_000
    private let zSign: CGFloat = 1_000_000

    // MARK: Nodes

    private let world = SKNode()
    private let content = SKNode()
    private let player = SKSpriteNode()
    private let cam = SKCameraNode()
    private let marker = SKSpriteNode()
    private let night = SKSpriteNode(color: .black, size: CGSize(width: 20_000, height: 20_000))

    private struct Interactable {
        var target: FarmTarget
        var gx: Double
        var gy: Double
        var radius: Double
        var markerAt: CGPoint
    }

    private struct Tall {
        var rect: CGRect
        var node: SKSpriteNode
        var z: CGFloat
    }

    // MARK: State

    private var plots: [PlotSnapshot] = []
    private var isNight = false
    private var layout = FarmLayout(floors: [.lot])
    private var pgx = 0.0
    private var pgy = 0.0
    private var obstacles: [CGRect] = []
    private var interactables: [Interactable] = []
    private var talls: [Tall] = []
    private var plotCenters: [String: CGPoint] = [:]
    private var movers: [SKNode] = []
    private var signs: [SKNode] = []
    private var glows: [SKNode] = []
    private var target: FarmTarget?
    private var lastUpdate: TimeInterval = 0
    private var facing: IsoArt.Facing = .down
    private var facingLeft = false
    private var animKey = ""
    private var actionHeld = false
    private var isSetUp = false
    private var hasBuilt = false
    private var snapCamera = true
    private var zoomLevels: [CGFloat] = [1]
    private var zoom: CGFloat = 1
    /// What the camera shows right now; eases toward `zoom` after a pinch snaps.
    private var shownZoom: CGFloat = 1
    private var pinchStartZoom: CGFloat?
    /// Eased walking velocity (joystick units), so the farmer speeds up and slows down instead of jerking.
    private var velocity = CGVector.zero
    /// Where each animal was before a rebuild, so it keeps walking from there instead of jumping back.
    private var wandererSpots: [String: CGPoint] = [:]
    private var wandererCounts: [String: Int] = [:]

    static func make() -> FarmScene {
        let scene = FarmScene(size: CGSize(width: 390, height: 844))
        scene.scaleMode = .resizeFill
        return scene
    }

    // MARK: Projection

    private func pt(_ gx: Double, _ gy: Double) -> CGPoint {
        CGPoint(x: CGFloat((gx - gy) * IsoArt.halfW) * art, y: -CGFloat((gx + gy) * IsoArt.halfH) * art)
    }

    private func depthZ(_ p: CGPoint) -> CGFloat { -p.y }

    private func sprite(_ a: Art) -> SKSpriteNode {
        let node = SKSpriteNode(texture: a.texture)
        node.anchorPoint = a.anchor
        node.setScale(art)
        return node
    }

    // MARK: Lifecycle

    override func didMove(to view: SKView) {
        guard !isSetUp else { return }
        isSetUp = true
        backgroundColor = UIColor(red: 0.61, green: 0.84, blue: 0.93, alpha: 1)

        // Zoom levels that keep every art pixel an exact number of device pixels.
        let devicePerArt = art * view.contentScaleFactor
        let maxK = Int(devicePerArt.rounded())
        zoomLevels = (2...max(2, maxK)).reversed().map { devicePerArt / CGFloat($0) }
        let k = max(2, Int((devicePerArt * 0.8).rounded()))
        zoom = devicePerArt / CGFloat(k)
        #if DEBUG
        // Screenshot helper: `-farmZoomOut` starts at the widest zoom.
        if ProcessInfo.processInfo.arguments.contains("-farmZoomOut"), let widest = zoomLevels.last { zoom = widest }
        #endif
        shownZoom = zoom

        addChild(world)
        world.addChild(content)

        let shadow = sprite(IsoArt.shadow(14, 6))
        shadow.setScale(1)
        shadow.zPosition = -1
        shadow.alpha = 0.9
        player.addChild(shadow)
        player.setScale(art)
        world.addChild(player)

        let m = IsoArt.marker()
        marker.texture = m.texture
        marker.size = m.texture.size()
        marker.anchorPoint = m.anchor
        marker.setScale(art)
        marker.zPosition = zMarker
        marker.isHidden = true
        marker.run(.repeatForever(.sequence([
            .moveBy(x: 0, y: 8, duration: 0.45),
            .moveBy(x: 0, y: -8, duration: 0.45),
        ])))
        world.addChild(marker)

        night.color = UIColor(red: 0.08, green: 0.1, blue: 0.3, alpha: 1)
        night.zPosition = zNight
        cam.addChild(night)
        addChild(cam)
        camera = cam

        setFarmerTexture(frame: 0)
        rebuild()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        snapCamera = true
    }

    /// Replace the farm's contents. The farmer keeps their position when possible.
    func configure(plots: [PlotSnapshot], isNight: Bool) {
        self.plots = plots
        self.isNight = isNight
        if isSetUp { rebuild() }
    }

    // MARK: Zoom

    func pinch(_ magnification: CGFloat) {
        if pinchStartZoom == nil { pinchStartZoom = zoom }
        guard let start = pinchStartZoom, let lo = zoomLevels.first, let hi = zoomLevels.last else { return }
        zoom = min(hi, max(lo, start / max(0.2, magnification)))
        shownZoom = zoom
        applyZoom()
    }

    /// Snap to the nearest pixel-exact zoom so the art stays crisp.
    func endPinch() {
        pinchStartZoom = nil
        // The frame loop glides `shownZoom` to the snapped level.
        if let nearest = zoomLevels.min(by: { abs($0 - zoom) < abs($1 - zoom) }) { zoom = nearest }
    }

    private func applyZoom() {
        cam.setScale(shownZoom)
        // Signs keep the same on-screen size at every zoom so their text stays readable.
        for s in signs { s.setScale(shownZoom) }
    }

    private func easeZoom(dt: TimeInterval) {
        guard pinchStartZoom == nil, shownZoom != zoom else { return }
        let gap = zoom - shownZoom
        shownZoom = abs(gap) < zoom * 0.002 ? zoom : shownZoom + gap * CGFloat(1 - exp(-dt * 14))
        applyZoom()
    }

    // MARK: Building the world

    private func floor(for kind: AnimalKind) -> FarmLayout.Floor {
        switch kind {
        case .duck: return .duck
        case .chicken: return .chicken
        case .tree: return .tree
        case .hive: return .hive
        case .hay: return .hay
        case .wheat: return .wheat
        case .mushroom: return .mushroom
        case .well: return .well
        }
    }

    private func rebuild() {
        wandererSpots = [:]
        for node in movers { if let key = node.name { wandererSpots[key] = node.position } }
        wandererCounts = [:]
        content.removeAllChildren()
        content.removeAllActions()
        obstacles = []
        interactables = []
        talls = []
        plotCenters = [:]
        movers = []
        signs = []
        glows = []

        layout = FarmLayout(floors: plots.map { floor(for: $0.kind) } + [.lot])

        let ground = sprite(IsoArt.ground(layout))
        ground.position = pt(0, 0)
        ground.zPosition = zGround
        content.addChild(ground)

        for b in layout.buildings { addBuilding(b) }
        for (i, pen) in layout.pens.enumerated() {
            if i < plots.count { addPen(plots[i], pen) } else { addLot(pen) }
        }
        addDecor()
        addCloudShadows()

        night.removeAllActions()
        night.color = storm ? UIColor(red: 0.18, green: 0.2, blue: 0.3, alpha: 1) : UIColor(red: 0.08, green: 0.1, blue: 0.3, alpha: 1)
        night.alpha = max(isNight ? 0.42 : 0, storm ? 0.3 : 0)
        night.isHidden = !(isNight || storm)
        for g in glows { g.isHidden = !isNight }
        if storm {
            // An occasional soft lightning flash.
            let base = night.alpha
            night.run(.repeatForever(.sequence([
                .wait(forDuration: 4, withRange: 4),
                .run { [weak self] in self?.night.color = .white },
                .fadeAlpha(to: 0.35, duration: 0.05),
                .fadeAlpha(to: base, duration: 0.25),
                .run { [weak self] in self?.night.color = UIColor(red: 0.18, green: 0.2, blue: 0.3, alpha: 1) },
            ])))
        }

        if !hasBuilt || !isFree(pgx, pgy) {
            (pgx, pgy) = layout.spawn
            snapCamera = true
        }
        hasBuilt = true
        player.position = pt(pgx, pgy)
        target = nil
        updateTarget()
        applyZoom()
    }

    @discardableResult
    private func addStatic(_ a: Art, _ gx: Double, _ gy: Double, shadow: (Int, Int)? = nil) -> SKSpriteNode {
        let node = sprite(a)
        node.position = pt(gx, gy)
        node.zPosition = depthZ(node.position)
        content.addChild(node)
        if let shadow { addShadow(shadow, gx, gy) }
        return node
    }

    private func addShadow(_ size: (Int, Int), _ gx: Double, _ gy: Double) {
        let s = sprite(IsoArt.shadow(size.0, size.1))
        s.position = pt(gx, gy)
        s.zPosition = zShadow
        content.addChild(s)
    }

    private func label(_ text: String, size: CGFloat = 17) -> SKLabelNode {
        let node = SKLabelNode()
        // System bold (rounded where available): easier to read than a pixel typeface.
        let base = UIFont.systemFont(ofSize: size, weight: .bold)
        let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? base
        node.attributedText = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: UIColor(red: 1, green: 0.97, blue: 0.88, alpha: 1),
        ])
        node.verticalAlignmentMode = .center
        node.horizontalAlignmentMode = .center
        return node
    }

    /// Long names wrap onto more sign lines instead of being cut off with "…".
    static func signLines(_ text: String, width: Int = 12) -> [String] {
        var lines: [String] = []
        var line = ""
        for word in text.split(separator: " ", omittingEmptySubsequences: true) {
            var word = String(word)
            if !line.isEmpty, line.count + 1 + word.count <= width {
                line += " " + word
                continue
            }
            if !line.isEmpty { lines.append(line); line = "" }
            while word.count > width {
                lines.append(String(word.prefix(width)))
                word = String(word.dropFirst(width))
            }
            line = word
        }
        if !line.isEmpty { lines.append(line) }
        return lines.isEmpty ? [""] : lines
    }

    /// A floating wooden sign. Its bottom edge sits at `bottom`.
    private func addSign(_ lines: [String], bottom: CGPoint) {
        let node = SKNode()
        let labels = lines.map { label($0) }
        let width = (labels.map(\.frame.width).max() ?? 60) + 26
        let lineHeight: CGFloat = 22
        let height = CGFloat(labels.count) * lineHeight + 12
        let rect = CGRect(x: -width / 2, y: 0, width: width, height: height)

        let shadow = SKShapeNode(rect: rect.offsetBy(dx: 3, dy: -3), cornerRadius: 3)
        shadow.fillColor = UIColor(red: 0.12, green: 0.1, blue: 0.18, alpha: 0.45)
        shadow.strokeColor = .clear
        node.addChild(shadow)

        let board = SKShapeNode(rect: rect, cornerRadius: 3)
        board.fillColor = UIColor(red: 0.42, green: 0.27, blue: 0.17, alpha: 0.96)
        board.strokeColor = UIColor(red: 0.12, green: 0.1, blue: 0.18, alpha: 1)
        board.lineWidth = 2.5
        node.addChild(board)

        let highlight = SKShapeNode(rect: CGRect(x: rect.minX + 3, y: rect.maxY - 5, width: rect.width - 6, height: 2))
        highlight.fillColor = UIColor(red: 0.69, green: 0.5, blue: 0.31, alpha: 1)
        highlight.strokeColor = .clear
        node.addChild(highlight)

        for (i, l) in labels.enumerated() {
            l.position = CGPoint(x: 0, y: height - 6 - lineHeight * (CGFloat(i) + 0.5))
            node.addChild(l)
        }
        node.position = bottom
        node.zPosition = zSign
        content.addChild(node)
        signs.append(node)
    }

    private func addBuilding(_ b: FarmLayout.Building) {
        let ba = IsoArt.building(b.kind, w: b.w, d: b.d)
        let node = sprite(ba.art)
        node.position = pt(b.x, b.y)
        let z = depthZ(pt(b.x + b.w, b.y + b.d))
        node.zPosition = z
        content.addChild(node)
        talls.append(Tall(rect: b.rect, node: node, z: z))
        obstacles.append(b.rect.insetBy(dx: -0.1, dy: -0.1))

        let doorGX = b.x + b.w / 2, doorGY = b.y + b.d + 0.8
        let door = pt(doorGX, doorGY)
        let top = node.position.y + ba.art.texture.size().height * art * (1 - ba.art.anchor.y)
        let target: FarmTarget
        switch b.kind {
        case .house: target = .house
        case .barn: target = .barn
        case .board: target = .board
        }
        let title = titles[target] ?? ""
        let center = pt(b.x + b.w / 2, b.y + b.d / 2)
        addSign([title], bottom: CGPoint(x: center.x, y: top + 10))
        interactables.append(Interactable(target: target, gx: doorGX, gy: doorGY, radius: 1.5,
                                          markerAt: CGPoint(x: door.x, y: door.y + 70)))

        for w in ba.windows {
            let g = sprite(IsoArt.glow())
            g.position = CGPoint(x: node.position.x + w.x * art, y: node.position.y + w.y * art - 10)
            g.zPosition = zGlow
            g.blendMode = .add
            g.alpha = 0.8
            content.addChild(g)
            glows.append(g)
        }
        if let chimney = ba.chimney {
            let origin = CGPoint(x: node.position.x + chimney.x * art, y: node.position.y + chimney.y * art)
            let puff = IsoArt.puff()
            let scale = art
            content.run(.repeatForever(.sequence([
                .run { [weak self] in
                    guard let self else { return }
                    let p = self.sprite(puff)
                    p.position = origin
                    p.zPosition = z + 1
                    p.alpha = 0.85
                    p.setScale(scale * 0.8)
                    p.run(.sequence([
                        .group([
                            .moveBy(x: 26, y: 70, duration: 3.2),
                            .scale(to: scale * 1.6, duration: 3.2),
                            .fadeOut(withDuration: 3.2),
                        ]),
                        .removeFromParent(),
                    ]))
                    self.content.addChild(p)
                },
                .wait(forDuration: 1.1),
            ])))
        }
    }

    private func addFence(alongX: Bool, _ gx: Double, _ gy: Double, back: Bool) {
        let node = sprite(IsoArt.fence(alongX: alongX))
        node.position = pt(gx, gy)
        let mid = alongX ? pt(gx + 0.5, gy) : pt(gx, gy + 0.5)
        node.zPosition = depthZ(mid) - (back ? 2 : 0)
        content.addChild(node)
    }

    private func addFences(_ pen: FarmLayout.Pen) {
        let n = Int(pen.size)
        let gate = pen.gate
        for i in 0..<n {
            let gx = pen.x + Double(i)
            let gy = pen.y + Double(i)
            addFence(alongX: true, gx, pen.y, back: true)
            if !(gx >= gate.from - 0.01 && gx < gate.to - 0.01) {
                addFence(alongX: true, gx, pen.y + pen.size, back: false)
            }
            addFence(alongX: false, pen.x, gy, back: true)
            addFence(alongX: false, pen.x + pen.size, gy, back: false)
        }
        for gx in [gate.from, gate.to] {
            addStatic(IsoArt.gatePost(), gx, pen.y + pen.size)
        }
    }

    private func addPen(_ snap: PlotSnapshot, _ pen: FarmLayout.Pen) {
        let model = snap.model(at: .now)
        let kind = snap.kind
        var rng = SeededRandom(seed: UInt64(truncatingIfNeeded: snap.seed))

        addFences(pen)
        obstacles.append(pen.rect.insetBy(dx: -0.12, dy: -0.12))
        let inner = pen.rect.insetBy(dx: 0.8, dy: 0.8)

        switch kind {
        case .duck, .chicken:
            let animal: IsoArt.Animal = kind == .duck ? .duck : .hen
            let visible = min(8, model.wholeAnimals)
            for _ in 0..<visible { addWanderer(animal, in: inner, rng: &rng) }
            if model.hasYoung || (visible == 0 && snap.units > 0) {
                addWanderer(.duckling, in: inner, rng: &rng)
            }
        case .tree:
            let count = min(6, model.wholeAnimals)
            var slots: [(Double, Double)] = []
            for r in 0..<2 {
                for c in 0..<3 {
                    slots.append((pen.x + 1.1 + Double(c) * 1.9, pen.y + 1.4 + Double(r) * 2.6))
                }
            }
            // Trees grow with the gain over the average cost; fruit = unrealized profit.
            let r = snap.priceRatio ?? 1
            let size = r < 0.9 ? 0.75 : (r < 1.1 ? 0.9 : (r < 1.4 ? 1.05 : 1.2))
            for i in 0..<count {
                addStatic(IsoArt.tree(rng.int(4), size: size, fruit: r >= 1.2), slots[i].0, slots[i].1, shadow: (30, 10))
            }
            if model.hasYoung && count < slots.count {
                addStatic(IsoArt.tree(0, size: 0.55), slots[count].0, slots[count].1, shadow: (16, 6))
            }
        case .hive, .hay, .wheat, .mushroom:
            // Price-only assets: how many stand here = money put in, how big they are = gain over the average cost.
            let level = IsoArt.level(for: snap.priceRatio ?? 1)
            let count = min(6, max(model.wholeAnimals, snap.units > 0 ? 1 : 0))
            for i in 0..<count {
                let gx = pen.x + 1.1 + Double(i % 3) * 1.9, gy = pen.y + 1.5 + Double(i / 3) * 2.5
                switch kind {
                case .hive:
                    addStatic(IsoArt.hive(level: level), gx, gy, shadow: (26, 8))
                    addBees(around: gx, gy, rng: &rng)
                case .hay:
                    addStatic(IsoArt.hay(level: level), gx, gy, shadow: (32, 10))
                case .wheat:
                    // A patch, not a single plant.
                    for (k, off) in [(-0.45, -0.5), (0.45, -0.2), (-0.3, 0.35), (0.5, 0.6)].enumerated() {
                        addStatic(IsoArt.wheat(level: level, variant: (i + k) % 3), gx + off.0, gy + off.1)
                    }
                default:
                    addStatic(IsoArt.mushroom(level: level, variant: i % 2), gx, gy, shadow: (26, 8))
                }
            }
        case .well:
            addStatic(IsoArt.well(), pen.x + 3.1, pen.y + 2.6, shadow: (32, 10))
            for _ in 0..<min(10, model.coinCount) {
                addStatic(IsoArt.coins(), pen.x + 1 + rng.double() * 4, pen.y + 4.0 + rng.double() * 1.2, shadow: (14, 5))
            }
        }

        if kind == .duck {
            let p = pen.pond
            for _ in 0..<6 {
                let a = rng.double() * .pi * 2, r = sqrt(rng.double()) * 0.8
                let t = sprite(IsoArt.twinkle())
                t.position = pt(p.cx + cos(a) * p.rx * r, p.cy + sin(a) * p.ry * r)
                t.zPosition = zShadow + 1
                t.alpha = 0
                t.run(.repeatForever(.sequence([
                    .wait(forDuration: 0.5 + rng.double() * 3),
                    .fadeIn(withDuration: 0.3),
                    .fadeOut(withDuration: 0.6),
                ])))
                content.addChild(t)
            }
        }

        if kind.laysEggs {
            let nestGX = pen.x + 1.6, nestGY = pen.y + pen.size - 1.2
            addStatic(IsoArt.nest(real: model.realEggs, estimated: model.estimatedEggs), nestGX, nestGY)
            if model.canHatch {
                let s = sprite(IsoArt.sparkle())
                let base = pt(nestGX, nestGY)
                s.position = CGPoint(x: base.x, y: base.y + 34)
                s.zPosition = zMarker - 1
                s.run(.repeatForever(.sequence([
                    .group([.scale(to: art * 1.5, duration: 0.5), .fadeAlpha(to: 0.5, duration: 0.5)]),
                    .group([.scale(to: art, duration: 0.5), .fadeAlpha(to: 1, duration: 0.5)]),
                ])))
                content.addChild(s)
            }
        }

        // Name only; counts and status show in the HUD when the farmer walks up to the gate.
        addWeather(snap.weather, over: pen, rng: &rng)

        let badge = snap.isMatured ? "🏁 " : (model.canHatch ? "🐣 " : (snap.dividendCut == true ? "📉 " : ""))
        let back = pt(pen.x, pen.y)
        addSign(Self.signLines(badge + snap.name), bottom: CGPoint(x: back.x, y: back.y + 30))

        plotCenters[snap.id] = pt(pen.x + pen.size / 2, pen.y + pen.size / 2)
        let gateGX = pen.x + pen.size / 2, gateGY = pen.y + pen.size + 0.7
        let gate = pt(gateGX, gateGY)
        interactables.append(Interactable(target: .plot(snap.id), gx: gateGX, gy: gateGY, radius: 1.5,
                                          markerAt: CGPoint(x: gate.x, y: gate.y + 62)))
    }

    /// Price below the average cost only changes the sky over the pen. Animals stay as they are.
    private func addWeather(_ weather: PlotSnapshot.Weather, over pen: FarmLayout.Pen, rng: inout SeededRandom) {
        guard weather != .sunny else { return }
        let rainy = weather == .rainy
        let center = pt(pen.x + pen.size / 2, pen.y + pen.size / 2)
        let cloudY = center.y + 190

        let shade = sprite(IsoArt.cloudShadow())
        shade.position = center
        shade.alpha = rainy ? 0.16 : 0.1
        shade.setScale(art * 0.9)
        shade.zPosition = zClouds
        content.addChild(shade)

        for k in 0..<(rainy ? 2 : 1) {
            let c = sprite(IsoArt.cloud(dark: rainy))
            let x = center.x + CGFloat(k == 0 ? -20 : 40)
            c.position = CGPoint(x: x, y: cloudY + CGFloat(k) * 14)
            c.zPosition = zClouds + 1
            c.alpha = 0.88
            c.run(.repeatForever(.sequence([
                .moveBy(x: 24, y: 0, duration: 3 + rng.double() * 2),
                .moveBy(x: -24, y: 0, duration: 3 + rng.double() * 2),
            ])))
            content.addChild(c)
        }
        guard rainy else { return }
        let drop = IsoArt.raindrop()
        let scale = art
        content.run(.repeatForever(.sequence([
            .run { [weak self] in
                guard let self else { return }
                for _ in 0..<4 {
                    let d = self.sprite(drop)
                    d.setScale(scale)
                    d.position = CGPoint(x: center.x + .random(in: -70...90), y: cloudY - 10)
                    d.zPosition = self.zClouds
                    d.alpha = 0.85
                    d.run(.sequence([
                        .moveBy(x: -10, y: -.random(in: 170...230), duration: 0.7),
                        .removeFromParent(),
                    ]))
                    self.content.addChild(d)
                }
            },
            .wait(forDuration: 0.12),
        ])))
    }

    private func addLot(_ pen: FarmLayout.Pen) {
        let cgx = pen.x + pen.size / 2, cgy = pen.y + pen.size / 2
        addStatic(IsoArt.lotSign(), cgx, cgy, shadow: (14, 5))
        let back = pt(pen.x, pen.y)
        addSign([titles[.lot] ?? ""], bottom: CGPoint(x: back.x, y: back.y + 20))
        let c = pt(cgx, cgy)
        interactables.append(Interactable(target: .lot, gx: cgx, gy: cgy, radius: 3.2,
                                          markerAt: CGPoint(x: c.x, y: c.y + 80)))
    }

    /// A couple of bees looping around a hive.
    private func addBees(around gx: Double, _ gy: Double, rng: inout SeededRandom) {
        let home = pt(gx, gy)
        for _ in 0..<2 {
            let bee = sprite(IsoArt.bee())
            bee.position = CGPoint(x: home.x + CGFloat(rng.double() - 0.5) * 50, y: home.y + 30 + CGFloat(rng.double()) * 40)
            bee.zPosition = depthZ(home) + 2
            var hops: [SKAction] = []
            for _ in 0..<6 {
                let to = CGPoint(x: home.x + CGFloat(rng.double() - 0.5) * 80, y: home.y + 20 + CGFloat(rng.double()) * 60)
                let hop = SKAction.move(to: to, duration: 0.7 + rng.double() * 0.9)
                hop.timingMode = .easeInEaseOut
                hops.append(hop)
            }
            bee.run(.repeatForever(.sequence(hops)))
            content.addChild(bee)
        }
    }

    private func addWanderer(_ kind: IsoArt.Animal, in area: CGRect, rng: inout SeededRandom) {
        let frames = [IsoArt.animal(kind, frame: 0), IsoArt.animal(kind, frame: 1)]
        let node = sprite(frames[0])
        let shadow = sprite(IsoArt.shadow(kind == .duckling ? 9 : 14, kind == .duckling ? 4 : 5))
        shadow.setScale(1)
        shadow.zPosition = -1
        node.addChild(shadow)
        // Always draw the seeded spot so the random sequence stays the same, then prefer where it already was.
        let seeded = pt(area.minX + rng.double() * area.width, area.minY + rng.double() * area.height)
        let group = "\(kind)-\(Int(area.minX * 10))-\(Int(area.minY * 10))"
        let index = wandererCounts[group, default: 0]
        wandererCounts[group] = index + 1
        node.name = "\(group)-\(index)"
        node.position = wandererSpots[node.name ?? ""] ?? seeded
        node.zPosition = depthZ(node.position)
        content.addChild(node)
        movers.append(node)
        wander(node, frames.map(\.texture), in: area, speed: kind == .duckling ? 0.8 : 0.55)
    }

    private func wander(_ node: SKSpriteNode, _ frames: [SKTexture], in area: CGRect, speed: Double) {
        let gx = Double.random(in: area.minX...area.maxX)
        let gy = Double.random(in: area.minY...area.maxY)
        let dest = pt(gx, gy)
        let distance = hypot(Double(dest.x - node.position.x), Double(dest.y - node.position.y)) / Double(art * 16)
        let duration = max(0.3, distance / speed)
        let scale = art
        let walk = SKAction.move(to: dest, duration: duration)
        walk.timingMode = .easeInEaseOut
        node.run(.sequence([
            .wait(forDuration: .random(in: 0.5...3.5)),
            .run { [weak node] in
                guard let node else { return }
                node.xScale = dest.x < node.position.x ? -scale : scale
            },
            .group([
                walk,
                .repeat(.animate(with: frames, timePerFrame: 0.14), count: max(1, Int(duration / 0.28))),
            ]),
            .setTexture(frames[0]),
            .run { [weak self, weak node] in
                guard let self, let node else { return }
                self.wander(node, frames, in: area, speed: speed)
            },
        ]))
    }

    private func addDecor() {
        var rng = SeededRandom(seed: 0xFA12)
        let count = Int(layout.gw * layout.gh / 3.2)
        for _ in 0..<count {
            let gx = rng.double() * layout.gw, gy = rng.double() * layout.gh
            guard layout.isOpenGrass(gx, gy) else { continue }
            let roll = rng.int(20)
            if roll < 12 {
                addStatic(IsoArt.tuft(roll % 2), gx, gy)
            } else if roll < 15 {
                addStatic(IsoArt.rock(), gx, gy, shadow: (10, 4))
            } else {
                addStatic(IsoArt.bush(roll % 3 == 0 ? 1 : 0), gx, gy, shadow: (20, 7))
            }
        }
        // Bushes along the back edges frame the island.
        var g = 0.8
        while g < max(layout.gw, layout.gh) - 0.8 {
            if g < layout.gw - 0.8, layout.isOpenGrass(g, 0.8) {
                addStatic(IsoArt.bush(Int(g) % 2), g, 0.8, shadow: (20, 7))
            }
            if g < layout.gh - 0.8, layout.isOpenGrass(0.8, g) {
                addStatic(IsoArt.bush(Int(g + 1) % 2), 0.8, g, shadow: (20, 7))
            }
            g += 1.7 + rng.double() * 1.5
        }
    }

    private func addCloudShadows() {
        let left = pt(0, layout.gh).x - 300, right = pt(layout.gw, 0).x + 300
        let top = pt(0, 0).y, bottom = pt(layout.gw, layout.gh).y
        var rng = SeededRandom(seed: 0xC10D)
        for i in 0..<3 {
            let c = sprite(IsoArt.cloudShadow())
            c.alpha = 0.1
            c.zPosition = zClouds
            let y = top + (bottom - top) * CGFloat(0.2 + 0.3 * Double(i)) + CGFloat(rng.double() * 80)
            let startX = left + (right - left) * CGFloat(rng.double())
            c.position = CGPoint(x: startX, y: y)
            let speed: CGFloat = 14
            c.run(.sequence([
                .move(to: CGPoint(x: right, y: y), duration: TimeInterval((right - startX) / speed)),
                .repeatForever(.sequence([
                    .move(to: CGPoint(x: left, y: y), duration: 0),
                    .move(to: CGPoint(x: right, y: y), duration: TimeInterval((right - left) / speed)),
                ])),
            ]))
            content.addChild(c)
        }
    }

    // MARK: Effects

    /// Sparkles over a pen after a hatch.
    func celebrate(plotID: String) {
        guard let center = plotCenters[plotID] else { return }
        for i in 0..<14 {
            let s = sprite(IsoArt.sparkle())
            s.position = center
            s.zPosition = zMarker
            let angle = CGFloat(i) / 14 * .pi * 2
            let r = CGFloat.random(in: 70...130)
            s.run(.sequence([
                .group([
                    .moveBy(x: cos(angle) * r, y: sin(angle) * r * 0.6 + 30, duration: 0.9),
                    .sequence([.wait(forDuration: 0.4), .fadeOut(withDuration: 0.5)]),
                ]),
                .removeFromParent(),
            ]))
            content.addChild(s)
        }
        let text = label("🐣 +1", size: 28)
        text.fontColor = UIColor(red: 0.12, green: 0.1, blue: 0.18, alpha: 1)
        text.position = center
        text.zPosition = zSign
        text.setScale(zoom)
        text.run(.sequence([
            .group([.moveBy(x: 0, y: 90, duration: 1.4), .sequence([.wait(forDuration: 0.8), .fadeOut(withDuration: 0.6)])]),
            .removeFromParent(),
        ]))
        content.addChild(text)
    }

    /// Waves goodbye over a pen after a sale.
    func farewell(plotID: String) {
        guard let center = plotCenters[plotID] else { return }
        let text = label("🧺 시장으로 출발!", size: 22)
        text.position = center
        text.zPosition = zSign
        text.setScale(zoom)
        text.run(.sequence([
            .group([.moveBy(x: 0, y: 80, duration: 1.6), .sequence([.wait(forDuration: 1), .fadeOut(withDuration: 0.6)])]),
            .removeFromParent(),
        ]))
        content.addChild(text)
    }

    // MARK: Frame loop

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdate == 0 ? 0 : min(1.0 / 20, currentTime - lastUpdate)
        lastUpdate = currentTime

        var v = inputEnabled ? moveInput : .zero
        var actionPressed = false
        if inputEnabled {
            let hw = hardwareInput()
            if hw.move != .zero { v = hw.move }
            actionPressed = hw.action
        }
        if actionPressed && !actionHeld { onAction?() }
        actionHeld = actionPressed

        let length = hypot(v.dx, v.dy)
        if length > 1 { v = CGVector(dx: v.dx / length, dy: v.dy / length) }
        let pushing = length > 0.12
        if !pushing { v = .zero }
        // Ease toward the stick: quick to start, a short glide to a stop.
        let ease = CGFloat(1 - exp(-dt * (pushing ? 14 : 18)))
        velocity.dx += (v.dx - velocity.dx) * ease
        velocity.dy += (v.dy - velocity.dy) * ease
        let moving = hypot(velocity.dx, velocity.dy) > 0.1
        if !moving && !pushing { velocity = .zero }
        if moving {
            let dsx = Double(velocity.dx) * walkSpeed * dt
            let dsy = Double(-velocity.dy) * walkSpeed * dt
            let dgx = (dsx / IsoArt.halfW + dsy / IsoArt.halfH) / 2
            let dgy = (dsy / IsoArt.halfH - dsx / IsoArt.halfW) / 2
            step(dgx, dgy)
            // Face where the stick points; while gliding to a stop keep the last facing.
            if pushing {
                if abs(v.dx) > abs(v.dy) * 1.15 {
                    facing = .side
                    facingLeft = v.dx < 0
                } else {
                    facing = v.dy > 0 ? .up : .down
                }
            }
            onWalk?()
        }
        animate(moving)
        player.position = pt(pgx, pgy)
        player.xScale = (facing == .side && facingLeft) ? -art : art
        player.zPosition = playerZ()

        for node in movers { node.zPosition = depthZ(node.position) }
        fadeSignsOverPlayer()
        easeZoom(dt: dt)
        followCamera(dt: dt)
        updateTarget()
    }

    /// Signs float above the lanes; fade any that would hide the farmer.
    private func fadeSignsOverPlayer() {
        let body = player.frame.insetBy(dx: -6, dy: -4)
        for s in signs {
            let hide = s.calculateAccumulatedFrame().intersects(body)
            let goal: CGFloat = hide ? 0.22 : 1
            if abs(s.alpha - goal) > 0.01 { s.alpha += (goal - s.alpha) * 0.25 }
        }
    }

    private func hardwareInput() -> (move: CGVector, action: Bool) {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var action = false
        if let kb = GCKeyboard.coalesced?.keyboardInput {
            func down(_ key: GCKeyCode) -> Bool { kb.button(forKeyCode: key)?.isPressed ?? false }
            if down(.keyD) || down(.rightArrow) { x += 1 }
            if down(.keyA) || down(.leftArrow) { x -= 1 }
            if down(.keyW) || down(.upArrow) { y += 1 }
            if down(.keyS) || down(.downArrow) { y -= 1 }
            action = down(.spacebar) || down(.returnOrEnter)
        }
        if let pad = GCController.current?.extendedGamepad {
            let sx = CGFloat(pad.leftThumbstick.xAxis.value) + CGFloat(pad.dpad.xAxis.value)
            let sy = CGFloat(pad.leftThumbstick.yAxis.value) + CGFloat(pad.dpad.yAxis.value)
            if abs(sx) > 0.15 || abs(sy) > 0.15 { x = sx; y = sy }
            action = action || pad.buttonA.isPressed
        }
        return (CGVector(dx: x, dy: y), action)
    }

    private func isFree(_ gx: Double, _ gy: Double) -> Bool {
        guard gx > 0.4, gy > 0.4, gx < layout.gw - 0.4, gy < layout.gh - 0.4 else { return false }
        let p = CGPoint(x: gx, y: gy)
        return !obstacles.contains { $0.insetBy(dx: -0.22, dy: -0.22).contains(p) }
    }

    /// Try the full move, then each grid axis alone, so the farmer slides along fences.
    private func step(_ dgx: Double, _ dgy: Double) {
        if isFree(pgx + dgx, pgy + dgy) {
            pgx += dgx
            pgy += dgy
        } else if isFree(pgx + dgx, pgy) {
            pgx += dgx
        } else if isFree(pgx, pgy + dgy) {
            pgy += dgy
        }
    }

    /// Depth from screen y, corrected against buildings the farmer overlaps on screen.
    private func playerZ() -> CGFloat {
        var z = depthZ(player.position)
        let frame = player.frame
        for t in talls where t.node.frame.intersects(frame) {
            let inFront = pgx >= Double(t.rect.maxX) || pgy >= Double(t.rect.maxY)
            z = inFront ? max(z, t.z + 1) : min(z, t.z - 1)
        }
        return z
    }

    private func setFarmerTexture(frame: Int) {
        let a = IsoArt.farmer(facing, frame: frame)
        // `size` is the scaled size, so reset scale first or the farmer shrinks to half.
        player.setScale(1)
        player.texture = a.texture
        player.size = a.texture.size()
        player.anchorPoint = a.anchor
        player.setScale(art)
    }

    private func animate(_ moving: Bool) {
        let key = moving ? "walk-\(facing.rawValue)" : "idle-\(facing.rawValue)"
        guard key != animKey else { return }
        animKey = key
        player.removeAction(forKey: "anim")
        setFarmerTexture(frame: 0)
        if moving {
            let frames = (0..<4).map { IsoArt.farmer(facing, frame: $0).texture }
            player.run(.repeatForever(.animate(with: frames, timePerFrame: 0.13)), withKey: "anim")
        }
    }

    private func followCamera(dt: TimeInterval) {
        let halfW = size.width * zoom / 2, halfH = size.height * zoom / 2
        let minX = pt(0, layout.gh).x, maxX = pt(layout.gw, 0).x
        let maxY = pt(0, 0).y + 60, minY = pt(layout.gw, layout.gh).y - CGFloat(IsoArt.cliff) * art - 40
        func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { lo > hi ? (lo + hi) / 2 : min(hi, max(lo, v)) }
        // Keep the farmer centred; only stop once the island's edge reaches the middle of the screen.
        _ = (halfW, halfH)
        let goal = CGPoint(x: clamp(player.position.x, minX, maxX),
                           y: clamp(player.position.y + 20, minY, maxY))
        if snapCamera {
            cam.position = goal
            snapCamera = false
        } else {
            let k = CGFloat(1 - exp(-dt * 6))
            cam.position = CGPoint(x: cam.position.x + (goal.x - cam.position.x) * k,
                                   y: cam.position.y + (goal.y - cam.position.y) * k)
        }
    }

    private func updateTarget() {
        let nearest = interactables
            .map { ($0, hypot($0.gx - pgx, $0.gy - pgy)) }
            .filter { $0.1 <= $0.0.radius }
            .min { $0.1 < $1.1 }?.0
        marker.isHidden = nearest == nil
        if nearest?.target != target {
            target = nearest?.target
            if let nearest { marker.position = nearest.markerAt }
            onTargetChange?(target)
        }
    }
}

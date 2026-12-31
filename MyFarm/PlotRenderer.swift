import SwiftUI

/// Draws a single farm plot on a pixel grid. Background is static; animals take a time value.
enum PlotRenderer {
    static let maxVisible = 16

    struct Grid {
        let cols: Int
        let rows: Int
        let p: CGFloat
    }

    static func grid(for size: CGSize) -> Grid {
        let p = max(2, min(size.width / 110, size.height / 56).rounded(.down))
        return Grid(cols: max(1, Int((size.width / p).rounded(.up))),
                    rows: max(1, Int((size.height / p).rounded(.up))),
                    p: p)
    }

    private static func cell(_ x: Int, _ y: Int, _ p: CGFloat, w: Int = 1, h: Int = 1) -> CGRect {
        CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: CGFloat(w) * p, height: CGFloat(h) * p)
    }

    /// Stable pseudo-random value in [0, 1) per (seed, index, salt).
    static func rand01(_ seed: Int, _ i: Int, _ salt: Int = 0) -> Double {
        var r = SeededRandom(seed: UInt64(truncatingIfNeeded: seed &* 31 &+ i &* 1_000_003 &+ salt &* 7_919))
        return r.double()
    }

    // MARK: - Layout (grid units)

    static func pondEllipse(_ g: Grid) -> (cx: Double, cy: Double, rx: Double, ry: Double) {
        (Double(g.cols) * 0.64, Double(g.rows) * 0.56, Double(g.cols) * 0.33, Double(g.rows) * 0.34)
    }

    static func yardRect(_ g: Grid) -> (x: Int, y: Int, w: Int, h: Int) {
        let x = Int(Double(g.cols) * 0.34)
        let y = Int(Double(g.rows) * 0.22)
        return (x, y, max(0, g.cols - x - 3), max(0, g.rows - y - 4))
    }

    static func treeSlots(_ g: Grid) -> [(x: Int, y: Int)] {
        let tw = 13, th = 16
        let colsFit = max(1, (g.cols - 2) / (tw + 1))
        let rowsFit = max(1, (g.rows - 6) / (th - 3))
        let x0 = max(1, (g.cols - colsFit * (tw + 1)) / 2)
        var slots: [(x: Int, y: Int)] = []
        for r in 0..<rowsFit {
            for c in 0..<colsFit {
                let stagger = (r % 2 == 1) ? (tw + 1) / 2 : 0
                let x = x0 + c * (tw + 1) + stagger
                if x + tw > g.cols - 1 { continue }
                slots.append((x: x, y: 5 + r * (th - 3)))
            }
        }
        return slots
    }

    static func wellOrigin(_ g: Grid) -> (x: Int, y: Int) {
        (max(2, Int(Double(g.cols) * 0.16)), max(6, g.rows / 2 - 8))
    }

    // MARK: - Background

    static func drawBackground(_ ctx: GraphicsContext, size: CGSize, model: PlotModel) {
        let g = grid(for: size)
        var rng = SeededRandom(seed: UInt64(truncatingIfNeeded: model.seed) &+ 101)
        let isOrchard = model.kind == .tree || model.kind == .mushroom

        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .color(isOrchard ? Palette.grassDark : Palette.grass))

        var tufts = Path()
        var darkTufts = Path()
        for _ in 0..<(g.cols * g.rows / 28) {
            let x = rng.int(g.cols), y = rng.int(g.rows)
            if rng.int(3) == 0 {
                darkTufts.addRect(cell(x, y, g.p))
            } else {
                tufts.addRect(cell(x, y, g.p))
                tufts.addRect(cell(x, y - 1, g.p))
            }
        }
        ctx.fill(tufts, with: .color(isOrchard ? Palette.grass : Palette.grassLight))
        ctx.fill(darkTufts, with: .color(isOrchard ? Palette.leafDark : Palette.grassDark))

        switch model.kind {
        case .duck: drawPond(ctx, g, &rng)
        case .chicken: drawYard(ctx, g, &rng)
        case .tree, .hive, .hay, .wheat, .mushroom: drawOrchard(ctx, g)
        case .well: drawStonePath(ctx, g, &rng)
        }
        drawFence(ctx, g)
    }

    private static func drawPond(_ ctx: GraphicsContext, _ g: Grid, _ rng: inout SeededRandom) {
        let e = pondEllipse(g)
        let x0 = max(0, Int(e.cx - e.rx) - 1), x1 = min(g.cols, Int(e.cx + e.rx) + 2)
        let y0 = max(0, Int(e.cy - e.ry) - 1), y1 = min(g.rows, Int(e.cy + e.ry) + 2)
        guard x1 > x0, y1 > y0 else { return }

        var sand = Path(), water = Path(), deep = Path(), shine = Path()
        for y in y0..<y1 {
            for x in x0..<x1 {
                let dx = (Double(x) + 0.5 - e.cx) / e.rx
                let dy = (Double(y) + 0.5 - e.cy) / e.ry
                let d = dx * dx + dy * dy
                if d > 1 { continue }
                let r = cell(x, y, g.p)
                if d > 0.8 { sand.addRect(r) } else if d > 0.3 { water.addRect(r) } else { deep.addRect(r) }
            }
        }
        for _ in 0..<10 {
            let x = x0 + rng.int(x1 - x0), y = y0 + rng.int(y1 - y0)
            let dx = (Double(x) - e.cx) / e.rx, dy = (Double(y) - e.cy) / e.ry
            if dx * dx + dy * dy < 0.55 { shine.addRect(cell(x, y, g.p, w: 3, h: 1)) }
        }
        ctx.fill(sand, with: .color(Palette.sand))
        ctx.fill(water, with: .color(Palette.water))
        ctx.fill(deep, with: .color(Palette.waterDark))
        ctx.fill(shine, with: .color(Palette.waterLight))
    }

    private static func drawYard(_ ctx: GraphicsContext, _ g: Grid, _ rng: inout SeededRandom) {
        let r = yardRect(g)
        guard r.w > 4, r.h > 4 else { return }
        var dirt = Path(), pebbles = Path()
        for y in r.y..<(r.y + r.h) {
            for x in r.x..<(r.x + r.w) {
                let edge = x == r.x || y == r.y || x == r.x + r.w - 1 || y == r.y + r.h - 1
                if edge && rng.int(3) == 0 { continue }
                dirt.addRect(cell(x, y, g.p))
            }
        }
        for _ in 0..<(r.w * r.h / 18) {
            pebbles.addRect(cell(r.x + 1 + rng.int(r.w - 2), r.y + 1 + rng.int(r.h - 2), g.p))
        }
        ctx.fill(dirt, with: .color(Palette.dirt))
        ctx.fill(pebbles, with: .color(Palette.dirtDark))
    }

    private static func drawOrchard(_ ctx: GraphicsContext, _ g: Grid) {
        var mound = Path()
        for s in treeSlots(g) { mound.addRect(cell(s.x + 3, s.y + 14, g.p, w: 7, h: 2)) }
        ctx.fill(mound, with: .color(Palette.dirtDark))
    }

    private static func drawStonePath(_ ctx: GraphicsContext, _ g: Grid, _ rng: inout SeededRandom) {
        let o = wellOrigin(g)
        let cx = Double(o.x + 7), cy = Double(o.y + 13)
        var stones = Path(), dark = Path()
        for i in 0..<18 {
            let a = Double(i) / 18 * .pi * 2
            let x = Int(cx + cos(a) * 11), y = Int(cy + sin(a) * 3)
            stones.addRect(cell(x, y, g.p, w: 2, h: 1))
        }
        var y = Int(cy) + 4
        while y < g.rows - 1 {
            let x = Int(cx) - 2 + rng.int(3)
            stones.addRect(cell(x, y, g.p, w: 3, h: 1))
            dark.addRect(cell(x + 1, y + 1, g.p, w: 2, h: 1))
            y += 3
        }
        ctx.fill(stones, with: .color(Palette.stone))
        ctx.fill(dark, with: .color(Palette.stoneDark))
    }

    private static func drawFence(_ ctx: GraphicsContext, _ g: Grid) {
        var rail = Path(), post = Path(), cap = Path()
        rail.addRect(cell(0, 2, g.p, w: g.cols, h: 1))
        rail.addRect(cell(0, 4, g.p, w: g.cols, h: 1))
        var x = 1
        while x < g.cols {
            post.addRect(cell(x, 1, g.p, w: 2, h: 5))
            cap.addRect(cell(x, 1, g.p, w: 2, h: 1))
            x += 10
        }
        ctx.fill(rail, with: .color(Palette.wood))
        ctx.fill(post, with: .color(Palette.woodDark))
        ctx.fill(cap, with: .color(Palette.outline))
    }

    // MARK: - Animals

    static func drawAnimals(_ ctx: GraphicsContext, size: CGSize, model: PlotModel, time t: Double) {
        let g = grid(for: size)
        switch model.kind {
        case .duck: drawDucks(ctx, g, model, t)
        case .chicken: drawChickens(ctx, g, model, t)
        case .tree: drawTrees(ctx, g, model)
        case .hive, .hay, .wheat, .mushroom: drawStacks(ctx, g, model)
        case .well: drawWell(ctx, g, model, t)
        }
        if model.kind.laysEggs { drawNest(ctx, g, model, t) }
        if model.isNight {
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.night.opacity(0.32)))
        }
    }

    private struct Placement {
        let x: Int
        let y: Int
        let flip: Bool
        let sprite: Sprite
    }

    private static func drawYoung(_ g: Grid, _ t: Double, into list: inout [Placement]) {
        let a = t * 0.7
        list.append(Placement(x: 37 + Int((3 * sin(a)).rounded()), y: g.rows - 9,
                              flip: cos(a) < 0, sprite: Sprites.duckling))
    }

    private static func drawDucks(_ ctx: GraphicsContext, _ g: Grid, _ m: PlotModel, _ t: Double) {
        let e = pondEllipse(g)
        let s = Sprites.duck
        let count = min(m.wholeAnimals, maxVisible)
        let minX = e.cx - e.rx * 0.85
        let maxX = e.cx + e.rx * 0.85 - Double(s.width)
        let mid = (minX + maxX) / 2
        let amp = max(0, (maxX - minX) / 2)
        let minY = e.cy - e.ry * 0.7 - Double(s.height) * 0.5
        let spanY = max(1.0, e.ry * 1.4 - Double(s.height) * 0.5)

        var list: [Placement] = []
        for i in 0..<count {
            let phase = rand01(m.seed, i) * .pi * 2
            let speed = 0.12 + rand01(m.seed, i, 1) * 0.18
            let laneY = minY + rand01(m.seed, i, 2) * spanY
            let a = t * speed + phase
            let bob = Int((t * 2.2 + phase).rounded(.down)) % 2
            list.append(Placement(x: Int((mid + amp * sin(a)).rounded()),
                                  y: Int(laneY.rounded()) + bob,
                                  flip: cos(a) < 0, sprite: s))
        }
        if m.hasYoung { drawYoung(g, t, into: &list) }

        var ripple = Path()
        for d in list where d.sprite === s {
            ripple.addRect(cell(d.x + 1, d.y + s.height - 1, g.p, w: s.width - 2, h: 1))
        }
        ctx.fill(ripple, with: .color(Palette.waterLight.opacity(0.8)))
        for d in list.sorted(by: { $0.y < $1.y }) {
            d.sprite.draw(in: ctx, x: d.x, y: d.y, pixel: g.p, flipped: d.flip)
        }
    }

    private static func drawChickens(_ ctx: GraphicsContext, _ g: Grid, _ m: PlotModel, _ t: Double) {
        let r = yardRect(g)
        let s = Sprites.chicken
        let count = min(m.wholeAnimals, maxVisible)
        var list: [Placement] = []
        for i in 0..<count {
            let phase = rand01(m.seed, i) * .pi * 2
            let speed = 0.3 + rand01(m.seed, i, 1) * 0.3
            let stepped = (t * 3).rounded(.down) / 3      // jerky chicken steps
            let a = stepped * speed + phase
            let baseX = Double(r.x) + rand01(m.seed, i, 2) * Double(max(1, r.w - s.width))
            let baseY = Double(r.y) + rand01(m.seed, i, 3) * Double(max(1, r.h - s.height))
            let x = min(Double(r.x + r.w - s.width), max(Double(r.x), baseX + 6 * sin(a)))
            let peck = sin(t * 1.3 + phase) > 0.85 ? 1 : 0
            list.append(Placement(x: Int(x.rounded()), y: Int(baseY.rounded()) + peck,
                                  flip: cos(a) < 0, sprite: s))
        }
        if m.hasYoung { drawYoung(g, t, into: &list) }
        for d in list.sorted(by: { $0.y < $1.y }) {
            d.sprite.draw(in: ctx, x: d.x, y: d.y, pixel: g.p, flipped: d.flip)
        }
    }

    private static func drawTrees(_ ctx: GraphicsContext, _ g: Grid, _ m: PlotModel) {
        let slots = treeSlots(g)
        let count = min(m.wholeAnimals, min(maxVisible, slots.count))
        for i in 0..<count {
            Sprites.tree.draw(in: ctx, x: slots[i].x, y: slots[i].y, pixel: g.p)
        }
        if m.hasYoung, count < slots.count {
            Sprites.sapling.draw(in: ctx, x: slots[count].x + 3, y: slots[count].y + 8, pixel: g.p)
        }
    }

    /// Hives, haystacks, wheat and mushrooms stand where trees would, each in its own sprite.
    private static func drawStacks(_ ctx: GraphicsContext, _ g: Grid, _ m: PlotModel) {
        let slots = treeSlots(g)
        let s = m.kind.sprite
        let count = min(max(m.wholeAnimals, m.hasYoung ? 1 : 0), min(maxVisible, slots.count))
        for i in 0..<count {
            s.draw(in: ctx, x: slots[i].x + (13 - s.width) / 2, y: slots[i].y + 16 - s.height, pixel: g.p)
        }
    }

    private static func drawWell(_ ctx: GraphicsContext, _ g: Grid, _ m: PlotModel, _ t: Double) {
        let o = wellOrigin(g)
        Sprites.well.draw(in: ctx, x: o.x, y: o.y, pixel: g.p)
        let baseX = o.x + 20, baseY = o.y + 9
        func coinPos(_ i: Int) -> (Int, Int) {
            let row = i / 6, col = i % 6
            return (baseX + col * 6 + (row % 2) * 3, baseY - row * 4)
        }
        for i in 0..<m.coinCount {
            let pos = coinPos(i)
            Sprites.coin.draw(in: ctx, x: pos.0, y: pos.1, pixel: g.p)
        }
        if m.coinCount > 0 {
            let pos = coinPos(Int(t * 1.5) % m.coinCount)
            Sprites.sparkle.draw(in: ctx, x: pos.0 - 1, y: pos.1 - 2, pixel: g.p, opacity: 0.9)
        }
    }

    /// Nest in the bottom-left corner. 10 egg slots = one full share's worth of dividends.
    private static func drawNest(_ ctx: GraphicsContext, _ g: Grid, _ m: PlotModel, _ t: Double) {
        let nx = 2, ny = g.rows - 6, w = 33
        let wobble = (m.canHatch && Int(t * 6) % 2 == 0) ? 1 : 0

        for k in Array(5..<10) + Array(0..<5) {
            let opacity: Double = k < m.realEggs ? 1 : (k < m.estimatedEggs ? 0.35 : 0)
            guard opacity > 0 else { continue }
            let x = nx + 2 + (k % 5) * 6 + (k < m.realEggs ? wobble : 0)
            let y = k < 5 ? ny - 4 : ny - 8
            Sprites.egg.draw(in: ctx, x: x, y: y, pixel: g.p, opacity: opacity)
        }

        var straw = Path(), dark = Path(), line = Path()
        straw.addRect(cell(nx + 1, ny, g.p, w: w - 2, h: 4))
        line.addRect(cell(nx, ny, g.p, w: 1, h: 4))
        line.addRect(cell(nx + w - 1, ny, g.p, w: 1, h: 4))
        line.addRect(cell(nx + 1, ny + 4, g.p, w: w - 2, h: 1))
        var x = 0
        while x < w - 3 {
            dark.addRect(cell(nx + 2 + x, ny + 1 + (x / 3) % 2, g.p, w: 2, h: 1))
            x += 3
        }
        ctx.fill(straw, with: .color(Palette.wood))
        ctx.fill(dark, with: .color(Palette.woodDark))
        ctx.fill(line, with: .color(Palette.outline))
    }
}

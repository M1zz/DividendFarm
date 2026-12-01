import Foundation
import CoreGraphics
import SpriteKit

/// Every texture on the farm, drawn procedurally at art resolution and cached.
/// Light comes from the top-left; outlines are "selout" (darkened neighbor color).
enum IsoArt {
    static let halfW = 16.0   // half tile width in art px
    static let halfH = 8.0    // half tile height in art px
    static let cliff = 30

    private static var cache: [String: Art] = [:]

    private static func cached(_ key: String, _ make: () -> Art) -> Art {
        if let art = cache[key] { return art }
        let art = make()
        cache[key] = art
        return art
    }

    private static func P(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    // MARK: - Ground

    /// The whole island, baked into one texture. Anchor = top vertex of grid (0, 0).
    static func ground(_ layout: FarmLayout) -> Art {
        cached("ground:\(layout.key)") {
            let gw = layout.gw, gh = layout.gh
            let width = Int((gw + gh) * halfW) + 4
            let height = Int((gw + gh) * halfH) + cliff + 4
            let ox = gh * halfW + 2, oy = 2.0
            let buf = PixelBuffer(width, height)
            var grassMask = [Bool](repeating: false, count: width * height)

            func grid(_ px: Double, _ py: Double) -> (Double, Double) {
                let sx = (px - ox) / halfW, sy = (py - oy) / halfH
                return ((sx + sy) / 2, (sy - sx) / 2)
            }
            func isLand(_ g: (Double, Double)) -> Bool { g.0 >= 0 && g.1 >= 0 && g.0 < gw && g.1 < gh }

            for py in 0..<height {
                for px in 0..<width {
                    let g = grid(Double(px) + 0.5, Double(py) + 0.5)
                    if isLand(g) {
                        let (color, grassy) = groundColor(layout, g.0, g.1, px, py)
                        buf.data[py * width + px] = color
                        grassMask[py * width + px] = grassy
                    } else {
                        for k in 1...cliff {
                            let up = grid(Double(px) + 0.5, Double(py - k) + 0.5)
                            if isLand(up) {
                                let right = (gw - up.0) < (gh - up.1)
                                if let c = cliffColor(k, right: right, px, py) { buf.data[py * width + px] = c }
                                break
                            }
                        }
                    }
                }
            }

            // Wildflowers scattered on open grass.
            for cy in 0..<Int(gh * 2) {
                for cx in 0..<Int(gw * 2) {
                    let h = Noise.hash(cx, cy, 81)
                    guard h < 0.2 else { continue }
                    let gx = Double(cx) / 2 + Noise.hash(cx, cy, 82) * 0.5
                    let gy = Double(cy) / 2 + Noise.hash(cx, cy, 83) * 0.5
                    let px = Int(ox + (gx - gy) * halfW), py = Int(oy + (gx + gy) * halfH)
                    guard buf.inside(px, py), grassMask[py * width + px] else { continue }
                    let colors = [Pal.pink, Pal.bloom, Pal.petal, Pal.violet]
                    let petal = colors[Int(Noise.hash(cx, cy, 84) * 4) % 4]
                    buf[px, py + 1] = Pal.grass.at(1)
                    buf[px - 1, py] = petal
                    buf[px + 1, py] = petal
                    buf[px, py - 1] = petal
                    buf[px, py] = petal == Pal.bloom ? Pal.orange.at(2) : Pal.bloom
                }
            }
            return Art(buf, feetX: ox, feetY: oy)
        }
    }

    private static func grassColor(_ ramp: Ramp, _ gx: Double, _ gy: Double, _ px: Int, _ py: Int, base: Double) -> RGBA {
        let n = Noise.fbm(gx * 0.8, gy * 0.8, 3)
        let t = base + n * 2.0 + (Noise.bayer(px, py) - 0.5) * 0.9
        var i = Int(t)
        if Noise.hash(px, py, 11) < 0.05 {
            i -= 1
        } else if Noise.hash(px, py + 1, 11) < 0.05 {
            i += 1
        }
        return ramp.at(i)
    }

    private static func groundColor(_ layout: FarmLayout, _ gx: Double, _ gy: Double, _ px: Int, _ py: Int) -> (RGBA, Bool) {
        let dither = Noise.bayer(px, py) - 0.5
        if let pen = layout.pen(at: gx, gy) {
            let edge = min(gx - pen.x, gy - pen.y)
            let shade = edge < 0.16 ? 1.0 : 0
            switch pen.floor {
            case .duck:
                let p = pen.pond
                let e = sqrt(pow((gx - p.cx) / p.rx, 2) + pow((gy - p.cy) / p.ry, 2))
                if e < 1 { return (waterColor(e, px, py), false) }
                if e < 1.15 { return (Pal.sand.at((e < 1.06 ? 1 : 2) + (dither > 0.2 ? 1 : 0)), false) }
                return (grassColor(Pal.lush, gx, gy, px, py, base: 1.9 - shade), false)
            case .chicken:
                var i = Int(1.4 + Noise.fbm(gx * 1.2, gy * 1.2, 41) * 2.0 + dither * 0.8 - shade)
                if Noise.hash(px / 3, py, 42) < 0.05 { return (Pal.straw.at(Noise.hash(px, py, 43) < 0.5 ? 3 : 2), false) }
                if Noise.hash(px, py, 44) < 0.012 { return (Pal.yellow.at(3), false) }
                if Noise.hash(px, py + 1, 44) < 0.012 { i -= 1 }
                return (Pal.sand.at(i), false)
            case .tree:
                let litter = Noise.hash(px, py, 51)
                if litter < 0.016 {
                    let leaves = [Pal.yellow.at(2), Pal.orange.at(2), Pal.leaf.at(5), Pal.red.at(2)]
                    return (leaves[Int(Noise.hash(px, py, 52) * 4) % 4], false)
                }
                return (grassColor(Pal.grass, gx, gy, px, py, base: 1.2 - shade), false)
            case .hive:
                // Flower meadow for the bees.
                let flower = Noise.hash(px, py, 71)
                if flower < 0.022 {
                    let petals = [Pal.pink, Pal.violet, Pal.bloom, Pal.petal]
                    return (petals[Int(Noise.hash(px, py, 72) * 4) % 4], false)
                }
                return (grassColor(Pal.lush, gx, gy, px, py, base: 1.9 - shade), false)
            case .hay:
                // Packed dry ground scattered with straw.
                if Noise.hash(px / 3, py, 73) < 0.09 { return (Pal.straw.at(Noise.hash(px, py, 74) < 0.5 ? 3 : 2), false) }
                return (Pal.dirt.at(Int(2.6 + Noise.fbm(gx * 1.2, gy * 1.2, 75) * 1.8 + dither * 0.8 - shade)), false)
            case .wheat:
                // Furrows with stubble.
                let f = (gy * 2.4).truncatingRemainder(dividingBy: 1)
                var i = f < 0.12 ? 4 : (f < 0.45 ? 3 : (f > 0.72 ? 1 : 2))
                if dither > 0.35 { i -= 1 }
                if f > 0.12 && f < 0.4 && Noise.hash(Int(gx * 7), Int(gy * 2.4), 76) < 0.22 { return (Pal.straw.at(3), false) }
                return (Pal.dirt.at(i - Int(shade)), false)
            case .mushroom:
                // Damp, shady forest floor.
                let litter = Noise.hash(px, py, 77)
                if litter < 0.03 {
                    let bits = [Pal.bark.at(2), Pal.orange.at(1), Pal.leaf.at(2), Pal.bark.at(3)]
                    return (bits[Int(Noise.hash(px, py, 78) * 4) % 4], false)
                }
                if litter > 0.995 { return (Pal.violet, false) }
                return (grassColor(Pal.grass, gx, gy, px, py, base: 0.5 - shade), false)
            case .well:
                let u = gx * 2.6, v = gy * 2.6
                let row = floor(v)
                let cu = u + (Int(row).isMultiple(of: 2) ? 0 : 0.5)
                let fu = cu - floor(cu), fv = v - row
                if fu < 0.1 || fv < 0.13 { return (Pal.stone.at(1 - Int(shade)), false) }
                var i = 2 + (Noise.hash(Int(floor(cu)), Int(row), 61) > 0.6 ? 1 : 0)
                if fu < 0.32 && fv < 0.4 { i += 1 }
                if fu > 0.84 || fv > 0.82 { i -= 1 }
                if fv < 0.22 && Noise.hash(px, py, 62) < 0.08 { return (Pal.grass.at(2), false) }
                return (Pal.stone.at(i - Int(shade)), false)
            case .lot:
                let edgeAll = min(gx - pen.x, gy - pen.y, pen.x + pen.size - gx, pen.y + pen.size - gy)
                if edgeAll < 0.4 { return (grassColor(Pal.grass, gx, gy, px, py, base: 1.6), true) }
                let f = (gy * 2.4).truncatingRemainder(dividingBy: 1)
                var i = f < 0.12 ? 4 : (f < 0.45 ? 3 : (f > 0.72 ? 1 : 2))
                if dither > 0.35 { i -= 1 }
                if f > 0.12 && f < 0.3 && Noise.hash(Int(gx * 6), Int(gy * 2.4), 63) < 0.1 { return (Pal.leaf.at(6), false) }
                return (Pal.dirt.at(i), false)
            }
        }

        if let depth = layout.laneDepth(gx, gy) {
            let wobble = Noise.value(gx * 2.6, gy * 2.6, 7) * 0.32
            if depth > 0.1 + wobble {
                if Noise.hash(px, py, 21) < 0.018 { return (Pal.stone.at(4), false) }
                if Noise.hash(px, py - 1, 21) < 0.018 { return (Pal.dirt.at(1), false) }
                var i = Int(2.3 + Noise.fbm(gx * 1.3, gy * 1.3, 5) * 1.6 + dither * 0.9)
                if depth - wobble < 0.24 { i -= 1 }
                return (Pal.dirt.at(i), false)
            }
        }
        return (grassColor(Pal.grass, gx, gy, px, py, base: 2.0), true)
    }

    private static func waterColor(_ e: Double, _ px: Int, _ py: Int) -> RGBA {
        if e > 0.9 { return Pal.water.at(Noise.bayer(px, py) < (e - 0.9) * 10 ? 5 : 4) }
        if py % 4 == 0 && Noise.value(Double(px) * 0.25, Double(py) * 0.5, 9) > 0.64 { return Pal.water.at(4) }
        let depth = 1 - e
        return Pal.water.at(Int(4.3 - depth * 3.4 + (Noise.bayer(px, py) - 0.5) * 0.8))
    }

    private static func cliffColor(_ k: Int, right: Bool, _ px: Int, _ py: Int) -> RGBA? {
        let ragged = cliff - Int(Noise.hash(px / 2, 1, 73) * 9)
        if k > ragged { return nil }
        if k == ragged { return Pal.soil.at(0) }
        let lip = 2 + Int(Noise.hash(px, 0, 71) * 3)
        if k <= lip { return Pal.grass.at(k == 1 ? 2 : 1).shaded(right ? 0.18 : 0) }
        if Noise.hash(px / 3, (py - k) / 2 + k / 3, 74) < 0.06 { return Pal.stone.at(right ? 2 : 3) }
        let band = Int((Double(k) + Noise.value(Double(px) * 0.12, 0, 72) * 4) / 5)
        var i = 3 - (band % 2) - (k > ragged - 6 ? 1 : 0)
        if right { i -= 1 }
        return k < 13 ? Pal.dirt.at(i - 1) : Pal.soil.at(i)
    }

    // MARK: - Small props

    static func shadow(_ w: Int, _ h: Int) -> Art {
        cached("shadow:\(w)x\(h)") {
            let b = PixelBuffer(w, h)
            b.ellipse(Double(w) / 2, Double(h) / 2, Double(w) / 2, Double(h) / 2) { x, y, nx, ny in
                let r = nx * nx + ny * ny
                if r > 0.7 && Noise.bayer(x, y) < (r - 0.7) * 3 { return nil }
                return Pal.ink.alpha(70)
            }
            return Art(b, feetX: Double(w) / 2, feetY: Double(h) / 2)
        }
    }

    static func fence(alongX: Bool) -> Art {
        cached("fence:\(alongX)") {
            let b = PixelBuffer(22, 24)
            func post(_ x: Int, _ foot: Int) {
                for y in (foot - 13)..<foot {
                    b[x, y] = Pal.wood.at(4)
                    b[x + 1, y] = Pal.wood.at(2)
                }
                b[x, foot - 13] = Pal.wood.at(5)
                b[x + 1, foot - 13] = Pal.wood.at(3)
            }
            for t in 0...16 {
                let x = 2 + t
                let yb = 14 + t / 2
                b[x, yb - 10] = Pal.wood.at(4)
                b[x, yb - 9] = Pal.wood.at(2)
                b[x, yb - 5] = Pal.wood.at(3)
                b[x, yb - 4] = Pal.wood.at(1)
            }
            post(1, 14)
            post(17, 22)
            b.outline(strength: 0.6)
            let out = alongX ? b : b.flippedHorizontally()
            return Art(out, feetX: alongX ? 2 : 20, feetY: 14)
        }
    }

    static func gatePost() -> Art {
        cached("gatepost") {
            let b = PixelBuffer(8, 22)
            b.block(2, 3, 4, 17, Pal.wood, 3)
            b.ball(4, 3, 2.6, 2, Pal.wood, bias: 0.15)
            b.outline()
            return Art(b, feetX: 4, feetY: 20)
        }
    }

    static func marker() -> Art {
        cached("marker") {
            let b = PixelBuffer(13, 11)
            b.polygon([P(1, 1), P(12, 1), P(6.5, 9)]) { x, y in
                Pal.gold.at(y < 3 ? 4 : (x > 7 ? 2 : 3))
            }
            b[4, 2] = Pal.gold.at(5)
            b[5, 2] = Pal.gold.at(5)
            b.outline(selective: false)
            return Art(b, feetX: 6.5, feetY: 10)
        }
    }

    static func sparkle() -> Art {
        cached("sparkle") {
            let b = PixelBuffer(9, 9)
            for i in 1...3 {
                b[4 - i, 4] = Pal.gold.at(5 - i)
                b[4 + i, 4] = Pal.gold.at(5 - i)
                b[4, 4 - i] = Pal.gold.at(5 - i)
                b[4, 4 + i] = Pal.gold.at(5 - i)
            }
            b[4, 4] = RGBA(0xFFFFFF)
            return Art(b, feetX: 4.5, feetY: 4.5)
        }
    }

    static func twinkle() -> Art {
        cached("twinkle") {
            let b = PixelBuffer(5, 3)
            b[1, 1] = Pal.water.at(5)
            b[2, 1] = RGBA(0xFFFFFF)
            b[3, 1] = Pal.water.at(5)
            b[2, 0] = Pal.water.at(5).alpha(160)
            return Art(b, feetX: 2.5, feetY: 1.5)
        }
    }

    static func puff() -> Art {
        cached("puff") {
            let b = PixelBuffer(8, 7)
            b.ball(4, 3.5, 3.5, 3, [RGBA(0xB9B6C8), RGBA(0xD8D6E2), RGBA(0xF0EFF6)], dither: 0.9)
            return Art(b, feetX: 4, feetY: 3.5)
        }
    }

    static func cloudShadow() -> Art {
        cached("cloudshadow") {
            let b = PixelBuffer(110, 50)
            for (cx, cy, rx, ry) in [(40.0, 26.0, 30.0, 16.0), (68.0, 24.0, 28.0, 15.0), (55.0, 30.0, 40.0, 14.0)] {
                b.ellipse(cx, cy, rx, ry) { x, y, nx, ny in
                    let r = nx * nx + ny * ny
                    if r > 0.6 && Noise.bayer(x, y) < (r - 0.6) * 2.5 { return nil }
                    return Pal.ink.alpha(255)
                }
            }
            return Art(b, feetX: 55, feetY: 25)
        }
    }

    static func glow() -> Art {
        cached("glow") {
            let b = PixelBuffer(40, 22)
            b.ellipse(20, 11, 20, 11) { x, y, nx, ny in
                let r = sqrt(nx * nx + ny * ny)
                let a = (1 - r) * 150 + (Noise.bayer(x, y) - 0.5) * 40
                return a <= 0 ? nil : Pal.gold.at(4).alpha(UInt8(max(0, min(255, a))))
            }
            return Art(b, feetX: 20, feetY: 11)
        }
    }

    static func tuft(_ variant: Int) -> Art {
        cached("tuft:\(variant)") {
            let b = PixelBuffer(11, 9)
            let blades = variant == 0 ? [(2, -1), (4, 0), (6, 1), (8, 1)] : [(3, -1), (5, 0), (7, 1)]
            for (i, blade) in blades.enumerated() {
                let h = 5 + (i % 2) * 2
                for k in 0..<h {
                    let x = blade.0 + (k > h / 2 ? blade.1 : 0)
                    b[x, 8 - k] = Pal.grass.at(k > h - 3 ? 5 : (k < 2 ? 2 : 3 + i % 2))
                }
            }
            b.outline(strength: 0.5, skipBottom: true)
            return Art(b, feetX: 5.5, feetY: 8.5)
        }
    }

    static func rock() -> Art {
        cached("rock") {
            let b = PixelBuffer(12, 9)
            b.ball(6, 5, 5, 3.4, Pal.stone)
            b[4, 3] = Pal.stone.at(5)
            b.outline()
            return Art(b, feetX: 6, feetY: 8)
        }
    }

    static func bush(_ variant: Int) -> Art {
        cached("bush:\(variant)") {
            let b = PixelBuffer(22, 16)
            b.ball(7, 9.5, 6, 5, Pal.leaf, bias: -0.05)
            b.ball(15, 9.5, 6, 5, Pal.leaf, bias: -0.08)
            b.ball(11, 7, 7, 5.5, Pal.leaf)
            if variant == 1 {
                for (x, y) in [(8, 6), (13, 9), (16, 7), (10, 10)] { b[x, y] = Pal.red.at(3); b[x, y + 1] = Pal.red.at(1) }
            }
            b.outline(strength: 0.7)
            return Art(b, feetX: 11, feetY: 14.5)
        }
    }

    // MARK: - Nest, coins

    static func nest(real: Int, estimated: Int) -> Art {
        cached("nest:\(real):\(estimated)") {
            let b = PixelBuffer(40, 22)
            b.ball(20, 14, 17, 6.5, Pal.straw, bias: 0.05)
            b.ellipse(20, 12.5, 13, 3.8) { x, y, _, ny in
                Pal.straw.at(ny < -0.2 ? 0 : (Noise.bayer(x, y) > 0.5 ? 1 : 0))
            }
            for i in 0..<30 {
                let a = Double(i) / 30 * .pi * 2 + Noise.hash(i, 0, 91)
                let x = 20 + cos(a) * 17, y = 14 + sin(a) * 6.5
                let len = 1 + Int(Noise.hash(i, 1, 91) * 2.5)
                let c = Pal.straw.at(Noise.hash(i, 2, 91) < 0.5 ? 4 : 1)
                b.line(Int(x), Int(y), Int(x + cos(a) * Double(len)), Int(y + sin(a) * Double(len) * 0.6), c)
            }
            let shown = min(10, max(real, estimated))
            for i in 0..<shown {
                let back = i < 5
                let col = Double(i % 5)
                let x = 9.5 + col * 5.2 + (back ? 0 : 0.8)
                let y = back ? 10.0 : 13.5
                let alpha: UInt8 = i < real ? 255 : 90
                b.ellipse(x, y, 2.3, 2.9) { px, py, nx, ny in
                    var l = 0.62 - 0.45 * (nx * 0.55 + ny * 0.8) - 0.25 * (nx * nx + ny * ny)
                    l += (Noise.bayer(px, py) - 0.5) * 0.15
                    return Pal.egg.at(Int(l * 5)).alpha(alpha)
                }
            }
            b.outline(strength: 0.55)
            return Art(b, feetX: 20, feetY: 17)
        }
    }

    static func coins() -> Art {
        cached("coins") {
            let b = PixelBuffer(16, 12)
            for (x, y) in [(5.0, 8.0), (11.0, 8.5), (8.0, 6.0), (8.0, 4.0)] {
                b.ellipse(x, y + 1, 3.4, 1.8) { _, _, _, _ in Pal.gold.at(1) }
                b.ellipse(x, y, 3.4, 1.8) { _, _, nx, ny in Pal.gold.at(nx + ny < -0.4 ? 4 : 3) }
            }
            b[7, 3] = Pal.gold.at(5)
            b.outline()
            return Art(b, feetX: 8, feetY: 10)
        }
    }

    // MARK: - Trees, well

    /// `size` scales the drawing (not the pixels): 0.55 sapling … 1.3 big. `fruit` hangs golden fruit (unrealized gains).
    static func tree(_ variant: Int, size: Double, fruit: Bool = false) -> Art {
        cached("tree:\(variant):\(size):\(fruit)") {
            let s = size
            let small = size < 0.7
            let w = Int(50 * s) + 2, h = Int(66 * s) + 2
            let b = PixelBuffer(w, h)
            let cx = Double(w) / 2
            let foot = Double(h) - 3
            var rng = SeededRandom(seed: UInt64(variant * 7919 + (small ? 1 : 0)))

            // Trunk with root flare.
            let top = foot - 26 * s
            for yi in Int(top)...Int(foot) {
                let t = (Double(yi) - top) / (foot - top)
                let half = (2.6 + t * t * 3.2) * s + (yi > Int(foot) - 2 ? 1.5 : 0)
                for xi in Int(cx - half)...Int(cx + half) {
                    let rel = (Double(xi) + 0.5 - cx) / half
                    var i = rel < -0.4 ? 4 : (rel < 0.25 ? 3 : (rel < 0.7 ? 2 : 1))
                    if Noise.hash(xi, yi / 3, 31) < 0.18 { i -= 1 }
                    b[xi, yi] = Pal.bark.at(i)
                }
            }

            // Canopy: overlapping lit clumps, back to front.
            let base: [(Double, Double, Double)] = [
                (0, -14, 8), (-7, -8, 10), (8, -9, 9.5), (0, 0, 15), (-11, 5, 10), (11, 5, 10), (0, 9, 11),
            ]
            let clumps = base.map { c -> (Double, Double, Double) in
                (cx + (c.0 + (rng.double() - 0.5) * 3) * s,
                 foot - 40 * s + (c.1 + (rng.double() - 0.5) * 2) * s,
                 (c.2 + (rng.double() - 0.5) * 2) * s)
            }
            for c in clumps {
                let bias = (foot - 40 * s - c.1) / (40 * s) * 0.35
                b.ball(c.0, c.1, c.2, c.2 * 0.92, Pal.leaf, bias: bias, dither: 0.9)
            }
            // Leaf glints and dark pockets.
            for y in 0..<h {
                for x in 0..<w {
                    let c = b[x, y]
                    guard c.isOpaque, Pal.leaf.contains(c) else { continue }
                    let hsh = Noise.hash(x, y, 33)
                    if hsh < 0.05, let i = Pal.leaf.firstIndex(of: c) { b[x, y] = Pal.leaf.at(i + 1) }
                    else if hsh > 0.96, let i = Pal.leaf.firstIndex(of: c) { b[x, y] = Pal.leaf.at(i - 2) }
                }
            }
            if fruit {
                for (k, c) in clumps.enumerated() where k != 0 {
                    let fx = Int(c.0 + (rng.double() - 0.5) * c.2)
                    let fy = Int(c.1 + rng.double() * c.2 * 0.5)
                    b[fx, fy] = Pal.gold.at(3)
                    b[fx + 1, fy] = Pal.gold.at(2)
                    b[fx, fy + 1] = Pal.orange.at(1)
                    b[fx + 1, fy + 1] = Pal.orange.at(1)
                    b[fx, fy - 1] = Pal.gold.at(5)
                }
            }
            b.outline(strength: 0.72)
            return Art(b, feetX: cx, feetY: foot + 1)
        }
    }

    // MARK: - Hive, hay, wheat, mushroom (price-only assets)

    /// 0...3 from the price over the average cost: losing, flat, up, up a lot.
    static func level(for ratio: Double) -> Int { ratio < 0.9 ? 0 : (ratio < 1.1 ? 1 : (ratio < 1.4 ? 2 : 3)) }

    /// Gold: a beehive. Honey boxes stack up as the price climbs, and jars of honey appear with a real gain.
    static func hive(level: Int) -> Art {
        cached("hive:\(level)") {
            let boxes = 1 + min(3, max(0, level))
            let w = 36, h = 16 + boxes * 8
            let b = PixelBuffer(w, h)
            let foot = h - 3
            b.block(8, foot - 3, 2, 4, Pal.wood, 2)
            b.block(18, foot - 3, 2, 4, Pal.wood, 2)
            b.block(5, foot - 5, 18, 2, Pal.wood, 3)
            var top = foot - 5
            for i in 0..<boxes {
                top -= 8
                b.block(6, top, 16, 8, Pal.straw, 3)
                for x in 7..<21 { b[x, top + 7] = Pal.straw.at(1) }
                if i == 0 {
                    b.rect(11, top + 5, 6, 1, Pal.ink)          // the bees' door
                    b.rect(10, top + 6, 8, 1, Pal.wood.at(3))   // landing board
                } else {
                    b.rect(12, top + 3, 4, 1, Pal.wood.at(1))   // handle slot
                }
            }
            b.block(4, top - 3, 20, 3, Pal.slate, 3)
            b.block(6, top - 5, 16, 2, Pal.slate, 4)
            if level >= 2 {
                for (k, x) in [26, 30].enumerated() where k == 0 || level >= 3 {
                    let y = foot - 6 + k
                    b.block(x, y, 5, 6 - k, Pal.gold, 3)
                    b.block(x, y - 2, 5, 2, Pal.wood, 3)
                    b[x + 1, y + 1] = Pal.gold.at(5)
                }
            }
            b.outline()
            return Art(b, feetX: 14, feetY: Double(foot) + 1)
        }
    }

    static func bee() -> Art {
        cached("bee") {
            let b = PixelBuffer(4, 3)
            b[1, 0] = Pal.petal
            b[2, 0] = Pal.petal
            b[0, 1] = Pal.ink
            b[1, 1] = Pal.yellow.at(3)
            b[2, 1] = Pal.ink
            b[3, 1] = Pal.yellow.at(3)
            return Art(b, feetX: 2, feetY: 2)
        }
    }

    /// Dollars: a haystack that stands taller when the exchange rate is up.
    static func hay(level: Int) -> Art {
        cached("hay:\(level)") {
            let ry = 8.0 + Double(max(0, min(3, level))) * 2.5
            let w = 36, h = Int(ry * 2) + 12
            let b = PixelBuffer(w, h)
            let cx = 18.0, foot = Double(h - 3)
            b.ball(cx, foot - ry * 0.82, 15, ry, Pal.straw, bias: 0.06)
            for y in Int(foot) + 1..<h { for x in 0..<w { b[x, y] = .clear } }
            // Loose strands catch the light or fall into shade.
            for i in 0..<70 {
                let x = Int(cx - 14 + Noise.hash(i, 0, 81) * 28)
                let y = Int(foot - Noise.hash(i, 1, 81) * ry * 1.7)
                guard b[x, y].isOpaque else { continue }
                let c = Pal.straw.at(Noise.hash(i, 2, 81) < 0.55 ? 4 : 1)
                b[x, y] = c
                if b[x, y + 1].isOpaque { b[x, y + 1] = c }
            }
            // Centre pole.
            let poleTop = Int(foot - ry * 1.82) - 4
            b.rect(Int(cx), poleTop, 1, 6, Pal.wood.at(3))
            b.rect(Int(cx) + 1, poleTop, 1, 6, Pal.wood.at(1))
            b.outline(strength: 0.68)
            return Art(b, feetX: cx, feetY: foot + 1)
        }
    }

    /// Commodities: a clump of wheat. Tall and golden in a good year, short and dull in a bad one.
    static func wheat(level: Int, variant: Int) -> Art {
        cached("wheat:\(level):\(variant)") {
            let lv = max(0, min(3, level))
            let tall = 11 + lv * 3
            let w = 24, h = tall + 8
            let b = PixelBuffer(w, h)
            let foot = h - 2
            let stalks = lv == 0 ? 6 : 10
            for i in 0..<stalks {
                let x = 2 + i * (w - 5) / max(1, stalks - 1) + (Noise.hash(i, variant, 82) > 0.5 ? 1 : 0)
                let top = foot - tall + Int(Noise.hash(i, variant, 83) * 4)
                let ear = lv == 0 ? 2 : 4 + lv / 2
                for y in (top + ear)...foot {
                    b[x, y] = lv == 0 ? Pal.straw.at(1) : (y > foot - 3 ? Pal.leaf.at(4) : Pal.straw.at(2))
                }
                for y in top..<(top + ear) {
                    b[x, y] = lv == 0 ? Pal.straw.at(2) : Pal.gold.at(y == top ? 4 : 3)
                    b[x + 1, y] = lv == 0 ? Pal.straw.at(1) : Pal.gold.at((y - top).isMultiple(of: 2) ? 2 : 3)
                }
            }
            b.outline(strength: 0.6)
            return Art(b, feetX: Double(w) / 2, feetY: Double(foot) + 1)
        }
    }

    /// Crypto: spotted mushrooms. Big and many when up, a single dull one when down.
    static func mushroom(level: Int, variant: Int) -> Art {
        cached("mushroom:\(level):\(variant)") {
            let lv = max(0, min(3, level))
            let scale = [0.72, 0.86, 1.0, 1.2][lv]
            let w = 44, h = 34
            let b = PixelBuffer(w, h)
            let foot = Double(h - 3)
            // (centre x, cap radius), back ones first so the big one overlaps them.
            var caps: [(Double, Double)] = [(22, 9.5)]
            if lv >= 1 { caps.insert((9, 5.5), at: 0) }
            if lv >= 2 { caps.insert((35, 6.5), at: 0) }
            let ramp = lv == 0 ? Pal.hen : Pal.red
            for (n, cap) in caps.enumerated() {
                let r = cap.1 * scale
                let cx = cap.0 + (variant == 1 ? 1 : 0)
                let stem = r * 1.15
                let capY = foot - stem
                b.block(Int(cx - r * 0.3), Int(capY), max(2, Int(r * 0.62)), Int(stem) + 1, Pal.egg, 3)
                b.ellipse(cx, capY, r, r * 0.74) { x, y, nx, ny in
                    guard ny < 0.28 else { return nil }
                    if ny > 0.1 { return Pal.egg.at(1) }   // gills under the cap
                    var l = 0.62 - 0.42 * (nx * 0.55 + ny * 0.9) - 0.25 * (nx * nx + ny * ny)
                    l += (Noise.bayer(x, y) - 0.5) * 0.14
                    if lv > 0, Noise.hash(x / 2, y / 2, 84 + n + variant * 7) < 0.17, ny < -0.05 { return Pal.white.at(4) }
                    return ramp.at(Int(l * Double(ramp.count)))
                }
            }
            b.outline(strength: 0.7)
            return Art(b, feetX: 22, feetY: foot + 1)
        }
    }

    static func well() -> Art {
        cached("well") {
            let b = PixelBuffer(36, 48)
            let cx = 18.0, topY = 30.0, rx = 12.5, ry = 5.5, wall = 11.0

            // Stone cylinder.
            for xi in Int(cx - rx)...Int(cx + rx) {
                let dx = (Double(xi) + 0.5 - cx) / rx
                guard abs(dx) <= 1 else { continue }
                let yTop = topY + ry * sqrt(1 - dx * dx)
                for yi in Int(yTop)...Int(yTop + wall) {
                    let ly = Double(yi) - yTop
                    let row = Int(ly / 3.4)
                    let brick = (xi + (row % 2) * 3) % 6 == 0 || ly.truncatingRemainder(dividingBy: 3.4) < 0.9
                    var i = 3 - (dx > 0.3 ? 1 : 0) - (dx > 0.75 ? 1 : 0) + (dx < -0.55 ? 1 : 0)
                    if Noise.hash(xi / 6, row, 41) < 0.3 { i -= 1 }
                    b[xi, yi] = brick ? Pal.stone.at(1) : Pal.stone.at(i)
                }
            }
            // Rim and water.
            b.ellipse(cx, topY, rx, ry) { x, y, nx, ny in Pal.stone.at(nx + ny < -0.3 ? 5 : 4) }
            b.ellipse(cx, topY + 0.3, rx - 2.6, ry - 1.6) { x, y, _, ny in Pal.water.at(ny < -0.3 ? 0 : 1) }
            b[Int(cx) - 3, Int(topY)] = Pal.water.at(4)

            // Posts, beam, rope, bucket.
            b.block(5, 9, 3, 23, Pal.wood, 3)
            b.block(28, 9, 3, 23, Pal.wood, 2)
            b.block(5, 12, 26, 2, Pal.wood, 3)
            for y in 14...22 { b[18, y] = Pal.straw.at(y.isMultiple(of: 2) ? 3 : 2) }
            b.block(15, 22, 7, 5, Pal.wood, 3)
            b.rect(15, 23, 7, 1, Pal.gold.at(2))

            // Little gable roof.
            b.polygon([P(1, 13), P(18, 2), P(35, 13), P(33, 15), P(18, 5), P(3, 15)]) { x, y in
                let left = x < 18
                var i = left ? 4 : 2
                if (y + (x / 4) % 2).isMultiple(of: 3) { i -= 1 }
                return Pal.roof.at(i)
            }
            b.outline()
            return Art(b, feetX: cx, feetY: topY + ry + wall)
        }
    }

    // MARK: - Animals (side view, facing right)

    enum Animal: String { case duck, hen, duckling }

    static func animal(_ kind: Animal, frame: Int) -> Art {
        cached("animal:\(kind.rawValue):\(frame)") {
            switch kind {
            case .duck: return duck(frame)
            case .hen: return hen(frame)
            case .duckling: return duckling(frame)
            }
        }
    }

    private static func duck(_ f: Int) -> Art {
        let b = PixelBuffer(24, 20)
        let lift = f == 1 ? 1 : 0
        // Tail
        b.polygon([P(2, 8), P(8, 9), P(8, 13), P(3, 12)]) { x, _ in Pal.white.at(x < 4 ? 4 : 3) }
        // Body and wing
        b.ball(11, 12.5 - Double(lift) * 0.5, 7.8, 4.8, Pal.white)
        b.ball(10, 12 - Double(lift) * 0.5, 4.8, 2.8, Pal.white, bias: -0.14)
        for x in 7...12 { b[x, 14 - lift] = Pal.white.at(1) }
        // Neck and head
        for y in 5...11 {
            b[15, y] = Pal.white.at(4)
            b[16, y] = Pal.white.at(3)
            b[17, y] = Pal.white.at(2)
        }
        b.ball(16.4, 5, 3.4, 3.2, Pal.white, bias: 0.05)
        // Beak and eye
        b.rect(19, 5, 3, 1, Pal.orange.at(3))
        b.rect(19, 6, 3, 1, Pal.orange.at(1))
        b[22, 5] = Pal.orange.at(2)
        b[17, 4] = Pal.ink
        // Feet
        let feet = f == 0 ? [9, 13] : [10, 12]
        for (k, x) in feet.enumerated() {
            let up = (f == 1 && k == 0) ? 1 : 0
            b[x, 16 - up] = Pal.orange.at(1)
            b.rect(x - 1, 17 - up, 3, 1, Pal.orange.at(2))
        }
        b.outline()
        return Art(b, feetX: 11, feetY: 18)
    }

    private static func hen(_ f: Int) -> Art {
        let b = PixelBuffer(22, 22)
        let lift = f == 1 ? 1 : 0
        // Tail plume
        b.ball(5, 9, 3.4, 4.6, Pal.hen, bias: -0.2)
        for (x, y) in [(3, 6), (4, 5), (5, 6), (6, 5)] { b[x, y] = Pal.hen.at(0) }
        // Body, wing
        b.ball(10.5, 13 - Double(lift) * 0.5, 6.8, 5.2, Pal.hen)
        b.ball(9.5, 13 - Double(lift) * 0.5, 4.2, 3, Pal.hen, bias: -0.12)
        for x in 7...12 { b[x, 15 - lift] = Pal.hen.at(1) }
        // Head
        b.ball(15, 7, 3.6, 3.8, Pal.hen, bias: 0.08)
        // Comb, wattle, beak, eye
        for (x, y) in [(13, 3), (14, 2), (15, 3), (16, 2), (17, 3)] { b[x, y] = Pal.red.at(3) }
        for x in 13...17 { b[x, 4] = Pal.red.at(2) }
        b[17, 10] = Pal.red.at(2)
        b[17, 11] = Pal.red.at(1)
        b[18, 7] = Pal.yellow.at(3)
        b[19, 7] = Pal.yellow.at(2)
        b[18, 8] = Pal.yellow.at(1)
        b[16, 6] = Pal.ink
        // Legs
        let legs = f == 0 ? [8, 12] : [9, 11]
        for (k, x) in legs.enumerated() {
            let up = (f == 1 && k == 0) ? 1 : 0
            b[x, 18 - up] = Pal.yellow.at(2)
            b.rect(x - 1, 19 - up, 3, 1, Pal.yellow.at(1))
        }
        b.outline()
        return Art(b, feetX: 10.5, feetY: 20)
    }

    private static func duckling(_ f: Int) -> Art {
        let b = PixelBuffer(14, 13)
        let lift = f == 1 ? 1 : 0
        b.ball(6, 7.5, 4.6, 3.3, Pal.yellow)
        b.ball(5.5, 7.5, 2.4, 1.6, Pal.yellow, bias: -0.15)
        b.ball(9, 4, 2.7, 2.6, Pal.yellow, bias: 0.05)
        b[11, 4] = Pal.orange.at(2)
        b[12, 4] = Pal.orange.at(3)
        b[10, 3] = Pal.ink
        b[5, 10 - lift] = Pal.orange.at(2)
        b[8, 10] = Pal.orange.at(2)
        b.outline()
        return Art(b, feetX: 6.5, feetY: 11)
    }

    // MARK: - Farmer

    enum Facing: Int { case down, up, side }

    /// 4-frame walk: 0 stand, 1 left step, 2 stand, 3 right step.
    static func farmer(_ facing: Facing, frame: Int) -> Art {
        cached("farmer:\(facing.rawValue):\(frame)") {
            let b = PixelBuffer(20, 30)
            let step = frame == 1 ? 1 : (frame == 3 ? -1 : 0)
            let bob = step == 0 ? 0 : 1
            let ox = 1

            switch facing {
            case .down, .up:
                let back = facing == .up
                // Legs and boots
                for leg in 0..<2 {
                    let lx = ox + (leg == 0 ? 6 : 10)
                    let up = (step == 1 && leg == 0) || (step == -1 && leg == 1) ? 1 : 0
                    let top = 20 + bob
                    b.block(lx, top, 3, 25 - top - up, Pal.denim, 2)
                    b.block(lx, 25 - up, 3, 2, Pal.wood, 1)
                }
                // Arms (behind torso edges)
                let swingL = step, swingR = -step
                b.block(ox + 4, 13 + bob - swingL, 2, 6, Pal.shirt, 2)
                b.block(ox + 13, 13 + bob - swingR, 2, 6, Pal.shirt, 1)
                b.block(ox + 4, 19 + bob - swingL, 2, 2, Pal.skin, 3)
                b.block(ox + 13, 19 + bob - swingR, 2, 2, Pal.skin, 2)
                // Torso: plaid shirt + overalls
                for y in (12 + bob)...(20 + bob) {
                    for x in (ox + 6)...(ox + 12) {
                        var i = 2
                        if (x - ox) % 3 == 0 || y % 3 == 0 { i = 1 }
                        if x == ox + 12 { i -= 1 }
                        if x == ox + 6 && i == 2 { i = 3 }
                        b[x, y] = Pal.shirt.at(i)
                    }
                }
                if back {
                    for k in 0..<6 {
                        b[ox + 7 + k, 13 + bob + k] = Pal.denim.at(3)
                        b[ox + 11 - k, 13 + bob + k] = Pal.denim.at(2)
                    }
                    b.block(ox + 6, 18 + bob, 7, 3, Pal.denim, 2)
                } else {
                    b.block(ox + 7, 15 + bob, 5, 6, Pal.denim, 2)
                    b.rect(ox + 8, 17 + bob, 3, 1, Pal.denim.at(1))
                    b[ox + 7, 13 + bob] = Pal.denim.at(3)
                    b[ox + 7, 14 + bob] = Pal.denim.at(3)
                    b[ox + 11, 13 + bob] = Pal.denim.at(2)
                    b[ox + 11, 14 + bob] = Pal.denim.at(2)
                    b[ox + 7, 15 + bob] = Pal.gold.at(4)
                    b[ox + 11, 15 + bob] = Pal.gold.at(3)
                }
                // Head
                b.rect(ox + 8, 11 + bob, 3, 1, Pal.skin.at(1))
                b.block(ox + 6, 5 + bob, 7, 6, Pal.skin, 3)
                b[ox + 6, 10 + bob] = .clear
                b[ox + 12, 10 + bob] = .clear
                if back {
                    b.block(ox + 6, 5 + bob, 7, 5, Pal.hair, 2)
                    b.rect(ox + 7, 10 + bob, 5, 1, Pal.hair.at(1))
                } else {
                    b.rect(ox + 6, 5 + bob, 7, 1, Pal.hair.at(1))
                    b[ox + 6, 6 + bob] = Pal.hair.at(1)
                    b[ox + 12, 6 + bob] = Pal.hair.at(1)
                    b[ox + 7, 8 + bob] = Pal.ink
                    b[ox + 11, 8 + bob] = Pal.ink
                    b[ox + 7, 9 + bob] = Pal.pink.alpha(200)
                    b[ox + 11, 9 + bob] = Pal.pink.alpha(200)
                    b[ox + 9, 9 + bob] = Pal.skin.at(2)
                    b.rect(ox + 8, 10 + bob, 3, 1, Pal.skin.at(1))
                }
                b[ox + 5, 8 + bob] = Pal.skin.at(2)
                b[ox + 13, 8 + bob] = Pal.skin.at(1)
                // Straw hat
                b.ball(Double(ox) + 9.5, 5.5 + Double(bob), 8.2, 2.1, Pal.straw, bias: 0.12)
                b.block(ox + 6, 1 + bob, 7, 4, Pal.straw, 3)
                b.rect(ox + 6, 4 + bob, 7, 1, Pal.red.at(2))
                for x in (ox + 6)...(ox + 12) where (x + bob).isMultiple(of: 2) { b[x, 2 + bob] = Pal.straw.at(4) }

            case .side:
                // Legs: scissor on steps
                let legs: [(Int, Int)] = step == 0 ? [(ox + 8, 0)] : [(ox + 6, 1), (ox + 10, 0)]
                for (lx, dark) in legs {
                    let top = 20 + bob
                    b.block(lx, top, 3, 25 - top, Pal.denim, 2 - dark)
                    b.block(lx, 25, 4, 2, Pal.wood, 1 - dark)
                }
                // Torso
                b.block(ox + 6, 12 + bob, 7, 9, Pal.shirt, 2)
                b.block(ox + 8, 15 + bob, 5, 6, Pal.denim, 2)
                b[ox + 9, 13 + bob] = Pal.denim.at(3)
                b[ox + 9, 14 + bob] = Pal.denim.at(3)
                // Near arm swings
                b.block(ox + 9 + step, 13 + bob, 2, 6, Pal.shirt, 3)
                b.block(ox + 9 + step, 19 + bob, 2, 2, Pal.skin, 3)
                // Head
                b.rect(ox + 9, 11 + bob, 2, 1, Pal.skin.at(1))
                b.block(ox + 7, 5 + bob, 7, 6, Pal.skin, 3)
                b.block(ox + 7, 5 + bob, 3, 4, Pal.hair, 2)
                b[ox + 14, 8 + bob] = Pal.skin.at(3)
                b[ox + 12, 7 + bob] = Pal.ink
                b[ox + 12, 9 + bob] = Pal.pink.alpha(200)
                b[ox + 9, 8 + bob] = Pal.skin.at(2)
                b[ox + 13, 10 + bob] = Pal.skin.at(1)
                // Hat
                b.ball(Double(ox) + 10.5, 5.5 + Double(bob), 8, 2.1, Pal.straw, bias: 0.12)
                b.block(ox + 7, 1 + bob, 7, 4, Pal.straw, 3)
                b.rect(ox + 7, 4 + bob, 7, 1, Pal.red.at(2))
            }
            b.outline()
            return Art(b, feetX: Double(ox) + 9.5, feetY: 27)
        }
    }

    // MARK: - Buildings

    struct BuildingArt {
        var art: Art
        /// Offsets from the anchor in art px (x right, y up).
        var chimney: CGPoint?
        var windows: [CGPoint]
    }

    private struct Proj {
        var ox: Double
        var oy: Double
        func p(_ gx: Double, _ gy: Double, _ z: Double) -> CGPoint {
            CGPoint(x: ox + (gx - gy) * IsoArt.halfW, y: oy + (gx + gy) * IsoArt.halfH - z)
        }
    }

    private static var buildingCache: [String: BuildingArt] = [:]

    static func building(_ kind: FarmLayout.BuildingKind, w: Double, d: Double) -> BuildingArt {
        let key = "\(kind):\(w):\(d)"
        if let cached = buildingCache[key] { return cached }
        let result: BuildingArt
        switch kind {
        case .house: result = box(w: w, d: d, wall: 24, rise: 20, overhang: 0.3, house: true)
        case .barn: result = box(w: w, d: d, wall: 28, rise: 22, overhang: 0.25, house: false)
        case .board: result = board(w: w, d: d)
        }
        buildingCache[key] = result
        return result
    }

    /// A walled box with a gable roof whose ridge runs along gx.
    private static func box(w: Double, d: Double, wall H: Double, rise R: Double, overhang ov: Double, house: Bool) -> BuildingArt {
        let ox = (d + 2 * ov) * halfW + 3
        let oy = H + R + 6 - (d / 2 - ov) * halfH + (house ? 8 : 0)
        let width = Int(ceil((w + d + 4 * ov) * halfW)) + 8
        let height = Int(ceil(oy + (w + d) * halfH)) + 4
        let b = PixelBuffer(width, height)
        let pr = Proj(ox: ox, oy: oy)
        let s = d / 2 + ov

        let wallRamp = house ? Pal.plaster : Pal.barnRed
        let roofRamp = house ? Pal.roof : Pal.slate

        func leftWall(_ u: Double, _ z: Double, _ x: Int, _ y: Int, shade: Int) -> RGBA {
            let dither = Noise.bayer(x, y) - 0.5
            if house {
                // Windows
                for wx in [0.45, w - 1.25] where u > wx && u < wx + 0.8 && z > 9 && z < 20 {
                    let fu = (u - wx) / 0.8, fz = (z - 9) / 11
                    if fu < 0.12 || fu > 0.88 || fz < 0.12 || fz > 0.88 { return Pal.plaster.at(4 - shade) }
                    if abs(fu - 0.5) < 0.07 || abs(fz - 0.5) < 0.06 { return Pal.plaster.at(3 - shade) }
                    let glint = (Int(u * 16) - Int(z)).quotientAndRemainder(dividingBy: 7).remainder
                    return Pal.glass.at((glint == 0 || glint == 1 ? 3 : (fz > 0.5 ? 2 : 1)) - shade)
                }
                // Flower boxes
                for wx in [0.45, w - 1.25] where u > wx - 0.06 && u < wx + 0.86 && z > 6 && z < 9 {
                    if z > 8 && Noise.hash(Int(u * 16), 0, 7) < 0.6 {
                        return [Pal.pink, Pal.bloom, Pal.red.at(3)][Int(Noise.hash(Int(u * 16), 1, 7) * 3) % 3]
                    }
                    return Pal.wood.at(z > 7.5 ? 2 : 1)
                }
                // Door
                let dl = w / 2 - 0.35, dr = w / 2 + 0.35
                if u > dl && u < dr && z < 18 {
                    if u - dl < 0.07 || dr - u < 0.07 || z > 16.5 { return Pal.wood.at(1) }
                    if abs(u - (dr - 0.14)) < 0.05 && abs(z - 8) < 1 { return Pal.gold.at(4) }
                    return Pal.wood.at((Int((u - dl) * 16) % 3 == 0 ? 2 : 3) - shade)
                }
                // Timber frame
                let beams = [0.0, w, dl - 0.12, dr + 0.12]
                if z < 2.5 || z > H - 3 || beams.contains(where: { abs(u - $0) < 0.1 }) {
                    return Pal.wood.at((z > H - 3 ? 2 : 3) - shade)
                }
                var i = 3 + (dither > 0.3 ? 1 : 0) - (z < 5 ? 1 : 0)
                if Noise.hash(x, y, 13) < 0.06 { i -= 1 }
                return Pal.plaster.at(i - shade)
            } else {
                // Barn door with white X
                let dl = w / 2 - 0.8, dr = w / 2 + 0.8
                if u > dl && u < dr && z < 22 {
                    let fu = (u - dl) / (dr - dl), fz = z / 22
                    if fu < 0.06 || fu > 0.94 || fz > 0.93 || abs(fu - 0.5) < 0.03 { return Pal.plaster.at(4 - shade) }
                    let half = fu < 0.5 ? fu * 2 : (fu - 0.5) * 2
                    if abs(half - fz) < 0.09 || abs(half - (1 - fz)) < 0.09 { return Pal.plaster.at(3 - shade) }
                    return Pal.barnRed.at(1 - shade)
                }
                if u < 0.08 || u > w - 0.08 || z > H - 2.5 { return Pal.plaster.at(4 - shade) }
                var i = 3
                if (u * 5).truncatingRemainder(dividingBy: 1) < 0.12 { i = 1 }
                if Noise.hash(Int(u * 5), y / 4, 17) < 0.15 { i -= 1 }
                if dither > 0.38 { i += 1 }
                return Pal.barnRed.at(i - shade)
            }
        }

        func rightWall(_ u: Double, _ z: Double, _ x: Int, _ y: Int) -> RGBA {
            let shade = 1
            if z > H {
                // Gable
                if !house && abs(u - d / 2) < 0.38 && z > H + 3 && z < H + 13 {
                    if z < H + 5 { return Pal.straw.at(3) }
                    return Pal.soil.at(0)
                }
                if house && abs(u - d / 2) < 0.22 && abs(z - H - 8) < 3 { return Pal.wood.at(1) }
                return wallRamp.at((house ? 3 : 2) - shade + (Noise.bayer(x, y) > 0.8 ? 1 : 0))
            }
            if house {
                if u > d / 2 - 0.4 && u < d / 2 + 0.4 && z > 9 && z < 20 {
                    let fu = (u - d / 2 + 0.4) / 0.8, fz = (z - 9) / 11
                    if fu < 0.12 || fu > 0.88 || fz < 0.12 || fz > 0.88 { return Pal.plaster.at(3) }
                    return Pal.glass.at(fz > 0.5 ? 1 : 2)
                }
                if z < 2.5 || z > H - 3 || abs(u) < 0.1 || abs(u - d) < 0.1 { return Pal.wood.at(2) }
                return Pal.plaster.at(2 + (Noise.bayer(x, y) > 0.75 ? 1 : 0))
            }
            if abs(u - d / 2) < 0.42 && z > 12 && z < 21 {
                let fu = (u - d / 2 + 0.42) / 0.84
                if fu < 0.14 || fu > 0.86 || z < 13 || z > 20 { return Pal.plaster.at(3) }
                return z < 15 ? Pal.straw.at(2) : Pal.soil.at(0)
            }
            return leftWall(u, z, x, y, shade: 1)
        }

        func roof(_ t: Double, _ gx: Double, back: Bool, _ x: Int, _ y: Int) -> RGBA {
            let rows = max(4, Int(R / 3.6))
            let rt = t * Double(rows)
            let row = Int(rt)
            let fr = rt - floor(rt)
            var i = back ? 2 : 4
            if fr < 0.24 { i -= 1 }
            let along = gx * 3 + Double(row % 2) * 0.5
            if along - floor(along) < 0.1 { i -= 1 }
            let hsh = Noise.hash(row, Int(floor(along)), 91)
            if hsh > 0.82 { i += 1 } else if hsh < 0.12 { i -= 1 }
            if t > 0.92 { i = back ? 3 : 5 }
            if t < 0.07 { i = back ? 0 : 1 }
            if Noise.bayer(x, y) > 0.9 { i += 1 }
            return roofRamp.at(i)
        }

        // Back roof plane
        b.polygon([pr.p(-ov, -ov, H), pr.p(w + ov, -ov, H), pr.p(w + ov, d / 2, H + R), pr.p(-ov, d / 2, H + R)]) { x, y in
            let a = (Double(x) + 0.5 - ox) / halfW
            let gy = (Double(y) + 0.5 - oy + H + R * ov / s - 8 * a) / (16 - R / s)
            return roof((gy + ov) / s, gy + a, back: true, x, y)
        }
        // Right wall + gable
        b.polygon([pr.p(w, 0, 0), pr.p(w, d, 0), pr.p(w, d, H), pr.p(w, d / 2, H + R), pr.p(w, 0, H)]) { x, y in
            let u = w - (Double(x) + 0.5 - ox) / halfW
            let z = oy + (w + u) * halfH - (Double(y) + 0.5)
            return rightWall(u, z, x, y)
        }
        // Left (front) wall
        b.polygon([pr.p(0, d, 0), pr.p(w, d, 0), pr.p(w, d, H), pr.p(0, d, H)]) { x, y in
            let u = (Double(x) + 0.5 - ox) / halfW + d
            let z = oy + (u + d) * halfH - (Double(y) + 0.5)
            return leftWall(u, z, x, y, shade: 0)
        }
        // Front roof plane
        b.polygon([pr.p(-ov, d + ov, H - 1), pr.p(w + ov, d + ov, H - 1), pr.p(w + ov, d / 2, H + R), pr.p(-ov, d / 2, H + R)]) { x, y in
            let a = (Double(x) + 0.5 - ox) / halfW
            let gy = (Double(y) + 0.5 - oy + H + R * (d + ov) / s - 8 * a) / (16 + R / s)
            return roof((d + ov - gy) / s, gy + a, back: false, x, y)
        }

        var chimney: CGPoint?
        if house {
            let base = pr.p(w * 0.7, d * 0.28, H + R * 0.6)
            let cx = Int(base.x), top = Int(base.y) - 14
            for y in top...Int(base.y) {
                for x in (cx - 3)...(cx + 3) {
                    let brick = (y - top) % 3 == 0 || (x + ((y - top) / 3) % 2 * 2) % 4 == 0
                    b[x, y] = brick ? Pal.stone.at(1) : Pal.stone.at(x < cx ? 4 : 2)
                }
            }
            b.rect(cx - 4, top - 1, 9, 2, Pal.stone.at(3))
            chimney = CGPoint(x: Double(cx) - ox, y: oy - Double(top - 2))
        }

        b.outline(strength: 0.65)

        let winZ = 15.0
        var windows: [CGPoint] = []
        if house {
            for wx in [0.85, w - 0.85] {
                let p = pr.p(wx, d, winZ)
                windows.append(CGPoint(x: p.x - ox, y: oy - p.y))
            }
        } else {
            let p = pr.p(w / 2, d, 10)
            windows.append(CGPoint(x: p.x - ox, y: oy - p.y))
        }
        return BuildingArt(art: Art(b, feetX: ox, feetY: oy), chimney: chimney, windows: windows)
    }

    /// The future-farm notice board: two posts, a framed paper with a rising chart, a little roof.
    private static func board(w: Double, d: Double) -> BuildingArt {
        let ox = d * halfW + 4
        let oy = 44.0
        let width = Int(ceil((w + d) * halfW)) + 10
        let height = Int(ceil(oy + (w + d) * halfH)) + 4
        let b = PixelBuffer(width, height)
        let pr = Proj(ox: ox, oy: oy)
        let plane = d / 2

        for u in [0.18, w - 0.18] {
            let foot = pr.p(u, plane, 0)
            b.block(Int(foot.x) - 1, Int(foot.y) - 34, 3, 34, Pal.wood, u < 1 ? 3 : 2)
        }
        b.polygon([pr.p(0, plane, 10), pr.p(w, plane, 10), pr.p(w, plane, 34), pr.p(0, plane, 34)]) { x, y in
            let u = (Double(x) + 0.5 - ox) / halfW + plane
            let z = oy + (u + plane) * halfH - (Double(y) + 0.5)
            if u < 0.12 || u > w - 0.12 || z < 12 || z > 32 { return Pal.wood.at(z > 32 ? 4 : 3) }
            if u > 0.3 && u < 0.55 && z > 26 && z < 30.5 { return Pal.yellow.at(3) }
            if u > w - 0.55 && u < w - 0.3 && z > 26.5 && z < 30.5 { return Pal.pink }
            let line = 15 + (u / w) * 10 + sin(u * 6) * 1.2
            if abs(z - line) < 0.9 { return Pal.leaf.at(4) }
            if z < line && z > 14 && Noise.bayer(x, y) > 0.55 { return Pal.leaf.at(7) }
            if Int(u * 8) % 2 == 0 && abs(z - 20) < 0.4 { return Pal.paper.at(1) }
            return Pal.paper.at(Noise.bayer(x, y) > 0.85 ? 3 : 2)
        }
        b.polygon([pr.p(-0.15, plane + 0.25, 34), pr.p(w + 0.15, plane + 0.25, 34),
                   pr.p(w + 0.15, plane - 0.15, 39), pr.p(-0.15, plane - 0.15, 39)]) { x, y in
            Pal.roof.at(Noise.bayer(x, y) > 0.5 ? 3 : 2)
        }
        b.outline()
        return BuildingArt(art: Art(b, feetX: ox, feetY: oy), chimney: nil, windows: [])
    }

    /// A small puffy cloud that hangs over a pen when the price is below the average cost.
    static func cloud(dark: Bool) -> Art {
        cached("cloud:\(dark)") {
            let b = PixelBuffer(46, 22)
            let ramp: Ramp = dark ? [RGBA(0x8A8FA8), RGBA(0xADB1C5), RGBA(0xCFD2E0), RGBA(0xECEEF5)]
                                  : [RGBA(0xA7ABC4), RGBA(0xCDD0E0), RGBA(0xEEF0F7), RGBA(0xFFFFFF)]
            b.ball(13, 13, 10, 7, ramp, bias: -0.05)
            b.ball(31, 13, 11, 7.5, ramp, bias: -0.05)
            b.ball(22, 9, 12, 8, ramp)
            b.rect(6, 16, 34, 3, ramp.at(1))
            b.outline(strength: 0.5)
            return Art(b, feetX: 23, feetY: 20)
        }
    }

    static func raindrop() -> Art {
        cached("raindrop") {
            let b = PixelBuffer(2, 7)
            for y in 0..<7 { b[y < 4 ? 1 : 0, y] = Pal.water.at(y < 2 ? 5 : 4).alpha(y < 2 ? 150 : 230) }
            return Art(b, feetX: 1, feetY: 7)
        }
    }

    static func lotSign() -> Art {
        cached("lotsign") {
            let b = PixelBuffer(20, 26)
            b.block(9, 10, 3, 15, Pal.wood, 3)
            b.block(2, 3, 16, 11, Pal.wood, 3)
            b.rect(3, 4, 14, 1, Pal.wood.at(5))
            b.rect(9, 5, 2, 7, Pal.plaster.at(4))
            b.rect(6, 8, 8, 2, Pal.plaster.at(4))
            b.rect(11, 6, 1, 6, Pal.plaster.at(2))
            b.outline()
            return Art(b, feetX: 10.5, feetY: 25)
        }
    }
}

import SwiftUI

/// A pixel-art sprite built from strings. Each color becomes one unit-square Path,
/// so drawing is crisp at any scale (no image interpolation involved).
final class Sprite {
    let width: Int
    let height: Int
    private let layers: [(color: Color, path: Path)]
    private let flippedLayers: [(color: Color, path: Path)]

    init(_ rows: [String]) {
        let w = rows.map { $0.count }.max() ?? 0
        var normal: [Character: Path] = [:]
        var flipped: [Character: Path] = [:]
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where Palette.sprite[ch] != nil {
                normal[ch, default: Path()].addRect(CGRect(x: x, y: y, width: 1, height: 1))
                flipped[ch, default: Path()].addRect(CGRect(x: w - 1 - x, y: y, width: 1, height: 1))
            }
        }
        width = w
        height = rows.count
        layers = normal.map { (color: Palette.sprite[$0.key] ?? .clear, path: $0.value) }
        flippedLayers = flipped.map { (color: Palette.sprite[$0.key] ?? .clear, path: $0.value) }
    }

    /// Draws the sprite with its top-left corner at grid cell (x, y).
    func draw(in ctx: GraphicsContext, x: Int, y: Int, pixel p: CGFloat,
              flipped: Bool = false, opacity: Double = 1) {
        let transform = CGAffineTransform(a: p, b: 0, c: 0, d: p,
                                          tx: CGFloat(x) * p, ty: CGFloat(y) * p)
        var c = ctx
        c.opacity = opacity
        for layer in (flipped ? flippedLayers : layers) {
            c.fill(layer.path.applying(transform), with: .color(layer.color))
        }
    }
}

/// Small deterministic PRNG (SplitMix64) so backgrounds look the same on every render.
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func double() -> Double { Double(next() >> 11) / Double(UInt64(1) << 53) }

    mutating func int(_ upper: Int) -> Int {
        upper <= 0 ? 0 : Int(next() % UInt64(upper))
    }
}

import Foundation
import CoreGraphics

/// Isometric farm map in grid units (1 = one 32×16 tile).
/// +gx runs down-right on screen, +gy runs down-left, so (gx + gy) is depth.
struct FarmLayout {
    enum Floor: String { case duck, chicken, tree, hive, hay, wheat, mushroom, well, lot }
    enum BuildingKind { case house, barn, board }

    struct Pen {
        var x: Double
        var y: Double
        var size: Double
        var floor: Floor
        var rect: CGRect { CGRect(x: x, y: y, width: size, height: size) }
        var pond: (cx: Double, cy: Double, rx: Double, ry: Double) {
            (x + size * 0.36, y + size * 0.4, size * 0.26, size * 0.22)
        }
        var gate: (from: Double, to: Double) { (x + size / 2 - 1, x + size / 2 + 1) }
    }

    struct Building {
        var kind: BuildingKind
        var x: Double
        var y: Double
        var w: Double
        var d: Double
        var rect: CGRect { CGRect(x: x, y: y, width: w, height: d) }
    }

    static let penSize = 6.0
    static let gap = 3.0
    static let margin = 2.0
    static let buildingBand = 9.0

    let gw: Double
    let gh: Double
    let columns: Int
    let pens: [Pen]
    let buildings: [Building]
    let lanes: [CGRect]
    let key: String

    private static func size(columns c: Int, slots: Int) -> (w: Double, h: Double) {
        let rows = max(1, (slots + c - 1) / c)
        return (margin * 2 + Double(c) * penSize + Double(c - 1) * gap,
                buildingBand + Double(rows) * (penSize + gap) + 1)
    }

    init(floors: [Floor]) {
        let p = Self.penSize, g = Self.gap, m = Self.margin
        // Pick the column count that keeps the island closest to square, so it never becomes a long strip.
        let slots = max(1, floors.count)
        let maxCols = max(2, min(5, slots))
        let cols = (2...maxCols).min { a, b in
            let sa = Self.size(columns: a, slots: slots), sb = Self.size(columns: b, slots: slots)
            return abs(sa.w - sa.h) < abs(sb.w - sb.h)
        } ?? 2
        columns = cols
        let rows = max(1, (slots + cols - 1) / cols)
        (gw, gh) = Self.size(columns: cols, slots: slots)
        let penStart = Self.buildingBand

        pens = floors.enumerated().map { i, floor in
            Pen(x: m + Double(i % cols) * (p + g), y: penStart + Double(i / cols) * (p + g), size: p, floor: floor)
        }

        // Buildings sit together around the middle of the top band.
        let shift = (gw - 19) / 2
        buildings = [
            Building(kind: .house, x: 1.6 + shift, y: 1.4, w: 4, d: 3),
            Building(kind: .barn, x: 7.6 + shift, y: 1.0, w: 4, d: 3.6),
            Building(kind: .board, x: 14.0 + shift, y: 3.4, w: 2.2, d: 0.5),
        ]

        var lanes: [CGRect] = [CGRect(x: 0.7, y: 5.4, width: gw - 1.4, height: 3.0)]
        for c in 0..<(cols - 1) {
            let x = m + Double(c + 1) * p + Double(c) * g
            lanes.append(CGRect(x: x + 0.35, y: 5.4, width: g - 0.7, height: gh - 6.2))
        }
        for r in 0..<rows {
            let y = penStart + Double(r) * (p + g) + p + 0.3
            lanes.append(CGRect(x: 0.7, y: y, width: gw - 1.4, height: g - 0.6))
        }
        self.lanes = lanes
        key = "\(cols)|" + floors.map(\.rawValue).joined(separator: ",")
    }

    var spawn: (gx: Double, gy: Double) { (gw / 2, 6.9) }

    func pen(at gx: Double, _ gy: Double) -> Pen? {
        pens.first { gx >= $0.x && gy >= $0.y && gx < $0.x + $0.size && gy < $0.y + $0.size }
    }

    /// Signed depth inside the nearest lane (grid units), or nil when not on a lane.
    func laneDepth(_ gx: Double, _ gy: Double) -> Double? {
        var best: Double?
        for r in lanes where r.contains(CGPoint(x: gx, y: gy)) {
            let d = min(gx - r.minX, r.maxX - gx, gy - r.minY, r.maxY - gy)
            best = max(best ?? 0, d)
        }
        return best
    }

    func isOpenGrass(_ gx: Double, _ gy: Double) -> Bool {
        guard gx > 0.6, gy > 0.6, gx < gw - 0.6, gy < gh - 0.6 else { return false }
        if pen(at: gx, gy) != nil { return false }
        if pens.contains(where: { $0.rect.insetBy(dx: -0.6, dy: -0.6).contains(CGPoint(x: gx, y: gy)) }) { return false }
        if buildings.contains(where: { $0.rect.insetBy(dx: -0.7, dy: -0.9).contains(CGPoint(x: gx, y: gy)) }) { return false }
        if laneDepth(gx, gy) != nil { return false }
        return true
    }
}

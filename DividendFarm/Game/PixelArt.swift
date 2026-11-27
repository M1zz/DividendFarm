import UIKit
import SpriteKit

// MARK: - Color

struct RGBA: Equatable {
    var r: UInt8
    var g: UInt8
    var b: UInt8
    var a: UInt8

    init(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }

    init(_ hex: UInt32, a: UInt8 = 255) {
        r = UInt8((hex >> 16) & 0xFF)
        g = UInt8((hex >> 8) & 0xFF)
        b = UInt8(hex & 0xFF)
        self.a = a
    }

    static let clear = RGBA(r: 0, g: 0, b: 0, a: 0)

    var isOpaque: Bool { a > 127 }

    func mix(_ o: RGBA, _ t: Double) -> RGBA {
        func m(_ x: UInt8, _ y: UInt8) -> UInt8 { UInt8(max(0, min(255, Double(x) + (Double(y) - Double(x)) * t))) }
        return RGBA(r: m(r, o.r), g: m(g, o.g), b: m(b, o.b), a: m(a, o.a))
    }

    /// Darkens toward a cool purple so shadows never go muddy grey.
    func shaded(_ t: Double) -> RGBA { mix(RGBA(0x1A1430, a: a), t) }

    func alpha(_ value: UInt8) -> RGBA { RGBA(r: r, g: g, b: b, a: value) }
}

typealias Ramp = [RGBA]

extension Array where Element == RGBA {
    /// Clamped ramp lookup: 0 = darkest.
    func at(_ i: Int) -> RGBA { self[Swift.max(0, Swift.min(count - 1, i))] }
}

/// Hand-tuned color ramps (dark → light). Light comes from the top-left everywhere.
enum Pal {
    static func ramp(_ hexes: UInt32...) -> Ramp { hexes.map { RGBA($0) } }

    static let ink = RGBA(0x1F1A2E)
    static let grass = ramp(0x1D4429, 0x285C31, 0x37783A, 0x4E9443, 0x6DB052, 0x95CC66)
    static let lush = ramp(0x24552E, 0x31703A, 0x438C43, 0x5EA74E, 0x82C25D, 0xADDB76)
    static let dirt = ramp(0x47301F, 0x664429, 0x875C38, 0xA77A4C, 0xC69B65, 0xDDBB85)
    static let soil = ramp(0x23160F, 0x362117, 0x4B2F20, 0x63402A, 0x7A5236)
    static let sand = ramp(0x8A6A43, 0xAE8A58, 0xCCA872, 0xE3C690, 0xF2DFB0)
    static let water = ramp(0x173062, 0x1F4A8C, 0x2A68B2, 0x4189D2, 0x6FB2E6, 0xB4E2F8)
    static let stone = ramp(0x302D3B, 0x494659, 0x656379, 0x858399, 0xA9A8BC, 0xCFCEDC)
    static let wood = ramp(0x2C1B12, 0x4A2E1E, 0x6A452C, 0x8D603C, 0xB1804F, 0xCFA26C)
    static let roof = ramp(0x461722, 0x6E2230, 0x99313F, 0xC44A4B, 0xE57360, 0xF59C82)
    static let slate = ramp(0x232638, 0x323750, 0x454C69, 0x5D6684, 0x7B85A2)
    static let plaster = ramp(0x8A7D6E, 0xB3A690, 0xD6CAB0, 0xEEE4CC, 0xFBF5E6)
    static let barnRed = ramp(0x4A1418, 0x701E24, 0x962B2E, 0xBA3D3A, 0xD65A4C)
    static let white = ramp(0x6A6F8C, 0x989FBA, 0xC6CCDF, 0xE8ECF4, 0xFFFFFF)
    static let hen = ramp(0x4E2A18, 0x7A4024, 0xA65C32, 0xCC7E45, 0xE6A462, 0xF5C98A)
    static let yellow = ramp(0x7A5216, 0xB47F26, 0xE2AE3A, 0xF6D266, 0xFFEFA6)
    static let orange = ramp(0x84351A, 0xC25B22, 0xEC8636, 0xFFB45E)
    static let red = ramp(0x681824, 0xA02638, 0xD24048, 0xF07466)
    static let skin = ramp(0x744031, 0xA9684D, 0xDC9C78, 0xF6C59F, 0xFFDDBE)
    static let denim = ramp(0x18203F, 0x25366A, 0x354F96, 0x4C6DBC, 0x7092DA)
    static let shirt = ramp(0x5E1A22, 0x8E2A2E, 0xBF433C, 0xE06A55)
    static let hair = ramp(0x2A170F, 0x4A2A18, 0x6B4024)
    static let leaf = ramp(0x10291F, 0x183F2B, 0x225834, 0x31723B, 0x478E41, 0x67AA4C, 0x92C95E, 0xBEE27E)
    static let bark = ramp(0x24160F, 0x3D2619, 0x583723, 0x734A30, 0x8F6040)
    static let straw = ramp(0x5E431A, 0x8A6526, 0xB68B38, 0xDDB455, 0xF2D684)
    static let egg = ramp(0x8E7754, 0xC2AC82, 0xE6D6B2, 0xFAF0D8, 0xFFFBF0)
    static let gold = ramp(0x5E3E0C, 0x9C6A18, 0xD69E2E, 0xF7CB52, 0xFFEB9A, 0xFFFBE0)
    static let glass = ramp(0x1A2E48, 0x2D5680, 0x4F86B4, 0x8DC2E6, 0xD4EEFA)
    static let paper = ramp(0xB8A684, 0xDCCDA8, 0xF2E7CB, 0xFFF9EA)
    static let pink = RGBA(0xF08DAA)
    static let violet = RGBA(0xA98BE6)
    static let bloom = RGBA(0xFFE066)
    static let petal = RGBA(0xF7F5FF)
    static let sky = RGBA(0x9BD6EE)
}

// MARK: - Noise

enum Noise {
    static func hash(_ x: Int, _ y: Int, _ seed: Int = 0) -> Double {
        var h = UInt64(bitPattern: Int64(x &* 374_761_393 &+ y &* 668_265_263 &+ seed &* 1_442_695_041))
        h = (h ^ (h >> 13)) &* 1_274_126_177
        h ^= h >> 16
        return Double(h & 0xFF_FFFF) / Double(0xFF_FFFF)
    }

    /// Smooth value noise, 0...1.
    static func value(_ x: Double, _ y: Double, _ seed: Int) -> Double {
        let xi = Int(floor(x)), yi = Int(floor(y))
        let fx = x - floor(x), fy = y - floor(y)
        let sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy)
        let a = hash(xi, yi, seed), b = hash(xi + 1, yi, seed)
        let c = hash(xi, yi + 1, seed), d = hash(xi + 1, yi + 1, seed)
        return (a + (b - a) * sx) * (1 - sy) + (c + (d - c) * sx) * sy
    }

    static func fbm(_ x: Double, _ y: Double, _ seed: Int) -> Double {
        value(x, y, seed) * 0.6 + value(x * 2.1, y * 2.1, seed + 17) * 0.3 + value(x * 4.3, y * 4.3, seed + 31) * 0.1
    }

    private static let bayer4: [Double] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map { ($0 + 0.5) / 16 }

    /// Ordered-dither threshold, 0...1.
    static func bayer(_ x: Int, _ y: Int) -> Double { bayer4[(y & 3) * 4 + (x & 3)] }
}

// MARK: - Pixel buffer

/// A small RGBA canvas at art resolution (1 texel = 1 art pixel).
final class PixelBuffer {
    let width: Int
    let height: Int
    var data: [RGBA]

    init(_ width: Int, _ height: Int) {
        self.width = width
        self.height = height
        data = Array(repeating: .clear, count: width * height)
    }

    @inline(__always) func inside(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < width && y < height }

    subscript(x: Int, y: Int) -> RGBA {
        get { inside(x, y) ? data[y * width + x] : .clear }
        set { if inside(x, y) { data[y * width + x] = newValue } }
    }

    /// Alpha-over.
    func blend(_ x: Int, _ y: Int, _ c: RGBA) {
        guard inside(x, y), c.a > 0 else { return }
        if c.a == 255 { data[y * width + x] = c; return }
        let dst = data[y * width + x]
        if dst.a == 0 { data[y * width + x] = c; return }
        let t = Double(c.a) / 255
        var out = dst.mix(c, t)
        out.a = UInt8(min(255, Double(dst.a) + Double(c.a) * (1 - Double(dst.a) / 255)))
        data[y * width + x] = out
    }

    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGBA) {
        guard w > 0, h > 0 else { return }
        for yy in y..<(y + h) { for xx in x..<(x + w) { blend(xx, yy, c) } }
    }

    /// Rect with a top-left light edge and bottom-right shade, like a lit block.
    func block(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ ramp: Ramp, _ mid: Int) {
        guard w > 0, h > 0 else { return }
        for yy in y..<(y + h) {
            for xx in x..<(x + w) {
                var i = mid
                if xx == x + w - 1 && w > 1 { i -= 1 }
                if yy == y + h - 1 && h > 2 { i -= 1 }
                if (yy == y || xx == x) && w > 2 { i += 1 }
                self[xx, yy] = ramp.at(i)
            }
        }
    }

    func polygon(_ pts: [CGPoint], shader: (Int, Int) -> RGBA?) {
        guard pts.count >= 3 else { return }
        let minX = max(0, Int(floor(pts.map(\.x).min()!)))
        let maxX = min(width - 1, Int(ceil(pts.map(\.x).max()!)))
        let minY = max(0, Int(floor(pts.map(\.y).min()!)))
        let maxY = min(height - 1, Int(ceil(pts.map(\.y).max()!)))
        guard minX <= maxX, minY <= maxY else { return }
        for y in minY...maxY {
            let py = Double(y) + 0.5
            for x in minX...maxX {
                let px = Double(x) + 0.5
                var inside = false
                var j = pts.count - 1
                for i in 0..<pts.count {
                    let a = pts[i], b = pts[j]
                    if (a.y > py) != (b.y > py) {
                        let cross = (b.x - a.x) * (py - a.y) / (b.y - a.y) + a.x
                        if px < cross { inside.toggle() }
                    }
                    j = i
                }
                if inside, let c = shader(x, y) { blend(x, y, c) }
            }
        }
    }

    /// Calls `shader` with the pixel and its normalized ellipse coordinates (-1...1).
    func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double,
                 shader: (Int, Int, Double, Double) -> RGBA?) {
        let minX = Int(floor(cx - rx)), maxX = Int(ceil(cx + rx))
        let minY = Int(floor(cy - ry)), maxY = Int(ceil(cy + ry))
        for y in minY...maxY {
            for x in minX...maxX {
                let nx = (Double(x) + 0.5 - cx) / rx
                let ny = (Double(y) + 0.5 - cy) / ry
                if nx * nx + ny * ny <= 1, let c = shader(x, y, nx, ny) { blend(x, y, c) }
            }
        }
    }

    /// A lit sphere-ish blob: top-left bright, rim and underside dark, ordered dithering between steps.
    func ball(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ ramp: Ramp,
              bias: Double = 0, dither: Double = 0.7) {
        ellipse(cx, cy, rx, ry) { x, y, nx, ny in
            let rim = nx * nx + ny * ny
            var l = 0.62 - 0.42 * (nx * 0.55 + ny * 0.8) - 0.28 * rim + bias
            l += (Noise.bayer(x, y) - 0.5) * dither / Double(ramp.count)
            return ramp.at(Int(l * Double(ramp.count)))
        }
    }

    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: RGBA) {
        var x = x0, y = y0
        let dx = abs(x1 - x0), sx = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0), sy = y0 < y1 ? 1 : -1
        var err = dx + dy
        while true {
            blend(x, y, c)
            if x == x1 && y == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x += sx }
            if e2 <= dx { err += dx; y += sy }
        }
    }

    /// Outer outline. With `selective`, each outline pixel is a darkened copy of the color it borders
    /// (the "selout" look), which reads far softer than flat black.
    func outline(selective: Bool = true, strength: Double = 0.62, skipBottom: Bool = false) {
        let src = data
        for y in 0..<height {
            for x in 0..<width where src[y * width + x].a == 0 {
                var neighbor: RGBA?
                for (dx, dy) in [(0, 1), (0, -1), (1, 0), (-1, 0)] {
                    if skipBottom && dy == -1 { continue }
                    let nx = x + dx, ny = y + dy
                    guard nx >= 0, ny >= 0, nx < width, ny < height else { continue }
                    let n = src[ny * width + nx]
                    if n.isOpaque { neighbor = n; break }
                }
                if let n = neighbor {
                    data[y * width + x] = selective ? n.shaded(strength).alpha(255) : Pal.ink
                }
            }
        }
    }

    func flippedHorizontally() -> PixelBuffer {
        let out = PixelBuffer(width, height)
        for y in 0..<height { for x in 0..<width { out.data[y * width + (width - 1 - x)] = data[y * width + x] } }
        return out
    }

    func cgImage() -> CGImage? {
        let bytes = data.withUnsafeBufferPointer { Data(buffer: $0) }
        guard let provider = CGDataProvider(data: bytes as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    func texture() -> SKTexture {
        let texture: SKTexture
        if let image = cgImage() {
            texture = SKTexture(cgImage: image)
        } else {
            texture = SKTexture()
        }
        texture.filteringMode = .nearest
        return texture
    }
}

/// A texture plus the point (in normalized texture space) that sits on the ground.
struct Art {
    var texture: SKTexture
    var anchor: CGPoint

    /// `feetX`, `feetY` in pixels from the top-left of the buffer.
    init(_ buffer: PixelBuffer, feetX: Double, feetY: Double) {
        texture = buffer.texture()
        anchor = CGPoint(x: feetX / Double(buffer.width), y: 1 - feetY / Double(buffer.height))
    }

    init(texture: SKTexture, anchor: CGPoint) {
        self.texture = texture
        self.anchor = anchor
    }
}

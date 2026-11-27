import SwiftUI

struct SkyHeader: View {
    let farmName: String
    let animals: Double
    let annualIncomeKRW: Double
    let eggPoolKRW: Double
    let nearest: (name: String, days: Int)?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            TimelineView(.periodic(from: .now, by: 0.25)) { timeline in
                Canvas { ctx, size in
                    SkyRenderer.draw(ctx, size: size, date: timeline.date)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(farmName)
                    .font(.pixel(20))
                    .foregroundStyle(Palette.cream)
                    .shadow(color: Palette.outline, radius: 0, x: 2, y: 2)
                HStack(spacing: 6) {
                    StatChip(sprite: Sprites.duck, text: "\(Fmt.units(animals))마리")
                    StatChip(sprite: Sprites.egg, text: Fmt.krwShort(eggPoolKRW))
                }
                HStack(spacing: 6) {
                    StatChip(sprite: Sprites.coin, text: "연 \(Fmt.krwShort(annualIncomeKRW))")
                    if let nearest {
                        StatChip(sprite: Sprites.duckling,
                                 text: nearest.days == 0 ? "\(nearest.name) 부화!" : "\(nearest.name) D-\(nearest.days)")
                    }
                }
            }
            .padding(12)
        }
        .frame(height: 180)
        .clipped()
        .pixelBorder()
    }
}

enum SkyRenderer {
    private static func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ p: CGFloat) -> CGRect {
        CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: CGFloat(w) * p, height: CGFloat(h) * p)
    }

    static func draw(_ ctx: GraphicsContext, size: CGSize, date: Date) {
        let p = max(3, (size.width / 120).rounded(.down))
        let cols = Int((size.width / p).rounded(.up))
        let rows = Int((size.height / p).rounded(.up))
        let night = PlotModel.isNight(at: date)
        let t = date.timeIntervalSinceReferenceDate

        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .color(night ? Palette.skyNight : Palette.sky))

        let bands: [Color] = night
            ? [Color(hex: 0x2E3B70), Color(hex: 0x3A4A84)]
            : [Color(hex: 0xA6DCF7), Color(hex: 0xC2E8FA)]
        for (i, c) in bands.enumerated() {
            ctx.fill(Path(rect(0, rows - 18 + i * 3, cols, 3, p)), with: .color(c))
        }

        if night {
            var rng = SeededRandom(seed: 7)
            var stars = Path()
            let tick = Int(t * 2)
            for i in 0..<30 {
                let x = rng.int(cols), y = rng.int(max(1, rows - 20))
                if (i + tick) % 7 != 0 { stars.addRect(rect(x, y, 1, 1, p)) }
            }
            ctx.fill(stars, with: .color(Palette.glow))
        }

        let celestial = night ? Sprites.moon : Sprites.sun
        celestial.draw(in: ctx, x: cols - celestial.width - 4, y: 3, pixel: p)

        if !night {
            let span = Double(cols + 20)
            for (i, speed) in [0.8, 0.5].enumerated() {
                let x = Int((t * speed + Double(i) * span / 2).truncatingRemainder(dividingBy: span)) - 18
                Sprites.cloud.draw(in: ctx, x: x, y: 4 + i * 8, pixel: p)
            }
        }

        var far = Path(), near = Path()
        for x in 0..<cols {
            let h1 = Int(5 + 3 * sin(Double(x) / 9.0))
            let h2 = Int(3 + 2 * sin(Double(x) / 5.0 + 1.3))
            far.addRect(rect(x, rows - 8 - h1, 1, h1 + 8, p))
            near.addRect(rect(x, rows - 4 - h2, 1, h2 + 4, p))
        }
        ctx.fill(far, with: .color(night ? Color(hex: 0x1F4A3A) : Palette.leafDark))
        ctx.fill(near, with: .color(night ? Color(hex: 0x2F6A46) : Palette.grass))

        Sprites.barn.draw(in: ctx, x: cols - Sprites.barn.width - 6,
                          y: rows - Sprites.barn.height - 3, pixel: p)
    }
}

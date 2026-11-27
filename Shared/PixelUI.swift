import SwiftUI
import UIKit

extension Font {
    /// Galmuri pixel font when the app has registered it; the widget falls back to system monospaced.
    static func pixel(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        let name = weight == .regular ? "Galmuri11-Regular" : "Galmuri11-Bold"
        if UIFont(name: name, size: size) != nil { return .custom(name, size: size, relativeTo: .body) }
        return .system(size: size, weight: weight, design: .monospaced)
    }
}

extension View {
    /// Hard 2D outline + offset drop shadow, the classic pixel-UI look.
    func pixelBorder(_ width: CGFloat = 3, shadow: CGFloat = 4) -> some View {
        self
            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: width))
            .background(Rectangle().fill(Palette.outline).offset(x: shadow, y: shadow))
    }
}

/// Animated (app) or static (widget) farm plot.
struct PlotSceneView: View {
    let model: PlotModel
    var animated: Bool = true

    var body: some View {
        ZStack {
            Canvas { ctx, size in
                PlotRenderer.drawBackground(ctx, size: size, model: model)
            }
            if animated {
                TimelineView(.periodic(from: .now, by: 0.125)) { timeline in
                    Canvas { ctx, size in
                        PlotRenderer.drawAnimals(ctx, size: size, model: model,
                                                 time: timeline.date.timeIntervalSinceReferenceDate)
                    }
                }
            } else {
                Canvas { ctx, size in
                    PlotRenderer.drawAnimals(ctx, size: size, model: model, time: 0)
                }
            }
        }
        .clipped()
        .accessibilityElement()
        .accessibilityLabel("\(model.kind.animalName) \(Fmt.units(model.units))\(model.kind.unit), 알 \(model.realEggs)개")
    }
}

struct SpriteIcon: View {
    let sprite: Sprite
    var pixel: CGFloat = 3

    var body: some View {
        Canvas { ctx, _ in sprite.draw(in: ctx, x: 0, y: 0, pixel: pixel) }
            .frame(width: CGFloat(sprite.width) * pixel, height: CGFloat(sprite.height) * pixel)
            .accessibilityHidden(true)
    }
}

struct WoodSign: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.pixel(12))
            .foregroundStyle(Palette.cream)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Palette.wood)
            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
    }
}

/// 10-slot egg meter: solid = banked dividends, faded = accruing (not paid yet).
struct EggBar: View {
    let real: Int
    let estimated: Int
    var height: CGFloat = 10

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<10, id: \.self) { i in
                Rectangle()
                    .fill(i < real ? Palette.yellow
                          : (i < estimated ? Palette.yellow.opacity(0.35) : Palette.outline.opacity(0.12)))
                    .frame(height: height)
            }
        }
        .padding(2)
        .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
        .accessibilityElement()
        .accessibilityLabel("알 \(real)개, 예상 \(estimated)개, 10개 모이면 부화")
    }
}

struct StatChip: View {
    let sprite: Sprite?
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            if let sprite { SpriteIcon(sprite: sprite, pixel: 2) }
            Text(text).font(.pixel(12)).lineLimit(1)
        }
        .foregroundStyle(Palette.outline)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(Palette.cream)
        .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
    }
}

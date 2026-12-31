import SwiftUI
import UIKit

extension Font {
    /// System font at a fixed size (app and widget). The name is left over from the pixel typeface it replaced.
    static func pixel(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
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

struct SpriteIcon: View {
    let sprite: Sprite
    var pixel: CGFloat = 3

    var body: some View {
        Canvas { ctx, _ in sprite.draw(in: ctx, x: 0, y: 0, pixel: pixel) }
            .frame(width: CGFloat(sprite.width) * pixel, height: CGFloat(sprite.height) * pixel)
            .accessibilityHidden(true)
    }
}

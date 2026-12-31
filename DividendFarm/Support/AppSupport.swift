import SwiftUI

enum AppKeys {
    static let farmName = "farmName"
    static let usdkrw = "usdkrw"
    static let taxRate = "taxRate"
    static let musicOn = "musicOn"
    static let effectsOn = "effectsOn"
    static let didWalk = "didWalk"
    static let didRunClock = "didRunClock"
    static let herdUnit = "herdUnit"
    static let island = "island"

    /// 1솔 in 콩 before the market has published its own rate.
    static let defaultRate = 12.0
    static let defaultTax = 0.154
    /// One animal = this much invested money (KRW).
    static let defaultHerdUnit = 100_000.0
}

struct PixelPanel<Content: View>: View {
    var fill: Color = Palette.cream
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(fill)
            .pixelBorder()
    }
}

struct PixelButtonStyle: ButtonStyle {
    var color: Color = Palette.yellow

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.pixel(17))
            .foregroundStyle(Palette.outline)
            .padding(.vertical, 11)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .background(color)
            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 3))
            .offset(x: configuration.isPressed ? 3 : 0, y: configuration.isPressed ? 3 : 0)
            .background(Rectangle().fill(Palette.outline).offset(x: 3, y: 3))
    }
}

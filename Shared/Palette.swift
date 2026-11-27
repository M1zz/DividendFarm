import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// Single source of truth for the farm's pixel-art colors.
enum Palette {
    static let outline = Color(hex: 0x2E2236)
    static let white = Color(hex: 0xF8F4EC)
    static let shade = Color(hex: 0xC9C6D6)
    static let yellow = Color(hex: 0xF7D154)
    static let yellowDark = Color(hex: 0xD9A73A)
    static let orange = Color(hex: 0xF08A3C)
    static let red = Color(hex: 0xD9473F)
    static let leaf = Color(hex: 0x6BBE45)
    static let leafDark = Color(hex: 0x3E8A3A)
    static let leafLight = Color(hex: 0x9BDB5B)
    static let wood = Color(hex: 0x9A6234)
    static let woodDark = Color(hex: 0x61412A)
    static let egg = Color(hex: 0xFFF1D0)
    static let eggShade = Color(hex: 0xE8CFA0)
    static let stone = Color(hex: 0x9C9AA8)
    static let stoneDark = Color(hex: 0x6C6A7A)
    static let water = Color(hex: 0x4FA4DE)
    static let waterDark = Color(hex: 0x2F6FB0)
    static let waterLight = Color(hex: 0x9AD3F5)
    static let sand = Color(hex: 0xE9D29A)
    static let grass = Color(hex: 0x7CC653)
    static let grassLight = Color(hex: 0x9EDC6A)
    static let grassDark = Color(hex: 0x5DA83F)
    static let dirt = Color(hex: 0xC89A63)
    static let dirtDark = Color(hex: 0xA77A48)
    static let sky = Color(hex: 0x8ED1F5)
    static let skyNight = Color(hex: 0x24305E)
    static let cream = Color(hex: 0xFFF6E0)
    static let paper = Color(hex: 0xF1E3C2)
    static let soil = Color(hex: 0x6B4A33)
    static let pink = Color(hex: 0xF2A0A8)
    static let glow = Color(hex: 0xFFE27A)
    static let night = Color(hex: 0x141A4A)
    static let skin = Color(hex: 0xF5C9A0)
    static let denim = Color(hex: 0x4A6FB5)
    static let denimDark = Color(hex: 0x34508A)

    /// Character → color map used by sprite strings. "." (or any unknown char) is transparent.
    static let sprite: [Character: Color] = [
        "K": outline, "W": white, "L": shade, "Y": yellow, "y": yellowDark,
        "O": orange, "R": red, "G": leaf, "g": leafDark, "H": leafLight,
        "B": wood, "b": woodDark, "E": egg, "e": eggShade, "S": stone,
        "s": stoneDark, "U": water, "u": waterDark, "C": Color.white,
        "P": pink, "Z": glow, "T": skin, "N": denim, "n": denimDark
    ]
}

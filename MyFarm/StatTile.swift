import SwiftUI

struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.px()).foregroundStyle(Palette.outline.opacity(0.7))
            Text(value).font(.pixel(17)).foregroundStyle(Palette.outline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.cream)
        .pixelBorder(2, shadow: 3)
    }
}

struct StatItem: Identifiable {
    let title: String
    let value: String
    var id: String { title }
}

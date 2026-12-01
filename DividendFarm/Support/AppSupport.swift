import SwiftUI
import SwiftData
import WidgetKit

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

    static let defaultFarmName = "나의 배당 목장"
    /// 1솔 in 콩 before the market has published its own rate.
    static let defaultRate = 12.0
    static let defaultTax = 0.154
    /// One animal = this much invested money (KRW).
    static let defaultHerdUnit = 100_000.0
}

enum WidgetSync {
    /// Writes a snapshot for the widget into the App Group container and reloads timelines.
    static func push(context: ModelContext) {
        let descriptor = FetchDescriptor<Holding>(sortBy: [SortDescriptor(\.sortIndex)])
        guard let holdings = try? context.fetch(descriptor) else { return }
        let defaults = UserDefaults.standard
        let rate = defaults.object(forKey: AppKeys.usdkrw) as? Double ?? AppKeys.defaultRate
        let name = defaults.string(forKey: AppKeys.farmName) ?? AppKeys.defaultFarmName
        let now = Date()

        let egglayersFirst = holdings.filter { $0.kind.laysEggs } + holdings.filter { !$0.kind.laysEggs }
        let snapshot = FarmSnapshot(
            farmName: name,
            capturedAt: now,
            totalAnimals: holdings.filter { $0.kind.laysEggs }.reduce(0) {
                $0 + $1.herd(unitKRW: defaults.object(forKey: AppKeys.herdUnit) as? Double ?? AppKeys.defaultHerdUnit, usdkrw: rate).rounded(.down)
            },
            annualIncomeKRW: holdings.reduce(0) { $0 + $1.annualIncome * $1.fx(rate) },
            eggPoolKRW: holdings.reduce(0) { $0 + $1.eggPool * $1.fx(rate) },
            plots: egglayersFirst.prefix(6).map { $0.snapshot(usdkrw: rate, at: now) }
        )
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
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

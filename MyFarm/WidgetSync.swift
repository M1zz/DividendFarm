import SwiftUI
import SwiftData
import WidgetKit

extension AppKeys {
    static let defaultFarmName = "나의 배당 목장"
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

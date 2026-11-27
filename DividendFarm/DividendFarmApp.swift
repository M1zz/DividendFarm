import SwiftUI
import SwiftData

@main
struct DividendFarmApp: App {
    init() {
        PixelFont.register()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .font(.px())
        }
        .modelContainer(for: [Holding.self, DividendEntry.self, PurchaseEntry.self])
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppKeys.island) private var island = Island.real.rawValue

    var body: some View {
        Group {
            if island == Island.practice.rawValue {
                PracticeGameView()
            } else {
                FarmGameView()
            }
        }
        .tint(Palette.orange)
        .preferredColorScheme(.light)
        .onAppear {
            #if DEBUG
            // Screenshot / QA helpers: `-resetFarm` empties the farm, `-sampleFarm` fills an empty farm on launch.
            if ProcessInfo.processInfo.arguments.contains("-resetFarm") { SampleFarm.removeAll(from: context) }
            if ProcessInfo.processInfo.arguments.contains("-practice") { island = Island.practice.rawValue }
            if ProcessInfo.processInfo.arguments.contains("-real") { island = Island.real.rawValue }
            if ProcessInfo.processInfo.arguments.contains("-sampleFarm"),
               (try? context.fetchCount(FetchDescriptor<Holding>())) == 0 {
                SampleFarm.insert(into: context)
            }
            #endif
            backfillAverageCost()
            WidgetSync.push(context: context)
            FarmAudio.shared.start()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: FarmAudio.shared.resume()
            case .background: FarmAudio.shared.pause()
            default: break
            }
            if phase != .active { WidgetSync.push(context: context) }
        }
    }

    /// Holdings saved before average cost existed get today's price, so their herd stops tracking the price.
    private func backfillAverageCost() {
        let all = (try? context.fetch(FetchDescriptor<Holding>())) ?? []
        var changed = false
        for h in all where h.kind != .well && h.avgCost <= 0 && h.price > 0 {
            h.avgCost = h.price
            changed = true
        }
        if changed { try? context.save() }
    }
}

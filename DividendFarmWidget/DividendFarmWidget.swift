import WidgetKit
import SwiftUI

struct FarmEntry: TimelineEntry {
    let date: Date
    let snapshot: FarmSnapshot
}

struct FarmProvider: TimelineProvider {
    func placeholder(in context: Context) -> FarmEntry {
        FarmEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (FarmEntry) -> Void) {
        if let snap = FarmSnapshot.load(), !snap.plots.isEmpty {
            completion(FarmEntry(date: .now, snapshot: snap))
        } else {
            completion(FarmEntry(date: .now, snapshot: .sample))
        }
    }

    /// Eggs keep "accruing" between app launches, so refresh at midnight plus day/night switches.
    func getTimeline(in context: Context, completion: @escaping (Timeline<FarmEntry>) -> Void) {
        let snap = FarmSnapshot.load() ?? .empty
        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        var dates: [Date] = [now]
        for dayOffset in 0..<4 {
            guard let day = cal.date(byAdding: .day, value: dayOffset, to: today) else { continue }
            for hour in [0, 6, 19] {
                if let d = cal.date(bySettingHour: hour, minute: 0, second: 0, of: day), d > now {
                    dates.append(d)
                }
            }
        }
        let entries = dates.sorted().map { FarmEntry(date: $0, snapshot: snap) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct FarmWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FarmEntry

    var body: some View {
        if entry.snapshot.plots.isEmpty {
            emptyView
        } else {
            switch family {
            case .systemSmall: small
            case .systemLarge: large
            default: medium
            }
        }
    }

    private var emptyView: some View {
        VStack(spacing: 8) {
            SpriteIcon(sprite: Sprites.egg, pixel: 5)
            Text("앱에서 첫 자산을\n들여보세요").font(.pixel(12)).multilineTextAlignment(.center)
        }
        .foregroundStyle(Palette.outline)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.paper)
    }

    private func plotView(_ plot: PlotSnapshot) -> some View {
        PlotSceneView(model: plot.model(at: entry.date), animated: false)
            .overlay(alignment: .topLeading) { WoodSign(text: plot.ticker).padding(6) }
    }

    private func statusBar(_ plot: PlotSnapshot) -> some View {
        let m = plot.model(at: entry.date)
        return VStack(alignment: .leading, spacing: 3) {
            if plot.kind.laysEggs { EggBar(real: m.realEggs, estimated: m.estimatedEggs, height: 6) }
            Text(plot.statusLine(at: entry.date)).font(.pixel(11)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Palette.outline)
        .padding(6)
        .background(Palette.cream.opacity(0.94))
        .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
    }

    private var small: some View {
        let plot = entry.snapshot.plots[0]
        return plotView(plot)
            .overlay(alignment: .bottom) { statusBar(plot).padding(6) }
    }

    private var stats: some View {
        let s = entry.snapshot
        return VStack(alignment: .leading, spacing: 6) {
            Text(s.farmName).font(.pixel(12)).fixedSize(horizontal: false, vertical: true)
            StatChip(sprite: Sprites.duck, text: "\(Fmt.units(s.totalAnimals))마리")
            StatChip(sprite: Sprites.coin, text: "연 \(Fmt.krwShort(s.annualIncomeKRW))")
            if let next = s.nearestHatch(at: entry.date) {
                StatChip(sprite: Sprites.duckling, text: next.days == 0 ? "부화 가능" : "D-\(next.days)")
            }
        }
        .foregroundStyle(Palette.outline)
        .padding(10)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.paper)
    }

    private var medium: some View {
        let plot = entry.snapshot.plots[0]
        return HStack(spacing: 0) {
            plotView(plot)
                .overlay(alignment: .bottom) { statusBar(plot).padding(6) }
            stats.frame(width: 128)
        }
    }

    private var large: some View {
        let plots = Array(entry.snapshot.plots.prefix(3))
        return VStack(spacing: 0) {
            HStack {
                Text(entry.snapshot.farmName).font(.pixel(14))
                Spacer()
                Text("알 \(Fmt.krwShort(entry.snapshot.eggPoolKRW))").font(.pixel(12)).fixedSize()
            }
            .foregroundStyle(Palette.outline)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Palette.paper)
            ForEach(plots) { plot in
                plotView(plot)
                    .overlay(alignment: .bottomTrailing) {
                        Text(plot.statusLine(at: entry.date))
                            .font(.pixel(11))
                            .foregroundStyle(Palette.outline)
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(Palette.cream.opacity(0.94))
                            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
                            .padding(6)
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(Palette.outline).frame(height: 2)
                    }
            }
        }
    }
}

struct FarmWidget: Widget {
    private let kind = "DividendFarmWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FarmProvider()) { entry in
            FarmWidgetView(entry: entry)
                .containerBackground(for: .widget) { Palette.grass }
        }
        .configurationDisplayName("배당 목장")
        .description("알이 얼마나 모였는지, 다음 오리는 언제 태어나는지 보여줘요.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

@main
struct DividendFarmWidgetBundle: WidgetBundle {
    var body: some Widget {
        FarmWidget()
    }
}

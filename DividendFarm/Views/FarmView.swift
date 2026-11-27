import SwiftUI
import SwiftData

struct FarmView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Holding.sortIndex) private var holdings: [Holding]
    @AppStorage(AppKeys.farmName) private var farmName = AppKeys.defaultFarmName
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate
    @State private var showAdd = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    header
                    if holdings.isEmpty {
                        emptyState
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 20)], spacing: 20) {
                            ForEach(holdings) { holding in
                                NavigationLink(value: holding) {
                                    PlotCard(holding: holding)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding()
                .padding(.bottom, 8)
            }
            .background(Palette.paper.ignoresSafeArea())
            .navigationTitle("목장")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Holding.self) { HoldingDetailView(holding: $0) }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .accessibilityLabel("자산 추가")
                }
            }
            .sheet(isPresented: $showAdd) { HoldingEditor(holding: nil) }
        }
    }

    private var header: some View {
        let now = Date()
        let snaps = holdings.map { $0.snapshot(usdkrw: usdkrw, at: now) }
        let nearest = snaps
            .compactMap { s in s.daysToHatch(at: now).map { (name: s.name, days: $0) } }
            .min { $0.days < $1.days }
        return SkyHeader(
            farmName: farmName,
            animals: holdings.filter { $0.kind.laysEggs }.reduce(0) { $0 + $1.shares },
            annualIncomeKRW: holdings.reduce(0) { $0 + $1.annualIncome * $1.fx(usdkrw) },
            eggPoolKRW: holdings.reduce(0) { $0 + $1.eggPool * $1.fx(usdkrw) },
            nearest: nearest
        )
    }

    private var emptyState: some View {
        PixelPanel {
            VStack(spacing: 14) {
                SpriteIcon(sprite: Sprites.egg, pixel: 8)
                Text("아직 목장이 비어 있어요").font(.pixel(17))
                Text("가진 배당주를 입력하면 오리가 되고, 받은 배당금은 알이 돼요.\n알 10개가 모이면(= 배당금으로 1주를 살 수 있으면) 새 오리가 부화해요.")
                    .font(.body)
                    .multilineTextAlignment(.center)
                Button("🦆 첫 자산 들이기") { showAdd = true }
                    .buttonStyle(PixelButtonStyle())
                Button("샘플 목장 구경하기") {
                    SampleFarm.insert(into: context)
                    FarmAudio.shared.play(.coin)
                    WidgetSync.push(context: context)
                }
                .buttonStyle(PixelButtonStyle(color: Palette.cream))
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct PlotCard: View {
    let holding: Holding
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate

    var body: some View {
        let now = Date()
        let snap = holding.snapshot(usdkrw: usdkrw, at: now)
        let model = snap.model(at: now)
        VStack(spacing: 0) {
            PlotSceneView(model: model)
                .frame(height: 170)
                .overlay(alignment: .topLeading) { WoodSign(text: holding.displayTicker).padding(8) }
                .overlay(alignment: .topTrailing) {
                    if model.canHatch {
                        StatChip(sprite: Sprites.duckling, text: "부화 가능!").padding(8)
                    }
                }

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(holding.name).font(.pixel(17)).lineLimit(1)
                    Spacer()
                    Text(countText).font(.pixel(17))
                }
                if holding.kind.laysEggs {
                    EggBar(real: model.realEggs, estimated: model.estimatedEggs)
                    Text(eggText(snap: snap, now: now))
                        .font(.body.weight(.semibold))
                } else {
                    Text("평가액 \(Fmt.money(holding.marketValue, holding.currency))")
                        .font(.body.weight(.semibold))
                }
            }
            .foregroundStyle(Palette.outline)
            .padding(12)
            .background(Palette.cream)
        }
        .pixelBorder()
    }

    private var countText: String {
        switch holding.kind {
        case .well: return Fmt.money(holding.shares, holding.currency)
        default: return "\(Fmt.units(holding.shares))\(holding.kind.unit)"
        }
    }

    private func eggText(snap: PlotSnapshot, now: Date) -> String {
        if holding.price > 0, holding.eggPool >= holding.price {
            let n = Int((holding.eggPool / holding.price).rounded(.down))
            return "🐣 알이 다 모였어요 · \(n)\(holding.kind.unit) 부화 가능"
        }
        if let days = snap.daysToHatch(at: now) {
            return "다음 부화까지 약 \(days)일 · 알 \(Fmt.money(holding.eggPool, holding.currency))"
        }
        return "배당 정보를 넣으면 부화 시점을 알려줘요"
    }
}

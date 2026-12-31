import SwiftUI
import SwiftData

struct LedgerView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Holding.sortIndex) private var holdings: [Holding]
    @Query(sort: \DividendEntry.date, order: .reverse) private var dividends: [DividendEntry]
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate
    @State private var pendingDelete: Holding?
    @State private var showAdd = false

    var body: some View {
        NavigationStack {
            PixelScreen(title: "헛간 · 장부",
                        leading: PixelBarButton(title: "닫기") { dismiss() },
                        trailing: PixelBarButton(title: "＋ 추가") { showAdd = true }) {
                PixelSection(footer: "솔로 된 자산은 시장 환율(1솔 = \(Fmt.krw(usdkrw)))로 환산해요.") {
                    PixelRow(label: "총 평가액", value: Fmt.krw(holdings.reduce(0) { $0 + $1.marketValue * $1.fx(usdkrw) }))
                    PixelRow(label: "연 예상 배당(세전)", value: Fmt.krw(holdings.reduce(0) { $0 + $1.annualIncome * $1.fx(usdkrw) }))
                    PixelRow(label: "부화 안 한 알", value: Fmt.krw(holdings.reduce(0) { $0 + $1.eggPool * $1.fx(usdkrw) }))
                }

                PixelSection(title: "목장 식구", footer: holdings.isEmpty ? nil : "길게 누르면 순서를 바꾸거나 내보낼 수 있어요.") {
                    if holdings.isEmpty {
                        Text("아직 식구가 없어요.").foregroundStyle(Palette.outline.opacity(0.7))
                    }
                    ForEach(Array(holdings.enumerated()), id: \.element.id) { i, holding in
                        if i > 0 { PixelDivider() }
                        NavigationLink(value: holding) { LedgerRow(holding: holding) }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if i > 0 { Button("위로 옮기기", systemImage: "arrow.up") { move(i, by: -1) } }
                                if i < holdings.count - 1 { Button("아래로 옮기기", systemImage: "arrow.down") { move(i, by: 1) } }
                                Button("목장에서 내보내기", systemImage: "trash", role: .destructive) { pendingDelete = holding }
                            }
                    }
                }

                PixelSection(title: "최근 알 (배당 기록)") {
                    if dividends.isEmpty {
                        Text("아직 받은 배당이 없어요.").foregroundStyle(Palette.outline.opacity(0.7))
                    }
                    ForEach(dividends.prefix(30)) { d in
                        HStack(spacing: 8) {
                            Text("🥚 \(d.holding?.name ?? "-")")
                            Spacer(minLength: 6)
                            Text(Fmt.money(d.amount, d.holding?.currency ?? .krw)).font(.pxMono()).fixedSize()
                            Text(d.date, format: .dateTime.month().day())
                                .foregroundStyle(Palette.outline.opacity(0.6))
                                .fixedSize()
                        }
                    }
                }
            }
            .navigationDestination(for: Holding.self) { HoldingDetailView(holding: $0, pushed: true) }
            .sheet(isPresented: $showAdd) { HoldingEditor(holding: nil) }
            .pixelConfirm(isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                          title: "\(pendingDelete?.name ?? "이 자산")을(를) 내보낼까요?",
                          message: "알과 일지도 함께 지워지고, 되돌릴 수 없어요.",
                          confirmTitle: "내보내기") {
                if let h = pendingDelete {
                    context.delete(h)
                    try? context.save()
                    WidgetSync.push(context: context)
                }
                pendingDelete = nil
            }
        }
    }

    private func move(_ index: Int, by offset: Int) {
        var ordered = holdings
        let target = index + offset
        guard ordered.indices.contains(target) else { return }
        ordered.swapAt(index, target)
        for (i, h) in ordered.enumerated() { h.sortIndex = i }
        try? context.save()
    }
}

private struct LedgerRow: View {
    let holding: Holding
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate

    var body: some View {
        HStack(spacing: 12) {
            SpriteIcon(sprite: holding.kind.sprite, pixel: 2)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(holding.name).font(.px(17, bold: true))
                Text(holding.kind == .well
                     ? holding.kind.assetLabel
                     : "\(Fmt.units(holding.shares))주 · \(holding.ticker.isEmpty ? holding.kind.assetLabel : holding.ticker.uppercased())")
                    .foregroundStyle(Palette.outline.opacity(0.7))
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Fmt.money(holding.marketValue, holding.currency)).font(.pxMono())
                if holding.kind.laysEggs {
                    Text("알 \(Fmt.money(holding.eggPool, holding.currency))").foregroundStyle(Palette.outline.opacity(0.7))
                } else if holding.kind != .well {
                    let r = holding.priceRatio - 1
                    Text(MarketColor.signed(r)).foregroundStyle(MarketColor.of(r))
                }
            }
            .fixedSize()
            Text("▶").foregroundStyle(Palette.outline.opacity(0.4))
        }
        .contentShape(Rectangle())
    }
}

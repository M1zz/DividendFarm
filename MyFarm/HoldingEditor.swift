import SwiftUI
import SwiftData

/// Bringing an asset onto the farm. Players do not know what exists in this world,
/// so nothing is typed in: they pick from the market's list and only say how many.
struct HoldingEditor: View {
    let holding: Holding?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Holding.sortIndex) private var all: [Holding]

    private let market = PracticeStore.shared
    private static let wellID = "well"

    /// A market asset id, or `wellID` for cash.
    @State private var pickedID: String?
    @State private var shares: Double = 0

    private var picked: PracticeAsset? { pickedID.flatMap { market.asset($0) } }
    private var isWell: Bool { holding?.kind == .well || pickedID == Self.wellID }
    private var kind: AnimalKind { holding?.kind ?? (isWell ? .well : (picked?.kind ?? .duck)) }
    private var price: Double { isWell ? 1 : (holding?.price ?? picked?.price ?? 0) }
    private var isValid: Bool { shares > 0 && (holding != nil || pickedID != nil) }

    var body: some View {
        PixelScreen(title: holding == nil ? "새 자산 들이기" : "수량 바꾸기",
                    leading: PixelBarButton(title: "취소") { dismiss() },
                    trailing: PixelBarButton(title: "저장", enabled: isValid) { save() }) {
            if let h = holding {
                PixelSection(title: "자산") {
                    HStack(spacing: 12) {
                        SpriteIcon(sprite: h.kind.sprite, pixel: 3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(h.name).font(.px(17, bold: true))
                            Text(h.kind == .well ? h.kind.assetLabel : "\(h.displayTicker) · \(h.kind.title)")
                                .foregroundStyle(Palette.outline.opacity(0.7))
                        }
                    }
                }
            } else {
                PixelSection(title: "시장에서 고르기", footer: "이 세계에 있는 자산은 이게 전부예요. 값은 시장 시세 그대로예요.") {
                    ForEach(AnimalKind.allCases.filter { $0 != .well }) { kind in
                        ForEach(market.state.assets.filter { $0.kind == kind }) { a in
                            choice(id: a.id, sprite: a.kind.sprite, name: a.name,
                                   detail: "\(a.code) · \(a.kind.assetLabel)" + (a.dps > 0 ? " · 배당 \(Fmt.percent(a.yield))" : ""),
                                   value: Fmt.krw(a.price))
                        }
                    }
                    choice(id: Self.wellID, sprite: Sprites.well, name: "우물", detail: "현금 · 아무것도 낳지 않아요", value: "")
                }
            }

            if holding != nil || pickedID != nil {
                PixelSection(title: isWell ? "얼마나 채울까요?" : "얼마나 들일까요?") {
                    HStack(alignment: .top, spacing: 12) {
                        SpriteIcon(sprite: kind.sprite, pixel: 4)
                        Text(kind.explainer).fixedSize(horizontal: false, vertical: true)
                    }
                    PixelDivider()
                    if isWell {
                        PixelNumberField(label: "현금", value: $shares, suffix: "콩", integer: true)
                    } else {
                        PixelNumberField(label: "수량", value: $shares, suffix: "주")
                        PixelRow(label: "지금 값 (1주)", value: Fmt.krw(price))
                        PixelRow(label: "모두", value: Fmt.krw(shares * price))
                        if let a = picked, a.dps > 0 {
                            PixelRow(label: "한 해 알 (세전)", value: Fmt.krw(shares * a.dps))
                        }
                    }
                }
            }
        }
        .onAppear {
            if let h = holding { shares = h.shares }
        }
    }

    private func choice(id: String, sprite: Sprite, name: String, detail: String, value: String) -> some View {
        let on = pickedID == id
        return Button {
            pickedID = id
            if shares <= 0 { shares = id == Self.wellID ? 1_000_000 : 1 }
        } label: {
            HStack(spacing: 10) {
                SpriteIcon(sprite: sprite, pixel: 2).frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.px(17, bold: true))
                    Text(detail).opacity(0.75)
                }
                Spacer(minLength: 6)
                Text(value).font(.pxMono()).fixedSize()
            }
            .foregroundStyle(on ? Palette.cream : Palette.outline)
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(on ? Palette.wood : Palette.cream)
            .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func save() {
        if let h = holding {
            h.shares = shares
        } else if isWell {
            let h = Holding(name: "우물", kind: .well, shares: shares, price: 1,
                            sortIndex: (all.map(\.sortIndex).max() ?? -1) + 1)
            context.insert(h)
            FarmAudio.shared.play(.coin)
        } else if let a = picked {
            // The same asset bought again joins the pen that is already there.
            if let existing = all.first(where: { $0.ticker == a.code }) {
                existing.recordBuy(shares: shares, price: a.price)
                existing.shares += shares
            } else {
                let h = Holding(name: a.name, ticker: a.code, kind: a.kind, shares: shares, price: a.price,
                                annualDividendPerShare: a.dps,
                                frequency: PayoutFrequency(rawValue: a.frequency) ?? .quarterly,
                                sortIndex: (all.map(\.sortIndex).max() ?? -1) + 1)
                h.avgCost = a.price
                context.insert(h)
            }
            FarmAudio.shared.play(.coin)
        }
        try? context.save()
        WidgetSync.push(context: context)
        dismiss()
    }
}

/// Keeps the farm's holdings at the market's prices: every listed asset is matched by its code.
enum MarketSync {
    @discardableResult
    static func refresh(_ holdings: [Holding], market: PracticeStore = .shared) -> Bool {
        var changed = false
        for h in holdings where h.kind != .well {
            guard let a = market.state.assets.first(where: { $0.code == h.ticker }) else { continue }
            if h.price != a.price { h.price = a.price; changed = true }
            if h.annualDividendPerShare != a.dps { h.annualDividendPerShare = a.dps; changed = true }
            if h.currency != .krw { h.currency = .krw; changed = true }
        }
        return changed
    }
}

import SwiftUI
import SwiftData

private func roundTo(_ value: Double, _ currency: CurrencyCode) -> Double {
    let m = pow(10, Double(currency.fractionDigits))
    return (value * m).rounded() / m
}

/// "A dividend arrived" → the duck lays eggs.
struct LayEggSheet: View {
    let holding: Holding
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage(AppKeys.taxRate) private var taxRate = AppKeys.defaultTax
    @State private var amount: Double = 0
    @State private var date = Date()

    var body: some View {
        PixelScreen(title: "알 낳기",
                    leading: PixelBarButton(title: "취소") { dismiss() },
                    trailing: PixelBarButton(title: "알 낳기", enabled: amount > 0) { save() }) {
            HStack(spacing: 12) {
                SpriteIcon(sprite: Sprites.egg, pixel: 5)
                Text("배당이 들어왔나요?\n\(holding.kind.animalName)가 알을 낳아요!").font(.pxHeadline)
            }
            PixelSection(title: "실제로 받은 금액",
                         footer: "미리 채워진 값은 1회 예상 배당에서 세금 \(Fmt.percent(taxRate))를 뺀 추정치예요. 계좌에 실제로 들어온 금액으로 고쳐 주세요.") {
                PixelNumberField(label: "금액", value: $amount, suffix: holding.currency.rawValue)
                PixelDateField(label: "받은 날", date: $date)
            }
            PixelSection {
                let eggs = holding.eggValue > 0 ? amount / holding.eggValue : 0
                PixelRow(label: "생기는 알", value: "\(Fmt.units(eggs))개")
                PixelRow(label: "알 1개", value: Fmt.money(holding.eggValue, holding.currency))
            }
        }
        .onAppear {
            amount = roundTo(holding.payoutPerPeriod * (1 - taxRate), holding.currency)
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let entry = DividendEntry(amount: amount, date: date)
        context.insert(entry)
        entry.holding = holding
        try? context.save()
        WidgetSync.push(context: context)
        FarmAudio.shared.play(.egg)
        dismiss()
    }
}

/// Record a buy. Paying with banked eggs = hatching.
struct HatchSheet: View {
    let holding: Holding
    var onHatched: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var shares: Double = 1
    @State private var price: Double = 0
    @State private var useEggs = true

    private var isWell: Bool { holding.kind == .well }
    private var cost: Double { shares * (isWell ? 1 : price) }
    private var eggsUsed: Double { holding.kind.laysEggs && useEggs ? min(cost, holding.eggPool) : 0 }
    private var newMoney: Double { max(0, cost - eggsUsed) }

    var body: some View {
        PixelScreen(title: isWell ? "우물 채우기" : (holding.kind.laysEggs ? "부화시키기" : "더 심기"),
                    leading: PixelBarButton(title: "취소") { dismiss() },
                    trailing: PixelBarButton(title: "기록", enabled: shares > 0 && (isWell || price > 0)) { save() }) {
            HStack(spacing: 12) {
                SpriteIcon(sprite: holding.kind.laysEggs ? Sprites.duckling : holding.kind.sprite, pixel: 4)
                Text(headline).font(.pxHeadline)
            }
            if isWell {
                PixelSection(title: "추가할 현금") {
                    PixelNumberField(label: "금액", value: $shares, suffix: holding.currency.rawValue)
                }
            } else {
                PixelSection(title: "매수 내역") {
                    PixelNumberField(label: "수량 (소수점 가능)", value: $shares, suffix: "주")
                    PixelNumberField(label: "1주 가격", value: $price, suffix: holding.currency.rawValue)
                    PixelRow(label: "총액", value: Fmt.money(cost, holding.currency))
                }
            }
            if holding.kind.laysEggs {
                PixelSection(title: "재투자",
                             footer: useEggs && newMoney > 0
                                 ? "알이 모자란 만큼은 새 돈으로 산 걸로 기록돼요."
                                 : "알(배당금)로 산 만큼만 ‘부화’로 기록돼요. 끄면 새 돈으로 들인 것으로 기록돼요.") {
                    Toggle("알 바구니에서 꺼내 쓰기", isOn: $useEggs).toggleStyle(PixelToggleStyle())
                    PixelRow(label: "알 바구니", value: Fmt.money(holding.eggPool, holding.currency))
                    PixelRow(label: "사용할 알", value: Fmt.money(eggsUsed, holding.currency))
                    PixelRow(label: "새로 넣는 돈", value: Fmt.money(newMoney, holding.currency))
                }
            }
        }
        .onAppear(perform: prefill)
        .presentationDetents([.medium, .large])
    }

    private var headline: String {
        switch holding.kind {
        case .duck, .chicken: return "모인 알로 새 \(holding.kind.animalName)를 부화시켜요"
        case .tree: return "나무를 더 심어요"
        case .well: return "우물에 물을 채워요"
        }
    }

    private func prefill() {
        price = holding.price
        if holding.kind.laysEggs, holding.price > 0, holding.eggPool >= holding.price {
            shares = (holding.eggPool / holding.price).rounded(.down)
        } else if isWell {
            shares = 100_000
        } else {
            shares = 1
        }
        useEggs = holding.eggPool > 0
    }

    private func save() {
        let entry = PurchaseEntry(shares: shares, pricePerShare: isWell ? 1 : price,
                                  eggsUsed: eggsUsed, date: .now)
        context.insert(entry)
        entry.holding = holding
        holding.recordBuy(shares: shares, price: price)
        holding.shares += shares
        if !isWell { holding.price = price }
        try? context.save()
        WidgetSync.push(context: context)
        dismiss()
        onHatched()
    }
}

/// Sell part of a holding (or redeem a matured bond, or draw cash from a well).
/// Proceeds can be poured into a well so the cash stays visible on the farm.
struct SellSheet: View {
    let holding: Holding
    var onSold: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Holding.sortIndex) private var all: [Holding]
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate
    @State private var shares: Double = 0
    @State private var price: Double = 0
    @State private var wellID: UUID?

    private var isWell: Bool { holding.kind == .well }
    private var wells: [Holding] { all.filter { $0.kind == .well && $0.uid != holding.uid } }
    private var amount: Double { min(shares, holding.shares) }
    private var proceeds: Double { amount * (isWell ? 1 : price) }
    private var gain: Double { isWell ? 0 : amount * (price - holding.costPerShare) }
    private var matured: Bool { holding.kind == .chicken && (holding.maturity.map { $0 <= .now } ?? false) }

    var body: some View {
        PixelScreen(title: title,
                    leading: PixelBarButton(title: "취소") { dismiss() },
                    trailing: PixelBarButton(title: "기록", enabled: amount > 0 && (isWell || price > 0)) { save() }) {
            Text(headline).font(.pxHeadline)
            PixelSection(title: isWell ? "꺼낼 현금" : "판매 내역") {
                PixelNumberField(label: isWell ? "금액" : "수량 (최대 \(Fmt.units(holding.shares)))", value: $shares,
                                 suffix: isWell ? holding.currency.rawValue : "주")
                if !isWell {
                    PixelNumberField(label: matured ? "돌려받은 1주 금액" : "1주 가격", value: $price, suffix: holding.currency.rawValue)
                    PixelRow(label: "받는 돈", value: Fmt.money(proceeds, holding.currency))
                    PixelRow(label: gain >= 0 ? "평균 매수가 대비 이익" : "평균 매수가 대비 손실",
                             value: Fmt.money(abs(gain), holding.currency), valueColor: MarketColor.of(gain))
                }
            }
            if !isWell && !wells.isEmpty {
                PixelSection(footer: "우물에 부으면 현금으로 목장에 남아요. 다른 자산으로 갈아탈 때는 우물에 부은 뒤 그 돈으로 새 자산을 들이면 돼요.") {
                    PixelMenuPicker(label: "판 돈", selection: $wellID,
                                    options: [(UUID?.none, "목장 밖으로")] + wells.map { (Optional($0.uid), "\($0.name)에 붓기") })
                }
            }
        }
        .onAppear {
            price = holding.kind == .well ? 1 : (matured ? holding.costPerShare : holding.price)
            shares = matured ? holding.shares : (isWell ? 0 : min(1, holding.shares))
            wellID = wells.first?.uid
        }
        .presentationDetents([.medium, .large])
    }

    private var title: String {
        if matured { return "만기 회수" }
        switch holding.kind {
        case .duck, .chicken: return "시장에 보내기"
        case .tree: return "열매 거두기"
        case .well: return "우물물 뜨기"
        }
    }

    private var headline: String {
        if matured { return "만기가 됐어요. 닭이 은퇴하고 원금이 돌아와요." }
        switch holding.kind {
        case .duck, .chicken: return "판 만큼 \(holding.kind.animalName)가 목장을 떠나요."
        case .tree: return "판 만큼 나무를 베고 열매(이익)를 거둬요."
        case .well: return "우물에서 현금을 꺼내요."
        }
    }

    private func save() {
        let n = amount
        let entry = PurchaseEntry(shares: -n, pricePerShare: isWell ? 1 : price, eggsUsed: 0, date: .now)
        context.insert(entry)
        entry.holding = holding
        holding.shares = max(0, holding.shares - n)
        if !isWell && !matured { holding.price = price }

        if !isWell, let id = wellID, let well = wells.first(where: { $0.uid == id }) {
            let krw = proceeds * holding.fx(usdkrw)
            let poured = krw / well.fx(usdkrw)
            let deposit = PurchaseEntry(shares: poured, pricePerShare: 1, eggsUsed: 0, date: .now)
            context.insert(deposit)
            deposit.holding = well
            well.shares += poured
        }
        try? context.save()
        WidgetSync.push(context: context)
        FarmAudio.shared.play(.coin)
        dismiss()
        onSold()
    }
}

import SwiftUI
import SwiftData

struct HoldingEditor: View {
    let holding: Holding?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Holding.sortIndex) private var all: [Holding]

    @State private var kind: AnimalKind = .duck
    @State private var name = ""
    @State private var ticker = ""
    @State private var currency: CurrencyCode = .krw
    @State private var shares: Double = 0
    @State private var price: Double = 0
    @State private var dps: Double = 0
    @State private var yieldPercent: Double = 0
    @State private var inputByYield = false
    @State private var frequency: PayoutFrequency = .quarterly
    @State private var avgCost: Double = 0
    @State private var hasMaturity = false
    @State private var maturity = Calendar.current.date(byAdding: .year, value: 3, to: .now) ?? .now

    private var effectiveDPS: Double {
        guard kind.laysEggs else { return 0 }
        return inputByYield ? price * yieldPercent / 100 : dps
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && shares >= 0 && (kind == .well || price > 0)
    }

    var body: some View {
        PixelScreen(title: holding == nil ? "새 자산 들이기" : "자산 편집",
                    leading: PixelBarButton(title: "취소") { dismiss() },
                    trailing: PixelBarButton(title: "저장", enabled: isValid) { save() }) {
            PixelSection(title: "어떤 동물로 키울까요?") {
                PixelChoiceGrid(selection: $kind, options: AnimalKind.allCases.map { ($0, "\($0.animalName) · \($0.assetLabel)") }, columns: 1)
                HStack(alignment: .top, spacing: 12) {
                    SpriteIcon(sprite: kind.sprite, pixel: 4)
                    Text(kind.explainer).fixedSize(horizontal: false, vertical: true)
                }
            }

            PixelSection(title: "자산") {
                PixelTextField(label: "이름", text: $name, prompt: "예: 꽥꽥리츠")
                if kind != .well {
                    PixelTextField(label: "티커·종목코드 (선택)", text: $ticker, prompt: "예: QUACK", capitalization: .characters)
                }
                PixelSegmented(selection: $currency, options: CurrencyCode.allCases.map { ($0, $0.label) })
            }

            if kind == .well {
                PixelSection(title: "금액") {
                    PixelNumberField(label: "현금", value: $shares, suffix: currency.rawValue)
                }
            } else {
                PixelSection(title: "보유",
                             footer: "동물 수는 넣은 돈(수량 × 평균 매수가) 기준이라 주가가 내려도 줄지 않아요. 평균 매수가를 모르면 비워 두세요. 현재가로 계산해요.") {
                    PixelNumberField(label: "보유 수량", value: $shares, suffix: "주")
                    PixelNumberField(label: "현재가 (1주)", value: $price, suffix: currency.rawValue)
                    PixelNumberField(label: "평균 매수가", value: $avgCost, suffix: currency.rawValue)
                }
                if kind == .chicken {
                    PixelSection(footer: "만기가 되면 닭이 은퇴해요. 원금을 돌려받으면 ‘만기 회수’로 기록하세요.") {
                        Toggle("만기일 있음", isOn: $hasMaturity).toggleStyle(PixelToggleStyle())
                        if hasMaturity { PixelDateField(label: "만기일", date: $maturity) }
                    }
                }
            }

            if kind.laysEggs {
                PixelSection(title: "배당 (= 알)", footer: summary) {
                    PixelSegmented(selection: $inputByYield, options: [(false, "주당 연 배당금"), (true, "배당률 %")])
                    if inputByYield {
                        PixelNumberField(label: "연 배당률", value: $yieldPercent, suffix: "%")
                    } else {
                        PixelNumberField(label: "주당 연 배당금", value: $dps, suffix: currency.rawValue)
                    }
                    PixelMenuPicker(label: "지급 주기", selection: $frequency,
                                    options: PayoutFrequency.allCases.map { ($0, $0.label) })
                }
            }

            Text("이 앱은 종목을 추천하거나 투자를 권유하지 않아요. 입력한 숫자를 목장으로 보여줄 뿐이에요.")
                .foregroundStyle(Palette.outline.opacity(0.7))
        }
        .onAppear(perform: load)
    }

    private var summary: String {
        let annual = shares * effectiveDPS
        guard annual > 0, price > 0 else {
            return "배당 정보를 넣으면 알이 얼마나 빨리 모이는지 계산해 드려요."
        }
        let yearsPerAnimal = price / annual
        let eggsPerYear = annual / (price / 10)
        return "1년에 알 약 \(Fmt.units(eggsPerYear))개 · 새 \(kind.animalName) 1\(kind.unit)까지 \(Fmt.span(years: yearsPerAnimal)) (세전 기준)"
    }

    private func load() {
        guard let h = holding else { return }
        kind = h.kind
        name = h.name
        ticker = h.ticker
        currency = h.currency
        shares = h.shares
        price = h.price
        dps = h.annualDividendPerShare
        yieldPercent = h.dividendYield * 100
        frequency = h.frequency
        avgCost = h.avgCost
        if let m = h.maturity {
            hasMaturity = true
            maturity = m
        }
    }

    private func save() {
        let finalPrice = kind == .well ? 1 : price
        let finalDPS = effectiveDPS
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let h = holding {
            h.kind = kind
            h.name = trimmed
            h.ticker = ticker
            h.currency = currency
            h.shares = shares
            h.price = finalPrice
            h.annualDividendPerShare = finalDPS
            h.frequency = frequency
            h.avgCost = kind == .well ? 0 : (avgCost > 0 ? avgCost : finalPrice)
            h.maturity = kind == .chicken && hasMaturity ? maturity : nil
        } else {
            let h = Holding(name: trimmed, ticker: ticker, kind: kind, currency: currency,
                            shares: shares, price: finalPrice, annualDividendPerShare: finalDPS,
                            frequency: frequency, sortIndex: (all.map(\.sortIndex).max() ?? -1) + 1)
            h.avgCost = kind == .well ? 0 : (avgCost > 0 ? avgCost : finalPrice)
            h.maturity = kind == .chicken && hasMaturity ? maturity : nil
            context.insert(h)
            FarmAudio.shared.play(.coin)
        }
        try? context.save()
        WidgetSync.push(context: context)
        dismiss()
    }
}

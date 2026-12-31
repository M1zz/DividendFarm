import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppKeys.farmName) private var farmName = AppKeys.defaultFarmName
    @AppStorage(AppKeys.usdkrw) private var usdkrw = AppKeys.defaultRate
    @AppStorage(AppKeys.taxRate) private var taxRate = AppKeys.defaultTax
    @AppStorage(AppKeys.herdUnit) private var herdUnit = AppKeys.defaultHerdUnit
    @AppStorage(AppKeys.musicOn) private var musicOn = true
    @AppStorage(AppKeys.effectsOn) private var effectsOn = true
    @State private var confirmReset = false

    private var herdUnitBinding: Binding<Double> {
        Binding(get: { herdUnit }, set: { herdUnit = max(1_000, $0) })
    }

    private var taxPercent: Binding<Double> {
        Binding(get: { taxRate * 100 }, set: { taxRate = min(100, max(0, $0)) / 100 })
    }

    var body: some View {
        PixelScreen(title: "집 · 설정", trailing: PixelBarButton(title: "닫기") { dismiss() }) {
            PixelSection(title: "목장") {
                PixelTextField(label: "목장 이름", text: $farmName, prompt: AppKeys.defaultFarmName)
            }

            PixelSection(title: "소리", footer: "무음 모드에서는 소리가 나지 않고, 다른 앱에서 듣던 음악과 함께 들려요.") {
                Toggle("배경 음악", isOn: $musicOn).toggleStyle(PixelToggleStyle())
                Toggle("효과음", isOn: $effectsOn).toggleStyle(PixelToggleStyle())
            }
            .onChange(of: musicOn) { _, _ in FarmAudio.shared.updateMusic() }
            .onChange(of: effectsOn) { _, on in if on { FarmAudio.shared.play(.egg) } }

            PixelSection(title: "계산 기준",
                         footer: "환율은 시장에서 건초 솔(SOL)의 값으로 매일 움직여요. 동물 한 마리는 넣은 돈(수량 × 평균 매수가) 기준이라, 비싼 주식 몇 주와 싼 주식 여러 주가 같은 금액이면 같은 크기의 무리가 돼요.") {
                PixelRow(label: "환율 (1솔)", value: Fmt.krw(usdkrw))
                PixelNumberField(label: "배당 세율", value: taxPercent, suffix: "%")
                PixelNumberField(label: "동물 한 마리 =", value: herdUnitBinding, suffix: "콩", integer: true)
            }

            PixelSection(title: "샘플") {
                Button("샘플 목장 불러오기") {
                    SampleFarm.insert(into: context)
                    WidgetSync.push(context: context)
                    FarmAudio.shared.play(.coin)
                }
                .buttonStyle(PixelButtonStyle(color: Palette.cream))
                Button("목장 모두 비우기") { confirmReset = true }
                    .buttonStyle(PixelButtonStyle(color: Palette.pink))
            }

            PixelSection(title: "규칙") {
                rule(Sprites.duck, "배당주·ETF = 오리, 채권 = 닭, 성장주 = 나무, 현금 = 우물. 동물 한 마리는 넣은 돈 \(Fmt.krw(herdUnit))이에요.")
                rule(Sprites.egg, "받은 배당금 = 알. 알 10개 = 1주 살 돈이라, 주가가 오르면 알 1개의 금액도 커져요. 1주까지 남은 금액도 함께 보여줘요.")
                rule(Sprites.duckling, "알로 1주를 살 수 있으면 부화시킬 수 있어요. 실제로 재투자했을 때만 기록하세요. 산 금액만큼 무리가 커져요.")
                rule(Sprites.chicken, "닭(채권)은 정해진 이자를 꼬박꼬박 낳고, 만기에 은퇴하며 원금을 돌려줘요. 오리(배당)는 늘거나 줄 수 있어서, 예상보다 적게 받으면 알려 줘요.")
                rule(Sprites.tree, "나무는 매수가보다 오른 만큼 커지고 열매가 맺혀요. 열매는 팔 때만 딸 수 있어요.")
                rule(Sprites.hive, "금 = 벌통. 꿀은 썩지 않아서 오래 둬도 가치가 남아요. 값이 오르면 꿀 상자가 쌓여요.")
                rule(Sprites.hay, "솔(외국 돈) = 건초 더미. 평소엔 쌓여만 있다가 위기 때 귀해져요.")
                rule(Sprites.wheat, "원자재 = 밀밭. 풍년과 흉년처럼 크게 출렁이고, 물가가 뛸 때 올라요.")
                rule(Sprites.mushroom, "암호화폐 = 버섯. 하룻밤 새 솟았다가 사라져요. 넷 다 알(배당)은 없어요.")
                rule(Sprites.cloud, "주가가 매수가보다 내려가면 우리 위에 구름이나 비가 와요. 날씨일 뿐, 동물은 아프지도 줄지도 않아요.")
                rule(Sprites.coin, "판 자산은 시장으로 떠나요. 판 돈을 우물에 부으면 현금으로 목장에 남아요.")
            }

            Text("배당 목장은 종목을 추천하거나 투자를 권유하지 않아요. 모든 데이터는 이 기기에만 저장돼요.")
                .foregroundStyle(Palette.outline.opacity(0.7))
        }
        .onDisappear { WidgetSync.push(context: context) }
        .pixelConfirm(isPresented: $confirmReset, title: "목장의 모든 자산과 기록을 지울까요?",
                      message: "되돌릴 수 없어요. 연습 목장은 그대로예요.", confirmTitle: "모두 지우기") {
            SampleFarm.removeAll(from: context)
            WidgetSync.push(context: context)
        }
    }

    private func rule(_ sprite: Sprite, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            SpriteIcon(sprite: sprite, pixel: 2).frame(width: 34)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

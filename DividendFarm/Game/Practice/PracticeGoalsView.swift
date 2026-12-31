import SwiftUI

/// The bucket list: dreams, the assets each one needs, and how fast the farm got there.
struct PracticeGoalsView: View {
    let store: PracticeStore
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var newAmount = 50_000_000.0
    @State private var buying: PracticeGoal?
    @State private var confirmBuy = false

    var body: some View {
        PixelScreen(title: String(localized: "꿈 목록"), trailing: PixelBarButton(title: String(localized: "닫기")) { dismiss() }) {
            PixelSection(title: String(localized: "어떻게 하나요")) {
                Text("꿈마다 필요한 자산이 있어요. 목장 가치가 거기에 닿는 데 걸린 시간이 기록이에요. 가장 짧은 시간에 닿는 게 목표예요.")
                PixelRow(label: String(localized: "지금 목장 가치"), value: Fmt.krw(store.totalValue))
                PixelRow(label: String(localized: "이번 시즌 흐른 시간"), value: PracticeGoal.span(months: store.state.month))
            }

            if let g = store.pinnedGoal {
                PixelSection(title: String(localized: "🎯 지금 좇는 꿈"), fill: Color(hex: 0xFFF1B8)) { goalBody(g, pinned: true) }
            }

            let dreams = store.goals.filter { $0.kind == .buy && $0.id != store.state.pinnedGoal }
            if !dreams.isEmpty {
                PixelSection(title: String(localized: "버킷리스트")) {
                    ForEach(Array(dreams.enumerated()), id: \.element.id) { i, g in
                        if i > 0 { PixelDivider() }
                        goalBody(g, pinned: false)
                    }
                }
            }

            let feats = store.goals.filter { $0.kind != .buy && $0.id != store.state.pinnedGoal }
            if !feats.isEmpty {
                PixelSection(title: String(localized: "이루고 싶은 것"), footer: String(localized: "알은 지금 가진 동물이 한 해 동안 낳을 세후 알로 계산해요.")) {
                    ForEach(Array(feats.enumerated()), id: \.element.id) { i, g in
                        if i > 0 { PixelDivider() }
                        goalBody(g, pinned: false)
                    }
                }
            }

            PixelSection(title: String(localized: "내 꿈 적기"), footer: String(localized: "이루고 싶은 것과 거기에 필요한 돈을 직접 정해요. 다음 시즌에도 남아요.")) {
                PixelTextField(label: String(localized: "꿈"), text: $newName, prompt: String(localized: "예: 작은 카페 열기"))
                PixelNumberField(label: String(localized: "필요한 자산"), value: $newAmount, suffix: String(localized: "콩"), integer: true)
                Button("⭐️ 꿈 목록에 넣고 좇기") {
                    store.addGoal(name: newName.trimmingCharacters(in: .whitespaces), amount: newAmount)
                    newName = ""
                    FarmAudio.shared.play(.coin)
                }
                .buttonStyle(PixelButtonStyle())
                .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty || newAmount <= 0)
            }
        }
        .onAppear { store.checkGoals() }
        .pixelConfirm(isPresented: $confirmBuy, title: String(localized: "\(buying?.title ?? "") 꿈을 이룰까요?"),
                      message: String(localized: "우물에서 \(Fmt.krw(buying?.amount ?? 0))이 나가요. 쓴 돈은 돌아오지 않고, 그만큼 목장이 작아져요."),
                      confirmTitle: String(localized: "이루기")) {
            if let g = buying, store.buyGoal(g.id) { FarmAudio.shared.play(.hatch) }
        }
    }

    @ViewBuilder
    private func goalBody(_ g: PracticeGoal, pinned: Bool) -> some View {
        let progress = store.goalProgress(g)
        Text(g.title).font(.px(17, bold: true))
        PixelRow(label: needLabel(g), value: Fmt.krw(store.goalTarget(g)))
        if g.isBought {
            Text("✅ 이룬 꿈이에요. \(PracticeGoal.span(months: g.reachedMonth ?? 0)) 만에 닿았어요.")
        } else {
            ProgressBar(value: progress)
            if let reached = g.reachedMonth {
                PixelRow(label: String(localized: "도달"), value: String(localized: "\(PracticeGoal.span(months: reached)) 걸림"))
            } else {
                PixelRow(label: String(localized: "지금"), value: "\(Fmt.krw(store.goalNow(g))) (\(Fmt.percent(progress)))")
                if let par = store.savingOnlyMonths(g) {
                    PixelRow(label: String(localized: "투자 없이 모으기만 하면"), value: par <= 0 ? String(localized: "곧 닿아요") : PracticeGoal.span(months: par))
                }
            }
        }
        if let best = store.state.goalRecords?[g.id] {
            PixelRow(label: String(localized: "🏆 최고 기록"), value: PracticeGoal.span(months: best))
        }
        if !g.isBought {
            if g.kind == .buy && g.isReached {
                if store.state.cash >= g.amount {
                    Button("🎉 우물 돈으로 꿈 이루기") {
                        buying = g
                        confirmBuy = true
                    }
                    .buttonStyle(PixelButtonStyle())
                } else {
                    Text("이루려면 우물에 \(Fmt.krw(g.amount - store.state.cash))이 더 있어야 해요. 자산을 팔아 우물을 채우면 돼요.")
                        .foregroundStyle(Palette.outline.opacity(0.8))
                }
            }
            if !pinned && !g.isReached {
                Button("🎯 이 꿈 좇기") {
                    store.pinGoal(g.id)
                    FarmAudio.shared.play(.coin)
                }
                .buttonStyle(PixelButtonStyle(color: Palette.cream))
            }
        }
        if g.custom == true {
            Button("지우기") { store.removeGoal(g.id) }
                .buttonStyle(PixelButtonStyle(color: Palette.pink))
        }
    }

    private func needLabel(_ g: PracticeGoal) -> String {
        switch g.kind {
        case .buy, .worth: return String(localized: "필요한 자산")
        case .eggsFixed: return String(localized: "한 해 운영비")
        case .eggsAll: return String(localized: "한 해 지출")
        }
    }
}

/// A chunky pixel progress bar.
private struct ProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { geo in
            Rectangle().fill(Palette.leafDark).frame(width: geo.size.width * min(1, max(0, value)))
        }
        .frame(height: 14)
        .background(Color.white.opacity(0.85))
        .overlay(Rectangle().strokeBorder(Palette.outline, lineWidth: 2))
        .accessibilityHidden(true)
    }
}

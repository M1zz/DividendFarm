import AppIntents

/// "내 목장 얼마야?"에 앱을 열지 않고 답한다.
struct FarmValueIntent: AppIntent {
    static let title: LocalizedStringResource = "내 목장 가치"
    static let description = IntentDescription("우물과 자산, 알을 더한 지금 목장의 가치를 알려 줍니다.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let store = PracticeStore.shared
        guard store.state.setupDone else {
            return .result(value: "", dialog: "아직 목장을 시작하지 않았어요.")
        }
        let value = Fmt.krw(store.totalValue)
        return .result(value: value, dialog: "지금 목장 가치는 \(value)이에요.")
    }
}

struct FarmShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: FarmValueIntent(), phrases: ["How is my farm in \(.applicationName)"],
                    shortTitle: "내 목장 가치", systemImageName: "leaf")
    }
}

import LeeoKit
import SwiftUI

@main
struct DividendFarmApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() { LeeoKit.bootstrap(FarmSpec.self) }

    var body: some Scene {
        WindowGroup {
            PracticeGameView()
                .font(.px())
                .tint(Palette.orange)
                .preferredColorScheme(.light)
                .onAppear { FarmAudio.shared.start() }
                .leeoCelebrations(appName: FarmSpec.displayName)
                .leeoSatisfactionCheck(FarmSpec.self)
                .leeoFeedbackReplyNotice(FarmSpec.self)
                #if DEBUG
                // iPad store shots: the date up there follows the system language, not the app's.
                .statusBarHidden(ProcessInfo.processInfo.arguments.contains("-hideStatusBar"))
                #endif
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: FarmAudio.shared.resume()
            case .background: FarmAudio.shared.pause()
            default: break
            }
        }
    }
}

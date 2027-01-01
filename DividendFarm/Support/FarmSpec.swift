import Foundation
import LeeoKit

/// LeeoKit 계약. 의견 · 리뷰 요청 · 사용 통계 · 크래시 진단 · 백업이 여기서 켜진다.
/// 목장 기록과 직접 적은 꿈은 보내지 않는다.
enum FarmSpec: LeeoAppSpec {
    static let appName = "배당목장"
    static let developerEmail = "leeo@kakao.com"

    static let feedback = LeeoFeedbackConfig(
        containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
        appIdentifier: "com.leeo.DividendFarm"
    )

    private static let isKorean = Bundle.main.preferredLocalizations.first == "ko"
    static let legal = LeeoLegalConfig(
        privacyURL: URL(string: "https://m1zz.github.io/DividendFarm/\(isKorean ? "ko/" : "")privacy.html")!,
        supportURL: URL(string: "https://m1zz.github.io/DividendFarm/\(isKorean ? "ko/" : "")support.html")!,
        createsAccounts: false
    )

    static let monetization = LeeoMonetization.free
    static let analytics: any LeeoAnalytics = LeeoUsageAnalytics(spec: FarmSpec.self)

    static let capabilities = LeeoCapabilities(
        implemented: [.crashReporting, .analytics, .feedbackChannel, .policyLinks, .supportPage, .automatedTests],
        notApplicable: [.accountDeletion: "계정이 없다."]
    )
}

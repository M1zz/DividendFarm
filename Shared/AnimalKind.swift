import Foundation

/// Asset class ↔ farm animal mapping.
enum AnimalKind: String, Codable, CaseIterable, Identifiable {
    case duck      // dividend stock / ETF
    case chicken   // bond / interest
    case tree      // growth stock (no payout)
    case well      // cash

    var id: String { rawValue }

    var assetLabel: String {
        switch self {
        case .duck: return "배당주 · ETF"
        case .chicken: return "채권 · 이자"
        case .tree: return "성장주"
        case .well: return "현금"
        }
    }

    var animalName: String {
        switch self {
        case .duck: return "오리"
        case .chicken: return "닭"
        case .tree: return "나무"
        case .well: return "우물"
        }
    }

    var unit: String {
        switch self {
        case .duck, .chicken: return "마리"
        case .tree: return "그루"
        case .well: return ""
        }
    }

    var title: String { "\(animalName) — \(assetLabel)" }

    var laysEggs: Bool { self == .duck || self == .chicken }

    var explainer: String {
        switch self {
        case .duck:
            return "배당이 들어오면 알을 낳아요. 알 10개(= 1주 살 돈)가 모이면 그 배당금으로 1주를 더 사서 무리가 커져요. 배당은 회사 사정에 따라 늘거나 줄 수 있어요."
        case .chicken:
            return "정해진 이자를 꼬박꼬박 알로 낳아요. 만기일을 넣으면, 만기에 닭이 은퇴하고 원금이 돌아와요."
        case .tree:
            return "알을 낳지 않고 키만 자라요. 오른 만큼 나무가 커지고 열매가 맺히지만, 열매는 팔 때만 딸 수 있어요."
        case .well:
            return "아무것도 낳지 않지만, 급할 때 목장을 지켜줘요."
        }
    }
}

enum PayoutFrequency: Int, Codable, CaseIterable, Identifiable {
    case monthly = 12
    case quarterly = 4
    case semiannual = 2
    case annual = 1

    var id: Int { rawValue }
    var perYear: Double { Double(rawValue) }

    var label: String {
        switch self {
        case .monthly: return "월배당"
        case .quarterly: return "분기배당"
        case .semiannual: return "반기배당"
        case .annual: return "연배당"
        }
    }
}

enum CurrencyCode: String, Codable, CaseIterable, Identifiable {
    case krw = "KRW"
    case usd = "USD"

    var id: String { rawValue }
    var fractionDigits: Int { self == .krw ? 0 : 2 }

    var label: String {
        switch self {
        case .krw: return "원 (KRW)"
        case .usd: return "달러 (USD)"
        }
    }
}

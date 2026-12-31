import Foundation

/// Asset class ↔ farm animal mapping.
enum AnimalKind: String, Codable, CaseIterable, Identifiable {
    case duck      // dividend stock / ETF
    case chicken   // bond / interest
    case tree      // growth stock (no payout)
    case hive      // gold: honey never spoils
    case hay       // dollars / foreign currency: the stack everyone wants in a storm
    case wheat     // commodities: good and bad harvests
    case mushroom  // crypto: up overnight, gone overnight
    case well      // cash

    var id: String { rawValue }

    var assetLabel: String {
        switch self {
        case .duck: return String(localized: "배당주 · ETF")
        case .chicken: return String(localized: "채권 · 이자")
        case .tree: return String(localized: "성장주")
        case .hive: return String(localized: "금")
        case .hay: return String(localized: "솔 · 외국 돈")
        case .wheat: return String(localized: "원자재")
        case .mushroom: return String(localized: "암호화폐")
        case .well: return String(localized: "현금")
        }
    }

    var animalName: String {
        switch self {
        case .duck: return String(localized: "오리")
        case .chicken: return String(localized: "닭")
        case .tree: return String(localized: "나무")
        case .hive: return String(localized: "벌통")
        case .hay: return String(localized: "건초 더미")
        case .wheat: return String(localized: "밀밭")
        case .mushroom: return String(localized: "버섯")
        case .well: return String(localized: "우물")
        }
    }

    var emoji: String {
        switch self {
        case .duck: return "🦆"
        case .chicken: return "🐔"
        case .tree: return "🌳"
        case .hive: return "🍯"
        case .hay: return "🧺"
        case .wheat: return "🌾"
        case .mushroom: return "🍄"
        case .well: return "🪣"
        }
    }

    var title: String { "\(animalName) · \(assetLabel)" }

    var laysEggs: Bool { self == .duck || self == .chicken }

    /// No payouts, only a price that moves: trees, hives, hay, wheat and mushrooms.
    var growsOnly: Bool { !laysEggs && self != .well }

    var explainer: String {
        switch self {
        case .duck:
            return String(localized: "배당이 들어오면 알을 낳아요. 알 10개(= 1주 살 돈)가 모이면 그 배당금으로 1주를 더 사서 무리가 커져요. 배당은 회사 사정에 따라 늘거나 줄 수 있어요.")
        case .chicken:
            return String(localized: "정해진 이자를 꼬박꼬박 알로 낳아요. 만기가 되면 닭이 은퇴하고 원금이 우물로 돌아와요.")
        case .tree:
            return String(localized: "알을 낳지 않고 키만 자라요. 오른 만큼 나무가 커지고 열매가 맺히지만, 열매는 팔 때만 딸 수 있어요.")
        case .hive:
            return String(localized: "꿀은 썩지 않아요. 알은 없지만 오래 둬도 가치가 남고, 폭풍이 오면 오히려 귀해져요. 값이 오르면 꿀 상자가 한 층씩 쌓여요.")
        case .hay:
            return String(localized: "날이 좋을 땐 그냥 쌓여 있지만, 폭풍(위기)이 오면 모두가 찾아서 값이 올라요. 환율이 오르면 더미가 높아져요.")
        case .wheat:
            return String(localized: "원유나 곡물 같은 원자재예요. 날씨에 따라 풍년과 흉년이 갈리듯 크게 출렁이고, 물가가 뛸 때 값이 올라요. 알은 없어요.")
        case .mushroom:
            return String(localized: "하룻밤 새 솟았다가 사라져요. 알이 없고 가장 크게 출렁여요. 잃어도 괜찮은 만큼만 심어요.")
        case .well:
            return String(localized: "아무것도 낳지 않지만, 급할 때 목장을 지켜줘요.")
        }
    }
}

enum CurrencyCode: String, Codable, CaseIterable, Identifiable {
    case krw = "KRW"
    case usd = "USD"

    var id: String { rawValue }
    var fractionDigits: Int { self == .krw ? 0 : 2 }
}

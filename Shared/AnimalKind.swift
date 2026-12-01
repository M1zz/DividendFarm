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
        case .duck: return "배당주 · ETF"
        case .chicken: return "채권 · 이자"
        case .tree: return "성장주"
        case .hive: return "금"
        case .hay: return "솔 · 외국 돈"
        case .wheat: return "원자재"
        case .mushroom: return "암호화폐"
        case .well: return "현금"
        }
    }

    var animalName: String {
        switch self {
        case .duck: return "오리"
        case .chicken: return "닭"
        case .tree: return "나무"
        case .hive: return "벌통"
        case .hay: return "건초 더미"
        case .wheat: return "밀밭"
        case .mushroom: return "버섯"
        case .well: return "우물"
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

    var unit: String {
        switch self {
        case .duck, .chicken: return "마리"
        case .tree: return "그루"
        case .hive: return "통"
        case .hay: return "더미"
        case .wheat: return "이랑"
        case .mushroom: return "송이"
        case .well: return ""
        }
    }

    var title: String { "\(animalName) — \(assetLabel)" }

    var laysEggs: Bool { self == .duck || self == .chicken }

    /// No payouts, only a price that moves: trees, hives, hay, wheat and mushrooms.
    var growsOnly: Bool { !laysEggs && self != .well }

    var explainer: String {
        switch self {
        case .duck:
            return "배당이 들어오면 알을 낳아요. 알 10개(= 1주 살 돈)가 모이면 그 배당금으로 1주를 더 사서 무리가 커져요. 배당은 회사 사정에 따라 늘거나 줄 수 있어요."
        case .chicken:
            return "정해진 이자를 꼬박꼬박 알로 낳아요. 만기일을 넣으면, 만기에 닭이 은퇴하고 원금이 돌아와요."
        case .tree:
            return "알을 낳지 않고 키만 자라요. 오른 만큼 나무가 커지고 열매가 맺히지만, 열매는 팔 때만 딸 수 있어요."
        case .hive:
            return "꿀은 썩지 않아요. 알은 없지만 오래 둬도 가치가 남고, 폭풍이 오면 오히려 귀해져요. 값이 오르면 꿀 상자가 한 층씩 쌓여요."
        case .hay:
            return "날이 좋을 땐 그냥 쌓여 있지만, 폭풍(위기)이 오면 모두가 찾아서 값이 올라요. 환율이 오르면 더미가 높아져요."
        case .wheat:
            return "원유나 곡물 같은 원자재예요. 날씨에 따라 풍년과 흉년이 갈리듯 크게 출렁이고, 물가가 뛸 때 값이 올라요. 알은 없어요."
        case .mushroom:
            return "하룻밤 새 솟았다가 사라져요. 알이 없고 가장 크게 출렁여요. 잃어도 괜찮은 만큼만 심어요."
        case .well:
            return "아무것도 낳지 않지만, 급할 때 목장을 지켜줘요."
        }
    }

    // MARK: Wording for buying, selling and status

    /// Button for adding more.
    var addTitle: String {
        switch self {
        case .duck, .chicken: return "🐣 부화시키기"
        case .tree: return "🌱 더 심기"
        case .hive: return "🍯 벌통 더 들이기"
        case .hay: return "🧺 건초 더 쌓기"
        case .wheat: return "🌾 밀 더 심기"
        case .mushroom: return "🍄 버섯 더 심기"
        case .well: return "💧 우물 채우기"
        }
    }

    var addNote: String {
        switch self {
        case .duck, .chicken: return "모인 알로 새 \(animalName)를 부화시켜요"
        case .tree: return "나무를 더 심어요"
        case .hive: return "벌통을 더 들여요"
        case .hay: return "건초를 더 쌓아요"
        case .wheat: return "밀을 더 심어요"
        case .mushroom: return "버섯을 더 심어요"
        case .well: return "우물에 물을 채워요"
        }
    }

    var addedMessage: String {
        switch self {
        case .duck: return "새 오리가 부화했어요!"
        case .chicken: return "새 닭이 부화했어요!"
        case .tree: return "새 나무를 심었어요!"
        case .hive: return "새 벌통을 들였어요!"
        case .hay: return "건초를 더 쌓았어요!"
        case .wheat: return "밀을 더 심었어요!"
        case .mushroom: return "버섯을 더 심었어요!"
        case .well: return "우물이 차올랐어요!"
        }
    }

    var sellTitle: String {
        switch self {
        case .duck, .chicken: return "시장에 보내기"
        case .tree: return "열매 거두기"
        case .hive: return "꿀 뜨기"
        case .hay: return "건초 내다 팔기"
        case .wheat: return "밀 거두기"
        case .mushroom: return "버섯 따기"
        case .well: return "우물물 뜨기"
        }
    }

    var sellEmoji: String {
        switch self {
        case .duck, .chicken, .hay: return "🧺"
        case .tree: return "🪓"
        case .hive: return "🍯"
        case .wheat: return "🌾"
        case .mushroom: return "🍄"
        case .well: return "🪣"
        }
    }

    var sellNote: String {
        switch self {
        case .duck, .chicken: return "판 만큼 \(animalName)가 목장을 떠나요."
        case .tree: return "판 만큼 나무를 베고 열매(이익)를 거둬요."
        case .hive: return "판 만큼 벌통을 내보내고 꿀(이익)을 떠요."
        case .hay: return "판 만큼 건초를 실어 보내요."
        case .wheat: return "판 만큼 밀을 베어 시장에 내요."
        case .mushroom: return "판 만큼 버섯을 따요."
        case .well: return "우물에서 현금을 꺼내요."
        }
    }

    /// Status words when the price is above / below the average cost (price-only assets).
    var growthWords: (up: String, down: String) {
        switch self {
        case .hive: return ("꿀이 차오르는 중", "꿀이 줄어든 중")
        case .hay: return ("더미가 높아진 중", "더미가 낮아진 중")
        case .wheat: return ("이삭이 여무는 중", "흉년으로 마른 중")
        case .mushroom: return ("밤새 쑥 솟은 중", "밤새 쪼그라든 중")
        default: return ("쑥쑥 자라는 중", "잠시 움츠린 중")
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

    /// The game world's own money. Raw values are only storage keys left from before the game had its own currency.
    var symbol: String { self == .krw ? "콩" : "솔" }

    var label: String {
        switch self {
        case .krw: return "콩"
        case .usd: return "솔 (외국 돈)"
        }
    }
}

import Foundation

/// Words only the bookkeeping farm uses.
extension AnimalKind {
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

extension CurrencyCode {
    var label: String {
        switch self {
        case .krw: return "콩"
        case .usd: return "솔 (외국 돈)"
        }
    }
}

extension Fmt {
    /// "약 4개월" / "약 2.5년"
    static func span(years: Double) -> String {
        guard years.isFinite, years > 0 else { return "-" }
        if years < 1 { return "약 \(max(1, Int((years * 12).rounded())))개월" }
        return "약 " + years.formatted(.number.precision(.fractionLength(0...1))) + "년"
    }
}

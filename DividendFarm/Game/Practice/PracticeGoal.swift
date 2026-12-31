import Foundation

/// A dream on the bucket list: something that needs a certain amount of assets.
/// The game is to get the farm to that size in as few months as possible.
struct PracticeGoal: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        /// A dream that costs money: reach the amount, then pay for it from the well.
        case buy
        /// The farm itself being worth this much.
        case worth
        /// A year's eggs paying for the farm's running costs / for all spending.
        case eggsFixed, eggsAll
    }

    var id: String
    var emoji: String
    var name: String
    var kind: Kind
    /// Assets needed, in 콩 (unused for the egg goals).
    var amount: Double
    var custom: Bool?
    /// Months into the season when the farm first got there.
    var reachedMonth: Int?
    /// Trading day the dream was actually paid for.
    var doneDay: Int?

    var isReached: Bool { reachedMonth != nil }
    var isBought: Bool { doneDay != nil }
    var title: String { "\(emoji) \(name)" }

    static let presets: [PracticeGoal] = [
        PracticeGoal(id: "dog", emoji: "🐕", name: String(localized: "양치기 개 들이기"), kind: .buy, amount: 15_000_000),
        PracticeGoal(id: "trip", emoji: "⛵", name: String(localized: "바다 건너 여행"), kind: .buy, amount: 30_000_000),
        PracticeGoal(id: "truck", emoji: "🛻", name: String(localized: "목장 트럭"), kind: .buy, amount: 60_000_000),
        PracticeGoal(id: "rest", emoji: "🌴", name: String(localized: "일 년 쉬어 가기"), kind: .buy, amount: 100_000_000),
        PracticeGoal(id: "home", emoji: "🏡", name: String(localized: "언덕 위 새 집"), kind: .buy, amount: 300_000_000),
        PracticeGoal(id: "worth1", emoji: "🥇", name: String(localized: "목장 가치 1억 콩"), kind: .worth, amount: 100_000_000),
        PracticeGoal(id: "worth10", emoji: "👑", name: String(localized: "목장 가치 10억 콩"), kind: .worth, amount: 1_000_000_000),
        PracticeGoal(id: "eggsFixed", emoji: "🥚", name: String(localized: "알로 목장 운영비 내기"), kind: .eggsFixed, amount: 0),
        PracticeGoal(id: "eggsAll", emoji: "🕊️", name: String(localized: "알만으로 살기"), kind: .eggsAll, amount: 0),
    ]

    /// "2년 3개월"
    static func span(months: Int) -> String {
        let y = months / 12, m = months % 12
        if y == 0 { return String(localized: "\(m)개월") }
        return m == 0 ? String(localized: "\(y)년") : String(localized: "\(y)년 \(m)개월")
    }
}

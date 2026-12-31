import Foundation

/// Something that really happened in markets, replayed on the made-up assets.
/// When and which one happens is random; the size and shape follow the real event.
/// The assets stay fictional: only the kind of shock (who fell, who held up, how long it took) is borrowed.
struct MarketScenario: Identifiable {
    let id: String
    /// "2008년 세계 금융위기"
    let title: String
    /// What the practice market announces.
    let headline: String
    /// What actually happened, with real numbers.
    let story: String
    /// Dark sky, lightning and an automatic pause.
    let isStorm: Bool
    /// How many months the shock lasts.
    let months: ClosedRange<Int>
    /// Whole-market move per month (scaled by each asset's beta).
    let hit: ClosedRange<Double>
    /// Extra move per month for single assets, by practice asset id.
    let sector: [String: Double]
    /// Months the market takes to come back afterwards.
    let recovery: ClosedRange<Int>
    /// Share of the move that is undone during recovery (1 = back to where it was).
    let rebound: Double
    /// Multiplies each dividend payer's cut risk when the shock starts (0 = no cuts).
    let cutBoost: Double
    /// Relative chance of being picked.
    let weight: Double

    /// Old saves and anything unknown fall back to this plain storm.
    static let plain = MarketScenario(
        id: "plain", title: String(localized: "폭풍"), headline: String(localized: "폭풍 경보! 다음 몇 달 시장 전체가 흔들릴 거예요"), story: "",
        isStorm: true, months: 1...3, hit: -0.08 ... -0.045, sector: [:], recovery: 8...13, rebound: 1.05,
        cutBoost: 1, weight: 0)

    static func find(_ id: String?) -> MarketScenario { all.first { $0.id == id } ?? plain }

    /// Weighted pick, never the same event twice in a row.
    static func pick(_ rng: inout SeededRandom, not last: String?) -> MarketScenario {
        let pool = all.filter { $0.id != last }
        var roll = rng.double() * pool.reduce(0) { $0 + $1.weight }
        for s in pool {
            roll -= s.weight
            if roll <= 0 { return s }
        }
        return pool.last ?? plain
    }

    static let all: [MarketScenario] = [
        MarketScenario(
            id: "oil1973", title: String(localized: "1973년 오일 쇼크"),
            headline: String(localized: "기름값이 치솟아요. 물가가 뛰고 시장이 오래 흔들릴 거예요"),
            story: String(localized: "1973년 석유 수출국들이 원유 공급을 줄이자 유가가 4배 가까이 뛰었어요. 미국 주가는 2년 사이 절반 가까이 떨어졌고, 물가가 올라 채권도 힘들었어요."),
            isStorm: true, months: 5...8, hit: -0.065 ... -0.045,
            sector: ["gov": -0.008, "corp": -0.01, "grain": 0.08, "gold": 0.04],
            recovery: 14...20, rebound: 1.0, cutBoost: 1, weight: 0.7),
        MarketScenario(
            id: "black1987", title: String(localized: "1987년 블랙 먼데이"),
            headline: String(localized: "시장이 하루아침에 무너졌어요. 이유도 분명하지 않아요"),
            story: String(localized: "1987년 10월 19일 미국 다우 지수가 하루에 22.6% 떨어졌어요. 하루 낙폭으로는 지금도 최대 기록이에요. 2년쯤 뒤 전 고점을 되찾았어요."),
            isStorm: true, months: 1...1, hit: -0.2 ... -0.15,
            sector: ["gov": 0.01, "gold": 0.005],
            recovery: 10...16, rebound: 1.05, cutBoost: 0, weight: 0.8),
        MarketScenario(
            id: "japan1990", title: String(localized: "1990년 일본 버블 붕괴"),
            headline: String(localized: "부풀었던 거품이 꺼져요. 이번에는 회복이 아주 더딜 수 있어요"),
            story: String(localized: "일본 닛케이 지수는 1989년 말 38,915로 정점을 찍은 뒤 무너졌고, 그 기록을 다시 넘은 건 34년 뒤인 2024년이었어요. 모든 하락이 금방 회복되지는 않아요."),
            isStorm: true, months: 5...8, hit: -0.06 ... -0.04,
            sector: ["reit": -0.04],
            recovery: 18...24, rebound: 0.6, cutBoost: 1, weight: 0.4),
        MarketScenario(
            id: "asia1997", title: String(localized: "1997년 아시아 외환위기"),
            headline: String(localized: "나라에 외환이 바닥났어요. 회사들이 쓰러지고 시장이 급락해요"),
            story: String(localized: "1997년 한국은 외환이 바닥나 IMF 구제금융을 받았어요. 코스피는 1년 사이 절반 넘게 떨어졌고 원·달러 환율은 한때 두 배 넘게 뛰었어요. 그 뒤 1년 만에 주가는 크게 되돌아왔어요."),
            isStorm: true, months: 3...5, hit: -0.09 ... -0.06,
            sector: ["corp": -0.02, "reit": -0.02, "usd": 0.15, "gold": 0.03, "grain": -0.03],
            recovery: 10...14, rebound: 1.05, cutBoost: 1.5, weight: 1),
        MarketScenario(
            id: "dotcom2000", title: String(localized: "2000년 닷컴 버블 붕괴"),
            headline: String(localized: "기술주 거품이 터졌어요. 성장주가 특히 크게 떨어져요"),
            story: String(localized: "2000년 3월 정점을 찍은 미국 나스닥 지수는 2002년 10월까지 약 78% 떨어졌고, 고점을 되찾는 데 15년이 걸렸어요. 같은 기간 국채는 올랐어요."),
            isStorm: true, months: 4...6, hit: -0.03 ... -0.015,
            sector: ["tech": -0.09, "bio": -0.06, "gov": 0.004, "usd": 0.01, "gold": 0.005],
            recovery: 14...20, rebound: 0.8, cutBoost: 0.5, weight: 1),
        MarketScenario(
            id: "gfc2008", title: String(localized: "2008년 세계 금융위기"),
            headline: String(localized: "큰 은행이 무너졌어요. 금융과 부동산부터 시장 전체가 급락해요"),
            story: String(localized: "2008년 9월 미국 투자은행 리먼 브러더스가 파산했어요. S&P 500은 고점에서 약 57% 떨어졌다가 2013년에 전 고점을 넘었어요. 배당을 줄인 회사가 많았고, 국채와 달러는 올랐어요."),
            isStorm: true, months: 3...5, hit: -0.1 ... -0.07,
            sector: ["reit": -0.05, "corp": -0.03, "gov": 0.01, "usd": 0.07, "gold": 0.015, "grain": -0.1],
            recovery: 12...18, rebound: 1.05, cutBoost: 2, weight: 1),
        MarketScenario(
            id: "downgrade2011", title: String(localized: "2011년 미국 신용등급 강등"),
            headline: String(localized: "가장 안전하다던 나라의 신용등급이 내려갔어요"),
            story: String(localized: "2011년 8월 신용평가사 S&P가 미국 국가신용등급을 AAA에서 AA+로 낮췄어요. 주가는 급락했지만, 정작 미국 국채는 안전 자산으로 몰린 돈 덕에 올랐고, 금값은 사상 최고를 썼어요."),
            isStorm: true, months: 1...2, hit: -0.07 ... -0.05,
            sector: ["gov": 0.012, "gold": 0.06, "usd": 0.03],
            recovery: 5...8, rebound: 1.05, cutBoost: 0, weight: 0.8),
        MarketScenario(
            id: "taper2013", title: String(localized: "2013년 긴축 발작"),
            headline: String(localized: "돈 풀기를 줄인다는 말에 금리가 뛰어요. 채권과 리츠가 흔들려요"),
            story: String(localized: "2013년 5월 미국 연준 의장이 돈 풀기를 줄일 수 있다고 말하자 채권 금리가 뛰었어요. 채권과 리츠, 고배당주 가격이 떨어졌지만 주식 시장 전체는 그해 크게 올랐어요."),
            isStorm: false, months: 2...3, hit: 0 ... 0,
            sector: ["gov": -0.015, "corp": -0.015, "reit": -0.05, "quack": -0.02, "gold": -0.06],
            recovery: 6...9, rebound: 0.9, cutBoost: 0, weight: 0.8),
        MarketScenario(
            id: "covid2020", title: String(localized: "2020년 코로나 팬데믹"),
            headline: String(localized: "전염병으로 세상이 멈췄어요. 시장이 한 달 만에 급락해요"),
            story: String(localized: "2020년 2~3월 코로나19로 S&P 500이 한 달 남짓 만에 약 34% 떨어졌어요. 그런데 그해 8월 전 고점을 되찾았어요. 역사상 가장 빠른 급락이자 가장 빠른 회복이었어요."),
            isStorm: true, months: 1...1, hit: -0.26 ... -0.2,
            sector: ["reit": -0.08, "bio": 0.1, "tech": 0.03, "gold": 0.03, "usd": 0.04, "grain": -0.15, "coin": -0.15],
            recovery: 4...6, rebound: 1.15, cutBoost: 1.5, weight: 1),
        MarketScenario(
            id: "rates2022", title: String(localized: "2022년 금리 급등"),
            headline: String(localized: "물가를 잡으려고 금리를 빠르게 올려요. 주식과 채권이 함께 내려요"),
            story: String(localized: "2022년 미국 연준은 기준금리를 한 해에 4.25%포인트 올렸어요. 주식과 채권이 함께 떨어진 드문 해였고, 나스닥 지수는 약 33% 내렸어요. 비트코인은 60% 넘게 떨어졌고 달러는 강해졌어요."),
            isStorm: true, months: 6...9, hit: -0.025 ... -0.015,
            sector: ["tech": -0.025, "bio": -0.02, "reit": -0.02, "gov": -0.012, "corp": -0.012, "usd": 0.02, "grain": 0.02, "coin": -0.08, "gold": -0.005],
            recovery: 10...14, rebound: 1.0, cutBoost: 0, weight: 1),
        MarketScenario(
            id: "boom1990s", title: String(localized: "1990년대 인터넷 붐"),
            headline: String(localized: "새 기술에 대한 기대로 성장주가 달아올라요"),
            story: String(localized: "1995년부터 2000년 초까지 미국 나스닥 지수는 5배 넘게 올랐어요. 그 끝이 닷컴 버블 붕괴였어요. 오를 때는 끝이 보이지 않아요."),
            isStorm: false, months: 6...10, hit: 0.01 ... 0.02,
            sector: ["tech": 0.05, "bio": 0.03],
            recovery: 8...12, rebound: 0.5, cutBoost: 0, weight: 0.9),
        MarketScenario(
            id: "rally2020", title: String(localized: "2020~2021년 유동성 랠리"),
            headline: String(localized: "금리가 내리고 돈이 풀려요. 시장 전체가 빠르게 올라요"),
            story: String(localized: "코로나 이후 각국이 금리를 내리고 돈을 풀자, S&P 500은 2020년 3월 저점에서 2021년 말까지 2배 넘게 올랐어요. 이듬해 금리가 오르며 그 일부를 돌려줬어요."),
            isStorm: false, months: 5...8, hit: 0.02 ... 0.035,
            sector: ["tech": 0.03, "coin": 0.15, "grain": 0.03, "usd": -0.01],
            recovery: 8...12, rebound: 0.3, cutBoost: 0, weight: 0.9),
        MarketScenario(
            id: "ai2023", title: String(localized: "2023년 AI 붐"),
            headline: String(localized: "새 기술 열풍이 불어요. 몇몇 성장주가 시장을 끌고 가요"),
            story: String(localized: "2023년 생성형 AI 열풍으로 미국 나스닥 지수가 한 해에 약 43% 올랐어요. 오른 몫의 대부분은 몇 안 되는 큰 기술 회사에서 나왔어요."),
            isStorm: false, months: 4...7, hit: 0.008 ... 0.015,
            sector: ["tech": 0.05, "coin": 0.06],
            recovery: 6...10, rebound: 0.2, cutBoost: 0, weight: 0.8),
    ]
}

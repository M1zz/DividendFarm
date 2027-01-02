import XCTest
@testable import DividendFarm

/// A season on its own save file, so the player's farm is never touched.
private func newFarm(seed: Double = 10_000_000, file: URL? = nil) -> PracticeStore {
    let url = file ?? FileManager.default.temporaryDirectory.appendingPathComponent("farm-\(UUID().uuidString).json")
    let store = PracticeStore(fileURL: url)
    store.start(seed: seed, income: 3_500_000, fixedCost: 1_200_000, livingCost: 1_500_000, goal: "dog")
    return store
}

/// Lets `months` pass, going on after every stop (storm, report, dream).
private func pass(months: Int, on store: PracticeStore) {
    let end = store.state.day + months * PracticeState.daysPerMonth
    while store.state.day < end { _ = store.advance(days: end - store.state.day) }
}

final class TradeTests: XCTestCase {
    func testBuyingMovesMoneyFromTheWellIntoAnimals() throws {
        let store = newFarm()
        let price = try XCTUnwrap(store.asset("quack")).price
        XCTAssertTrue(store.buy("quack", shares: 100, useEggs: false))
        XCTAssertEqual(store.state.cash, 10_000_000 - 100 * price, accuracy: 1)
        XCTAssertEqual(store.position("quack").shares, 100)
        XCTAssertEqual(store.totalValue, 10_000_000, accuracy: 1)
    }

    func testCannotSpendMoreThanTheWellHolds() {
        let store = newFarm()
        XCTAssertFalse(store.buy("quack", shares: 1_000_000, useEggs: false))
        XCTAssertEqual(store.state.cash, 10_000_000)
        XCTAssertEqual(store.position("quack").shares, 0)
    }

    func testSellingBringsTheMoneyBackAndNeverMoreThanHeld() {
        let store = newFarm()
        store.buy("quack", shares: 100, useEggs: false)
        store.sell("quack", shares: 500)
        XCTAssertEqual(store.position("quack").shares, 0)
        XCTAssertEqual(store.state.cash, 10_000_000, accuracy: 1)
    }
}

final class SeasonTests: XCTestCase {
    func testBestSeasonIsTheOneThatGrewMostNotTheRichest() {
        func season(_ number: Int, _ principal: Double, _ value: Double) -> PracticeSeason {
            PracticeSeason(number: number, months: 12, seed: principal, deposit: 0, principal: principal, finalValue: value, stormSells: 0)
        }
        let small = season(1, 10, 20), rich = season(2, 1_000, 1_100)
        XCTAssertEqual(PracticeSeason.best(of: [small, rich]), small)
        XCTAssertNil(PracticeSeason.best(of: [small]))
    }
}

final class TimeTests: XCTestCase {
    func testPaydayAddsWhatIsLeftOfTheWages() {
        let store = newFarm()
        pass(months: 1, on: store)
        // Living costs vary by up to 15% each month.
        XCTAssertEqual(store.state.cash - 10_000_000, 800_000, accuracy: 226_000)
        XCTAssertEqual(store.state.month, 1)
    }

    func testDucksLayEggsAndEggsHatch() throws {
        let store = newFarm()
        store.buy("reit", shares: 1_500, useEggs: false)
        pass(months: 3, on: store)
        let eggs = store.position("reit").eggPool
        XCTAssertGreaterThan(eggs, 0)
        let price = try XCTUnwrap(store.asset("reit")).price
        let shares = (eggs / price).rounded(.down)
        XCTAssertGreaterThanOrEqual(shares, 1)
        XCTAssertTrue(store.buy("reit", shares: shares, useEggs: true))
        XCTAssertEqual(store.position("reit").shares, 1_500 + shares)
        XCTAssertEqual(store.position("reit").eggPool, eggs - shares * price, accuracy: 1)
    }

    func testAYearEndsWithAReport() {
        let store = newFarm()
        pass(months: 12, on: store)
        XCTAssertEqual(store.state.reports.map(\.year), [1])
    }

    func testTwentyYearsStaySane() {
        let store = newFarm()
        for id in ["quack", "gov", "tech", "coin"] { store.buy(id, shares: 10, useEggs: false) }
        pass(months: 240, on: store)
        XCTAssertTrue(store.totalValue.isFinite)
        XCTAssertGreaterThanOrEqual(store.state.cash, 0)
        XCTAssertTrue(store.state.assets.allSatisfy { $0.price.isFinite && $0.price > 0 })
        XCTAssertEqual(store.state.reports.count, 20)
    }
}

final class DreamTests: XCTestCase {
    func testReachingADreamKeepsTheTimeAndPayingForItCostsMoney() throws {
        let store = newFarm(seed: 14_000_000)
        pass(months: 6, on: store)
        let dog = try XCTUnwrap(store.goals.first { $0.id == "dog" })
        XCTAssertTrue(dog.isReached)
        XCTAssertEqual(store.state.goalRecords?["dog"], dog.reachedMonth)
        let before = store.state.cash
        XCTAssertTrue(store.buyGoal("dog"))
        XCTAssertEqual(store.state.cash, before - dog.amount, accuracy: 1)
    }

    func testADreamOutOfReachIsNotReached() {
        let store = newFarm()
        pass(months: 1, on: store)
        XCTAssertFalse(store.goals.first { $0.id == "home" }!.isReached)
        XCTAssertFalse(store.buyGoal("home"))
    }
}

final class SaveTests: XCTestCase {
    func testTheFarmIsThereAfterReopening() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("farm-\(UUID().uuidString).json")
        let store = newFarm(file: file)
        store.buy("gov", shares: 10, useEggs: false)
        pass(months: 2, on: store)
        store.save()
        let reopened = PracticeStore(fileURL: file)
        XCTAssertEqual(reopened.state.day, store.state.day)
        XCTAssertEqual(reopened.position("gov"), store.position("gov"))
        XCTAssertEqual(reopened.totalValue, store.totalValue, accuracy: 1)
    }

    func testEndedSeasonsAreKept() {
        let store = newFarm()
        pass(months: 2, on: store)
        store.endSeason()
        store.start(seed: 3_000_000, income: 3_500_000, fixedCost: 1_200_000, livingCost: 1_500_000)
        XCTAssertEqual(store.state.seasons.count, 1)
        XCTAssertEqual(store.state.season, 2)
        XCTAssertEqual(store.state.cash, 3_000_000)
    }
}

final class TranslationTests: XCTestCase {
    func testEveryWordOfTheGameIsInEnglish() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let table = try XCTUnwrap(NSDictionary(contentsOfFile: path + "/Localizable.strings") as? [String: String])
        XCTAssertGreaterThan(table.count, 200)
        let hangul = table.filter { $0.value.range(of: "[가-힣]", options: .regularExpression) != nil }
        XCTAssertTrue(hangul.isEmpty, "\(hangul)")
    }
}

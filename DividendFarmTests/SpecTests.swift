import LeeoKit
import XCTest
@testable import DividendFarm

final class SpecTests: XCTestCase {
    func testSpecIsReleasable() {
        let errors = LeeoPreflight.audit(FarmSpec.self).filter { $0.severity == .error }
        XCTAssertTrue(errors.isEmpty, "\(errors)")
    }
}

import XCTest
@testable import FeatureAccount

final class FeatureAccountTests: XCTestCase {
    func testCompatibilityTargetIsNotProductionReachable() {
        XCTAssertFalse(FeatureAccountBoundary.isProductionReachable)
    }
}

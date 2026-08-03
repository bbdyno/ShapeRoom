import XCTest
@testable import FeatureProfile

final class FeatureProfileTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(FeatureProfileBoundary.isBootstrap)
    }
}


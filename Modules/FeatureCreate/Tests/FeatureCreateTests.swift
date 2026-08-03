import XCTest
@testable import FeatureCreate

final class FeatureCreateTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(FeatureCreateBoundary.isBootstrap)
    }
}


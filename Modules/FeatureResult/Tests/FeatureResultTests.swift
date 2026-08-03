import XCTest
@testable import FeatureResult

final class FeatureResultTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(FeatureResultBoundary.isBootstrap)
    }
}


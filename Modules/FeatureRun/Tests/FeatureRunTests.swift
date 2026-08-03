import XCTest
@testable import FeatureRun

final class FeatureRunTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(FeatureRunBoundary.isBootstrap)
    }
}


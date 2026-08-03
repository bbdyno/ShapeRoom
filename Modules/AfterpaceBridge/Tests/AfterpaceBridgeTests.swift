import XCTest
@testable import AfterpaceBridge

final class AfterpaceBridgeTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(AfterpaceBridgeBoundary.isBootstrap)
    }
}


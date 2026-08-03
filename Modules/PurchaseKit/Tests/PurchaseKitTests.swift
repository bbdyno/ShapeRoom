import XCTest
@testable import PurchaseKit

final class PurchaseKitTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(PurchaseKitBoundary.isBootstrap)
    }
}


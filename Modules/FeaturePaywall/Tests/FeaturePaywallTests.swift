import XCTest
@testable import FeaturePaywall

final class FeaturePaywallTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(FeaturePaywallBoundary.isBootstrap)
    }

    func testOnlyExplicitPaywallTriggersAreModeled() {
        XCTAssertTrue(PaywallTrigger.explicitProAction.isAllowed)
        XCTAssertTrue(PaywallTrigger.quotaBoundary.isAllowed)
    }
}

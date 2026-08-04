import XCTest
@testable import FeaturePaywall

final class FeaturePaywallTests: XCTestCase {
    @MainActor
    func testUnavailableProviderDoesNotInventOfferOrPrice() async {
        let model = PaywallViewModel()
        await model.load()
        XCTAssertTrue(model.offers.isEmpty)
        XCTAssertNil(model.selectedProduct)
    }
}

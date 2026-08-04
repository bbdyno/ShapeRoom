import XCTest
@testable import FeaturePaywall
import PurchaseKit

final class FeaturePaywallTests: XCTestCase {
    func testOnlyExplicitPaywallTriggersAreModeled() { XCTAssertTrue(PaywallTrigger.explicitProAction(.precisionRoute).isAllowed); XCTAssertTrue(PaywallTrigger.quotaBoundary.isAllowed) }
    func testFoundingPriceContractExists() { XCTAssertEqual(ProProduct.foundingAnnual.fallbackPriceLabel, "Founding year · KRW 29,000") }
    @MainActor func testLoadDoesNotPreselectUnavailableOrFirstOffer() async { let model = PaywallViewModel(purchaseProvider: UnavailablePurchaseProvider()); await model.load(); XCTAssertNil(model.selectedProduct); XCTAssertTrue(model.offers.isEmpty) }
}

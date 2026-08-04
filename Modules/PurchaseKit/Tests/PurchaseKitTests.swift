import XCTest
@testable import PurchaseKit

final class PurchaseKitTests: XCTestCase {
    func testDemoFallbackRequiresExplicitPurchase() async { let provider = DemoPurchaseProvider(); let before = await provider.state(); let after = await provider.purchase(.monthly); XCTAssertEqual(before, .free); XCTAssertEqual(after, .pro) }
    func testPriceContract() { XCTAssertEqual(ProProduct.monthly.fallbackPriceLabel, "KRW 6,900 monthly"); XCTAssertEqual(ProProduct.annual.fallbackPriceLabel, "KRW 39,000 annually") }
    func testFoundingOfferIsOnlyInExplicitDemoFallback() async { let offers = await UnavailablePurchaseProvider().availableOffers(); XCTAssertFalse(offers.contains(where: { $0.product == .foundingAnnual })) }
    func testMonthKeyedQuotaIsDurableAndIdempotent() async {
        let suite = "PurchaseKitTests.\(UUID().uuidString)"; let defaults = UserDefaults(suiteName: suite)!; defer { defaults.removePersistentDomain(forName: suite) }
        let ledger = ProjectQuotaLedger(defaults: defaults, namespace: "quota", calendar: Calendar(identifier: .gregorian)); let january = Date(timeIntervalSince1970: 1_735_689_600)
        let initial = await ledger.snapshot(state: .free, date: january); XCTAssertEqual(initial.standardRemaining, 4); XCTAssertEqual(initial.precisionRemaining, 1); XCTAssertEqual(initial.guestPassRemaining, 0)
        let id = UUID(); let firstSave = await ledger.consumeAfterSuccessfulPersistence(.standardProject, state: .free, persistenceID: id, date: january); let replay = await ledger.consumeAfterSuccessfulPersistence(.standardProject, state: .free, persistenceID: id, date: january); XCTAssertTrue(firstSave); XCTAssertTrue(replay); let after = await ledger.snapshot(state: .free, date: january); XCTAssertEqual(after.standardRemaining, 3)
        let precisionSave = await ledger.consumeAfterSuccessfulPersistence(.precisionProject, state: .free, persistenceID: UUID(), date: january); XCTAssertTrue(precisionSave); let february = january.addingTimeInterval(35 * 86_400); let precision = await ledger.snapshot(state: .free, date: february); XCTAssertEqual(precision.precisionRemaining, 0)
        let pro = await ledger.snapshot(state: .pro, date: february); XCTAssertEqual(pro.standardRemaining, 60); XCTAssertEqual(pro.precisionRemaining, 30); XCTAssertEqual(pro.guestPassRemaining, 4)
        let rolledBack = await ledger.snapshot(state: .free, date: january); XCTAssertEqual(rolledBack.monthKey, pro.monthKey); XCTAssertEqual(rolledBack.precisionRemaining, 0)
    }
}

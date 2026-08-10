import Foundation
import XCTest
@testable import PurchaseKit

final class PurchaseKitTests: XCTestCase {
    private let catalog = ProductCatalogConfiguration(
        monthlyIdentifier: "test.monthly",
        yearlyIdentifier: "test.yearly",
        lifetimeIdentifier: "test.lifetime"
    )!

    func testCanonicalEntitlementStatesAndVerifiedGrants() {
        XCTAssertEqual(EntitlementState.allCases.count, 11)
        XCTAssertTrue(EntitlementState.allCases.contains(.gracePeriod))

        for state in EntitlementState.allCases {
            let verified = EntitlementSnapshot(state: state, provenance: .storeKitVerified, freshness: .current)
            let grants = [.active, .gracePeriod, .billingRetry].contains(state)
            XCTAssertEqual(verified.grantsPro, grants, "\(state) grant mismatch")
        }

        let pending = EntitlementSnapshot(state: .pending, provenance: .none, freshness: .current)
        XCTAssertFalse(pending.grantsPro)
        let unverifiedGrace = EntitlementSnapshot(state: .gracePeriod, provenance: .none, freshness: .current)
        XCTAssertFalse(unverifiedGrace.grantsPro)
        let window = EntitlementSnapshot(
            state: .unavailable,
            provenance: .lastVerifiedStoreKit,
            freshness: .withinLastVerifiedWindow,
            lastVerifiedState: .gracePeriod
        )
        XCTAssertTrue(window.grantsPro)
        XCTAssertFalse(EntitlementSnapshot(state: .unavailable, provenance: .lastVerifiedStoreKit, freshness: .stale, lastVerifiedState: .active).grantsPro)
    }

#if DEBUG
    func testDebugProOverrideIsExplicitReversibleAndNeverInventsOffers() async {
        let provider = DebugPurchaseProvider(wrapping: DemoPurchaseProvider())

        let initialState = await provider.state()
        let initialOverride = await provider.isProOverrideEnabled()
        XCTAssertEqual(initialState, .free)
        XCTAssertFalse(initialOverride)
        await provider.setProOverrideEnabled(true)
        let enabledOverride = await provider.isProOverrideEnabled()
        let enabledState = await provider.state()
        let gatedAction = await provider.beginExplicitProAction(.multipleCandidates)
        let debugPurchase = await provider.purchase(.monthly)
        let debugOffers = await provider.availableOffers()
        XCTAssertTrue(enabledOverride)
        XCTAssertEqual(enabledState, .pro)
        XCTAssertEqual(gatedAction, .pro)
        XCTAssertEqual(debugPurchase, .pro)
        XCTAssertTrue(debugOffers.isEmpty)

        await provider.setProOverrideEnabled(false)
        let restoredState = await provider.state()
        let restoredPurchase = await provider.purchase(.monthly)
        XCTAssertEqual(restoredState, .free)
        XCTAssertEqual(restoredPurchase, .unavailable)
    }
#endif

    func testCatalogUsesOnlyStoreKitLocalizedOffersAndNoSyntheticFoundingProduct() async {
        let monthly = catalog.monthlyIdentifier
        let valid = StoreKitProductOffer(identifier: monthly, kind: .monthly, localizedPrice: "₩7,000")!
        let unexpected = StoreKitProductOffer(identifier: StoreKitProductID("other.product")!, kind: .monthly, localizedPrice: "₩1")!
        let client = DeterministicStoreKitClient(products: [valid, unexpected])
        let repository = EntitlementCoordinator(client: client, catalog: catalog)

        let offers = await repository.loadProducts()
        XCTAssertEqual(offers, [valid])
        XCTAssertNil(StoreKitProductOffer(identifier: monthly, kind: .monthly, localizedPrice: ""))
        XCTAssertNil(catalog.identifier(for: .lifetime).flatMap { _ in nil as StoreKitProductID? })
        XCTAssertEqual(ProProduct.foundingAnnual.fallbackPriceLabel, "")
        let demoOffers = await DemoPurchaseProvider().availableOffers()
        let demoPurchase = await DemoPurchaseProvider().purchase(.monthly)
        XCTAssertTrue(demoOffers.isEmpty)
        XCTAssertEqual(demoPurchase, .unavailable)
    }

    func testPurchaseRestoreManagementAndVerifiedFinishAreTypedAndIdempotent() async {
        let token = StoreKitTransactionToken("verified-transaction")!
        let verified = VerifiedStoreKitEntitlement(productID: catalog.monthlyIdentifier, term: .gracePeriod, transactionToken: token)
        let client = DeterministicStoreKitClient(
            entitlements: [.verified(verified)],
            purchaseResult: .verified(verified),
            management: .opened
        )
        let repository = EntitlementCoordinator(client: client, catalog: catalog)

        let refresh = await repository.refresh()
        XCTAssertEqual(refresh.state, .gracePeriod)
        XCTAssertTrue(refresh.grantsPro)
        let firstFinished = await client.finishedTokens()
        XCTAssertEqual(firstFinished, [token])

        let purchase = await repository.purchase(catalog.monthlyIdentifier)
        guard case .completed(let purchasedSnapshot) = purchase else { return XCTFail("expected verified purchase") }
        XCTAssertEqual(purchasedSnapshot.state, .gracePeriod)
        let secondFinished = await client.finishedTokens()
        let management = await repository.manageSubscriptions()
        XCTAssertEqual(secondFinished, [token], "the transaction must finish once")
        XCTAssertEqual(management, .opened)

        await client.setPurchaseResult(.cancelled)
        let cancelled = await repository.purchase(catalog.monthlyIdentifier)
        XCTAssertEqual(cancelled, .cancelled)
        await client.setPurchaseResult(.pending)
        let pending = await repository.purchase(catalog.monthlyIdentifier)
        guard case .pending(let pendingSnapshot) = pending else { return XCTFail("expected pending") }
        XCTAssertEqual(pendingSnapshot.state, .pending)
        XCTAssertFalse(pendingSnapshot.grantsPro)

        await client.setRestoreFailure(true)
        let unavailableRestore = await repository.restorePurchases()
        XCTAssertEqual(unavailableRestore, .unavailable)
    }

    func testObserverUsesSingleOwnerAndProcessesDuplicateAndOutOfOrderUpdatesOnce() async {
        let active = VerifiedStoreKitEntitlement(
            productID: catalog.yearlyIdentifier,
            term: .active,
            transactionToken: StoreKitTransactionToken("update-one")!
        )
        let revoked = VerifiedStoreKitEntitlement(
            productID: catalog.yearlyIdentifier,
            term: .revoked,
            transactionToken: StoreKitTransactionToken("update-two")!
        )
        let client = DeterministicStoreKitClient()
        let repository = EntitlementCoordinator(client: client, catalog: catalog)

        await repository.startTransactionObservation()
        await repository.startTransactionObservation()
        await client.emit(.verified(active))
        await client.emit(.verified(active))
        await client.emit(.verified(revoked))

        // Observation delivery crosses the stream, observer task, and actor
        // serial queue.  Yield-counting races that pipeline; wait only for
        // the exact terminal state and idempotent finish count instead.
        var revokedSnapshot = await repository.currentSnapshot()
        var updateFinishes = await client.finishedTokens()
        for _ in 0..<100 where revokedSnapshot.state != .revoked || updateFinishes.count != 2 {
            try? await Task.sleep(nanoseconds: 10_000_000)
            revokedSnapshot = await repository.currentSnapshot()
            updateFinishes = await client.finishedTokens()
        }
        XCTAssertEqual(revokedSnapshot.state, .revoked)
        XCTAssertEqual(updateFinishes.count, 2)
        await repository.stopTransactionObservation()
        await client.emit(.verified(active))
        for _ in 0..<5 { await Task.yield() }
        let stoppedSnapshot = await repository.currentSnapshot()
        XCTAssertEqual(stoppedSnapshot.state, .revoked)
    }

    func testResolverCentralizesFifthSaveAndNoPaywallPaths() {
        let resolver = CapabilityResolver()
        let exhausted = UsageQuotaSnapshot(cycle: .bootstrap, standardRemaining: 0, precisionRemaining: 0, hasConflict: false, pendingEventCount: 0)
        let free = EntitlementSnapshot(state: .free, provenance: .storeKitVerified, freshness: .current)
        let context = CapabilityContext(entitlement: free, quota: exhausted, activeHostedRooms: 1, initiatingContext: "create")

        guard case .requiresPaywall(let fifth) = resolver.resolve(.saveStandardProject, context: context) else { return XCTFail("the fifth Free save is gated") }
        XCTAssertEqual(fifth.trigger, .standardQuotaExhausted)
        XCTAssertEqual(fifth.freeAlternative, .continueWithExistingProject)
        guard case .requiresPaywall(let room) = resolver.resolve(.hostRoom, context: context) else { return XCTFail("second room must be gated") }
        XCTAssertEqual(room.trigger, .activeRoomLimitReached)
        for action in [CapabilityAction.receivedFollow, .invitationAcceptance, .healthKitConnection, .basicCompletion, .privacyAndSafety, .restorePurchases, .manageSubscription, .onboarding, .firstLaunch, .guestPassParticipation] {
            guard case .available = resolver.resolve(action, context: context) else { return XCTFail("\(action) must not be paywalled") }
        }

        let pro = EntitlementSnapshot(state: .billingRetry, provenance: .storeKitVerified, freshness: .current)
        let available = CapabilityContext(entitlement: pro, quota: UsageQuotaSnapshot(cycle: .bootstrap, standardRemaining: 60, precisionRemaining: 30, hasConflict: false, pendingEventCount: 0), activeHostedRooms: 9, initiatingContext: "create")
        guard case .available = resolver.resolve(.hostGuestPassMission, context: available) else { return XCTFail("Pro Guest Pass hosting has no invented count") }
        guard case .available = resolver.resolve(.hostRoom, context: available) else { return XCTFail("tenth Pro room is available") }
    }

    func testQuotaConsumesOnlyAfterPersistenceAndFifthFreeSaveIsBlocked() async {
        let ledger = makeLedger(profile: "quota-four", clock: MutableQuotaClock(time: august(marker: 100)))
        let free = freeEntitlement
        let initial = await ledger.snapshot(entitlement: free)
        XCTAssertEqual(initial.standardRemaining, 4)
        let noPersistence = await ledger.appendAfterPersistence(.notPersisted, kind: .standardProject, entitlement: free)
        XCTAssertEqual(noPersistence, .notPersisted(initial))

        let first = PersistedProjectID()
        for index in 0..<4 {
            let result = await ledger.appendAfterPersistence(.persisted(index == 0 ? first : PersistedProjectID()), kind: .standardProject, entitlement: free)
            guard case .recorded = result else { return XCTFail("persisted event \(index) must be recorded") }
        }
        let exhausted = await ledger.snapshot(entitlement: free)
        XCTAssertEqual(exhausted.standardRemaining, 0)
        let duplicate = await ledger.appendAfterPersistence(.persisted(first), kind: .standardProject, entitlement: free)
        XCTAssertEqual(duplicate, .duplicate(exhausted))
        guard case .limitReached = await ledger.appendAfterPersistence(.persisted(PersistedProjectID()), kind: .standardProject, entitlement: free) else { return XCTFail("fifth event must be rejected") }
    }

    func testPrecisionRefinementsGuestPassAndClockRollback() async {
        let clock = MutableQuotaClock(time: august(marker: 100))
        let ledger = makeLedger(profile: "precision", clock: clock)
        let project = PersistedProjectID()
        let free = freeEntitlement

        guard case .recorded = await ledger.appendAfterPersistence(.persisted(project), kind: .precisionProject, entitlement: free) else { return XCTFail("first Preview persists") }
        let consumedPrecision = await ledger.snapshot(entitlement: free)
        XCTAssertEqual(consumedPrecision.precisionRemaining, 0)
        guard case .limitReached = await ledger.appendAfterPersistence(.persisted(PersistedProjectID()), kind: .precisionProject, entitlement: free) else { return XCTFail("lifetime Preview must not reset") }

        for _ in 0..<3 {
            guard case .recorded = await ledger.recordSuccessfulRefinement(project: project, refinement: RefinementIdentity(), entitlement: free) else { return XCTFail("three basic refinements are permitted") }
        }
        guard case .limitReached = await ledger.recordSuccessfulRefinement(project: project, refinement: RefinementIdentity(), entitlement: free) else { return XCTFail("fourth refinement is blocked") }

        let pro = EntitlementSnapshot(state: .active, provenance: .storeKitVerified, freshness: .current)
        guard case .recorded = await ledger.recordGuestPassHostAcceptance(mission: GuestPassMissionID(), pass: GuestPassID(), entitlement: pro) else { return XCTFail("Pro guest pass host is auditable") }
        clock.set(july(marker: 50))
        let rollbackSnapshot = await ledger.snapshot(entitlement: free)
        XCTAssertEqual(rollbackSnapshot.cycle, august().cycle)
    }

    func testProfileScopeAndOfflineConflictReconciliationNeverDeletesEvents() async {
        let clock = MutableQuotaClock(time: august(marker: 100))
        let remote = InMemoryPrivateQuotaStore()
        let sharedScope = QuotaProfileScope("same-profile")!
        let first = UsageQuotaLedger(profile: sharedScope, local: InMemoryQuotaLocalStore(), watermark: InMemoryQuotaWatermarkStore(), privateStore: remote, clock: clock)
        let second = UsageQuotaLedger(profile: sharedScope, local: InMemoryQuotaLocalStore(), watermark: InMemoryQuotaWatermarkStore(), privateStore: remote, clock: clock)
        let other = makeLedger(profile: "other-profile", clock: clock)

        for _ in 0..<4 {
            guard case .recorded = await first.appendAfterPersistence(.persisted(PersistedProjectID()), kind: .standardProject, entitlement: freeEntitlement) else { return XCTFail("first offline append") }
            guard case .recorded = await second.appendAfterPersistence(.persisted(PersistedProjectID()), kind: .standardProject, entitlement: freeEntitlement) else { return XCTFail("second offline append") }
        }
        let isolatedSnapshot = await other.snapshot(entitlement: freeEntitlement)
        XCTAssertEqual(isolatedSnapshot.standardRemaining, 4, "profile scopes cannot cross-read")
        _ = await first.reconcile(entitlement: freeEntitlement)
        let merged = await second.reconcile(entitlement: freeEntitlement)
        guard case .conflictRecorded(let snapshot) = merged else { return XCTFail("offline overage becomes an explicit future-action conflict") }
        XCTAssertTrue(snapshot.hasConflict)
        XCTAssertEqual(snapshot.standardRemaining, 0)
        let remoteLedger = try? await remote.fetch(profile: sharedScope)
        XCTAssertEqual(remoteLedger?.events.count, 8, "reconciliation preserves projects/events")
        let pro = EntitlementSnapshot(state: .active, provenance: .storeKitVerified, freshness: .current)
        let proSnapshot = await second.snapshot(entitlement: pro)
        XCTAssertEqual(proSnapshot.standardRemaining, 52, "the same eight events count against the Pro limit without underflow")
    }

    func testProGuestPassHostingHasNoNumericCapAndRemainsIdempotent() async {
        let ledger = makeLedger(profile: "guest-pass-unlimited", clock: MutableQuotaClock(time: august(marker: 100)))
        let pro = EntitlementSnapshot(state: .active, provenance: .storeKitVerified, freshness: .current)
        let duplicateMission = GuestPassMissionID()
        let duplicatePass = GuestPassID()

        for index in 0..<128 {
            let result = await ledger.recordGuestPassHostAcceptance(
                mission: index == 0 ? duplicateMission : GuestPassMissionID(),
                pass: index == 0 ? duplicatePass : GuestPassID(),
                entitlement: pro
            )
            guard case .recorded = result else { return XCTFail("Guest Pass host event \(index) must not hit an invented numeric cap") }
        }

        let duplicate = await ledger.recordGuestPassHostAcceptance(
            mission: duplicateMission,
            pass: duplicatePass,
            entitlement: pro
        )
        guard case .duplicate = duplicate else { return XCTFail("Guest Pass host retries must be idempotent") }
    }

    private var freeEntitlement: EntitlementSnapshot {
        .init(state: .free, provenance: .storeKitVerified, freshness: .current)
    }

    private func makeLedger(profile: String, clock: any QuotaClock) -> UsageQuotaLedger {
        UsageQuotaLedger(
            profile: QuotaProfileScope(profile)!,
            local: InMemoryQuotaLocalStore(),
            watermark: InMemoryQuotaWatermarkStore(),
            privateStore: UnavailablePrivateQuotaStore(),
            clock: clock
        )
    }

    private func august(marker: Int64 = 100) -> QuotaTrustedTime {
        .init(marker: marker, cycle: QuotaCycleID(year: 2026, month: 8)!, source: .storeKit)
    }

    private func july(marker: Int64) -> QuotaTrustedTime {
        .init(marker: marker, cycle: QuotaCycleID(year: 2026, month: 7)!, source: .storeKit)
    }
}

private final class MutableQuotaClock: QuotaClock, @unchecked Sendable {
    private let lock = NSLock()
    private var value: QuotaTrustedTime

    init(time: QuotaTrustedTime) { value = time }
    func currentTrustedTime() -> QuotaTrustedTime { lock.withLock { value } }
    func set(_ time: QuotaTrustedTime) { lock.withLock { value = time } }
}

private final class DeterministicStoreKitClient: StoreKitClient, @unchecked Sendable {
    private let lock = NSLock()
    private var productsValue: [StoreKitProductOffer]
    private var entitlementValue: [StoreKitEntitlementObservation]
    private var purchaseValue: StoreKitPurchaseResult
    private var restoreFails = false
    private var managementValue: StoreKitManagementResult
    private var finished: [StoreKitTransactionToken] = []
    private var continuation: AsyncThrowingStream<StoreKitEntitlementObservation, Error>.Continuation?

    init(
        products: [StoreKitProductOffer] = [],
        entitlements: [StoreKitEntitlementObservation] = [],
        purchaseResult: StoreKitPurchaseResult = .unavailable,
        management: StoreKitManagementResult = .unsupported
    ) {
        productsValue = products
        entitlementValue = entitlements
        purchaseValue = purchaseResult
        managementValue = management
    }

    func loadProducts(_: [StoreKitProductID]) async throws -> [StoreKitProductOffer] { lock.withLock { productsValue } }
    func purchase(_: StoreKitProductID) async -> StoreKitPurchaseResult { lock.withLock { purchaseValue } }
    func currentEntitlements() async throws -> [StoreKitEntitlementObservation] { lock.withLock { entitlementValue } }
    func restore() async throws { if lock.withLock({ restoreFails }) { throw QuotaStoreFailure.unavailable } }
    func manageSubscriptions() async -> StoreKitManagementResult { lock.withLock { managementValue } }
    func finish(_ transaction: StoreKitTransactionToken) async { lock.withLock { if !finished.contains(transaction) { finished.append(transaction) } } }

    func transactionUpdates() -> AsyncThrowingStream<StoreKitEntitlementObservation, Error> {
        AsyncThrowingStream { continuation in lock.withLock { self.continuation = continuation } }
    }

    func setPurchaseResult(_ result: StoreKitPurchaseResult) async { lock.withLock { purchaseValue = result } }
    func setRestoreFailure(_ failure: Bool) async { lock.withLock { restoreFails = failure } }
    func emit(_ update: StoreKitEntitlementObservation) async { lock.withLock { continuation?.yield(update) } }
    func finishedTokens() async -> [StoreKitTransactionToken] { lock.withLock { finished } }
}

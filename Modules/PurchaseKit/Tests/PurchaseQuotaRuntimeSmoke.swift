import Foundation

#if PURCHASEKIT_RUNTIME_SMOKE
@main
private enum PurchaseQuotaRuntimeSmoke {
    static func main() async {
        let august = QuotaTrustedTime(
            marker: 100,
            cycle: QuotaCycleID(year: 2026, month: 8)!,
            source: .storeKit
        )
        let clock = SmokeQuotaClock(august)
        let remote = InMemoryPrivateQuotaStore()
        let scope = QuotaProfileScope("runtime-smoke")!
        let free = EntitlementSnapshot(state: .free, provenance: .storeKitVerified, freshness: .current)
        let pro = EntitlementSnapshot(state: .active, provenance: .storeKitVerified, freshness: .current)
        let first = makeLedger(scope: scope, remote: remote, clock: clock)
        let second = makeLedger(scope: scope, remote: remote, clock: clock)

        for _ in 0..<4 {
            let result = await first.appendAfterPersistence(
                .persisted(PersistedProjectID()),
                kind: .standardProject,
                entitlement: free
            )
            guard case .recorded = result else { fatalError("Free event one through four must record") }
        }
        guard await first.snapshot(entitlement: free).standardRemaining == 0 else {
            fatalError("Free remaining must be zero after four events")
        }
        let fifth = await first.appendAfterPersistence(
            .persisted(PersistedProjectID()),
            kind: .standardProject,
            entitlement: free
        )
        guard case .limitReached = fifth else { fatalError("Fifth Free event must be rejected") }

        for _ in 0..<4 {
            let result = await second.appendAfterPersistence(
                .persisted(PersistedProjectID()),
                kind: .standardProject,
                entitlement: free
            )
            guard case .recorded = result else { fatalError("Second offline device must record its four events") }
        }
        _ = await first.reconcile(entitlement: free)
        let reconciliation = await second.reconcile(entitlement: free)
        guard case .conflictRecorded(let conflict) = reconciliation,
              conflict.standardRemaining == 0,
              conflict.hasConflict else {
            fatalError("Eight reconciled Free events must clamp at zero and record conflict")
        }
        guard await second.snapshot(entitlement: pro).standardRemaining == 52 else {
            fatalError("Eight reconciled events must leave fifty-two Pro Standard events")
        }

        let mission = GuestPassMissionID()
        let pass = GuestPassID()
        for index in 0..<128 {
            let result = await second.recordGuestPassHostAcceptance(
                mission: index == 0 ? mission : GuestPassMissionID(),
                pass: index == 0 ? pass : GuestPassID(),
                entitlement: pro
            )
            guard case .recorded = result else { fatalError("Pro Guest Pass hosting must have no numeric cap") }
        }
        guard case .duplicate = await second.recordGuestPassHostAcceptance(
            mission: mission,
            pass: pass,
            entitlement: pro
        ) else {
            fatalError("Guest Pass retry must be idempotent")
        }

        clock.set(.init(
            marker: 50,
            cycle: QuotaCycleID(year: 2026, month: 7)!,
            source: .storeKit
        ))
        guard await second.snapshot(entitlement: free).cycle == august.cycle else {
            fatalError("Trusted cycle must not roll backward")
        }
    }

    private static func makeLedger(
        scope: QuotaProfileScope,
        remote: InMemoryPrivateQuotaStore,
        clock: SmokeQuotaClock
    ) -> UsageQuotaLedger {
        UsageQuotaLedger(
            profile: scope,
            local: InMemoryQuotaLocalStore(),
            watermark: InMemoryQuotaWatermarkStore(),
            privateStore: remote,
            clock: clock
        )
    }
}

private final class SmokeQuotaClock: QuotaClock, @unchecked Sendable {
    private let lock = NSLock()
    private var value: QuotaTrustedTime

    init(_ value: QuotaTrustedTime) { self.value = value }
    func currentTrustedTime() -> QuotaTrustedTime { lock.withLock { value } }
    func set(_ value: QuotaTrustedTime) { lock.withLock { self.value = value } }
}
#endif

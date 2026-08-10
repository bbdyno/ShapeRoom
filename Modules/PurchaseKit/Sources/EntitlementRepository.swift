import Foundation

public struct StoreKitTransactionToken: Hashable, Codable, Sendable {
    fileprivate let value: String

    public init?(_ opaqueValue: String) {
        let trimmed = opaqueValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 255 else { return nil }
        value = trimmed
    }
}

public enum StoreKitSubscriptionTerm: String, Codable, Equatable, Sendable {
    case active
    case gracePeriod
    case billingRetry
    case expired
    case refunded
    case revoked
}

/// A deliberately minimal verified record. It has no receipt, renewal payload,
/// account value, or user-visible transaction identifier.
public struct VerifiedStoreKitEntitlement: Equatable, Sendable {
    public let productID: StoreKitProductID
    public let term: StoreKitSubscriptionTerm
    public let transactionToken: StoreKitTransactionToken

    public init(productID: StoreKitProductID, term: StoreKitSubscriptionTerm, transactionToken: StoreKitTransactionToken) {
        self.productID = productID
        self.term = term
        self.transactionToken = transactionToken
    }
}

public enum StoreKitEntitlementObservation: Equatable, Sendable {
    case verified(VerifiedStoreKitEntitlement)
    case unverified
    case pending
}

public enum StoreKitPurchaseResult: Equatable, Sendable {
    case verified(VerifiedStoreKitEntitlement)
    case cancelled
    case pending
    case unverified
    case unavailable
}

public enum StoreKitManagementResult: Equatable, Sendable {
    case opened
    case unsupported
    case unavailable
}

/// StoreKit is isolated behind this injectable boundary. Production conformance
/// is the only PurchaseKit source importing and calling StoreKit 2.
public protocol StoreKitClient: Sendable {
    func loadProducts(_ identifiers: [StoreKitProductID]) async throws -> [StoreKitProductOffer]
    func purchase(_ identifier: StoreKitProductID) async -> StoreKitPurchaseResult
    func currentEntitlements() async throws -> [StoreKitEntitlementObservation]
    func transactionUpdates() -> AsyncThrowingStream<StoreKitEntitlementObservation, Error>
    func restore() async throws
    func manageSubscriptions() async -> StoreKitManagementResult
    func finish(_ transaction: StoreKitTransactionToken) async
}

public protocol EntitlementRepository: Sendable {
    func currentSnapshot() async -> EntitlementSnapshot
    func refresh() async -> EntitlementSnapshot
    func loadProducts() async -> [StoreKitProductOffer]
    func purchase(_ identifier: StoreKitProductID) async -> PurchaseOutcome
    func restorePurchases() async -> RestoreOutcome
    func startTransactionObservation() async
    func stopTransactionObservation() async
    func foregroundRefresh() async -> EntitlementSnapshot
    func manageSubscriptions() async -> ManageSubscriptionOutcome
}

/// A serial coordinator for every StoreKit-facing operation. Work is queued,
/// rather than detached; stopping observation cancels the one owned task.
public actor EntitlementCoordinator: EntitlementRepository {
    private let client: any StoreKitClient
    private let catalog: ProductCatalogConfiguration
    private var snapshot: EntitlementSnapshot
    private var finishedTransactions: Set<StoreKitTransactionToken> = []
    private var observerTask: Task<Void, Never>?
    private var serialTail: Task<Void, Never>?

    public init(
        client: any StoreKitClient,
        catalog: ProductCatalogConfiguration = .production,
        initialSnapshot: EntitlementSnapshot = .unknown
    ) {
        self.client = client
        self.catalog = catalog
        self.snapshot = initialSnapshot
    }

    deinit { observerTask?.cancel() }

    public func currentSnapshot() async -> EntitlementSnapshot { snapshot }

    public func refresh() async -> EntitlementSnapshot {
        await serialized { [weak self] in
            guard let self else { return .unavailableSnapshot }
            return await self.refreshDirect()
        }
    }

    public func foregroundRefresh() async -> EntitlementSnapshot { await refresh() }

    public func loadProducts() async -> [StoreKitProductOffer] {
        await serialized { [weak self] in
            guard let self else { return [] }
            do {
                let products = try await self.client.loadProducts(self.catalog.configuredIdentifiers)
                // A response must match this catalog and carry a StoreKit price.
                return products.filter { product in
                    self.catalog.identifier(for: product.kind) == product.identifier &&
                    !product.localizedPrice.isEmpty
                }
            } catch {
                return []
            }
        }
    }

    public func purchase(_ identifier: StoreKitProductID) async -> PurchaseOutcome {
        await serialized { [weak self] in
            guard let self, self.catalog.kind(for: identifier) != nil else { return .unavailable }
            switch await self.client.purchase(identifier) {
            case .verified(let verified):
                return .completed(await self.applyVerified(verified))
            case .cancelled:
                return .cancelled
            case .pending:
                return .pending(await self.publish(.pending, provenance: .none, freshness: .current))
            case .unverified, .unavailable:
                _ = await self.publishUnavailable()
                return .unavailable
            }
        }
    }

    public func restorePurchases() async -> RestoreOutcome {
        await serialized { [weak self] in
            guard let self else { return .unavailable }
            do {
                try await self.client.restore()
                return .restored(await self.refreshDirect())
            } catch {
                _ = await self.publishUnavailable()
                return .unavailable
            }
        }
    }

    public func manageSubscriptions() async -> ManageSubscriptionOutcome {
        await serialized { [weak self] in
            guard let self else { return .unavailable }
            switch await self.client.manageSubscriptions() {
            case .opened: return .opened
            case .unsupported: return .unsupported
            case .unavailable: return .unavailable
            }
        }
    }

    public func startTransactionObservation() async {
        guard observerTask == nil else { return }
        let updates = client.transactionUpdates()
        observerTask = Task { [weak self] in
            do {
                for try await update in updates {
                    guard !Task.isCancelled else { return }
                    _ = await self?.receiveTransactionUpdate(update)
                }
            } catch {
                await self?.recordObserverFailure()
            }
        }
    }

    public func stopTransactionObservation() async {
        observerTask?.cancel()
        observerTask = nil
    }

    private func receiveTransactionUpdate(_ observation: StoreKitEntitlementObservation) async -> EntitlementSnapshot {
        await serialized { [weak self] in
            guard let self else { return .unavailableSnapshot }
            switch observation {
            case .verified(let verified): return await self.applyVerified(verified)
            case .pending: return await self.publish(.pending, provenance: .none, freshness: .current)
            case .unverified: return await self.publishUnavailable()
            }
        }
    }

    private func recordObserverFailure() async {
        _ = await serialized { [weak self] in
            guard let self else { return EntitlementSnapshot.unavailableSnapshot }
            return await self.publishUnavailable()
        }
    }

    private func refreshDirect() async -> EntitlementSnapshot {
        _ = publish(.refreshing, provenance: .none, freshness: .unknown)
        do {
            let observations = try await client.currentEntitlements()
            return await applyCurrentEntitlements(observations)
        } catch {
            return publishUnavailable()
        }
    }

    private func applyCurrentEntitlements(_ observations: [StoreKitEntitlementObservation]) async -> EntitlementSnapshot {
        let verified = observations.compactMap { observation -> VerifiedStoreKitEntitlement? in
            guard case .verified(let value) = observation,
                  catalog.kind(for: value.productID) != nil else { return nil }
            return value
        }
        if let chosen = verified.sorted(by: { rank($0.term) > rank($1.term) }).first {
            return await applyVerified(chosen)
        }
        if observations.contains(where: { if case .pending = $0 { return true }; return false }) {
            return publish(.pending, provenance: .none, freshness: .current)
        }
        if observations.contains(where: { if case .unverified = $0 { return true }; return false }) {
            return publishUnavailable()
        }
        return publish(.free, provenance: .storeKitVerified, freshness: .current)
    }

    private func applyVerified(_ value: VerifiedStoreKitEntitlement) async -> EntitlementSnapshot {
        guard catalog.kind(for: value.productID) != nil else { return publishUnavailable() }
        let state: EntitlementState = switch value.term {
        case .active: .active
        case .gracePeriod: .gracePeriod
        case .billingRetry: .billingRetry
        case .expired: .expired
        case .refunded: .refunded
        case .revoked: .revoked
        }
        let updated = publish(state, provenance: .storeKitVerified, freshness: .current)
        if finishedTransactions.insert(value.transactionToken).inserted {
            await client.finish(value.transactionToken)
        }
        return updated
    }

    private func publishUnavailable() -> EntitlementSnapshot {
        let lastVerified: EntitlementState? = snapshot.provenance == .storeKitVerified ? snapshot.state : snapshot.lastVerifiedState
        return publish(
            .unavailable,
            provenance: lastVerified == nil ? .none : .lastVerifiedStoreKit,
            freshness: lastVerified == nil ? .unknown : .stale,
            lastVerifiedState: lastVerified
        )
    }

    private func publish(
        _ state: EntitlementState,
        provenance: EntitlementVerificationProvenance,
        freshness: EntitlementFreshness,
        lastVerifiedState: EntitlementState? = nil
    ) -> EntitlementSnapshot {
        snapshot = EntitlementSnapshot(
            state: state,
            provenance: provenance,
            freshness: freshness,
            revision: snapshot.revision &+ 1,
            lastVerifiedState: lastVerifiedState
        )
        return snapshot
    }

    private func rank(_ term: StoreKitSubscriptionTerm) -> Int {
        switch term {
        case .active: 60
        case .gracePeriod: 50
        case .billingRetry: 40
        case .expired: 30
        case .refunded: 20
        case .revoked: 10
        }
    }

    private func serialized<T: Sendable>(_ operation: @escaping @Sendable () async -> T) async -> T {
        let predecessor = serialTail
        let result = Task<T, Never> {
            _ = await predecessor?.value
            return await operation()
        }
        serialTail = Task<Void, Never> { _ = await result.value }
        return await result.value
    }
}

private extension EntitlementSnapshot {
    static let unavailableSnapshot = EntitlementSnapshot(
        state: .unavailable,
        provenance: .none,
        freshness: .unknown
    )
}

// MARK: - Deprecated adapter protocol

@available(*, deprecated, message: "Use EntitlementRepository.")
public protocol PurchaseProviding: Sendable {
    func state() async -> PurchaseState
    func availableOffers() async -> [ProProductOffer]
    func beginExplicitProAction(_ action: ProAction) async -> PurchaseState
    func purchase(_ product: ProProduct) async -> PurchaseState
    func restorePurchases() async -> PurchaseState
}

@available(*, deprecated, message: "Use EntitlementRepository.")
public extension PurchaseProviding {
    func restorePurchases() async -> PurchaseState { await state() }
}

@available(*, deprecated, message: "Inject an EntitlementRepository.")
public struct UnavailablePurchaseProvider: PurchaseProviding {
    public init() {}
    public func state() async -> PurchaseState { .unavailable }
    public func availableOffers() async -> [ProProductOffer] { [] }
    public func beginExplicitProAction(_: ProAction) async -> PurchaseState { .unavailable }
    public func purchase(_: ProProduct) async -> PurchaseState { .unavailable }
    public func restorePurchases() async -> PurchaseState { .unavailable }
}

/// Deterministic Demo compatibility never grants Pro and never invents price
/// labels. Tests should inject a deterministic `StoreKitClient` instead.
@available(*, deprecated, message: "Inject a deterministic StoreKitClient in tests.")
public struct DemoPurchaseProvider: PurchaseProviding {
    public init() {}
    public func state() async -> PurchaseState { .free }
    public func availableOffers() async -> [ProProductOffer] { [] }
    public func beginExplicitProAction(_: ProAction) async -> PurchaseState { .free }
    public func purchase(_: ProProduct) async -> PurchaseState { .unavailable }
    public func restorePurchases() async -> PurchaseState { .free }
}

#if DEBUG
/// Debug-build-only feature entitlement override. It never creates, finishes, or stores a
/// StoreKit transaction; disabling it immediately returns every call to the wrapped provider.
public actor DebugPurchaseProvider: PurchaseProviding {
    private let wrapped: any PurchaseProviding
    private var proOverrideEnabled: Bool

    public init(wrapping wrapped: any PurchaseProviding, proOverrideEnabled: Bool = false) {
        self.wrapped = wrapped
        self.proOverrideEnabled = proOverrideEnabled
    }

    public func isProOverrideEnabled() -> Bool { proOverrideEnabled }

    public func setProOverrideEnabled(_ enabled: Bool) {
        proOverrideEnabled = enabled
    }

    public func state() async -> PurchaseState {
        proOverrideEnabled ? .pro : await wrapped.state()
    }

    public func availableOffers() async -> [ProProductOffer] {
        await wrapped.availableOffers()
    }

    public func beginExplicitProAction(_ action: ProAction) async -> PurchaseState {
        proOverrideEnabled ? .pro : await wrapped.beginExplicitProAction(action)
    }

    public func purchase(_ product: ProProduct) async -> PurchaseState {
        proOverrideEnabled ? .pro : await wrapped.purchase(product)
    }

    public func restorePurchases() async -> PurchaseState {
        proOverrideEnabled ? .pro : await wrapped.restorePurchases()
    }
}
#endif

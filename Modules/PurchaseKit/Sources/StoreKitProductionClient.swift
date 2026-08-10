import Foundation

#if canImport(StoreKit)
import StoreKit

/// The sole production StoreKit 2 adapter. Its typed output deliberately omits
/// receipts, renewal payloads, and raw errors from the public PurchaseKit API.
public actor StoreKitProductionClient: StoreKitClient {
    private let catalog: ProductCatalogConfiguration
    private var capturedTransactions: [StoreKitTransactionToken: Transaction] = [:]

    public init(catalog: ProductCatalogConfiguration = .production) { self.catalog = catalog }

    public func loadProducts(_ identifiers: [StoreKitProductID]) async throws -> [StoreKitProductOffer] {
        let products = try await Product.products(for: identifiers.map(\.value))
        return products.compactMap { product in
            guard let id = StoreKitProductID(product.id),
                  let kind = catalog.kind(for: id) else { return nil }
            // StoreKit's displayPrice is the only price string we retain.
            return StoreKitProductOffer(identifier: id, kind: kind, localizedPrice: product.displayPrice)
        }
    }

    public func purchase(_ identifier: StoreKitProductID) async -> StoreKitPurchaseResult {
        do {
            guard let product = try await Product.products(for: [identifier.value]).first else { return .unavailable }
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                return .verified(await capture(transaction))
            case .success(.unverified):
                return .unverified
            case .userCancelled:
                return .cancelled
            case .pending:
                return .pending
            @unknown default:
                return .unavailable
            }
        } catch {
            return .unavailable
        }
    }

    public func currentEntitlements() async throws -> [StoreKitEntitlementObservation] {
        var observations: [StoreKitEntitlementObservation] = []
        for await result in Transaction.currentEntitlements {
            switch result {
            case .verified(let transaction):
                guard let identifier = StoreKitProductID(transaction.productID), catalog.kind(for: identifier) != nil else { continue }
                observations.append(.verified(await capture(transaction)))
            case .unverified:
                observations.append(.unverified)
            }
        }
        return observations
    }

    public nonisolated func transactionUpdates() -> AsyncThrowingStream<StoreKitEntitlementObservation, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                for await result in Transaction.updates {
                    switch result {
                    case .verified(let transaction):
                        guard StoreKitProductID(transaction.productID) != nil else { continue }
                        continuation.yield(.verified(await self.capture(transaction)))
                    case .unverified:
                        continuation.yield(.unverified)
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func restore() async throws { try await AppStore.sync() }

    public func manageSubscriptions() async -> StoreKitManagementResult {
        // StoreKit's management UI requires a presentation context owned by the
        // app. The repository returns an honest unsupported result until that
        // context adapter is injected by composition.
        .unsupported
    }

    public func finish(_ transaction: StoreKitTransactionToken) async {
        guard let captured = capturedTransactions.removeValue(forKey: transaction) else { return }
        await captured.finish()
    }

    private func capture(_ transaction: Transaction) async -> VerifiedStoreKitEntitlement {
        let identifier = StoreKitProductID(transaction.productID)!
        let token = StoreKitTransactionToken("sk-\(transaction.id)")!
        let term: StoreKitSubscriptionTerm
        if transaction.revocationDate != nil {
            // StoreKit's current revocation reason does not expose a stable
            // refund case on every supported SDK. It is conservatively revoked;
            // an injected verified client can classify a known refund.
            term = .revoked
        } else if let expiration = transaction.expirationDate, expiration <= Date() {
            term = .expired
        } else {
            term = await subscriptionTerm(for: identifier, fallback: .active)
        }
        capturedTransactions[token] = transaction
        return .init(productID: identifier, term: term, transactionToken: token)
    }

    private func subscriptionTerm(for identifier: StoreKitProductID, fallback: StoreKitSubscriptionTerm) async -> StoreKitSubscriptionTerm {
        do {
            guard let product = try await Product.products(for: [identifier.value]).first,
                  let subscription = product.subscription,
                  let status = try await subscription.status.first else { return fallback }
            switch status.state {
            case .subscribed: return .active
            case .inGracePeriod: return .gracePeriod
            case .inBillingRetryPeriod: return .billingRetry
            case .expired: return .expired
            case .revoked: return .revoked
            default: return fallback
            }
        } catch {
            return fallback
        }
    }
}

@available(*, deprecated, message: "Inject EntitlementRepository.")
public actor StoreKitPurchaseProvider: PurchaseProviding {
    private let repository: EntitlementCoordinator

    public init() {
        let catalog = ProductCatalogConfiguration.production
        repository = EntitlementCoordinator(client: StoreKitProductionClient(catalog: catalog), catalog: catalog)
    }

    public func state() async -> PurchaseState {
        await repository.startTransactionObservation()
        let snapshot = await repository.refresh()
        return snapshot.legacyPurchaseState
    }

    public func availableOffers() async -> [ProProductOffer] {
        await repository.startTransactionObservation()
        return await repository.loadProducts().compactMap { offer in
            let product: ProProduct? = switch offer.kind {
            case .monthly: .monthly
            case .yearly: .annual
            case .lifetime: nil
            }
            return product.map { .init(product: $0, displayPrice: offer.localizedPrice, isStoreKitPrice: true) }
        }
    }

    public func beginExplicitProAction(_: ProAction) async -> PurchaseState { await state() }

    public func purchase(_ product: ProProduct) async -> PurchaseState {
        let identifier: StoreKitProductID? = switch product {
        case .monthly: ProductCatalogConfiguration.production.monthlyIdentifier
        case .annual: ProductCatalogConfiguration.production.yearlyIdentifier
        case .foundingAnnual: nil
        }
        guard let identifier else { return .unavailable }
        switch await repository.purchase(identifier) {
        case .completed(let snapshot), .pending(let snapshot): return snapshot.legacyPurchaseState
        case .cancelled: return .cancelled
        case .unavailable: return .unavailable
        }
    }

    public func restorePurchases() async -> PurchaseState {
        switch await repository.restorePurchases() {
        case .restored(let snapshot): return snapshot.legacyPurchaseState
        case .unavailable: return .unavailable
        }
    }
}
#else
@available(*, deprecated, message: "Inject EntitlementRepository.")
public typealias StoreKitPurchaseProvider = UnavailablePurchaseProvider
#endif

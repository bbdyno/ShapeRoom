import Foundation
#if canImport(StoreKit)
import StoreKit
#endif

public enum PurchaseKitBoundary { public static let isBootstrap = false }

public enum PurchaseState: Equatable, Sendable { case free, pro, unavailable, cancelled, pending }
public enum ProAction: String, Codable, Equatable, Sendable { case multipleCandidates, precisionRoute, advancedRecap, afterpace, guestPass, scheduledMission }

public enum ProProduct: String, CaseIterable, Sendable {
    case monthly = "io.shaperoom.pro.monthly"
    case annual = "io.shaperoom.pro.annual"
    case foundingAnnual = "io.shaperoom.pro.founding.annual"
    public var fallbackPriceLabel: String {
        switch self { case .monthly: "KRW 6,900 monthly"; case .annual: "KRW 39,000 annually"; case .foundingAnnual: "Founding year · KRW 29,000" }
    }
}
public struct ProProductOffer: Equatable, Sendable {
    public let product: ProProduct
    public let displayPrice: String
    /// True only when StoreKit supplied the localised price; false means a launch-target label.
    public let isStoreKitPrice: Bool
    public init(product: ProProduct, displayPrice: String, isStoreKitPrice: Bool) { self.product = product; self.displayPrice = displayPrice; self.isStoreKitPrice = isStoreKitPrice }
}
public enum ProjectCapability: String, CaseIterable, Sendable { case standardRoute, precisionPreview, multipleCandidates, naturalLanguage, photoInput, textInput, canvasFinder, segmentEdit, fork, activeRooms, guestPassMission, scheduledMission, repeatMission, advancedRecap, afterpace }
public struct CapabilityResolution: Equatable, Sendable { public let isAvailable: Bool; public let requiresPro: Bool; public let reason: String; public init(isAvailable: Bool, requiresPro: Bool, reason: String) { self.isAvailable = isAvailable; self.requiresPro = requiresPro; self.reason = reason } }
public struct PurchaseCapabilityResolver: Sendable {
    public init() {}
    public func resolve(_ capability: ProjectCapability, state: PurchaseState, precisionPreviewsUsed: Int = 0) -> CapabilityResolution {
        if state == .pro { return .init(isAvailable: true, requiresPro: false, reason: "Included with Pro") }
        switch capability { case .standardRoute: return .init(isAvailable: true, requiresPro: false, reason: "Free monthly quota")
        case .precisionPreview: return .init(isAvailable: precisionPreviewsUsed < 1, requiresPro: precisionPreviewsUsed >= 1, reason: precisionPreviewsUsed < 1 ? "First Free Precision Preview" : "Precision quota reached")
        case .activeRooms: return .init(isAvailable: true, requiresPro: false, reason: "One active Free room")
        case .guestPassMission: return .init(isAvailable: true, requiresPro: false, reason: "Guest Pass room mission")
        default: return .init(isAvailable: false, requiresPro: true, reason: "Available with Pro") }
    }
}
public struct ProjectQuotaSnapshot: Equatable, Sendable { public let monthKey: String; public let standardRemaining: Int; public let precisionRemaining: Int; public let guestPassRemaining: Int; public let activeRoomLimit: Int; public init(monthKey: String, standardRemaining: Int, precisionRemaining: Int, guestPassRemaining: Int, activeRoomLimit: Int) { self.monthKey = monthKey; self.standardRemaining = standardRemaining; self.precisionRemaining = precisionRemaining; self.guestPassRemaining = guestPassRemaining; self.activeRoomLimit = activeRoomLimit }; public init(standardRemaining: Int, precisionRemaining: Int, guestPassRemaining: Int, activeRoomLimit: Int) { self.init(monthKey: "", standardRemaining: standardRemaining, precisionRemaining: precisionRemaining, guestPassRemaining: guestPassRemaining, activeRoomLimit: activeRoomLimit) } }
public enum QuotaConsumption: Sendable { case standardProject, precisionProject, guestPassMission }
/// Local ledger: consume only after a project/acceptance has successfully persisted. Existing data is never removed on Pro expiry.
public actor ProjectQuotaLedger {
    private let defaults: UserDefaults; private let namespace: String; private let calendar: Calendar
    public init(defaults: UserDefaults = .standard, namespace: String = "shaperoom.quota.v2", calendar: Calendar = .current) { self.defaults = defaults; self.namespace = namespace; self.calendar = calendar }
    public func snapshot(state: PurchaseState, date: Date = Date()) -> ProjectQuotaSnapshot {
        let month = effectiveMonthKey(for: date); let standardLimit = state == .pro ? 60 : 4; let precisionLimit = state == .pro ? 30 : 1
        let standard = max(0, standardLimit - integer("standard.\(month)")); let precision = state == .pro ? max(0, precisionLimit - integer("precision.pro.\(month)")) : max(0, precisionLimit - integer("precision.lifetime"))
        let passes = state == .pro ? max(0, 4 - integer("guest.pro.\(month)")) : 0
        return .init(monthKey: month, standardRemaining: standard, precisionRemaining: precision, guestPassRemaining: passes, activeRoomLimit: state == .pro ? 10 : 1)
    }
    /// The caller supplies the successfully persisted project/mission ID. Replaying it is a no-op.
    public func consumeAfterSuccessfulPersistence(_ event: QuotaConsumption, state: PurchaseState, persistenceID: UUID, date: Date = Date()) -> Bool {
        let month = effectiveMonthKey(for: date); let receipt = "receipt.\(persistenceID.uuidString.lowercased())"; if defaults.bool(forKey: key(receipt)) { return true }
        let current = snapshot(state: state, date: date); let counter: String
        switch event { case .standardProject: guard current.standardRemaining > 0 else { return false }; counter = "standard.\(month)"
        case .precisionProject: guard current.precisionRemaining > 0 else { return false }; counter = state == .pro ? "precision.pro.\(month)" : "precision.lifetime"
        case .guestPassMission: guard state == .pro, current.guestPassRemaining > 0 else { return false }; counter = "guest.pro.\(month)" }
        defaults.set(integer(counter) + 1, forKey: key(counter)); defaults.set(true, forKey: key(receipt)); return true
    }
    @available(*, deprecated, message: "Pass the persisted project or mission identifier for idempotence.")
    public func consumeAfterSuccessfulPersistence(_ event: QuotaConsumption, state: PurchaseState) -> Bool { consumeAfterSuccessfulPersistence(event, state: state, persistenceID: UUID()) }
    private func integer(_ suffix: String) -> Int { defaults.integer(forKey: key(suffix)) }
    private func key(_ suffix: String) -> String { "\(namespace).\(suffix)" }
    private func monthKey(for date: Date) -> String { let values = calendar.dateComponents([.year, .month], from: date); return String(format: "%04d-%02d", values.year ?? 0, values.month ?? 0) }
    private func effectiveMonthKey(for date: Date) -> String {
        let requested = monthKey(for: date)
        let watermarkKey = key("month.watermark")
        if let watermark = defaults.string(forKey: watermarkKey), requested < watermark { return watermark }
        defaults.set(requested, forKey: watermarkKey)
        return requested
    }
}

public protocol PurchaseProviding: Sendable {
    func state() async -> PurchaseState
    func availableOffers() async -> [ProProductOffer]
    func beginExplicitProAction(_ action: ProAction) async -> PurchaseState
    func purchase(_ product: ProProduct) async -> PurchaseState
    func restorePurchases() async -> PurchaseState
}
public extension PurchaseProviding {
    func restorePurchases() async -> PurchaseState { await state() }
}

public struct UnavailablePurchaseProvider: PurchaseProviding {
    public init() {}
    public func state() async -> PurchaseState { .unavailable }
    public func availableOffers() async -> [ProProductOffer] { [] }
    public func beginExplicitProAction(_: ProAction) async -> PurchaseState { .unavailable }
    public func purchase(_: ProProduct) async -> PurchaseState { .unavailable }
    public func restorePurchases() async -> PurchaseState { .unavailable }
}

/// An explicit preview-only fallback for Demo mode; it never contacts StoreKit.
public struct DemoPurchaseProvider: PurchaseProviding {
    public init() {}
    public func state() async -> PurchaseState { .free }
    public func availableOffers() async -> [ProProductOffer] { ProProduct.allCases.map { .init(product: $0, displayPrice: "Demo · \($0.fallbackPriceLabel)", isStoreKitPrice: false) } }
    public func beginExplicitProAction(_: ProAction) async -> PurchaseState { .free }
    public func purchase(_: ProProduct) async -> PurchaseState { .pro }
    public func restorePurchases() async -> PurchaseState { .free }
}

#if canImport(StoreKit)
public struct StoreKitPurchaseProvider: PurchaseProviding {
    public init() {}

    public func state() async -> PurchaseState {
        // StoreKit includes verified entitlements in grace and billing-retry periods here;
        // do not downgrade them merely because a renewal is pending.
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if transaction.revocationDate == nil, ProProduct(rawValue: transaction.productID) != nil { return .pro }
        }
        return .free
    }

    public func availableOffers() async -> [ProProductOffer] {
        do { let products = try await Product.products(for: ProProduct.allCases.map(\.rawValue)); return products.compactMap { product in ProProduct(rawValue: product.id).map { .init(product: $0, displayPrice: product.displayPrice, isStoreKitPrice: true) } } }
        catch { return [] }
    }

    public func beginExplicitProAction(_: ProAction) async -> PurchaseState { await state() }

    public func purchase(_ product: ProProduct) async -> PurchaseState {
        do {
            guard let storeProduct = try await Product.products(for: [product.rawValue]).first else { return .unavailable }
            switch try await storeProduct.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                return .pro
            case .success(.unverified): return .unavailable
            case .userCancelled: return .cancelled
            case .pending: return .pending
            @unknown default: return .unavailable
            }
        } catch { return .unavailable }
    }

    public func restorePurchases() async -> PurchaseState {
        do {
            try await AppStore.sync()
            return await state()
        } catch {
            return .unavailable
        }
    }
}
#else
public typealias StoreKitPurchaseProvider = UnavailablePurchaseProvider
#endif

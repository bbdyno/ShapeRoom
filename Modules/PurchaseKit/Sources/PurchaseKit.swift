import Foundation

/// The only product-policy surface owned by this module.  UI and feature code
/// receive decisions from here; they must not duplicate quota numbers or gates.
public enum PurchaseKitBoundary {
    public static let isBootstrap = false
}

// MARK: - Entitlement values

/// The canonical entitlement lifecycle. `gracePeriod` is specifically the
/// verified App Store subscription-term state; it is not a generic delay.
public enum EntitlementState: String, CaseIterable, Codable, Equatable, Sendable {
    case unknown
    case refreshing
    case free
    case active
    case gracePeriod
    case billingRetry
    case expired
    case refunded
    case revoked
    case pending
    case unavailable
}

public enum EntitlementVerificationProvenance: String, Codable, Equatable, Sendable {
    case storeKitVerified
    case lastVerifiedStoreKit
    case none
}

/// Freshness is intentionally a label rather than a Boolean cache flag.
public enum EntitlementFreshness: String, Codable, Equatable, Sendable {
    case current
    case withinLastVerifiedWindow
    case stale
    case unknown
}

public struct EntitlementSnapshot: Codable, Equatable, Sendable {
    public let state: EntitlementState
    public let provenance: EntitlementVerificationProvenance
    public let freshness: EntitlementFreshness
    public let revision: UInt64
    public let lastVerifiedState: EntitlementState?

    public init(
        state: EntitlementState,
        provenance: EntitlementVerificationProvenance,
        freshness: EntitlementFreshness,
        revision: UInt64 = 0,
        lastVerifiedState: EntitlementState? = nil
    ) {
        self.state = state
        self.provenance = provenance
        self.freshness = freshness
        self.revision = revision
        self.lastVerifiedState = lastVerifiedState
    }

    public static let unknown = EntitlementSnapshot(
        state: .unknown,
        provenance: .none,
        freshness: .unknown
    )

    /// Only a verified entitlement (or the still-valid, explicitly labelled
    /// window of one) enables Pro. A Boolean cache never does.
    public var grantsPro: Bool {
        switch state {
        case .active, .gracePeriod, .billingRetry:
            return provenance == .storeKitVerified
        case .unavailable:
            guard provenance == .lastVerifiedStoreKit,
                  freshness == .withinLastVerifiedWindow,
                  let lastVerifiedState else { return false }
            return [.active, .gracePeriod, .billingRetry].contains(lastVerifiedState)
        default:
            return false
        }
    }
}

public enum PurchaseOutcome: Equatable, Sendable {
    case completed(EntitlementSnapshot)
    case cancelled
    case pending(EntitlementSnapshot)
    case unavailable
}

public enum RestoreOutcome: Equatable, Sendable {
    case restored(EntitlementSnapshot)
    case unavailable
}

public enum ManageSubscriptionOutcome: Equatable, Sendable {
    case opened
    case unsupported
    case unavailable
}

// MARK: - Products and offers

public struct StoreKitProductID: Hashable, Codable, Sendable {
    public let value: String

    public init?(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 255 else { return nil }
        self.value = trimmed
    }
}

public enum StoreKitProductKind: String, CaseIterable, Codable, Equatable, Sendable {
    case monthly
    case yearly
    /// There is no frozen production lifetime identifier. This is configurable
    /// for a future StoreKit catalog or deterministic test fixture only.
    case lifetime
}

public struct ProductCatalogConfiguration: Equatable, Sendable {
    public let monthlyIdentifier: StoreKitProductID
    public let yearlyIdentifier: StoreKitProductID
    public let lifetimeIdentifier: StoreKitProductID?

    public init?(
        monthlyIdentifier: String = "io.shaperoom.pro.monthly",
        yearlyIdentifier: String = "io.shaperoom.pro.annual",
        lifetimeIdentifier: String? = nil
    ) {
        guard let monthly = StoreKitProductID(monthlyIdentifier),
              let yearly = StoreKitProductID(yearlyIdentifier) else { return nil }
        if let lifetimeIdentifier, StoreKitProductID(lifetimeIdentifier) == nil { return nil }
        self.monthlyIdentifier = monthly
        self.yearlyIdentifier = yearly
        self.lifetimeIdentifier = lifetimeIdentifier.flatMap(StoreKitProductID.init)
    }

    public static let production = ProductCatalogConfiguration()!

    public func identifier(for kind: StoreKitProductKind) -> StoreKitProductID? {
        switch kind {
        case .monthly: monthlyIdentifier
        case .yearly: yearlyIdentifier
        case .lifetime: lifetimeIdentifier
        }
    }

    public func kind(for identifier: StoreKitProductID) -> StoreKitProductKind? {
        if identifier == monthlyIdentifier { return .monthly }
        if identifier == yearlyIdentifier { return .yearly }
        if identifier == lifetimeIdentifier { return .lifetime }
        return nil
    }

    public var configuredIdentifiers: [StoreKitProductID] {
        StoreKitProductKind.allCases.compactMap(identifier(for:))
    }
}

public enum EligibleStoreKitOfferKind: String, Codable, Equatable, Sendable {
    case introductory
    case promotional
    case founding
    case winBack
}

public struct EligibleStoreKitOffer: Codable, Equatable, Sendable {
    public let kind: EligibleStoreKitOfferKind
    public let identifier: String

    public init?(kind: EligibleStoreKitOfferKind, identifier: String) {
        let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 255 else { return nil }
        self.kind = kind
        self.identifier = trimmed
    }
}

/// Price text has no fallback: this value can be constructed only when
/// StoreKit supplied a localized display price for the loaded product.
public struct StoreKitProductOffer: Equatable, Sendable {
    public let identifier: StoreKitProductID
    public let kind: StoreKitProductKind
    public let localizedPrice: String
    public let eligibleOffers: [EligibleStoreKitOffer]

    public init?(
        identifier: StoreKitProductID,
        kind: StoreKitProductKind,
        localizedPrice: String,
        eligibleOffers: [EligibleStoreKitOffer] = []
    ) {
        let trimmedPrice = localizedPrice.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPrice.isEmpty else { return nil }
        self.identifier = identifier
        self.kind = kind
        self.localizedPrice = trimmedPrice
        self.eligibleOffers = eligibleOffers
    }
}

// MARK: - Capability and paywall policy

public enum CapabilityAction: String, CaseIterable, Codable, Equatable, Sendable {
    case saveStandardProject
    case savePrecisionProject
    case requestMultipleCandidates
    case naturalLanguageInput
    case imageInput
    case multilineInput
    case customDistance
    case expandedCanvasFinder
    case anchorLock
    case segmentRegeneration
    case fork
    case hostRoom
    case hostGuestPassMission
    case scheduledMission
    case repeatingMission
    case advancedRecap
    case afterpaceExport
    case basicRefinement
    case guestPassParticipation
    case receivedFollow
    case invitationAcceptance
    case healthKitConnection
    case basicCompletion
    case privacyAndSafety
    case restorePurchases
    case manageSubscription
    case onboarding
    case firstLaunch
}

public enum CapabilityReason: String, Codable, Equatable, Sendable {
    case included
    case standardQuotaExhausted
    case precisionPreviewConsumed
    case proQuotaExhausted
    case refinementQuotaExhausted
    case activeRoomLimitReached
    case proCapability
    case entitlementUnavailable
}

public enum FreeAlternative: String, Codable, Equatable, Sendable {
    case continueWithExistingProject
    case useStandardProject
    case useTextInitialsOrTemplate
    case usePresetDistance
    case useBasicCanvasFinder
    case joinOrParticipateInAnExistingRoom
    case useBasicMission
    case useBasicRecap
    case useBasicExport
}

public struct PaywallIntent: Equatable, Sendable {
    public let trigger: CapabilityReason
    public let remainingFreeAllowance: Int?
    public let freeAlternative: FreeAlternative?
    /// The owner of the UI uses this opaque initiating context to restore the
    /// person's exact state after dismissal. PurchaseKit never replays work.
    public let initiatingContext: String

    public init(
        trigger: CapabilityReason,
        remainingFreeAllowance: Int?,
        freeAlternative: FreeAlternative?,
        initiatingContext: String
    ) {
        self.trigger = trigger
        self.remainingFreeAllowance = remainingFreeAllowance
        self.freeAlternative = freeAlternative
        self.initiatingContext = initiatingContext
    }
}

public enum CapabilityDecision: Equatable, Sendable {
    case available(FreeAlternative?)
    case requiresPaywall(PaywallIntent)
    case unavailable(CapabilityReason)
}

public struct CapabilityContext: Equatable, Sendable {
    public let entitlement: EntitlementSnapshot
    public let quota: UsageQuotaSnapshot
    public let activeHostedRooms: Int
    public let basicRefinementsOnProject: Int
    public let initiatingContext: String

    public init(
        entitlement: EntitlementSnapshot,
        quota: UsageQuotaSnapshot,
        activeHostedRooms: Int = 0,
        basicRefinementsOnProject: Int = 0,
        initiatingContext: String
    ) {
        self.entitlement = entitlement
        self.quota = quota
        self.activeHostedRooms = max(0, activeHostedRooms)
        self.basicRefinementsOnProject = max(0, basicRefinementsOnProject)
        self.initiatingContext = initiatingContext
    }
}

public struct CapabilityResolver: Sendable {
    public init() {}

    public func resolve(_ action: CapabilityAction, context: CapabilityContext) -> CapabilityDecision {
        let isPro = context.entitlement.grantsPro
        if !isPro, [.unknown, .refreshing].contains(context.entitlement.state) {
            return .unavailable(.entitlementUnavailable)
        }

        switch action {
        case .saveStandardProject:
            if context.quota.standardRemaining > 0 { return .available(.continueWithExistingProject) }
            return isPro
                ? .unavailable(.proQuotaExhausted)
                : paywall(.standardQuotaExhausted, remaining: 0, alternative: .continueWithExistingProject, context: context)
        case .savePrecisionProject:
            if context.quota.precisionRemaining > 0 { return .available(.useStandardProject) }
            return isPro
                ? .unavailable(.proQuotaExhausted)
                : paywall(.precisionPreviewConsumed, remaining: 0, alternative: .useStandardProject, context: context)
        case .requestMultipleCandidates:
            return proGate(isPro, alternative: .useStandardProject, context: context)
        case .naturalLanguageInput, .imageInput, .multilineInput:
            return proGate(isPro, alternative: .useTextInitialsOrTemplate, context: context)
        case .customDistance:
            return proGate(isPro, alternative: .usePresetDistance, context: context)
        case .expandedCanvasFinder, .anchorLock, .segmentRegeneration:
            return proGate(isPro, alternative: .useBasicCanvasFinder, context: context)
        case .fork:
            return proGate(isPro, alternative: .continueWithExistingProject, context: context)
        case .hostRoom:
            let limit = isPro ? 10 : 1
            guard context.activeHostedRooms < limit else {
                return isPro
                    ? .unavailable(.activeRoomLimitReached)
                    : paywall(.activeRoomLimitReached, remaining: 0, alternative: .joinOrParticipateInAnExistingRoom, context: context)
            }
            return .available(.joinOrParticipateInAnExistingRoom)
        case .hostGuestPassMission, .scheduledMission, .repeatingMission:
            return proGate(isPro, alternative: .useBasicMission, context: context)
        case .advancedRecap:
            return proGate(isPro, alternative: .useBasicRecap, context: context)
        case .afterpaceExport:
            return proGate(isPro, alternative: .useBasicExport, context: context)
        case .basicRefinement:
            if isPro || context.basicRefinementsOnProject < 3 { return .available(.continueWithExistingProject) }
            return .unavailable(.refinementQuotaExhausted)
        case .guestPassParticipation, .receivedFollow, .invitationAcceptance,
             .healthKitConnection, .basicCompletion, .privacyAndSafety,
             .restorePurchases, .manageSubscription, .onboarding, .firstLaunch:
            return .available(nil)
        }
    }

    private func proGate(
        _ isPro: Bool,
        alternative: FreeAlternative,
        context: CapabilityContext
    ) -> CapabilityDecision {
        isPro ? .available(alternative) : paywall(.proCapability, remaining: nil, alternative: alternative, context: context)
    }

    private func paywall(
        _ reason: CapabilityReason,
        remaining: Int?,
        alternative: FreeAlternative?,
        context: CapabilityContext
    ) -> CapabilityDecision {
        .requiresPaywall(.init(
            trigger: reason,
            remainingFreeAllowance: remaining,
            freeAlternative: alternative,
            initiatingContext: context.initiatingContext
        ))
    }
}

// MARK: - Deprecated feature compatibility

/// Transitional view used only by feature code that has not yet migrated to
/// `EntitlementSnapshot`. It cannot represent a price or an unverified grant.
@available(*, deprecated, message: "Use EntitlementSnapshot and PurchaseOutcome.")
public enum PurchaseState: Equatable, Sendable {
    case free
    case pro
    case unavailable
    case cancelled
    case pending
}

@available(*, deprecated, message: "Use CapabilityAction.")
public enum ProAction: String, Codable, Equatable, Sendable {
    case multipleCandidates
    case precisionRoute
    case advancedRecap
    case afterpace
    case guestPass
    case scheduledMission
}

/// Compatibility product names only. `foundingAnnual` cannot load, display a
/// price, or purchase; a Founding offer is instead StoreKit offer metadata.
@available(*, deprecated, message: "Use StoreKitProductOffer.")
public enum ProProduct: String, CaseIterable, Sendable {
    case monthly = "io.shaperoom.pro.monthly"
    case annual = "io.shaperoom.pro.annual"
    case foundingAnnual = "legacy.founding.offer.unavailable"

    @available(*, deprecated, message: "Production prices come only from StoreKitProductOffer.localizedPrice.")
    public var fallbackPriceLabel: String { "" }
}

@available(*, deprecated, message: "Use StoreKitProductOffer.")
public struct ProProductOffer: Equatable, Sendable {
    public let product: ProProduct
    public let displayPrice: String
    public let isStoreKitPrice: Bool

    public init(product: ProProduct, displayPrice: String, isStoreKitPrice: Bool) {
        self.product = product
        self.displayPrice = displayPrice
        self.isStoreKitPrice = isStoreKitPrice && !displayPrice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

@available(*, deprecated, message: "Use CapabilityAction.")
public enum ProjectCapability: String, CaseIterable, Sendable {
    case standardRoute, precisionPreview, multipleCandidates, naturalLanguage,
         photoInput, textInput, canvasFinder, segmentEdit, fork, activeRooms,
         guestPassMission, scheduledMission, repeatMission, advancedRecap, afterpace
}

@available(*, deprecated, message: "Use CapabilityDecision.")
public struct CapabilityResolution: Equatable, Sendable {
    public let isAvailable: Bool
    public let requiresPro: Bool
    public let reason: String

    public init(isAvailable: Bool, requiresPro: Bool, reason: String) {
        self.isAvailable = isAvailable
        self.requiresPro = requiresPro
        self.reason = reason
    }
}

@available(*, deprecated, message: "Use CapabilityResolver with an EntitlementSnapshot and UsageQuotaSnapshot.")
public struct PurchaseCapabilityResolver: Sendable {
    public init() {}

    public func resolve(
        _ capability: ProjectCapability,
        state: PurchaseState,
        precisionPreviewsUsed: Int = 0
    ) -> CapabilityResolution {
        let entitlement = EntitlementSnapshot(
            state: state == .pro ? .active : .free,
            provenance: state == .pro ? .storeKitVerified : .none,
            freshness: .current
        )
        let quota = UsageQuotaSnapshot(
            cycle: .bootstrap,
            standardRemaining: 4,
            precisionRemaining: precisionPreviewsUsed == 0 ? 1 : 0,
            hasConflict: false,
            pendingEventCount: 0
        )
        let action: CapabilityAction = switch capability {
        case .standardRoute: .saveStandardProject
        case .precisionPreview: .savePrecisionProject
        case .multipleCandidates: .requestMultipleCandidates
        case .naturalLanguage: .naturalLanguageInput
        case .photoInput: .imageInput
        case .textInput: .firstLaunch
        case .canvasFinder: .expandedCanvasFinder
        case .segmentEdit: .segmentRegeneration
        case .fork: .fork
        case .activeRooms: .hostRoom
        case .guestPassMission: .hostGuestPassMission
        case .scheduledMission: .scheduledMission
        case .repeatMission: .repeatingMission
        case .advancedRecap: .advancedRecap
        case .afterpace: .afterpaceExport
        }
        switch CapabilityResolver().resolve(action, context: .init(entitlement: entitlement, quota: quota, initiatingContext: "legacy")) {
        case .available: return .init(isAvailable: true, requiresPro: false, reason: CapabilityReason.included.rawValue)
        case .requiresPaywall(let intent): return .init(isAvailable: false, requiresPro: true, reason: intent.trigger.rawValue)
        case .unavailable(let reason): return .init(isAvailable: false, requiresPro: false, reason: reason.rawValue)
        }
    }
}

extension EntitlementSnapshot {
    var legacyPurchaseState: PurchaseState {
        if grantsPro { return .pro }
        switch state {
        case .pending: return .pending
        case .unavailable, .unknown, .refreshing: return .unavailable
        default: return .free
        }
    }
}

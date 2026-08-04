import Observation
import SwiftUI
import AppCore
import DesignSystem
import PurchaseKit

public enum FeaturePaywallBoundary { public static let isBootstrap = false }

public enum PaywallContext: Equatable, Sendable {
    case explicitProAction(ProAction)
    case quotaBoundary
}

@MainActor
@Observable
public final class PaywallViewModel {
    public private(set) var state: PurchaseState = .unavailable
    public private(set) var offers: [ProProductOffer] = []
    public private(set) var selectedProduct: ProProduct?

    private let provider: any PurchaseProviding

    public init(provider: any PurchaseProviding = UnavailablePurchaseProvider()) { self.provider = provider }

    public func load() async {
        state = await provider.state()
        offers = await provider.availableOffers().filter(\.isStoreKitPrice)
        if let selectedProduct, !offers.contains(where: { $0.product == selectedProduct }) {
            self.selectedProduct = nil
        }
    }

    public func select(_ offer: ProProductOffer) { selectedProduct = offer.product }
    public func purchaseSelected() async {
        guard let selectedProduct else { return }
        state = await provider.purchase(selectedProduct)
    }
    public func restore() async { state = await provider.restorePurchases() }
}

public struct PaywallView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var model: PaywallViewModel
    private let context: PaywallContext
    private let onDismiss: () -> Void

    public init(
        context: PaywallContext,
        provider: any PurchaseProviding = UnavailablePurchaseProvider(),
        onDismiss: @escaping () -> Void
    ) {
        _model = State(initialValue: PaywallViewModel(provider: provider))
        self.context = context
        self.onDismiss = onDismiss
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                PaywallHeader(dismiss: onDismiss)
                PaywallContextCard(context: context)
                PaywallAlternatives()
                PaywallOffers(
                    offers: model.offers,
                    selectedProduct: model.selectedProduct,
                    select: model.select,
                    purchase: { Task { await model.purchaseSelected() } }
                )
                SRButton(title: "Restore purchases", icon: .retry, style: .secondary, action: { Task { await model.restore() } })
                PaywallStateMessage(state: model.state)
                SRButton(title: "Not now", icon: .retry, style: .tertiary, action: onDismiss)
            }
            .padding(SRTokens.spacing(.five))
            .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
        }
        .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea())
        .task { await model.load() }
        .accessibilityIdentifier("paywall")
    }
}

private struct PaywallHeader: View {
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                Text("SHAPEROOM PRO").font(SRTokens.font(.badge))
                Text("Choose more when you need it")
                    .font(SRTokens.font(.display))
            }
            Spacer()
            Button(action: dismiss) {
                SRIcon(.retry, accessibility: .iconControl(label: "Close paywall"))
                    .frame(width: SRTokens.size(.hitMinimum), height: SRTokens.size(.hitMinimum))
            }
            .buttonStyle(SRPressScaleButtonStyle())
        }
    }
}

private struct PaywallContextCard: View {
    let context: PaywallContext

    var body: some View {
        SRCard(variant: .privacy, isTappable: false, accessibilityLabel: "Why this option is shown") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                Text("This is optional")
                    .font(SRTokens.font(.title3))
                Text(message)
                    .font(SRTokens.font(.body))
            }
        }
    }

    private var message: String {
        switch context {
        case .explicitProAction: "You chose a Pro-only route or room capability. Nothing starts until you make a StoreKit choice."
        case .quotaBoundary: "Your saved local route remains available. Pro is one option after the free quota boundary."
        }
    }
}

private struct PaywallAlternatives: View {
    var body: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: "Free alternatives") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                Text("Free stays useful")
                    .font(SRTokens.font(.title3))
                Text("Template routes, local results, import review, Guide Only, and private-room access when iCloud is available remain available without a purchase.")
                    .font(SRTokens.font(.body))
            }
        }
    }
}

private struct PaywallOffers: View {
    let offers: [ProProductOffer]
    let selectedProduct: ProProduct?
    let select: (ProProductOffer) -> Void
    let purchase: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            if offers.isEmpty {
                SRStateView(
                    model: try! SRStateViewModel(state: .offline, title: "Offers are unavailable", message: "No price is shown until StoreKit provides a verified localized offer."),
                    retryTitle: nil,
                    retryAction: nil
                )
            } else {
                ForEach(offers, id: \.product.rawValue) { offer in
                    SRCard(variant: offer.product == selectedProduct ? .selected : .standard, accessibilityLabel: offer.displayPrice, action: { select(offer) }) {
                        Text(offer.displayPrice).font(SRTokens.font(.bodyEmphasis))
                    }
                }
                SRButton(title: "Continue with Pro", icon: .pro, size: .large, isDisabled: selectedProduct == nil, action: purchase)
            }
        }
    }
}

private struct PaywallStateMessage: View {
    let state: PurchaseState

    var body: some View {
        Text(message)
            .font(SRTokens.font(.caption))
            .accessibilityLabel(message)
    }

    private var message: String {
        switch state {
        case .free: "You are using the free plan."
        case .pro: "A verified Pro entitlement is active."
        case .cancelled: "Purchase was cancelled."
        case .pending: "Purchase is pending."
        case .unavailable: "Purchases are unavailable right now."
        }
    }
}

import SwiftUI
import Observation
import AppCore
import DesignSystem
import PurchaseKit

public enum FeaturePaywallBoundary { public static let isBootstrap = false }
public enum PaywallTrigger: Equatable, Sendable { case explicitProAction(ProAction), quotaBoundary; public var isAllowed: Bool { true } }

@MainActor @Observable
public final class PaywallViewModel {
    public private(set) var state: PurchaseState = .free
    public private(set) var selectedProduct: ProProduct?
    public private(set) var offers: [ProProductOffer] = []
    private let purchaseProvider: any PurchaseProviding
    public init(purchaseProvider: any PurchaseProviding) { self.purchaseProvider = purchaseProvider }
    public func load() async { state = await purchaseProvider.state(); offers = await purchaseProvider.availableOffers(); if let selectedProduct, !offers.map(\.product).contains(selectedProduct) { self.selectedProduct = nil } }
    public func select(_ product: ProProduct) { selectedProduct = product }
    public func purchase() async { guard let selectedProduct else { return }; state = await purchaseProvider.purchase(selectedProduct) }
    public func restore() async { state = await purchaseProvider.restorePurchases() }
}

public struct PaywallView: View {
    @State private var model: PaywallViewModel
    @Environment(\.colorScheme) private var colorScheme
    private let onDismiss: () -> Void
    public init(demoMode: Bool = false, onDismiss: @escaping () -> Void) {
        _model = State(initialValue: PaywallViewModel(purchaseProvider: demoMode ? DemoPurchaseProvider() : StoreKitPurchaseProvider()))
        self.onDismiss = onDismiss
    }
    public var body: some View {
        ZStack {
            SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea()
            ProRouteBackdrop()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: SRTokens.spacing(.six)) {
                    header
                    hero
                    comparison
                    plans
                    purchaseState
                    SRButton(title: SRStrings.text("paywall.purchase"), systemImage: "crown.fill", size: .large, isDisabled: model.selectedProduct == nil) { Task { await model.purchase() } }
                        .accessibilityIdentifier("pricing.purchase")
                    Button { Task { await model.restore() } } label: {
                        Text(SRStrings.localized("Restore purchases", "구매 복원"))
                            .font(SRTokens.font(.bodyEmphasis))
                            .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(SRPressScaleButtonStyle())
                    .accessibilityIdentifier("pricing.restore")
                    Text(SRStrings.localized("No ads, lifetime plan, course packs, Creator subscription, or combined app subscription at initial launch.", "출시 초기에는 광고, 평생권, 코스 팩, Creator 구독, 두 앱 통합 구독을 운영하지 않습니다."))
                        .font(SRTokens.font(.caption))
                        .foregroundStyle(SRTokens.color(.textTertiary, scheme: colorScheme))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
                .padding(.horizontal, SRTokens.spacing(.four))
                .padding(.vertical, SRTokens.spacing(.three))
            }
        }
        .task { await model.load() }
    }

    private var header: some View {
        HStack {
            Text("SHAPEROOM / PRO").font(SRTokens.font(.badge)).tracking(1.6)
                .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
                    .frame(width: 46, height: 46)
                    .background(SRTokens.color(.surfaceElevated, scheme: colorScheme), in: Circle())
                    .overlay(Circle().stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1))
            }
            .buttonStyle(SRPressScaleButtonStyle())
            .accessibilityLabel(SRStrings.text("paywall.dismiss"))
            .accessibilityIdentifier("paywall.dismiss")
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            SRBadge(kind: .pro, title: SRStrings.localized("FOUNDING RUNNERS", "파운딩 러너"), accessibilityLabel: SRStrings.localized("Founding runner offer", "파운딩 러너 혜택"))
            Text(SRStrings.localized("More shapes.\nMore ways to run them.", "더 많은 모양.\n더 정교한 달리기."))
                .font(SRTokens.font(.display))
                .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
            Text(SRStrings.localized("Free stays useful. Pro opens the route studio, larger private circles and advanced recaps—without an external LLM dependency.", "Free도 핵심 기능을 유지합니다. Pro는 외부 LLM 의존 없이 코스 스튜디오, 더 큰 비공개 서클, 고급 리캡을 엽니다."))
                .font(SRTokens.font(.body))
                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
        }
    }

    private var comparison: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: SRTokens.spacing(.three)) { tierCard(isPro: false); tierCard(isPro: true) }
            VStack(spacing: SRTokens.spacing(.three)) { tierCard(isPro: false); tierCard(isPro: true) }
        }
    }

    private func tierCard(isPro: Bool) -> some View {
        let freeItems = [
            SRStrings.localized("4 Standard / month", "월 Standard 4개"),
            SRStrings.localized("First Precision Preview", "첫 Precision Preview 1개"),
            SRStrings.localized("Unlimited received-route Follow", "공유받은 코스 Follow 무제한"),
            SRStrings.localized("Unlimited room joining · 1 active room", "방 참여 무제한 · 활성 방 1개"),
            SRStrings.localized("Basic missions and recaps", "기본 미션과 기본 리캡")
        ]
        let proItems = [
            SRStrings.localized("60 Standard + 30 Precision / month", "월 Standard 60개 + Precision 30개"),
            SRStrings.localized("3–5 candidates · text · photo · Canvas", "후보 3~5개 · 자연어 · 사진 · Canvas"),
            SRStrings.localized("Segment edit · Fork", "구간 편집 · Fork"),
            SRStrings.localized("10 active rooms · 4 Guest Passes", "활성 방 10개 · Guest Pass 월 4개"),
            SRStrings.localized("Scheduled missions · advanced recap · AFTERPACE", "예약·반복 미션 · 고급 리캡 · AFTERPACE")
        ]
        return VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            HStack {
                Text(isPro ? "PRO" : "FREE").font(SRTokens.font(.title2))
                Spacer()
                Text(isPro ? SRStrings.localized("from ₩3,250/mo", "월 환산 3,250원부터") : "₩0")
                    .font(SRTokens.font(.metricSecondary))
                    .foregroundStyle(SRTokens.color(isPro ? .inkRouteVisited : .inkRoute, scheme: colorScheme))
            }
            ForEach(isPro ? proItems : freeItems, id: \.self) { item in
                HStack(alignment: .top, spacing: SRTokens.spacing(.two)) {
                    Image(systemName: isPro ? "sparkle" : "checkmark")
                        .font(.caption.bold())
                        .foregroundStyle(SRTokens.color(isPro ? .inkRouteVisited : .inkRoute, scheme: colorScheme))
                    Text(item).font(SRTokens.font(.caption)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(SRTokens.spacing(.four))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SRTokens.color(isPro ? .surfacePrivacy : .surfacePrimary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).stroke(SRTokens.color(isPro ? .inkRoute : .borderSubtle, scheme: colorScheme), lineWidth: isPro ? 2 : 1))
    }

    @ViewBuilder private var plans: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            HStack { Text(SRStrings.localized("Choose your pace", "요금제 선택")).font(SRTokens.font(.title2)); Spacer(); Text(SRStrings.localized("Cancel anytime", "언제든 취소")).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
            if model.offers.isEmpty {
                SRStateView(model: try! SRStateViewModel(state: .restricted, title: SRStrings.text("paywall.unavailable"), message: SRStrings.localized("StoreKit products are not available on this account or build. The plan policy remains visible; purchase stays disabled.", "이 계정 또는 빌드에서 StoreKit 상품을 사용할 수 없습니다. 요금 정책은 표시하되 구매는 비활성화합니다.")), retryTitle: SRStrings.text("retry"), retryAction: { Task { await model.load() } })
            } else {
                ForEach(model.offers, id: \.product.rawValue) { offer in planCard(offer) }
            }
        }
        .accessibilityIdentifier("pricing.plan")
    }

    private func planCard(_ offer: ProProductOffer) -> some View {
        let selected = model.selectedProduct == offer.product
        return Button { model.select(offer.product) } label: {
            HStack(spacing: SRTokens.spacing(.three)) {
                ZStack {
                    Circle().stroke(SRTokens.color(.borderStrong, scheme: colorScheme), lineWidth: 1).frame(width: 24, height: 24)
                    if selected { Circle().fill(SRTokens.color(.inkRoute, scheme: colorScheme)).frame(width: 14, height: 14) }
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack { Text(label(offer.product)).font(SRTokens.font(.bodyEmphasis)); if offer.product == .annual { SRBadge(kind: .pro, title: SRStrings.localized("BEST VALUE", "최대 할인"), accessibilityLabel: "Best value") } }
                    Text(offer.displayPrice).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                }
                Spacer()
            }
            .padding(SRTokens.spacing(.four))
            .background(SRTokens.color(selected ? .surfacePrivacy : .surfacePrimary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).stroke(SRTokens.color(selected ? .inkRoute : .borderSubtle, scheme: colorScheme), lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(SRPressScaleButtonStyle())
        .accessibilityLabel("\(label(offer.product)), \(offer.displayPrice)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var purchaseState: some View {
        switch model.state {
        case .pro:
            Label(SRStrings.localized("Pro is active on this account.", "이 계정에서 Pro가 활성화되었습니다."), systemImage: "checkmark.seal.fill").foregroundStyle(SRTokens.color(.semanticSuccess, scheme: colorScheme))
        case .pending:
            Label(SRStrings.localized("Purchase approval is pending.", "구매 승인을 기다리고 있습니다."), systemImage: "clock.fill").foregroundStyle(SRTokens.color(.semanticWarning, scheme: colorScheme))
        case .cancelled:
            Label(SRStrings.localized("Purchase was cancelled. Nothing was charged.", "구매가 취소되었습니다. 결제되지 않았습니다."), systemImage: "xmark.circle").foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
        case .unavailable:
            Label(SRStrings.text("paywall.unavailable"), systemImage: "exclamationmark.triangle.fill").foregroundStyle(SRTokens.color(.semanticWarning, scheme: colorScheme))
        case .free:
            EmptyView()
        }
    }
    private func label(_ product: ProProduct) -> String { switch product { case .monthly: SRStrings.text("paywall.monthly"); case .annual: SRStrings.text("paywall.annual"); case .foundingAnnual: SRStrings.text("paywall.founding") } }
}

private struct ProRouteBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        GeometryReader { proxy in
            Path { path in
                path.move(to: CGPoint(x: proxy.size.width * 0.78, y: -20))
                path.addCurve(to: CGPoint(x: -30, y: proxy.size.height * 0.42), control1: CGPoint(x: proxy.size.width * 0.95, y: proxy.size.height * 0.18), control2: CGPoint(x: proxy.size.width * 0.20, y: proxy.size.height * 0.16))
            }
            .stroke(SRTokens.color(.inkRouteSecondary, scheme: colorScheme).opacity(0.18), style: StrokeStyle(lineWidth: 34, lineCap: .round))
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

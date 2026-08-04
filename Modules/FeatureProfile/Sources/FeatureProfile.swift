import SwiftUI
import Observation
import AppCore
import DesignSystem
import PurchaseKit
import AfterpaceBridge
import FeatureAccount

public enum FeatureProfileBoundary { public static let isBootstrap = false }
public struct ProfileQuota: Equatable, Sendable { public let standardUsed: Int; public let standardLimit: Int; public let precisionUsed: Int; public let precisionLimit: Int; public let guestPassRemaining: Int; public let activeRoomLimit: Int; public init(standardUsed: Int = 0, standardLimit: Int = 4, precisionUsed: Int = 1, precisionLimit: Int = 1, guestPassRemaining: Int = 0, activeRoomLimit: Int = 1) { self.standardUsed = standardUsed; self.standardLimit = standardLimit; self.precisionUsed = precisionUsed; self.precisionLimit = precisionLimit; self.guestPassRemaining = guestPassRemaining; self.activeRoomLimit = activeRoomLimit } }
@MainActor @Observable
public final class ProfileViewModel {
    public var quota = ProfileQuota()
    public private(set) var purchaseState: PurchaseState = .free
    public private(set) var afterpaceAvailability: ExportAvailability = .unavailable
    public private(set) var deletionRequested = false
    private let purchases: any PurchaseProviding
    private let exporter: any AfterpaceExporting
    private let quotaLedger: ProjectQuotaLedger
    public init(purchases: any PurchaseProviding = StoreKitPurchaseProvider(), exporter: any AfterpaceExporting = UnavailableAfterpaceExporter(), quotaLedger: ProjectQuotaLedger = ProjectQuotaLedger()) { self.purchases = purchases; self.exporter = exporter; self.quotaLedger = quotaLedger }
    public func load() async {
        purchaseState = await purchases.state()
        afterpaceAvailability = await exporter.availability()
        let snapshot = await quotaLedger.snapshot(state: purchaseState)
        let standardLimit = purchaseState == .pro ? 60 : 4
        let precisionLimit = purchaseState == .pro ? 30 : 1
        quota = ProfileQuota(standardUsed: standardLimit - snapshot.standardRemaining, standardLimit: standardLimit, precisionUsed: precisionLimit - snapshot.precisionRemaining, precisionLimit: precisionLimit, guestPassRemaining: snapshot.guestPassRemaining, activeRoomLimit: snapshot.activeRoomLimit)
    }
    public func deleteLocalData() { deletionRequested = true }
}
public struct ProfileView: View {
    @State private var model = ProfileViewModel()
    @State private var showingDeleteConfirmation = false
    @Environment(\.colorScheme) private var colorScheme
    private let onExplicitProAction: () -> Void
    private let accountViewModel: AccountViewModel?
    public init(onExplicitProAction: @escaping () -> Void, accountViewModel: AccountViewModel? = nil) { self.onExplicitProAction = onExplicitProAction; self.accountViewModel = accountViewModel }
    public var body: some View {
        ZStack {
            SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                        Text("YOU / 04").font(SRTokens.font(.badge)).tracking(1.6).foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                        Text(SRStrings.localized("Your shapes.\nYour circle.", "나의 모양.\n나의 서클."))
                            .font(SRTokens.font(.display))
                        Text(SRStrings.localized("Identity, local route history and plan limits live here.", "계정, 로컬 경로 기록, 요금제 한도를 한곳에서 관리합니다."))
                            .font(SRTokens.font(.callout))
                            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                    }
                    if let accountViewModel { AccountProfileSection(viewModel: accountViewModel) } else { AccountProfileSection() }
                    SRCard(variant: .standard, isTappable: false, accessibilityLabel: SRStrings.text("profile.history")) {
                        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                            HStack { Image(systemName: "point.3.filled.connected.trianglepath.dotted").foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme)); Text(SRStrings.text("profile.history")).font(SRTokens.font(.title3)) }
                            Text(SRStrings.text("profile.empty")).font(SRTokens.font(.callout)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                        }
                    }
                    quotaCard
                    privacyCard
                    SRCard(variant: .standard, isTappable: false, accessibilityLabel: SRStrings.text("profile.afterpace")) {
                        HStack(spacing: SRTokens.spacing(.three)) {
                            Image(systemName: "arrow.up.forward.app.fill").font(.title3).foregroundStyle(SRTokens.color(.inkRouteVisited, scheme: colorScheme))
                            VStack(alignment: .leading, spacing: 2) { Text(SRStrings.text("profile.afterpace")).font(SRTokens.font(.title3)); Text(model.afterpaceAvailability == .ready ? "Ready" : SRStrings.text("profile.afterpaceUnavailable")).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
                            Spacer()
                            SRBadge(kind: .pro, title: "PRO", accessibilityLabel: "Pro feature")
                        }
                    }
                    Color.clear.frame(height: 98)
                }
                .padding(.horizontal, SRTokens.spacing(.four))
                .padding(.top, SRTokens.spacing(.three))
            }
        }
        .accessibilityIdentifier("tab.me")
        .task { await model.load() }
    }

    private var quotaCard: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: SRStrings.text("profile.quota")) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
                HStack { Text(SRStrings.text("profile.quota")).font(SRTokens.font(.title3)); Spacer(); SRBadge(kind: model.purchaseState == .pro ? .pro : .status, title: model.purchaseState == .pro ? "PRO" : "FREE", accessibilityLabel: "Current plan") }
                SRQuotaMeter(model: try! SRQuotaMeterModel(remaining: model.quota.standardLimit - model.quota.standardUsed, limit: model.quota.standardLimit, valueText: "Standard \(model.quota.standardUsed)/\(model.quota.standardLimit)"), state: .content, accessibilityLabel: "Standard quota", accessibilityHint: "Remaining monthly projects")
                    .accessibilityIdentifier("quota.profile")
                HStack(spacing: SRTokens.spacing(.two)) {
                    quotaMetric(value: "\(model.quota.precisionLimit - model.quota.precisionUsed)", label: "Precision")
                    quotaMetric(value: "\(model.quota.guestPassRemaining)", label: "Guest Pass")
                    quotaMetric(value: "\(model.quota.activeRoomLimit)", label: SRStrings.localized("Rooms", "활성 룸"))
                }
                SRButton(title: SRStrings.localized("Compare Free and Pro", "Free와 Pro 비교"), systemImage: "crown.fill", style: .secondary, accessibilityHint: "Open Pro plans", action: onExplicitProAction)
                    .accessibilityIdentifier("pricing.open")
            }
        }
    }

    private func quotaMetric(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) { Text(value).font(SRTokens.font(.metricSecondary)); Text(label).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textTertiary, scheme: colorScheme)) }
            .padding(SRTokens.spacing(.three))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
    }

    private var privacyCard: some View {
        SRCard(variant: .privacy, isTappable: false, accessibilityLabel: SRStrings.localized("Privacy and local data", "개인정보 및 로컬 데이터")) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Text(SRStrings.localized("Privacy and local data", "개인정보 및 로컬 데이터")).font(SRTokens.font(.title3))
                SRPrivacyLabel(kind: .localOnly, title: "GPS stays local", message: SRStrings.text("create.local"), accessibilityHint: "Local deletion does not claim remote deletion")
                if showingDeleteConfirmation {
                    Text(SRStrings.text("profile.deleteConfirm")).font(SRTokens.font(.bodyEmphasis))
                    HStack {
                        SRButton(title: SRStrings.text("cancel"), style: .tertiary) { showingDeleteConfirmation = false }
                        SRButton(title: SRStrings.text("profile.delete"), systemImage: "trash", style: .destructive) { model.deleteLocalData(); showingDeleteConfirmation = false }
                    }
                } else {
                    SRButton(title: SRStrings.text("profile.delete"), systemImage: "trash", style: .destructive, accessibilityHint: "Request local data deletion") { showingDeleteConfirmation = true }
                }
                if model.deletionRequested { Text(SRStrings.localized("Local deletion requested.", "로컬 데이터 삭제가 요청되었습니다.")).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
            }
        }
    }
}

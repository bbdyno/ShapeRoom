import Observation
import SwiftUI
import AppCore
import DesignSystem
import MemberData
import PurchaseKit

public enum FeatureProfileBoundary { public static let isBootstrap = false }

public struct ProfileDebugEntitlementControls {
    let isEnabled: () async -> Bool
    let setEnabled: (Bool) async -> Void

    public init(
        isEnabled: @escaping () async -> Bool,
        setEnabled: @escaping (Bool) async -> Void
    ) {
        self.isEnabled = isEnabled
        self.setEnabled = setEnabled
    }
}

@MainActor
@Observable
public final class ProfileViewModel {
    public private(set) var profile: LocalUserProfile?
    public private(set) var message: String?
    public private(set) var isSaving = false

    private let service: LocalProfileService

    public init(service: LocalProfileService) { self.service = service }

    public func load() async {
        do { profile = try await service.load() }
        catch { message = "Your local profile could not be read. You can reset it from this screen." }
    }

    public func updateNickname(_ nickname: String) async {
        guard let profile else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let updated = try LocalUserProfile(
                id: profile.id,
                nickname: nickname,
                avatarStyle: profile.avatarStyle,
                preferredLanguage: profile.preferredLanguage,
                visibility: profile.visibility,
                onboardingCompleted: profile.onboardingCompleted
            )
            self.profile = try await service.update(updated)
            message = "Saved on this iPhone."
        } catch {
            message = "Choose a nickname between 1 and 24 characters."
        }
    }
}

public struct ProfileView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var model: ProfileViewModel
    @State private var nickname = ""
    @State private var showResetConfirmation = false

    private let onRequestPro: () -> Void
    private let onResetLocalData: () -> Void
    private let onReplayOnboarding: () -> Void
    private let debugEntitlementControls: ProfileDebugEntitlementControls?

    public init(
        profileService: LocalProfileService,
        onRequestPro: @escaping () -> Void,
        onResetLocalData: @escaping () -> Void,
        onReplayOnboarding: @escaping () -> Void,
        debugEntitlementControls: ProfileDebugEntitlementControls? = nil
    ) {
        _model = State(initialValue: ProfileViewModel(service: profileService))
        self.onRequestPro = onRequestPro
        self.onResetLocalData = onResetLocalData
        self.onReplayOnboarding = onReplayOnboarding
        self.debugEntitlementControls = debugEntitlementControls
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                ProfileHeader()
                if let profile = model.profile {
                    ProfileIdentityCard(profile: profile, nickname: $nickname, isSaving: model.isSaving, save: { Task { await model.updateNickname(nickname) } })
                    ProfilePrivacyCard(profile: profile)
                } else {
                    SRStateView(
                        model: try! SRStateViewModel(state: .loading, title: "Loading local profile", message: "No network account is required."),
                        retryTitle: nil,
                        retryAction: nil
                    )
                }
                ProfilePlanCard(openPaywall: onRequestPro)
#if DEBUG
                if let debugEntitlementControls {
                    ProfileDebugEntitlementCard(controls: debugEntitlementControls)
                }
#endif
                ProfileAfterpaceCard()
                ProfileResetCard(
                    showingConfirmation: $showResetConfirmation,
                    reset: onResetLocalData,
                    replay: onReplayOnboarding
                )
                if let message = model.message {
                    Text(message).font(SRTokens.font(.caption))
                }
            }
            .padding(SRTokens.spacing(.five))
            .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
        }
        .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea())
        .task {
            await model.load()
            nickname = model.profile?.nickname ?? ""
        }
        .accessibilityIdentifier("tab.me")
    }
}

#if DEBUG
private struct ProfileDebugEntitlementCard: View {
    let controls: ProfileDebugEntitlementControls
    @State private var isProEnabled = false
    @State private var isUpdating = false

    var body: some View {
        SRCard(variant: .warning, isTappable: false, accessibilityLabel: "Debug entitlement controls") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Text(verbatim: "DEBUG · Pro test mode")
                    .font(SRTokens.font(.title3))
                Text(verbatim: "Tests Pro gates locally. It does not create an App Store transaction and is absent from Release builds.")
                    .font(SRTokens.font(.caption))

                SRButton(
                    title: isProEnabled ? "Disable Pro test mode" : "Enable Pro test mode",
                    icon: .pro,
                    style: .secondary,
                    isLoading: isUpdating,
                    action: toggleProMode
                )
                .accessibilityIdentifier("debug.pro-mode.toggle")

                Text(verbatim: isProEnabled ? "Pro test access is ON" : "StoreKit entitlement is in control")
                    .font(SRTokens.font(.caption))
            }
        }
        .task {
            isProEnabled = await controls.isEnabled()
        }
    }

    private func toggleProMode() {
        guard !isUpdating else { return }
        let nextValue = !isProEnabled
        isUpdating = true
        Task {
            await controls.setEnabled(nextValue)
            isProEnabled = await controls.isEnabled()
            isUpdating = false
        }
    }
}
#endif

private struct ProfileHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text("ME").font(SRTokens.font(.badge))
            Text("Your local ShapeRoom")
                .font(SRTokens.font(.display))
            Text("There is no ShapeRoom account to sign in to. Your profile is stored on this iPhone.")
                .font(SRTokens.font(.body))
        }
        .accessibilityAddTraits(.isHeader)
    }
}

private struct ProfileIdentityCard: View {
    let profile: LocalUserProfile
    @Binding var nickname: String
    let isSaving: Bool
    let save: () -> Void

    var body: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: "Local profile") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                HStack(spacing: SRTokens.spacing(.three)) {
                    SRIcon(icon(for: profile.avatarStyle), size: .avatarLarge, accessibility: .decorative)
                    VStack(alignment: .leading) {
                        Text(profile.nickname).font(SRTokens.font(.title2))
                        Text("Local profile").font(SRTokens.font(.caption))
                    }
                }
                TextField("Nickname", text: $nickname)
                    .textFieldStyle(.roundedBorder)
                SRButton(title: "Save nickname", icon: .success, isLoading: isSaving, action: save)
            }
        }
    }

    private func icon(for style: LocalAvatarStyle) -> SRIconName {
        switch style {
        case .heart: .shapeHeart
        case .star: .shapeStar
        case .dog: .shapeDog
        case .cat: .shapeCat
        case .fish: .shapeFish
        case .initials: .shapeInitials
        }
    }
}

private struct ProfilePrivacyCard: View {
    let profile: LocalUserProfile

    var body: some View {
        SRCard(variant: .privacy, isTappable: false, accessibilityLabel: "Local profile privacy") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                SRPrivacyLabel(
                    kind: .localOnly,
                    title: "Original data stays local",
                    message: "Room visibility is \(profile.visibility == .localOnly ? "local only" : "limited to private room members when you explicitly join").",
                    accessibilityHint: "No original route or workout trace is projected"
                )
                Text("Language: \(profile.preferredLanguage.rawValue)")
                    .font(SRTokens.font(.caption))
            }
        }
    }
}

private struct ProfilePlanCard: View {
    let openPaywall: () -> Void

    var body: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: "Plan and quota") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Text("Plan and quota").font(SRTokens.font(.title3))
                Text("A purchase is optional. Offers and localized prices are shown only when StoreKit provides them.")
                    .font(SRTokens.font(.body))
                SRButton(title: "Compare Free and Pro", icon: .pro, style: .secondary, action: openPaywall)
            }
        }
    }
}

private struct ProfileAfterpaceCard: View {
    var body: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: "AFTERPACE availability") {
            HStack(spacing: SRTokens.spacing(.three)) {
                SRIcon(.export, accessibility: .decorative)
                VStack(alignment: .leading) {
                    Text("AFTERPACE").font(SRTokens.font(.title3))
                    Text("Availability is checked only when you choose an export.")
                        .font(SRTokens.font(.caption))
                }
            }
        }
    }
}

private struct ProfileResetCard: View {
    @Binding var showingConfirmation: Bool
    let reset: () -> Void
    let replay: () -> Void

    var body: some View {
        SRCard(variant: .warning, isTappable: false, accessibilityLabel: "Local data controls") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Text("Local data controls").font(SRTokens.font(.title3))
                Text("Reset removes profile-linked local ShapeRoom caches on this iPhone. It does not claim to delete shared records owned by other room members.")
                    .font(SRTokens.font(.body))
                if showingConfirmation {
                    SRButton(title: "Confirm local reset", icon: .warning, style: .destructive, action: reset)
                    SRButton(title: "Cancel", icon: .retry, style: .tertiary, action: { showingConfirmation = false })
                } else {
                    SRButton(title: "Reset local data", icon: .warning, style: .destructive, action: { showingConfirmation = true })
                }
                SRButton(title: "Replay onboarding", icon: .routeCreate, style: .secondary, action: replay)
            }
        }
    }
}

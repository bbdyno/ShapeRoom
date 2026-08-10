import Combine
import CloudKit
import SwiftUI
import AppCore
import DesignSystem
import Domain
import FeatureCreate
import FeatureOnboarding
import FeaturePaywall
import FeatureProfile
import FeatureResult
import FeatureRooms
import FeatureRun

@MainActor
struct RootView: View {
    private enum LaunchState {
        case loading
        case onboarding
        case ready
    }

    @State private var coordinator = AppCoordinator()
    @State private var launchState: LaunchState = .loading
    @State private var selectedProject: RouteProject?
    @State private var showPaywall = false
    @State private var paywallContext: PaywallContext = .quotaBoundary
    @State private var entitlementRefreshRevision = 0

    private let services: AppServices

    init(services: AppServices? = nil) {
        self.services = services ?? .live()
    }

    var body: some View {
        Group {
            switch launchState {
            case .loading:
                ProgressView("Preparing ShapeRoom")
                    .task { await loadLaunchState() }
            case .onboarding:
                OnboardingView(profileService: services.profileService, onCompleted: { _ in
                    launchState = .ready
                    coordinator.select(.create)
                })
            case .ready:
                AdaptiveMainTabHost(
                    navigation: coordinator.tabs,
                    badges: coordinator.tabBadges,
                    create: createView,
                    rooms: roomsView,
                    results: ResultsHomeView(model: services.results),
                    me: profileView
                )
            }
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { coordinator.runPresentation != nil },
                set: { if !$0 { coordinator.dismissRun() } }
            )
        ) {
            if let presentation = coordinator.runPresentation,
               let project = selectedProject,
               project.id == presentation.projectID {
                RunFlowView(
                    project: project,
                    origin: presentation.origin,
                    onDismiss: coordinator.dismissRun,
                    onCompleted: saveRunOutcome
                )
            } else {
                MissingRunProjectView(dismiss: coordinator.dismissRun)
            }
        }
        .fullScreenCover(isPresented: $showPaywall, onDismiss: {
            coordinator.dismissModal()
            entitlementRefreshRevision &+= 1
        }) {
            PaywallView(context: paywallContext, provider: services.purchaseProvider, onDismiss: { showPaywall = false })
        }
        .onOpenURL { url in
            guard let deepLink = TabDeepLinkParser.parse(url) else { return }
            coordinator.open(deepLink)
        }
        .task {
            await acceptPendingCloudShares()
        }
        .onReceive(NotificationCenter.default.publisher(for: .shapeRoomAcceptedShare)) { _ in
            Task { await acceptPendingCloudShares() }
        }
    }

    private var createView: some View {
        CreateHomeView(
            projects: services.routeProjects,
            quota: services.quotaLedger,
            purchaseProvider: services.purchaseProvider,
            initialPurchaseState: services.initialPurchaseState,
            entitlementRefreshRevision: entitlementRefreshRevision,
            onRequestPro: { openPaywall(.explicitProAction(.multipleCandidates)) },
            onProjectReady: { project in
                selectedProject = project
                coordinator.presentRun(for: project.id, origin: .create)
            }
        )
    }

    private var roomsView: some View {
        RoomsView(experience: services.rooms, onContinueLocally: { coordinator.select(.create) })
    }

    private var profileView: some View {
        ProfileView(
            profileService: services.profileService,
            onRequestPro: { openPaywall(.explicitProAction(.afterpace)) },
            onResetLocalData: { Task { await resetLocalData() } },
            onReplayOnboarding: { Task { await resetLocalData() } },
            debugEntitlementControls: profileDebugEntitlementControls
        )
    }

    private var profileDebugEntitlementControls: ProfileDebugEntitlementControls? {
#if DEBUG
        ProfileDebugEntitlementControls(
            isEnabled: { await services.isDebugProModeEnabled() },
            setEnabled: { enabled in
                await services.setDebugProModeEnabled(enabled)
                entitlementRefreshRevision &+= 1
            }
        )
#else
        nil
#endif
    }

    private func loadLaunchState() async {
        do {
            let profile = try await services.profileService.load()
            launchState = profile?.onboardingCompleted == true ? .ready : .onboarding
        } catch {
            launchState = .onboarding
        }
    }

    private func openPaywall(_ context: PaywallContext) {
        paywallContext = context
        coordinator.present(.paywall)
        showPaywall = true
    }

    private func saveRunOutcome(_ outcome: RunOutcome) {
        Task {
            if let entry = await services.results.append(
                projectID: outcome.routeProjectID,
                distanceMeters: outcome.distanceMeters,
                durationSeconds: outcome.durationSeconds,
                isManual: outcome.isManual,
                normalizedArtwork: selectedProject?.id == outcome.routeProjectID
                    ? selectedProject?.shapeSpec.normalizedPath
                    : nil,
                completionBand: outcome.completionBand
            ) {
                coordinator.showLocalResult(entry.id)
            }
        }
    }

    private func resetLocalData() async {
        await services.resetLocalData()
        selectedProject = nil
        coordinator.dismissRun()
        MainTab.allCases.forEach { coordinator.tabs.popToRoot($0) }
        coordinator.select(.create)
        launchState = .onboarding
    }

    private func acceptPendingCloudShares() async {
        for metadata in AcceptedCloudShareInbox.shared.drain() {
            guard await services.acceptCloudShare(metadata) else { continue }
            coordinator.tabBadges.rooms += 1
            coordinator.open(.tab(.rooms))
        }
    }
}

private struct MissingRunProjectView: View {
    let dismiss: () -> Void

    var body: some View {
        VStack(spacing: SRTokens.spacing(.four)) {
            SRIcon(.warning, size: .iconLarge, accessibility: .decorative)
            Text("The selected local route is no longer available.")
            SRButton(title: "Return to Create", icon: .retry, action: dismiss)
        }
        .padding(SRTokens.spacing(.five))
    }
}

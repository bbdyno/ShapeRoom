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
                RootTabs(
                    coordinator: coordinator,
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
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(context: paywallContext, provider: services.purchaseProvider, onDismiss: { showPaywall = false })
        }
    }

    private var createView: some View {
        CreateHomeView(
            projects: services.routeProjects,
            quota: services.quotaLedger,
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
            onReplayOnboarding: { Task { await resetLocalData() } }
        )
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
                isManual: outcome.isManual
            ) {
                coordinator.showLocalResult(entry.id)
            }
        }
    }

    private func resetLocalData() async {
        await services.resetLocalData()
        selectedProject = nil
        coordinator.dismissRun()
        coordinator.select(.create)
        launchState = .onboarding
    }
}

private struct RootTabs<Create: View, Rooms: View, Results: View, Me: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let coordinator: AppCoordinator
    let create: Create
    let rooms: Rooms
    let results: Results
    let me: Me

    var body: some View {
        ZStack(alignment: .bottom) {
            SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea()
            RootTabContent(tab: coordinator.navigation.selectedTab, create: create, rooms: rooms, results: results, me: me)
                .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 88) }
            SRTabDock(selected: rootDestination(for: coordinator.navigation.selectedTab), onSelect: select)
                .padding(.bottom, SRTokens.spacing(.one))
        }
    }

    private func select(_ destination: SRRootDestination) {
        switch destination {
        case .create: coordinator.select(.create)
        case .rooms: coordinator.select(.rooms)
        case .results: coordinator.select(.results)
        case .me: coordinator.select(.me)
        }
    }

    private func rootDestination(for tab: AppTab) -> SRRootDestination {
        switch tab {
        case .create: .create
        case .rooms: .rooms
        case .results: .results
        case .me: .me
        }
    }
}

private struct RootTabContent<Create: View, Rooms: View, Results: View, Me: View>: View {
    let tab: AppTab
    let create: Create
    let rooms: Rooms
    let results: Results
    let me: Me

    var body: some View {
        ZStack {
            switch tab {
            case .create: create
            case .rooms: rooms
            case .results: results
            case .me: me
            }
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

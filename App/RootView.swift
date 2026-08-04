import SwiftUI
import AppCore
import DesignSystem
import FeatureAccount
import FeatureCreate
import FeatureRun
import FeatureRooms
import FeatureResult
import FeatureProfile
import FeaturePaywall
import Domain
import CloudData
import MemberData
import RoomData

@MainActor
struct RootView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var coordinator = AppCoordinator()
    @State private var accountModel: AccountViewModel
    @State private var demoStage: DemoStage?
    @State private var showPaywall = false
    @State private var selectedProject: RouteProject?
    @State private var receivedCapsule: RouteCapsule?
    @State private var roomsRefreshID = UUID()
    private let services: AppServices

    init(services: AppServices? = nil) {
        let resolvedServices = services ?? .live()
        self.services = resolvedServices
        _accountModel = State(initialValue: resolvedServices.accountModel)
    }

    private enum DemoStage: Identifiable { case run, result; var id: Int { self == .run ? 1 : 2 } }

    var body: some View {
        AccountGateView(
            viewModel: accountModel,
            demoEnabled: ProcessInfo.processInfo.arguments.contains("-SRDemoAccount")
        ) { _ in
            tabs
        }
        .fullScreenCover(item: $demoStage) { stage in
            switch stage {
            case .run: DemoRunView(plannedCandidate: selectedProject?.routeCandidate, roomRepository: services.roomRepository, usesDemoAdapters: selectedProject?.isOfflineDemo == true, publicationHandler: publishApprovedResult, memberSession: services.memberSession) { demoStage = .result }
            case .result: DemoResultView { demoStage = nil; coordinator.select(.create) }
            }
        }
        .fullScreenCover(isPresented: $showPaywall) { PaywallView(demoMode: ProcessInfo.processInfo.arguments.contains("-SRDemoAccount")) { showPaywall = false; coordinator.dismissModal() } }
        .onChange(of: accountModel.state) { previous, current in
            guard case .signedIn = previous else { return }
            switch current {
            case .signedOut:
                Task { await services.handleSessionEnd(.logout); roomsRefreshID = UUID() }
            case .deletionRequested:
                Task { await services.handleSessionEnd(.accountDeleted); roomsRefreshID = UUID() }
            default:
                break
            }
        }
    }

    private var tabs: some View {
        ZStack(alignment: .bottom) {
            SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea()
            tabContent
                .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
            SRTabDock(
                items: [
                    .init(id: AppTab.create.rawValue, title: SRStrings.text("tab.create"), systemImage: "scribble.variable"),
                    .init(id: AppTab.run.rawValue, title: SRStrings.text("tab.run"), systemImage: "figure.run"),
                    .init(id: AppTab.rooms.rawValue, title: SRStrings.text("tab.rooms"), systemImage: "person.3.fill"),
                    .init(id: AppTab.profile.rawValue, title: SRStrings.text("tab.profile"), systemImage: "person.crop.circle")
                ],
                selectedID: coordinator.navigation.selectedTab.rawValue,
                onSelect: { rawValue in
                    guard let tab = AppTab(rawValue: rawValue) else { return }
                    coordinator.select(tab)
                }
            )
            .padding(.bottom, 4)
        }
        .onReceive(NotificationCenter.default.publisher(for: .shapeRoomRemoteRoomChange)) { _ in
            Task { await services.refreshRooms(); roomsRefreshID = UUID() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .shapeRoomDeepLink)) { notification in
            if let context = notification.object as? AcceptedRoomShareContext {
                Task { await services.rememberAcceptedShare(context); roomsRefreshID = UUID(); coordinator.select(.rooms) }
            } else if let deepLink = notification.object as? String, deepLink.hasPrefix("room:") {
                coordinator.select(.rooms)
            }
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch coordinator.navigation.selectedTab {
        case .create:
            CreateHomeView(receivedCapsule: receivedCapsule, onDemoReady: { coordinator.launchDemo(); demoStage = .run }, onRequestPro: openPaywall, onProjectReady: { selectedProject = $0; receivedCapsule = nil })
                .id(receivedCapsule?.routeID.rawValue)
        case .run:
            RunHomeView(plannedCandidate: selectedProject?.routeCandidate, usesDemoAdapters: selectedProject?.isOfflineDemo == true, roomRepository: services.roomRepository, publicationHandler: publishApprovedResult, memberSession: services.memberSession)
                .id(runSessionIdentity)
        case .rooms:
            RoomsView(provider: services.roomExperience, onFollowRoute: { capsule in receivedCapsule = capsule; coordinator.select(.create) })
                .id(roomsRefreshID)
        case .profile:
            ProfileView(onExplicitProAction: openPaywall, accountViewModel: accountModel)
        }
    }

    private func openPaywall() { coordinator.present(.paywall); showPaywall = true }
    private var publishApprovedResult: ApprovedPublicationHandler { { approved in try await services.publish(approved) } }
    private var runSessionIdentity: String {
        guard let selectedProject else { return "no-planned-route" }
        return "\(selectedProject.id.uuidString)|demo:\(selectedProject.isOfflineDemo == true)"
    }
}

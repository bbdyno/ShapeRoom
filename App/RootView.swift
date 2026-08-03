import SwiftUI
import AppCore
import FeatureOnboarding
import FeatureCreate
import FeatureRun
import FeatureRooms
import FeatureResult
import FeatureProfile
import FeaturePaywall

struct RootView: View {
    @AppStorage("shaperoom.onboarding.complete") private var onboardingComplete = false
    @State private var selectedTab: AppTab = .create
    @State private var demoStage: DemoStage?
    @State private var showPaywall = false
    private enum DemoStage: Identifiable { case run, result; var id: Int { self == .run ? 1 : 2 } }
    var body: some View {
        Group { if onboardingComplete { tabs } else { OnboardingView { onboardingComplete = true } } }
            .fullScreenCover(item: $demoStage) { stage in
                switch stage { case .run: DemoRunView { demoStage = .result }; case .result: DemoResultView { demoStage = nil; selectedTab = .create } }
            }
            .sheet(isPresented: $showPaywall) { PaywallView { showPaywall = false } }
    }
    private var tabs: some View { TabView(selection: $selectedTab) {
        CreateHomeView { demoStage = .run }.tabItem { Label(SRStrings.text("create"), systemImage: "pencil.and.outline") }.tag(AppTab.create)
        RunHomeView().tabItem { Label(SRStrings.text("run"), systemImage: "figure.run") }.tag(AppTab.run)
        RoomsView().tabItem { Label(SRStrings.text("rooms"), systemImage: "person.3") }.tag(AppTab.rooms)
        ProfileView { showPaywall = true }.tabItem { Label(SRStrings.text("profile"), systemImage: "person") }.tag(AppTab.profile)
    } }
}

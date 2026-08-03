import SwiftUI
import AppCore
import RouteCore

public enum FeatureCreateBoundary { public static let isBootstrap = true }

public struct CreateHomeView: View {
    private let onDemoReady: () -> Void; @State private var phase = 0
    public init(onDemoReady: @escaping () -> Void) { self.onDemoReady = onDemoReady }
    public var body: some View { NavigationStack { VStack(alignment: .leading, spacing: 18) { Text(SRStrings.text("create")).font(.largeTitle.bold()).accessibilityIdentifier("tab.create"); Text(SRStrings.text("demoHeartFixture")); if phase == 0 { Button(SRStrings.text("useHeart")) { phase = 1 }.accessibilityIdentifier("demo.choose") } else if phase == 1 { Text(SRStrings.text("candidateReady")).font(.title2); Button(SRStrings.text("viewDetail")) { phase = 2 }.accessibilityIdentifier("demo.candidate") } else { Text(SRStrings.text("routeDetail")).font(.title2); Text(SRStrings.text("privacy")); Button(SRStrings.text("startDemo")) { onDemoReady() }.accessibilityIdentifier("demo.start") }; Spacer() }.padding().navigationTitle(SRStrings.text("create")) } }
}

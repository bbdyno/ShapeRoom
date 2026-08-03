import SwiftUI
import AppCore

public enum FeatureProfileBoundary { public static let isBootstrap = true }
public struct ProfileView: View { private let onExplicitProAction: () -> Void; @State private var message = SRStrings.text("historyEmpty"); public init(onExplicitProAction: @escaping () -> Void) { self.onExplicitProAction = onExplicitProAction } ; public var body: some View { NavigationStack { List { Section(SRStrings.text("history")) { Text(message) }; Section(SRStrings.text("planQuota")) { Text(SRStrings.text("freeQuota")); Button(SRStrings.text("viewPro")) { onExplicitProAction() } }; Section(SRStrings.text("privacy")) { Text(SRStrings.text("privacy")); Button(SRStrings.text("deleteLocal")) { message = SRStrings.text("deleteRequested") } }; Section(SRStrings.text("afterpace")) { Text(SRStrings.text("afterpaceUnavailable")) } }.navigationTitle(SRStrings.text("profile")).accessibilityIdentifier("tab.me") } } }

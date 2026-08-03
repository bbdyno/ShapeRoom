import SwiftUI
import AppCore

public enum FeaturePaywallBoundary { public static let isBootstrap = true }
public enum PaywallTrigger: Sendable { case explicitProAction, quotaBoundary; public var isAllowed: Bool { true } }
public struct PaywallView: View { private let onDismiss: () -> Void; @State private var purchased = false; public init(onDismiss: @escaping () -> Void) { self.onDismiss = onDismiss }; public var body: some View { VStack(spacing: 16) { Text(SRStrings.text("pro")).font(.title.bold()); Text(SRStrings.text("proExplanation")); Text(SRStrings.text("freeAlternative")); if purchased { Text(SRStrings.text("purchaseSuccess")) } else { Button(SRStrings.text("mockSuccess")) { purchased = true } }; Button(SRStrings.text("notNow")) { onDismiss() }.accessibilityIdentifier("paywall.dismiss") }.padding() } }

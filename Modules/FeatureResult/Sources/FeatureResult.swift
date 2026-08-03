import SwiftUI
import AppCore

public enum FeatureResultBoundary { public static let isBootstrap = true }

public struct DemoResultView: View { private let onDone: () -> Void; public init(onDone: @escaping () -> Void) { self.onDone = onDone }; public var body: some View { VStack(spacing: 18) { Text(SRStrings.text("demo")).accessibilityIdentifier("result.demo"); Text(SRStrings.text("result")).font(.largeTitle.bold()).accessibilityIdentifier("result.title"); Text(SRStrings.text("demoResult")); Text(SRStrings.text("normalizedOnly")).accessibilityIdentifier("privacy.preview"); Button(SRStrings.text("done")) { onDone() } }.padding() } }

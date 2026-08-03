import SwiftUI
import AppCore

public enum FeatureOnboardingBoundary { public static let isBootstrap = true }
public enum OnboardingStep: Int, CaseIterable, Sendable { case welcome, sampleShape, demoPreview, demoRun, demoSuccess, privacySummary }
public struct OnboardingView: View {
    private let onComplete: () -> Void; @State private var step: OnboardingStep = .welcome
    public init(onComplete: @escaping () -> Void) { self.onComplete = onComplete }
    public var body: some View { VStack(spacing: 20) {
        Text(step == .demoRun || step == .demoSuccess ? SRStrings.text("demo") : "").font(.caption.bold()).accessibilityIdentifier("onboarding.demo.badge")
        Text(title).font(.largeTitle.bold()).multilineTextAlignment(.center)
        Text(detail).multilineTextAlignment(.center)
        Button(actionLabel) { advance() }.accessibilityIdentifier(step == .demoRun ? "demo.finish" : "onboarding.next")
    }.padding() }
    private var title: String { switch step { case .welcome: SRStrings.text("welcome"); case .sampleShape: SRStrings.text("sample"); case .demoPreview: SRStrings.text("preview"); case .demoRun: SRStrings.text("run"); case .demoSuccess: SRStrings.text("success"); case .privacySummary: SRStrings.text("privacyFirst") } }
    private var detail: String { switch step { case .demoPreview: SRStrings.text("offlineFixture"); case .demoRun: SRStrings.text("nothingRecorded"); case .privacySummary: SRStrings.text("privacy"); default: SRStrings.text("offlineFixture") } }
    private var actionLabel: String { step == .demoRun ? SRStrings.text("finishDemo") : step == .privacySummary ? SRStrings.text("continue") : step == .demoPreview ? SRStrings.text("startDemo") : SRStrings.text("next") }
    private func advance() { if step == .privacySummary { onComplete() } else { step = OnboardingStep(rawValue: step.rawValue + 1)! } }
}

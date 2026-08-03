import XCTest
@testable import FeatureOnboarding

final class FeatureOnboardingTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(FeatureOnboardingBoundary.isBootstrap)
    }

    func testMandatoryOfflineOnboardingOrder() {
        XCTAssertEqual(OnboardingStep.allCases, [.welcome, .sampleShape, .demoPreview, .demoRun, .demoSuccess, .privacySummary])
    }
}

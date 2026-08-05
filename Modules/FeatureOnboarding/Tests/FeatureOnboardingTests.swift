import XCTest
@testable import FeatureOnboarding

final class FeatureOnboardingTests: XCTestCase {
    func testOnboardingContainsOnlyLocalSteps() {
        XCTAssertEqual(OnboardingStep.allCases.count, 3)
        XCTAssertEqual(OnboardingStep.welcome.rawValue, 0)
    }
}

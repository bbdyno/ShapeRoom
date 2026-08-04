import XCTest
@testable import FeatureResult
import AppCore

final class FeatureResultTests: XCTestCase {
    func testDemoResultIsNormalizedAndNotLive() { let result = ResultDisplayModel(distanceMeters: 1_020, durationSeconds: 720, normalizedOnly: true, isDemo: true); XCTAssertTrue(result.normalizedOnly); XCTAssertTrue(result.isDemo) }
}

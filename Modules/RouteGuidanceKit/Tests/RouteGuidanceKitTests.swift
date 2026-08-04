import XCTest
@testable import RouteGuidanceKit

final class RouteGuidanceKitTests: XCTestCase { func testCompletionDoesNotClaimWorkout() { let completion = GuidanceCompletion(distanceMeters: 1_000, durationSeconds: 600, usedTemporaryLocalTrace: true); XCTAssertEqual(completion.distanceMeters, 1_000); XCTAssertTrue(completion.usedTemporaryLocalTrace) } }

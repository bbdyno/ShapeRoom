import XCTest
@testable import RouteGuidanceKit
import Domain

final class RouteGuidanceKitTests: XCTestCase {
    func testCompletionDoesNotClaimWorkout() {
        let completion = GuidanceCompletion(distanceMeters: 1_000, durationSeconds: 600, usedTemporaryLocalTrace: true)
        XCTAssertEqual(completion.distanceMeters, 1_000)
        XCTAssertTrue(completion.usedTemporaryLocalTrace)
    }

    @MainActor
    func testDemoGuideTraceIsExplicitlyLocalAndDeletable() async throws {
        let path = try LocalRoutePath(points: [try GeographicPoint(latitude: 37.5665, longitude: 126.9780), try GeographicPoint(latitude: 37.5667, longitude: 126.9783)])
        let guide = DemoRouteGuidance(plannedRoute: path)
        let start = await guide.beginGuideOnly()
        XCTAssertEqual(start, .guiding)
        let trace = await guide.temporaryTrace()
        XCTAssertEqual(trace?.localPath, path)
        await guide.discardTemporaryTrace()
        let discarded = await guide.temporaryLocalPath()
        XCTAssertNil(discarded)
    }
}

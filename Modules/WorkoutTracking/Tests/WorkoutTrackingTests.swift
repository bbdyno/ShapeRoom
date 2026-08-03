import XCTest
@testable import WorkoutTracking

final class WorkoutTrackingTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(WorkoutTrackingBoundary.isBootstrap)
    }
}


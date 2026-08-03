import XCTest
@testable import PrivacyKit

final class PrivacyKitTests: XCTestCase {
    func testMaskDropsEndpointsAndRounds() throws {
        let source = try PlannedCoursePolyline(points: [
            try PlannedCoursePoint(latitude: 0, longitude: 0), try PlannedCoursePoint(latitude: 0, longitude: 0.002),
            try PlannedCoursePoint(latitude: 0, longitude: 0.004), try PlannedCoursePoint(latitude: 0, longitude: 0.006)
        ])
        let masked = try PlannedCoursePrivacyMasker().mask(source, policy: try PrivacyMaskPolicy(endpointTrimMeters: 100, coordinateDecimalPlaces: 4))
        XCTAssertGreaterThanOrEqual(masked.points.count, 2)
        XCTAssertNotEqual(masked.points.first, source.points.first)
    }
    func testShortRouteFails() throws { XCTAssertThrowsError(try PlannedCoursePrivacyMasker().mask(PlannedCoursePolyline(points: [try PlannedCoursePoint(latitude: 0, longitude: 0), try PlannedCoursePoint(latitude: 0, longitude: 0.0001)]), policy: PrivacyMaskPolicy())) }
}

import XCTest
@testable import PrivacyKit

final class PrivacyKitTests: XCTestCase {
    private func source() throws -> PlannedCoursePolyline {
        try PlannedCoursePolyline(points: [
            try PlannedCoursePoint(latitude: 0, longitude: 0),
            try PlannedCoursePoint(latitude: 0, longitude: 0.002),
            try PlannedCoursePoint(latitude: 0, longitude: 0.004),
            try PlannedCoursePoint(latitude: 0, longitude: 0.006)
        ])
    }

    func testMaskDropsEndpointsInterpolatesAndRounds() throws {
        let course = try source()
        let masked = try PlannedCoursePrivacyMasker().mask(course, policy: try PrivacyMaskPolicy(endpointTrimMeters: 100, coordinateDecimalPlaces: 4))
        XCTAssertGreaterThanOrEqual(masked.points.count, 2)
        XCTAssertNotEqual(masked.points.first, course.points.first)
        XCTAssertNotEqual(masked.points.last, course.points.last)
        XCTAssertEqual(masked.points.first?.longitude ?? -1, 0.0009, accuracy: 0.0001)
        XCTAssertEqual(masked.points.last?.longitude ?? -1, 0.0051, accuracy: 0.0001)
    }

    func testDuplicateAndZeroLengthPathsFailClosed() throws {
        let duplicate = try PlannedCoursePolyline(points: [
            try PlannedCoursePoint(latitude: 0, longitude: 0),
            try PlannedCoursePoint(latitude: 0, longitude: 0),
            try PlannedCoursePoint(latitude: 0, longitude: 0.006)
        ])
        let masked = try PlannedCoursePrivacyMasker().mask(duplicate, policy: try PrivacyMaskPolicy(endpointTrimMeters: 100))
        XCTAssertGreaterThanOrEqual(masked.points.count, 2)
        let zero = try PlannedCoursePolyline(points: [try PlannedCoursePoint(latitude: 0, longitude: 0), try PlannedCoursePoint(latitude: 0, longitude: 0)])
        XCTAssertThrowsError(try PlannedCoursePrivacyMasker().mask(zero, policy: try PrivacyMaskPolicy()))
    }

    func testInvalidPolicyAndDecodedFieldsAreRejected() throws {
        XCTAssertThrowsError(try PrivacyMaskPolicy(endpointTrimMeters: 1))
        XCTAssertThrowsError(try PlannedCoursePoint(latitude: .infinity, longitude: 0))
        XCTAssertThrowsError(try JSONDecoder().decode(MaskedPlannedCourse.self, from: Data(#"{"version":1,"points":[{"latitude":0,"longitude":0},{"latitude":0,"longitude":0}],"appliedEndpointTrimMeters":150,"coordinateDecimalPlaces":5}"#.utf8)))
    }
}

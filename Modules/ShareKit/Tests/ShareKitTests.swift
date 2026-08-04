import XCTest
@testable import ShareKit
import Domain
import PrivacyKit

final class ShareKitTests: XCTestCase {
    private func path() throws -> NormalizedPath {
        try NormalizedPath(strokes: [NormalizedStroke(id: UUID(uuidString: "00000000-0000-5000-8000-000000000001")!, points: [try NormalizedPoint(x: 0.1, y: 0.1), try NormalizedPoint(x: 0.2, y: 0.2)])])
    }

    private func capsule(version: Int = 2) throws -> RouteCapsule {
        try RouteCapsule(version: version, shapeID: ShapeID(rawValue: UUID(uuidString: "00000000-0000-5000-8000-000000000002")!), routeID: RouteID(rawValue: UUID(uuidString: "00000000-0000-5000-8000-000000000003")!), normalizedPath: path(), estimatedDistanceMeters: 100)
    }

    func testNormalizedEnvelopeHasNoGeography() throws {
        let route = try SharedPlannedRoute(mode: .normalizedOnly, capsule: capsule())
        let data = try JSONSharedPlannedRouteCodec().encode(route)
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertFalse(text.contains("latitude"))
        XCTAssertFalse(text.contains("longitude"))
        XCTAssertFalse(text.contains("localPath"))
        XCTAssertEqual(try JSONSharedPlannedRouteCodec().decode(data).mode, .normalizedOnly)
        XCTAssertEqual(try JSONSharedPlannedRouteCodec().decode(data).capabilities, [.remix])
    }

    func testV1OnlyImportsNormalizedAndV2FollowRequiresMaskedCourse() throws {
        let legacy = try SharedPlannedRoute(version: 1, mode: .normalizedOnly, capsule: capsule(version: 1))
        XCTAssertEqual(try JSONSharedPlannedRouteCodec().decode(JSONSharedPlannedRouteCodec().encode(legacy)).version, 1)
        XCTAssertThrowsError(try SharedPlannedRoute(mode: .sameCourseFollow, capsule: try capsule()))

        let source = try PlannedCoursePolyline(points: [
            try PlannedCoursePoint(latitude: 0, longitude: 0),
            try PlannedCoursePoint(latitude: 0, longitude: 0.003),
            try PlannedCoursePoint(latitude: 0, longitude: 0.006)
        ])
        let masked = try PlannedCoursePrivacyMasker().mask(source, policy: PrivacyMaskPolicy(endpointTrimMeters: 100, coordinateDecimalPlaces: 5))
        let follow = try SharedPlannedRoute(mode: .sameCourseFollow, capsule: capsule(), plannedCourse: masked)
        XCTAssertEqual(follow.capabilities, [.remix, .sameCourseFollow])
        XCTAssertNotNil(follow.integrity)
    }

    func testCorruptEnvelopeAndInvalidCapabilityAreRejected() throws {
        let route = try SharedPlannedRoute(mode: .normalizedOnly, capsule: capsule())
        let data = try JSONSharedPlannedRouteCodec().encode(route)
        let corrupt = Data(try XCTUnwrap(String(data: data, encoding: .utf8)).replacingOccurrences(of: "normalizedOnly", with: "sameCourseFollow").utf8)
        XCTAssertThrowsError(try JSONSharedPlannedRouteCodec().decode(corrupt))
        XCTAssertThrowsError(try SharedPlannedRoute(mode: .normalizedOnly, capsule: try capsule(), capabilities: [.sameCourseFollow]))
    }
}

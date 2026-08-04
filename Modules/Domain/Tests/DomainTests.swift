import XCTest
@testable import Domain

final class DomainTests: XCTestCase {
    private func path() throws -> NormalizedPath {
        try NormalizedPath(strokes: [NormalizedStroke(id: UUID(uuidString: "00000000-0000-5000-8000-000000000001")!, points: [
            try NormalizedPoint(x: 0.1, y: 0.2), try NormalizedPoint(x: 0.8, y: 0.9)
        ])])
    }

    private func candidate() throws -> RouteCandidate {
        let normalized = try path()
        let local = try LocalRoutePath(points: [try GeographicPoint(latitude: 37.5, longitude: 127.0), try GeographicPoint(latitude: 37.6, longitude: 127.1)])
        return try RouteCandidate(id: RouteID(rawValue: UUID(uuidString: "00000000-0000-5000-8000-000000000002")!), normalizedPath: normalized, localPath: local, estimatedDistanceMeters: 100, expectedDurationSeconds: 60, score: 0)
    }

    func testValidatedValuesAndCapsuleExcludesLocalPath() throws {
        let shape = try ShapeSpec(id: ShapeID(), template: .heart, origin: .template, normalizedPath: path())
        let request = try RouteGenerationRequest(shapeSpec: shape, mode: .standard, candidateLimit: 1)
        XCTAssertEqual(request.candidateLimit, 1)
        _ = try candidate()
        let capsule = try RouteCapsule(shapeID: shape.id, routeID: RouteID(), normalizedPath: path(), estimatedDistanceMeters: 100)
        let data = try JSONRouteCapsuleCodec().encode(capsule)
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertFalse(text.contains("latitude"))
        XCTAssertFalse(text.contains("longitude"))
        XCTAssertFalse(text.contains("localPath"))
        XCTAssertEqual(try JSONRouteCapsuleCodec().decode(data), capsule)
    }

    func testLegacyV1ImportAndV2IntegrityValidation() throws {
        let legacy = try RouteCapsule(version: 1, shapeID: ShapeID(), routeID: RouteID(), normalizedPath: path(), estimatedDistanceMeters: 120)
        let legacyData = try JSONRouteCapsuleCodec().encode(legacy)
        XCTAssertEqual(try JSONRouteCapsuleCodec().decode(legacyData).version, 1)

        let current = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: path(), estimatedDistanceMeters: 120)
        let currentData = try JSONRouteCapsuleCodec().encode(current)
        let tampered = Data(try XCTUnwrap(String(data: currentData, encoding: .utf8)).replacingOccurrences(of: "120", with: "121").utf8)
        XCTAssertThrowsError(try JSONRouteCapsuleCodec().decode(tampered))
        XCTAssertThrowsError(try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: try path(), estimatedDistanceMeters: 120, capabilities: [.remix, .sameCourseFollow]))
    }

    func testRouteProjectHasStableOpaqueQuotaIdentity() throws {
        let shape = try ShapeSpec(id: ShapeID(), template: .heart, origin: .template, normalizedPath: path())
        let selected = try candidate()
        let project = try RouteProject(shapeSpec: shape, selectedCandidate: selected)
        XCTAssertEqual(project.id.rawValue, selected.id.rawValue)
        let persisted = PersistedRouteProject(projectID: project.id, quotaConsumptionID: RouteQuotaConsumptionID(rawValue: project.id.rawValue))
        XCTAssertEqual(persisted.projectID.rawValue, persisted.quotaConsumptionID.rawValue)
        let scope = RouteProjectProfileScope()
        XCTAssertNotEqual(scope.rawValue.uuidString, "")
    }

    func testInvariantFailuresAndValidatedDecoding() throws {
        XCTAssertThrowsError(try NormalizedPoint(x: .nan, y: 0))
        XCTAssertThrowsError(try NormalizedPoint(x: 1.1, y: 0))
        XCTAssertThrowsError(try NormalizedPath(strokes: []))
        XCTAssertThrowsError(try LocalRoutePath(points: []))
        let shape = try ShapeSpec(id: ShapeID(), template: nil, origin: .sketch, normalizedPath: path())
        XCTAssertThrowsError(try RouteGenerationRequest(shapeSpec: shape, mode: .standard, candidateLimit: 0))
        XCTAssertThrowsError(try RouteCapsule(shapeID: shape.id, routeID: RouteID(), normalizedPath: path(), estimatedDistanceMeters: 0))
        XCTAssertThrowsError(try JSONDecoder().decode(NormalizedPoint.self, from: Data(#"{"x":2,"y":0}"#.utf8)))
        XCTAssertThrowsError(try JSONDecoder().decode(RouteCandidate.self, from: Data(#"{"id":"00000000-0000-5000-8000-000000000002","normalizedPath":{"strokes":[]},"localPath":{"points":[]},"estimatedDistanceMeters":1,"score":1}"#.utf8)))
    }
}

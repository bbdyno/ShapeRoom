import XCTest
@testable import Domain

final class DomainTests: XCTestCase {
    private func path() throws -> NormalizedPath {
        try NormalizedPath(strokes: [NormalizedStroke(points: [
            try NormalizedPoint(x: 0.1, y: 0.2), try NormalizedPoint(x: 0.8, y: 0.9)
        ])])
    }

    func testValidatedValuesAndCapsuleExcludesLocalPath() throws {
        let shape = try ShapeSpec(id: ShapeID(), template: .heart, origin: .template, normalizedPath: path())
        let request = try RouteGenerationRequest(shapeSpec: shape, mode: .standard, candidateLimit: 1)
        XCTAssertEqual(request.candidateLimit, 1)
        let local = try LocalRoutePath(points: [try GeographicPoint(latitude: 37.5, longitude: 127.0), try GeographicPoint(latitude: 37.6, longitude: 127.1)])
        _ = try RouteCandidate(id: RouteID(), normalizedPath: path(), localPath: local, estimatedDistanceMeters: 100, score: 0.5)
        let capsule = try RouteCapsule(shapeID: shape.id, routeID: RouteID(), normalizedPath: path(), estimatedDistanceMeters: 100)
        let data = try JSONRouteCapsuleCodec().encode(capsule)
        XCTAssertNil(String(data: data, encoding: .utf8)?.range(of: "latitude"))
    }

    func testInvariantFailuresAndValidatedDecoding() throws {
        XCTAssertThrowsError(try NormalizedPoint(x: .nan, y: 0))
        XCTAssertThrowsError(try NormalizedPoint(x: 1.1, y: 0))
        XCTAssertThrowsError(try NormalizedPath(strokes: []))
        XCTAssertThrowsError(try LocalRoutePath(points: []))
        let shape = try ShapeSpec(id: ShapeID(), template: nil, origin: .sketch, normalizedPath: path())
        XCTAssertThrowsError(try RouteGenerationRequest(shapeSpec: shape, mode: .standard, candidateLimit: 0))
        XCTAssertThrowsError(try RouteCapsule(shapeID: shape.id, routeID: RouteID(), normalizedPath: path(), estimatedDistanceMeters: 0))
        let invalid = Data(#"{"x":2,"y":0}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(NormalizedPoint.self, from: invalid))
    }
}


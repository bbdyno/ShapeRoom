import XCTest
@testable import CompletionMatchingKit
import Domain
import RouteCore

final class CompletionMatchingKitTests: XCTestCase {
    func testExactPathIsMatchedAndEmptyCandidatesYieldNoResult() throws {
        let candidate = try makeCandidate()
        let matcher = try DefaultPlannedRouteMatcher(onRouteToleranceMeters: 5, endpointToleranceMeters: 5)
        XCTAssertNil(try matcher.match(actualPath: candidate.localPath, against: []))
        let result = try XCTUnwrap(matcher.match(actualPath: candidate.localPath, against: [candidate]))
        XCTAssertEqual(result.confidence.band, .matched)
        XCTAssertEqual(result.explanation.spatialCoverage, 1)
    }

    func testReverseAndOffRouteEvidenceAreReported() throws {
        let candidate = try makeCandidate()
        let matcher = try DefaultPlannedRouteMatcher(onRouteToleranceMeters: 5, endpointToleranceMeters: 5)
        let reverse = try LocalRoutePath(points: candidate.localPath.points.reversed())
        let reverseResult = try XCTUnwrap(matcher.match(actualPath: reverse, against: [candidate]))
        XCTAssertGreaterThan(reverseResult.explanation.reverseTransitionCount, 0)
        let distant = try LocalRoutePath(points: [try GeographicPoint(latitude: 37, longitude: 127), try GeographicPoint(latitude: 37.001, longitude: 127.001)])
        let distantResult = try XCTUnwrap(matcher.match(actualPath: distant, against: [candidate]))
        XCTAssertEqual(distantResult.confidence.band, .notMatched)
        XCTAssertGreaterThan(distantResult.explanation.offRouteSegmentCount, 0)
    }

    func testInvalidToleranceFailsClosed() {
        XCTAssertThrowsError(try DefaultPlannedRouteMatcher(onRouteToleranceMeters: 0))
        XCTAssertThrowsError(try JSONDecoder().decode(RouteMatchExplanation.self, from: Data(#"{"spatialCoverage":2,"startProximityMeters":0,"endProximityMeters":0,"offRouteSegmentCount":0,"reverseTransitionCount":0,"skippedPlannedPointCount":0,"shapeSimilarity":0}"#.utf8)))
    }

    private func makeCandidate() throws -> RouteCandidate {
        let normalized = try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 0.5, y: 0.5), try NormalizedPoint(x: 1, y: 1)])])
        let local = try LocalRoutePath(points: [try GeographicPoint(latitude: 37.0, longitude: 127.0), try GeographicPoint(latitude: 37.0001, longitude: 127.0001), try GeographicPoint(latitude: 37.0002, longitude: 127.0002)])
        return try RouteCandidate(id: RouteID(), normalizedPath: normalized, localPath: local, estimatedDistanceMeters: 30, score: 1)
    }
}

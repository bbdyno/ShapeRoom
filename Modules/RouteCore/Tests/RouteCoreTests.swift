import XCTest
@testable import RouteCore
import Domain
import ShapeIntelligence

final class RouteCoreTests: XCTestCase {
    func testDeterministicDemoFixtureHasDistanceFidelity() async throws {
        let one = try await DemoRouteFixture.heart()
        let two = try await DemoRouteFixture.heart()
        XCTAssertEqual(one.candidate, two.candidate)
        XCTAssertEqual(one.candidate.estimatedDistanceMeters, 1_000, accuracy: 0.01)
        guard case .feasible(let score) = try DefaultRouteCandidateValidator().validate(candidate: one.candidate, request: one.request, context: one.planningContext) else {
            return XCTFail("expected deterministic demo candidate")
        }
        XCTAssertGreaterThan(score.distanceFit, 0.99)
    }

    func testExactCapabilityBoundaries() {
        let resolver = DefaultRouteCapabilityResolver()
        XCTAssertTrue(resolver.resolve(RouteCapabilityRequest(mode: .standard, requestedCandidateLimit: 1, entitlement: .free)).isAvailable)
        XCTAssertFalse(resolver.resolve(RouteCapabilityRequest(mode: .enhanced, requestedCandidateLimit: 1, entitlement: .free)).isAvailable)
        for count in [1, 2, 6] {
            XCTAssertFalse(resolver.resolve(RouteCapabilityRequest(mode: .standard, requestedCandidateLimit: count, entitlement: .pro)).isAvailable)
        }
        for count in 3...5 {
            XCTAssertTrue(resolver.resolve(RouteCapabilityRequest(mode: .enhanced, requestedCandidateLimit: count, entitlement: .pro)).isAvailable)
        }
        XCTAssertTrue(resolver.resolve(RouteCapabilityRequest(mode: .enhanced, requestedCandidateLimit: 1, entitlement: .precisionTrial)).isAvailable)
    }

    func testAnchorProvenanceAndWalkingSeedsAreDeterministic() async throws {
        let coordinate = try GeographicPoint(latitude: 37.5665, longitude: 126.9780)
        let anchor = RouteLocationAnchor(source: .droppedPin, coordinate: coordinate, label: "  Seoul  ")
        XCTAssertEqual(anchor.label, "Seoul")
        let resolved = try await FixedRouteLocationAnchorProvider(anchor: anchor).resolveAnchor()
        XCTAssertEqual(resolved, anchor)
        let context = try RoutePlanningContext(anchor: anchor, targetDistanceMeters: 1_000, headingDegrees: 90)
        let fixture = try await DemoRouteFixture.heart()
        let projector = DeterministicWalkingWaypointProjector()
        let first = try projector.waypoints(for: fixture.request, context: context, candidateIndex: 0)
        let second = try projector.waypoints(for: fixture.request, context: context, candidateIndex: 0)
        XCTAssertEqual(first, second)
        XCTAssertGreaterThanOrEqual(first.count, 2)
        XCTAssertNotEqual(first, try projector.waypoints(for: fixture.request, context: context, candidateIndex: 1))
        _ = MapKitRouteProvider(waypointProjector: projector)
    }

    func testValidatorRejectsRoadGeometryOutsideTargetDistance() async throws {
        let fixture = try await DemoRouteFixture.heart()
        let points = [
            try GeographicPoint(latitude: 37.5665, longitude: 126.9780),
            try GeographicPoint(latitude: 37.5670, longitude: 126.9780),
            try GeographicPoint(latitude: 37.5675, longitude: 126.9780)
        ]
        let candidate = try RouteCandidate(
            id: RouteID(),
            normalizedPath: fixture.request.shapeSpec.normalizedPath,
            localPath: LocalRoutePath(points: points),
            estimatedDistanceMeters: 100,
            score: 1
        )
        XCTAssertEqual(
            try DefaultRouteCandidateValidator().validate(candidate: candidate, request: fixture.request, context: fixture.planningContext),
            .unavailable(.invalidCandidate)
        )
    }
}

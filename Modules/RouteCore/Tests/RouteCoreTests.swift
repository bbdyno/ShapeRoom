import XCTest
@testable import RouteCore
import Domain
import ShapeIntelligence

final class RouteCoreTests: XCTestCase {
    func testDeterministicDemoFixture() async throws {
        let one = try await DemoRouteFixture.heart(); let two = try await DemoRouteFixture.heart()
        XCTAssertEqual(one.candidate, two.candidate)
        XCTAssertEqual(one.candidate.estimatedDistanceMeters, 1_000)
    }
    func testExactCapabilityBoundaries() {
        let resolver = DefaultRouteCapabilityResolver()
        XCTAssertTrue(resolver.resolve(RouteCapabilityRequest(mode: .standard, requestedCandidateLimit: 1, entitlement: .free)).isAvailable)
        for count in [1, 2, 6] { XCTAssertFalse(resolver.resolve(RouteCapabilityRequest(mode: .standard, requestedCandidateLimit: count, entitlement: .pro)).isAvailable) }
        for count in 3...5 { XCTAssertTrue(resolver.resolve(RouteCapabilityRequest(mode: .enhanced, requestedCandidateLimit: count, entitlement: .pro)).isAvailable) }
    }
}

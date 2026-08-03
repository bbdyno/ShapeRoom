import XCTest
@testable import ShareKit
import Domain

final class ShareKitTests: XCTestCase {
    func testNormalizedEnvelopeHasNoGeography() throws {
        let point = try NormalizedPoint(x: 0.1, y: 0.1)
        let path = try NormalizedPath(strokes: [NormalizedStroke(id: UUID(uuidString: "00000000-0000-5000-8000-000000000001")!, points: [point, try NormalizedPoint(x: 0.2, y: 0.2)])])
        let capsule = try RouteCapsule(shapeID: ShapeID(rawValue: UUID(uuidString: "00000000-0000-5000-8000-000000000002")!), routeID: RouteID(rawValue: UUID(uuidString: "00000000-0000-5000-8000-000000000003")!), normalizedPath: path, estimatedDistanceMeters: 100)
        let data = try JSONSharedPlannedRouteCodec().encode(try SharedPlannedRoute(mode: .normalizedOnly, capsule: capsule))
        let text = String(data: data, encoding: .utf8)!
        XCTAssertFalse(text.contains("latitude")); XCTAssertFalse(text.contains("longitude"))
        XCTAssertEqual(try JSONSharedPlannedRouteCodec().decode(data).mode, .normalizedOnly)
    }
}

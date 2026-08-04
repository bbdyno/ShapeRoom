import XCTest
@testable import PublishedResultKit
@testable import Domain

final class PublishedResultKitTests: XCTestCase {
    func testPolicyRequiresExplicitApprovalAndSafeImportedMetadata() throws {
        let path = try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])])
        let policy = PublishedResultPolicy()
        XCTAssertThrowsError(try policy.approve(roomID: RoomID(), normalizedArtwork: path, completionBand: .completed, revealState: .revealed, message: nil, userExplicitlyApproved: false))
    }

    func testLocalPathIsIrreversiblyNormalizedBeforeApproval() throws {
        let local = try LocalRoutePath(points: [try GeographicPoint(latitude: 37.50123, longitude: 127.03123), try GeographicPoint(latitude: 37.50234, longitude: 127.03234)])
        XCTAssertThrowsError(try PublishedResultPolicy().approve(roomID: RoomID(), localPath: local, completionBand: .completed, revealState: .revealed, message: nil, userExplicitlyApproved: true))
        let approved = try PublishedResultPolicy(geometryPolicy: .normalizedWorkoutArtwork).approve(roomID: RoomID(), localPath: local, completionBand: .completed, revealState: .revealed, message: nil, userExplicitlyApproved: true)
        let points = try XCTUnwrap(approved.result.normalizedArtwork.strokes.first?.points)
        XCTAssertEqual(points.map(\.x), [0, 1])
        XCTAssertEqual(points.map(\.y), [0, 1])
    }
}

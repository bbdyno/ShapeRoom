import XCTest
@testable import PublishedResultKit
@testable import Domain

final class PublishedResultKitTests: XCTestCase {
    func testExplicitApprovalIsRequiredAndCapabilityIsNotCodable() throws {
        let policy = PublishedResultPolicy()
        let artwork = try makeArtwork()
        XCTAssertThrowsError(try policy.approve(roomID: RoomID(), normalizedArtwork: artwork, completionBand: .completed, revealState: .eligible, message: nil, userExplicitlyApproved: false))

        let approved = try policy.approve(roomID: RoomID(), normalizedArtwork: artwork, completionBand: .completed, revealState: .eligible, message: "Approved", userExplicitlyApproved: true)
        XCTAssertTrue(approved.isAuthorized())
        let restored = try JSONDecoder().decode(PublishedShapeResult.self, from: JSONEncoder().encode(approved.result))
        XCTAssertEqual(restored, approved.result)
    }

    func testMessageAndGeometryAreFailClosedAndBounded() throws {
        let policy = PublishedResultPolicy()
        let artwork = try makeArtwork()
        XCTAssertThrowsError(try policy.approve(roomID: RoomID(), normalizedArtwork: artwork, completionBand: .completed, revealState: .revealed, message: String(repeating: "x", count: 141), userExplicitlyApproved: true))

        let dense = try NormalizedPath(strokes: [try NormalizedStroke(points: (0..<512).map { index in try! NormalizedPoint(x: Double(index) / 511, y: Double(index) / 511) })])
        let approved = try policy.approve(roomID: RoomID(), normalizedArtwork: dense, completionBand: .completedRecently, revealState: .concealed, message: "exact line", userExplicitlyApproved: true)
        XCTAssertLessThanOrEqual(approved.result.normalizedArtwork.strokes.reduce(0) { $0 + $1.points.count }, 256)
        XCTAssertLessThanOrEqual(approved.result.normalizedArtwork.strokes.count, 16)
    }

    func testDecodedIdentifierIsValidated() throws {
        let invalid = "{\"opaqueValue\":\"not-an-id\"}".data(using: .utf8)!
        XCTAssertThrowsError(try JSONDecoder().decode(PublishedResultID.self, from: invalid))
    }

    private func makeArtwork() throws -> NormalizedPath {
        try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])])
    }
}

import XCTest
@testable import RoomData
@testable import Domain

final class RoomDataTests: XCTestCase {
    func testPrivateRoomCapAndQuota() throws {
        let host = try RoomMember(id: RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!), title: "Morning", hostID: host.id, members: [host])
        XCTAssertEqual(room.visibility, .invitationOnly)
        XCTAssertFalse(try RoomQuota(isPro: false, activeRooms: 1).canCreate)
        XCTAssertTrue(try RoomQuota(isPro: true, activeRooms: 9).canCreate)
    }

    func testOfflineCompletionIsIdempotentPending() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Room", hostID: host.id, members: [host])
        let repository = MockRoomRepository(rooms: [room], offline: true)
        let points = [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)]
        let path = try NormalizedPath(strokes: [try NormalizedStroke(points: points)])
        let completion = try NormalizedCompletion(id: CompletionID(), roomID: room.id, normalizedPath: path, completedAt: .distantPast, message: "Done")
        let first = try await repository.submit(completion, expected: room.revision)
        let second = try await repository.submit(completion, expected: room.revision)
        XCTAssertEqual(first, .pending(completion.id)); XCTAssertEqual(first, second)
    }
}

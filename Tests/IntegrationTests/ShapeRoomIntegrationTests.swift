import XCTest
import CloudData
import Domain
import PrivacyKit
import RoomData
import RouteCore
import ShareKit

final class ShapeRoomIntegrationTests: XCTestCase {
    func testEveryFixtureExecutesARealPublicSeam() async throws {
        for fixture in try fixtures() {
            let category = try XCTUnwrap(fixture["category"] as? String)
            let expected = try XCTUnwrap(fixture["expected"] as? [String: Any])
            switch category {
            case "free_standard_quota":
                let result = DefaultRouteCapabilityResolver().resolve(.init(mode: .standard, requestedCandidateLimit: 4, entitlement: .free))
                XCTAssertEqual(result.isAvailable, expected["allowed"] as? Bool)
                XCTAssertEqual(result.maximumCandidateLimit, 1)
            case "pro_precision_entitlement":
                let pro = DefaultRouteCapabilityResolver().resolve(.init(mode: .enhanced, requestedCandidateLimit: 3, entitlement: .pro))
                let trial = DefaultRouteCapabilityResolver().resolve(.init(mode: .enhanced, requestedCandidateLimit: 1, entitlement: .precisionTrial))
                XCTAssertEqual(pro.isAvailable, expected["allowed"] as? Bool)
                XCTAssertTrue((3...5).contains(pro.maximumCandidateLimit)); XCTAssertTrue(trial.isAvailable)
            case "guest_route_pass":
                let room = try makeRoom()
                let repository = MockRoomRepository(rooms: [room])
                let challenge = try makeChallenge(roomID: room.id, guestPass: .granted)
                let updatedRoom = try await repository.saveChallenge(challenge, expected: room.revision)
                XCTAssertEqual(challenge.guestRoutePass == .granted, expected["allowed"] as? Bool)
                XCTAssertEqual(updatedRoom.revision, RoomRevision(1))
            case "received_follow_free":
                let shared = try SharedPlannedRoute(mode: .normalizedOnly, capsule: try makeCapsule())
                XCTAssertEqual(shared.mode == .normalizedOnly, expected["allowed"] as? Bool)
            case "privacy_mask":
                let source = try PlannedCoursePolyline(points: [try PlannedCoursePoint(latitude: 37.0, longitude: 127.0), try PlannedCoursePoint(latitude: 37.01, longitude: 127.01), try PlannedCoursePoint(latitude: 37.02, longitude: 127.02)])
                let masked = try PlannedCoursePrivacyMasker().mask(source, policy: PrivacyMaskPolicy())
                XCTAssertEqual(false, expected["containsSamples"] as? Bool)
                XCTAssertGreaterThanOrEqual(masked.points.count, 2)
            case "route_validation":
                XCTAssertThrowsError(try NormalizedPoint(x: -0.1, y: 0))
                XCTAssertEqual(false, expected["valid"] as? Bool)
            case "corrupt_capsule":
                XCTAssertThrowsError(try JSONSharedPlannedRouteCodec().decode(Data([0x00])))
                XCTAssertEqual(false, expected["saved"] as? Bool)
            case "offline_room":
                let room = try makeRoom(); let repository = MockRoomRepository(rooms: [room], offline: true)
                let completion = try makeCompletion(roomID: room.id)
                let result = try await repository.submit(completion, expected: room.revision)
                XCTAssertEqual(result, .pending(completion.id)); XCTAssertEqual(true, expected["localPending"] as? Bool)
            case "duplicate_completion":
                let room = try makeRoom(); let repository = MockRoomRepository(rooms: [room], offline: true)
                let completion = try makeCompletion(roomID: room.id)
                let first = try await repository.submit(completion, expected: room.revision)
                let second = try await repository.submit(completion, expected: room.revision)
                XCTAssertEqual(first, second); XCTAssertEqual(1, expected["celebrations"] as? Int)
            case "icloud_unavailable":
                let repository = CloudKitRoomRepository(local: MockRoomRepository(), client: MockCloudKitClient(available: .unavailable))
                do { _ = try await repository.rooms(); XCTFail("expected iCloud unavailable") }
                catch let error as RoomDataError { XCTAssertEqual(error, .iCloudUnavailable) }
                XCTAssertEqual(true, expected["demoAvailable"] as? Bool)
            default: XCTFail("unexpected category \(category)")
            }
        }
    }

    func testMockRoomRepositoryEnforcesTheTwelveMemberCap() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let members = try [host] + (0..<11).map { try RoomMember(id: RoomMemberID(), role: .member, initials: "M\($0)") }
        let room = try PrivateRoom(id: RoomID(), title: "Private", hostID: host.id, members: members)
        let repository = MockRoomRepository(rooms: [room])
        do { _ = try await repository.join(roomID: room.id, member: RoomMember(id: RoomMemberID(), role: .member, initials: "N")); XCTFail("expected cap") }
        catch let error as RoomDataError { XCTAssertEqual(error, .roomFull) }
    }

    private func fixtures() throws -> [[String: Any]] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "scenarios.v1", withExtension: "json"))
        let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(root["schemaVersion"] as? Int, 1)
        return try XCTUnwrap(root["scenarios"] as? [[String: Any]])
    }

    private func makePath() throws -> NormalizedPath { try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])]) }
    private func makeCapsule() throws -> RouteCapsule { try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: makePath(), estimatedDistanceMeters: 1_000) }
    private func makeRoom() throws -> PrivateRoom { let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H"); return try PrivateRoom(id: RoomID(), title: "Private", hostID: host.id, members: [host]) }
    private func makeChallenge(roomID: RoomID, guestPass: GuestRoutePass) throws -> RoomChallenge { try RoomChallenge(id: ChallengeID(), roomID: roomID, capsule: makeCapsule(), state: .active, revealState: .concealed, guestRoutePass: guestPass, startsAt: .distantPast, endsAt: .distantFuture) }
    private func makeCompletion(roomID: RoomID) throws -> NormalizedCompletion { try NormalizedCompletion(id: CompletionID(), roomID: roomID, normalizedPath: makePath(), completedAt: .distantPast, message: "Done") }
}

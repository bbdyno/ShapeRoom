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

    func testOfflineCompletionPersistsAndRemainsIdempotent() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("rooms.json")
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Room", hostID: host.id, members: [host])
        let repository = LocalRoomRepository(rooms: [room], offline: true, fileURL: fileURL)
        let completion = try makeCompletion(roomID: room.id)

        let first = try await repository.submit(completion, expected: room.revision)
        let second = try await repository.submit(completion, expected: room.revision)
        XCTAssertEqual(first, .pending(completion.id)); XCTAssertEqual(first, second)

        let restored = LocalRoomRepository(fileURL: fileURL)
        let restoredPending = await restored.pendingMutations()
        XCTAssertEqual(restoredPending, [.completion(completion)])
    }

    func testRevealedCanvasContainsNormalizedLogsAndBoundedReactions() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Room", hostID: host.id, members: [host])
        let repository = LocalRoomRepository(rooms: [room])
        let capsule = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: try makePath(), estimatedDistanceMeters: 1_000)
        let challenge = try RoomChallenge(id: ChallengeID(), roomID: room.id, capsule: capsule, state: .active, revealState: .revealed, guestRoutePass: .notNeeded, startsAt: .distantPast, endsAt: .distantFuture)
        let challengeRoom = try await repository.saveChallenge(challenge, expected: room.revision)
        let completion = try makeCompletion(roomID: room.id)
        let completionResult = try await repository.submit(completion, expected: challengeRoom.revision)
        guard case .confirmed(_, let completionRevision) = completionResult else { return XCTFail("completion should be confirmed") }
        let reaction = RoomReaction(id: ReactionID(), completionID: completion.id, emoji: .sparkles, memberID: host.id)
        _ = try await repository.react(reaction, expected: completionRevision)

        let recap = try await repository.recap(roomID: room.id)
        XCTAssertEqual(recap.routeLogs, [completion])
        XCTAssertEqual(recap.reactions, [reaction])
        XCTAssertFalse(String(describing: recap).localizedCaseInsensitiveContains("latitude"))
    }

    func testReactionAuthorMustMatchMemberProfileAndSensitiveStateCanBeCleared() async throws {
        let memberID = RoomMemberID()
        let host = try RoomMember(id: memberID, role: .host, initials: "ME", profileID: "profile-42")
        let room = try PrivateRoom(id: RoomID(), title: "Account", hostID: memberID, members: [host])
        let repository = LocalRoomRepository(rooms: [room])
        let capsule = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: try makePath(), estimatedDistanceMeters: 1_000)
        let challenge = try RoomChallenge(id: ChallengeID(), roomID: room.id, capsule: capsule, state: .active, revealState: .revealed, guestRoutePass: .notNeeded, startsAt: .distantPast, endsAt: .distantFuture)
        let updated = try await repository.saveChallenge(challenge, expected: room.revision)
        let completion = try makeCompletion(roomID: room.id)
        _ = try await repository.submit(completion, expected: updated.revision)
        let invalid = RoomReaction(id: ReactionID(), completionID: completion.id, emoji: .heart, memberID: memberID, roomID: room.id, authorProfileID: "other-profile")
        do { _ = try await repository.react(invalid, expected: RoomRevision(2)); XCTFail("profile mismatch must fail") }
        catch let error as RoomDataError { XCTAssertEqual(error, .invalidReaction) }
        try await repository.clearSensitiveState(for: .logout)
        let clearedRooms = await repository.rooms()
        XCTAssertEqual(clearedRooms, [])
    }

    func testAccountScopedLocalStoresAreIsolatedAndDoNotExposeProfileInFilename() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = try RoomRepositoryFactory.local(forSocialProfileID: "social-alice", baseDirectory: directory)
        let second = try RoomRepositoryFactory.local(forSocialProfileID: "social-bob", baseDirectory: directory)
        let firstURL = try RoomRepositoryFactory.accountFileURL(forSocialProfileID: "social-alice", baseDirectory: directory)
        let secondURL = try RoomRepositoryFactory.accountFileURL(forSocialProfileID: "social-bob", baseDirectory: directory)
        XCTAssertNotEqual(firstURL, secondURL)
        XCTAssertFalse(firstURL.lastPathComponent.contains("social-alice"))

        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "A", socialProfileID: "social-alice")
        let room = try PrivateRoom(id: RoomID(), title: "Alice only", hostID: host.id, members: [host])
        _ = try await first.create(room, quota: RoomQuota(isPro: true, activeRooms: 0))
        let firstRooms = await first.rooms()
        let secondRooms = await second.rooms()
        XCTAssertEqual(firstRooms, [room])
        XCTAssertEqual(secondRooms, [])
    }

    func testRemoteChallengeMergeMakesReceivedCapsuleFollowable() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Shared", hostID: host.id, members: [host])
        let capsule = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: try makePath(), estimatedDistanceMeters: 1_500)
        let challenge = try RoomChallenge(id: ChallengeID(), roomID: room.id, capsule: capsule, state: .active, revealState: .concealed, guestRoutePass: .granted, startsAt: .distantPast, endsAt: .distantFuture)
        let repository = LocalRoomRepository()
        try await repository.mergeRemoteRooms([room])
        try await repository.mergeRemoteChallenges([challenge])
        let restored = try await repository.challenge(roomID: room.id)?.capsule
        XCTAssertEqual(restored, capsule)
    }

    private func makeCompletion(roomID: RoomID) throws -> NormalizedCompletion {
        try NormalizedCompletion(id: CompletionID(), roomID: roomID, normalizedPath: try makePath(), completedAt: .distantPast, message: "Done")
    }
    private func makePath() throws -> NormalizedPath {
        try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])])
    }
}

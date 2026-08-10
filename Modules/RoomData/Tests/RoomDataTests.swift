import XCTest
@testable import RoomData
@testable import Domain

final class RoomDataTests: XCTestCase {
    func testCodableRevisionRejectsNegativeValue() throws {
        let encoded = "{\"value\":-1}".data(using: .utf8)!
        XCTAssertThrowsError(try JSONDecoder().decode(RoomRevision.self, from: encoded))
    }

    func testQuotaBoundariesAndNoAccountGate() async throws {
        XCTAssertTrue(try RoomQuota(isPro: false, activeRooms: 0).canCreate)
        XCTAssertFalse(try RoomQuota(isPro: false, activeRooms: 1).canCreate)
        XCTAssertTrue(try RoomQuota(isPro: true, activeRooms: 9).canCreate)
        XCTAssertFalse(try RoomQuota(isPro: true, activeRooms: 10).canCreate)

        let (room, _) = try makeRoom()
        let repository = MockRoomRepository(accessState: .noICloudAccount(.signInToICloud))
        await XCTAssertThrowsErrorAsync(try await repository.create(room, quota: try RoomQuota(isPro: false, activeRooms: 0))) { error in
            XCTAssertEqual(error as? RoomDataError, .iCloudNoAccount)
        }
    }

    func testInviteExpiryCapacityAndDuplicateJoinAreDeterministic() async throws {
        let (room, host) = try makeRoom()
        let invitation = try RoomInvitation(opaqueInvitationID: "invite-1", roomID: room.id, hostMemberID: host.id, title: room.title, expiresAtTick: 2)
        let repository = MockRoomRepository(rooms: [room], tick: 1)
        let member = try makeMember(id: RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!), name: "Guest")
        let joined = try await repository.acceptInvite(invitation, member: member)
        XCTAssertEqual(joined.members.count, 2)
        let duplicate = try await repository.acceptInvite(invitation, member: member)
        XCTAssertEqual(duplicate, joined)

        let expired = try RoomInvitation(opaqueInvitationID: "invite-2", roomID: room.id, hostMemberID: host.id, title: room.title, expiresAtTick: 1)
        await XCTAssertThrowsErrorAsync(try await repository.previewInvite(expired)) { error in
            XCTAssertEqual(error as? RoomDataError, .invitationExpired)
        }
    }

    func testHostOnlyMonotonicChallengeLifecycleAndBlindReveal() async throws {
        let (room, host) = try makeRoom()
        let repository = MockRoomRepository(rooms: [room])
        let challenge = try makeChallenge(roomID: room.id, state: .scheduled, mode: .blind)
        let saved = try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)
        let active = try await repository.transitionChallenge(roomID: room.id, to: .active, by: host.id)
        XCTAssertEqual(active.state, .active)
        await XCTAssertThrowsErrorAsync(try await repository.transitionChallenge(roomID: room.id, to: .scheduled, by: host.id)) { error in
            XCTAssertEqual(error as? RoomDataError, .invalidTransition)
        }

        let result = try makeResult(roomID: room.id, challengeID: challenge.id, memberID: host.id)
        let stored = try await repository.applyPublishedResult(result)
        XCTAssertEqual(stored.visibility, .concealed)
        let ownConcealed = try await repository.visibleResults(roomID: room.id, for: host.id)
        XCTAssertEqual(ownConcealed.count, 1)
        _ = try await repository.transitionChallenge(roomID: room.id, to: .completed, by: host.id)
        let revealed = try await repository.reveal(roomID: room.id, by: host.id)
        XCTAssertEqual(revealed.state, .revealed)
        let visible = try await repository.visibleResults(roomID: room.id, for: host.id)
        XCTAssertEqual(visible.first?.visibility, .visible)
        XCTAssertEqual(saved.revision, try RoomRevision(1))
    }

    func testCloudStyleChallengeTransitionRevealsConcealedResultsAndKeepsThemVisibleWhenArchived() async throws {
        let (room, host) = try makeRoom()
        let repository = MockRoomRepository(rooms: [room])
        let challenge = try makeChallenge(roomID: room.id, state: .scheduled, mode: .blind)
        let savedRoom = try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)
        _ = try await repository.transitionChallenge(roomID: room.id, to: .active, by: host.id)
        let concealed = try await repository.applyPublishedResult(
            makeResult(roomID: room.id, challengeID: challenge.id, memberID: host.id)
        )
        XCTAssertEqual(concealed.visibility, .concealed)

        _ = try await repository.transitionChallenge(roomID: room.id, to: .completed, by: host.id)
        _ = try await repository.transitionChallenge(roomID: room.id, to: .revealed, by: host.id)
        let revealedResults = try await repository.visibleResults(roomID: room.id, for: host.id)
        XCTAssertEqual(revealedResults.first?.visibility, .visible)

        let reaction = try RoomReaction(
            id: ReactionID(),
            roomID: room.id,
            challengeID: challenge.id,
            opaqueResultID: concealed.opaqueResultID,
            memberID: host.id,
            emoji: .clap
        )
        _ = try await repository.react(reaction, expected: savedRoom.revision)
        _ = try await repository.transitionChallenge(roomID: room.id, to: .archived, by: host.id)
        let archivedResults = try await repository.visibleResults(roomID: room.id, for: host.id)
        XCTAssertEqual(archivedResults.count, 1)
        XCTAssertEqual(archivedResults.first?.visibility, .visible)
        let recap = try await repository.recap(roomID: room.id)
        XCTAssertEqual(recap.submittedCount, 1)
    }

    func testReactionRequiresVisibleResultAndConservativeModeration() async throws {
        let (room, host) = try makeRoom()
        let filter = FixedProfanityFilter(.unavailable)
        let repository = MockRoomRepository(rooms: [room], profanityFilter: filter)
        let challenge = try makeChallenge(roomID: room.id, state: .active, mode: .immediate)
        let changed = try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)
        let result = try makeResult(roomID: room.id, challengeID: challenge.id, memberID: host.id)
        let stored = try await repository.applyPublishedResult(result)
        XCTAssertEqual(stored.visibility, .visible)
        let reaction = try RoomReaction(id: ReactionID(), roomID: room.id, challengeID: challenge.id, opaqueResultID: result.opaqueResultID, memberID: host.id, emoji: .heart, message: "safe line")
        await XCTAssertThrowsErrorAsync(try await repository.react(reaction, expected: changed.revision)) { error in
            XCTAssertEqual(error as? RoomDataError, .moderationUnavailable)
        }
    }

    func testReportBlockAndRecapContainNoRouteLogsOrRank() async throws {
        let (room, host) = try makeRoom()
        let member = try makeMember(id: RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!), name: "Friend")
        let withMember = try PrivateRoom(id: room.id, title: room.title, hostID: host.id, members: [host, member])
        let repository = MockRoomRepository(rooms: [withMember])
        let challenge = try makeChallenge(roomID: room.id, state: .revealed, mode: .immediate)
        _ = try await repository.saveChallenge(challenge, by: host.id, expected: withMember.revision)
        _ = try await repository.applyPublishedResult(makeResult(roomID: room.id, challengeID: challenge.id, memberID: member.id))
        try await repository.block(memberID: member.id)
        let recap = try await repository.recap(roomID: room.id)
        XCTAssertEqual(recap.submittedCount, 0)
        XCTAssertFalse(String(describing: recap).localizedCaseInsensitiveContains("rank"))
        let report = try await repository.report(memberID: member.id, roomID: room.id, reason: .safety)
        XCTAssertEqual(report, .pending)
    }

    func testMockIDSourceIsInjectedAndStable() async throws {
        let id = RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-00000000000C")!)
        let repository = MockRoomRepository(idSource: FixedRoomIDSource(members: [id]))
        let source = await repository.idSource
        let next = await source.nextMemberID()
        XCTAssertEqual(next, id)
    }

    func testRoomMutationLeaseRejectsOrdinarySameRoomWritesButKeepsOtherRoomsIndependent() async throws {
        let (firstRoom, firstHost) = try makeRoom()
        let secondHost = try makeMember(id: RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!), name: "Second host", role: .host)
        let secondRoom = try PrivateRoom(id: RoomID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000020")!), title: "Evening shapes", hostID: secondHost.id, members: [secondHost])
        let repository = MockRoomRepository(rooms: [firstRoom, secondRoom])
        let firstJoiner = try makeMember(id: RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!), name: "First joiner")
        let secondJoiner = try makeMember(id: RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!), name: "Second joiner")

        let lease = try await repository.reserveRoomMutation(roomID: firstRoom.id)
        await XCTAssertThrowsErrorAsync(try await repository.join(roomID: firstRoom.id, member: firstJoiner)) { error in
            XCTAssertEqual(error as? RoomDataError, .roomMutationReserved)
        }
        _ = try await repository.join(roomID: secondRoom.id, member: secondJoiner)
        let leased = try await repository.join(roomID: firstRoom.id, member: firstJoiner, lease: lease)
        XCTAssertEqual(leased.members.count, 2)

        await repository.releaseRoomMutation(lease)
        let afterRelease = try await repository.archive(roomID: firstRoom.id, by: firstHost.id)
        XCTAssertTrue(afterRelease.archived)
    }

    private func makeRoom() throws -> (PrivateRoom, RoomMember) {
        let host = try makeMember(id: RoomMemberID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!), name: "Host", role: .host)
        return (try PrivateRoom(id: RoomID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!), title: "Morning shapes", hostID: host.id, members: [host]), host)
    }

    private func makeMember(id: RoomMemberID, name: String, role: RoomMembershipRole = .member) throws -> RoomMember {
        RoomMember(id: id, projection: try RoomProfileProjection(opaqueProfileID: "profile-\(id.rawValue.uuidString)", nickname: name, avatarStyle: .orbit, language: "en"), role: role)
    }

    private func makeChallenge(roomID: RoomID, state: RoomChallengeState, mode: RoomRevealMode) throws -> RoomChallenge {
        let path = try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])])
        let shape = try ShapeSpec(id: ShapeID(), template: .heart, origin: .template, normalizedPath: path)
        return try RoomChallenge(id: ChallengeID(), roomID: roomID, shapeSpec: shape, state: state, revealMode: mode, guestRoutePass: .notGranted)
    }

    private func makeResult(roomID: RoomID, challengeID: ChallengeID, memberID: RoomMemberID) throws -> RoomPublishedResultView {
        let artwork = try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])])
        return try RoomPublishedResultView(opaqueResultID: "result-\(memberID.rawValue.uuidString)", roomID: roomID, challengeID: challengeID, memberID: memberID, normalizedArtwork: artwork, completionBand: .completed, visibility: .visible, message: "Nice")
    }
}

private struct FixedProfanityFilter: RoomProfanityFiltering {
    let value: RoomProfanityDecision
    init(_ value: RoomProfanityDecision) { self.value = value }
    func evaluate(_ message: String) async -> RoomProfanityDecision { value }
}

private func XCTAssertThrowsErrorAsync<T>(_ expression: @autoclosure () async throws -> T, _ verify: (Error) -> Void) async {
    do { _ = try await expression(); XCTFail("Expected error") }
    catch { verify(error) }
}

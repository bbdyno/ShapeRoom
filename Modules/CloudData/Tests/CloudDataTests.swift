import XCTest
@testable import CloudData
@testable import RoomData
@testable import Domain
@testable import PublishedResultKit

final class CloudDataTests: XCTestCase {
    func testConfigurationRequiresPrivateAndSharedScopes() throws {
        XCTAssertThrowsError(try CloudDataConfiguration(containerLabel: "", enabledScopes: [.privateDatabase]))
        XCTAssertThrowsError(try CloudDataConfiguration(containerLabel: "ShapeRoomTests", enabledScopes: [.privateDatabase, .sharedDatabase]))
        let configuration = try CloudDataConfiguration(containerLabel: "iCloud.io.shaperoom.tests", enabledScopes: [.privateDatabase, .sharedDatabase])
        XCTAssertEqual(configuration.enabledScopes.count, 2)
    }

    func testTypedEnvelopeAcceptsOnlyApprovedResultData() throws {
        let path = try makePath()
        let approved = try PublishedResultPolicy().approve(roomID: RoomID(), normalizedArtwork: path, completionBand: .completed, revealState: .revealed, message: nil, userExplicitlyApproved: true)
        let zone = try AcceptedShareZoneReference(zoneName: "shared-zone", ownerName: "owner")
        let request = try CloudMutationRequest(scope: .sharedDatabase, acceptedShareZone: zone, envelope: .publishedResult(approved.result))
        XCTAssertEqual(request.schemaVersion, 1)
        XCTAssertEqual(request.envelope, .publishedResult(approved.result))
        XCTAssertFalse(String(describing: request).localizedCaseInsensitiveContains("latitude"))
    }

    func testLocalFirstCreateQueuesNoWorkWhenCloudSaveSucceeds() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Remote", hostID: host.id, members: [host])
        let client = MockCloudKitClient()
        let repository = CloudKitRoomRepository(local: LocalRoomRepository(), client: client)
        _ = try await repository.create(room, quota: try RoomQuota(isPro: false, activeRooms: 0))
        let saved = await client.savedMutations()
        let remoteRooms = try await repository.rooms()
        XCTAssertEqual(saved, [try CloudMutationRequest(scope: .privateDatabase, envelope: .room(room))])
        XCTAssertEqual(remoteRooms, [room])
    }

    func testLocalCompletionNeverUploadsImplicitlyWhenCloudIsUnavailable() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Pending", hostID: host.id, members: [host])
        let completion = try NormalizedCompletion(id: CompletionID(), roomID: room.id, normalizedPath: try makePath(), completedAt: .distantPast, message: nil)
        let repository = CloudKitRoomRepository(local: LocalRoomRepository(rooms: [room]), client: MockCloudKitClient(available: .unavailable))
        let result = try await repository.submit(completion, expected: room.revision)
        let pending = await repository.pendingMutations()
        XCTAssertEqual(result, .confirmed(completion.id, RoomRevision(1)))
        XCTAssertEqual(pending, [])
    }

    func testOnlyExplicitlyApprovedPublishedShapeResultCanUpload() async throws {
        let path = try makePath()
        let policy = PublishedResultPolicy()
        let approved = try policy.approve(roomID: RoomID(), normalizedArtwork: path, completionBand: .completed, revealState: .revealed, message: "Finished", userExplicitlyApproved: true)
        let client = MockCloudKitClient()
        let repository = CloudKitRoomRepository(local: LocalRoomRepository(), client: client)
        let zone = try AcceptedShareZoneReference(zoneName: "shared-zone", ownerName: "owner")
        _ = try await repository.publish(approved, to: zone)
        let saved = await client.savedMutations()
        XCTAssertEqual(saved, [try CloudMutationRequest(scope: .sharedDatabase, acceptedShareZone: zone, envelope: .publishedResult(approved.result))])
        XCTAssertThrowsError(try CloudMutationRequest(scope: .sharedDatabase, envelope: .publishedResult(approved.result)))
        do { _ = try await client.save(scope: .sharedDatabase, mutation: try CloudMutationRequest(scope: .sharedDatabase, acceptedShareZone: zone, envelope: .publishedResult(approved.result)), expected: nil, approval: nil); XCTFail("capability is required") }
        catch let error as CloudDataError { XCTAssertEqual(error, .publicationNotApproved) }
    }

    func testOwnerPublishesApprovedResultAsPrivateShareChild() async throws {
        let approved = try PublishedResultPolicy().approve(roomID: RoomID(), normalizedArtwork: try makePath(), completionBand: .completed, revealState: .eligible, message: nil, userExplicitlyApproved: true)
        let client = MockCloudKitClient()
        let repository = CloudKitRoomRepository(local: LocalRoomRepository(), client: client)

        _ = try await repository.publishAsOwner(approved)

        let saved = await client.savedMutations()
        XCTAssertEqual(saved, [try CloudMutationRequest(scope: .privateDatabase, envelope: .publishedResult(approved.result))])
        let graph = CloudRecordGraph.graph(for: .publishedResult(approved.result))
        XCTAssertEqual(graph.parentRecordName, "room-\(approved.result.roomID.rawValue.uuidString.lowercased())")
    }

    func testOfflineOwnerPublicationRetainsExplicitlyApprovedIntent() async throws {
        let approved = try PublishedResultPolicy().approve(roomID: RoomID(), normalizedArtwork: try makePath(), completionBand: .completed, revealState: .eligible, message: nil, userExplicitlyApproved: true)
        let queue = InMemoryPublishedResultMutationQueue()
        let repository = CloudKitRoomRepository(local: LocalRoomRepository(), client: MockCloudKitClient(available: .unavailable), publicationQueue: queue)

        do { _ = try await repository.publishAsOwner(approved); XCTFail("Expected unavailable") }
        catch let error as CloudDataError { XCTAssertEqual(error, .unavailable) }

        let pending = await queue.pending()
        XCTAssertEqual(pending.map(\.0.result), [approved.result])
        XCTAssertNil(pending.first?.1)
    }

    func testUnavailableCloudKeepsLocalReadsAndQueuesRoomWrite() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Offline", hostID: host.id, members: [host])
        let repository = CloudKitRoomRepository(local: LocalRoomRepository(), client: MockCloudKitClient(available: .unavailable))
        _ = try await repository.create(room, quota: try RoomQuota(isPro: false, activeRooms: 0))
        let rooms = try await repository.rooms()
        let queued = await repository.pendingCloudRecords()
        let status = await repository.syncStatus()
        XCTAssertEqual(rooms, [room])
        XCTAssertEqual(queued, [try CloudMutationRequest(scope: .privateDatabase, envelope: .room(room))])
        XCTAssertEqual(status, .unavailable)
    }

    func testRefreshMergesRemoteRoomAndChallengeTogether() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Received", hostID: host.id, members: [host])
        let capsule = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: try makePath(), estimatedDistanceMeters: 2_000)
        let challenge = try RoomChallenge(id: ChallengeID(), roomID: room.id, capsule: capsule, state: .active, revealState: .concealed, guestRoutePass: .granted, startsAt: .distantPast, endsAt: .distantFuture)
        let client = MockCloudKitClient(stored: [try CloudMutationRequest(scope: .privateDatabase, envelope: .room(room)), try CloudMutationRequest(scope: .privateDatabase, envelope: .challenge(challenge))])
        let local = LocalRoomRepository()
        let repository = CloudKitRoomRepository(local: local, client: client)
        try await repository.refreshLocalFromCloud()
        let restoredCapsule = try await repository.challenge(roomID: room.id)?.capsule
        XCTAssertEqual(restoredCapsule, capsule)
    }

    func testSharedFetchAcceptsPrivateOwnerPayloadScopeThroughAcceptedZone() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Shared Owner", hostID: host.id, members: [host])
        let capsule = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: try makePath(), estimatedDistanceMeters: 1_000)
        let challenge = try RoomChallenge(id: ChallengeID(), roomID: room.id, capsule: capsule, state: .active, revealState: .revealed, guestRoutePass: .granted, startsAt: .distantPast, endsAt: .distantFuture)
        let ownerRecords = [try CloudMutationRequest(scope: .privateDatabase, envelope: .room(room)), try CloudMutationRequest(scope: .privateDatabase, envelope: .challenge(challenge))]
        let client = MockCloudKitClient(stored: ownerRecords)
        let local = LocalRoomRepository()
        let repository = CloudKitRoomRepository(local: local, client: client)
        let zone = try AcceptedShareZoneReference(zoneName: "accepted", ownerName: "owner")
        let snapshot = try await repository.refreshLocalFromAcceptedShare(zone)
        let restoredChallenge = try await repository.challenge(roomID: room.id)
        XCTAssertEqual(snapshot.rooms, [room])
        XCTAssertEqual(snapshot.challenges, [challenge])
        XCTAssertEqual(restoredChallenge, challenge)
        XCTAssertTrue(CloudScopeTranslation.accepts(payloadScope: .privateDatabase, fetchedFrom: .sharedDatabase))
    }

    func testPublishedResultAndReactionMergeIntoRecapForParticipantAndOwner() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Social loop", hostID: host.id, members: [host])
        let path = try makePath()
        let capsule = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: path, estimatedDistanceMeters: 1_000)
        let challenge = try RoomChallenge(id: ChallengeID(), roomID: room.id, capsule: capsule, state: .active, revealState: .revealed, guestRoutePass: .notNeeded, startsAt: .distantPast, endsAt: .distantFuture)
        let approved = try PublishedResultPolicy().approve(roomID: room.id, normalizedArtwork: path, completionBand: .completed, revealState: .revealed, message: "Together", userExplicitlyApproved: true)
        let completionID = CompletionID(rawValue: try XCTUnwrap(UUID(uuidString: approved.result.id.opaqueValue)))
        let reaction = RoomReaction(id: ReactionID(), completionID: completionID, emoji: .heart, memberID: host.id, roomID: room.id)
        let zone = try AcceptedShareZoneReference(zoneName: "accepted", ownerName: "owner")
        let records = [
            try CloudMutationRequest(scope: .privateDatabase, envelope: .room(room)),
            try CloudMutationRequest(scope: .privateDatabase, envelope: .challenge(challenge)),
            try CloudMutationRequest(scope: .privateDatabase, envelope: .publishedResult(approved.result)),
            try CloudMutationRequest(scope: .sharedDatabase, acceptedShareZone: zone, envelope: .reaction(reaction))
        ]

        let participantRepository = CloudKitRoomRepository(local: LocalRoomRepository(), client: MockCloudKitClient(stored: records))
        let snapshot = try await participantRepository.refreshLocalFromAcceptedShare(zone)
        let participantRecap = try await participantRepository.recap(roomID: room.id)
        XCTAssertEqual(snapshot.publishedResults, [approved.result])
        XCTAssertEqual(snapshot.reactions, [reaction])
        XCTAssertEqual(participantRecap.routeLogs.map(\.normalizedPath), [path])
        XCTAssertEqual(participantRecap.reactions, [reaction])

        let ownerRepository = CloudKitRoomRepository(local: LocalRoomRepository(), client: MockCloudKitClient(stored: records))
        try await ownerRepository.refreshLocalFromCloud()
        let ownerRecap = try await ownerRepository.recap(roomID: room.id)
        XCTAssertEqual(ownerRecap.reactions, [reaction])
        XCTAssertTrue(CloudScopeTranslation.accepts(payloadScope: .sharedDatabase, fetchedFrom: .privateDatabase))
    }

    func testParticipantReactionWritesToAcceptedShareChild() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "React", hostID: host.id, members: [host])
        let path = try makePath()
        let capsule = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: path, estimatedDistanceMeters: 1_000)
        let challenge = try RoomChallenge(id: ChallengeID(), roomID: room.id, capsule: capsule, state: .active, revealState: .revealed, guestRoutePass: .notNeeded, startsAt: .distantPast, endsAt: .distantFuture)
        let completion = try NormalizedCompletion(id: CompletionID(), roomID: room.id, normalizedPath: path, completedAt: .distantPast, message: nil)
        let reaction = RoomReaction(id: ReactionID(), completionID: completion.id, emoji: .heart, memberID: host.id, roomID: room.id)
        let zone = try AcceptedShareZoneReference(zoneName: "accepted", ownerName: "owner")
        let client = MockCloudKitClient()
        let repository = CloudKitRoomRepository(local: LocalRoomRepository(rooms: [room], challenges: [challenge], completions: [completion]), client: client, acceptedShareZone: { _ in zone })

        _ = try await repository.react(reaction, expected: room.revision)

        let saved = await client.savedMutations()
        XCTAssertEqual(saved, [try CloudMutationRequest(scope: .sharedDatabase, acceptedShareZone: zone, envelope: .reaction(reaction))])
        XCTAssertEqual(CloudRecordGraph.graph(for: .reaction(reaction)).parentRecordName, "room-\(room.id.rawValue.uuidString.lowercased())")
    }

    func testRoomIsShareRootAndMissionIsChildInBothZones() throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Graph", hostID: host.id, members: [host])
        let capsule = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: try makePath(), estimatedDistanceMeters: 1_000)
        let challenge = try RoomChallenge(id: ChallengeID(), roomID: room.id, capsule: capsule, state: .active, revealState: .concealed, guestRoutePass: .notNeeded, startsAt: .distantPast, endsAt: .distantFuture)
        let root = CloudRecordGraph.graph(for: .room(room))
        let mission = CloudRecordGraph.graph(for: .challenge(challenge))
        XCTAssertNil(root.parentRecordName)
        XCTAssertEqual(mission.parentRecordName, root.recordName)
        XCTAssertEqual(mission.recordName, "challenge-\(challenge.id.rawValue.uuidString.lowercased())")
    }

    func testCloudPayloadUsesPublicSocialProfileAndNeverProviderSubject() throws {
        let memberID = RoomMemberID()
        let identity = try RoomMemberSessionIdentity(memberID: memberID, providerSubject: "apple-provider-subject-987", socialProfileID: "profile-123", initials: "PD")
        let host = try RoomMember(id: memberID, role: .host, initials: "PD", socialProfileID: identity.socialProfileID)
        let room = try PrivateRoom(id: RoomID(), title: "Profile", hostID: memberID, members: [host])
        let roomRequest = try CloudMutationRequest(scope: .privateDatabase, envelope: .room(room))
        guard case .room(let encodedRoom) = roomRequest.envelope else { return XCTFail("room expected") }
        XCTAssertEqual(encodedRoom.members.first?.socialProfileID, "profile-123")
        let reaction = RoomReaction(id: ReactionID(), completionID: CompletionID(), emoji: .heart, memberID: memberID, roomID: room.id, authorSocialProfileID: identity.socialProfileID)
        let reactionRequest = try CloudMutationRequest(scope: .privateDatabase, envelope: .reaction(reaction))
        guard case .reaction(let encodedReaction) = reactionRequest.envelope else { return XCTFail("reaction expected") }
        XCTAssertEqual(encodedReaction.authorSocialProfileID, "profile-123")
        let serialized = String(decoding: try JSONEncoder().encode([roomRequest, reactionRequest]), as: UTF8.self)
        XCTAssertTrue(serialized.contains("profile-123"))
        XCTAssertFalse(serialized.contains("apple-provider-subject-987"))
        XCTAssertFalse(serialized.contains("providerSubject"))
    }

    func testCloudSafeRecordQueueSurvivesRelaunch() async throws {
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-cloud-queue.json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Queued", hostID: host.id, members: [host])
        let request = try CloudMutationRequest(scope: .privateDatabase, envelope: .room(room))
        let first = FileCloudRecordMutationQueue(fileURL: fileURL)
        await first.enqueue(request)
        let restored = FileCloudRecordMutationQueue(fileURL: fileURL)
        let pending = await restored.pending()
        XCTAssertEqual(pending, [request])
    }

    func testApprovedPublicationIntentSurvivesRelaunchWithoutRestoringCapability() async throws {
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-publication-queue.json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        let approved = try PublishedResultPolicy().approve(roomID: RoomID(), normalizedArtwork: try makePath(), completionBand: .completed, revealState: .eligible, message: nil, userExplicitlyApproved: true)
        let zone = try AcceptedShareZoneReference(zoneName: "shared", ownerName: "owner")
        let first = FilePublishedResultMutationQueue(fileURL: fileURL)
        await first.enqueue(approved, zone: zone)
        let restored = FilePublishedResultMutationQueue(fileURL: fileURL)
        let intents = await restored.pendingResults()
        let automatic = await restored.pending()
        XCTAssertEqual(intents.map(\.0), [approved.result])
        XCTAssertTrue(automatic.isEmpty)
    }

    private func makePath() throws -> NormalizedPath {
        try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])])
    }
}

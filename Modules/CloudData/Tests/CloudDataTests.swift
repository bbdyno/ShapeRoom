import XCTest
@testable import CloudData
@testable import RoomData
@testable import Domain
@testable import PublishedResultKit
#if canImport(CloudKit)
@preconcurrency import CloudKit
#endif

final class CloudDataTests: XCTestCase {
    func testRepositoryRediscoversAndRefreshesRoomsAfterProcessLocalStateIsRecreated() async throws {
        let (room, _) = try makeRoom()
        let zone = try AcceptedShareZoneReference(opaqueHandle: "restored-zone")
        let mapper = CloudRecordMapper()
        let challenge = try makeChallenge(roomID: room.id, state: .scheduled)
        let descriptors = try (mapper.records(for: room) + mapper.records(for: challenge)).map(mapper.descriptor)
        let restoredVersion = try CloudRecordVersion(opaqueValue: "restored-challenge-version")
        let transport = MockCloudKitTransport(
            descriptors: descriptors,
            discoveredRooms: [DiscoveredRoomZone(roomID: room.id, zone: zone)],
            restoredChallengeVersions: [challenge.id: restoredVersion]
        )
        let local = LocalRoomRepository(accessGate: StaticRoomAccessGate(.ready))
        let account = try CloudAccountScope(opaqueValue: "restored-account")
        let zones = AcceptedShareZoneStore()
        let repository = CloudKitRoomRepository(
            local: local,
            transport: transport,
            account: account,
            zones: zones
        )

        let restored = try await repository.rooms()
        XCTAssertEqual(restored, [room])
        let restoredZone = await zones.zone(roomID: room.id, account: account)
        XCTAssertEqual(restoredZone, zone)
        let restoredChallenge = try await repository.challenge(roomID: room.id)
        XCTAssertEqual(restoredChallenge?.id, challenge.id)
        let active = try await repository.transitionChallenge(
            roomID: room.id,
            to: .active,
            by: room.hostID
        )
        XCTAssertEqual(active.state, .active)
    }

    func testConfigurationAndUnavailableTransportAreFailClosedWithoutFallback() async throws {
        XCTAssertThrowsError(try CloudDataConfiguration(containerLabel: "ShapeRoom"))
        let configuration = try CloudDataConfiguration(containerLabel: "iCloud.io.shaperoom.tests")
        let transport = UnavailableCloudKitTransport(configuration: configuration)
        let state = await transport.accountState()
        XCTAssertEqual(state, .unavailable)
    }

    func testProductionTransportConfigurationOnlyInitializerUsesCloudDataValueConfiguration() throws {
        #if targetEnvironment(simulator)
        throw XCTSkip("CKContainer construction requires the CloudKit entitlement unavailable to the simulator unit-test runner")
        #endif
        let configuration = try CloudDataConfiguration(containerIdentifier: "iCloud.io.shaperoom.tests")
        let transport: any CloudKitTransport = AppleCloudKitTransport(configuration: configuration)

        // Deliberately invoke no async transport method: construction must be
        // inert and needs no CloudKit symbol at the call site.
        _ = transport
    }

    func testV2MapperAllowsOnlyExactTypedDescriptorFields() throws {
        let (room, _) = try makeRoom()
        let mapper = CloudRecordMapper()
        let root = try XCTUnwrap(mapper.records(for: room).first)
        let valid = mapper.descriptor(for: root)
        XCTAssertEqual(try mapper.validate(valid), root)
        let invalid = CloudRecordDescriptor(recordTypeName: valid.recordTypeName, schemaVersion: 2, fieldNames: valid.fieldNames + ["unexpected"], scope: valid.scope, parent: valid.parent, record: root)
        XCTAssertThrowsError(try mapper.validate(invalid))
        XCTAssertThrowsError(try mapper.validate(CloudRecordDescriptor(recordTypeName: valid.recordTypeName, schemaVersion: 1, fieldNames: valid.fieldNames, scope: valid.scope, parent: valid.parent, record: root)))
    }

    func testTypedScopeGraphAndBudgetBoundaries() throws {
        let (room, host) = try makeRoom()
        let mapper = CloudRecordMapper()
        let records = try mapper.records(for: room)
        XCTAssertEqual(records.first?.scope, .privateCustomZone)
        XCTAssertEqual(records.dropFirst().first?.scope, .sharedAcceptedZone)
        XCTAssertEqual(records.dropFirst().first?.parent, .room(room.id))
        for type in CloudRecordType.allCases {
            try CloudRecordBudgeting.validate(typedByteCount: CloudRecordBudgeting.maximumBytes(for: type), for: type)
            XCTAssertThrowsError(try CloudRecordBudgeting.validate(typedByteCount: CloudRecordBudgeting.maximumBytes(for: type) + 1, for: type))
            try CloudRecordBudgeting.validateCount(CloudRecordBudgeting.maximumCount(for: type), for: type)
            XCTAssertThrowsError(try CloudRecordBudgeting.validateCount(CloudRecordBudgeting.maximumCount(for: type) + 1, for: type))
        }
        try CloudRecordBudgeting.validateActiveRoomAggregate(458_752)
        XCTAssertThrowsError(try CloudRecordBudgeting.validateActiveRoomAggregate(458_753))
        XCTAssertEqual(host.role, .host)
    }

    func testChallengeAndPublishedGeometryAreResampledWithinStrictLimits() throws {
        let (room, host) = try makeRoom()
        let mapper = CloudRecordMapper()
        let path = try NormalizedPath(strokes: [try NormalizedStroke(points: (0..<512).map { index in try! NormalizedPoint(x: Double(index) / 511, y: Double(index) / 511) })])
        let shape = try ShapeSpec(id: ShapeID(), template: .heart, origin: .template, normalizedPath: path)
        let challenge = try RoomChallenge(id: ChallengeID(), roomID: room.id, shapeSpec: shape, state: .active, revealMode: .blind, guestRoutePass: .granted)
        let challengeRecords = try mapper.records(for: challenge)
        XCTAssertLessThanOrEqual(challengeRecords.filter { $0.recordType == .shapePoint }.count, 256)
        let view = try RoomPublishedResultView(opaqueResultID: "result-1", roomID: room.id, challengeID: challenge.id, memberID: host.id, normalizedArtwork: path, completionBand: .completed, visibility: .concealed, message: nil)
        XCTAssertLessThanOrEqual(try mapper.records(for: view).filter { $0.recordType == .resultPoint }.count, 256)
    }

    func testHostCreateIsAtomicRootShareAndParticipantUsesExactAcceptedZone() async throws {
        let (room, host) = try makeRoom()
        let account = try CloudAccountScope(opaqueValue: "account-1")
        let invitationURL = try XCTUnwrap(URL(string: "https://www.icloud.com/share/example"))
        let transport = MockCloudKitTransport(invitationURL: invitationURL)
        let local = MockRoomRepository()
        let storageDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CloudInvitationURLStore-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: storageDirectory) }
        let storageURL = storageDirectory.appendingPathComponent("invitations.json")
        let invitationStore = CloudInvitationURLStore(storageURL: storageURL)
        let repository = CloudKitRoomRepository(
            local: local,
            transport: transport,
            account: account,
            invitationURLs: invitationStore
        )
        _ = try await repository.create(room, quota: try RoomQuota(isPro: false, activeRooms: 0))
        let storedInvitationURL = await repository.invitationURL(for: room.id)
        XCTAssertEqual(storedInvitationURL, invitationURL)
        let reloadedInvitationURL = await CloudInvitationURLStore(storageURL: storageURL)
            .url(roomID: room.id, account: account)
        XCTAssertEqual(reloadedInvitationURL, invitationURL)
        let descriptors = try await transport.fetchShared(in: try AcceptedShareZoneReference(opaqueHandle: "zone-test"))
        XCTAssertTrue(descriptors.contains { $0.record.recordType == .room })

        let member = try makeMember(name: "Guest")
        let invitation = try RoomInvitation(opaqueInvitationID: "invite-1", roomID: room.id, hostMemberID: host.id, title: room.title, expiresAtTick: 2)
        let accepted = try AcceptedShareZoneReference(opaqueHandle: "zone-participant")
        _ = try await repository.acceptInvitation(invitation, member: member, acceptedZone: accepted)
        let saves = await transport.savedShared()
        XCTAssertEqual(saves.last?.0, accepted)
        XCTAssertEqual(saves.last?.1.first?.recordType, .roomMember)
    }

    func testPublicationBoundaryNeedsApprovalAndFreshReviewForResume() async throws {
        let (room, host) = try makeRoom()
        let challenge = try makeChallenge(roomID: room.id, state: .active)
        let local = MockRoomRepository(rooms: [room], challenges: [challenge])
        let account = try CloudAccountScope(opaqueValue: "account-1")
        let zone = try AcceptedShareZoneReference(opaqueHandle: "zone-1")
        let policy = PublishedResultPolicy()
        let approved = try policy.approve(roomID: room.id, normalizedArtwork: try makePath(), completionBand: .completed, revealState: .eligible, message: "approved", userExplicitlyApproved: true)
        let context = ResultPublishContext(account: account, localProfile: try RoomLocalProfileScope(opaqueValue: "profile-publication"), roomID: room.id, acceptedZone: zone, challengeID: challenge.id, memberID: host.id)
        let unavailable = MockCloudKitTransport(state: .unavailable)
        let pendingRepository = CloudResultPublishingRepository(local: local, transport: unavailable)
        await XCTAssertThrowsErrorAsync(try await pendingRepository.publish(approved, context: context)) { error in
            guard case CloudDataError.accountUnavailable = error else { return XCTFail("expected account state") }
        }
        let pending = await pendingRepository.pendingResults()
        XCTAssertEqual(pending, [approved.result])

        let resumed = try policy.approve(approved.result, userExplicitlyApproved: true)
        await unavailable.setAccountState(.ready)
        let published = try await pendingRepository.resume(resumed, context: context)
        XCTAssertEqual(published.opaqueResultID, approved.result.id.opaqueValue)
        let saved = await unavailable.savedShared()
        XCTAssertEqual(saved.first?.1.first?.recordType, .publishedResult)
    }

    func testGateAndPublicReportPermissionFailClosedWhileProfileProjectionIsScoped() async throws {
        let transport = MockCloudKitTransport(state: .noICloudAccount)
        let gate = CloudRoomAccessGate(transport: transport)
        let gateState = await gate.state(for: .create)
        XCTAssertEqual(gateState, .noICloudAccount(.signInToICloud))

        let store = CloudProfileProjectionStore()
        let account = try CloudAccountScope(opaqueValue: "account-a")
        let profile = try RoomLocalProfileScope(opaqueValue: "profile-a")
        let projection = try RoomProfileProjection(opaqueProfileID: "room-profile-a", nickname: "A", avatarStyle: .spark, language: "ko")
        await store.save(projection, for: profile, account: account)
        let stored = await store.projection(for: profile, account: account)
        XCTAssertEqual(stored, projection)
        await store.clear(profile: profile, account: account)
        let cleared = await store.projection(for: profile, account: account)
        XCTAssertNil(cleared)

        let reportTransport = MockCloudKitTransport(reportPermission: false)
        let report = try SRReportIntakeRecord(opaqueReportID: "report-1", roomID: RoomID(), memberID: RoomMemberID(), reason: .safety, coarseDay: 0, appVersion: "v2")
        await XCTAssertThrowsErrorAsync(try await reportTransport.writePublicReport(report)) { error in
            XCTAssertEqual(error as? CloudDataError, .reportIntakeNotPermitted)
        }
    }

    func testCreateChallengeAndTransitionFailureOrderingIsRecoverable() async throws {
        let (room, host) = try makeRoom()
        let account = try CloudAccountScope(opaqueValue: "account-atomicity")
        let transport = MockCloudKitTransport()
        let local = MockRoomRepository()
        let outbound = CloudOutboundQueue()
        let repository = CloudKitRoomRepository(local: local, transport: transport, account: account, outbound: outbound)

        await transport.failNext(.retryable)
        await XCTAssertThrowsErrorAsync(try await repository.create(room, quota: try RoomQuota(isPro: false, activeRooms: 0))) { error in
            XCTAssertEqual(error as? CloudDataError, .retryable)
        }
        let afterFailedCreate = try await local.rooms()
        XCTAssertTrue(afterFailedCreate.isEmpty)

        _ = try await repository.create(room, quota: try RoomQuota(isPro: false, activeRooms: 0))
        let challenge = try makeChallenge(roomID: room.id, state: .scheduled)
        await transport.failNext(.retryable)
        await XCTAssertThrowsErrorAsync(try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)) { error in
            XCTAssertEqual(error as? CloudDataError, .retryable)
        }
        let afterFailedSave = try await local.challenge(roomID: room.id)
        XCTAssertNil(afterFailedSave)

        _ = try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)
        await transport.failNext(.retryable)
        let active = try await repository.transitionChallenge(roomID: room.id, to: .active, by: host.id)
        XCTAssertEqual(active.state, .active)
        let activeLocal = try await local.challenge(roomID: room.id)
        XCTAssertEqual(activeLocal?.state, .active)
        let retryOperations = await outbound.pending(account: account)
        XCTAssertEqual(retryOperations.count, 1)
        guard case .shared(_, _, let queuedAccount, let expected?) = try XCTUnwrap(retryOperations.first) else {
            return XCTFail("expected typed shared retry")
        }
        XCTAssertEqual(queuedAccount, account)
        XCTAssertFalse(expected.opaqueValue.isEmpty)

        await outbound.clear(account: account)
        await transport.failNext(.conflict(try CloudRecordVersion(opaqueValue: "server-current")))
        await XCTAssertThrowsErrorAsync(try await repository.transitionChallenge(roomID: room.id, to: .completed, by: host.id)) { error in
            guard case .conflict = error as? CloudDataError else { return XCTFail("expected conflict") }
        }
        let reconciled = try await local.challenge(roomID: room.id)
        XCTAssertEqual(reconciled?.state, .active)
        let conflictOperations = await outbound.pending(account: account)
        XCTAssertTrue(conflictOperations.isEmpty)

        await outbound.clear(account: account)
        await transport.failNext(.writerDenied)
        await XCTAssertThrowsErrorAsync(try await repository.transitionChallenge(roomID: room.id, to: .completed, by: host.id)) { error in
            XCTAssertEqual(error as? CloudDataError, .writerDenied)
        }
        let rolledBack = try await local.challenge(roomID: room.id)
        XCTAssertEqual(rolledBack?.state, .active)
        let rollbackOperations = await outbound.pending(account: account)
        XCTAssertTrue(rollbackOperations.isEmpty)
    }

    func testQueueCapacityIsExplicitAndTransitionRollsBackWhenRetryCannotBeRetained() async throws {
        let (room, host) = try makeRoom()
        let account = try CloudAccountScope(opaqueValue: "account-queue-boundary")
        let zone = try AcceptedShareZoneReference(opaqueHandle: "queue-zone")
        let record = CloudTypedRecord.roomMember(SRRoomMemberRecord(roomID: room.id, member: host))
        let queue = CloudOutboundQueue()
        for index in 0..<64 {
            let expected = try CloudRecordVersion(opaqueValue: "queue-version-\(index)")
            try await queue.enqueue(.shared(records: [record], zone: zone, account: account, expected: expected))
        }
        let fullQueue = await queue.pending(account: account)
        XCTAssertEqual(fullQueue.count, 64)
        let overflow = try CloudRecordVersion(opaqueValue: "queue-version-overflow")
        await XCTAssertThrowsErrorAsync(try await queue.enqueue(.shared(records: [record], zone: zone, account: account, expected: overflow))) { error in
            XCTAssertEqual(error as? CloudDataError, .queueCapacityExceeded)
        }

        let transport = MockCloudKitTransport()
        let local = MockRoomRepository(rooms: [room])
        let zones = AcceptedShareZoneStore()
        await zones.save(zone, roomID: room.id, account: account)
        let repository = CloudKitRoomRepository(local: local, transport: transport, account: account, zones: zones, outbound: queue)
        let challenge = try makeChallenge(roomID: room.id, state: .scheduled)
        _ = try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)
        await transport.failNext(.retryable)
        await XCTAssertThrowsErrorAsync(try await repository.transitionChallenge(roomID: room.id, to: .active, by: host.id)) { error in
            XCTAssertEqual(error as? CloudDataError, .queueCapacityExceeded)
        }
        let rolledBack = try await local.challenge(roomID: room.id)
        XCTAssertEqual(rolledBack?.state, .scheduled)
        let fullQueueAfterRollback = await queue.pending(account: account)
        XCTAssertEqual(fullQueueAfterRollback.count, 64)
    }

    func testInvitationAndJoinFailuresRollbackBeforeAnyRestartCanObserveLocalOnlyMembership() async throws {
        let (room, host) = try makeRoom()
        let account = try CloudAccountScope(opaqueValue: "account-membership")
        let acceptedZone = try AcceptedShareZoneReference(opaqueHandle: "membership-zone")
        let invitation = try RoomInvitation(opaqueInvitationID: "membership-invite", roomID: room.id, hostMemberID: host.id, title: room.title, expiresAtTick: 2)

        let acceptTransport = MockCloudKitTransport()
        let acceptLocal = MockRoomRepository(rooms: [room])
        let acceptQueue = CloudOutboundQueue()
        let acceptRepository = CloudKitRoomRepository(local: acceptLocal, transport: acceptTransport, account: account, outbound: acceptQueue)
        let invitedMember = try makeMember(name: "Invited")
        await acceptTransport.failNext(.retryable)
        await XCTAssertThrowsErrorAsync(try await acceptRepository.acceptInvitation(invitation, member: invitedMember, acceptedZone: acceptedZone)) { error in
            XCTAssertEqual(error as? CloudDataError, .retryable)
        }
        let restartedRepository = CloudKitRoomRepository(local: acceptLocal, transport: MockCloudKitTransport(), account: account)
        let afterRestart = try await restartedRepository.rooms()
        XCTAssertFalse(afterRestart.first?.members.contains(where: { $0.id == invitedMember.id }) ?? true)
        let acceptedOperations = await acceptQueue.pending(account: account)
        XCTAssertTrue(acceptedOperations.isEmpty)

        let joinTransport = MockCloudKitTransport()
        let joinLocal = MockRoomRepository(rooms: [room])
        let joinQueue = CloudOutboundQueue()
        let zones = AcceptedShareZoneStore()
        await zones.save(acceptedZone, roomID: room.id, account: account)
        let joinRepository = CloudKitRoomRepository(local: joinLocal, transport: joinTransport, account: account, zones: zones, outbound: joinQueue)
        let joiningMember = try makeMember(name: "Joining")
        await joinTransport.failNext(.writerDenied)
        await XCTAssertThrowsErrorAsync(try await joinRepository.join(roomID: room.id, member: joiningMember)) { error in
            XCTAssertEqual(error as? CloudDataError, .writerDenied)
        }
        let afterRejectedJoin = try await joinLocal.rooms()
        XCTAssertFalse(afterRejectedJoin.first?.members.contains(where: { $0.id == joiningMember.id }) ?? true)
        let rejectedJoinOperations = await joinQueue.pending(account: account)
        XCTAssertTrue(rejectedJoinOperations.isEmpty)
    }

    func testInvitationReservationRejectsSameRoomMutationUntilSuspendedRemoteFailureRollsBack() async throws {
        let (room, host) = try makeRoom()
        let account = try CloudAccountScope(opaqueValue: "account-reserved-invitation")
        let acceptedZone = try AcceptedShareZoneReference(opaqueHandle: "reserved-invitation-zone")
        let invitation = try RoomInvitation(opaqueInvitationID: "reserved-invitation", roomID: room.id, hostMemberID: host.id, title: room.title, expiresAtTick: 2)
        let local = MockRoomRepository(rooms: [room])
        let transport = SuspendingCloudKitTransport()
        let repository = CloudKitRoomRepository(local: local, transport: transport, account: account)
        let invited = try makeMember(name: "Invited")
        let competing = try makeMember(name: "Competing")

        await transport.suspendNextSharedSave(throwing: .retryable)
        let acceptance = Task { try await repository.acceptInvitation(invitation, member: invited, acceptedZone: acceptedZone) }
        await transport.waitUntilSharedSaveStarts()

        await XCTAssertThrowsErrorAsync(try await local.join(roomID: room.id, member: competing)) { error in
            XCTAssertEqual(error as? RoomDataError, .roomMutationReserved)
        }

        await transport.resumeSharedSave()
        await XCTAssertThrowsErrorAsync(try await acceptance.value) { error in
            XCTAssertEqual(error as? CloudDataError, .retryable)
        }
        let rolledBack = try await local.rooms()
        XCTAssertFalse(rolledBack.first?.members.contains(where: { $0.id == invited.id }) ?? true)
        _ = try await local.join(roomID: room.id, member: competing)
    }

    func testChallengeSaveReservationIsRoomScopedAcrossSuspendedRemoteCommit() async throws {
        let (firstRoom, firstHost) = try makeRoom()
        let (secondRoom, secondHost) = try makeRoom()
        let account = try CloudAccountScope(opaqueValue: "account-reserved-challenge")
        let zone = try AcceptedShareZoneReference(opaqueHandle: "reserved-challenge-zone")
        let zones = AcceptedShareZoneStore()
        await zones.save(zone, roomID: firstRoom.id, account: account)
        let local = MockRoomRepository(rooms: [firstRoom, secondRoom])
        let transport = SuspendingCloudKitTransport()
        let repository = CloudKitRoomRepository(local: local, transport: transport, account: account, zones: zones)
        let challenge = try makeChallenge(roomID: firstRoom.id, state: .scheduled)
        let firstCompetingMember = try makeMember(name: "First competing")
        let secondCompetingMember = try makeMember(name: "Second competing")

        await transport.suspendNextSharedSave()
        let save = Task { try await repository.saveChallenge(challenge, by: firstHost.id, expected: firstRoom.revision) }
        await transport.waitUntilSharedSaveStarts()

        await XCTAssertThrowsErrorAsync(try await local.join(roomID: firstRoom.id, member: firstCompetingMember)) { error in
            XCTAssertEqual(error as? RoomDataError, .roomMutationReserved)
        }
        _ = try await local.join(roomID: secondRoom.id, member: secondCompetingMember)

        await transport.resumeSharedSave()
        _ = try await save.value
        let savedChallenge = try await local.challenge(roomID: firstRoom.id)
        XCTAssertEqual(savedChallenge?.id, challenge.id)
        let roomsAfterSave = try await local.rooms()
        XCTAssertEqual(roomsAfterSave.first(where: { $0.id == secondRoom.id })?.members.count, 2)
        XCTAssertEqual(secondHost.role, .host)
    }

    func testTransitionReservationQueuesWithOriginalVersionAndRemoteSuccessLocalFailureRecoversDeterministically() async throws {
        let (room, host) = try makeRoom()
        let account = try CloudAccountScope(opaqueValue: "account-reserved-transition")
        let zone = try AcceptedShareZoneReference(opaqueHandle: "reserved-transition-zone")
        let zones = AcceptedShareZoneStore()
        let versions = CloudChallengeVersionStore()
        let outbound = CloudOutboundQueue()
        await zones.save(zone, roomID: room.id, account: account)
        let local = MockRoomRepository(rooms: [room])
        let transport = SuspendingCloudKitTransport()
        let repository = CloudKitRoomRepository(local: local, transport: transport, account: account, zones: zones, outbound: outbound, challengeVersions: versions)
        let challenge = try makeChallenge(roomID: room.id, state: .scheduled)
        let key = CloudChallengeVersionKey(account: account, zone: zone, roomID: room.id, challengeID: challenge.id)

        await local.failNextLeasedChallengeSave(.invalidChallenge)
        await XCTAssertThrowsErrorAsync(try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)) { error in
            XCTAssertEqual(error as? RoomDataError, .invalidChallenge)
        }
        let pendingRecovery = await repository.transactionRecovery(roomID: room.id)
        XCTAssertEqual(pendingRecovery, .remoteChallengeSaveAwaitingLocalCommit(challenge.id))
        let missingChallenge = try await local.challenge(roomID: room.id)
        XCTAssertNil(missingChallenge)
        let missingVersion = await versions.version(for: key)
        XCTAssertNil(missingVersion)

        _ = try await repository.recoverPendingChallengeSave(roomID: room.id)
        let recoveredVersion = await versions.version(for: key)
        let initialVersion = try XCTUnwrap(recoveredVersion)
        let recoveredChallenge = try await local.challenge(roomID: room.id)
        XCTAssertEqual(recoveredChallenge?.state, .scheduled)

        await transport.suspendNextSharedSave(throwing: .retryable)
        let transition = Task { try await repository.transitionChallenge(roomID: room.id, to: .active, by: host.id) }
        await transport.waitUntilSharedSaveStarts()
        await XCTAssertThrowsErrorAsync(try await local.archive(roomID: room.id, by: host.id)) { error in
            XCTAssertEqual(error as? RoomDataError, .roomMutationReserved)
        }
        await transport.resumeSharedSave()
        let transitionedChallenge = try await transition.value
        XCTAssertEqual(transitionedChallenge.state, .active)
        let versionAfterRetryableTransition = await versions.version(for: key)
        XCTAssertEqual(versionAfterRetryableTransition, initialVersion)
        let queuedOperations = await outbound.pending(account: account)
        guard case .shared(_, _, _, let queuedExpected?) = try XCTUnwrap(queuedOperations.first) else {
            return XCTFail("expected queued transition")
        }
        XCTAssertEqual(queuedExpected, initialVersion)

        try await repository.flush(account: account)
        let versionAfterFlush = await versions.version(for: key)
        XCTAssertNotEqual(versionAfterFlush, initialVersion)
    }

    func testResultPublishingReservationAndRemoteSuccessLocalFailureHaveDeterministicRecovery() async throws {
        let (room, host) = try makeRoom()
        let challenge = try makeChallenge(roomID: room.id, state: .active)
        let account = try CloudAccountScope(opaqueValue: "account-result-reservation")
        let zone = try AcceptedShareZoneReference(opaqueHandle: "result-reservation-zone")
        let context = ResultPublishContext(account: account, localProfile: try RoomLocalProfileScope(opaqueValue: "profile-result-reservation"), roomID: room.id, acceptedZone: zone, challengeID: challenge.id, memberID: host.id)
        let local = MockRoomRepository(rooms: [room], challenges: [challenge])
        let transport = SuspendingCloudKitTransport()
        let repository = CloudResultPublishingRepository(local: local, transport: transport)
        let policy = PublishedResultPolicy()
        let first = try policy.approve(roomID: room.id, normalizedArtwork: try makePath(), completionBand: .completed, revealState: .revealed, message: "first", userExplicitlyApproved: true)
        let second = try policy.approve(roomID: room.id, normalizedArtwork: try makePath(), completionBand: .completed, revealState: .revealed, message: "second", userExplicitlyApproved: true)

        await transport.suspendNextSharedSave()
        let publish = Task { try await repository.publish(first, context: context) }
        await transport.waitUntilSharedSaveStarts()
        await XCTAssertThrowsErrorAsync(try await local.archive(roomID: room.id, by: host.id)) { error in
            XCTAssertEqual(error as? RoomDataError, .roomMutationReserved)
        }
        await transport.resumeSharedSave()
        let firstPublished = try await publish.value
        XCTAssertEqual(firstPublished.opaqueResultID, first.result.id.opaqueValue)

        await local.failNextLeasedPublishedResult(.invalidResult)
        await XCTAssertThrowsErrorAsync(try await repository.publish(second, context: context)) { error in
            XCTAssertEqual(error as? RoomDataError, .invalidResult)
        }
        let pendingResultRecovery = await repository.transactionRecovery(resultID: second.result.id, context: context)
        XCTAssertEqual(pendingResultRecovery, .remoteResultAwaitingLocalCommit(second.result.id))
        let visibleResultsBeforeRecovery = try await local.visibleResults(roomID: room.id, for: host.id)
        XCTAssertEqual(visibleResultsBeforeRecovery.count, 1)
        let savesBeforeRecovery = await transport.sharedSaveCount()
        XCTAssertEqual(savesBeforeRecovery, 2)

        let recovered = try await repository.recoverPendingLocalCommit(resultID: second.result.id, context: context)
        XCTAssertEqual(recovered.opaqueResultID, second.result.id.opaqueValue)
        let clearedResultRecovery = await repository.transactionRecovery(resultID: second.result.id, context: context)
        XCTAssertNil(clearedResultRecovery)
        let visibleResultsAfterRecovery = try await local.visibleResults(roomID: room.id, for: host.id)
        XCTAssertEqual(visibleResultsAfterRecovery.count, 2)
        let savesAfterRecovery = await transport.sharedSaveCount()
        XCTAssertEqual(savesAfterRecovery, 2)
    }

    func testResultPendingLocalCommitBlocksOnlyItsAccountProfileAndRoomUntilExactResume() async throws {
        let (firstRoom, firstHost) = try makeRoom()
        let (secondRoom, secondHost) = try makeRoom()
        let firstChallenge = try makeChallenge(roomID: firstRoom.id, state: .active)
        let secondChallenge = try makeChallenge(roomID: secondRoom.id, state: .active)
        let account = try CloudAccountScope(opaqueValue: "account-result-scope")
        let primaryProfile = try RoomLocalProfileScope(opaqueValue: "profile-result-primary")
        let secondaryProfile = try RoomLocalProfileScope(opaqueValue: "profile-result-secondary")
        let firstZone = try AcceptedShareZoneReference(opaqueHandle: "result-scope-zone-first")
        let secondZone = try AcceptedShareZoneReference(opaqueHandle: "result-scope-zone-second")
        let firstContext = ResultPublishContext(account: account, localProfile: primaryProfile, roomID: firstRoom.id, acceptedZone: firstZone, challengeID: firstChallenge.id, memberID: firstHost.id)
        let secondRoomContext = ResultPublishContext(account: account, localProfile: primaryProfile, roomID: secondRoom.id, acceptedZone: secondZone, challengeID: secondChallenge.id, memberID: secondHost.id)
        let otherProfileContext = ResultPublishContext(account: account, localProfile: secondaryProfile, roomID: firstRoom.id, acceptedZone: firstZone, challengeID: firstChallenge.id, memberID: firstHost.id)
        let local = MockRoomRepository(rooms: [firstRoom, secondRoom], challenges: [firstChallenge, secondChallenge])
        let transport = SuspendingCloudKitTransport()
        let repository = CloudResultPublishingRepository(local: local, transport: transport)
        let policy = PublishedResultPolicy()
        let pending = try policy.approve(roomID: firstRoom.id, normalizedArtwork: try makePath(), completionBand: .completed, revealState: .revealed, message: "pending", userExplicitlyApproved: true)
        let blocked = try policy.approve(roomID: firstRoom.id, normalizedArtwork: try makePath(), completionBand: .completed, revealState: .revealed, message: "blocked", userExplicitlyApproved: true)
        let otherRoom = try policy.approve(roomID: secondRoom.id, normalizedArtwork: try makePath(), completionBand: .completed, revealState: .revealed, message: "other room", userExplicitlyApproved: true)
        let otherProfile = try policy.approve(roomID: firstRoom.id, normalizedArtwork: try makePath(), completionBand: .completed, revealState: .revealed, message: "other profile", userExplicitlyApproved: true)
        let afterResume = try policy.approve(roomID: firstRoom.id, normalizedArtwork: try makePath(), completionBand: .completed, revealState: .revealed, message: "after resume", userExplicitlyApproved: true)

        await local.failNextLeasedPublishedResult(.invalidResult)
        await XCTAssertThrowsErrorAsync(try await repository.publish(pending, context: firstContext)) { error in
            XCTAssertEqual(error as? RoomDataError, .invalidResult)
        }
        let pendingScopeRecovery = await repository.transactionRecovery(resultID: pending.result.id, context: firstContext)
        XCTAssertEqual(pendingScopeRecovery, .remoteResultAwaitingLocalCommit(pending.result.id))
        let savesAfterPending = await transport.sharedSaveCount()
        XCTAssertEqual(savesAfterPending, 1)

        await XCTAssertThrowsErrorAsync(try await repository.publish(blocked, context: firstContext)) { error in
            XCTAssertEqual(error as? CloudDataError, .migrationRequired)
        }
        let savesAfterBlocked = await transport.sharedSaveCount()
        XCTAssertEqual(savesAfterBlocked, 1)

        _ = try await repository.publish(otherRoom, context: secondRoomContext)
        _ = try await repository.publish(otherProfile, context: otherProfileContext)
        let savesAfterIsolatedPublishes = await transport.sharedSaveCount()
        XCTAssertEqual(savesAfterIsolatedPublishes, 3)

        let resumed = try await repository.resume(pending, context: firstContext)
        XCTAssertEqual(resumed.opaqueResultID, pending.result.id.opaqueValue)
        let clearedScopeRecovery = await repository.transactionRecovery(resultID: pending.result.id, context: firstContext)
        XCTAssertNil(clearedScopeRecovery)
        let savesAfterResume = await transport.sharedSaveCount()
        XCTAssertEqual(savesAfterResume, 3)

        _ = try await repository.publish(afterResume, context: firstContext)
        let savesAfterClearedScope = await transport.sharedSaveCount()
        XCTAssertEqual(savesAfterClearedScope, 4)
    }

    func testQueuedChallengeOperationBlocksTokenReuseUntilExactSuccessfulReplay() async throws {
        let (room, host) = try makeRoom()
        let account = try CloudAccountScope(opaqueValue: "account-queued-challenge")
        let zone = try AcceptedShareZoneReference(opaqueHandle: "queued-challenge-zone")
        let zones = AcceptedShareZoneStore()
        let versions = CloudChallengeVersionStore()
        let outbound = CloudOutboundQueue()
        await zones.save(zone, roomID: room.id, account: account)
        let local = MockRoomRepository(rooms: [room])
        let transport = SuspendingCloudKitTransport()
        let repository = CloudKitRoomRepository(local: local, transport: transport, account: account, zones: zones, outbound: outbound, challengeVersions: versions)
        let challenge = try makeChallenge(roomID: room.id, state: .scheduled)
        let key = CloudChallengeVersionKey(account: account, zone: zone, roomID: room.id, challengeID: challenge.id)

        _ = try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)
        let storedVersion0 = await versions.version(for: key)
        let version0 = try XCTUnwrap(storedVersion0)
        await transport.suspendNextSharedSave(throwing: .retryable)
        let activation = Task { try await repository.transitionChallenge(roomID: room.id, to: .active, by: host.id) }
        await transport.waitUntilSharedSaveStarts()
        await transport.resumeSharedSave()
        let activatedChallenge = try await activation.value
        XCTAssertEqual(activatedChallenge.state, .active)
        let pendingAfterRetryableActivation = await outbound.pendingSharedChallengeOperations(account: account, zone: zone, roomID: room.id, challengeID: challenge.id)
        XCTAssertEqual(pendingAfterRetryableActivation.count, 1)

        await XCTAssertThrowsErrorAsync(try await repository.transitionChallenge(roomID: room.id, to: .completed, by: host.id)) { error in
            XCTAssertEqual(error as? CloudDataError, .migrationRequired)
        }
        await XCTAssertThrowsErrorAsync(try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)) { error in
            XCTAssertEqual(error as? CloudDataError, .migrationRequired)
        }
        let savesAfterBlockedChallengeWrites = await transport.sharedSaveCount()
        XCTAssertEqual(savesAfterBlockedChallengeWrites, 2)
        let pendingAfterBlockedChallengeWrites = await outbound.pendingSharedChallengeOperations(account: account, zone: zone, roomID: room.id, challengeID: challenge.id)
        XCTAssertEqual(pendingAfterBlockedChallengeWrites.count, 1)
        let versionAfterBlockedChallengeWrites = await versions.version(for: key)
        XCTAssertEqual(versionAfterBlockedChallengeWrites, version0)

        await transport.suspendNextSharedSave(throwing: .conflict(try CloudRecordVersion(opaqueValue: "queued-conflict")))
        let failedFlush = Task { try await repository.flush(account: account) }
        await transport.waitUntilSharedSaveStarts()
        await transport.resumeSharedSave()
        await XCTAssertThrowsErrorAsync(try await failedFlush.value) { error in
            guard case .conflict = error as? CloudDataError else { return XCTFail("expected queued replay conflict") }
        }
        let pendingAfterFailedFlush = await outbound.pendingSharedChallengeOperations(account: account, zone: zone, roomID: room.id, challengeID: challenge.id)
        XCTAssertEqual(pendingAfterFailedFlush.count, 1)
        let versionAfterFailedFlush = await versions.version(for: key)
        XCTAssertEqual(versionAfterFailedFlush, version0)

        try await repository.flush(account: account)
        let storedVersion1 = await versions.version(for: key)
        let version1 = try XCTUnwrap(storedVersion1)
        XCTAssertNotEqual(version1, version0)
        let pendingAfterSuccessfulFlush = await outbound.pendingSharedChallengeOperations(account: account, zone: zone, roomID: room.id, challengeID: challenge.id)
        XCTAssertTrue(pendingAfterSuccessfulFlush.isEmpty)

        _ = try await repository.transitionChallenge(roomID: room.id, to: .completed, by: host.id)
        let expectedVersions = await transport.sharedSaveExpectedVersions()
        XCTAssertEqual(expectedVersions.last ?? nil, version1)
    }

    #if canImport(CloudKit)
    func testAppleTransportUsesInjectedSeamsExactZonesAndTypedMapping() async throws {
        #if targetEnvironment(simulator)
        throw XCTSkip("CKContainer construction requires the CloudKit entitlement unavailable to the simulator unit-test runner")
        #endif
        let configuration = try CloudDataConfiguration(containerLabel: "iCloud.io.shaperoom.tests")
        let container = CKContainer(identifier: configuration.containerLabel)
        let gateway = AppleCloudKitGatewaySpy(container: container)
        let acceptedZones = AppleCloudKitAcceptedZoneRegistry()
        let transport = AppleCloudKitTransport(configuration: configuration, container: container, acceptedZones: acceptedZones, gateway: gateway)
        let initial = await gateway.snapshot()
        XCTAssertEqual(initial.accountChecks + initial.zoneSaves + initial.atomicWriteCount + initial.writeCount, 0)

        let (room, _) = try makeRoom()
        let records = try CloudRecordMapper().records(for: room)
        let root = try XCTUnwrap(records.compactMap { if case .room(let value) = $0 { value } else { nil } }.first)
        let host = records.compactMap { if case .roomMember(let value) = $0 { value } else { nil } }
        let created = try await transport.createRoomAndShare(root, hostMembers: host)
        let afterCreate = await gateway.snapshot()
        XCTAssertEqual(afterCreate.zoneSaves, 1)
        XCTAssertEqual(afterCreate.atomicWriteCount, 1)
        let createWrite = try XCTUnwrap(afterCreate.atomicWrites.first)
        XCTAssertEqual(createWrite.database, "private")
        XCTAssertEqual(createWrite.records.count, 3)
        let rootWrite = try XCTUnwrap(createWrite.records.first { $0.recordType == CloudRecordType.room.rawValue })
        XCTAssertEqual(rootWrite.zoneName, "ShapeRoomV2")
        XCTAssertEqual(rootWrite.fields, CloudRecordSchema.fieldNames(for: .room).sorted())
        let memberWrite = try XCTUnwrap(createWrite.records.first { $0.recordType == CloudRecordType.roomMember.rawValue })
        XCTAssertEqual(memberWrite.fields, CloudRecordSchema.fieldNames(for: .roomMember).sorted())

        let member = SRRoomMemberRecord(roomID: room.id, member: try makeMember(name: "Versioned"))
        let firstRevision = try await transport.saveShared([.roomMember(member)], in: created.hostZone, expected: nil)
        let afterHostSave = await gateway.snapshot()
        XCTAssertEqual(afterHostSave.atomicWrites.last?.database, "private")
        XCTAssertEqual(afterHostSave.atomicWrites.last?.records.first?.zoneName, "ShapeRoomV2")
        XCTAssertNil(afterHostSave.atomicWrites.last?.records.first?.expectedChangeTag)

        let secondRevision = try await transport.saveShared([.roomMember(member)], in: created.hostZone, expected: firstRevision)
        XCTAssertNotEqual(firstRevision, secondRevision)
        let afterMatchingRevision = await gateway.snapshot()
        XCTAssertEqual(afterMatchingRevision.atomicWrites.last?.records.first?.expectedChangeTag, "server-tag-2")
        await XCTAssertThrowsErrorAsync(try await transport.saveShared([.roomMember(member)], in: created.hostZone, expected: firstRevision)) { error in
            guard case .conflict = error as? CloudDataError else { return XCTFail("expected optimistic concurrency conflict") }
        }

        let participantZone = CKRecordZone.ID(zoneName: "accepted-zone", ownerName: "participant-owner")
        let participantReference = try AcceptedShareZoneReference(opaqueHandle: "accepted-zone-1")
        await transport.registerAcceptedZone(participantZone, for: participantReference)
        _ = try await transport.saveShared([.roomMember(member)], in: participantReference, expected: nil)
        let afterParticipantSave = await gateway.snapshot()
        XCTAssertEqual(afterParticipantSave.atomicWrites.last?.database, "shared")
        XCTAssertEqual(afterParticipantSave.atomicWrites.last?.records.first?.zoneName, "accepted-zone")

        let unknown = try AcceptedShareZoneReference(opaqueHandle: "unknown-zone")
        await XCTAssertThrowsErrorAsync(try await transport.saveShared([.roomMember(member)], in: unknown, expected: nil)) { error in
            XCTAssertEqual(error as? CloudDataError, .acceptedZoneRequired)
        }
    }

    func testAppleRepositoryChallengeVersionsUseAuthoritativeTagsForTransitionRetryAndConflict() async throws {
        #if targetEnvironment(simulator)
        throw XCTSkip("CKContainer construction requires the CloudKit entitlement unavailable to the simulator unit-test runner")
        #endif
        let configuration = try CloudDataConfiguration(containerLabel: "iCloud.io.shaperoom.tests")
        let container = CKContainer(identifier: configuration.containerLabel)
        let gateway = AppleCloudKitGatewaySpy(container: container)
        let acceptedZones = AppleCloudKitAcceptedZoneRegistry()
        let transport = AppleCloudKitTransport(configuration: configuration, container: container, acceptedZones: acceptedZones, gateway: gateway)
        let account = try CloudAccountScope(opaqueValue: "account-authoritative-versions")
        let local = MockRoomRepository()
        let outbound = CloudOutboundQueue()
        let versions = CloudChallengeVersionStore()
        let zones = AcceptedShareZoneStore()
        let repository = CloudKitRoomRepository(local: local, transport: transport, account: account, zones: zones, outbound: outbound, challengeVersions: versions)
        let (room, host) = try makeRoom()
        _ = try await repository.create(room, quota: try RoomQuota(isPro: false, activeRooms: 0))

        let challenge = try makeChallenge(roomID: room.id, state: .scheduled)
        let storedZone = await zones.zone(roomID: room.id, account: account)
        let challengeZone = try XCTUnwrap(storedZone)
        let key = CloudChallengeVersionKey(account: account, zone: challengeZone, roomID: room.id, challengeID: challenge.id)
        _ = try await repository.saveChallenge(challenge, by: host.id, expected: room.revision)
        let scheduledVersion = await versions.version(for: key)
        XCTAssertNotNil(scheduledVersion)
        let afterScheduled = await gateway.snapshot()
        let scheduledWrite = try XCTUnwrap(afterScheduled.atomicWrites.last)
        XCTAssertTrue(scheduledWrite.records.allSatisfy { $0.expectedChangeTag == nil })

        let active = try await repository.transitionChallenge(roomID: room.id, to: .active, by: host.id)
        XCTAssertEqual(active.state, .active)
        let activeVersion = await versions.version(for: key)
        XCTAssertNotNil(activeVersion)
        XCTAssertNotEqual(scheduledVersion, activeVersion)
        let afterActive = await gateway.snapshot()
        let activeWrite = try XCTUnwrap(afterActive.atomicWrites.last)
        XCTAssertTrue(activeWrite.records.allSatisfy { $0.expectedChangeTag == "server-tag-2" })

        await gateway.failNextAtomicSaveWithNetworkUnavailable()
        let completed = try await repository.transitionChallenge(roomID: room.id, to: .completed, by: host.id)
        XCTAssertEqual(completed.state, .completed)
        let queued = await outbound.pending(account: account)
        guard case .shared(_, _, _, let queuedExpected?) = try XCTUnwrap(queued.first) else {
            return XCTFail("expected a typed challenge retry")
        }
        XCTAssertEqual(queuedExpected, activeVersion)
        try await repository.flush(account: account)
        let completedVersion = await versions.version(for: key)
        XCTAssertNotNil(completedVersion)
        XCTAssertNotEqual(completedVersion, activeVersion)
        let afterRetry = await gateway.snapshot()
        let retriedWrite = try XCTUnwrap(afterRetry.atomicWrites.last)
        XCTAssertTrue(retriedWrite.records.allSatisfy { $0.expectedChangeTag == "server-tag-3" })

        let localCompletedCandidate = try await local.challenge(roomID: room.id)
        let locallyCompleted = try XCTUnwrap(localCompletedCandidate)
        let externalRecords = try CloudRecordMapper().records(for: locallyCompleted)
        _ = try await transport.saveShared(externalRecords, in: challengeZone, expected: completedVersion)
        await XCTAssertThrowsErrorAsync(try await repository.transitionChallenge(roomID: room.id, to: .revealed, by: host.id)) { error in
            guard case .conflict = error as? CloudDataError else { return XCTFail("expected authoritative conflict") }
        }
        let afterConflict = try await local.challenge(roomID: room.id)
        XCTAssertEqual(afterConflict?.state, .completed)
        let pendingAfterConflict = await outbound.pending(account: account)
        XCTAssertTrue(pendingAfterConflict.isEmpty)
        let cachedAfterConflict = await versions.version(for: key)
        XCTAssertEqual(cachedAfterConflict, completedVersion)
    }

    func testAppleTransportPublicRecordsRequireExactIncomingKeys() async throws {
        #if targetEnvironment(simulator)
        throw XCTSkip("CKContainer construction requires the CloudKit entitlement unavailable to the simulator unit-test runner")
        #endif
        let configuration = try CloudDataConfiguration(containerLabel: "iCloud.io.shaperoom.tests")
        let container = CKContainer(identifier: configuration.containerLabel)
        let gateway = AppleCloudKitGatewaySpy(container: container)
        let transport = AppleCloudKitTransport(configuration: configuration, container: container, gateway: gateway)

        let valid = CKRecord(recordType: CloudRecordType.featureFlag.rawValue)
        valid["schemaVersion"] = CloudRecordSchema.schemaVersion as NSNumber
        valid["version"] = 1 as NSNumber
        valid["enabled"] = true as NSNumber
        await gateway.setFetchedRecords([valid])
        let publicRecords = try await transport.readPublic(.featureFlag)
        XCTAssertEqual(publicRecords, [.featureFlag(version: 1, enabled: true)])

        let invalid = CKRecord(recordType: CloudRecordType.featureFlag.rawValue)
        invalid["schemaVersion"] = CloudRecordSchema.schemaVersion as NSNumber
        invalid["version"] = 1 as NSNumber
        invalid["enabled"] = true as NSNumber
        invalid["payload"] = "prohibited" as NSString
        await gateway.setFetchedRecords([invalid])
        await XCTAssertThrowsErrorAsync(try await transport.readPublic(.featureFlag)) { error in
            XCTAssertEqual(error as? CloudDataError, .invalidRecord)
        }
    }
    #endif

    private func makeRoom() throws -> (PrivateRoom, RoomMember) {
        let host = try makeMember(name: "Host", role: .host)
        return (try PrivateRoom(id: RoomID(), title: "Cloud room", hostID: host.id, members: [host]), host)
    }

    private func makeMember(name: String, role: RoomMembershipRole = .member) throws -> RoomMember {
        let id = RoomMemberID()
        return RoomMember(id: id, projection: try RoomProfileProjection(opaqueProfileID: "profile-\(id.rawValue.uuidString)", nickname: name, avatarStyle: .orbit, language: "en"), role: role)
    }

    private func makeChallenge(roomID: RoomID, state: RoomChallengeState) throws -> RoomChallenge {
        try RoomChallenge(id: ChallengeID(), roomID: roomID, shapeSpec: try ShapeSpec(id: ShapeID(), template: .heart, origin: .template, normalizedPath: makePath()), state: state, revealMode: .immediate, guestRoutePass: .notGranted)
    }

    private func makePath() throws -> NormalizedPath {
        try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])])
    }
}

private func XCTAssertThrowsErrorAsync<T>(_ expression: @autoclosure () async throws -> T, _ verify: (Error) -> Void) async {
    do { _ = try await expression(); XCTFail("Expected error") }
    catch { verify(error) }
}

private actor SuspendingCloudKitTransport: CloudKitTransport {
    private var shouldSuspendSharedSave = false
    private var pendingSharedSaveError: CloudDataError?
    private var sharedSaveStarted = false
    private var sharedSaveStartWaiters: [CheckedContinuation<Void, Never>] = []
    private var sharedSaveResumeContinuation: CheckedContinuation<Void, Never>?
    private var sharedSaveResumeRequested = false
    private var sharedSaveCalls = 0
    private var sharedSaveExpectedValues: [CloudRecordVersion?] = []
    private var nextVersion = 0

    func suspendNextSharedSave(throwing error: CloudDataError? = nil) {
        shouldSuspendSharedSave = true
        pendingSharedSaveError = error
        sharedSaveStarted = false
        sharedSaveResumeRequested = false
    }

    func waitUntilSharedSaveStarts() async {
        guard !sharedSaveStarted else { return }
        await withCheckedContinuation { continuation in
            sharedSaveStartWaiters.append(continuation)
        }
    }

    func resumeSharedSave() {
        if let continuation = sharedSaveResumeContinuation {
            sharedSaveResumeContinuation = nil
            continuation.resume()
        } else {
            sharedSaveResumeRequested = true
        }
    }

    func sharedSaveCount() -> Int { sharedSaveCalls }
    func sharedSaveExpectedVersions() -> [CloudRecordVersion?] { sharedSaveExpectedValues }

    func accountState() -> CloudAccountState { .ready }

    func createRoomAndShare(_ root: SRRoomRecord, hostMembers: [SRRoomMemberRecord]) throws -> CreatedRoomShare {
        _ = root
        _ = hostMembers
        return CreatedRoomShare(
            share: try CloudShareReference(opaqueHandle: "suspending-share"),
            hostZone: try AcceptedShareZoneReference(opaqueHandle: "suspending-zone")
        )
    }

    func saveShared(_ records: [CloudTypedRecord], in acceptedZone: AcceptedShareZoneReference, expected: CloudRecordVersion?) async throws -> CloudRecordVersion {
        _ = records
        _ = acceptedZone
        sharedSaveCalls += 1
        sharedSaveExpectedValues.append(expected)
        if shouldSuspendSharedSave {
            shouldSuspendSharedSave = false
            sharedSaveStarted = true
            let waiters = sharedSaveStartWaiters
            sharedSaveStartWaiters.removeAll()
            for waiter in waiters { waiter.resume() }
            await withCheckedContinuation { continuation in
                if sharedSaveResumeRequested {
                    sharedSaveResumeRequested = false
                    continuation.resume()
                } else {
                    sharedSaveResumeContinuation = continuation
                }
            }
        }
        if let error = pendingSharedSaveError {
            pendingSharedSaveError = nil
            throw error
        }
        nextVersion += 1
        return try CloudRecordVersion(opaqueValue: "suspending-version-\(nextVersion)")
    }

    func fetchShared(in acceptedZone: AcceptedShareZoneReference) -> [CloudRecordDescriptor] {
        _ = acceptedZone
        return []
    }

    func savePrivateBlock(_ block: SRBlockEntryRecord) {
        _ = block
    }

    func readPublic(_ type: CloudRecordType) -> [CloudPublicRecord] {
        _ = type
        return []
    }

    func publicReportIntakePermitted() -> Bool { true }

    func writePublicReport(_ report: SRReportIntakeRecord) throws -> CloudRecordVersion {
        _ = report
        nextVersion += 1
        return try CloudRecordVersion(opaqueValue: "suspending-version-\(nextVersion)")
    }
}

#if canImport(CloudKit)
private struct AppleCloudKitWriteRecord: Equatable, Sendable {
    let recordType: String
    let zoneName: String
    let fields: [String]
    let expectedChangeTag: String?
}

private struct AppleCloudKitWrite: Equatable, Sendable {
    let database: String
    let records: [AppleCloudKitWriteRecord]
}

private struct AppleCloudKitGatewaySnapshot: Equatable, Sendable {
    let accountChecks: Int
    let zoneSaves: Int
    let atomicWrites: [AppleCloudKitWrite]
    let writeCount: Int
    var atomicWriteCount: Int { atomicWrites.count }
}

private actor AppleCloudKitGatewaySpy: AppleCloudKitOperationGateway {
    private let privateDatabase: CKDatabase
    private let sharedDatabase: CKDatabase
    private var accountChecks = 0
    private var zoneSaves = 0
    private var atomicWrites: [AppleCloudKitWrite] = []
    private var writeCount = 0
    private var nextChangeTag = 0
    private var fetchedRecords: [CKRecord] = []
    private var serverChangeTags: [String: String] = [:]
    private var failNextAtomicSaveForNetwork = false

    init(container: CKContainer) {
        self.privateDatabase = container.privateCloudDatabase
        self.sharedDatabase = container.sharedCloudDatabase
    }

    func accountStatus(in container: CKContainer) async throws -> CKAccountStatus {
        _ = container
        accountChecks += 1
        return .available
    }

    func save(zone: CKRecordZone, in database: CKDatabase) async throws {
        _ = zone
        _ = database
        zoneSaves += 1
    }

    func atomicallySave(_ records: [CKRecord], expectedChangeTags: [String: String], in database: CKDatabase) async throws -> [AppleCloudKitSavedRecord] {
        if failNextAtomicSaveForNetwork {
            failNextAtomicSaveForNetwork = false
            throw CKError(.networkUnavailable)
        }
        for record in records {
            let key = recordKey(record.recordID)
            if let current = serverChangeTags[key], expectedChangeTags[key] != current {
                throw CKError(.serverRecordChanged)
            }
            if serverChangeTags[key] == nil, expectedChangeTags[key] != nil {
                throw CKError(.serverRecordChanged)
            }
        }
        atomicWrites.append(AppleCloudKitWrite(database: placement(for: database), records: records.map { summary(for: $0, expectedChangeTags: expectedChangeTags) }))
        nextChangeTag += 1
        return records.map { record in
            let tag = "server-tag-\(nextChangeTag)"
            serverChangeTags[recordKey(record.recordID)] = tag
            return AppleCloudKitSavedRecord(identifier: recordKey(record.recordID), changeTag: tag)
        }
    }

    func save(_ records: [CKRecord], in database: CKDatabase) async throws {
        _ = records
        _ = database
        writeCount += 1
    }

    func fetch(recordTypes: [String], in zone: CKRecordZone.ID?, database: CKDatabase) async throws -> [CKRecord] {
        _ = recordTypes
        _ = zone
        _ = database
        return fetchedRecords
    }

    func setFetchedRecords(_ records: [CKRecord]) { fetchedRecords = records }
    func failNextAtomicSaveWithNetworkUnavailable() { failNextAtomicSaveForNetwork = true }

    func snapshot() -> AppleCloudKitGatewaySnapshot {
        AppleCloudKitGatewaySnapshot(accountChecks: accountChecks, zoneSaves: zoneSaves, atomicWrites: atomicWrites, writeCount: writeCount)
    }

    private func placement(for database: CKDatabase) -> String {
        if database === privateDatabase { return "private" }
        if database === sharedDatabase { return "shared" }
        return "other"
    }

    private func summary(for record: CKRecord, expectedChangeTags: [String: String]) -> AppleCloudKitWriteRecord {
        AppleCloudKitWriteRecord(recordType: record.recordType, zoneName: record.recordID.zoneID.zoneName, fields: record.allKeys().sorted(), expectedChangeTag: expectedChangeTags[recordKey(record.recordID)])
    }

    private func recordKey(_ recordID: CKRecord.ID) -> String {
        "\(recordID.zoneID.ownerName).\(recordID.zoneID.zoneName).\(recordID.recordName)"
    }
}
#endif

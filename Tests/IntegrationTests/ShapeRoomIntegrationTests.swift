import Foundation
import XCTest
import CloudData
import CompletionMatchingKit
import Domain
import PublishedResultKit
import PurchaseKit
import RoomData
import RouteCore
import WorkoutFileImportKit
import WorkoutImportKit

/// Cross-module contracts which deliberately exercise only public, production
/// boundaries.  Module-level tests own the detailed permutations; these tests
/// protect the product flows that cross storage, quota, room, privacy, and
/// import boundaries.
final class ShapeRoomIntegrationTests: XCTestCase {
    func testLocalCreatePersistsBeforeQuotaConsumption() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShapeRoomIntegration-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let fixture = try await DemoRouteFixture.heart()
        let project = try RouteProject(shapeSpec: fixture.shapeSpec, selectedCandidate: fixture.candidate)
        let routeStore = LocalRouteProjectRepository(profileScope: RouteProjectProfileScope(), storageDirectory: root)
        let entitlement = EntitlementSnapshot(state: .free, provenance: .storeKitVerified, freshness: .current)
        let quota = UsageQuotaLedger(
            profile: QuotaProfileScope("integration-create")!,
            local: InMemoryQuotaLocalStore(),
            watermark: InMemoryQuotaWatermarkStore(),
            privateStore: InMemoryPrivateQuotaStore()
        )

        let initial = await quota.snapshot(entitlement: entitlement)
        XCTAssertEqual(initial.standardRemaining, 4)
        let unpersisted = await quota.appendAfterPersistence(.notPersisted, kind: .standardProject, entitlement: entitlement)
        XCTAssertEqual(unpersisted, .notPersisted(initial))

        let persisted = try await routeStore.persist(project)
        let storedProjects = try await routeStore.projects()
        XCTAssertEqual(storedProjects, [project])
        let persistedID = try XCTUnwrap(PersistedProjectID(persisted.quotaConsumptionID.rawValue.uuidString))
        let consumed = await quota.appendAfterPersistence(.persisted(persistedID), kind: .standardProject, entitlement: entitlement)
        guard case .recorded = consumed else {
            return XCTFail("A durable project must produce the sole quota-consumption handoff")
        }
        let afterPersistedConsumption = await quota.snapshot(entitlement: entitlement)
        XCTAssertEqual(afterPersistedConsumption.standardRemaining, 3)
    }

    func testTypedRoomCreateJoinChallengeRevealResultAndRecap() async throws {
        let host = try member(name: "Host", role: .host)
        let guest = try member(name: "Guest")
        let room = try PrivateRoom(id: RoomID(), title: "Weekend heart", hostID: host.id, members: [host])
        let repository = MockRoomRepository()

        let created = try await repository.create(room, quota: RoomQuota(isPro: false, activeRooms: 0))
        let joined = try await repository.join(roomID: room.id, member: guest)
        XCTAssertEqual(created.revision, .zero)
        XCTAssertEqual(joined.members.map(\.id), [host.id, guest.id])

        let challenge = try RoomChallenge(
            id: ChallengeID(),
            roomID: room.id,
            shapeSpec: try shape(),
            state: .scheduled,
            revealMode: .blind,
            guestRoutePass: .granted
        )
        let savedRoom = try await repository.saveChallenge(challenge, by: host.id, expected: joined.revision)
        let active = try await repository.transitionChallenge(roomID: room.id, to: .active, by: host.id)
        XCTAssertEqual(active.state, .active)

        let result = try RoomPublishedResultView(
            opaqueResultID: "result-\(guest.id.rawValue.uuidString.lowercased())",
            roomID: room.id,
            challengeID: challenge.id,
            memberID: guest.id,
            normalizedArtwork: try normalizedPath(),
            completionBand: .completed,
            visibility: .visible,
            message: " Done "
        )
        let concealed = try await repository.applyPublishedResult(result)
        XCTAssertEqual(concealed.visibility, .concealed)

        _ = try await repository.transitionChallenge(roomID: room.id, to: .completed, by: host.id)
        let revealed = try await repository.reveal(roomID: room.id, by: host.id)
        XCTAssertEqual(revealed.state, .revealed)
        let visible = try await repository.visibleResults(roomID: room.id, for: guest.id)
        XCTAssertEqual(visible.map(\.opaqueResultID), [result.opaqueResultID])

        let reaction = try RoomReaction(
            id: ReactionID(),
            roomID: room.id,
            challengeID: challenge.id,
            opaqueResultID: result.opaqueResultID,
            memberID: guest.id,
            emoji: .clap
        )
        let reactionRevision = try await repository.react(reaction, expected: savedRoom.revision)
        XCTAssertEqual(reactionRevision, try RoomRevision(3))

        let recap = try await repository.recap(roomID: room.id)
        XCTAssertTrue(recap.revealed)
        XCTAssertEqual(recap.memberCount, 2)
        XCTAssertEqual(recap.resultIDs, [result.opaqueResultID])
    }

    func testApprovedPublishSerializesOnlySanitizedNormalizedArtwork() throws {
        let dense = try NormalizedPath(strokes: [
            try NormalizedStroke(points: (0..<512).map { index in
                try! NormalizedPoint(x: Double(index) / 511, y: Double(index) / 511)
            })
        ])
        let approved = try PublishedResultPolicy().approve(
            roomID: RoomID(),
            normalizedArtwork: dense,
            completionBand: .completed,
            revealState: .revealed,
            message: " Finished ",
            userExplicitlyApproved: true
        )

        XCTAssertTrue(approved.isAuthorized())
        XCTAssertEqual(approved.result.message, "Finished")
        XCTAssertLessThanOrEqual(approved.result.normalizedArtwork.strokes.flatMap(\.points).count, 256)
        let encoded = try XCTUnwrap(String(data: JSONEncoder().encode(approved.result), encoding: .utf8))
        XCTAssertFalse(encoded.localizedCaseInsensitiveContains("latitude"))
        XCTAssertFalse(encoded.localizedCaseInsensitiveContains("longitude"))
        XCTAssertFalse(encoded.localizedCaseInsensitiveContains("healthkit"))
        XCTAssertFalse(encoded.localizedCaseInsensitiveContains("workoutroute"))
    }

    func testCloudUnavailableFailsClosedWithoutLocalRoomFallback() async throws {
        let host = try member(name: "Host", role: .host)
        let room = try PrivateRoom(id: RoomID(), title: "Cloud-only room", hostID: host.id, members: [host])
        let local = MockRoomRepository()
        let configuration = try CloudDataConfiguration(containerIdentifier: "iCloud.io.shaperoom.integration")
        let cloud = CloudKitRoomRepository(
            local: local,
            transport: UnavailableCloudKitTransport(configuration: configuration),
            account: try CloudAccountScope(opaqueValue: "integration-account")
        )

        do {
            _ = try await cloud.create(room, quota: RoomQuota(isPro: false, activeRooms: 0))
            XCTFail("Unavailable CloudKit must not degrade to a local social room")
        } catch let error as CloudDataError {
            guard case .accountUnavailable(.iCloudUnavailable(_)) = error else {
                return XCTFail("Expected a fail-closed iCloud-unavailable error, got \(error)")
            }
        }
        let locallyStoredRooms = try await local.rooms()
        let syncStatus = await cloud.syncStatus()
        XCTAssertTrue(locallyStoredRooms.isEmpty)
        XCTAssertEqual(syncStatus, .unavailable(.iCloudUnavailable(.retry)))
    }

    func testWorkoutFileAndReadOnlyImportRemainLocalUntilCompletionMatching() async throws {
        let gpx = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx><trk><trkseg>
          <trkpt lat="37.5665" lon="126.9780" />
          <trkpt lat="37.5667" lon="126.9783" />
        </trkseg></trk></gpx>
        """.utf8)
        let fileResult = LocalWorkoutFileImporter().validate(.init(fileName: "walk.gpx", kind: .gpx, data: gpx))
        guard case let .accepted(file) = fileResult, let filePath = file.localPath else {
            return XCTFail("A valid GPX file must create a local-only import path")
        }
        XCTAssertEqual(file.pointCount, 2)
        XCTAssertNotNil(file.recordedTrace)

        let imported = await DemoWorkoutImporter().importWorkout(forRouteID: UUID(), source: .healthKitReadOnly)
        guard case let .success(workout) = imported else {
            return XCTFail("The deterministic read-only import fixture must supply a completion candidate")
        }
        let candidate = try RouteCandidate(
            id: RouteID(),
            normalizedPath: try normalizedPath(),
            localPath: workout.localPath,
            estimatedDistanceMeters: workout.distanceMeters,
            expectedDurationSeconds: workout.durationSeconds,
            score: 1
        )
        let match = try XCTUnwrap(DefaultPlannedRouteMatcher().match(actualPath: workout.localPath, against: [candidate]))
        XCTAssertEqual(match.candidateID, candidate.id)
        XCTAssertEqual(match.confidence.band, .matched)
        XCTAssertEqual(filePath.points.count, 2)
    }

    private func member(name: String, role: RoomMembershipRole = .member) throws -> RoomMember {
        let id = RoomMemberID()
        return RoomMember(
            id: id,
            projection: try RoomProfileProjection(
                opaqueProfileID: "profile-\(id.rawValue.uuidString.lowercased())",
                nickname: name,
                avatarStyle: .orbit,
                language: "en"
            ),
            role: role
        )
    }

    private func normalizedPath() throws -> NormalizedPath {
        try NormalizedPath(strokes: [
            try NormalizedStroke(points: [
                try NormalizedPoint(x: 0, y: 0),
                try NormalizedPoint(x: 1, y: 1)
            ])
        ])
    }

    private func shape() throws -> ShapeSpec {
        try ShapeSpec(id: ShapeID(), template: .heart, origin: .template, normalizedPath: normalizedPath())
    }
}

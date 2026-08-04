import Foundation
import XCTest
import CloudData
import CompletionMatchingKit
import Domain
import PrivacyKit
import PublishedResultKit
import PurchaseKit
import RoomData
import RouteCore
import RouteGuidanceKit
import ShareKit
import WorkoutFileImportKit
import WorkoutImportKit

final class ShapeRoomIntegrationTests: XCTestCase {
    func testV1FixtureDeclaresEveryMVPBehaviorBoundary() throws {
        let fixture = try scenarioFixture()
        XCTAssertEqual(fixture.schemaVersion, 1)
        XCTAssertEqual(Set(fixture.scenarios.map(\.category)), [
            "free_standard_quota", "pro_precision_entitlement", "guest_route_pass", "received_follow_free",
            "privacy_mask", "route_validation", "corrupt_capsule", "offline_room",
            "duplicate_completion", "icloud_unavailable"
        ])
        XCTAssertTrue(fixture.scenarios.allSatisfy { !$0.inputs.isEmpty && !$0.expected.isEmpty })
    }

    func testImportFirstFixtureDeclaresReadOnlyAndPrivacyBoundaries() throws {
        let fixture = try importFirstFixture()
        XCTAssertEqual(fixture.schemaVersion, 1)
        XCTAssertEqual(Set(fixture.trackingMethods), ["healthKitReadOnlyImport", "gpxExport", "guideOnly"])
        XCTAssertEqual(Set(fixture.scenarios.map(\.id)), [
            "healthkit-no-first-launch-request", "healthkit-denied-or-revoked", "missing-route-and-multiple-picker",
            "duplicate-import", "matching-review", "malformed-gpx", "free-import-and-pro-expiry",
            "guide-only", "explicit-sanitized-share"
        ])
        XCTAssertTrue(fixture.scenarios.allSatisfy { !$0.expected.isEmpty })
    }

    func testFreeStandardAllowsOneCandidateAndPrecisionTrialIsOnePreview() {
        let resolver = DefaultRouteCapabilityResolver()

        let freeStandard = resolver.resolve(.init(mode: .standard, requestedCandidateLimit: 1, entitlement: .free))
        XCTAssertTrue(freeStandard.isAvailable)
        XCTAssertEqual(freeStandard.maximumCandidateLimit, 1)

        let freeMultipleCandidates = resolver.resolve(.init(mode: .standard, requestedCandidateLimit: 2, entitlement: .free))
        XCTAssertFalse(freeMultipleCandidates.isAvailable)
        XCTAssertEqual(freeMultipleCandidates.reason, .candidateLimitExceeded)

        let precisionPreview = resolver.resolve(.init(mode: .enhanced, requestedCandidateLimit: 1, entitlement: .precisionTrial))
        XCTAssertTrue(precisionPreview.isAvailable)
        XCTAssertEqual(precisionPreview.maximumCandidateLimit, 1)
    }

    func testDurableQuotaSeparatesFreeGuestPassFromProMissionAllowance() async {
        let namespace = "ShapeRoomIntegration.\(UUID().uuidString)"
        let ledger = ProjectQuotaLedger(namespace: namespace)

        let initialFree = await ledger.snapshot(state: .free)
        XCTAssertFalse(initialFree.monthKey.isEmpty)
        XCTAssertEqual(initialFree.standardRemaining, 4)
        XCTAssertEqual(initialFree.precisionRemaining, 1)
        XCTAssertEqual(initialFree.guestPassRemaining, 0)
        XCTAssertEqual(initialFree.activeRoomLimit, 1)
        for _ in 0..<4 {
            let consumed = await ledger.consumeAfterSuccessfulPersistence(.standardProject, state: .free, persistenceID: UUID())
            XCTAssertTrue(consumed)
        }
        let blockedStandard = await ledger.consumeAfterSuccessfulPersistence(.standardProject, state: .free, persistenceID: UUID())
        let blockedFreeGuestPass = await ledger.consumeAfterSuccessfulPersistence(.guestPassMission, state: .free, persistenceID: UUID())
        XCTAssertFalse(blockedStandard)
        XCTAssertFalse(blockedFreeGuestPass)

        let proLedger = ProjectQuotaLedger(namespace: "\(namespace).pro")
        let initialPro = await proLedger.snapshot(state: .pro)
        XCTAssertFalse(initialPro.monthKey.isEmpty)
        XCTAssertEqual(initialPro.standardRemaining, 60)
        XCTAssertEqual(initialPro.precisionRemaining, 30)
        XCTAssertEqual(initialPro.guestPassRemaining, 4)
        XCTAssertEqual(initialPro.activeRoomLimit, 10)
        for _ in 0..<4 {
            let consumed = await proLedger.consumeAfterSuccessfulPersistence(.guestPassMission, state: .pro, persistenceID: UUID())
            XCTAssertTrue(consumed)
        }
        let reopenedProLedger = ProjectQuotaLedger(namespace: "\(namespace).pro")
        let reopenedPro = await reopenedProLedger.snapshot(state: .pro)
        XCTAssertEqual(reopenedPro.guestPassRemaining, 0)
        let blockedProGuestPass = await proLedger.consumeAfterSuccessfulPersistence(.guestPassMission, state: .pro, persistenceID: UUID())
        XCTAssertFalse(blockedProGuestPass)
    }

    func testUnavailablePurchaseStateDoesNotInventFallbackOffers() async {
        let offers = await UnavailablePurchaseProvider().availableOffers()
        XCTAssertEqual(offers, [])
    }

    func testProPurchaseStateChangesOnlyAfterExplicitProductSelection() async {
        let provider = DemoPurchaseProvider()
        let initialState = await provider.state()
        let explicitActionState = await provider.beginExplicitProAction(.multipleCandidates)
        let purchasedState = await provider.purchase(.monthly)
        XCTAssertEqual(initialState, .free)
        XCTAssertEqual(explicitActionState, .free)
        XCTAssertEqual(purchasedState, .pro)
        XCTAssertEqual(ProProduct.monthly.fallbackPriceLabel, "KRW 6,900 monthly")
        XCTAssertEqual(ProProduct.annual.fallbackPriceLabel, "KRW 39,000 annually")
        XCTAssertEqual(ProProduct.foundingAnnual.fallbackPriceLabel, "Founding year · KRW 29,000")
    }

    func testProMapAnchoredRequestGeneratesThreeRunnableCandidates() async throws {
        let resolver = DefaultRouteCapabilityResolver()
        let capability = resolver.resolve(.init(mode: .enhanced, requestedCandidateLimit: 3, entitlement: .pro))
        XCTAssertTrue(capability.isAvailable)
        XCTAssertGreaterThanOrEqual(capability.maximumCandidateLimit, 3)

        let shape = try await DemoRouteFixture.heart().shapeSpec
        let request = try RouteGenerationRequest(shapeSpec: shape, mode: .enhanced, candidateLimit: 3)
        let mapAnchor = RouteLocationAnchor(source: .droppedPin, coordinate: try GeographicPoint(latitude: 0, longitude: 0), label: "Demo map pin")
        let context = try RoutePlanningContext(anchor: mapAnchor, targetDistanceMeters: 1_000)
        let candidates = try await SyntheticRouteProvider(context: context).generate(request)

        XCTAssertEqual(mapAnchor.source, .droppedPin)
        XCTAssertEqual(candidates.count, 3)
        XCTAssertTrue(candidates.allSatisfy { $0.normalizedPath == shape.normalizedPath })
        XCTAssertTrue(candidates.allSatisfy { candidate in
            guard candidate.localPath.points.count >= 2 else { return false }
            if case .feasible? = try? DefaultRouteCandidateValidator().validate(candidate: candidate, request: request, context: context) {
                return true
            }
            return false
        })
    }

    func testRouteShareAndCapsuleRoundTripRetainOnlyNormalizedShareState() throws {
        let capsule = try makeCapsule()
        let normalizedShare = try SharedPlannedRoute(mode: .normalizedOnly, capsule: capsule)
        let exported = try JSONSharedPlannedRouteCodec().encode(normalizedShare)
        let imported = try JSONSharedPlannedRouteCodec().decode(exported)

        XCTAssertEqual(imported, normalizedShare)
        XCTAssertEqual(imported.mode, .normalizedOnly)
        XCTAssertNil(imported.plannedCourse)
        XCTAssertEqual(imported.capsule.normalizedPath, capsule.normalizedPath)
        XCTAssertEqual(imported.capsule.estimatedDistanceMeters, 1_000)
    }

    func testInvalidNormalizedPointAndCorruptCapsuleAreRejectedBeforeImport() throws {
        XCTAssertThrowsError(try NormalizedPoint(x: -0.1, y: 0))
        XCTAssertThrowsError(try JSONSharedPlannedRouteCodec().decode(Data([0x00])))
    }

    func testRoomMissionJoinCompletionReactionAndRevealedRecap() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Weekend Heart", hostID: host.id, members: [host])
        let repository = MockRoomRepository(rooms: [room])
        let member = try RoomMember(id: RoomMemberID(), role: .member, initials: "M")

        let joined = try await repository.join(roomID: room.id, member: member)
        XCTAssertEqual(joined.members.map(\.id), [host.id, member.id])
        XCTAssertEqual(joined.visibility, .invitationOnly)

        let mission = try RoomChallenge(
            id: ChallengeID(), roomID: room.id, capsule: makeCapsule(), state: .active,
            revealState: .revealed, guestRoutePass: .granted,
            startsAt: .distantPast, endsAt: .distantFuture
        )
        let missionRoom = try await repository.saveChallenge(mission, expected: joined.revision)
        XCTAssertEqual(missionRoom.revision, RoomRevision(2))
        XCTAssertEqual(mission.guestRoutePass, .granted)

        let completion = try NormalizedCompletion(
            id: CompletionID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!),
            roomID: room.id, normalizedPath: makePath(), completedAt: .distantPast, message: "Done"
        )
        let completionResult = try await repository.submit(completion, expected: missionRoom.revision)
        XCTAssertEqual(completionResult, .confirmed(completion.id, RoomRevision(3)))

        let reaction = RoomReaction(id: ReactionID(), completionID: completion.id, emoji: .clap)
        let reactionResult = try await repository.react(reaction, expected: RoomRevision(3))
        XCTAssertEqual(reactionResult, .confirmed(completion.id, RoomRevision(4)))

        let recap = try await repository.recap(roomID: room.id)
        XCTAssertEqual(recap.revealState, .revealed)
        XCTAssertEqual(recap.completionIDs, [completion.id])
        XCTAssertEqual(recap.routeLogs, [completion])
        XCTAssertEqual(recap.reactions, [reaction])
    }

    func testScheduledMissionIsDataOnlyAndDoesNotRequestNotificationPermission() throws {
        let start = Date(timeIntervalSince1970: 10_000)
        let end = Date(timeIntervalSince1970: 20_000)
        let mission = try RoomChallenge(
            id: ChallengeID(), roomID: RoomID(), capsule: makeCapsule(), state: .upcoming,
            revealState: .concealed, guestRoutePass: .notNeeded, startsAt: start, endsAt: end
        )

        XCTAssertEqual(mission.state, .upcoming)
        XCTAssertEqual(mission.startsAt, start)
        XCTAssertEqual(mission.endsAt, end)
    }

    func testDuplicateCompletionReturnsExistingOutcome() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Private", hostID: host.id, members: [host])
        let repository = MockRoomRepository(rooms: [room], online: false)
        let completion = try NormalizedCompletion(id: CompletionID(), roomID: room.id, normalizedPath: makePath(), completedAt: .distantPast, message: nil)

        let first = try await repository.submit(completion, expected: room.revision)
        let duplicate = try await repository.submit(completion, expected: room.revision)
        XCTAssertEqual(first, .pending(completion.id))
        XCTAssertEqual(duplicate, first)
    }

    func testCloudUnavailableKeepsOfflineDemoBoundaryIndependent() async throws {
        let repository = CloudKitRoomRepository(local: MockRoomRepository(), client: MockCloudKitClient(available: .unavailable))
        let rooms = try await repository.rooms()
        let syncStatus = await repository.syncStatus()
        XCTAssertTrue(rooms.isEmpty)
        XCTAssertEqual(syncStatus, .unavailable)
    }

    func testReadOnlyImportReturnsExplicitRecoveryCasesAndDoesNotCreateFallbackWorkout() async {
        let routeID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let expected: [(DemoImportScenario, WorkoutImportIssue)] = [
            (.missingRoute, .missingRoute), (.multipleWorkouts, .multipleWorkouts),
            (.duplicate, .duplicate), (.permissionDenied, .permissionDenied)
        ]

        for (scenario, issue) in expected {
            let result = await DemoWorkoutImporter(scenario: scenario).importWorkout(forRouteID: routeID, source: .healthKitReadOnly)
            XCTAssertEqual(result, .failure(issue))
        }

        let success = await DemoWorkoutImporter().importWorkout(forRouteID: routeID, source: .healthKitReadOnly)
        guard case let .success(imported) = success else {
            return XCTFail("Expected a local-only imported workout")
        }
        XCTAssertEqual(imported.id, UUID(uuidString: "00000000-0000-0000-0000-000000000020")!)
        XCTAssertEqual(imported.source, .healthKitReadOnly)
        XCTAssertEqual(imported.distanceMeters, 1_020)
        XCTAssertEqual(imported.durationSeconds, 720)
        XCTAssertEqual(imported.localPath.points.count, 2)
    }

    @MainActor
    func testGuideOnlyAndFileImportStaySeparateFromWorkoutPublication() async {
        let guidance = DemoRouteGuidance()
        let guidanceState = await guidance.beginGuideOnly()
        XCTAssertEqual(guidanceState, .guiding)
        await guidance.discardTemporaryTrace()

        let files = LocalWorkoutFileImporter()
        let gpx = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx><trk><trkseg>
          <trkpt lat="37.5665" lon="126.9780" />
          <trkpt lat="37.5667" lon="126.9783" />
        </trkseg></trk></gpx>
        """.utf8)
        let parsed = files.validate(.init(fileName: "route.gpx", kind: .gpx, data: gpx))
        guard case let .accepted(workoutFile) = parsed else {
            return XCTFail("Expected GPX import to produce a local route path")
        }
        XCTAssertEqual(workoutFile.kind, .gpx)
        XCTAssertEqual(workoutFile.pointCount, 2)
        XCTAssertNil(workoutFile.durationSeconds)
        XCTAssertEqual(workoutFile.localPath?.points.count, 2)
        XCTAssertEqual(
            files.validate(.init(fileName: "corrupt.bin", kind: .unsupported)),
            .rejected(.unsupported)
        )
    }

    func testImportedPathIsMatchedLocallyBeforeCompletionReview() async throws {
        let fixture = try await DemoRouteFixture.heart()
        let result = try DefaultPlannedRouteMatcher().match(actualPath: fixture.candidate.localPath, against: [fixture.candidate])

        let match = try XCTUnwrap(result)
        XCTAssertEqual(match.candidateID, fixture.candidate.id)
        XCTAssertEqual(match.confidence.band, .matched)
        XCTAssertGreaterThanOrEqual(match.confidence.value, 0.8)
        XCTAssertEqual(match.explanation.offRouteSegmentCount, 0)
    }

    func testImportThenMatchThenExplicitApprovalPublishesOnlyNormalizedResult() async throws {
        let route = try await DemoRouteFixture.heart()
        let imported = await DemoWorkoutImporter().importWorkout(forRouteID: route.candidate.id.rawValue, source: .healthKitReadOnly)
        let workout: ImportedWorkoutSummary
        switch imported {
        case .success(let value): workout = value
        case .failure(let issue): return XCTFail("Expected seeded import, received \(issue)")
        }

        let selectedCandidate = try RouteCandidate(id: route.candidate.id, normalizedPath: route.shapeSpec.normalizedPath, localPath: workout.localPath, estimatedDistanceMeters: workout.distanceMeters, score: 1)
        let match = try XCTUnwrap(try DefaultPlannedRouteMatcher().match(actualPath: workout.localPath, against: [selectedCandidate]))
        XCTAssertEqual(match.candidateID, selectedCandidate.id)

        let policy = PublishedResultPolicy()
        XCTAssertThrowsError(try policy.approve(roomID: RoomID(), normalizedArtwork: route.shapeSpec.normalizedPath, completionBand: .completed, revealState: .revealed, message: nil, userExplicitlyApproved: false))
        XCTAssertThrowsError(
            try policy.approve(roomID: RoomID(), localPath: workout.localPath, completionBand: .completed, revealState: .revealed, message: "Matched", userExplicitlyApproved: true)
        ) { error in
            XCTAssertEqual(error as? PublicationReviewReason, .policyReviewRequired)
        }
        let reviewedPolicy = PublishedResultPolicy(geometryPolicy: .normalizedWorkoutArtwork)
        let published = try reviewedPolicy.approve(roomID: RoomID(), localPath: workout.localPath, completionBand: .completed, revealState: .revealed, message: "Matched", userExplicitlyApproved: true)
        XCTAssertEqual(published.result.completionBand, .completed)
        XCTAssertEqual(published.result.message, "Matched")
        XCTAssertEqual(published.result.normalizedArtwork.strokes.first?.points.count, workout.localPath.points.count)
        XCTAssertTrue(published.capability.authorizes(published.result))
    }

    func testRepositoryBackedRoomSubmitSurvivesRepositoryReopen() async throws {
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("ShapeRoomIntegration-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let room = try PrivateRoom(id: RoomID(), title: "Seeded Mission", hostID: host.id, members: [host])
        let repository = LocalRoomRepository(rooms: [room], fileURL: fileURL)
        let completion = try NormalizedCompletion(id: CompletionID(), roomID: room.id, normalizedPath: makePath(), completedAt: .distantPast, message: "Done")

        let submitted = try await repository.submit(completion, expected: room.revision)
        XCTAssertEqual(submitted, .confirmed(completion.id, RoomRevision(1)))
        let reopened = LocalRoomRepository(fileURL: fileURL)
        let reopenedRooms = await reopened.rooms()
        XCTAssertEqual(reopenedRooms.count, 1)
        XCTAssertEqual(reopenedRooms.first?.id, room.id)
        XCTAssertEqual(reopenedRooms.first?.revision, RoomRevision(1))
    }

    func testPublicationRequiresExplicitSanitizedApproval() throws {
        let policy = PublishedResultPolicy()
        let artwork = try makePath()
        XCTAssertThrowsError(try policy.approve(roomID: RoomID(), normalizedArtwork: artwork, completionBand: .completed, revealState: .revealed, message: "Done", userExplicitlyApproved: false))

        let published = try policy.approve(roomID: RoomID(), normalizedArtwork: artwork, completionBand: .completed, revealState: .revealed, message: " Done ", userExplicitlyApproved: true)
        XCTAssertEqual(published.result.normalizedArtwork, artwork)
        XCTAssertEqual(published.result.message, "Done")
    }

    private func scenarioFixture() throws -> ScenarioFixtureDocument {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "scenarios.v1", withExtension: "json"))
        return try JSONDecoder().decode(ScenarioFixtureDocument.self, from: Data(contentsOf: url))
    }

    private func importFirstFixture() throws -> ImportFirstFixtureDocument {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "import-first.v1", withExtension: "json"))
        return try JSONDecoder().decode(ImportFirstFixtureDocument.self, from: Data(contentsOf: url))
    }

    private func makePath() throws -> NormalizedPath {
        try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])])
    }

    private func makeCapsule() throws -> RouteCapsule {
        try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: makePath(), estimatedDistanceMeters: 1_000)
    }
}

private struct ScenarioFixtureDocument: Decodable {
    let schemaVersion: Int
    let scenarios: [ScenarioFixture]
}

private struct ScenarioFixture: Decodable {
    let id: String
    let category: String
    let inputs: [String: JSONValue]
    let expected: [String: JSONValue]
}

private struct ImportFirstFixtureDocument: Decodable {
    let schemaVersion: Int
    let trackingMethods: [String]
    let scenarios: [ImportFirstFixture]
}

private struct ImportFirstFixture: Decodable {
    let id: String
    let expected: [String: JSONValue]
}

private enum JSONValue: Decodable {
    case array([JSONValue]), bool(Bool), number(Double), object([String: JSONValue]), string(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([String: JSONValue].self) { self = .object(value) }
        else { self = .array(try container.decode([JSONValue].self)) }
    }
}

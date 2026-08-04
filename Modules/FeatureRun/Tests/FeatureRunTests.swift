import XCTest
@testable import FeatureRun
import WorkoutImportKit
import RouteGuidanceKit
import Domain
import RoomData
import PublishedResultKit

@MainActor final class FeatureRunTests: XCTestCase {
    func testGuideOnlyNeverStartsWorkoutRecording() async { let model = RunViewModel(importer: DemoWorkoutImporter(), guidance: DemoRouteGuidance()); model.selectedMethod = .guideOnly; await model.continueAfterMethodSelection(); XCTAssertEqual(model.guidePhase, .guiding); model.showOffRoute(); XCTAssertEqual(model.demoEvent, .offRoute); model.pauseOrResume(); XCTAssertEqual(model.demoEvent, .paused) }
    func testUnavailablePrimerRetainsDemoPath() async { let model = RunViewModel(permissions: UnavailableLocationPermissionPrimer()); await model.checkLiveAvailability(); XCTAssertEqual(model.liveAvailability, .unavailable); model.startDemo(); XCTAssertTrue(model.isDemoRunning) }
    func testImportedDemoRouteIsMatchedBeforeReview() async { let model = RunViewModel(importer: DemoWorkoutImporter(), guidance: DemoRouteGuidance()); model.selectedMethod = .healthKitReadOnlyImport; await model.continueAfterMethodSelection(); XCTAssertEqual(model.guidePhase, .completionReview) }
    func testManualCompletionIsLocalOnlyAndHasNoRouteProof() async throws {
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-manual.json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        let model = RunViewModel(importer: DemoWorkoutImporter(), guidance: DemoRouteGuidance(), manualCompletionStore: LocalManualCompletionStore(fileURL: fileURL))
        model.selectedMethod = .manualCompletion
        await model.continueAfterMethodSelection()
        XCTAssertEqual(model.guidePhase, .manualCompletionReview)
        await model.saveManualCompletion()
        XCTAssertEqual(model.guidePhase, .manualCompletionSaved)
        let records = try JSONDecoder().decode([ManualCompletionRecord].self, from: Data(contentsOf: fileURL))
        XCTAssertEqual(records.count, 1)
        XCTAssertFalse(records[0].hasRouteProof)
    }

    func testFirstVerifiedShareCreatesRoomMissionFromPlannedRoute() async throws {
        let hostID = RoomMemberID()
        let room = try PrivateRoom(
            id: RoomID(),
            title: "First mission",
            hostID: hostID,
            members: [try RoomMember(id: hostID, role: .host, initials: "ME")]
        )
        let repository = LocalRoomRepository(rooms: [room])
        let normalized = try NormalizedPath(strokes: [try NormalizedStroke(points: [
            try NormalizedPoint(x: 0.1, y: 0.8),
            try NormalizedPoint(x: 0.5, y: 0.2),
            try NormalizedPoint(x: 0.9, y: 0.8)
        ])])
        let local = try LocalRoutePath(points: [
            try GeographicPoint(latitude: 37.5665, longitude: 126.9780),
            try GeographicPoint(latitude: 37.5670, longitude: 126.9790)
        ])
        let candidate = try RouteCandidate(id: RouteID(), normalizedPath: normalized, localPath: local, estimatedDistanceMeters: 1_500, score: 90)
        let capture = PublicationCapture()
        let model = RunViewModel(importer: DemoWorkoutImporter(), guidance: DemoRouteGuidance(), roomRepository: repository, plannedCandidate: candidate, publicationHandler: { approved in await capture.store(approved.result) }, currentMemberID: hostID)

        model.sanitizedShareConfirmed = true
        await model.loadShareRooms()
        await model.beginShareConfirmation()

        let mission = try await repository.challenge(roomID: room.id)
        let recap = try await repository.recap(roomID: room.id)
        XCTAssertEqual(mission?.capsule.routeID, candidate.id)
        XCTAssertEqual(mission?.capsule.normalizedPath, candidate.normalizedPath)
        XCTAssertEqual(recap.completionIDs.count, 1)
        let published = await capture.results()
        XCTAssertEqual(published.map(\.id.opaqueValue), recap.completionIDs.map { $0.rawValue.uuidString.lowercased() })

        // The view model intentionally retains the stale revision. A second submission must
        // surface the conflict instead of treating it as another published success.
        await model.beginShareConfirmation()
        XCTAssertEqual(model.guidePhase, .completionReview)
        XCTAssertTrue(model.submissionMessage?.contains("changed before") == true)
        let recapAfterConflict = try await repository.recap(roomID: room.id)
        let publishedAfterConflict = await capture.results()
        XCTAssertEqual(recapAfterConflict.completionIDs.count, 1)
        XCTAssertEqual(publishedAfterConflict.count, 1)
    }

    func testParticipantCannotCreateFirstMissionInAnotherHostsEmptyRoom() async throws {
        let hostID = RoomMemberID()
        let room = try PrivateRoom(id: RoomID(), title: "Host only", hostID: hostID, members: [try RoomMember(id: hostID, role: .host, initials: "HOST")])
        let repository = LocalRoomRepository(rooms: [room])
        let capture = PublicationCapture()
        let model = RunViewModel(importer: DemoWorkoutImporter(), guidance: DemoRouteGuidance(), roomRepository: repository, publicationHandler: { approved in await capture.store(approved.result) }, currentMemberID: RoomMemberID())

        model.sanitizedShareConfirmed = true
        await model.loadShareRooms()
        await model.beginShareConfirmation()

        let mission = try await repository.challenge(roomID: room.id)
        let published = await capture.results()
        XCTAssertNil(mission)
        XCTAssertTrue(published.isEmpty)
        XCTAssertEqual(model.guidePhase, .methodSelection)
        XCTAssertTrue(model.submissionMessage?.contains("Could not submit") == true)
    }
}

private actor PublicationCapture {
    private var values: [PublishedShapeResult] = []
    func store(_ value: PublishedShapeResult) { values.append(value) }
    func results() -> [PublishedShapeResult] { values }
}

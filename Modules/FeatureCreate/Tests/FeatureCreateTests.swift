import XCTest
import CoreLocation
@testable import FeatureCreate
import AppCore
import PurchaseKit
import Domain
import RouteCore
import ShapeIntelligence

@MainActor final class FeatureCreateTests: XCTestCase {
    func testFreeStandardDemoGenerationHasOneCandidateAndConsumesOnlyAfterSave() async {
        let model = makeModel()
        model.useOfflineDemoFallback()
        await model.generate()
        guard case .candidates(let candidates) = model.phase else { return XCTFail("Expected candidates") }
        XCTAssertEqual(candidates.count, 1)
        XCTAssertTrue(candidates[0].isDemo)
        XCTAssertEqual(model.standardRemaining, 4)
        model.select(candidates[0])
        let persisted = await model.persistSelectedProject()
        XCTAssertTrue(persisted)
        XCTAssertEqual(model.standardRemaining, 3)
    }

    func testFreePrecisionFirstPreviewHasExactlyOneCandidate() async {
        let model = makeModel()
        model.mode = .precision
        model.useOfflineDemoFallback()
        await model.generate()
        guard case .candidates(let candidates) = model.phase else { return XCTFail("Expected candidates") }
        XCTAssertEqual(candidates.count, 1)
        model.select(candidates[0])
        let persisted = await model.persistSelectedProject()
        XCTAssertTrue(persisted)
        await model.generate()
        XCTAssertEqual(model.phase, .quotaExceeded(.precision))
    }

    func testProUsesContractCandidateRange() async {
        let standard = makeModel(state: .pro)
        standard.useOfflineDemoFallback()
        await standard.generate()
        guard case .candidates(let standardCandidates) = standard.phase else { return XCTFail("Expected candidates") }
        XCTAssertEqual(standardCandidates.count, 3)

        let precision = makeModel(state: .pro)
        precision.mode = .precision
        precision.useOfflineDemoFallback()
        await precision.generate()
        guard case .candidates(let precisionCandidates) = precision.phase else { return XCTFail("Expected candidates") }
        XCTAssertEqual(precisionCandidates.count, 5)
    }

    func testMapCenterAndPinSourcesRemainExplicit() {
        let model = makeModel()
        model.updateMapCenter(.init(latitude: 37.5665, longitude: 126.9780))
        model.setDroppedPin(.init(latitude: 37.5700, longitude: 126.9800))
        XCTAssertEqual(model.locationSource, .pin)
        XCTAssertEqual(model.droppedPinAnchor?.source, .droppedPin)
    }

    func testMapCenterAndPinReachRouteProviderAndRetainMapOverlay() async {
        let routes = AnchorCapturingRouteExperience()
        let model = makeModel(productionRoutes: routes)
        model.locationSource = .mapCenter
        model.updateMapCenter(.init(latitude: 37.5665, longitude: 126.9780))
        await model.generate()
        let centerAnchor = await routes.latestAnchor()
        XCTAssertEqual(centerAnchor?.source, .mapCenter)
        XCTAssertFalse(model.routeOverlays.isEmpty)
        XCTAssertGreaterThan(model.routeOverlays[0].localPath.points.count, 1)

        model.setDroppedPin(.init(latitude: 37.5700, longitude: 126.9800))
        await model.generate()
        let pinAnchor = await routes.latestAnchor()
        XCTAssertEqual(pinAnchor?.source, .droppedPin)
        XCTAssertEqual(model.mapCenter.latitude, 37.5700, accuracy: 0.000_001)
    }

    func testNoRoadCandidateProvidesActionableFailure() async {
        let model = makeModel(productionRoutes: FailingRouteExperience())
        model.locationSource = .mapCenter
        await model.generate()
        XCTAssertEqual(model.phase, .error(.noRoadRoute))
    }

    func testReceivedRoomRouteFollowDoesNotConsumeProjectQuota() async throws {
        let capsule = try RouteCapsule(shapeID: ShapeID(), routeID: RouteID(), normalizedPath: try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0.1, y: 0.2), try NormalizedPoint(x: 0.9, y: 0.8)])]), estimatedDistanceMeters: 2_000)
        let model = makeModel(receivedCapsule: capsule)
        model.useOfflineDemoFallback()
        await model.generate()
        guard case .candidates(let candidates) = model.phase else { return XCTFail("Expected received route candidate") }
        model.select(candidates[0])
        let persisted = await model.persistSelectedProject()
        XCTAssertTrue(persisted)
        XCTAssertEqual(model.standardRemaining, 4)
        XCTAssertTrue(model.isFollowingReceivedRoute)
    }

    private func makeModel(state: PurchaseState = .free, receivedCapsule: RouteCapsule? = nil, productionRoutes: any RouteExperienceProviding = DemoRouteExperience()) -> CreateViewModel {
        let suite = "FeatureCreateTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let ledger = ProjectQuotaLedger(defaults: defaults, namespace: "quota")
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-projects.json")
        return CreateViewModel(productionRoutes: productionRoutes, quotaLedger: ledger, projects: RouteProjectRepository(fileURL: fileURL), purchaseState: state, receivedCapsule: receivedCapsule)
    }
}

private actor AnchorCapturingRouteExperience: RouteExperienceProviding {
    private var anchor: RouteLocationAnchor?

    func generateCandidates(anchor: RouteLocationAnchor, shapeSpec: ShapeSpec, shapeLabel: String, mode: CreateProjectMode, candidateLimit: Int) async throws -> [GeneratedRoute] {
        self.anchor = anchor
        return try await DemoRouteExperience().generateCandidates(anchor: anchor, shapeSpec: shapeSpec, shapeLabel: shapeLabel, mode: mode, candidateLimit: candidateLimit)
    }

    func latestAnchor() -> RouteLocationAnchor? { anchor }
}

private struct FailingRouteExperience: RouteExperienceProviding {
    func generateCandidates(anchor: RouteLocationAnchor, shapeSpec: ShapeSpec, shapeLabel: String, mode: CreateProjectMode, candidateLimit: Int) async throws -> [GeneratedRoute] {
        throw RoutePlanningIssue.noCandidate
    }
}

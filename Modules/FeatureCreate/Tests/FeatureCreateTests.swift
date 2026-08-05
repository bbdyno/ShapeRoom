import XCTest
@testable import FeatureCreate
import Domain
import PurchaseKit
import RouteCore

final class FeatureCreateTests: XCTestCase {
    @MainActor
    func testLocalProjectPersistsBeforeQuotaConsumption() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("create-projects-\(UUID())", isDirectory: true)
        let projects = LocalRouteProjectRepository(profileScope: RouteProjectProfileScope(), storageDirectory: directory)
        let model = CreateViewModel(
            projects: projects,
            quota: ProjectQuotaLedger(),
            routePlanner: DeterministicTestRoutePlanner()
        )
        await model.generateLocalPreview()
        let candidate = try XCTUnwrap(model.candidates.first)
        model.select(candidate)
        let saved = await model.persistSelectedProject()
        XCTAssertNotNil(saved)
        let persistedProjects = try await projects.projects()
        XCTAssertEqual(persistedProjects.count, 1)
    }

    @MainActor
    func testProInputsAreContextualInsteadOfFreeFallback() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("create-inputs-\(UUID())", isDirectory: true)
        let model = CreateViewModel(projects: LocalRouteProjectRepository(profileScope: RouteProjectProfileScope(), storageDirectory: directory), quota: ProjectQuotaLedger())
        XCTAssertFalse(model.chooseInput(.image, proGranted: false))
        XCTAssertEqual(model.selectedInput, .template)

        model.selectDistancePreset(10_000)
        XCTAssertEqual(model.distanceSelection, .preset)
        XCTAssertEqual(model.routeDistancePreference.minimumDistanceMeters, 8_000)
        XCTAssertEqual(model.routeDistancePreference.maximumDistanceMeters, 12_000)

        model.selectDistanceRange(minimum: 3_000, maximum: 5_000)
        XCTAssertEqual(model.distanceSelection, .range)
        XCTAssertEqual(model.routeDistancePreference.minimumDistanceMeters, 3_000)
        XCTAssertEqual(model.routeDistancePreference.maximumDistanceMeters, 5_000)
    }

    @MainActor
    func testCurrentLocationUpdatesCreateAnchorAndMapCenter() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("create-location-\(UUID())", isDirectory: true)
        let point = try GeographicPoint(latitude: 37.5665, longitude: 126.9780)
        let model = CreateViewModel(
            projects: LocalRouteProjectRepository(
                profileScope: RouteProjectProfileScope(),
                storageDirectory: directory
            ),
            quota: ProjectQuotaLedger(),
            locationAnchorProvider: FixedRouteLocationAnchorProvider(
                anchor: RouteLocationAnchor(source: .currentLocation, coordinate: point)
            )
        )

        await model.locateCurrentPosition()

        XCTAssertEqual(model.currentLocationAnchor?.coordinate, point)
        XCTAssertEqual(model.mapCenter, point)
        XCTAssertEqual(model.locationSource, .current)
        XCTAssertFalse(model.isLocating)
    }
}

private struct DeterministicTestRoutePlanner: MapRoutePlanning {
    func generate(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] {
        try await SyntheticRouteProvider(context: context).generate(request)
    }
}

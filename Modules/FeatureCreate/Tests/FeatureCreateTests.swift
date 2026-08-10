import XCTest
@testable import FeatureCreate
import Domain
import PurchaseKit
import RouteCore
import ShapeIntelligence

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
        XCTAssertEqual(model.distanceMeters, 5_000)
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
    func testNearbyRoadAlternativeStatesActualDistanceBeforeSave() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("create-nearby-\(UUID())", isDirectory: true)
        let model = CreateViewModel(
            projects: LocalRouteProjectRepository(profileScope: RouteProjectProfileScope(), storageDirectory: directory),
            quota: ProjectQuotaLedger(),
            routePlanner: NearbyAlternativeTestRoutePlanner()
        )

        await model.generateLocalPreview()

        XCTAssertEqual(try XCTUnwrap(model.selectedCandidate).estimatedDistanceMeters, 7_000, accuracy: 1)
        XCTAssertTrue(model.message?.contains("Closest road match") == true)
        XCTAssertTrue(model.message?.contains("5 km selected") == true)
        XCTAssertTrue(model.message?.contains("km") == true)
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

    @MainActor
    func testTextAndSketchInputsGenerateTheirOwnShapeSpecs() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("create-shapes-\(UUID())", isDirectory: true)
        let model = CreateViewModel(
            projects: LocalRouteProjectRepository(profileScope: RouteProjectProfileScope(), storageDirectory: directory),
            quota: ProjectQuotaLedger(),
            routePlanner: DeterministicTestRoutePlanner()
        )

        XCTAssertTrue(model.chooseInput(.text, proGranted: false))
        model.textInput = "고양이"
        await model.generateLocalPreview()
        XCTAssertEqual(model.preparedShapeSpec?.template, .cat)
        XCTAssertEqual(model.preparedShapeSpec?.origin, .intent)

        XCTAssertTrue(model.chooseInput(.sketch, proGranted: false))
        model.updateSketch([
            SketchStrokeInput(points: [
                RawCanvasPoint(x: 10, y: 180),
                RawCanvasPoint(x: 100, y: 20),
                RawCanvasPoint(x: 190, y: 180),
            ]),
        ])
        await model.generateLocalPreview()
        XCTAssertNil(model.preparedShapeSpec?.template)
        XCTAssertEqual(model.preparedShapeSpec?.origin, .sketch)
        XCTAssertEqual(model.preparedShapeSpec?.normalizedPath.strokes.first?.points.count, 3)
    }

    @MainActor
    func testUserGPXBecomesSavableImportedProject() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("create-import-\(UUID())", isDirectory: true)
        let projects = LocalRouteProjectRepository(profileScope: RouteProjectProfileScope(), storageDirectory: directory)
        let model = CreateViewModel(projects: projects, quota: ProjectQuotaLedger())
        let data = Data("<gpx><trk><trkseg><trkpt lat=\"37.5\" lon=\"127.0\"/><trkpt lat=\"37.501\" lon=\"127.001\"/><trkpt lat=\"37.5\" lon=\"127.002\"/></trkseg></trk></gpx>".utf8)

        XCTAssertTrue(model.importPlannedRoute(fileName: "mine.gpx", data: data))
        XCTAssertEqual(model.selectedInput, .routeFile)
        XCTAssertTrue(model.importedPlannedRoute)
        let saved = await model.persistSelectedProject()
        let persisted = try await projects.projects()
        XCTAssertNotNil(saved)
        XCTAssertEqual(persisted.count, 1)
    }
}

private struct DeterministicTestRoutePlanner: MapRoutePlanning {
    func generate(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] {
        try await SyntheticRouteProvider(context: context).generate(request)
    }
}

private struct NearbyAlternativeTestRoutePlanner: MapRoutePlanning {
    func generate(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] {
        let alternativeContext = try RoutePlanningContext(
            anchor: context.anchor,
            targetDistanceMeters: 7_000,
            headingDegrees: context.headingDegrees
        )
        return try await SyntheticRouteProvider(context: alternativeContext).generate(request)
    }
}

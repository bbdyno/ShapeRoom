import XCTest
@testable import RouteCore
import Domain
import ShapeIntelligence

final class RouteCoreTests: XCTestCase {
    func testDeterministicDemoFixtureHasDistanceFidelityAndStableIDs() async throws {
        let one = try await DemoRouteFixture.heart()
        let two = try await DemoRouteFixture.heart()
        XCTAssertEqual(one.candidate, two.candidate)
        XCTAssertEqual(one.candidate.estimatedDistanceMeters, 1_000, accuracy: 0.01)
        guard case .feasible(let score) = try DefaultRouteCandidateValidator().validate(candidate: one.candidate, request: one.request, context: one.planningContext) else {
            return XCTFail("expected deterministic demo candidate")
        }
        XCTAssertGreaterThan(score.distanceFit, 0.99)
        let regenerated = try await SyntheticRouteProvider(context: one.planningContext).generate(one.request)
        XCTAssertEqual(regenerated.map(\.id), [one.candidate.id])
    }

    func testExactCapabilityBoundariesAndCanvasFinder() throws {
        let resolver = DefaultRouteCapabilityResolver()
        XCTAssertTrue(resolver.resolve(RouteCapabilityRequest(mode: .standard, requestedCandidateLimit: 1, entitlement: .free)).isAvailable)
        XCTAssertFalse(resolver.resolve(RouteCapabilityRequest(mode: .enhanced, requestedCandidateLimit: 1, entitlement: .free)).isAvailable)
        for count in [1, 2, 6] { XCTAssertFalse(resolver.resolve(RouteCapabilityRequest(mode: .standard, requestedCandidateLimit: count, entitlement: .pro)).isAvailable) }
        for count in 3...5 { XCTAssertTrue(resolver.resolve(RouteCapabilityRequest(mode: .enhanced, requestedCandidateLimit: count, entitlement: .pro)).isAvailable) }
        XCTAssertTrue(resolver.resolve(RouteCapabilityRequest(mode: .enhanced, requestedCandidateLimit: 1, entitlement: .precisionTrial)).isAvailable)
        let anchor = RouteLocationAnchor(source: .droppedPin, coordinate: try GeographicPoint(latitude: 37.5665, longitude: 126.9780), label: " Seoul ")
        XCTAssertEqual(try DefaultCanvasFinder().findCanvas(near: anchor, targetDistanceMeters: 1_000).anchor, anchor.coordinate)
    }

    func testAnchorBridgeSuccessOverlapAndCancellationBoundary() async throws {
        let fake = await MainActor.run { FakeLocationBridge() }
        let provider = await MainActor.run { CurrentLocationAnchorProvider(bridge: fake) }
        let first = Task { try await provider.resolveAnchor() }
        await Task.yield()
        let second = Task { try await provider.resolveAnchor() }
        do { _ = try await second.value; XCTFail("overlap must fail") }
        catch let issue as RoutePlanningIssue { XCTAssertEqual(issue, .requestInProgress) }
        let point = try GeographicPoint(latitude: 37.5, longitude: 127.0)
        await MainActor.run { fake.complete(.success(point)) }
        let resolved = try await first.value
        XCTAssertEqual(resolved.source, .currentLocation)

        let cancelled = Task { try await provider.resolveAnchor() }
        await Task.yield()
        cancelled.cancel()
        do { _ = try await cancelled.value; XCTFail("cancellation must propagate") }
        catch is CancellationError {}
        let didCancel = await MainActor.run { fake.didCancel }
        XCTAssertTrue(didCancel)
    }

    func testAnchorRequestsAuthorizationBeforeLocation() async throws {
        let fake = await MainActor.run {
            FakeLocationBridge(authorizationStatus: .notDetermined)
        }
        let provider = await MainActor.run { CurrentLocationAnchorProvider(bridge: fake) }
        let request = Task { try await provider.resolveAnchor() }
        await Task.yield()

        let initialState = await MainActor.run {
            (fake.authorizationRequestCount, fake.locationRequestCount)
        }
        XCTAssertEqual(initialState.0, 1)
        XCTAssertEqual(initialState.1, 0)

        await MainActor.run { fake.completeAuthorization(.authorized) }
        await Task.yield()
        let locationRequestCount = await MainActor.run { fake.locationRequestCount }
        XCTAssertEqual(locationRequestCount, 1)

        let point = try GeographicPoint(latitude: 37.5665, longitude: 126.9780)
        await MainActor.run { fake.completeLocation(.success(point)) }
        let resolved = try await request.value
        XCTAssertEqual(resolved, RouteLocationAnchor(source: .currentLocation, coordinate: point))
    }

    func testAnchorFailsAfterAuthorizationIsDenied() async throws {
        let fake = await MainActor.run {
            FakeLocationBridge(authorizationStatus: .notDetermined)
        }
        let provider = await MainActor.run { CurrentLocationAnchorProvider(bridge: fake) }
        let request = Task { try await provider.resolveAnchor() }
        await Task.yield()
        await MainActor.run { fake.completeAuthorization(.denied) }

        do {
            _ = try await request.value
            XCTFail("denied authorization must not resolve a location")
        } catch let issue as RoutePlanningIssue {
            XCTAssertEqual(issue, .locationUnavailable)
        }
        let locationRequestCount = await MainActor.run { fake.locationRequestCount }
        XCTAssertEqual(locationRequestCount, 0)

        await MainActor.run { fake.authorizationStatus = .authorized }
        let retry = Task { try await provider.resolveAnchor() }
        await Task.yield()
        let point = try GeographicPoint(latitude: 37.5, longitude: 127.0)
        await MainActor.run { fake.completeLocation(.success(point)) }
        let retriedAnchor = try await retry.value
        XCTAssertEqual(retriedAnchor.coordinate, point)
    }

    func testMapKitSeamReturnsExplicitUnavailableAndNeverSyntheticFallback() async throws {
        let fixture = try await DemoRouteFixture.heart()
        let unavailable = MapKitRouteProvider(legProvider: FailingLegProvider())
        do {
            _ = try await unavailable.generate(fixture.request, context: fixture.planningContext)
            XCTFail("live provider failure must be explicit")
        } catch let issue as RoutePlanningIssue {
            XCTAssertEqual(issue, .providerUnavailable)
        }
        let discontinuous = MapKitRouteProvider(legProvider: DiscontinuousLegProvider())
        do {
            _ = try await discontinuous.generate(fixture.request, context: fixture.planningContext)
            XCTFail("discontinuous legs must not create a candidate")
        } catch let issue as RoutePlanningIssue {
            XCTAssertEqual(issue, .noCandidate)
        }
    }

    func testRoadSolverRotatesAfterRecoverableFailureAndAcceptsApproximateDistance() async throws {
        let fixture = try await DemoRouteFixture.heart()
        let solver = MapKitRouteProvider(
            waypointProjector: HeadingSensitiveWaypointProjector(),
            legProvider: StraightWalkingLegProvider()
        )
        let candidates = try await solver.generate(fixture.request, context: fixture.planningContext)
        XCTAssertEqual(candidates.count, 1)
        XCTAssertGreaterThan(candidates[0].score, 60)

        let longerContext = try RoutePlanningContext(
            anchor: fixture.planningContext.anchor,
            targetDistanceMeters: fixture.planningContext.targetDistanceMeters * 1.25
        )
        let longerRoadShape = try await SyntheticRouteProvider(context: longerContext).generate(fixture.request)[0]
        guard case .feasible = try DefaultRouteCandidateValidator().validate(
            candidate: longerRoadShape,
            request: fixture.request,
            context: fixture.planningContext
        ) else {
            return XCTFail("a recognisable road route within 35 percent of target distance should remain recommendable")
        }

        let rangePreference = try RouteDistancePreference(
            minimumDistanceMeters: 3_000,
            maximumDistanceMeters: 5_000
        )
        let rangeContext = try RoutePlanningContext(
            anchor: fixture.planningContext.anchor,
            distancePreference: rangePreference
        )
        let insideGeometryContext = try RoutePlanningContext(
            anchor: fixture.planningContext.anchor,
            targetDistanceMeters: 4_500
        )
        let insideRangeCandidate = try await SyntheticRouteProvider(context: insideGeometryContext).generate(fixture.request)[0]
        guard case .feasible(let insideScore) = try DefaultRouteCandidateValidator().validate(
            candidate: insideRangeCandidate,
            request: fixture.request,
            context: rangeContext
        ) else {
            return XCTFail("a road route inside the requested distance range should be recommendable")
        }
        XCTAssertEqual(insideScore.distanceFit, 1)

        let outsideGeometryContext = try RoutePlanningContext(
            anchor: fixture.planningContext.anchor,
            targetDistanceMeters: 6_000
        )
        let outsideRangeCandidate = try await SyntheticRouteProvider(context: outsideGeometryContext).generate(fixture.request)[0]
        guard case .unavailable = try DefaultRouteCandidateValidator().validate(
            candidate: outsideRangeCandidate,
            request: fixture.request,
            context: rangeContext
        ) else {
            return XCTFail("a route outside the requested distance range must not be recommended")
        }
    }

    func testRoadSolverReturnsLabelledNearbyAlternativeInsteadOfDiscardingRecognisableCourse() async throws {
        let fixture = try await DemoRouteFixture.heart()
        let solver = MapKitRouteProvider(
            waypointProjector: FixedDistanceWaypointProjector(distanceMeters: 1_450),
            legProvider: StraightWalkingLegProvider()
        )

        let generated = try await solver.generate(fixture.request, context: fixture.planningContext)
        let candidate = try XCTUnwrap(generated.first)

        XCTAssertFalse(fixture.planningContext.distancePreference.contains(candidate.estimatedDistanceMeters))
        XCTAssertEqual(candidate.estimatedDistanceMeters, 1_450, accuracy: 1)
        let score = try DefaultRouteCandidateScorer().score(
            candidate: candidate,
            request: fixture.request,
            context: fixture.planningContext
        )
        XCTAssertGreaterThan(score.shapeFidelity, 0.94)
    }

    func testAllVisibleTemplatesKeepAHighFidelitySilhouetteAtAnyHeading() async throws {
        let provider = DefaultShapeTemplateProvider()
        for template in [ShapeTemplate.heart, .star, .dog, .cat, .fish] {
            let shape = try provider.makeShape(TemplateShapeRequest(template: template))
            let request = try RouteGenerationRequest(shapeSpec: shape, mode: .standard, candidateLimit: 1)
            for heading in [0.0, 45.0, 135.0, 270.0] {
                let context = try RoutePlanningContext(
                    anchor: GeographicPoint(latitude: 37.5665, longitude: 126.9780),
                    targetDistanceMeters: 3_000,
                    headingDegrees: heading
                )
                let candidate = try await SyntheticRouteProvider(context: context).generate(request)[0]
                guard case .feasible(let score) = try DefaultRouteCandidateValidator().validate(
                    candidate: candidate,
                    request: request,
                    context: context
                ) else {
                    return XCTFail("\(template.rawValue) must remain identifiable at heading \(heading)")
                }
                XCTAssertGreaterThan(score.shapeFidelity, 0.94, "\(template.rawValue) lost its silhouette")
            }
        }
    }

    func testMapProjectionMatchesCanvasVerticalDirectionAndKeepsOpenSketchOpen() throws {
        let template = try DefaultShapeTemplateProvider().makeShape(TemplateShapeRequest(template: .heart))
        let request = try RouteGenerationRequest(shapeSpec: template, mode: .standard, candidateLimit: 1)
        let context = try RoutePlanningContext(
            anchor: GeographicPoint(latitude: 37.5665, longitude: 126.9780),
            targetDistanceMeters: 1_000
        )
        let templateWaypoints = try DeterministicWalkingWaypointProjector().waypoints(
            for: request,
            context: context,
            candidateIndex: 0
        )
        XCTAssertEqual(templateWaypoints.count, 7, "A short template must use only its shape-defining vertices")
        XCTAssertEqual(templateWaypoints.first, templateWaypoints.last, "A closed template must remain closed")
        XCTAssertLessThan(try XCTUnwrap(templateWaypoints.first).latitude, context.anchor.latitude)

        let openPath = try NormalizedPath(strokes: [
            NormalizedStroke(points: [
                NormalizedPoint(x: 0.1, y: 0.8),
                NormalizedPoint(x: 0.5, y: 0.2),
                NormalizedPoint(x: 0.9, y: 0.8),
            ]),
        ])
        let sketch = try ShapeSpec(id: ShapeID(), template: nil, origin: .sketch, normalizedPath: openPath)
        let openRequest = try RouteGenerationRequest(shapeSpec: sketch, mode: .standard, candidateLimit: 1)
        let openWaypoints = try DeterministicWalkingWaypointProjector().waypoints(
            for: openRequest,
            context: context,
            candidateIndex: 0
        )
        XCTAssertNotEqual(openWaypoints.first, openWaypoints.last, "An open user stroke must not be closed implicitly")
    }

    func testUnrecognizableStraightRouteIsRejectedEvenWhenDistanceFits() async throws {
        let fixture = try await DemoRouteFixture.heart()
        let center = fixture.planningContext.anchor
        let path = try LocalRoutePath(points: [
            GeographicPoint(latitude: center.latitude, longitude: center.longitude - 0.0045),
            GeographicPoint(latitude: center.latitude, longitude: center.longitude + 0.0045),
        ])
        let candidate = try RouteCandidate(
            id: RouteID(),
            normalizedPath: fixture.shapeSpec.normalizedPath,
            localPath: path,
            estimatedDistanceMeters: fixture.planningContext.targetDistanceMeters,
            score: 1
        )
        guard case .unavailable(.invalidCandidate) = try DefaultRouteCandidateValidator().validate(
            candidate: candidate,
            request: fixture.request,
            context: fixture.planningContext
        ) else {
            return XCTFail("Distance alone must not certify an unrecognizable route")
        }
    }

    func testCoarsePolygonIsNotMislabelledAsAHeart() async throws {
        let fixture = try await DemoRouteFixture.heart()
        let anchor = fixture.planningContext.anchor
        let polygon = [
            (0.20, 0.20),
            (0.78, 0.22),
            (0.82, 0.68),
            (0.58, 0.86),
            (0.28, 0.78),
            (0.14, 0.44),
            (0.20, 0.20),
        ]
        let points = try polygon.map { x, y in
            try GeographicPoint(
                latitude: anchor.latitude + (0.5 - y) * 0.01,
                longitude: anchor.longitude + (x - 0.5) * 0.01
            )
        }
        let candidate = try RouteCandidate(
            id: RouteID(),
            normalizedPath: fixture.shapeSpec.normalizedPath,
            localPath: LocalRoutePath(points: points),
            estimatedDistanceMeters: fixture.planningContext.targetDistanceMeters,
            score: 1
        )
        let broadContext = try RoutePlanningContext(
            anchor: anchor,
            distancePreference: RouteDistancePreference(
                minimumDistanceMeters: 100,
                maximumDistanceMeters: 50_000,
                preferredDistanceMeters: 1_000
            )
        )
        let score = try DefaultRouteCandidateScorer().score(
            candidate: candidate,
            request: fixture.request,
            context: broadContext
        )
        XCTAssertLessThan(score.shapeFidelity, 0.75)

        guard case .unavailable(.invalidCandidate) = try DefaultRouteCandidateValidator().validate(
            candidate: candidate,
            request: fixture.request,
            context: broadContext
        ) else {
            return XCTFail("a coarse polygon must not be presented as a recognisable heart")
        }
    }

    func testLocalRouteProjectRepositoryPersistsAtomicallyAndIsIdempotent() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("RouteCoreTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = try await DemoRouteFixture.heart()
        let project = try RouteProject(shapeSpec: fixture.shapeSpec, selectedCandidate: fixture.candidate)
        let scope = RouteProjectProfileScope(rawValue: UUID(uuidString: "00000000-0000-5000-8000-000000000101")!)
        let repository = LocalRouteProjectRepository(profileScope: scope, storageDirectory: root)
        async let first = repository.persist(project)
        async let second = repository.persist(project)
        let persisted = try await (first, second)
        XCTAssertEqual(persisted.0, persisted.1)
        XCTAssertEqual(persisted.0.projectID.rawValue, persisted.0.quotaConsumptionID.rawValue)
        let persistedProjects = try await repository.projects()
        XCTAssertEqual(persistedProjects, [project])
        let reloaded = LocalRouteProjectRepository(profileScope: scope, storageDirectory: root)
        let reloadedProjects = try await reloaded.projects()
        XCTAssertEqual(reloadedProjects, [project])
    }

    func testProjectStoreCorruptionScopeIsolationAndWriteFailureExposeNoHandoff() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("RouteCoreTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = try await DemoRouteFixture.heart()
        let project = try RouteProject(shapeSpec: fixture.shapeSpec, selectedCandidate: fixture.candidate)
        let one = RouteProjectProfileScope(rawValue: UUID(uuidString: "00000000-0000-5000-8000-000000000111")!)
        let two = RouteProjectProfileScope(rawValue: UUID(uuidString: "00000000-0000-5000-8000-000000000112")!)
        let first = LocalRouteProjectRepository(profileScope: one, storageDirectory: root)
        let second = LocalRouteProjectRepository(profileScope: two, storageDirectory: root)
        _ = try await first.persist(project)
        let isolatedProjects = try await second.projects()
        XCTAssertEqual(isolatedProjects, [])
        let corruptURL = root.appendingPathComponent("route-projects-\(one.rawValue.uuidString.lowercased()).json")
        try Data("not-json".utf8).write(to: corruptURL)
        do { _ = try await first.projects(); XCTFail("corruption must not become an empty store") }
        catch let error as LocalRouteProjectRepositoryError { XCTAssertEqual(error, .corruptStore) }

        let regularFile = root.appendingPathComponent("not-a-directory")
        try Data().write(to: regularFile)
        let failing = LocalRouteProjectRepository(profileScope: RouteProjectProfileScope(), storageDirectory: regularFile)
        do { _ = try await failing.persist(project); XCTFail("failed write must return no consumption handoff") }
        catch let error as LocalRouteProjectRepositoryError { XCTAssertEqual(error, .writeFailed) }
    }
}

@MainActor
private final class FakeLocationBridge: RouteLocationManagerBridging {
    var authorizationStatus: RouteLocationAuthorizationStatus
    private var authorizationCompletion: ((Result<RouteLocationAuthorizationStatus, RoutePlanningIssue>) -> Void)?
    private var locationCompletion: ((Result<GeographicPoint, RoutePlanningIssue>) -> Void)?
    private(set) var didCancel = false
    private(set) var authorizationRequestCount = 0
    private(set) var locationRequestCount = 0

    init(authorizationStatus: RouteLocationAuthorizationStatus = .authorized) {
        self.authorizationStatus = authorizationStatus
    }

    func requestWhenInUseAuthorization(
        _ completion: @escaping (Result<RouteLocationAuthorizationStatus, RoutePlanningIssue>) -> Void
    ) {
        authorizationRequestCount += 1
        authorizationCompletion = completion
    }

    func requestCurrentLocation(_ completion: @escaping (Result<GeographicPoint, RoutePlanningIssue>) -> Void) {
        locationRequestCount += 1
        locationCompletion = completion
    }

    func cancelCurrentLocationRequest() {
        didCancel = true
        let pendingAuthorization = authorizationCompletion
        authorizationCompletion = nil
        pendingAuthorization?(.failure(.locationUnavailable))
        let pendingLocation = locationCompletion
        locationCompletion = nil
        pendingLocation?(.failure(.locationUnavailable))
    }

    func completeAuthorization(_ status: RouteLocationAuthorizationStatus) {
        authorizationStatus = status
        let pending = authorizationCompletion
        authorizationCompletion = nil
        pending?(.success(status))
    }

    func completeLocation(_ result: Result<GeographicPoint, RoutePlanningIssue>) {
        let pending = locationCompletion
        locationCompletion = nil
        pending?(result)
    }

    func complete(_ result: Result<GeographicPoint, RoutePlanningIssue>) {
        completeLocation(result)
    }
}

private struct FailingLegProvider: WalkingRouteLegProviding {
    func walkingLeg(from: GeographicPoint, to: GeographicPoint) async throws -> WalkingRouteLeg { throw RoutePlanningIssue.providerUnavailable }
}

private struct DiscontinuousLegProvider: WalkingRouteLegProviding {
    func walkingLeg(from: GeographicPoint, to: GeographicPoint) async throws -> WalkingRouteLeg {
        try WalkingRouteLeg(points: [try GeographicPoint(latitude: -20, longitude: -20), try GeographicPoint(latitude: -20.001, longitude: -20.001)])
    }
}

private struct HeadingSensitiveWaypointProjector: WalkingRouteWaypointProjecting {
    func waypoints(
        for request: RouteGenerationRequest,
        context: RoutePlanningContext,
        candidateIndex: Int
    ) throws -> [GeographicPoint] {
        if context.headingDegrees < 1 { throw RoutePlanningIssue.noCandidate }
        return try DeterministicWalkingWaypointProjector().waypoints(
            for: request,
            context: context,
            candidateIndex: candidateIndex
        )
    }
}

private struct StraightWalkingLegProvider: WalkingRouteLegProviding {
    func walkingLeg(from source: GeographicPoint, to destination: GeographicPoint) async throws -> WalkingRouteLeg {
        try WalkingRouteLeg(points: [source, destination])
    }
}

private struct FixedDistanceWaypointProjector: WalkingRouteWaypointProjecting {
    let distanceMeters: Double

    func waypoints(
        for request: RouteGenerationRequest,
        context: RoutePlanningContext,
        candidateIndex: Int
    ) throws -> [GeographicPoint] {
        let fixedContext = try RoutePlanningContext(
            anchor: context.anchor,
            targetDistanceMeters: distanceMeters,
            headingDegrees: context.headingDegrees
        )
        return try DeterministicWalkingWaypointProjector().waypoints(
            for: request,
            context: fixedContext,
            candidateIndex: candidateIndex
        )
    }
}

import CoreLocation
import Foundation
import MapKit
import Observation
import PhotosUI
import SwiftUI
import UIKit
import AppCore
import DesignSystem
import Domain
import PurchaseKit
import RouteCore
import ShapeIntelligence

public enum FeatureCreateBoundary { public static let isBootstrap = false }

public enum CreateLocationSource: String, CaseIterable, Identifiable, Sendable {
    case current, search, mapCenter, pin
    public var id: String { rawValue }

    fileprivate var routeSource: RouteLocationSource {
        switch self {
        case .current: .currentLocation
        case .search: .searchResult
        case .mapCenter: .mapCenter
        case .pin: .droppedPin
        }
    }
}

public enum CreateProjectMode: String, CaseIterable, Identifiable, Sendable { case standard, precision; public var id: String { rawValue } }

public enum CreateGenerationFailure: Equatable, Sendable {
    case locationPermissionRequired
    case searchFailed
    case mapKitUnavailable
    case noRoadRoute
    case invalidRoadRoute

    fileprivate var message: String {
        switch self {
        case .locationPermissionRequired:
            SRStrings.localized("Current-location permission is needed. Allow it, or use Search, Map Center, or a Pin.", "현재 위치 권한이 필요합니다. 권한을 허용하거나 검색, 지도 중심, 핀을 사용하세요.")
        case .searchFailed:
            SRStrings.localized("We couldn't find that place in Apple Maps. Try a more specific area.", "Apple 지도에서 해당 장소를 찾지 못했습니다. 더 구체적인 지역을 검색하세요.")
        case .mapKitUnavailable:
            SRStrings.localized("MapKit Directions is unavailable. Check your connection and try again.", "MapKit 길찾기를 사용할 수 없습니다. 연결을 확인하고 다시 시도하세요.")
        case .noRoadRoute:
            SRStrings.localized("MapKit found no walking route matching this area. Move the center, search, or drop a pin.", "MapKit에서 이 지역에 맞는 도보 경로를 찾지 못했습니다. 지도 중심을 옮기거나 검색 또는 핀을 사용하세요.")
        case .invalidRoadRoute:
            SRStrings.localized("MapKit routes did not preserve the requested shape and distance. Try another nearby area.", "MapKit 경로가 요청한 모양과 거리를 유지하지 못했습니다. 가까운 다른 지역을 시도하세요.")
        }
    }
}

public struct GeneratedRoute: Equatable, Sendable {
    public let candidate: RouteCandidate
    public let display: RouteDisplayModel
    public init(candidate: RouteCandidate, display: RouteDisplayModel) { self.candidate = candidate; self.display = display }
}

public protocol RouteExperienceProviding: Sendable {
    func generateCandidates(anchor: RouteLocationAnchor, shapeSpec: ShapeSpec, shapeLabel: String, mode: CreateProjectMode, candidateLimit: Int) async throws -> [GeneratedRoute]
}

/// Production route boundary. The only geographic output comes from MapKit walking legs; shape
/// intelligence supplies a normalized template, never coordinates.
public struct MapKitRouteExperience: RouteExperienceProviding {
    public init() {}

    public func generateCandidates(anchor: RouteLocationAnchor, shapeSpec: ShapeSpec, shapeLabel: String, mode: CreateProjectMode, candidateLimit: Int) async throws -> [GeneratedRoute] {
        let request = try RouteGenerationRequest(shapeSpec: shapeSpec, mode: mode == .standard ? .standard : .enhanced, candidateLimit: candidateLimit)
        let context = try RoutePlanningContext(anchor: anchor, targetDistanceMeters: mode == .standard ? 3_000 : 5_000)
        let routes = try await MapKitRouteProvider().generate(request, context: context)
        guard routes.count == candidateLimit else { throw RoutePlanningIssue.noCandidate }
        return routes.enumerated().map { offset, candidate in
            GeneratedRoute(candidate: candidate, display: RouteDisplayModel(id: candidate.id.rawValue, titleKey: "\(shapeLabel) walking route \(offset + 1)", distanceMeters: candidate.estimatedDistanceMeters, shapeScore: Int(candidate.score.rounded()), isDemo: false))
        }
    }
}

/// Explicit offline fallback for Demo Mode only. It is never selected automatically after a
/// MapKit failure, so a demo candidate cannot be mistaken for a road-valid course.
public struct DemoRouteExperience: RouteExperienceProviding {
    public init() {}

    public func generateCandidates(anchor: RouteLocationAnchor, shapeSpec: ShapeSpec, shapeLabel: String, mode: CreateProjectMode, candidateLimit: Int) async throws -> [GeneratedRoute] {
        let request = try RouteGenerationRequest(shapeSpec: shapeSpec, mode: mode == .standard ? .standard : .enhanced, candidateLimit: candidateLimit)
        let context = try RoutePlanningContext(anchor: anchor, targetDistanceMeters: mode == .standard ? 3_000 : 5_000)
        return try await SyntheticRouteProvider(context: context).generate(request).enumerated().map { index, candidate in
            GeneratedRoute(candidate: candidate, display: RouteDisplayModel(id: candidate.id.rawValue, titleKey: index == 0 ? "\(shapeLabel) demo loop" : "\(shapeLabel) demo \(index + 1)", distanceMeters: candidate.estimatedDistanceMeters, shapeScore: Int(candidate.score.rounded()), isDemo: true))
        }
    }
}

public struct RouteProject: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let distanceMeters: Double
    public let isPrecision: Bool
    /// True only for the explicitly selected deterministic offline demo.
    /// Older local project files decode this optional field as a road-route project.
    public let isOfflineDemo: Bool?
    /// Raw geographic geometry is stored in the local project file only and is never part of a room capsule.
    public let routeCandidate: RouteCandidate?
    public init(candidate: RouteDisplayModel, routeCandidate: RouteCandidate, isPrecision: Bool) {
        id = candidate.id; title = candidate.titleKey; distanceMeters = candidate.distanceMeters; self.isPrecision = isPrecision; isOfflineDemo = candidate.isDemo; self.routeCandidate = routeCandidate
    }
}

public actor RouteProjectRepository {
    private let fileURL: URL
    public init(fileURL: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("ShapeRoom/projects.json")) { self.fileURL = fileURL }
    public func projects() -> [RouteProject] { (try? JSONDecoder().decode([RouteProject].self, from: Data(contentsOf: fileURL))) ?? [] }
    /// Idempotent local persistence completes before quota consumption.
    public func save(_ project: RouteProject) throws {
        var values = projects()
        if !values.contains(where: { $0.id == project.id }) {
            values.append(project)
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(values).write(to: fileURL, options: .atomic)
        }
    }
}

@MainActor @Observable
public final class CreateViewModel {
    public enum Phase: Equatable, Sendable { case draft, generating, candidates([RouteDisplayModel]), selected(RouteDisplayModel), quotaExceeded(CreateProjectMode), error(CreateGenerationFailure) }

    public var locationSource: CreateLocationSource = .mapCenter
    public var mode: CreateProjectMode = .standard
    public var shapeTemplate: ShapeTemplate = .heart
    public var naturalLanguageInput = ""
    public private(set) var intentHint: String?
    public private(set) var inputStatus: String?
    public private(set) var mapCenter = CLLocationCoordinate2D(latitude: 37.5665, longitude: 126.9780)
    public private(set) var selectedSearchAnchor: RouteLocationAnchor?
    public private(set) var droppedPinAnchor: RouteLocationAnchor?
    public private(set) var phase: Phase = .draft
    public private(set) var standardRemaining = 4
    public private(set) var precisionRemaining = 1
    public private(set) var isUsingOfflineDemo = false
    public private(set) var lastPersistedProject: RouteProject?
    public private(set) var routeOverlays: [RouteCandidate] = []
    public private(set) var isFollowingReceivedRoute = false
    public var isPro: Bool { purchaseState == .pro }

    private let productionRoutes: any RouteExperienceProviding
    private let demoRoutes: any RouteExperienceProviding
    private let quotaLedger: ProjectQuotaLedger
    private let projects: RouteProjectRepository
    public private(set) var purchaseState: PurchaseState
    private let purchaseProvider: (any PurchaseProviding)?
    private var generatedCandidates: [UUID: RouteCandidate] = [:]
    private var customShapeSpec: ShapeSpec?
    private var lastAnchor: RouteLocationAnchor?
    private var lastShapeSpec: ShapeSpec?

    public init(
        productionRoutes: any RouteExperienceProviding = MapKitRouteExperience(),
        demoRoutes: any RouteExperienceProviding = DemoRouteExperience(),
        quotaLedger: ProjectQuotaLedger = ProjectQuotaLedger(),
        projects: RouteProjectRepository = RouteProjectRepository(),
        purchaseState: PurchaseState = .free,
        purchaseProvider: (any PurchaseProviding)? = nil,
        receivedCapsule: RouteCapsule? = nil
    ) {
        self.productionRoutes = productionRoutes
        self.demoRoutes = demoRoutes
        self.quotaLedger = quotaLedger
        self.projects = projects
        self.purchaseState = purchaseState
        self.purchaseProvider = purchaseProvider
        if let receivedCapsule {
            customShapeSpec = try? ShapeSpec(id: receivedCapsule.shapeID, template: nil, origin: .intent, normalizedPath: receivedCapsule.normalizedPath)
            isFollowingReceivedRoute = customShapeSpec != nil
            inputStatus = SRStrings.localized("Received room route loaded. Choose where you want to follow it; received Follow does not use project quota.", "받은 룸 코스를 불러왔습니다. 따라갈 위치를 선택하세요. 받은 코스 Follow는 프로젝트 할당량을 사용하지 않습니다.")
        }
    }

    public func updateMapCenter(_ coordinate: CLLocationCoordinate2D) {
        guard CLLocationCoordinate2DIsValid(coordinate) else { return }
        mapCenter = coordinate
        if locationSource == .mapCenter { phase = .draft }
    }

    public func setDroppedPin(_ coordinate: CLLocationCoordinate2D) {
        guard let point = try? GeographicPoint(latitude: coordinate.latitude, longitude: coordinate.longitude) else { return }
        droppedPinAnchor = RouteLocationAnchor(source: .droppedPin, coordinate: point, label: "Pinned area")
        mapCenter = coordinate
        locationSource = .pin
        phase = .draft
    }

    public func searchForAnchor(query: String) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        do {
            let response = try await MKLocalSearch(request: request).start()
            guard let item = response.mapItems.first,
                  let point = try? GeographicPoint(latitude: item.placemark.coordinate.latitude, longitude: item.placemark.coordinate.longitude) else {
                phase = .error(.searchFailed)
                return
            }
            selectedSearchAnchor = RouteLocationAnchor(source: .searchResult, coordinate: point, label: item.name)
            mapCenter = item.placemark.coordinate
            locationSource = .search
            phase = .draft
        } catch {
            phase = .error(.searchFailed)
        }
    }

    public func applyNaturalLanguageIntent() async {
        do {
            let (intent, provider) = try await interpretNaturalLanguageLocally()
            if let template = intent.suggestedTemplate {
                shapeTemplate = template
                customShapeSpec = nil
                isFollowingReceivedRoute = false
                intentHint = SRStrings.localized("Suggested \(template.rawValue)", "추천 모양: \(template.rawValue)")
                inputStatus = provider == .foundationModels
                    ? SRStrings.localized("Interpreted on device with Apple Foundation Models.", "Apple Foundation Models로 기기 안에서 해석했습니다.")
                    : SRStrings.localized("Interpreted locally without an external model.", "외부 모델 없이 로컬에서 해석했습니다.")
            } else {
                intentHint = SRStrings.localized("Choose a template to continue", "계속하려면 템플릿을 선택하세요")
                inputStatus = SRStrings.localized("No supported shape was found in the local allow-list.", "로컬 지원 모양 목록에서 일치하는 모양을 찾지 못했습니다.")
            }
        } catch {
            intentHint = SRStrings.localized("Intent is unavailable", "의도 해석을 사용할 수 없습니다")
        }
    }

    private func interpretNaturalLanguageLocally() async throws -> (ShapeIntent, ShapeIntentProviderKind) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if let intent = try? await FoundationModelsShapeIntentInterpreter().interpretLocally(text: naturalLanguageInput) {
                return (intent, .foundationModels)
            }
        }
        #endif
        let intent = try await DeterministicShapeIntentInterpreter().interpretLocally(text: naturalLanguageInput)
        return (intent, .deterministic)
    }

    public func analyzePhoto(_ data: Data) {
        guard isPro, let image = UIImage(data: data)?.cgImage else { inputStatus = SRStrings.localized("The selected image could not be read.", "선택한 이미지를 읽을 수 없습니다."); return }
        do {
            let intent = try CoreMLVisionShapeIntentInterpreter().classify(image: image)
            guard let template = intent.suggestedTemplate else { inputStatus = SRStrings.localized("No supported shape was found. Try a clearer silhouette.", "지원하는 모양을 찾지 못했습니다. 윤곽이 선명한 사진을 사용하세요."); return }
            shapeTemplate = template
            customShapeSpec = nil
            isFollowingReceivedRoute = false
            inputStatus = SRStrings.localized("Photo suggested \(template.rawValue).", "사진 추천 모양: \(template.rawValue)")
        } catch { inputStatus = SRStrings.localized("On-device photo analysis is unavailable.", "온디바이스 사진 분석을 사용할 수 없습니다.") }
    }

    public func applyCanvas(points: [CGPoint]) {
        guard isPro, points.count >= 2 else { inputStatus = SRStrings.localized("Draw a longer shape before using Canvas Finder.", "Canvas Finder를 사용하려면 모양을 더 길게 그리세요."); return }
        do {
            let input = SketchStrokeInput(points: points.map { RawCanvasPoint(x: $0.x, y: $0.y) })
            let normalized = try DefaultSketchNormalizer().normalize([input])
            customShapeSpec = try ShapeSpec(id: ShapeID(), template: nil, origin: .sketch, normalizedPath: normalized.normalizedPath)
            isFollowingReceivedRoute = false
            inputStatus = SRStrings.localized("Canvas Finder prepared a local custom shape.", "Canvas Finder가 로컬 사용자 모양을 준비했습니다.")
            phase = .draft
        } catch { inputStatus = SRStrings.localized("This sketch could not be normalized.", "이 스케치를 정규화할 수 없습니다.") }
    }

    public func resetCustomShape() { customShapeSpec = nil; isFollowingReceivedRoute = false }

    public func useOfflineDemoFallback() {
        isUsingOfflineDemo = true
        phase = .draft
    }

    public func returnToRoadRoutes() {
        isUsingOfflineDemo = false
        phase = .draft
    }

    public func refreshEntitlements() async {
        if let purchaseProvider {
            let refreshed = await purchaseProvider.state()
            if refreshed == .free || refreshed == .pro { purchaseState = refreshed }
        }
        let snapshot = await quotaLedger.snapshot(state: purchaseState)
        standardRemaining = snapshot.standardRemaining
        precisionRemaining = snapshot.precisionRemaining
    }

    public func generate() async {
        phase = .generating
        do {
            try Task.checkCancellation()
            await refreshEntitlements()
            let snapshot = await quotaLedger.snapshot(state: purchaseState)
            standardRemaining = snapshot.standardRemaining
            precisionRemaining = snapshot.precisionRemaining
            guard isFollowingReceivedRoute || mode != .standard || snapshot.standardRemaining > 0 else {
                phase = .quotaExceeded(.standard)
                return
            }
            guard isFollowingReceivedRoute || mode != .precision || snapshot.precisionRemaining > 0 else {
                phase = .quotaExceeded(.precision)
                return
            }
            let count = isFollowingReceivedRoute ? 1 : candidateLimit(for: purchaseState)
            let anchor: RouteLocationAnchor
            if isUsingOfflineDemo, locationSource == .current {
                anchor = try RouteLocationAnchor(source: .mapCenter, coordinate: GeographicPoint(latitude: mapCenter.latitude, longitude: mapCenter.longitude), label: "Offline Demo anchor")
            } else {
                anchor = try await resolveAnchor()
            }
            let provider = isUsingOfflineDemo ? demoRoutes : productionRoutes
            let shape = try customShapeSpec ?? DefaultShapeTemplateProvider().makeShape(TemplateShapeRequest(template: shapeTemplate))
            let label = customShapeSpec == nil ? shapeTemplate.rawValue.capitalized : "Custom canvas"
            let generated = try await provider.generateCandidates(anchor: anchor, shapeSpec: shape, shapeLabel: label, mode: mode, candidateLimit: count)
            guard generated.count == count else { phase = .error(.noRoadRoute); return }
            lastAnchor = anchor
            lastShapeSpec = shape
            generatedCandidates = Dictionary(uniqueKeysWithValues: generated.map { ($0.display.id, $0.candidate) })
            routeOverlays = generated.map(\.candidate)
            phase = .candidates(generated.map(\.display))
        } catch is CancellationError {
            phase = .draft
        } catch {
            phase = .error(generationFailure(from: error))
        }
    }

    public func select(_ candidate: RouteDisplayModel) {
        if let route = generatedCandidates[candidate.id] { routeOverlays = [route] }
        phase = .selected(candidate)
    }

    public func forkSelectedCandidate() {
        guard isPro, case .selected(let selected) = phase, let source = generatedCandidates[selected.id],
              let fork = try? RouteCandidate(id: RouteID(), normalizedPath: source.normalizedPath, localPath: source.localPath, estimatedDistanceMeters: source.estimatedDistanceMeters, score: source.score) else { return }
        generatedCandidates[fork.id.rawValue] = fork
        routeOverlays.append(fork)
        phase = .selected(RouteDisplayModel(id: fork.id.rawValue, titleKey: "\(selected.titleKey) — Fork", distanceMeters: selected.distanceMeters, shapeScore: selected.shapeScore, isDemo: selected.isDemo))
    }

    /// Regenerates a road-valid alternative from a locally transformed shape. The edit never
    /// mutates the existing candidate or splices a straight line across the road network.
    public func regenerateEditedSegment() async {
        guard isPro, case .selected = phase, let anchor = lastAnchor, let shape = lastShapeSpec else { return }
        phase = .generating
        do {
            let adjustedPath = try DefaultShapeTransformer().apply(ShapeTransform(rotationRadians: .pi / 24), to: shape.normalizedPath)
            let adjustedShape = try ShapeSpec(id: ShapeID(), template: shape.template, origin: shape.origin, normalizedPath: adjustedPath)
            let provider = isUsingOfflineDemo ? demoRoutes : productionRoutes
            guard let generated = try await provider.generateCandidates(anchor: anchor, shapeSpec: adjustedShape, shapeLabel: "Edited segment", mode: mode, candidateLimit: 1).first else { phase = .error(.noRoadRoute); return }
            lastShapeSpec = adjustedShape
            generatedCandidates[generated.display.id] = generated.candidate
            routeOverlays = [generated.candidate]
            phase = .selected(generated.display)
        } catch { phase = .error(generationFailure(from: error)) }
    }

    /// Quota changes only after the local project save succeeds, never while generating or cancelling.
    public func persistSelectedProject() async -> Bool {
        guard case .selected(let candidate) = phase else { return false }
        guard let routeCandidate = generatedCandidates[candidate.id] else { return false }
        let beforeSave = await quotaLedger.snapshot(state: purchaseState)
        guard isFollowingReceivedRoute || (mode == .standard ? beforeSave.standardRemaining > 0 : beforeSave.precisionRemaining > 0) else {
            phase = .quotaExceeded(mode)
            return false
        }
        let project = RouteProject(candidate: candidate, routeCandidate: routeCandidate, isPrecision: mode == .precision)
        do { try await projects.save(project) } catch { return false }
        if isFollowingReceivedRoute {
            lastPersistedProject = project
            return true
        }
        let event: QuotaConsumption = mode == .standard ? .standardProject : .precisionProject
        let persisted = await quotaLedger.consumeAfterSuccessfulPersistence(event, state: purchaseState, persistenceID: candidate.id)
        let snapshot = await quotaLedger.snapshot(state: purchaseState)
        standardRemaining = snapshot.standardRemaining
        precisionRemaining = snapshot.precisionRemaining
        lastPersistedProject = project
        return persisted
    }

    public func cancel() { phase = .draft }

    private func candidateLimit(for state: PurchaseState) -> Int {
        guard state == .pro else { return 1 }
        return mode == .precision ? 5 : 3
    }

    private func resolveAnchor() async throws -> RouteLocationAnchor {
        switch locationSource {
        case .current:
            let anchor = try await CurrentLocationAnchorProvider().resolveAnchor()
            mapCenter = CLLocationCoordinate2D(latitude: anchor.coordinate.latitude, longitude: anchor.coordinate.longitude)
            return anchor
        case .search:
            guard let selectedSearchAnchor else { throw RoutePlanningIssue.locationUnavailable }
            return selectedSearchAnchor
        case .mapCenter:
            return try RouteLocationAnchor(source: .mapCenter, coordinate: GeographicPoint(latitude: mapCenter.latitude, longitude: mapCenter.longitude), label: "Map center")
        case .pin:
            guard let droppedPinAnchor else { throw RoutePlanningIssue.locationUnavailable }
            return droppedPinAnchor
        }
    }

    private func generationFailure(from error: Error) -> CreateGenerationFailure {
        guard let issue = error as? RoutePlanningIssue else { return .mapKitUnavailable }
        switch issue {
        case .locationUnavailable: return .locationPermissionRequired
        case .providerUnavailable: return .mapKitUnavailable
        case .invalidCandidate: return .invalidRoadRoute
        case .noCandidate, .invalidContext, .unsupportedCapability: return .noRoadRoute
        }
    }
}

public struct CreateHomeView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var model: CreateViewModel
    @State private var cameraPosition = MapCameraPosition.region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 37.5665, longitude: 126.9780), span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)))
    @State private var searchQuery = ""
    @State private var locationManager = CLLocationManager()
    private let onDemoReady: () -> Void
    private let onRequestPro: () -> Void
    private let onProjectReady: (RouteProject) -> Void

    public init(receivedCapsule: RouteCapsule? = nil, onDemoReady: @escaping () -> Void, onRequestPro: @escaping () -> Void = {}, onProjectReady: @escaping (RouteProject) -> Void = { _ in }) {
        if ProcessInfo.processInfo.arguments.contains("-SRDemoFixture") {
            let processID = ProcessInfo.processInfo.processIdentifier
            let ledger = ProjectQuotaLedger(namespace: "shaperoom.ui-demo.\(processID)")
            let projectURL = FileManager.default.temporaryDirectory.appendingPathComponent("ShapeRoom-ui-demo-\(processID).json")
            _model = State(initialValue: CreateViewModel(quotaLedger: ledger, projects: RouteProjectRepository(fileURL: projectURL), receivedCapsule: receivedCapsule))
        } else {
            _model = State(initialValue: CreateViewModel(purchaseProvider: StoreKitPurchaseProvider(), receivedCapsule: receivedCapsule))
        }
        self.onDemoReady = onDemoReady
        self.onRequestPro = onRequestPro
        self.onProjectReady = onProjectReady
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                    CreateHeader(isUsingOfflineDemo: model.isUsingOfflineDemo, isFollowingReceivedRoute: model.isFollowingReceivedRoute, demoFixtureAvailable: ProcessInfo.processInfo.arguments.contains("-SRDemoFixture"), useRoadRoutes: model.returnToRoadRoutes, useOfflineDemo: model.useOfflineDemoFallback)
                    CreateMapSection(
                        locationSource: binding(\CreateViewModel.locationSource),
                        cameraPosition: $cameraPosition,
                        searchQuery: $searchQuery,
                        usesDemoFixture: model.isUsingOfflineDemo,
                        pinCoordinate: model.droppedPinAnchor.map { CLLocationCoordinate2D(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) },
                        routeCandidates: model.routeOverlays,
                        requestLocationPermission: { locationManager.requestWhenInUseAuthorization() },
                        search: { Task { await model.searchForAnchor(query: searchQuery) } },
                        mapCenterChanged: model.updateMapCenter,
                        pinDropped: model.setDroppedPin
                    )
                    CreatePhaseSection(phase: model.phase, select: model.select, useOfflineDemo: model.useOfflineDemoFallback, requestPro: onRequestPro)
                    CreateShapeInputSection(
                        template: binding(\CreateViewModel.shapeTemplate),
                        naturalLanguageInput: binding(\CreateViewModel.naturalLanguageInput),
                        intentHint: model.intentHint,
                        inputStatus: model.inputStatus,
                        isPro: model.isPro,
                        applyIntent: { Task { await model.applyNaturalLanguageIntent() } },
                        analyzePhoto: model.analyzePhoto,
                        applyCanvas: model.applyCanvas,
                        resetCustomShape: model.resetCustomShape,
                        requestPro: onRequestPro
                    )
                    CreateModeSection(mode: binding(\CreateViewModel.mode), isPro: model.isPro, standardRemaining: model.standardRemaining, precisionRemaining: model.precisionRemaining, requestPro: onRequestPro)
                    CreateAdvancedProSection(isPro: model.isPro, editSegment: { Task { await model.regenerateEditedSegment() } }, forkRoute: model.forkSelectedCandidate, requestPro: onRequestPro)
                    CreateQuotaFooter(standardRemaining: model.standardRemaining, precisionRemaining: model.precisionRemaining)
                }
                .padding(.horizontal, SRTokens.spacing(.four))
                .padding(.top, SRTokens.spacing(.four))
                .padding(.bottom, 112)
            }
            primaryActionBar
                .padding(.horizontal, SRTokens.spacing(.four))
                .padding(.bottom, SRTokens.spacing(.three))
        }
            .task { await model.refreshEntitlements() }
            .onChange(of: [model.mapCenter.latitude, model.mapCenter.longitude]) { _, values in
                guard values.count == 2 else { return }
                cameraPosition = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: values[0], longitude: values[1]), span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)))
            }
            .onChange(of: model.routeOverlays) { _, routes in
                guard let region = Self.region(fitting: routes.flatMap(\.localPath.points)) else { return }
                cameraPosition = .region(region)
            }
    }

    @ViewBuilder
    private var primaryActionBar: some View {
        SRFloatingActionBar {
            switch model.phase {
            case .draft:
                SRButton(title: SRStrings.text("create.generate"), systemImage: "point.topleft.down.to.point.bottomright.curvepath", style: .primary, size: .large, accessibilityHint: "Generate MapKit walking route candidates") { Task { await model.generate() } }
                    .accessibilityIdentifier("demo.choose")
            case .generating:
                SRButton(title: SRStrings.localized("Building road routes", "도로 경로 만드는 중"), systemImage: "map", style: .primary, size: .large, isLoading: true, isDisabled: true, accessibilityHint: "MapKit route generation is in progress", action: {})
            case .candidates:
                SRButton(title: SRStrings.localized("Choose a route above", "위에서 경로를 선택하세요"), systemImage: "hand.tap", style: .secondary, size: .large, isDisabled: true, accessibilityHint: "Select one route candidate", action: {})
            case .selected:
                SRButton(title: SRStrings.localized("Save and continue", "저장하고 계속"), systemImage: "figure.run", style: .primary, size: .large, accessibilityHint: "Save this local route project and continue") { Task { await saveAndContinue() } }
                    .accessibilityIdentifier("demo.start")
            case .quotaExceeded:
                SRButton(title: SRStrings.localized("Compare Pro plans", "Pro 요금제 비교"), systemImage: "crown.fill", style: .primary, size: .large, accessibilityHint: "Open the Pro plan sheet", action: onRequestPro)
                    .accessibilityIdentifier("create.quota-pro")
            case .error:
                SRButton(title: SRStrings.text("retry"), systemImage: "arrow.clockwise", style: .primary, size: .large, accessibilityHint: "Retry MapKit route generation") { Task { await model.generate() } }
                    .accessibilityIdentifier("retry")
            }
        }
    }

    private func saveAndContinue() async {
        guard await model.persistSelectedProject(), let project = model.lastPersistedProject else { return }
        onProjectReady(project)
        onDemoReady()
    }

    private func binding<Value>(_ keyPath: ReferenceWritableKeyPath<CreateViewModel, Value>) -> Binding<Value> {
        Binding(get: { model[keyPath: keyPath] }, set: { model[keyPath: keyPath] = $0 })
    }
    private static func region(fitting points: [GeographicPoint]) -> MKCoordinateRegion? {
        guard !points.isEmpty else { return nil }
        let latitudes = points.map(\.latitude), longitudes = points.map(\.longitude)
        let minLat = latitudes.min()!, maxLat = latitudes.max()!, minLon = longitudes.min()!, maxLon = longitudes.max()!
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2), span: MKCoordinateSpan(latitudeDelta: max(0.006, (maxLat - minLat) * 1.25), longitudeDelta: max(0.006, (maxLon - minLon) * 1.25)))
    }
}

private struct CreateHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    let isUsingOfflineDemo: Bool
    let isFollowingReceivedRoute: Bool
    let demoFixtureAvailable: Bool
    let useRoadRoutes: () -> Void
    let useOfflineDemo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            HStack {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                    Text("CREATE / 01")
                        .font(SRTokens.font(.badge))
                        .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                    Text(SRStrings.text("create.title"))
                        .font(SRTokens.font(.display))
                        .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
                        .accessibilityIdentifier("tab.create")
                }
                Spacer()
                Image(systemName: "scribble.variable")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(SRTokens.color(.inkRouteSecondary, scheme: colorScheme))
                    .accessibilityHidden(true)
            }
            Text(SRStrings.localized("Place the shape on a real walking network.", "모양을 실제 도보 경로 위에 놓으세요."))
                .font(SRTokens.font(.body))
                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            if isFollowingReceivedRoute {
                Label(SRStrings.localized("Received room route · Follow is quota-free", "받은 룸 코스 · Follow 할당량 차감 없음"), systemImage: "person.3.sequence.fill")
                    .font(SRTokens.font(.caption))
                    .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
            }
            if isUsingOfflineDemo {
                Label(SRStrings.localized("Offline Demo Mode — no MapKit route is being requested", "오프라인 데모 모드 — MapKit 경로를 요청하지 않습니다"), systemImage: "play.circle.fill")
                    .font(SRTokens.font(.caption))
                    .foregroundStyle(SRTokens.color(.semanticWarning, scheme: colorScheme))
                SRChip(role: .action, title: SRStrings.localized("Use road routes", "도로 경로 사용"), systemImage: "map", isSelected: false, isDisabled: false, accessibilityHint: "Return to MapKit road routes", action: useRoadRoutes)
                    .accessibilityIdentifier("create.use-road-routes")
            } else if demoFixtureAvailable {
                SRChip(role: .action, title: SRStrings.localized("Offline sample", "오프라인 샘플"), systemImage: "shippingbox", isSelected: false, isDisabled: false, accessibilityHint: "Use explicit deterministic sample data", action: useOfflineDemo)
                    .accessibilityIdentifier("create.offline-demo")
            }
        }
    }
}

private struct CreateMapSection: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var locationSource: CreateLocationSource
    @Binding var cameraPosition: MapCameraPosition
    @Binding var searchQuery: String
    let usesDemoFixture: Bool
    let pinCoordinate: CLLocationCoordinate2D?
    let routeCandidates: [RouteCandidate]
    let requestLocationPermission: () -> Void
    let search: () -> Void
    let mapCenterChanged: (CLLocationCoordinate2D) -> Void
    let pinDropped: (CLLocationCoordinate2D) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            HStack {
                Text(SRStrings.localized("Start area", "시작 지역"))
                    .font(SRTokens.font(.title3))
                    .accessibilityIdentifier("create.location-source")
                Spacer()
                Text(locationLabel)
                    .font(SRTokens.font(.caption))
                    .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: SRTokens.spacing(.two)) {
                    ForEach(CreateLocationSource.allCases) { source in
                        SRChip(role: .selectable, title: compactLabel(source), systemImage: icon(source), isSelected: locationSource == source, isDisabled: false, accessibilityHint: "Use this start area source") { locationSource = source }
                            .accessibilityIdentifier("create.location-source.\(source.rawValue)")
                    }
                }
            }
            if locationSource == .search {
                HStack(alignment: .bottom, spacing: SRTokens.spacing(.two)) {
                    SRTextInput(title: SRStrings.localized("Find a place", "장소 찾기"), placeholder: SRStrings.localized("Neighborhood, park, or address", "동네, 공원 또는 주소"), systemImage: "magnifyingglass", text: $searchQuery)
                        .accessibilityIdentifier("create.search-field")
                    SRButton(title: SRStrings.localized("Search", "검색"), systemImage: "arrow.right", style: .secondary, accessibilityHint: "Search this place in Apple Maps", action: search)
                        .frame(width: 116)
                        .accessibilityIdentifier("create.search")
                }
            }
            if locationSource == .current {
                SRCard(variant: .privacy, isTappable: false, accessibilityLabel: SRStrings.localized("Location permission primer", "위치 권한 안내")) {
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                        Label(SRStrings.localized("Use my position for this start", "현재 위치를 시작점으로 사용"), systemImage: "location.fill")
                            .font(SRTokens.font(.bodyEmphasis))
                        Text(SRStrings.localized("Nothing is requested on launch. You can keep using Search, Center, or Pin without location access.", "앱 실행 시에는 권한을 요청하지 않습니다. 위치 권한 없이 검색, 지도 중심, 핀을 계속 사용할 수 있습니다."))
                            .font(SRTokens.font(.caption))
                            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                        SRButton(title: SRStrings.localized("Allow when I choose", "선택하고 위치 허용"), systemImage: "location.circle", style: .secondary, accessibilityHint: "Request when-in-use location permission", action: requestLocationPermission)
                            .accessibilityIdentifier("create.location-primer")
                    }
                }
            }
            if usesDemoFixture {
                DemoRouteMapPlaceholder(routeCandidates: routeCandidates)
            } else {
                MapReader { proxy in
                    Map(position: $cameraPosition) {
                        if let pinCoordinate { Marker(SRStrings.localized("Pinned start", "핀 시작점"), coordinate: pinCoordinate).tint(SRTokens.color(.inkRouteVisited, scheme: colorScheme)) }
                        ForEach(Array(routeCandidates.enumerated()), id: \.element.id) { index, candidate in
                            MapPolyline(coordinates: candidate.localPath.points.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) })
                                .stroke(index == 0 ? SRTokens.color(.inkRoute, scheme: colorScheme) : SRTokens.color(.inkRouteSecondary, scheme: colorScheme), lineWidth: index == 0 ? 8 : 5)
                            if let start = candidate.localPath.points.first {
                                Marker(SRStrings.localized("Route start", "경로 시작"), coordinate: CLLocationCoordinate2D(latitude: start.latitude, longitude: start.longitude))
                                    .tint(SRTokens.color(.inkRoute, scheme: colorScheme))
                            }
                        }
                    }
                    .mapStyle(.standard(elevation: .realistic, emphasis: .muted, pointsOfInterest: .excludingAll))
                    .onTapGesture { point in
                        guard locationSource == .pin else { return }
                        if let coordinate = proxy.convert(point, from: .local) { pinDropped(coordinate) }
                    }
                    .onMapCameraChange(frequency: .onEnd) { context in mapCenterChanged(context.region.center) }
                }
                .frame(height: 390)
                .clipShape(RoundedRectangle(cornerRadius: SRTokens.radius(.sheetSection), style: .continuous))
                .overlay(alignment: .center) {
                    if locationSource == .mapCenter {
                        Image(systemName: "scope")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                            .padding(SRTokens.spacing(.two))
                            .background(SRTokens.color(.backgroundMapControl, scheme: colorScheme), in: Circle())
                            .allowsHitTesting(false)
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: SRTokens.radius(.sheetSection), style: .continuous)
                        .stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1)
                }
                .accessibilityLabel(SRStrings.localized("Interactive route planning map", "대화형 경로 계획 지도"))
                .accessibilityIdentifier("create.map")
            }
        }
    }

    private var locationLabel: String {
        switch locationSource {
        case .current: return SRStrings.localized("permission on demand", "선택 시 권한 요청")
        case .search: return SRStrings.localized("Apple Maps search", "Apple 지도 검색")
        case .mapCenter: return SRStrings.localized("move the map", "지도를 이동")
        case .pin: return SRStrings.localized("tap the map", "지도를 탭")
        }
    }

    private func compactLabel(_ source: CreateLocationSource) -> String {
        switch source {
        case .current: SRStrings.localized("Current", "현재")
        case .search: SRStrings.localized("Search", "검색")
        case .mapCenter: SRStrings.localized("Center", "중심")
        case .pin: SRStrings.localized("Pin", "핀")
        }
    }

    private func label(_ source: CreateLocationSource) -> String {
        switch source {
        case .current: SRStrings.text("create.current")
        case .search: SRStrings.text("create.search")
        case .mapCenter: SRStrings.text("create.mapCenter")
        case .pin: SRStrings.text("create.pin")
        }
    }

    private func icon(_ source: CreateLocationSource) -> String {
        switch source {
        case .current: "location.fill"
        case .search: "magnifyingglass"
        case .mapCenter: "scope"
        case .pin: "mappin.and.ellipse"
        }
    }
}

private struct DemoRouteMapPlaceholder: View {
    @Environment(\.colorScheme) private var colorScheme
    let routeCandidates: [RouteCandidate]
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(SRTokens.color(.surfacePrivacy, scheme: colorScheme)))
            for column in stride(from: 0.0, through: size.width, by: 32) {
                var path = Path(); path.move(to: CGPoint(x: column, y: 0)); path.addLine(to: CGPoint(x: column, y: size.height))
                context.stroke(path, with: .color(.white.opacity(0.75)), lineWidth: 1)
            }
            for row in stride(from: 0.0, through: size.height, by: 32) {
                var path = Path(); path.move(to: CGPoint(x: 0, y: row)); path.addLine(to: CGPoint(x: size.width, y: row))
                context.stroke(path, with: .color(.white.opacity(0.75)), lineWidth: 1)
            }
            for (index, candidate) in routeCandidates.enumerated() {
                let points = candidate.normalizedPath.strokes.flatMap(\.points)
                guard let first = points.first else { continue }
                var path = Path()
                path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
                for point in points.dropFirst() { path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height)) }
                context.stroke(path, with: .color(index == 0 ? SRTokens.color(.inkRoute, scheme: colorScheme) : SRTokens.color(.inkRouteSecondary, scheme: colorScheme)), style: StrokeStyle(lineWidth: index == 0 ? 8 : 5, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(height: 390)
        .clipShape(RoundedRectangle(cornerRadius: SRTokens.radius(.sheetSection), style: .continuous))
        .overlay(alignment: .topLeading) { SRBadge(kind: .demo, title: "OFFLINE SAMPLE", accessibilityLabel: "Offline sample map").padding(SRTokens.spacing(.three)) }
        .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.sheetSection), style: .continuous).stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1) }
        .accessibilityLabel(SRStrings.localized("Deterministic offline sample map", "결정론적 오프라인 샘플 지도"))
        .accessibilityIdentifier("create.map")
    }
}

private struct CreateShapeInputSection: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var template: ShapeTemplate
    @Binding var naturalLanguageInput: String
    let intentHint: String?
    let inputStatus: String?
    let isPro: Bool
    let applyIntent: () -> Void
    let analyzePhoto: (Data) -> Void
    let applyCanvas: ([CGPoint]) -> Void
    let resetCustomShape: () -> Void
    let requestPro: () -> Void
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var canvasPoints: [CGPoint] = []

    var body: some View {
        SRCard(variant: .standard, isTappable: false, accessibilityLabel: SRStrings.localized("Shape and local intelligence", "모양과 온디바이스 인텔리전스")) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
                HStack {
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                        Text(SRStrings.localized("Shape", "모양")).font(SRTokens.font(.title2))
                        Text(SRStrings.localized("Template first. Pro can interpret text, photos, and your canvas on device.", "템플릿을 먼저 고르세요. Pro는 텍스트, 사진, 캔버스를 기기에서 해석합니다."))
                            .font(SRTokens.font(.caption))
                            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                    }
                    Spacer()
                    SRBadge(kind: isPro ? .pro : .status, title: isPro ? "PRO AI" : "LOCAL", accessibilityLabel: isPro ? "Pro local intelligence" : "Local templates")
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: SRTokens.spacing(.two)) {
                        ForEach([ShapeTemplate.heart, .star, .dog, .cat, .lightning, .crown, .fish], id: \.self) { choice in
                            SRChip(role: .selectable, title: choice.rawValue.capitalized, systemImage: shapeIcon(choice), isSelected: template == choice, isDisabled: false, accessibilityHint: "Use this route shape") {
                                template = choice
                                resetCustomShape()
                            }
                            .accessibilityIdentifier("create.template.\(choice.rawValue)")
                        }
                    }
                }
                .accessibilityIdentifier("create.template")
                SRTextInput(title: SRStrings.localized("Natural-language shape", "자연어 모양"), placeholder: SRStrings.localized("Example: a wide heart facing the river", "예: 강을 향한 넓은 하트"), systemImage: "text.bubble", text: $naturalLanguageInput)
                    .disabled(!isPro)
                    .opacity(isPro ? 1 : 0.55)
                    .accessibilityIdentifier("create.intent-field")
                if isPro {
                    SRButton(title: SRStrings.localized("Interpret on this iPhone", "이 iPhone에서 해석"), systemImage: "sparkles", style: .secondary, accessibilityHint: "Interpret text into a structured local route shape", action: applyIntent)
                        .accessibilityIdentifier("create.intent")
                } else {
                    SRButton(title: SRStrings.localized("Unlock text, photo, and Canvas Finder", "텍스트·사진·Canvas Finder 잠금 해제"), systemImage: "lock.fill", style: .secondary, accessibilityHint: "Open Pro features", action: requestPro)
                        .accessibilityIdentifier("create.intent-pro")
                }
                if let intentHint { Text(intentHint).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
                if isPro {
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        HStack { Image(systemName: "photo.on.rectangle.angled"); Text(SRStrings.localized("Find a silhouette in a photo", "사진에서 실루엣 찾기")); Spacer(); Image(systemName: "chevron.right") }
                            .font(SRTokens.font(.bodyEmphasis))
                            .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
                            .padding(.horizontal, SRTokens.spacing(.four))
                            .frame(minHeight: SRTokens.size(.buttonRegular))
                            .background(SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
                    }
                    .accessibilityIdentifier("create.photo-input")
                    .onChange(of: selectedPhoto) { _, item in Task { if let data = try? await item?.loadTransferable(type: Data.self) { analyzePhoto(data) } } }
                    RouteSketchCanvas(points: $canvasPoints)
                    HStack {
                        SRButton(title: SRStrings.localized("Use canvas", "캔버스 사용"), systemImage: "scribble", style: .secondary, accessibilityHint: "Normalize this local sketch") { applyCanvas(canvasPoints) }
                            .accessibilityIdentifier("create.canvas-finder")
                        SRButton(title: SRStrings.localized("Clear", "지우기"), systemImage: "eraser", style: .tertiary, accessibilityHint: "Clear the local sketch") { canvasPoints.removeAll() }
                    }
                }
                if let inputStatus { Text(inputStatus).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme)) }
            }
        }
    }

    private func shapeIcon(_ shape: ShapeTemplate) -> String {
        switch shape {
        case .heart: "heart.fill"
        case .star: "star.fill"
        case .dog: "dog.fill"
        case .cat: "cat.fill"
        case .lightning: "bolt.fill"
        case .crown: "crown.fill"
        case .fish: "fish.fill"
        case .initial: "character.cursor.ibeam"
        case .customSketch: "scribble"
        }
    }
}

private struct RouteSketchCanvas: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var points: [CGPoint]
    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                guard points.count >= 2 else { return }
                var path = Path()
                path.move(to: CGPoint(x: points[0].x * size.width, y: points[0].y * size.height))
                for point in points.dropFirst() { path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height)) }
                context.stroke(path, with: .color(SRTokens.color(.inkRouteSecondary, scheme: colorScheme)), lineWidth: 6)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                let x = min(1, max(0, value.location.x / max(proxy.size.width, 1)))
                let y = min(1, max(0, value.location.y / max(proxy.size.height, 1)))
                points.append(CGPoint(x: x, y: y))
            })
        }
        .frame(height: 150)
        .background(SRTokens.color(.surfaceSecondary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous).stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1) }
        .accessibilityLabel(SRStrings.localized("Canvas Finder sketch area", "Canvas Finder 스케치 영역"))
    }
}

private struct CreateModeSection: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var mode: CreateProjectMode
    let isPro: Bool
    let standardRemaining: Int
    let precisionRemaining: Int
    let requestPro: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            HStack {
                Text(SRStrings.localized("Route quality", "경로 품질")).font(SRTokens.font(.title2))
                Spacer()
                Text(isPro ? "PRO" : "FREE").font(SRTokens.font(.badge)).foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
            }
            HStack(spacing: 8) {
                modeButton(.standard, title: "Standard", detail: isPro ? SRStrings.localized("up to 3 routes", "최대 3개 경로") : SRStrings.localized("1 route", "경로 1개"), icon: "point.3.connected.trianglepath.dotted")
                modeButton(.precision, title: "Precision", detail: isPro ? SRStrings.localized("up to 5 routes", "최대 5개 경로") : SRStrings.localized("first preview free", "첫 미리보기 무료"), icon: "scope")
            }
            .accessibilityIdentifier("create.project-mode")
            Text(isPro ? "This month: \(standardRemaining) Standard · \(precisionRemaining) Precision remaining" : "Free Precision previews remaining: \(precisionRemaining)")
                .font(SRTokens.font(.caption))
                .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            if !isPro {
                SRChip(role: .action, title: SRStrings.localized("Pro compares 3–5 candidates", "Pro에서 후보 3~5개 비교"), systemImage: "square.stack.3d.up.fill", isSelected: false, isDisabled: false, accessibilityHint: "Open Pro candidate comparison", action: requestPro)
                    .accessibilityIdentifier("create.pro-candidates")
            }
        }
    }

    private func modeButton(_ choice: CreateProjectMode, title: String, detail: String, icon: String) -> some View {
        Button { mode = choice } label: {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                Image(systemName: icon).font(.title2.weight(.semibold))
                Text(title).font(SRTokens.font(.bodyEmphasis))
                Text(detail).font(SRTokens.font(.caption)).foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            }
            .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
            .padding(SRTokens.spacing(.four))
            .background(SRTokens.color(mode == choice ? .surfacePrivacy : .surfacePrimary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).stroke(SRTokens.color(mode == choice ? .focus : .borderSubtle, scheme: colorScheme), lineWidth: mode == choice ? 3 : 1) }
        }
        .buttonStyle(SRPressScaleButtonStyle())
        .accessibilityIdentifier("create.project-mode.\(choice.rawValue)")
    }
}

private struct CreateAdvancedProSection: View {
    @Environment(\.colorScheme) private var colorScheme
    let isPro: Bool
    let editSegment: () -> Void
    let forkRoute: () -> Void
    let requestPro: () -> Void

    var body: some View {
        SRCard(variant: isPro ? .privacy : .standard, isTappable: false, accessibilityLabel: SRStrings.localized("Pro route studio", "Pro 경로 스튜디오")) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                HStack { Text(SRStrings.localized("Route studio", "경로 스튜디오")).font(SRTokens.font(.title3)); Spacer(); SRBadge(kind: .pro, title: "PRO", accessibilityLabel: "Pro") }
                if isPro {
                    Text(SRStrings.localized("Edit a road-valid segment or fork the selected course without destroying the original.", "원본을 유지하면서 도로 유효 구간을 편집하거나 선택 코스를 Fork합니다."))
                        .font(SRTokens.font(.caption))
                        .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                    HStack {
                        SRButton(title: SRStrings.localized("Edit segment", "구간 편집"), systemImage: "point.3.filled.connected.trianglepath.dotted", style: .secondary, accessibilityHint: "Regenerate an edited road segment", action: editSegment)
                            .accessibilityIdentifier("create.pro.segment-edit")
                        SRButton(title: "Fork", systemImage: "arrow.triangle.branch", style: .secondary, accessibilityHint: "Fork the selected route", action: forkRoute)
                            .accessibilityIdentifier("create.pro.fork-route")
                    }
                } else {
                    SRButton(title: SRStrings.localized("Photo · text · canvas · segment edit · Fork", "사진 · 텍스트 · 캔버스 · 구간 편집 · Fork"), systemImage: "lock.fill", style: .secondary, accessibilityHint: "Open Pro route tools", action: requestPro)
                        .accessibilityIdentifier("create.pro.route-tools")
                }
            }
        }
    }
}

private struct CreatePhaseSection: View {
    @Environment(\.colorScheme) private var colorScheme
    let phase: CreateViewModel.Phase
    let select: (RouteDisplayModel) -> Void
    let useOfflineDemo: () -> Void
    let requestPro: () -> Void

    var body: some View {
        switch phase {
        case .draft:
            SRCard(variant: .privacy, isTappable: false, accessibilityLabel: SRStrings.localized("Ready to generate", "경로 생성 준비")) {
                HStack(spacing: SRTokens.spacing(.three)) {
                    Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(SRTokens.color(.inkRoute, scheme: colorScheme))
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                        Text(SRStrings.localized("Map area ready", "지도 영역 준비됨")).font(SRTokens.font(.bodyEmphasis))
                        Text(SRStrings.localized("Choose a shape and use the action bar to build road routes.", "모양을 고른 뒤 액션 바에서 도로 경로를 만드세요."))
                            .font(SRTokens.font(.caption))
                            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                    }
                }
            }
        case .generating:
            SRCard(variant: .selected, isTappable: false, accessibilityLabel: SRStrings.localized("Generating road routes", "도로 경로 생성 중")) {
                HStack(spacing: SRTokens.spacing(.three)) { ProgressView(); Text(SRStrings.localized("MapKit is connecting the shape to walking roads…", "MapKit이 모양을 도보 도로에 연결하고 있습니다…")).font(SRTokens.font(.bodyEmphasis)) }
            }
        case .candidates(let candidates):
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                HStack { Text(SRStrings.text("create.candidates")).font(SRTokens.font(.title2)); Spacer(); SRBadge(kind: .status, title: "\(candidates.count) ROUTE\(candidates.count == 1 ? "" : "S")", accessibilityLabel: "\(candidates.count) route candidates") }
                ForEach(candidates) { candidate in
                    Button { select(candidate) } label: { CandidateCard(candidate: candidate) }
                        .buttonStyle(SRPressScaleButtonStyle())
                        .accessibilityIdentifier(candidate.id == candidates.first?.id ? "demo.candidate" : "create.candidate.\(candidate.id.uuidString)")
                }
            }
        case .selected(let candidate):
            VStack(alignment: .leading, spacing: 12) {
                HStack { Text(SRStrings.text("create.detail")).font(SRTokens.font(.title2)); Spacer(); Image(systemName: "checkmark.circle.fill").foregroundStyle(SRTokens.color(.semanticSuccess, scheme: colorScheme)) }
                CandidateCard(candidate: candidate)
                Text(candidate.isDemo ? SRStrings.localized("Demo only — this is not a road-valid route.", "데모 전용 — 실제 도로 경로가 아닙니다.") : SRStrings.localized("Road geometry from Apple MapKit. Original location data remains local.", "Apple MapKit 도로 경로입니다. 원본 위치 데이터는 로컬에 남습니다."))
                    .font(SRTokens.font(.caption))
                    .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            }
        case .quotaExceeded(let mode):
            SRCard(variant: .warning, isTappable: false, accessibilityLabel: SRStrings.localized("Project quota reached", "프로젝트 한도 도달")) { VStack(alignment: .leading, spacing: 8) {
                Text(mode == .precision ? SRStrings.localized("Your Free Precision preview has been used.", "무료 Precision 미리보기를 모두 사용했습니다.") : SRStrings.localized("Your monthly Free Standard projects have been used.", "이번 달 무료 Standard 프로젝트를 모두 사용했습니다."))
                    .font(SRTokens.font(.bodyEmphasis))
                Text(SRStrings.localized("The action bar can open Pro options. Nothing is purchased automatically.", "액션 바에서 Pro 옵션을 볼 수 있습니다. 자동 결제는 없습니다."))
                    .font(SRTokens.font(.caption))
                    .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            } }
        case .error(let failure):
            SRCard(variant: .warning, isTappable: false, accessibilityLabel: failure.message) { VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Label(failure.message, systemImage: "exclamationmark.triangle.fill").font(SRTokens.font(.bodyEmphasis))
                Text(SRStrings.localized("Offline sample data is available only when you explicitly choose it.", "오프라인 샘플 데이터는 직접 선택했을 때만 사용됩니다."))
                    .font(SRTokens.font(.caption))
                    .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
                SRButton(title: SRStrings.localized("Use explicit offline sample", "명시적 오프라인 샘플 사용"), systemImage: "shippingbox", style: .secondary, accessibilityHint: "Switch to deterministic sample data", action: useOfflineDemo)
                    .accessibilityIdentifier("create.error.offline-demo")
            } }
        }
    }
}

private struct CreateQuotaFooter: View {
    @Environment(\.colorScheme) private var colorScheme
    let standardRemaining: Int
    let precisionRemaining: Int
    var body: some View {
        Text(SRStrings.localized("\(SRStrings.text("create.standardQuota")): \(standardRemaining)/4 · Precision preview: \(precisionRemaining)/1", "\(SRStrings.text("create.standardQuota")): \(standardRemaining)/4 · Precision 미리보기: \(precisionRemaining)/1"))
            .font(SRTokens.font(.caption))
            .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            .accessibilityIdentifier("quota.standard")
    }
}

private struct CandidateCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let candidate: RouteDisplayModel
    var body: some View {
        HStack(spacing: SRTokens.spacing(.three)) {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                .font(.title2.weight(.bold))
                .foregroundStyle(SRTokens.color(candidate.isDemo ? .semanticInfo : .inkRoute, scheme: colorScheme))
                .frame(width: 48, height: 48)
                .background(SRTokens.color(.surfacePrivacy, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous))
            VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                Text(candidate.titleKey).font(SRTokens.font(.bodyEmphasis)).foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
                Text(SRStrings.localized("\(Int(candidate.distanceMeters)) m · Shape score \(candidate.shapeScore)", "\(Int(candidate.distanceMeters))m · 모양 점수 \(candidate.shapeScore)"))
                    .font(SRTokens.font(.caption))
                    .foregroundStyle(SRTokens.color(.textSecondary, scheme: colorScheme))
            }
            Spacer()
            if candidate.isDemo { SRBadge(kind: .demo, title: SRStrings.text("demo.badge"), accessibilityLabel: "Demo route") }
            Image(systemName: "chevron.right").foregroundStyle(SRTokens.color(.textTertiary, scheme: colorScheme)).accessibilityHidden(true)
        }
        .padding(SRTokens.spacing(.four))
        .background(SRTokens.color(.surfacePrimary, scheme: colorScheme), in: RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: SRTokens.radius(.card), style: .continuous).stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1) }
    }
}

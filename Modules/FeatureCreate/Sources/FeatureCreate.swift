import CoreLocation
import MapKit
import Observation
import SwiftUI
import UniformTypeIdentifiers
import AppCore
import DesignSystem
import Domain
import PurchaseKit
import RouteCore
import ShapeIntelligence
import WorkoutFileImportKit

public enum FeatureCreateBoundary { public static let isBootstrap = false }

public enum CreateInput: String, CaseIterable, Sendable {
    case template
    case sketch
    case text
    case image
    case multiline
    case routeFile
}

public enum CreateLocationSource: String, CaseIterable, Sendable {
    case current
    case search
    case mapCenter
    case pin
}

public enum CreateState: Equatable, Sendable {
    case draft
    case generating
    case candidates
    case selected
    case noCandidate
    case persistenceFailure
    case quotaRecoveryNeeded
}

public enum CreateDistanceSelection: String, Equatable, Sendable {
    case preset
    case range
}

@MainActor
@Observable
public final class CreateViewModel {
    public var selectedTemplate: ShapeTemplate = .heart {
        didSet { if oldValue != selectedTemplate { invalidatePreview() } }
    }
    public var selectedInput: CreateInput = .template {
        didSet { if oldValue != selectedInput { invalidatePreview() } }
    }
    public var locationSource: CreateLocationSource = .mapCenter
    public var selectedMode: RouteGenerationMode = .standard
    public var textInput = "" {
        didSet { if oldValue != textInput { invalidatePreview() } }
    }
    public private(set) var distanceSelection: CreateDistanceSelection = .preset
    public private(set) var distanceMeters = 5_000.0
    public private(set) var minimumDistanceMeters = 3_000.0
    public private(set) var maximumDistanceMeters = 5_000.0
    public private(set) var mapCenter = try! GeographicPoint(latitude: 37.5665, longitude: 126.9780)
    public private(set) var currentLocationAnchor: RouteLocationAnchor?
    public private(set) var searchedAnchor: RouteLocationAnchor?
    public private(set) var droppedPinAnchor: RouteLocationAnchor?
    public private(set) var isLocating = false
    public private(set) var isSearching = false
    public private(set) var isSaving = false
    public private(set) var state: CreateState = .draft
    public private(set) var candidates: [RouteCandidate] = []
    public private(set) var selectedCandidate: RouteCandidate?
    public private(set) var persistedProject: RouteProject?
    public private(set) var preparedShapeSpec: ShapeSpec?
    public private(set) var message: String?

    private let projects: any RouteProjectRepository
    private let quota: ProjectQuotaLedger
    private let routePlanner: any MapRoutePlanning
    private let locationAnchorProvider: any RouteLocationAnchoring
    private let plannedRouteImporter: any PlannedRouteFileImporting
    private var sketchStrokes: [SketchStrokeInput] = []
    private var generationAttempt = 0
    public private(set) var importedPlannedRoute = false

    public init(
        projects: any RouteProjectRepository,
        quota: ProjectQuotaLedger,
        routePlanner: any MapRoutePlanning = MapKitRouteProvider(),
        locationAnchorProvider: (any RouteLocationAnchoring)? = nil,
        plannedRouteImporter: any PlannedRouteFileImporting = LocalPlannedRouteFileImporter()
    ) {
        self.projects = projects
        self.quota = quota
        self.routePlanner = routePlanner
        self.locationAnchorProvider = locationAnchorProvider ?? CurrentLocationAnchorProvider()
        self.plannedRouteImporter = plannedRouteImporter
    }

    public func chooseInput(_ input: CreateInput, proGranted: Bool) -> Bool {
        guard input == .template || input == .sketch || input == .text || proGranted else {
            message = "This input is available with Pro. You can still create a template route for free."
            return false
        }
        selectedInput = input
        if input == .multiline { selectedMode = .enhanced }
        return true
    }

    public func updateSketch(_ strokes: [SketchStrokeInput]) {
        sketchStrokes = strokes
        invalidatePreview()
    }

    @discardableResult
    public func importPlannedRoute(fileName: String, data: Data) -> Bool {
        let pathExtension = URL(fileURLWithPath: fileName).pathExtension.lowercased()
        let kind: WorkoutFileKind = switch pathExtension {
        case "gpx": .gpx
        case "tcx": .tcx
        case "fit": .fit
        default: .unsupported
        }
        switch plannedRouteImporter.importRoute(
            WorkoutFileImportRequest(fileName: fileName, kind: kind, data: data)
        ) {
        case .rejected(let failure):
            message = failure == .parserUnavailable
                ? "FIT planned-route import is not available yet. Export the course as GPX or TCX and try again."
                : "That file does not contain a valid GPX or TCX route with at least two coordinates."
            return false
        case .accepted(let imported):
            selectedInput = .routeFile
            preparedShapeSpec = imported.shapeSpec
            candidates = [imported.candidate]
            selectedCandidate = imported.candidate
            importedPlannedRoute = true
            state = .selected
            message = "Imported your planned route locally. Review it on the map, then save it without using generation quota."
            return true
        }
    }

    public var routeDistancePreference: RouteDistancePreference {
        switch distanceSelection {
        case .preset:
            return try! RouteDistancePreference(targetDistanceMeters: distanceMeters, toleranceFraction: 0.20)
        case .range:
            return try! RouteDistancePreference(
                minimumDistanceMeters: minimumDistanceMeters,
                maximumDistanceMeters: maximumDistanceMeters
            )
        }
    }

    public func selectDistancePreset(_ meters: Double) {
        guard [1_000.0, 3_000.0, 5_000.0, 10_000.0].contains(meters) else { return }
        distanceSelection = .preset
        distanceMeters = meters
        invalidatePreview()
    }

    public func selectDistanceRange(minimum: Double, maximum: Double) {
        guard minimum.isFinite, maximum.isFinite,
              (500...49_500).contains(minimum),
              (1_000...50_000).contains(maximum),
              maximum - minimum >= 500 else { return }
        distanceSelection = .range
        minimumDistanceMeters = minimum
        maximumDistanceMeters = maximum
        invalidatePreview()
    }

    public func adjustMinimumDistance(by delta: Double) {
        selectDistanceRange(
            minimum: min(max(500, minimumDistanceMeters + delta), maximumDistanceMeters - 500),
            maximum: maximumDistanceMeters
        )
    }

    public func adjustMaximumDistance(by delta: Double) {
        selectDistanceRange(
            minimum: minimumDistanceMeters,
            maximum: max(min(50_000, maximumDistanceMeters + delta), minimumDistanceMeters + 500)
        )
    }

    public func updateMapCenter(_ coordinate: CLLocationCoordinate2D) {
        guard CLLocationCoordinate2DIsValid(coordinate),
              let point = try? GeographicPoint(latitude: coordinate.latitude, longitude: coordinate.longitude) else {
            return
        }
        mapCenter = point
    }

    public func useMapCenter() {
        locationSource = .mapCenter
        invalidatePreview()
        message = "Move the map until the route area is under the centre marker."
    }

    public func beginPinPlacement() {
        locationSource = .pin
        invalidatePreview()
        message = "Tap the map to place the route start."
    }

    public func useSavedCurrentLocation() {
        guard let currentLocationAnchor else { return }
        locationSource = .current
        mapCenter = currentLocationAnchor.coordinate
        invalidatePreview()
        message = "Map centred on your current location."
    }

    public func locateCurrentPosition() async {
        guard !isLocating else { return }
        isLocating = true
        defer { isLocating = false }
        do {
            let anchor = try await locationAnchorProvider.resolveAnchor()
            currentLocationAnchor = anchor
            mapCenter = anchor.coordinate
            locationSource = .current
            invalidatePreview()
            message = "Map centred on your current location."
        } catch {
            message = "Current location is unavailable. Allow location access in Settings, or use map centre, search, or a pin."
        }
    }

    public func dropPin(_ coordinate: CLLocationCoordinate2D) {
        guard CLLocationCoordinate2DIsValid(coordinate),
              let point = try? GeographicPoint(latitude: coordinate.latitude, longitude: coordinate.longitude) else {
            return
        }
        droppedPinAnchor = RouteLocationAnchor(source: .droppedPin, coordinate: point, label: "Pinned start")
        mapCenter = point
        locationSource = .pin
        invalidatePreview()
        message = "Pinned start placed."
    }

    public func searchForAnchor(_ query: String) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSearching else { return }
        isSearching = true
        defer { isSearching = false }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        do {
            let response = try await MKLocalSearch(request: request).start()
            guard let item = response.mapItems.first,
                  let point = try? GeographicPoint(
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude
                  ) else {
                message = "Apple Maps could not find that place. Try a neighborhood, park, or address."
                return
            }
            searchedAnchor = RouteLocationAnchor(source: .searchResult, coordinate: point, label: item.name)
            mapCenter = point
            locationSource = .search
            invalidatePreview()
            message = item.name.map { "Map centered on \($0)." }
        } catch {
            message = "Apple Maps search is unavailable right now. Move the map or drop a pin instead."
        }
    }

    public func generateLocalPreview(proGranted: Bool = false) async {
        guard state != .generating, !isSaving else { return }
        let headingDegrees = Double(generationAttempt % 8) * 45
        generationAttempt += 1
        candidates = []
        selectedCandidate = nil
        persistedProject = nil
        preparedShapeSpec = nil
        importedPlannedRoute = false
        state = .generating
        message = nil
        do {
            let shape = try await resolvedShape(proGranted: proGranted)
            preparedShapeSpec = shape
            importedPlannedRoute = false
            let candidateLimit = selectedMode == .enhanced && proGranted ? 5 : 1
            let request = try RouteGenerationRequest(shapeSpec: shape, mode: selectedMode, candidateLimit: candidateLimit)
            let context = try RoutePlanningContext(
                anchor: try await routeAnchor(),
                distancePreference: routeDistancePreference,
                headingDegrees: headingDegrees
            )
            let values = try await routePlanner.generate(request, context: context)
            candidates = values
            selectedCandidate = values.first
            state = values.isEmpty ? .noCandidate : .selected
            if let first = values.first, !routeDistancePreference.contains(first.estimatedDistanceMeters) {
                message = "Closest road match: \(CreatePresentation.distanceLabel(first.estimatedDistanceMeters)) (\(CreatePresentation.distanceLabel(routeDistancePreference.preferredDistanceMeters)) selected). Review the full outline before saving."
            } else {
                message = "Best nearby road match prepared. Review the shape before following it outdoors."
            }
        } catch let issue as ShapeIntelligenceError {
            candidates = []
            state = .noCandidate
            switch (selectedInput, issue) {
            case (.sketch, _), (.multiline, _):
                message = "Draw at least one line with two points before generating the route."
            case (.text, _):
                message = "Use one A–Z initial or a supported shape name. Draw or import any more complex shape."
            default:
                message = "This shape input is not available on this device."
            }
        } catch let issue as RoutePlanningIssue {
            candidates = []
            state = .noCandidate
            message = issue == .providerUnavailable
                ? "Apple Maps walking directions are unavailable right now. Check your connection and try again."
                : "No road route was close enough to the selected shape. Move the map or try a longer distance."
        } catch {
            candidates = []
            state = .noCandidate
            message = "Route generation stopped unexpectedly. Move the map or try again."
        }
    }

    public func select(_ candidate: RouteCandidate) {
        selectedCandidate = candidate
        state = .selected
    }

    /// Clears the saved preview while retaining the person's shape, distance, and location choices.
    /// The next generation rotates the road search so it does not simply repeat the first attempt.
    public func prepareForNextRoute() {
        guard state == .selected, persistedProject != nil else { return }
        if selectedInput == .routeFile {
            selectedInput = .template
        }
        resetPreview(resetGenerationSequence: false)
        message = "Ready to create another route with the same settings."
    }

    /// The local project write precedes the idempotent quota event. A quota failure never deletes
    /// the persisted project and never retries a consumption with a different identifier.
    public func persistSelectedProject(purchaseState: PurchaseState = .free) async -> RouteProject? {
        guard let selectedCandidate, !isSaving, state != .generating else { return nil }
        isSaving = true
        defer { isSaving = false }
        do {
            guard let shape = preparedShapeSpec else {
                state = .persistenceFailure
                message = "The selected shape is no longer prepared. Generate or import the route again."
                return nil
            }
            let project = try RouteProject(shapeSpec: shape, selectedCandidate: selectedCandidate)
            let persisted = try await projects.persist(project)
            let consumed: Bool
            if importedPlannedRoute {
                consumed = true
            } else {
                consumed = await quota.consumeAfterSuccessfulPersistence(
                    selectedMode == .standard ? .standardProject : .precisionProject,
                    state: purchaseState,
                    persistenceID: persisted.quotaConsumptionID.rawValue
                )
            }
            persistedProject = project
            state = consumed ? .selected : .quotaRecoveryNeeded
            message = consumed
                ? (importedPlannedRoute
                    ? "Imported route saved locally. No generation quota was used."
                    : "Saved locally. Choose Run when you are ready to import or guide a completion.")
                : "Saved locally. Your quota needs reconciliation before another generated project."
            return project
        } catch {
            state = .persistenceFailure
            message = "The route was not saved. Your quota was not changed."
            return nil
        }
    }

    private func routeAnchor() async throws -> RouteLocationAnchor {
        switch locationSource {
        case .current:
            guard let currentLocationAnchor else { throw RoutePlanningIssue.locationUnavailable }
            return currentLocationAnchor
        case .search:
            guard let searchedAnchor else { throw RoutePlanningIssue.locationUnavailable }
            return searchedAnchor
        case .mapCenter:
            return RouteLocationAnchor(source: .mapCenter, coordinate: mapCenter, label: "Map center")
        case .pin:
            guard let droppedPinAnchor else { throw RoutePlanningIssue.locationUnavailable }
            return droppedPinAnchor
        }
    }

    private func resolvedShape(proGranted: Bool) async throws -> ShapeSpec {
        switch selectedInput {
        case .template:
            return try DefaultShapeTemplateProvider().makeShape(
                TemplateShapeRequest(template: selectedTemplate)
            )
        case .sketch, .multiline:
            guard !sketchStrokes.isEmpty,
                  selectedInput != .multiline || proGranted else {
                throw ShapeIntelligenceError.invalidSketch
            }
            let selectedStrokes = selectedInput == .sketch ? Array(sketchStrokes.prefix(1)) : sketchStrokes
            let normalized = try DefaultSketchNormalizer().normalize(selectedStrokes)
            return try ShapeSpec(
                id: ShapeID(),
                template: nil,
                origin: .sketch,
                normalizedPath: normalized.normalizedPath
            )
        case .text:
            let trimmed = textInput.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.count == 1,
               let character = trimmed.uppercased().first,
               character.isASCII, character.isLetter {
                return try DefaultShapeTemplateProvider().makeShape(
                    TemplateShapeRequest(template: .initial, initial: character)
                )
            }
            let intent = try await DeterministicShapeIntentInterpreter().interpretLocally(text: trimmed)
            guard let template = intent.suggestedTemplate else {
                throw ShapeIntelligenceError.unsupportedTemplate
            }
            let templateShape = try DefaultShapeTemplateProvider().makeShape(
                TemplateShapeRequest(template: template)
            )
            return try ShapeSpec(
                id: ShapeID(),
                template: template,
                origin: .intent,
                normalizedPath: templateShape.normalizedPath
            )
        case .image, .routeFile:
            throw ShapeIntelligenceError.modelUnavailable
        }
    }

    private func invalidatePreview() {
        resetPreview(resetGenerationSequence: true)
    }

    private func resetPreview(resetGenerationSequence: Bool) {
        candidates = []
        selectedCandidate = nil
        persistedProject = nil
        preparedShapeSpec = nil
        importedPlannedRoute = false
        state = .draft
        message = nil
        if resetGenerationSequence {
            generationAttempt = 0
        }
    }
}

// MARK: - Map-first create experience

public struct CreateHomeView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var model: CreateViewModel
    @State private var cameraPosition = MapCameraPosition.region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.5665, longitude: 126.9780),
            span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025)
        )
    )
    @State private var searchQuery = ""
    @State private var isEditorExpanded = false
    @State private var showsLocationPrimer = false
    @State private var showsPlannedRouteImporter = false
    @State private var sketchStrokes: [CreateSketchStroke] = []
    @State private var purchaseState: PurchaseState = .free
    @State private var mapViewportSize = CGSize(width: 390, height: 360)

    private let onRequestPro: () -> Void
    private let onProjectReady: (RouteProject) -> Void
    private let purchaseProvider: any PurchaseProviding
    private let entitlementRefreshRevision: Int

    public init(
        projects: any RouteProjectRepository,
        quota: ProjectQuotaLedger,
        purchaseProvider: any PurchaseProviding = UnavailablePurchaseProvider(),
        initialPurchaseState: PurchaseState = .free,
        entitlementRefreshRevision: Int = 0,
        onRequestPro: @escaping () -> Void,
        onProjectReady: @escaping (RouteProject) -> Void
    ) {
        _model = State(initialValue: CreateViewModel(projects: projects, quota: quota))
        _purchaseState = State(initialValue: initialPurchaseState)
        self.purchaseProvider = purchaseProvider
        self.entitlementRefreshRevision = entitlementRefreshRevision
        self.onRequestPro = onRequestPro
        self.onProjectReady = onProjectReady
    }

    public var body: some View {
        VStack(spacing: SRTokens.spacing(.three)) {
            MapFirstPlanningArea(
                cameraPosition: $cameraPosition,
                searchQuery: $searchQuery,
                locationSource: model.locationSource,
                pinCoordinate: coordinate(for: model.droppedPinAnchor),
                candidates: model.candidates,
                selectedCandidateID: model.selectedCandidate?.id,
                isSearching: model.isSearching,
                isLocating: model.isLocating,
                isGenerating: model.state == .generating,
                mapCenterChanged: model.updateMapCenter,
                pinDropped: model.dropPin,
                search: search,
                currentLocation: useCurrentLocation,
                useMapCenter: model.useMapCenter,
                dropPin: model.beginPinPlacement,
                viewportChanged: { mapViewportSize = $0 }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .layoutPriority(1)

            MapFirstComposer(
                selectedInput: model.selectedInput,
                selectedTemplate: model.selectedTemplate,
                distanceSelection: model.distanceSelection,
                distanceMeters: model.distanceMeters,
                minimumDistanceMeters: model.minimumDistanceMeters,
                maximumDistanceMeters: model.maximumDistanceMeters,
                state: model.state,
                candidate: model.selectedCandidate,
                candidates: model.candidates,
                message: model.message,
                isSaving: model.isSaving,
                isImportedPlannedRoute: model.importedPlannedRoute,
                change: { isEditorExpanded = true },
                importRoute: { showsPlannedRouteImporter = true },
                selectCandidate: model.select,
                generate: generate,
                regenerate: generate,
                save: save
            )
        }
        .padding(.horizontal, SRTokens.spacing(.three))
        .padding(.top, SRTokens.spacing(.two))
        .safeAreaPadding(.bottom, SRTokens.spacing(.three))
        .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme))
        .onChange(of: model.candidates) { _, candidates in
            updateRouteCamera(candidates)
        }
        .onChange(of: mapViewportSize) {
            updateRouteCamera(model.candidates)
        }
        .task(id: entitlementRefreshRevision) {
            purchaseState = await purchaseProvider.state()
        }
        .fileImporter(
            isPresented: $showsPlannedRouteImporter,
            allowedContentTypes: [.xml, .data],
            allowsMultipleSelection: false,
            onCompletion: importPlannedRoute
        )
        .sheet(isPresented: $isEditorExpanded) {
            MapFirstEditorSheet(
                selectedInput: model.selectedInput,
                selectedTemplate: $model.selectedTemplate,
                textInput: $model.textInput,
                sketchStrokes: $sketchStrokes,
                proGranted: purchaseState == .pro,
                chooseInput: { input in
                    guard model.chooseInput(input, proGranted: purchaseState == .pro) else {
                        onRequestPro()
                        return
                    }
                },
                updateSketch: { strokes in
                    model.updateSketch(strokes.map { stroke in
                        SketchStrokeInput(points: stroke.points.map { point in
                            RawCanvasPoint(x: point.x, y: point.y)
                        })
                    })
                },
                distanceSelection: model.distanceSelection,
                distanceMeters: model.distanceMeters,
                minimumDistanceMeters: model.minimumDistanceMeters,
                maximumDistanceMeters: model.maximumDistanceMeters,
                selectDistancePreset: model.selectDistancePreset,
                selectDistanceRange: { minimum, maximum in
                    guard purchaseState == .pro else {
                        onRequestPro()
                        return
                    }
                    model.selectDistanceRange(minimum: minimum, maximum: maximum)
                },
                decreaseMinimumDistance: { model.adjustMinimumDistance(by: -500) },
                increaseMinimumDistance: { model.adjustMinimumDistance(by: 500) },
                decreaseMaximumDistance: { model.adjustMaximumDistance(by: -500) },
                increaseMaximumDistance: { model.adjustMaximumDistance(by: 500) }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .overlay {
            if showsLocationPrimer {
                MapFirstLocationPrimer(
                    continueAction: locateAfterPrimer,
                    cancelAction: { showsLocationPrimer = false }
                )
            }
        }
    }

    private func search() {
        Task {
            await model.searchForAnchor(searchQuery)
            focusMap(on: model.mapCenter, span: 0.02)
        }
    }

    private func useCurrentLocation() {
        if let anchor = model.currentLocationAnchor {
            model.useSavedCurrentLocation()
            focusMap(on: anchor.coordinate, span: 0.012)
        } else {
            showsLocationPrimer = true
        }
    }

    private func locateAfterPrimer() {
        showsLocationPrimer = false
        Task {
            await model.locateCurrentPosition()
            guard let anchor = model.currentLocationAnchor else { return }
            focusMap(on: anchor.coordinate, span: 0.012)
        }
    }

    private func generate() {
        Task { await model.generateLocalPreview(proGranted: purchaseState == .pro) }
    }

    private func save() {
        Task {
            if let project = await model.persistSelectedProject(purchaseState: purchaseState) {
                model.prepareForNextRoute()
                onProjectReady(project)
            }
        }
    }

    private func importPlannedRoute(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        _ = model.importPlannedRoute(fileName: url.lastPathComponent, data: data)
    }

    private func focusMap(on point: GeographicPoint, span: CLLocationDegrees) {
        cameraPosition = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude),
                span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)
            )
        )
    }

    private func coordinate(for anchor: RouteLocationAnchor?) -> CLLocationCoordinate2D? {
        anchor.map { CLLocationCoordinate2D(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
    }

    private func updateRouteCamera(_ candidates: [RouteCandidate]) {
        guard let region = CreateMapViewport.region(
            fitting: candidates.flatMap(\.localPath.points),
            viewportSize: mapViewportSize
        ) else { return }
        cameraPosition = .region(region)
    }
}

enum CreateMapViewport {
    static func region(
        fitting points: [GeographicPoint],
        viewportSize: CGSize
    ) -> MKCoordinateRegion? {
        guard !points.isEmpty, viewportSize.width > 0, viewportSize.height > 0 else { return nil }
        let latitudes = points.map(\.latitude)
        let longitudes = points.map(\.longitude)
        guard let minimumLatitude = latitudes.min(), let maximumLatitude = latitudes.max(),
              let minimumLongitude = longitudes.min(), let maximumLongitude = longitudes.max() else {
            return nil
        }

        let centerLatitude = (minimumLatitude + maximumLatitude) / 2
        let centerLongitude = (minimumLongitude + maximumLongitude) / 2
        let longitudeScale = max(0.2, abs(cos(centerLatitude * .pi / 180)))
        let viewportAspect = min(3, max(0.5, viewportSize.width / viewportSize.height))
        let padding = 1.35
        var latitudeDelta = max(0.006, (maximumLatitude - minimumLatitude) * padding)
        var longitudeDelta = max(0.006 / longitudeScale, (maximumLongitude - minimumLongitude) * padding)

        let geographicAspect = longitudeDelta * longitudeScale / latitudeDelta
        if geographicAspect < viewportAspect {
            longitudeDelta = latitudeDelta * viewportAspect / longitudeScale
        } else {
            latitudeDelta = longitudeDelta * longitudeScale / viewportAspect
        }

        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: centerLatitude, longitude: centerLongitude),
            span: MKCoordinateSpan(
                latitudeDelta: min(180, latitudeDelta),
                longitudeDelta: min(360, longitudeDelta)
            )
        )
    }
}

private struct MapFirstPlanningArea: View {
    @Binding var cameraPosition: MapCameraPosition
    @Binding var searchQuery: String
    let locationSource: CreateLocationSource
    let pinCoordinate: CLLocationCoordinate2D?
    let candidates: [RouteCandidate]
    let selectedCandidateID: RouteID?
    let isSearching: Bool
    let isLocating: Bool
    let isGenerating: Bool
    let mapCenterChanged: (CLLocationCoordinate2D) -> Void
    let pinDropped: (CLLocationCoordinate2D) -> Void
    let search: () -> Void
    let currentLocation: () -> Void
    let useMapCenter: () -> Void
    let dropPin: () -> Void
    let viewportChanged: (CGSize) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            MapFirstCanvas(
                cameraPosition: $cameraPosition,
                locationSource: locationSource,
                pinCoordinate: pinCoordinate,
                candidates: candidates,
                selectedCandidateID: selectedCandidateID,
                mapCenterChanged: mapCenterChanged,
                pinDropped: pinDropped
            )

            if candidates.isEmpty && !isGenerating {
                VStack(spacing: SRTokens.spacing(.three)) {
                    MapFirstSearchBar(query: $searchQuery, isLoading: isSearching, search: search)
                    Spacer(minLength: SRTokens.spacing(.twelve))
                    MapFirstSourceStatus(source: locationSource, hasPin: pinCoordinate != nil)
                }
                .padding(SRTokens.spacing(.three))

                MapFirstToolRail(
                    selectedSource: locationSource,
                    isLocating: isLocating,
                    currentLocation: currentLocation,
                    mapCenter: useMapCenter,
                    dropPin: dropPin
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, SRTokens.spacing(.twelve) + SRTokens.spacing(.ten))
                .padding(.trailing, SRTokens.spacing(.three))
            }

            if isGenerating {
                MapFirstGenerationOverlay()
            }
        }
        .frame(minHeight: 240)
        .clipShape(RoundedRectangle(cornerRadius: SRTokens.radius(.sheet), style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: SRTokens.radius(.sheet), style: .continuous)
                .stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1)
        }
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { size in
            viewportChanged(size)
        }
    }
}

private struct MapFirstGenerationOverlay: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            SRTokens.color(.scrim, scheme: colorScheme)
                .opacity(0.28)

            SRSurfaceChrome(cornerRadius: .sheet) {
                VStack(spacing: SRTokens.spacing(.three)) {
                    ProgressView()
                        .controlSize(.large)
                    Text("Generating your road route")
                        .font(SRTokens.font(.bodyEmphasis))
                    Text("Checking nearby walking roads and comparing the full shape.")
                        .font(SRTokens.font(.caption))
                        .multilineTextAlignment(.center)
                }
                .padding(SRTokens.spacing(.five))
            }
            .padding(SRTokens.spacing(.five))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Generating route")
        .accessibilityValue("In progress")
        .accessibilityIdentifier("create.generation-progress")
    }
}

private struct MapFirstCanvas: View {
    @Binding var cameraPosition: MapCameraPosition
    let locationSource: CreateLocationSource
    let pinCoordinate: CLLocationCoordinate2D?
    let candidates: [RouteCandidate]
    let selectedCandidateID: RouteID?
    let mapCenterChanged: (CLLocationCoordinate2D) -> Void
    let pinDropped: (CLLocationCoordinate2D) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        MapReader { proxy in
            Map(position: $cameraPosition) {
                UserAnnotation()
                if let pinCoordinate {
                    Annotation("Pinned route start", coordinate: pinCoordinate, anchor: .bottom) {
                        MapFirstPinMarker()
                    }
                }
                ForEach(Array(candidates.enumerated()), id: \.element.id) { index, candidate in
                    let isSelected = candidate.id == selectedCandidateID || (selectedCandidateID == nil && index == 0)
                    MapPolyline(coordinates: candidate.localPath.points.map {
                        CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
                    })
                    .stroke(
                        isSelected
                            ? SRTokens.color(.routePrimary, scheme: colorScheme)
                            : SRTokens.color(.routeAlternative, scheme: colorScheme),
                        style: StrokeStyle(lineWidth: isSelected ? 7 : 4, lineCap: .round, lineJoin: .round)
                    )
                }
            }
            .mapStyle(.standard(elevation: .realistic, emphasis: .muted))
            .mapControls {
                MapScaleView()
            }
            .onTapGesture { point in
                guard locationSource == .pin,
                      let coordinate = proxy.convert(point, from: .local) else { return }
                pinDropped(coordinate)
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                mapCenterChanged(context.region.center)
            }
        }
        .overlay(alignment: .center) {
            if locationSource == .mapCenter {
                MapFirstCenterMarker()
            }
        }
        .accessibilityLabel("Route planning map")
        .accessibilityHint(locationSource == .pin ? "Tap the map to place the route start" : "Drag the map to choose the route area")
        .accessibilityIdentifier("create.map")
    }
}

private struct MapFirstSearchBar: View {
    @Binding var query: String
    let isLoading: Bool
    let search: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        SRSurfaceChrome(cornerRadius: .control) {
            HStack(spacing: SRTokens.spacing(.two)) {
                SRIcon(.routeMap, accessibility: .decorative)
                TextField("Search a place or address", text: $query)
                    .textFieldStyle(.plain)
                    .font(SRTokens.font(.body))
                    .submitLabel(.search)
                    .onSubmit(search)
                    .accessibilityIdentifier("create.search.field")
                Button(action: search) {
                    Group {
                        if isLoading {
                            ProgressView()
                                .tint(SRTokens.color(.textInverse, scheme: colorScheme))
                        } else {
                            Text("Search")
                                .font(SRTokens.font(.button))
                        }
                    }
                    .foregroundStyle(SRTokens.color(.textInverse, scheme: colorScheme))
                    .padding(.horizontal, SRTokens.spacing(.three))
                    .frame(minWidth: 76, minHeight: SRTokens.size(.hitMinimum))
                    .background(
                        SRTokens.color(.routePrimary, scheme: colorScheme),
                        in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading)
                .opacity(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
                .accessibilityIdentifier("create.search.action")
            }
            .padding(.leading, SRTokens.spacing(.three))
            .padding(.trailing, SRTokens.spacing(.one))
            .padding(.vertical, SRTokens.spacing(.one))
        }
    }
}

private struct MapFirstToolRail: View {
    let selectedSource: CreateLocationSource
    let isLocating: Bool
    let currentLocation: () -> Void
    let mapCenter: () -> Void
    let dropPin: () -> Void

    var body: some View {
        VStack(spacing: SRTokens.spacing(.two)) {
            MapFirstToolButton(
                title: isLocating ? "Locating" : "My location",
                icon: .routePin,
                isSelected: selectedSource == .current,
                isLoading: isLocating,
                action: currentLocation
            )
            MapFirstToolButton(
                title: "Map centre",
                icon: .routeMap,
                isSelected: selectedSource == .mapCenter,
                action: mapCenter
            )
            MapFirstToolButton(
                title: "Place pin",
                icon: .routePin,
                isSelected: selectedSource == .pin,
                action: dropPin
            )
        }
    }
}

private struct MapFirstToolButton: View {
    let title: String
    let icon: SRIconName
    let isSelected: Bool
    var isLoading = false
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            VStack(spacing: SRTokens.spacing(.one)) {
                if isLoading {
                    ProgressView().controlSize(.small)
                } else {
                    SRIcon(icon, size: .iconSmall, accessibility: .decorative)
                }
                Text(title)
                    .font(SRTokens.font(.badge))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
            .padding(SRTokens.spacing(.two))
            .frame(width: 82)
            .frame(minHeight: SRTokens.size(.buttonLarge))
            .background(
                SRTokens.color(.backgroundMapControl, scheme: colorScheme),
                in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                    .stroke(
                        SRTokens.color(isSelected ? .borderFocus : .borderSubtle, scheme: colorScheme),
                        lineWidth: isSelected ? 3 : 1
                    )
            }
            .shadow(color: SRTokens.shadowColor(scheme: colorScheme), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

private struct MapFirstSourceStatus: View {
    let source: CreateLocationSource
    let hasPin: Bool

    var body: some View {
        SRSurfaceChrome(cornerRadius: .pill) {
            HStack(spacing: SRTokens.spacing(.two)) {
                SRIcon(source == .pin ? .routePin : .routeMap, size: .iconSmall, accessibility: .decorative)
                Text(status)
                    .font(SRTokens.font(.caption))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, SRTokens.spacing(.three))
            .frame(minHeight: SRTokens.size(.hitMinimum))
        }
        .frame(maxWidth: 330)
    }

    private var status: String {
        switch source {
        case .current: "Route starts near your current location"
        case .search: "Route area set from search"
        case .mapCenter: "Drag the map to set the route area"
        case .pin: hasPin ? "Pinned route start" : "Tap the map to place a start"
        }
    }
}

private struct MapFirstComposer: View {
    let selectedInput: CreateInput
    let selectedTemplate: ShapeTemplate
    let distanceSelection: CreateDistanceSelection
    let distanceMeters: Double
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let state: CreateState
    let candidate: RouteCandidate?
    let candidates: [RouteCandidate]
    let message: String?
    let isSaving: Bool
    let isImportedPlannedRoute: Bool
    let change: () -> Void
    let importRoute: () -> Void
    let selectCandidate: (RouteCandidate) -> Void
    let generate: () -> Void
    let regenerate: () -> Void
    let save: () -> Void

    var body: some View {
        SRSurfaceChrome(cornerRadius: .sheet) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                MapFirstSelectionSummary(
                    input: selectedInput,
                    template: selectedTemplate,
                    distanceSelection: distanceSelection,
                    distanceMeters: distanceMeters,
                    minimumDistanceMeters: minimumDistanceMeters,
                    maximumDistanceMeters: maximumDistanceMeters,
                    isDisabled: isBusy,
                    change: change
                )

                if let candidate {
                    MapFirstCandidateSummary(candidate: candidate, isImported: isImportedPlannedRoute)
                }

                if candidates.count > 1 {
                    MapFirstCandidatePicker(
                        candidates: candidates,
                        selectedCandidateID: candidate?.id,
                        select: selectCandidate
                    )
                }

                if let message {
                    Text(message)
                        .font(SRTokens.font(.caption))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("create.message")
                }

                SRButton(
                    title: primaryTitle,
                    icon: candidate == nil ? .routeCandidate : .success,
                    size: .large,
                    isLoading: state == .generating || isSaving,
                    action: candidate == nil ? generate : save
                )
                .accessibilityIdentifier(candidate == nil ? "create.generate" : "create.save")

                if candidate != nil {
                    SRButton(
                        title: "Generate another route",
                        icon: .retry,
                        style: .secondary,
                        isDisabled: isBusy,
                        action: regenerate
                    )
                    .accessibilityIdentifier("create.regenerate")
                } else {
                    SRButton(
                        title: "Import GPX / TCX route",
                        icon: .routeMap,
                        style: .secondary,
                        isDisabled: isBusy,
                        action: importRoute
                    )
                    .accessibilityIdentifier("create.import.planned-route")
                }

                HStack(spacing: SRTokens.spacing(.two)) {
                    SRIcon(.privacyLocal, size: .iconSmall, accessibility: .decorative)
                    Text("Original route coordinates stay on this device.")
                        .font(SRTokens.font(.caption))
                }
            }
            .padding(SRTokens.spacing(.four))
        }
    }

    private var primaryTitle: String {
        if state == .generating { return "Searching nearby road shapes" }
        if isSaving { return "Saving route" }
        if candidate != nil { return "Save this route" }
        return "Generate road route"
    }

    private var isBusy: Bool {
        state == .generating || isSaving
    }
}

private struct MapFirstSelectionSummary: View {
    let input: CreateInput
    let template: ShapeTemplate
    let distanceSelection: CreateDistanceSelection
    let distanceMeters: Double
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let isDisabled: Bool
    let change: () -> Void

    var body: some View {
        HStack(spacing: SRTokens.spacing(.three)) {
            SRIcon(icon, size: .iconLarge, accessibility: .decorative)
            VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                Text("\(title) route")
                    .font(SRTokens.font(.title3))
                Text(
                    "\(CreatePresentation.distanceSummary(selection: distanceSelection, target: distanceMeters, minimum: minimumDistanceMeters, maximum: maximumDistanceMeters)) · walking roads"
                )
                    .font(SRTokens.font(.caption))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            SRButton(
                title: "Change",
                icon: nil,
                style: .tertiary,
                isDisabled: isDisabled,
                action: change
            )
            .accessibilityIdentifier("create.change-source")
            .frame(width: 104)
        }
    }

    private var title: String {
        input == .template ? CreatePresentation.title(for: template) : CreatePresentation.title(for: input)
    }

    private var icon: SRIconName {
        input == .template ? CreatePresentation.icon(for: template) : CreatePresentation.icon(for: input)
    }
}

private struct MapFirstEditorSheet: View {
    let selectedInput: CreateInput
    @Binding var selectedTemplate: ShapeTemplate
    @Binding var textInput: String
    @Binding var sketchStrokes: [CreateSketchStroke]
    let proGranted: Bool
    let chooseInput: (CreateInput) -> Void
    let updateSketch: ([CreateSketchStroke]) -> Void
    let distanceSelection: CreateDistanceSelection
    let distanceMeters: Double
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let selectDistancePreset: (Double) -> Void
    let selectDistanceRange: (Double, Double) -> Void
    let decreaseMinimumDistance: () -> Void
    let increaseMinimumDistance: () -> Void
    let decreaseMaximumDistance: () -> Void
    let increaseMaximumDistance: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView {
                MapFirstEditorControls(
                    selectedInput: selectedInput,
                    selectedTemplate: $selectedTemplate,
                    textInput: $textInput,
                    sketchStrokes: $sketchStrokes,
                    proGranted: proGranted,
                    chooseInput: chooseInput,
                    updateSketch: updateSketch,
                    distanceSelection: distanceSelection,
                    distanceMeters: distanceMeters,
                    minimumDistanceMeters: minimumDistanceMeters,
                    maximumDistanceMeters: maximumDistanceMeters,
                    selectDistancePreset: selectDistancePreset,
                    selectDistanceRange: selectDistanceRange,
                    decreaseMinimumDistance: decreaseMinimumDistance,
                    increaseMinimumDistance: increaseMinimumDistance,
                    decreaseMaximumDistance: decreaseMaximumDistance,
                    increaseMaximumDistance: increaseMaximumDistance
                )
                .padding(SRTokens.spacing(.four))
            }
            .scrollIndicators(.hidden)
            .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme))
            .navigationTitle("Route settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .font(SRTokens.font(.button))
                }
            }
        }
    }
}

private struct MapFirstEditorControls: View {
    let selectedInput: CreateInput
    @Binding var selectedTemplate: ShapeTemplate
    @Binding var textInput: String
    @Binding var sketchStrokes: [CreateSketchStroke]
    let proGranted: Bool
    let chooseInput: (CreateInput) -> Void
    let updateSketch: ([CreateSketchStroke]) -> Void
    let distanceSelection: CreateDistanceSelection
    let distanceMeters: Double
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let selectDistancePreset: (Double) -> Void
    let selectDistanceRange: (Double, Double) -> Void
    let decreaseMinimumDistance: () -> Void
    let increaseMinimumDistance: () -> Void
    let decreaseMaximumDistance: () -> Void
    let increaseMaximumDistance: () -> Void

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]
    private let templates: [ShapeTemplate] = [.heart, .star, .dog, .cat, .fish, .lightning, .crown]

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            MapFirstEditorSectionTitle(title: "Route source")
            CreateInputPicker(
                selectedInput: selectedInput,
                proGranted: proGranted,
                select: chooseInput
            )

            if selectedInput == .text {
                CreateTextShapeEditor(text: $textInput)
            } else if selectedInput == .sketch || selectedInput == .multiline {
                CreateSketchEditor(
                    strokes: $sketchStrokes,
                    allowsMultipleStrokes: selectedInput == .multiline,
                    update: updateSketch
                )
            } else if let previewModel {
                SRRoutePreview(model: previewModel)
                    .frame(height: 176)
            }

            MapFirstDistanceEditor(
                selection: distanceSelection,
                targetDistanceMeters: distanceMeters,
                minimumDistanceMeters: minimumDistanceMeters,
                maximumDistanceMeters: maximumDistanceMeters,
                selectPreset: selectDistancePreset,
                selectRange: selectDistanceRange,
                decreaseMinimum: decreaseMinimumDistance,
                increaseMinimum: increaseMinimumDistance,
                decreaseMaximum: decreaseMaximumDistance,
                increaseMaximum: increaseMaximumDistance
            )

            if selectedInput == .template {
                MapFirstEditorSectionTitle(title: "Shape")
                LazyVGrid(columns: columns, spacing: SRTokens.spacing(.two)) {
                    ForEach(templates, id: \.self) { template in
                        MapFirstChoiceTile(
                            title: CreatePresentation.title(for: template),
                            icon: CreatePresentation.icon(for: template),
                            isSelected: template == selectedTemplate,
                            action: { selectedTemplate = template }
                        )
                    }
                }
            }
        }
    }

    private var previewModel: SRRoutePreviewModel? {
        guard let shape = try? DefaultShapeTemplateProvider().makeShape(
            TemplateShapeRequest(template: selectedTemplate)
        ), let stroke = shape.normalizedPath.strokes.first else {
            return nil
        }
        let points = stroke.points.compactMap { try? SRNormalizedPreviewPoint(x: $0.x, y: $0.y) }
        return try? SRRoutePreviewModel(
            style: .planned,
            state: .content,
            points: points,
            accessibilitySummary: "\(CreatePresentation.title(for: selectedTemplate)) route shape preview"
        )
    }
}

private struct CreateInputPicker: View {
    let selectedInput: CreateInput
    let proGranted: Bool
    let select: (CreateInput) -> Void

    private let inputs: [CreateInput] = [.template, .sketch, .text, .multiline]
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        LazyVGrid(columns: columns, spacing: SRTokens.spacing(.two)) {
            ForEach(inputs, id: \.self) { input in
                MapFirstChoiceTile(
                    title: title(for: input),
                    icon: CreatePresentation.icon(for: input),
                    isSelected: input == selectedInput,
                    action: { select(input) }
                )
                .accessibilityHint(input == .multiline && !proGranted ? "Requires Pro" : "")
            }
        }
    }

    private func title(for input: CreateInput) -> String {
        input == .multiline && !proGranted ? "Multi-line · Pro" : CreatePresentation.title(for: input)
    }
}

private struct CreateTextShapeEditor: View {
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            TextField("A, heart, star, dog, cat, fish…", text: $text)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.sentences)
                .accessibilityIdentifier("create.text-shape")
            Text("A single A–Z creates an initial. Shape names map locally to a known outline; for any more complex shape, draw it or import a route.")
                .font(SRTokens.font(.caption))
        }
    }
}

private struct CreateSketchStroke: Identifiable, Equatable {
    let id: UUID
    var points: [CGPoint]

    init(id: UUID = UUID(), points: [CGPoint]) {
        self.id = id
        self.points = points
    }
}

private struct CreateSketchEditor: View {
    @Binding var strokes: [CreateSketchStroke]
    let allowsMultipleStrokes: Bool
    let update: ([CreateSketchStroke]) -> Void
    @State private var activeStroke: CreateSketchStroke?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Canvas { context, size in
                for stroke in strokes + (activeStroke.map { [$0] } ?? []) {
                    guard let first = stroke.points.first else { continue }
                    var path = Path()
                    path.move(to: scaled(first, in: size))
                    for point in stroke.points.dropFirst() {
                        path.addLine(to: scaled(point, in: size))
                    }
                    context.stroke(
                        path,
                        with: .color(SRTokens.color(.routePrimary, scheme: colorScheme)),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
                    )
                }
            }
            .frame(height: 220)
            .background(
                SRTokens.color(.surfaceBase, scheme: colorScheme),
                in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                    .stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1)
            }
            .contentShape(Rectangle())
            .gesture(drawGesture)
            .accessibilityIdentifier("create.sketch-canvas")

            HStack {
                Text(allowsMultipleStrokes ? "Draw up to 16 separate lines." : "Draw one continuous line.")
                    .font(SRTokens.font(.caption))
                Spacer()
                Button("Clear") {
                    strokes = []
                    activeStroke = nil
                    update([])
                }
                .font(SRTokens.font(.button))
            }
        }
    }

    private var drawGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let point = normalized(value.location, in: value.startLocation)
                if activeStroke == nil { activeStroke = CreateSketchStroke(points: [point]) }
                guard activeStroke?.points.last != point else { return }
                activeStroke?.points.append(point)
            }
            .onEnded { value in
                guard var completed = activeStroke else { return }
                completed.points.append(normalized(value.location, in: value.startLocation))
                guard completed.points.count >= 2 else { activeStroke = nil; return }
                if allowsMultipleStrokes {
                    if strokes.count < 16 { strokes.append(completed) }
                } else {
                    strokes = [completed]
                }
                activeStroke = nil
                update(strokes)
            }
    }

    private func normalized(_ location: CGPoint, in _: CGPoint) -> CGPoint {
        // Canvas size is fixed by the editor contract. Values are kept in raw canvas space and
        // normalized by ShapeIntelligence, so clamping is only needed to keep drags in bounds.
        CGPoint(x: min(max(0, location.x), 1_000), y: min(max(0, location.y), 220))
    }

    private func scaled(_ point: CGPoint, in _: CGSize) -> CGPoint { point }
}

private struct MapFirstEditorSectionTitle: View {
    let title: LocalizedStringResource

    var body: some View {
        Text(title)
            .font(SRTokens.font(.bodyEmphasis))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum CreateDistancePreset: Double, CaseIterable, Identifiable {
    case oneKilometer = 1_000
    case threeKilometers = 3_000
    case fiveKilometers = 5_000
    case tenKilometers = 10_000

    var id: Double { rawValue }
}

private enum CreateDistanceRangePreset: String, CaseIterable, Identifiable {
    case twoToThree
    case threeToFive
    case fiveToTen
    case tenToFifteen

    var id: String { rawValue }

    var minimumDistanceMeters: Double {
        switch self {
        case .twoToThree: 2_000
        case .threeToFive: 3_000
        case .fiveToTen: 5_000
        case .tenToFifteen: 10_000
        }
    }

    var maximumDistanceMeters: Double {
        switch self {
        case .twoToThree: 3_000
        case .threeToFive: 5_000
        case .fiveToTen: 10_000
        case .tenToFifteen: 15_000
        }
    }
}

private struct MapFirstDistanceEditor: View {
    let selection: CreateDistanceSelection
    let targetDistanceMeters: Double
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let selectPreset: (Double) -> Void
    let selectRange: (Double, Double) -> Void
    let decreaseMinimum: () -> Void
    let increaseMinimum: () -> Void
    let decreaseMaximum: () -> Void
    let increaseMaximum: () -> Void

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            MapFirstEditorSectionTitle(title: "Distance")
            Text("Choose a quick target, or give ShapeRoom room to find a better road shape.")
                .font(SRTokens.font(.caption))

            LazyVGrid(columns: columns, spacing: SRTokens.spacing(.two)) {
                ForEach(CreateDistancePreset.allCases) { preset in
                    MapFirstChoiceTile(
                        title: CreatePresentation.distanceLabel(preset.rawValue),
                        icon: .routeDistance,
                        isSelected: selection == .preset && preset.rawValue == targetDistanceMeters,
                        action: { selectPreset(preset.rawValue) }
                    )
                }
            }

            MapFirstRangeModeButton(
                isSelected: selection == .range,
                summary: CreatePresentation.distanceRangeLabel(
                    minimum: minimumDistanceMeters,
                    maximum: maximumDistanceMeters
                ),
                action: { selectRange(minimumDistanceMeters, maximumDistanceMeters) }
            )

            if selection == .range {
                MapFirstRangePresetGrid(
                    minimumDistanceMeters: minimumDistanceMeters,
                    maximumDistanceMeters: maximumDistanceMeters,
                    selectRange: selectRange
                )
                MapFirstRangeBoundsControl(
                    minimumDistanceMeters: minimumDistanceMeters,
                    maximumDistanceMeters: maximumDistanceMeters,
                    decreaseMinimum: decreaseMinimum,
                    increaseMinimum: increaseMinimum,
                    decreaseMaximum: decreaseMaximum,
                    increaseMaximum: increaseMaximum
                )
                Text("Only walking routes inside this range are recommended. The actual distance is shown before saving.")
                    .font(SRTokens.font(.caption))
            }
        }
    }
}

private struct MapFirstRangeModeButton: View {
    let isSelected: Bool
    let summary: String
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: SRTokens.spacing(.three)) {
                SRIcon(.routePrecision, accessibility: .decorative)
                VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                    Text("Use a distance range")
                        .font(SRTokens.font(.bodyEmphasis))
                    Text(isSelected ? summary : "More room to match nearby roads")
                        .font(SRTokens.font(.caption))
                }
                Spacer(minLength: 0)
                if isSelected { SRIcon(.success, size: .iconSmall, accessibility: .nearbyLabel) }
            }
            .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
            .padding(SRTokens.spacing(.three))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                SRTokens.color(isSelected ? .surfacePrivacy : .surfaceBase, scheme: colorScheme),
                in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                    .stroke(
                        SRTokens.color(isSelected ? .borderFocus : .borderSubtle, scheme: colorScheme),
                        lineWidth: isSelected ? 3 : 1
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Use a distance range")
        .accessibilityValue(isSelected ? summary : "Not selected")
    }
}

private struct MapFirstRangePresetGrid: View {
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let selectRange: (Double, Double) -> Void

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text("Quick ranges")
                .font(SRTokens.font(.caption))
            LazyVGrid(columns: columns, spacing: SRTokens.spacing(.two)) {
                ForEach(CreateDistanceRangePreset.allCases) { preset in
                    MapFirstChoiceTile(
                        title: CreatePresentation.distanceRangeLabel(
                            minimum: preset.minimumDistanceMeters,
                            maximum: preset.maximumDistanceMeters
                        ),
                        icon: .routeDistance,
                        isSelected: preset.minimumDistanceMeters == minimumDistanceMeters
                            && preset.maximumDistanceMeters == maximumDistanceMeters,
                        action: {
                            selectRange(preset.minimumDistanceMeters, preset.maximumDistanceMeters)
                        }
                    )
                }
            }
        }
    }
}

private struct MapFirstRangeBoundsControl: View {
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let decreaseMinimum: () -> Void
    let increaseMinimum: () -> Void
    let decreaseMaximum: () -> Void
    let increaseMaximum: () -> Void

    var body: some View {
        VStack(spacing: SRTokens.spacing(.two)) {
            MapFirstRangeBoundRow(
                title: "Minimum",
                value: CreatePresentation.distanceLabel(minimumDistanceMeters),
                canDecrease: minimumDistanceMeters > 500,
                canIncrease: minimumDistanceMeters < maximumDistanceMeters - 500,
                decrease: decreaseMinimum,
                increase: increaseMinimum
            )
            MapFirstRangeBoundRow(
                title: "Maximum",
                value: CreatePresentation.distanceLabel(maximumDistanceMeters),
                canDecrease: maximumDistanceMeters > minimumDistanceMeters + 500,
                canIncrease: maximumDistanceMeters < 50_000,
                decrease: decreaseMaximum,
                increase: increaseMaximum
            )
        }
    }
}

private struct MapFirstRangeBoundRow: View {
    let title: LocalizedStringResource
    let value: String
    let canDecrease: Bool
    let canIncrease: Bool
    let decrease: () -> Void
    let increase: () -> Void

    var body: some View {
        HStack(spacing: SRTokens.spacing(.two)) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.zero)) {
                Text(title)
                    .font(SRTokens.font(.caption))
                Text(value)
                    .font(SRTokens.font(.metricSecondary))
            }
            Spacer()
            MapFirstRangeStepButton(
                symbol: "−",
                accessibilityLabel: "Decrease \(String(localized: title))",
                isEnabled: canDecrease,
                action: decrease
            )
            MapFirstRangeStepButton(
                symbol: "+",
                accessibilityLabel: "Increase \(String(localized: title))",
                isEnabled: canIncrease,
                action: increase
            )
        }
        .padding(.horizontal, SRTokens.spacing(.three))
        .frame(minHeight: SRTokens.size(.buttonLarge))
    }
}

private struct MapFirstRangeStepButton: View {
    let symbol: String
    let accessibilityLabel: String
    let isEnabled: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            Text(symbol)
                .font(SRTokens.font(.title3))
                .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
                .frame(width: SRTokens.size(.hitMinimum), height: SRTokens.size(.hitMinimum))
                .background(
                    SRTokens.color(.surfaceRaised, scheme: colorScheme),
                    in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                        .stroke(SRTokens.color(.borderSubtle, scheme: colorScheme), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct MapFirstChoiceTile: View {
    let title: String
    let icon: SRIconName
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: SRTokens.spacing(.two)) {
                SRIcon(icon, size: .iconSmall, accessibility: .decorative)
                Text(title)
                    .font(SRTokens.font(.bodyEmphasis))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
            .padding(.horizontal, SRTokens.spacing(.three))
            .frame(maxWidth: .infinity, minHeight: SRTokens.size(.buttonRegular), alignment: .leading)
            .background(
                SRTokens.color(isSelected ? .surfacePrivacy : .surfaceBase, scheme: colorScheme),
                in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                    .stroke(
                        SRTokens.color(isSelected ? .borderFocus : .borderSubtle, scheme: colorScheme),
                        lineWidth: isSelected ? 3 : 1
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

private struct MapFirstCandidateSummary: View {
    let candidate: RouteCandidate
    let isImported: Bool

    var body: some View {
        HStack(spacing: SRTokens.spacing(.three)) {
            SRIcon(.routeCandidate, accessibility: .decorative)
            VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                Text("Road route ready")
                    .font(SRTokens.font(.bodyEmphasis))
                Text("\(CreatePresentation.distanceLabel(candidate.estimatedDistanceMeters)) · \(isImported ? "imported planned route" : "MapKit walking route")")
                    .font(SRTokens.font(.caption))
                Text(isImported ? "Exact course geometry from your file" : "Road-shape score \(Int(candidate.score.rounded())) / 100")
                    .font(SRTokens.font(.caption))
            }
            Spacer()
            SRIcon(.success, accessibility: .nearbyLabel)
        }
    }
}

private struct MapFirstCandidatePicker: View {
    let candidates: [RouteCandidate]
    let selectedCandidateID: RouteID?
    let select: (RouteCandidate) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: SRTokens.spacing(.two)) {
                ForEach(Array(candidates.enumerated()), id: \.element.id) { index, candidate in
                    let isSelected = candidate.id == selectedCandidateID
                    Button {
                        select(candidate)
                    } label: {
                        VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                            Text("Option \(index + 1)")
                                .font(SRTokens.font(.badge))
                            Text(CreatePresentation.distanceLabel(candidate.estimatedDistanceMeters))
                                .font(SRTokens.font(.bodyEmphasis))
                            Text("Score \(Int(candidate.score.rounded()))")
                                .font(SRTokens.font(.caption))
                        }
                        .foregroundStyle(SRTokens.color(.textPrimary, scheme: colorScheme))
                        .padding(.horizontal, SRTokens.spacing(.three))
                        .frame(minWidth: 104, minHeight: SRTokens.size(.buttonLarge), alignment: .leading)
                        .background(
                            SRTokens.color(isSelected ? .surfacePrivacy : .surfaceBase, scheme: colorScheme),
                            in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                                .stroke(
                                    SRTokens.color(isSelected ? .borderFocus : .borderSubtle, scheme: colorScheme),
                                    lineWidth: isSelected ? 2 : 1
                                )
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Route option \(index + 1), \(CreatePresentation.distanceLabel(candidate.estimatedDistanceMeters))")
                    .accessibilityValue(isSelected ? "Selected" : "Not selected")
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

private struct MapFirstLocationPrimer: View {
    let continueAction: () -> Void
    let cancelAction: () -> Void

    var body: some View {
        ZStack {
            SRTokens.color(.scrim, scheme: .dark)
                .ignoresSafeArea()
                .onTapGesture(perform: cancelAction)

            SRSurfaceChrome(cornerRadius: .sheet) {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
                    HStack(spacing: SRTokens.spacing(.three)) {
                        SRIcon(.privacyLocal, size: .iconLarge, accessibility: .decorative)
                        Text("Use your current location?")
                            .font(SRTokens.font(.title2))
                    }
                    Text("ShapeRoom uses it once to centre this map and build the route. Your original route coordinates stay on this device.")
                        .font(SRTokens.font(.body))
                    SRButton(title: "Use my current location", icon: .routePin, size: .large, action: continueAction)
                    SRButton(title: "Not now", icon: nil, style: .tertiary, action: cancelAction)
                }
                .padding(SRTokens.spacing(.five))
            }
            .padding(SRTokens.spacing(.five))
            .accessibilityAddTraits(.isModal)
        }
    }
}

private struct MapFirstPinMarker: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        SRIcon(.routePin, accessibility: .decorative)
            .padding(SRTokens.spacing(.two))
            .background(SRTokens.color(.backgroundMapControl, scheme: colorScheme), in: Circle())
            .overlay { Circle().stroke(SRTokens.color(.borderFocus, scheme: colorScheme), lineWidth: 2) }
            .shadow(color: SRTokens.shadowColor(scheme: colorScheme), radius: 6, y: 3)
    }
}

private struct MapFirstCenterMarker: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: SRTokens.spacing(.one)) {
            SRIcon(.routePin, size: .iconRegular, accessibility: .decorative)
                .padding(SRTokens.spacing(.two))
                .background(SRTokens.color(.backgroundMapControl, scheme: colorScheme), in: Circle())
                .overlay { Circle().stroke(SRTokens.color(.borderFocus, scheme: colorScheme), lineWidth: 2) }
            Circle()
                .fill(SRTokens.color(.routePrimary, scheme: colorScheme))
                .frame(width: 6, height: 6)
        }
        .shadow(color: SRTokens.shadowColor(scheme: colorScheme), radius: 6, y: 3)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private enum CreatePresentation {
    static func title(for input: CreateInput) -> String {
        switch input {
        case .template: "Template"
        case .sketch: "Sketch"
        case .text: "Text prompt"
        case .image: "Image"
        case .multiline: "Multi-line"
        case .routeFile: "Imported"
        }
    }

    static func icon(for input: CreateInput) -> SRIconName {
        switch input {
        case .template: .shapeHeart
        case .sketch: .routeCreate
        case .text: .shapeInitials
        case .image: .routeMap
        case .multiline: .routePrecision
        case .routeFile: .routeMap
        }
    }

    static func title(for template: ShapeTemplate) -> String {
        switch template {
        case .heart: "Heart"
        case .star: "Star"
        case .dog: "Dog"
        case .cat: "Cat"
        case .fish: "Fish"
        case .lightning: "Lightning"
        case .crown: "Crown"
        default: template.rawValue
        }
    }

    static func icon(for template: ShapeTemplate) -> SRIconName {
        switch template {
        case .heart: .shapeHeart
        case .star: .shapeStar
        case .dog: .shapeDog
        case .cat: .shapeCat
        case .fish: .shapeFish
        case .lightning: .routePrecision
        case .crown: .challenge
        default: .shapeInitials
        }
    }

    static func distanceLabel(_ distance: Double) -> String {
        if distance < 1_000 { return "\(Int(distance)) m" }
        let kilometers = distance / 1_000
        return kilometers.rounded() == kilometers ? "\(Int(kilometers)) km" : "\(kilometers.formatted(.number.precision(.fractionLength(1)))) km"
    }

    static func distanceRangeLabel(minimum: Double, maximum: Double) -> String {
        "\(distanceLabel(minimum))–\(distanceLabel(maximum))"
    }

    static func distanceSummary(
        selection: CreateDistanceSelection,
        target: Double,
        minimum: Double,
        maximum: Double
    ) -> String {
        switch selection {
        case .preset: "\(distanceLabel(target)) target"
        case .range: "\(distanceRangeLabel(minimum: minimum, maximum: maximum)) range"
        }
    }
}

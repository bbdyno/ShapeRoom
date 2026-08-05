import CoreLocation
import MapKit
import Observation
import SwiftUI
import AppCore
import DesignSystem
import Domain
import PurchaseKit
import RouteCore
import ShapeIntelligence

public enum FeatureCreateBoundary { public static let isBootstrap = false }

public enum CreateInput: String, CaseIterable, Sendable {
    case template
    case sketch
    case text
    case image
    case multiline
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
    public var selectedInput: CreateInput = .template
    public var locationSource: CreateLocationSource = .mapCenter
    public var selectedMode: RouteGenerationMode = .standard
    public var textInput = ""
    public private(set) var distanceSelection: CreateDistanceSelection = .preset
    public private(set) var distanceMeters = 1_000.0
    public private(set) var minimumDistanceMeters = 3_000.0
    public private(set) var maximumDistanceMeters = 5_000.0
    public private(set) var mapCenter = try! GeographicPoint(latitude: 37.5665, longitude: 126.9780)
    public private(set) var currentLocationAnchor: RouteLocationAnchor?
    public private(set) var searchedAnchor: RouteLocationAnchor?
    public private(set) var droppedPinAnchor: RouteLocationAnchor?
    public private(set) var isLocating = false
    public private(set) var state: CreateState = .draft
    public private(set) var candidates: [RouteCandidate] = []
    public private(set) var selectedCandidate: RouteCandidate?
    public private(set) var persistedProject: RouteProject?
    public private(set) var message: String?

    private let projects: any RouteProjectRepository
    private let quota: ProjectQuotaLedger
    private let routePlanner: any MapRoutePlanning
    private let locationAnchorProvider: any RouteLocationAnchoring

    public init(
        projects: any RouteProjectRepository,
        quota: ProjectQuotaLedger,
        routePlanner: any MapRoutePlanning = MapKitRouteProvider(),
        locationAnchorProvider: (any RouteLocationAnchoring)? = nil
    ) {
        self.projects = projects
        self.quota = quota
        self.routePlanner = routePlanner
        self.locationAnchorProvider = locationAnchorProvider ?? CurrentLocationAnchorProvider()
    }

    public func chooseInput(_ input: CreateInput, proGranted: Bool) -> Bool {
        guard input == .template || input == .sketch || proGranted else {
            message = "This input is available with Pro. You can still create a template route for free."
            return false
        }
        selectedInput = input
        return true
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
        guard !trimmed.isEmpty else { return }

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

    public func generateLocalPreview() async {
        state = .generating
        message = nil
        do {
            let template = selectedTemplate
            let shape = try DefaultShapeTemplateProvider().makeShape(TemplateShapeRequest(template: template))
            let request = try RouteGenerationRequest(shapeSpec: shape, mode: selectedMode, candidateLimit: 1)
            let context = try RoutePlanningContext(
                anchor: try await routeAnchor(),
                distancePreference: routeDistancePreference
            )
            let values = try await routePlanner.generate(request, context: context)
            candidates = values
            selectedCandidate = values.first
            state = values.isEmpty ? .noCandidate : .selected
            message = "Best nearby road match prepared. Review the shape before following it outdoors."
        } catch let issue as RoutePlanningIssue {
            candidates = []
            state = .noCandidate
            message = issue == .providerUnavailable
                ? "Apple Maps walking directions are unavailable right now. Check your connection and try again."
                : "No recognisable road shape was found after checking nearby rotations. Move the map or try a longer distance."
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

    /// The local project write precedes the idempotent quota event. A quota failure never deletes
    /// the persisted project and never retries a consumption with a different identifier.
    public func persistSelectedProject() async -> RouteProject? {
        guard let selectedCandidate else { return nil }
        do {
            let shape = try DefaultShapeTemplateProvider().makeShape(TemplateShapeRequest(template: selectedTemplate))
            let project = try RouteProject(shapeSpec: shape, selectedCandidate: selectedCandidate)
            let persisted = try await projects.persist(project)
            let consumed = await quota.consumeAfterSuccessfulPersistence(
                selectedMode == .standard ? .standardProject : .precisionProject,
                state: .free,
                persistenceID: persisted.quotaConsumptionID.rawValue
            )
            persistedProject = project
            state = consumed ? .selected : .quotaRecoveryNeeded
            message = consumed
                ? "Saved locally. Choose Run when you are ready to import or guide a completion."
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

    private func invalidatePreview() {
        candidates = []
        selectedCandidate = nil
        persistedProject = nil
        state = .draft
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

    private let onRequestPro: () -> Void
    private let onProjectReady: (RouteProject) -> Void

    public init(
        projects: any RouteProjectRepository,
        quota: ProjectQuotaLedger,
        onRequestPro: @escaping () -> Void,
        onProjectReady: @escaping (RouteProject) -> Void
    ) {
        _model = State(initialValue: CreateViewModel(projects: projects, quota: quota))
        self.onRequestPro = onRequestPro
        self.onProjectReady = onProjectReady
    }

    public var body: some View {
        ZStack {
            MapFirstCanvas(
                cameraPosition: $cameraPosition,
                locationSource: model.locationSource,
                pinCoordinate: coordinate(for: model.droppedPinAnchor),
                candidates: model.candidates,
                mapCenterChanged: model.updateMapCenter,
                pinDropped: model.dropPin
            )
            .ignoresSafeArea(edges: .top)

            VStack(spacing: SRTokens.spacing(.three)) {
                MapFirstSearchBar(query: $searchQuery, search: search)
                Spacer(minLength: SRTokens.spacing(.twelve))
                if !isEditorExpanded {
                    MapFirstSourceStatus(source: model.locationSource, hasPin: model.droppedPinAnchor != nil)
                }
                MapFirstComposer(
                    selectedInput: model.selectedInput,
                    selectedTemplate: $model.selectedTemplate,
                    distanceSelection: model.distanceSelection,
                    distanceMeters: model.distanceMeters,
                    minimumDistanceMeters: model.minimumDistanceMeters,
                    maximumDistanceMeters: model.maximumDistanceMeters,
                    state: model.state,
                    candidate: model.selectedCandidate,
                    message: model.message,
                    isExpanded: $isEditorExpanded,
                    chooseInput: chooseInput,
                    selectDistancePreset: model.selectDistancePreset,
                    selectDistanceRange: { minimum, maximum in
                        model.selectDistanceRange(minimum: minimum, maximum: maximum)
                    },
                    decreaseMinimumDistance: { model.adjustMinimumDistance(by: -500) },
                    increaseMinimumDistance: { model.adjustMinimumDistance(by: 500) },
                    decreaseMaximumDistance: { model.adjustMaximumDistance(by: -500) },
                    increaseMaximumDistance: { model.adjustMaximumDistance(by: 500) },
                    generate: generate,
                    save: save
                )
            }
            .padding(.horizontal, SRTokens.spacing(.three))
            .padding(.top, SRTokens.spacing(.two))
            .padding(.bottom, SRTokens.spacing(.three))

            MapFirstToolRail(
                selectedSource: model.locationSource,
                isLocating: model.isLocating,
                currentLocation: useCurrentLocation,
                mapCenter: model.useMapCenter,
                dropPin: model.beginPinPlacement
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .padding(.top, SRTokens.spacing(.twelve) + SRTokens.spacing(.ten))
            .padding(.trailing, SRTokens.spacing(.three))
            .opacity(isEditorExpanded ? 0 : 1)
            .allowsHitTesting(!isEditorExpanded)

            if showsLocationPrimer {
                MapFirstLocationPrimer(
                    continueAction: locateAfterPrimer,
                    cancelAction: { showsLocationPrimer = false }
                )
            }
        }
        .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme))
        .accessibilityIdentifier("tab.create")
        .onChange(of: model.candidates) { _, candidates in
            guard let region = Self.region(fitting: candidates.flatMap(\.localPath.points)) else { return }
            cameraPosition = .region(region)
        }
    }

    private func chooseInput(_ input: CreateInput) {
        if !model.chooseInput(input, proGranted: false) { onRequestPro() }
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
        isEditorExpanded = false
        Task { await model.generateLocalPreview() }
    }

    private func save() {
        Task {
            if let project = await model.persistSelectedProject() {
                onProjectReady(project)
            }
        }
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

    private static func region(fitting points: [GeographicPoint]) -> MKCoordinateRegion? {
        guard !points.isEmpty else { return nil }
        let latitudes = points.map(\.latitude)
        let longitudes = points.map(\.longitude)
        guard let minimumLatitude = latitudes.min(), let maximumLatitude = latitudes.max(),
              let minimumLongitude = longitudes.min(), let maximumLongitude = longitudes.max() else {
            return nil
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: (minimumLatitude + maximumLatitude) / 2,
                longitude: (minimumLongitude + maximumLongitude) / 2
            ),
            span: MKCoordinateSpan(
                latitudeDelta: max(0.006, (maximumLatitude - minimumLatitude) * 1.35),
                longitudeDelta: max(0.006, (maximumLongitude - minimumLongitude) * 1.35)
            )
        )
    }
}

private struct MapFirstCanvas: View {
    @Binding var cameraPosition: MapCameraPosition
    let locationSource: CreateLocationSource
    let pinCoordinate: CLLocationCoordinate2D?
    let candidates: [RouteCandidate]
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
                    MapPolyline(coordinates: candidate.localPath.points.map {
                        CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
                    })
                    .stroke(
                        index == 0
                            ? SRTokens.color(.routePrimary, scheme: colorScheme)
                            : SRTokens.color(.routeAlternative, scheme: colorScheme),
                        style: StrokeStyle(lineWidth: index == 0 ? 7 : 4, lineCap: .round, lineJoin: .round)
                    )
                }
            }
            .mapStyle(.standard(elevation: .realistic, emphasis: .muted))
            .mapControlVisibility(.hidden)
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
    let search: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        SRSurfaceChrome(cornerRadius: .control) {
            HStack(spacing: SRTokens.spacing(.two)) {
                SRIcon(.routeMap, accessibility: .decorative)
                TextField("Search a park, area, or address", text: $query)
                    .textFieldStyle(.plain)
                    .font(SRTokens.font(.body))
                    .submitLabel(.search)
                    .onSubmit(search)
                    .accessibilityIdentifier("create.search.field")
                Button(action: search) {
                    Text("Search")
                        .font(SRTokens.font(.button))
                        .foregroundStyle(SRTokens.color(.textInverse, scheme: colorScheme))
                        .padding(.horizontal, SRTokens.spacing(.three))
                        .frame(minHeight: SRTokens.size(.hitMinimum))
                        .background(
                            SRTokens.color(.routePrimary, scheme: colorScheme),
                            in: RoundedRectangle(cornerRadius: SRTokens.radius(.control), style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
    @Binding var selectedTemplate: ShapeTemplate
    let distanceSelection: CreateDistanceSelection
    let distanceMeters: Double
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let state: CreateState
    let candidate: RouteCandidate?
    let message: String?
    @Binding var isExpanded: Bool
    let chooseInput: (CreateInput) -> Void
    let selectDistancePreset: (Double) -> Void
    let selectDistanceRange: (Double, Double) -> Void
    let decreaseMinimumDistance: () -> Void
    let increaseMinimumDistance: () -> Void
    let decreaseMaximumDistance: () -> Void
    let increaseMaximumDistance: () -> Void
    let generate: () -> Void
    let save: () -> Void

    var body: some View {
        SRSurfaceChrome(cornerRadius: .sheet) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                MapFirstSelectionSummary(
                    template: selectedTemplate,
                    distanceSelection: distanceSelection,
                    distanceMeters: distanceMeters,
                    minimumDistanceMeters: minimumDistanceMeters,
                    maximumDistanceMeters: maximumDistanceMeters,
                    isExpanded: isExpanded,
                    toggle: { isExpanded.toggle() }
                )

                if isExpanded {
                    ScrollView {
                        MapFirstEditorControls(
                            selectedInput: selectedInput,
                            selectedTemplate: $selectedTemplate,
                            distanceSelection: distanceSelection,
                            distanceMeters: distanceMeters,
                            minimumDistanceMeters: minimumDistanceMeters,
                            maximumDistanceMeters: maximumDistanceMeters,
                            chooseInput: chooseInput,
                            selectDistancePreset: selectDistancePreset,
                            selectDistanceRange: selectDistanceRange,
                            decreaseMinimumDistance: decreaseMinimumDistance,
                            increaseMinimumDistance: increaseMinimumDistance,
                            decreaseMaximumDistance: decreaseMaximumDistance,
                            increaseMaximumDistance: increaseMaximumDistance
                        )
                    }
                    .scrollIndicators(.hidden)
                    .frame(maxHeight: 310)
                } else if let candidate {
                    MapFirstCandidateSummary(candidate: candidate)
                }

                if let message {
                    Text(message)
                        .font(SRTokens.font(.caption))
                        .lineLimit(2)
                        .accessibilityIdentifier("create.message")
                }

                SRButton(
                    title: primaryTitle,
                    icon: candidate == nil ? .routeCandidate : .success,
                    size: .large,
                    isLoading: state == .generating,
                    action: candidate == nil ? generate : save
                )
                .accessibilityIdentifier(candidate == nil ? "create.generate" : "create.save")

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
        if candidate != nil { return "Save this route" }
        return "Generate road route"
    }
}

private struct MapFirstSelectionSummary: View {
    let template: ShapeTemplate
    let distanceSelection: CreateDistanceSelection
    let distanceMeters: Double
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let isExpanded: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: SRTokens.spacing(.three)) {
            SRIcon(CreatePresentation.icon(for: template), size: .iconLarge, accessibility: .decorative)
            VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                Text("\(CreatePresentation.title(for: template)) route")
                    .font(SRTokens.font(.title3))
                Text(
                    "\(CreatePresentation.distanceSummary(selection: distanceSelection, target: distanceMeters, minimum: minimumDistanceMeters, maximum: maximumDistanceMeters)) · walking roads"
                )
                    .font(SRTokens.font(.caption))
            }
            Spacer()
            SRButton(
                title: isExpanded ? "Done" : "Change",
                icon: nil,
                style: .tertiary,
                action: toggle
            )
            .frame(width: 104)
        }
    }
}

private struct MapFirstEditorControls: View {
    let selectedInput: CreateInput
    @Binding var selectedTemplate: ShapeTemplate
    let distanceSelection: CreateDistanceSelection
    let distanceMeters: Double
    let minimumDistanceMeters: Double
    let maximumDistanceMeters: Double
    let chooseInput: (CreateInput) -> Void
    let selectDistancePreset: (Double) -> Void
    let selectDistanceRange: (Double, Double) -> Void
    let decreaseMinimumDistance: () -> Void
    let increaseMinimumDistance: () -> Void
    let decreaseMaximumDistance: () -> Void
    let increaseMaximumDistance: () -> Void

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]
    private let templates: [ShapeTemplate] = [.heart, .star, .dog, .cat, .fish]

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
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

            MapFirstEditorSectionTitle(title: "Input")
            LazyVGrid(columns: columns, spacing: SRTokens.spacing(.two)) {
                ForEach(CreateInput.allCases, id: \.rawValue) { input in
                    MapFirstChoiceTile(
                        title: CreatePresentation.title(for: input),
                        icon: CreatePresentation.icon(for: input),
                        isSelected: input == selectedInput,
                        action: { chooseInput(input) }
                    )
                }
            }
        }
    }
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

    var body: some View {
        HStack(spacing: SRTokens.spacing(.three)) {
            SRIcon(.routeCandidate, accessibility: .decorative)
            VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                Text("Road route ready")
                    .font(SRTokens.font(.bodyEmphasis))
                Text("\(CreatePresentation.distanceLabel(candidate.estimatedDistanceMeters)) · MapKit walking route")
                    .font(SRTokens.font(.caption))
                Text("Road-shape score \(Int(candidate.score.rounded())) / 100")
                    .font(SRTokens.font(.caption))
            }
            Spacer()
            SRIcon(.success, accessibility: .nearbyLabel)
        }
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
        }
    }

    static func icon(for input: CreateInput) -> SRIconName {
        switch input {
        case .template: .shapeHeart
        case .sketch: .routeCreate
        case .text: .shapeInitials
        case .image: .routeMap
        case .multiline: .routePrecision
        }
    }

    static func title(for template: ShapeTemplate) -> String {
        switch template {
        case .heart: "Heart"
        case .star: "Star"
        case .dog: "Dog"
        case .cat: "Cat"
        case .fish: "Fish"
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

import Observation
import SwiftUI
import UniformTypeIdentifiers
import AppCore
import CompletionMatchingKit
import DesignSystem
import Domain
import PublishedResultKit
import RouteGuidanceKit
import ShareKit
import WorkoutFileImportKit
import WorkoutImportKit

public enum FeatureRunBoundary { public static let isBootstrap = false }

public enum RunTrackingChoice: String, CaseIterable, Sendable {
    case healthImport
    case fileImport
    case guideOnly
    case manualLocal
}

public enum RunPhase: Equatable, Sendable {
    case chooseMethod
    case importPrimer
    case importing
    case guideOnly
    case review
    case sharePreview
}

public struct RunOutcome: Equatable, Sendable {
    public let localResultID: UUID
    public let routeProjectID: RouteProjectID
    public let distanceMeters: Double
    public let durationSeconds: Int
    public let isManual: Bool
    public let completionBand: CompletionBand?

    public init(
        routeProjectID: RouteProjectID,
        distanceMeters: Double,
        durationSeconds: Int,
        isManual: Bool,
        completionBand: CompletionBand? = nil
    ) {
        self.localResultID = UUID()
        self.routeProjectID = routeProjectID
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.isManual = isManual
        self.completionBand = completionBand
    }
}

public struct RunCompletionSummary: Equatable, Sendable {
    public let distanceMeters: Double
    public let durationSeconds: Int
    public let completionBand: CompletionBand?
    public let spatialCoverage: Double?
    public let shapeSimilarity: Double?
    public let isManual: Bool
}

public struct RunSharePreviewData: Equatable, Sendable {
    public let normalizedPointCount: Int
    public let completionBand: PublishedCompletionBand
}

@MainActor
@Observable
public final class RunViewModel {
    public var selectedChoice: RunTrackingChoice = .healthImport
    public private(set) var phase: RunPhase = .chooseMethod
    public private(set) var statusMessage: String?
    public private(set) var isWorking = false
    public private(set) var workoutCandidates: [ImportedWorkoutSummary] = []
    public private(set) var completionSummary: RunCompletionSummary?
    public private(set) var guidanceState: RouteGuidanceState = .ready
    public private(set) var sharePreview: RunSharePreviewData?
    public private(set) var importedWorkoutID: UUID?

    public init() {}

    public func continueFromMethod() {
        switch selectedChoice {
        case .healthImport: phase = .importPrimer
        case .fileImport: phase = .importing
        case .guideOnly: phase = .guideOnly
        case .manualLocal: phase = .review
        }
    }

    public func continueAfterPrimer() {
        phase = .importing
        statusMessage = "Ready to read a completed workout after your explicit permission."
    }

    public func importedCompletionReady() { phase = .review }
    public func completeGuideOnly() { phase = .review }
    public func beginSharePreview(project: RouteProject) {
        do {
            let capsule = try RouteCapsuleFactory().makeCapsule(
                from: project.selectedCandidate,
                shapeID: project.shapeSpec.id
            )
            let pointCount = capsule.normalizedPath.strokes.reduce(0) { $0 + $1.points.count }
            let publishedBand: PublishedCompletionBand = completionSummary?.completionBand == .partial
                ? .completedRecently
                : .completed
            sharePreview = RunSharePreviewData(
                normalizedPointCount: pointCount,
                completionBand: publishedBand
            )
            phase = .sharePreview
        } catch {
            statusMessage = "The sanitized share preview could not be created. Your local result is unchanged."
        }
    }
    public func returnToReview() { phase = .review }
    public func returnToMethod() {
        phase = .chooseMethod
        statusMessage = nil
        workoutCandidates = []
    }

    public func importHealthWorkout(
        for project: RouteProject,
        authorization: any HealthAuthorizationProviding,
        importer: any WorkoutImporting,
        matcher: any PlannedRouteMatching
    ) async {
        isWorking = true
        statusMessage = "Requesting read-only Health access…"
        defer { isWorking = false }

        let readiness = await authorization.requestReadAuthorization()
        guard readiness == .requestIssued || readiness == .needsExplicitRequest else {
            statusMessage = healthAuthorizationMessage(readiness)
            return
        }

        statusMessage = "Looking for a completed workout with route data…"
        switch await importer.importWorkout(forRouteID: project.id.rawValue, source: .healthKitReadOnly) {
        case .success(let workout):
            evaluate(workout, for: project, matcher: matcher)
        case .failure(.multipleWorkouts):
            if let discovery = importer as? any WorkoutCandidateDiscovering {
                workoutCandidates = await discovery.candidateWorkouts(
                    forRouteID: project.id.rawValue,
                    source: .healthKitReadOnly
                )
            }
            statusMessage = workoutCandidates.isEmpty
                ? "Several workouts matched, but none had usable route data."
                : "Choose the completed workout you want to compare."
        case .failure(let issue):
            statusMessage = workoutImportMessage(issue)
        }
    }

    public func chooseWorkoutCandidate(
        _ workout: ImportedWorkoutSummary,
        for project: RouteProject,
        matcher: any PlannedRouteMatching
    ) {
        evaluate(workout, for: project, matcher: matcher)
    }

    public func importWorkoutFile(
        named fileName: String,
        data: Data,
        for project: RouteProject,
        importer: any WorkoutFileImporting,
        matcher: any PlannedRouteMatching
    ) {
        let kind: WorkoutFileKind = switch URL(fileURLWithPath: fileName).pathExtension.lowercased() {
        case "gpx": .gpx
        case "tcx": .tcx
        case "fit": .fit
        default: .unsupported
        }

        switch importer.validate(.init(fileName: fileName, kind: kind, data: data)) {
        case .accepted(let workout):
            guard let localPath = workout.localPath else {
                statusMessage = "The file does not contain a usable route."
                return
            }
            let summary = ImportedWorkoutSummary(
                source: .manualFile,
                distanceMeters: project.selectedCandidate.estimatedDistanceMeters,
                durationSeconds: workout.durationSeconds ?? project.selectedCandidate.expectedDurationSeconds,
                localPath: localPath
            )
            evaluate(summary, for: project, matcher: matcher)
        case .rejected(let failure):
            statusMessage = workoutFileMessage(failure)
        }
    }

    public func beginGuide(using guidance: any RouteGuiding) async {
        isWorking = true
        guidanceState = await guidance.beginGuideOnly()
        isWorking = false
        statusMessage = switch guidanceState {
        case .ready: "Allow location access, then start Guide Only again."
        case .permissionDenied: "Location access is unavailable. You can return and use another completion method."
        case .guiding: "Guide Only is active. No HealthKit workout is being created."
        case .offRoute: "You may be off the planned route."
        case .paused: "Guide Only is paused."
        case .completed: "Guide Only is complete."
        }
    }

    public func finishGuide(
        for project: RouteProject,
        guidance: any RouteGuiding,
        matcher: any PlannedRouteMatching
    ) async {
        let path = await guidance.temporaryLocalPath()
        await guidance.discardTemporaryTrace()
        guidanceState = .completed

        if let path {
            let summary = ImportedWorkoutSummary(
                source: .preferredWorkoutApp,
                distanceMeters: project.selectedCandidate.estimatedDistanceMeters,
                durationSeconds: max(project.selectedCandidate.expectedDurationSeconds, 1),
                localPath: path
            )
            evaluate(summary, for: project, matcher: matcher)
        } else {
            completionSummary = RunCompletionSummary(
                distanceMeters: project.selectedCandidate.estimatedDistanceMeters,
                durationSeconds: max(project.selectedCandidate.expectedDurationSeconds, 1),
                completionBand: nil,
                spatialCoverage: nil,
                shapeSimilarity: nil,
                isManual: true
            )
            statusMessage = "No temporary trace was retained. This completion will be marked manual and local only."
            phase = .review
        }
    }

    public func makeOutcome(for project: RouteProject) -> RunOutcome {
        let summary = completionSummary ?? RunCompletionSummary(
            distanceMeters: project.selectedCandidate.estimatedDistanceMeters,
            durationSeconds: max(project.selectedCandidate.expectedDurationSeconds, 1),
            completionBand: nil,
            spatialCoverage: nil,
            shapeSimilarity: nil,
            isManual: selectedChoice == .manualLocal
        )
        return RunOutcome(
            routeProjectID: project.id,
            distanceMeters: summary.distanceMeters,
            durationSeconds: max(summary.durationSeconds, 1),
            isManual: summary.isManual,
            completionBand: summary.completionBand
        )
    }

    public func discardSensitiveState(using guidance: any RouteGuiding) async {
        await guidance.discardTemporaryTrace()
        workoutCandidates = []
        importedWorkoutID = nil
    }

    private func evaluate(
        _ workout: ImportedWorkoutSummary,
        for project: RouteProject,
        matcher: any PlannedRouteMatching
    ) {
        do {
            guard let match = try matcher.match(
                actualPath: workout.localPath,
                against: [project.selectedCandidate]
            ), match.confidence.band != .notMatched else {
                statusMessage = "This route does not match the planned course closely enough. Choose another completion."
                return
            }
            importedWorkoutID = workout.id
            workoutCandidates = []
            completionSummary = RunCompletionSummary(
                distanceMeters: workout.distanceMeters,
                durationSeconds: workout.durationSeconds,
                completionBand: match.confidence.band,
                spatialCoverage: match.explanation.spatialCoverage,
                shapeSimilarity: match.explanation.shapeSimilarity,
                isManual: false
            )
            statusMessage = match.confidence.band == .matched
                ? "The completion matches the planned course."
                : "The completion partially matches the planned course."
            phase = .review
        } catch {
            statusMessage = "The route could not be compared safely. Choose another completion."
        }
    }

    private func healthAuthorizationMessage(_ readiness: HealthReadAuthorizationReadiness) -> String {
        switch readiness {
        case .unavailable: "Health data is unavailable on this device."
        case .deniedOrRevoked: "Health read access is denied or was revoked. You can use file import or a manual local result."
        case .needsExplicitRequest: "Health read access still needs your explicit permission."
        case .requestIssued: "Health read access was requested."
        }
    }

    private func workoutImportMessage(_ issue: WorkoutImportIssue) -> String {
        switch issue {
        case .missingRoute: "The selected workout has no route data."
        case .permissionDenied: "Health read access is denied or was revoked."
        case .multipleWorkouts: "Choose one matching workout."
        case .duplicate: "This workout was already imported."
        case .unsupportedFile: "This workout source is not supported."
        case .corruptFile: "The workout data is damaged."
        case .unavailable: "Workout import is currently unavailable."
        }
    }

    private func workoutFileMessage(_ failure: WorkoutFileImportFailure) -> String {
        switch failure {
        case .unsupported: "Choose a GPX, TCX, or FIT file."
        case .corrupt: "The selected workout file is damaged."
        case .parserUnavailable: "This FIT file needs a compatible decoder. GPX and TCX remain available."
        case .missingRoute: "The selected file does not contain a route."
        }
    }
}

/// Contextual, full-screen Run flow. It never starts a workout recording session. A completion
/// must be explicitly imported, reviewed, or saved manually as a local-only result.
public struct RunFlowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var model = RunViewModel()
    @State private var isFileImporterPresented = false

    private let project: RouteProject
    private let origin: RunOrigin
    private let onDismiss: () -> Void
    private let onCompleted: (RunOutcome) -> Void
    private let workoutImporter: any WorkoutImporting
    private let healthAuthorization: any HealthAuthorizationProviding
    private let workoutCommitter: (any WorkoutImportCommitting)?
    private let fileImporter: any WorkoutFileImporting
    private let matcher: any PlannedRouteMatching
    private let guidance: any RouteGuiding

    public init(
        project: RouteProject,
        origin: RunOrigin,
        onDismiss: @escaping () -> Void,
        onCompleted: @escaping (RunOutcome) -> Void
    ) {
        self.project = project
        self.origin = origin
        self.onDismiss = onDismiss
        self.onCompleted = onCompleted
        let healthImporter = HealthKitReadOnlyWorkoutImporter()
        self.workoutImporter = healthImporter
        self.healthAuthorization = healthImporter
#if canImport(HealthKit)
        self.workoutCommitter = healthImporter
#else
        self.workoutCommitter = nil
#endif
        self.fileImporter = LocalWorkoutFileImporter()
        self.matcher = try! DefaultPlannedRouteMatcher()
        self.guidance = CoreLocationGuideOnly(plannedRoute: project.selectedCandidate.localPath)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                    RunHeader(origin: origin, dismiss: dismissFlow)
                    switch model.phase {
                    case .chooseMethod:
                        RunMethodPicker(selected: model.selectedChoice, choose: { model.selectedChoice = $0 }, continueAction: model.continueFromMethod)
                    case .importPrimer:
                        RunImportPrimer(continueAction: importHealthWorkout, back: model.returnToMethod)
                    case .importing:
                        RunImportScreen(
                            choice: model.selectedChoice,
                            statusMessage: model.statusMessage,
                            isWorking: model.isWorking,
                            candidates: model.workoutCandidates,
                            chooseFile: { isFileImporterPresented = true },
                            chooseCandidate: chooseWorkoutCandidate,
                            retryHealthImport: importHealthWorkout,
                            back: model.returnToMethod
                        )
                    case .guideOnly:
                        RunGuideOnlyScreen(
                            state: model.guidanceState,
                            statusMessage: model.statusMessage,
                            start: startGuideOnly,
                            finish: finishGuideOnly,
                            back: discardGuideOnly
                        )
                    case .review:
                        RunReviewScreen(
                            project: project,
                            summary: model.completionSummary,
                            isManual: model.selectedChoice == .manualLocal || model.completionSummary?.isManual == true,
                            previewShare: { model.beginSharePreview(project: project) },
                            save: saveLocalResult
                        )
                    case .sharePreview:
                        RunSharePreview(preview: model.sharePreview, save: saveLocalResult, back: model.returnToReview)
                    }
                }
                .padding(SRTokens.spacing(.five))
                .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
            }
            .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea())
        }
        .accessibilityIdentifier("run.fullscreen")
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.xml, .data],
            allowsMultipleSelection: false,
            onCompletion: handleFileSelection
        )
        .onDisappear {
            Task { await model.discardSensitiveState(using: guidance) }
        }
    }

    private func saveLocalResult() {
        Task {
            if let importedWorkoutID = model.importedWorkoutID {
                await workoutCommitter?.markImported(importedWorkoutID)
            }
            let outcome = model.makeOutcome(for: project)
            await model.discardSensitiveState(using: guidance)
            onCompleted(outcome)
        }
    }

    private func dismissFlow() {
        Task {
            await model.discardSensitiveState(using: guidance)
            onDismiss()
        }
    }

    private func importHealthWorkout() {
        model.continueAfterPrimer()
        Task {
            await model.importHealthWorkout(
                for: project,
                authorization: healthAuthorization,
                importer: workoutImporter,
                matcher: matcher
            )
        }
    }

    private func chooseWorkoutCandidate(_ workout: ImportedWorkoutSummary) {
        model.chooseWorkoutCandidate(workout, for: project, matcher: matcher)
    }

    private func startGuideOnly() {
        Task { await model.beginGuide(using: guidance) }
    }

    private func finishGuideOnly() {
        Task { await model.finishGuide(for: project, guidance: guidance, matcher: matcher) }
    }

    private func discardGuideOnly() {
        Task {
            await model.discardSensitiveState(using: guidance)
            model.returnToMethod()
        }
    }

    private func handleFileSelection(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else {
            model.returnToMethod()
            return
        }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            model.importWorkoutFile(
                named: url.lastPathComponent,
                data: data,
                for: project,
                importer: fileImporter,
                matcher: matcher
            )
        } catch {
            model.returnToMethod()
        }
    }
}

private struct RunHeader: View {
    let origin: RunOrigin
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: SRTokens.spacing(.three)) {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
                Text("RUN")
                    .font(SRTokens.font(.badge))
                Text("Bring back a completion")
                    .font(SRTokens.font(.display))
                Text("Opened from \(origin.rawValue). The planned course remains on this device.")
                    .font(SRTokens.font(.caption))
            }
            Spacer()
            Button(action: dismiss) {
                SRIcon(.retry, accessibility: .iconControl(label: "Close Run"))
                    .frame(width: SRTokens.size(.hitMinimum), height: SRTokens.size(.hitMinimum))
            }
            .buttonStyle(SRPressScaleButtonStyle())
            .accessibilityIdentifier("run.dismiss")
        }
    }
}

private struct RunMethodPicker: View {
    let selected: RunTrackingChoice
    let choose: (RunTrackingChoice) -> Void
    let continueAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
            Text("Choose a tracking method")
                .font(SRTokens.font(.title2))
            ForEach(RunTrackingChoice.allCases, id: \.rawValue) { choice in
                SRCard(variant: choice == selected ? .selected : .standard, accessibilityLabel: label(for: choice), action: { choose(choice) }) {
                    HStack(spacing: SRTokens.spacing(.three)) {
                        SRIcon(icon(for: choice), accessibility: .decorative)
                        VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                            Text(label(for: choice)).font(SRTokens.font(.bodyEmphasis))
                            Text(detail(for: choice)).font(SRTokens.font(.caption))
                        }
                    }
                }
            }
            SRButton(title: "Continue", icon: .routeCreate, size: .large, action: continueAction)
        }
    }

    private func label(for choice: RunTrackingChoice) -> String {
        switch choice {
        case .healthImport: "Import a completed workout"
        case .fileImport: "Import GPX, FIT, or TCX"
        case .guideOnly: "Guide Only"
        case .manualLocal: "Save manual local result"
        }
    }

    private func detail(for choice: RunTrackingChoice) -> String {
        switch choice {
        case .healthImport: "Read only after the import primer; ShapeRoom does not record a session."
        case .fileImport: "Choose an export when you decide to import it."
        case .guideOnly: "Temporary local guidance, separate from health data."
        case .manualLocal: "No route proof; remains local and cannot be shared to a Room."
        }
    }

    private func icon(for choice: RunTrackingChoice) -> SRIconName {
        switch choice {
        case .healthImport: .import
        case .fileImport: .import
        case .guideOnly: .routeMap
        case .manualLocal: .privacyLocal
        }
    }
}

private struct RunImportPrimer: View {
    let continueAction: () -> Void
    let back: () -> Void

    var body: some View {
        SRCard(variant: .privacy, isTappable: false, accessibilityLabel: "Read-only workout import primer") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                SRIcon(.import, accessibility: .decorative)
                Text("Import first, read only")
                    .font(SRTokens.font(.title2))
                Text("If you continue, ShapeRoom will show the workout picker after you explicitly allow read-only import. It does not start, write, or modify a workout.")
                    .font(SRTokens.font(.body))
                SRButton(title: "Choose a completed workout", icon: .import, size: .large, action: continueAction)
                SRButton(title: "Back", icon: .retry, style: .tertiary, action: back)
            }
        }
    }
}

private struct RunImportScreen: View {
    let choice: RunTrackingChoice
    let statusMessage: String?
    let isWorking: Bool
    let candidates: [ImportedWorkoutSummary]
    let chooseFile: () -> Void
    let chooseCandidate: (ImportedWorkoutSummary) -> Void
    let retryHealthImport: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Import preview")
                .font(SRTokens.font(.title2))
            Text(statusMessage ?? "Select a single matching completion. Unsupported or duplicate imports remain separate errors.")
                .font(SRTokens.font(.body))
            if isWorking {
                ProgressView()
                    .accessibilityLabel("Importing workout")
            }
            ForEach(candidates, id: \.id) { candidate in
                SRCard(
                    variant: .standard,
                    accessibilityLabel: "Workout, \(Int(candidate.distanceMeters)) meters",
                    action: { chooseCandidate(candidate) }
                ) {
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                        Text("\(Int(candidate.distanceMeters)) m")
                            .font(SRTokens.font(.bodyEmphasis))
                        Text("\(candidate.durationSeconds / 60) min · route available")
                            .font(SRTokens.font(.caption))
                    }
                }
            }
            if choice == .fileImport {
                SRButton(title: "Choose workout file", icon: .import, size: .large, action: chooseFile)
            } else if !isWorking && candidates.isEmpty {
                SRButton(title: "Try workout import again", icon: .retry, style: .secondary, action: retryHealthImport)
            }
            SRButton(title: "Back", icon: .retry, style: .tertiary, action: back)
        }
    }
}

private struct RunGuideOnlyScreen: View {
    let state: RouteGuidanceState
    let statusMessage: String?
    let start: () -> Void
    let finish: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Guide Only")
                .font(SRTokens.font(.title2))
            SRPrivacyLabel(kind: .permissionPrimer, title: "Local guidance", message: "Location is requested only after this explicit choice. Temporary guidance is discarded when you finish or dismiss.", accessibilityHint: "No workout session is started")
            if let statusMessage {
                Text(statusMessage)
                    .font(SRTokens.font(.body))
            }
            if state == .guiding || state == .offRoute || state == .paused {
                SRButton(title: "Finish guidance", icon: .completion, size: .large, action: finish)
            } else {
                SRButton(title: "Start Guide Only", icon: .routeMap, size: .large, action: start)
            }
            SRButton(title: "Discard and return", icon: .retry, style: .tertiary, action: back)
        }
    }
}

private struct RunReviewScreen: View {
    let project: RouteProject
    let summary: RunCompletionSummary?
    let isManual: Bool
    let previewShare: () -> Void
    let save: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Review completion")
                .font(SRTokens.font(.title2))
            Text("\(Int(project.selectedCandidate.estimatedDistanceMeters)) m planned route")
                .font(SRTokens.font(.metricPrimary))
            if let summary, let completionBand = summary.completionBand {
                SRCard(variant: .standard, isTappable: false, accessibilityLabel: "Route match \(completionBand.rawValue)") {
                    VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                        Text(completionBand == .matched ? "Route matched" : "Partial route match")
                            .font(SRTokens.font(.bodyEmphasis))
                        if let coverage = summary.spatialCoverage, let similarity = summary.shapeSimilarity {
                            Text("Coverage \(Int(coverage * 100))% · Shape \(Int(similarity * 100))%")
                                .font(SRTokens.font(.caption))
                        }
                    }
                }
            }
            if isManual {
                SRPrivacyLabel(kind: .localOnly, title: "Manual result stays local", message: "Without route proof this result cannot be shared to a Room.", accessibilityHint: "Save creates a local result only")
            } else {
                SRPrivacyLabel(kind: .normalizedShare, title: "Share preview is optional", message: "Only normalized artwork can be considered for a private Room. Original recorded data is excluded.", accessibilityHint: "Preview before any share action")
                SRButton(title: "Preview sanitized share", icon: .share, style: .secondary, action: previewShare)
            }
            SRButton(title: "Save local result", icon: .success, size: .large, action: save)
        }
    }
}

private struct RunSharePreview: View {
    let preview: RunSharePreviewData?
    let save: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Sanitized share preview")
                .font(SRTokens.font(.title2))
            if let preview {
                Text("\(preview.normalizedPointCount) normalized artwork points · \(preview.completionBand.rawValue)")
                    .font(SRTokens.font(.caption))
            }
            SRPrivacyLabel(kind: .normalizedShare, title: "Included", message: "Normalized shape artwork and a coarse completion band.", accessibilityHint: "No original GPS or imported workout identifier is included")
            SRPrivacyLabel(kind: .localOnly, title: "Excluded", message: "Original recorded path, source app, exact workout time, health values, and local files.", accessibilityHint: "You choose whether to continue later from a private Room")
            SRButton(title: "Save local result", icon: .success, size: .large, action: save)
            SRButton(title: "Back", icon: .retry, style: .tertiary, action: back)
        }
    }
}

import Observation
import SwiftUI
import AppCore
import DesignSystem
import Domain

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

    public init(routeProjectID: RouteProjectID, distanceMeters: Double, durationSeconds: Int, isManual: Bool) {
        self.localResultID = UUID()
        self.routeProjectID = routeProjectID
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.isManual = isManual
    }
}

@MainActor
@Observable
public final class RunViewModel {
    public var selectedChoice: RunTrackingChoice = .healthImport
    public private(set) var phase: RunPhase = .chooseMethod
    public private(set) var statusMessage: String?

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
        statusMessage = "Choose a completed workout to import. ShapeRoom reads only the workout data you explicitly select."
    }

    public func importedCompletionReady() { phase = .review }
    public func completeGuideOnly() { phase = .review }
    public func beginSharePreview() { phase = .sharePreview }
    public func returnToReview() { phase = .review }
    public func returnToMethod() { phase = .chooseMethod }
}

/// Contextual, full-screen Run flow. It never starts a workout recording session. A completion
/// must be explicitly imported, reviewed, or saved manually as a local-only result.
public struct RunFlowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var model = RunViewModel()

    private let project: RouteProject
    private let origin: RunOrigin
    private let onDismiss: () -> Void
    private let onCompleted: (RunOutcome) -> Void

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
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                    RunHeader(origin: origin, dismiss: onDismiss)
                    switch model.phase {
                    case .chooseMethod:
                        RunMethodPicker(selected: model.selectedChoice, choose: { model.selectedChoice = $0 }, continueAction: model.continueFromMethod)
                    case .importPrimer:
                        RunImportPrimer(continueAction: model.continueAfterPrimer, back: model.returnToMethod)
                    case .importing:
                        RunImportScreen(statusMessage: model.statusMessage, imported: model.importedCompletionReady, back: model.returnToMethod)
                    case .guideOnly:
                        RunGuideOnlyScreen(finish: model.completeGuideOnly, back: model.returnToMethod)
                    case .review:
                        RunReviewScreen(project: project, isManual: model.selectedChoice == .manualLocal, previewShare: model.beginSharePreview, save: saveLocalResult)
                    case .sharePreview:
                        RunSharePreview(save: saveLocalResult, back: model.returnToReview)
                    }
                }
                .padding(SRTokens.spacing(.five))
                .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
            }
            .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea())
        }
        .accessibilityIdentifier("run.fullscreen")
    }

    private func saveLocalResult() {
        let outcome = RunOutcome(
            routeProjectID: project.id,
            distanceMeters: project.selectedCandidate.estimatedDistanceMeters,
            durationSeconds: max(project.selectedCandidate.expectedDurationSeconds, 1),
            isManual: model.selectedChoice == .manualLocal
        )
        onCompleted(outcome)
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
    let statusMessage: String?
    let imported: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Import preview")
                .font(SRTokens.font(.title2))
            Text(statusMessage ?? "Select a single matching completion. Unsupported or duplicate imports remain separate errors.")
                .font(SRTokens.font(.body))
            SRButton(title: "Use imported completion", icon: .completion, size: .large, action: imported)
            SRButton(title: "Back", icon: .retry, style: .tertiary, action: back)
        }
    }
}

private struct RunGuideOnlyScreen: View {
    let finish: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Guide Only")
                .font(SRTokens.font(.title2))
            SRPrivacyLabel(kind: .permissionPrimer, title: "Local guidance", message: "Location is requested only after this explicit choice. Temporary guidance is discarded when you finish or dismiss.", accessibilityHint: "No workout session is started")
            SRButton(title: "Finish guidance", icon: .completion, size: .large, action: finish)
            SRButton(title: "Discard and return", icon: .retry, style: .tertiary, action: back)
        }
    }
}

private struct RunReviewScreen: View {
    let project: RouteProject
    let isManual: Bool
    let previewShare: () -> Void
    let save: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Review completion")
                .font(SRTokens.font(.title2))
            Text("\(Int(project.selectedCandidate.estimatedDistanceMeters)) m planned route")
                .font(SRTokens.font(.metricPrimary))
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
    let save: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.four)) {
            Text("Sanitized share preview")
                .font(SRTokens.font(.title2))
            SRPrivacyLabel(kind: .normalizedShare, title: "Included", message: "Normalized shape artwork and a coarse completion band.", accessibilityHint: "No original GPS or imported workout identifier is included")
            SRPrivacyLabel(kind: .localOnly, title: "Excluded", message: "Original recorded path, source app, exact workout time, health values, and local files.", accessibilityHint: "You choose whether to continue later from a private Room")
            SRButton(title: "Save local result", icon: .success, size: .large, action: save)
            SRButton(title: "Back", icon: .retry, style: .tertiary, action: back)
        }
    }
}

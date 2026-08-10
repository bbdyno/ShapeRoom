import Foundation
import Observation
import SwiftUI
import AppCore
import CompletionMatchingKit
import DesignSystem
import Domain

public enum FeatureResultBoundary { public static let isBootstrap = false }

/// Timeline data is intentionally redacted: no planned geometry, trace, HealthKit value, exact
/// workout time, source application, CloudKit record name, or purchase value is retained here.
public struct LocalResultEntry: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let projectID: RouteProjectID
    public let distanceMeters: Double
    public let durationSeconds: Int
    public let isManual: Bool
    public let normalizedArtworkAvailable: Bool
    public let normalizedArtwork: NormalizedPath?
    public let completionBand: CompletionBand?

    public init(
        id: UUID = UUID(),
        projectID: RouteProjectID,
        distanceMeters: Double,
        durationSeconds: Int,
        isManual: Bool,
        normalizedArtwork: NormalizedPath? = nil,
        completionBand: CompletionBand? = nil
    ) {
        self.id = id
        self.projectID = projectID
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.isManual = isManual
        self.normalizedArtworkAvailable = !isManual && normalizedArtwork != nil
        self.normalizedArtwork = isManual ? nil : normalizedArtwork
        self.completionBand = isManual ? nil : completionBand
    }
}

public protocol LocalResultTimelineRepository: Sendable {
    func entries() async throws -> [LocalResultEntry]
    func append(_ entry: LocalResultEntry) async throws
    func reset() async throws
}

public actor FileLocalResultTimelineRepository: LocalResultTimelineRepository {
    private let fileURL: URL
    private let fileManager: FileManager

    public init(fileURL: URL, fileManager: FileManager = .default) {
        self.fileURL = fileURL
        self.fileManager = fileManager
    }

    public func entries() throws -> [LocalResultEntry] {
        guard fileManager.fileExists(atPath: fileURL.path) else { return [] }
        return (try? JSONDecoder().decode([LocalResultEntry].self, from: Data(contentsOf: fileURL))) ?? []
    }

    public func append(_ entry: LocalResultEntry) throws {
        let values = try entries()
        try fileManager.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(values + [entry]).write(to: fileURL, options: .atomic)
    }

    public func reset() throws {
        guard fileManager.fileExists(atPath: fileURL.path) else { return }
        try fileManager.removeItem(at: fileURL)
    }
}

@MainActor
@Observable
public final class ResultTimelineViewModel {
    public private(set) var entries: [LocalResultEntry] = []
    public private(set) var selected: LocalResultEntry?
    public private(set) var isLoading = false
    public private(set) var errorMessage: String?

    private let repository: any LocalResultTimelineRepository

    public init(repository: any LocalResultTimelineRepository) { self.repository = repository }

    public func load() async {
        isLoading = true
        defer { isLoading = false }
        do { entries = try await repository.entries(); errorMessage = nil }
        catch { errorMessage = "Local results could not be loaded." }
    }

    public func append(
        projectID: RouteProjectID,
        distanceMeters: Double,
        durationSeconds: Int,
        isManual: Bool,
        normalizedArtwork: NormalizedPath? = nil,
        completionBand: CompletionBand? = nil
    ) async -> LocalResultEntry? {
        let entry = LocalResultEntry(
            projectID: projectID,
            distanceMeters: distanceMeters,
            durationSeconds: durationSeconds,
            isManual: isManual,
            normalizedArtwork: normalizedArtwork,
            completionBand: completionBand
        )
        do {
            try await repository.append(entry)
            entries.append(entry)
            selected = entry
            return entry
        } catch {
            errorMessage = "Local result could not be saved."
            return nil
        }
    }

    public func select(_ entry: LocalResultEntry) { selected = entry }
    public func clearSelection() { selected = nil }
}

public struct ResultsHomeView: View {
    @Environment(\.colorScheme) private var colorScheme
    private let model: ResultTimelineViewModel

    public init(model: ResultTimelineViewModel) { self.model = model }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.five)) {
                ResultsHeader()
                if let selected = model.selected {
                    ResultDetailView(entry: selected, dismiss: model.clearSelection)
                } else if model.isLoading {
                    ProgressView("Loading local results")
                } else if model.entries.isEmpty {
                    ResultsEmptyState()
                } else {
                    ResultsTimeline(entries: model.entries, select: model.select)
                }
                if let errorMessage = model.errorMessage {
                    SRStateView(
                        model: try! SRStateViewModel(state: .error, title: "Results unavailable", message: errorMessage),
                        retryTitle: "Retry",
                        retryAction: { Task { await model.load() } }
                    )
                }
            }
            .padding(SRTokens.spacing(.five))
            .frame(maxWidth: SRTokens.size(.contentMax), alignment: .leading)
        }
        .background(SRTokens.color(.backgroundCanvas, scheme: colorScheme).ignoresSafeArea())
        .task { await model.load() }
        .accessibilityIdentifier("tab.results")
    }
}

private struct ResultsHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: SRTokens.spacing(.two)) {
            Text("RESULTS")
                .font(SRTokens.font(.badge))
            Text("Local result timeline")
                .font(SRTokens.font(.display))
            Text("Results remain on this iPhone unless you explicitly preview a sanitized private-room share.")
                .font(SRTokens.font(.body))
        }
        .accessibilityAddTraits(.isHeader)
    }
}

private struct ResultsEmptyState: View {
    var body: some View {
        SRStateView(
            model: try! SRStateViewModel(state: .empty, title: "No local results yet", message: "Complete an import, Guide Only review, or manual local result from a saved route."),
            retryTitle: nil,
            retryAction: nil
        )
    }
}

private struct ResultsTimeline: View {
    let entries: [LocalResultEntry]
    let select: (LocalResultEntry) -> Void

    var body: some View {
        LazyVStack(spacing: SRTokens.spacing(.three)) {
            ForEach(entries) { entry in
                SRCard(variant: .result, accessibilityLabel: "Local result", action: { select(entry) }) {
                    ResultSummaryRow(entry: entry)
                }
            }
        }
    }
}

private struct ResultSummaryRow: View {
    let entry: LocalResultEntry

    var body: some View {
        HStack(spacing: SRTokens.spacing(.three)) {
            SRIcon(entry.isManual ? .privacyLocal : .result, accessibility: .decorative)
            VStack(alignment: .leading, spacing: SRTokens.spacing(.one)) {
                Text("\(Int(entry.distanceMeters)) m")
                    .font(SRTokens.font(.bodyEmphasis))
                Text(entry.isManual ? "Manual · local only" : "Imported or guided · local")
                    .font(SRTokens.font(.caption))
            }
            Spacer()
            SRBadge(kind: entry.isManual ? .privacy : .status, title: entry.isManual ? "LOCAL" : "RESULT", accessibilityLabel: entry.isManual ? "Local only result" : "Local result")
        }
    }
}

private struct ResultDetailView: View {
    let entry: LocalResultEntry
    let dismiss: () -> Void

    var body: some View {
        SRCard(variant: .result, isTappable: false, accessibilityLabel: "Result detail") {
            VStack(alignment: .leading, spacing: SRTokens.spacing(.three)) {
                Text("Result detail")
                    .font(SRTokens.font(.title2))
                if let previewModel {
                    SRRoutePreview(model: previewModel)
                        .frame(height: 240)
                }
                Text("\(Int(entry.distanceMeters)) m · \(entry.durationSeconds / 60) min")
                    .font(SRTokens.font(.metricPrimary))
                if let completionBand = entry.completionBand {
                    HStack(spacing: SRTokens.spacing(.two)) {
                        SRBadge(
                            kind: completionBand == .matched ? .status : .privacy,
                            title: completionTitle(for: completionBand).uppercased(),
                            accessibilityLabel: completionTitle(for: completionBand)
                        )
                        Text(completionMessage(for: completionBand))
                            .font(SRTokens.font(.caption))
                    }
                }
                SRPrivacyLabel(
                    kind: entry.normalizedArtworkAvailable ? .normalizedShare : .localOnly,
                    title: entry.normalizedArtworkAvailable ? "Sanitized preview available" : privacyTitle,
                    message: entry.normalizedArtworkAvailable ? "Any later room share uses normalized artwork only." : privacyMessage,
                    accessibilityHint: "Original route data remains excluded"
                )
                SRButton(title: "Back to Results", icon: .retry, style: .tertiary, action: dismiss)
            }
        }
    }

    private var previewModel: SRRoutePreviewModel? {
        guard let stroke = entry.normalizedArtwork?.strokes.first else { return nil }
        let points = stroke.points.compactMap { try? SRNormalizedPreviewPoint(x: $0.x, y: $0.y) }
        return try? SRRoutePreviewModel(
            style: .visited,
            state: .content,
            points: points,
            accessibilitySummary: "Sanitized completed route artwork"
        )
    }

    private var privacyTitle: String {
        entry.isManual ? "Manual result stays local" : "Older local result"
    }

    private var privacyMessage: String {
        entry.isManual
            ? "Manual results do not create a room-share payload."
            : "This result was saved before normalized artwork was stored. Its route details remain local."
    }

    private func completionTitle(for band: CompletionBand) -> String {
        switch band {
        case .matched: "Matched"
        case .partial: "Partial"
        case .notMatched: "Not matched"
        }
    }

    private func completionMessage(for band: CompletionBand) -> String {
        switch band {
        case .matched: "The completed route closely followed the planned shape."
        case .partial: "Part of the planned shape was completed."
        case .notMatched: "The completion did not match enough of the planned shape."
        }
    }
}

import Foundation
import Domain

public enum PublishedCompletionBand: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case completed
    case completedRecently
}

public enum PublishedRevealState: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case concealed
    case eligible
    case revealed
}

public enum PublicationReviewReason: Error, Equatable, Sendable {
    case explicitApprovalRequired
    case policyReviewRequired
    case invalidMessage
    case invalidGeometry
}

public struct PublishedResultID: Codable, Equatable, Hashable, Sendable {
    public let opaqueValue: String

    public init() { opaqueValue = UUID().uuidString.lowercased() }

    public init(opaqueValue: String) throws {
        guard let identifier = UUID(uuidString: opaqueValue) else { throw PublicationReviewReason.policyReviewRequired }
        self.opaqueValue = identifier.uuidString.lowercased()
    }

    private enum CodingKeys: String, CodingKey { case opaqueValue }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(opaqueValue: values.decode(String.self, forKey: .opaqueValue))
    }
}

/// The only serializable result representation. It contains normalized artwork
/// and coarse completion/reveal values, never a review capability.
public struct PublishedShapeResult: Codable, Equatable, Hashable, Sendable {
    public let id: PublishedResultID
    public let roomID: RoomID
    public let normalizedArtwork: NormalizedPath
    public let completionBand: PublishedCompletionBand
    public let revealState: PublishedRevealState
    public let message: String?

    public init(
        id: PublishedResultID = PublishedResultID(),
        roomID: RoomID,
        normalizedArtwork: NormalizedPath,
        completionBand: PublishedCompletionBand,
        revealState: PublishedRevealState,
        message: String?
    ) throws {
        let line = message?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard line.map({ $0.count <= 140 && !$0.contains("\n") }) ?? true else { throw PublicationReviewReason.invalidMessage }
        self.id = id
        self.roomID = roomID
        self.normalizedArtwork = try PublishedResultPolicy.sanitize(normalizedArtwork)
        self.completionBand = completionBand
        self.revealState = revealState
        self.message = line?.isEmpty == true ? nil : line
    }

    private enum CodingKeys: String, CodingKey { case id, roomID, normalizedArtwork, completionBand, revealState, message }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: values.decode(PublishedResultID.self, forKey: .id),
            roomID: values.decode(RoomID.self, forKey: .roomID),
            normalizedArtwork: values.decode(NormalizedPath.self, forKey: .normalizedArtwork),
            completionBand: values.decode(PublishedCompletionBand.self, forKey: .completionBand),
            revealState: values.decode(PublishedRevealState.self, forKey: .revealState),
            message: values.decodeIfPresent(String.self, forKey: .message)
        )
    }
}

/// Non-Codable, non-publicly constructible proof of an in-memory explicit review.
/// Persisted result values cannot recreate this proof after relaunch.
public struct PublicationApprovalCapability: Sendable {
    private let nonce: UUID
    private let resultID: PublishedResultID

    fileprivate init(resultID: PublishedResultID) {
        self.nonce = UUID()
        self.resultID = resultID
    }

    public func authorizes(_ result: PublishedShapeResult) -> Bool {
        nonce.uuidString.isEmpty == false && result.id == resultID
    }
}

public struct ApprovedPublishedShapeResult: Sendable {
    public let result: PublishedShapeResult
    private let approval: PublicationApprovalCapability

    fileprivate init(result: PublishedShapeResult) {
        self.result = result
        self.approval = PublicationApprovalCapability(resultID: result.id)
    }

    public func isAuthorized() -> Bool { approval.authorizes(result) }
}

public struct PublishedResultPolicy: Sendable {
    public init() {}

    public func approve(
        roomID: RoomID,
        normalizedArtwork: NormalizedPath,
        completionBand: PublishedCompletionBand,
        revealState: PublishedRevealState,
        message: String?,
        userExplicitlyApproved: Bool
    ) throws -> ApprovedPublishedShapeResult {
        guard userExplicitlyApproved else { throw PublicationReviewReason.explicitApprovalRequired }
        let result = try PublishedShapeResult(
            roomID: roomID,
            normalizedArtwork: normalizedArtwork,
            completionBand: completionBand,
            revealState: revealState,
            message: message
        )
        return ApprovedPublishedShapeResult(result: result)
    }

    /// A persisted sanitized result can be presented for a new explicit review.
    /// This mints a fresh in-memory capability; decoding alone remains insufficient.
    public func approve(_ reviewed: PublishedShapeResult, userExplicitlyApproved: Bool) throws -> ApprovedPublishedShapeResult {
        guard userExplicitlyApproved else { throw PublicationReviewReason.explicitApprovalRequired }
        return ApprovedPublishedShapeResult(result: reviewed)
    }

    public func conservativeFallback() -> PublicationReviewReason { .policyReviewRequired }

    fileprivate static func sanitize(_ path: NormalizedPath) throws -> NormalizedPath {
        let selectedStrokes = Array(path.strokes.prefix(16))
        guard !selectedStrokes.isEmpty else { throw PublicationReviewReason.invalidGeometry }
        let pointBudget = 256
        let minimums = selectedStrokes.map { min(2, $0.points.count) }
        guard minimums.reduce(0, +) <= pointBudget else { throw PublicationReviewReason.invalidGeometry }
        var remaining = pointBudget - minimums.reduce(0, +)
        let extraCapacity = selectedStrokes.map { max(0, $0.points.count - 2) }
        let totalExtra = extraCapacity.reduce(0, +)
        let allocations = zip(minimums, extraCapacity).map { minimum, capacity -> Int in
            guard totalExtra > 0 else { return minimum }
            let share = (Double(remaining) * Double(capacity) / Double(totalExtra)).rounded(.down)
            return minimum + min(capacity, Int(share))
        }
        remaining = pointBudget - allocations.reduce(0, +)
        var finalAllocations = allocations
        for index in finalAllocations.indices where remaining > 0 {
            let maximum = selectedStrokes[index].points.count
            if finalAllocations[index] < maximum {
                finalAllocations[index] += 1
                remaining -= 1
            }
        }
        let strokes = try zip(selectedStrokes, finalAllocations).map { stroke, count in
            let sampled = sample(stroke.points, count: count)
            return try NormalizedStroke(id: stroke.id, points: sampled)
        }
        return try NormalizedPath(strokes: strokes)
    }

    private static func sample(_ points: [NormalizedPoint], count: Int) -> [NormalizedPoint] {
        guard count < points.count else { return points }
        guard count > 1 else { return [points[0], points[points.count - 1]] }
        return (0..<count).map { index in
            let sourceIndex = Int((Double(index) * Double(points.count - 1) / Double(count - 1)).rounded(.down))
            return points[sourceIndex]
        }
    }
}

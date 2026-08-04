import Foundation
import Domain

public enum PublishedCompletionBand: String, Codable, CaseIterable, Equatable, Hashable, Sendable { case completed, completedRecently }
public enum PublishedRevealState: String, Codable, CaseIterable, Equatable, Hashable, Sendable { case concealed, eligible, revealed }
public enum PublicationReviewReason: Error, Equatable, Sendable { case explicitApprovalRequired, policyReviewRequired, invalidMessage }

public struct PublishedResultID: Codable, Equatable, Hashable, Sendable {
    public let opaqueValue: String
    public init() { opaqueValue = UUID().uuidString.lowercased() }
    public init(opaqueValue: String) throws { guard UUID(uuidString: opaqueValue) != nil else { throw PublicationReviewReason.policyReviewRequired }; self.opaqueValue = opaqueValue.lowercased() }
}

/// Codable payload only: artwork is quantized normalized geometry, with no
/// provenance, health source, local path, exact completion time, or approval flag.
public struct PublishedShapeResult: Codable, Equatable, Hashable, Sendable {
    public let id: PublishedResultID; public let roomID: RoomID; public let normalizedArtwork: NormalizedPath
    public let completionBand: PublishedCompletionBand; public let revealState: PublishedRevealState; public let message: String?
    public init(id: PublishedResultID = PublishedResultID(), roomID: RoomID, normalizedArtwork: NormalizedPath, completionBand: PublishedCompletionBand, revealState: PublishedRevealState, message: String?) throws {
        let trimmed = message?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.map({ $0.count <= 140 }) ?? true else { throw PublicationReviewReason.invalidMessage }
        self.id = id; self.roomID = roomID; self.normalizedArtwork = normalizedArtwork; self.completionBand = completionBand; self.revealState = revealState; self.message = trimmed?.isEmpty == true ? nil : trimmed
    }
}

/// Non-Codable, policy-minted capability. No public initializer exists, so a
/// deserialized result cannot be passed to CloudData's upload API by itself.
public struct PublicationApprovalCapability: Sendable {
    fileprivate let nonce = UUID()
    fileprivate let resultID: PublishedResultID
    fileprivate init(resultID: PublishedResultID) { self.resultID = resultID }
    public func authorizes(_ result: PublishedShapeResult) -> Bool { result.id == resultID }
}
public struct ApprovedPublishedShapeResult: Sendable {
    public let result: PublishedShapeResult
    public let capability: PublicationApprovalCapability
    fileprivate init(result: PublishedShapeResult) { self.result = result; self.capability = PublicationApprovalCapability(resultID: result.id) }
}

public enum PublicationGeometryPolicy: Sendable { case conservativeShapeOnly, normalizedWorkoutArtwork }
public struct PublishedResultPolicy: Sendable {
    public let geometryPolicy: PublicationGeometryPolicy
    public init(geometryPolicy: PublicationGeometryPolicy = .conservativeShapeOnly) { self.geometryPolicy = geometryPolicy }
    public func approve(roomID: RoomID, localPath: LocalRoutePath, completionBand: PublishedCompletionBand, revealState: PublishedRevealState, message: String?, userExplicitlyApproved: Bool) throws -> ApprovedPublishedShapeResult {
        guard geometryPolicy == .normalizedWorkoutArtwork else { throw PublicationReviewReason.policyReviewRequired }
        guard userExplicitlyApproved else { throw PublicationReviewReason.explicitApprovalRequired }
        return try ApprovedPublishedShapeResult(result: PublishedShapeResult(roomID: roomID, normalizedArtwork: try sanitize(localPath), completionBand: completionBand, revealState: revealState, message: message))
    }
    /// For workflows whose input is already a normalized, non-geographic shape.
    public func approve(roomID: RoomID, normalizedArtwork: NormalizedPath, completionBand: PublishedCompletionBand, revealState: PublishedRevealState, message: String?, userExplicitlyApproved: Bool) throws -> ApprovedPublishedShapeResult {
        guard userExplicitlyApproved else { throw PublicationReviewReason.explicitApprovalRequired }
        return try ApprovedPublishedShapeResult(result: PublishedShapeResult(roomID: roomID, normalizedArtwork: try sanitize(normalizedArtwork), completionBand: completionBand, revealState: revealState, message: message))
    }
    public func conservativeFallback() -> PublicationReviewReason { .policyReviewRequired }
    private func sanitize(_ path: LocalRoutePath) throws -> NormalizedPath {
        let latitudes = path.points.map(\.latitude); let longitudes = path.points.map(\.longitude)
        let minLatitude = latitudes.min()!; let maxLatitude = latitudes.max()!; let minLongitude = longitudes.min()!; let maxLongitude = longitudes.max()!
        let latitudeRange = max(maxLatitude - minLatitude, Double.leastNonzeroMagnitude)
        let longitudeRange = max(maxLongitude - minLongitude, Double.leastNonzeroMagnitude)
        let points = try path.points.map { point in try NormalizedPoint(x: quantize((point.longitude - minLongitude) / longitudeRange), y: quantize((point.latitude - minLatitude) / latitudeRange)) }
        return try NormalizedPath(strokes: [try NormalizedStroke(points: points)])
    }
    private func sanitize(_ path: NormalizedPath) throws -> NormalizedPath {
        let strokes = try path.strokes.map { stroke in
            let points = try stroke.points.map { try NormalizedPoint(x: quantize($0.x), y: quantize($0.y)) }
            return try NormalizedStroke(id: stroke.id, points: points)
        }
        return try NormalizedPath(strokes: strokes)
    }
    private func quantize(_ value: Double) -> Double { (value * 1_024).rounded() / 1_024 }
}

import Foundation
import Domain
import RouteCore

public enum CompletionMatchingError: Error, Equatable, Sendable { case malformedPath, invalidTolerance }
public enum CompletionBand: String, Codable, Equatable, Sendable { case notMatched, partial, matched }

public struct MatchConfidence: Codable, Equatable, Sendable {
    public let value: Double
    public let band: CompletionBand
    public init(value: Double, band: CompletionBand) throws {
        guard value.isFinite, (0...1).contains(value) else { throw CompletionMatchingError.malformedPath }
        self.value = value; self.band = band
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(value: values.decode(Double.self, forKey: .value), band: values.decode(CompletionBand.self, forKey: .band))
    }

    private enum CodingKeys: String, CodingKey { case value, band }
}

/// Aggregate evidence for a locally evaluated result. No raw actual-path coordinate is retained.
public struct RouteMatchExplanation: Codable, Equatable, Sendable {
    public let spatialCoverage: Double
    public let startProximityMeters: Double
    public let endProximityMeters: Double
    public let offRouteSegmentCount: Int
    public let reverseTransitionCount: Int
    public let skippedPlannedPointCount: Int
    public let shapeSimilarity: Double

    public init(spatialCoverage: Double, startProximityMeters: Double, endProximityMeters: Double, offRouteSegmentCount: Int, reverseTransitionCount: Int, skippedPlannedPointCount: Int, shapeSimilarity: Double) throws {
        guard [spatialCoverage, shapeSimilarity].allSatisfy({ $0.isFinite && (0...1).contains($0) }),
              startProximityMeters.isFinite, startProximityMeters >= 0,
              endProximityMeters.isFinite, endProximityMeters >= 0,
              offRouteSegmentCount >= 0, reverseTransitionCount >= 0, skippedPlannedPointCount >= 0 else {
            throw CompletionMatchingError.malformedPath
        }
        self.spatialCoverage = spatialCoverage
        self.startProximityMeters = startProximityMeters
        self.endProximityMeters = endProximityMeters
        self.offRouteSegmentCount = offRouteSegmentCount
        self.reverseTransitionCount = reverseTransitionCount
        self.skippedPlannedPointCount = skippedPlannedPointCount
        self.shapeSimilarity = shapeSimilarity
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(spatialCoverage: values.decode(Double.self, forKey: .spatialCoverage), startProximityMeters: values.decode(Double.self, forKey: .startProximityMeters), endProximityMeters: values.decode(Double.self, forKey: .endProximityMeters), offRouteSegmentCount: values.decode(Int.self, forKey: .offRouteSegmentCount), reverseTransitionCount: values.decode(Int.self, forKey: .reverseTransitionCount), skippedPlannedPointCount: values.decode(Int.self, forKey: .skippedPlannedPointCount), shapeSimilarity: values.decode(Double.self, forKey: .shapeSimilarity))
    }

    private enum CodingKeys: String, CodingKey { case spatialCoverage, startProximityMeters, endProximityMeters, offRouteSegmentCount, reverseTransitionCount, skippedPlannedPointCount, shapeSimilarity }
}

public struct PlannedRouteMatch: Codable, Equatable, Sendable {
    public let candidateID: RouteID
    public let confidence: MatchConfidence
    public let explanation: RouteMatchExplanation

    public init(candidateID: RouteID, confidence: MatchConfidence, explanation: RouteMatchExplanation) {
        self.candidateID = candidateID
        self.confidence = confidence
        self.explanation = explanation
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(candidateID: try values.decode(RouteID.self, forKey: .candidateID), confidence: try values.decode(MatchConfidence.self, forKey: .confidence), explanation: try values.decode(RouteMatchExplanation.self, forKey: .explanation))
    }

    private enum CodingKeys: String, CodingKey { case candidateID, confidence, explanation }
}

public protocol PlannedRouteMatching: Sendable {
    func match(actualPath: LocalRoutePath, against candidates: [RouteCandidate]) throws -> PlannedRouteMatch?
}

/// Deterministic, local plan-versus-workout matching. Both actual and planned paths are input
/// only: the matcher returns aggregate evidence and never encodes, caches, logs, or uploads them.
public struct DefaultPlannedRouteMatcher: PlannedRouteMatching {
    public let onRouteToleranceMeters: Double
    public let endpointToleranceMeters: Double

    public init(onRouteToleranceMeters: Double = 35, endpointToleranceMeters: Double = 75) throws {
        guard onRouteToleranceMeters.isFinite, endpointToleranceMeters.isFinite,
              onRouteToleranceMeters > 0, endpointToleranceMeters > 0 else { throw CompletionMatchingError.invalidTolerance }
        self.onRouteToleranceMeters = onRouteToleranceMeters
        self.endpointToleranceMeters = endpointToleranceMeters
    }

    public func match(actualPath: LocalRoutePath, against candidates: [RouteCandidate]) throws -> PlannedRouteMatch? {
        guard actualPath.points.count >= 2, !candidates.isEmpty else { return nil }
        return try candidates.map { try evaluate(actualPath: actualPath, candidate: $0) }
            .max { $0.confidence.value < $1.confidence.value }
    }

    public func filterCandidates(_ candidates: [RouteCandidate], actualPath: LocalRoutePath) throws -> [RouteCandidate] {
        try candidates.filter { candidate in
            let result = try evaluate(actualPath: actualPath, candidate: candidate)
            return result.explanation.spatialCoverage >= 0.5 && result.explanation.startProximityMeters <= endpointToleranceMeters
        }
    }

    private func evaluate(actualPath: LocalRoutePath, candidate: RouteCandidate) throws -> PlannedRouteMatch {
        let planned = candidate.localPath.points
        guard planned.count >= 2, actualPath.points.allSatisfy(isValidCoordinate), planned.allSatisfy(isValidCoordinate) else { throw CompletionMatchingError.malformedPath }
        let nearest = actualPath.points.map { nearestPlannedIndexAndDistance(for: $0, planned: planned) }
        let coverage = uniqueCoverage(indices: nearest.filter { $0.distance <= onRouteToleranceMeters }.map(\.index), plannedPointCount: planned.count)
        let offRouteSegments = contiguousRunCount(nearest.map { $0.distance > onRouteToleranceMeters })
        let reverseTransitions = zip(nearest, nearest.dropFirst()).reduce(0) { $0 + ($1.1.index < $1.0.index ? 1 : 0) }
        let skipped = zip(nearest, nearest.dropFirst()).reduce(0) { $0 + max(0, $1.1.index - $1.0.index - 1) }
        let startDistance = haversineDistance(actualPath.points[0], planned[0])
        let endDistance = haversineDistance(actualPath.points[actualPath.points.count - 1], planned[planned.count - 1])
        let endpointScore = (proximityScore(startDistance) + proximityScore(endDistance)) / 2
        let reversePenalty = min(0.25, Double(reverseTransitions) / Double(max(1, actualPath.points.count - 1)) * 0.25)
        let skipPenalty = min(0.20, Double(skipped) / Double(max(1, planned.count - 1)) * 0.20)
        let similarity = max(0, min(1, 0.70 * coverage + 0.30 * endpointScore - reversePenalty - skipPenalty))
        let band: CompletionBand = similarity >= 0.80 ? .matched : (similarity >= 0.45 ? .partial : .notMatched)
        return PlannedRouteMatch(candidateID: candidate.id, confidence: try MatchConfidence(value: similarity, band: band), explanation: try RouteMatchExplanation(spatialCoverage: coverage, startProximityMeters: startDistance, endProximityMeters: endDistance, offRouteSegmentCount: offRouteSegments, reverseTransitionCount: reverseTransitions, skippedPlannedPointCount: skipped, shapeSimilarity: similarity))
    }

    private func nearestPlannedIndexAndDistance(for point: GeographicPoint, planned: [GeographicPoint]) -> (index: Int, distance: Double) {
        guard let nearest = planned.enumerated().map({ ($0.offset, haversineDistance(point, $0.element)) }).min(by: { $0.1 < $1.1 }) else {
            return (0, .infinity)
        }
        return nearest
    }

    private func uniqueCoverage(indices: [Int], plannedPointCount: Int) -> Double { Double(Set(indices).count) / Double(max(1, plannedPointCount)) }
    private func contiguousRunCount(_ values: [Bool]) -> Int { zip([false] + values, values + [false]).reduce(0) { $0 + (!$1.0 && $1.1 ? 1 : 0) } }
    private func proximityScore(_ distance: Double) -> Double { max(0, 1 - distance / endpointToleranceMeters) }
}

private let earthRadiusMeters = 6_371_000.0
private func haversineDistance(_ lhs: GeographicPoint, _ rhs: GeographicPoint) -> Double {
    let latitudeDelta = (rhs.latitude - lhs.latitude) * .pi / 180
    let longitudeDelta = (rhs.longitude - lhs.longitude) * .pi / 180
    let a = pow(sin(latitudeDelta / 2), 2) + cos(lhs.latitude * .pi / 180) * cos(rhs.latitude * .pi / 180) * pow(sin(longitudeDelta / 2), 2)
    return earthRadiusMeters * 2 * atan2(sqrt(a), sqrt(max(0, 1 - a)))
}

private func isValidCoordinate(_ point: GeographicPoint) -> Bool {
    point.latitude.isFinite && point.longitude.isFinite && (-90...90).contains(point.latitude) && (-180...180).contains(point.longitude)
}

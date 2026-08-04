import CoreLocation
import Foundation
import MapKit
import Domain
import ShapeIntelligence
import PrivacyKit

public enum RoutePlanningIssue: Error, Codable, Equatable, Sendable {
    case invalidContext, noCandidate, providerUnavailable, invalidCandidate, unsupportedCapability, locationUnavailable
}

/// The provenance of a planning anchor.  The value is intentionally transient: this module
/// never persists anchors or recorded locations.
public enum RouteLocationSource: String, Codable, Equatable, Sendable {
    case currentLocation, searchResult, mapCenter, droppedPin
}

public struct RouteLocationAnchor: Codable, Equatable, Sendable {
    public let source: RouteLocationSource
    public let coordinate: GeographicPoint
    public let label: String?

    public init(source: RouteLocationSource, coordinate: GeographicPoint, label: String? = nil) {
        self.source = source
        self.coordinate = coordinate
        self.label = label?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    }
}

public protocol RouteLocationAnchoring: Sendable {
    func resolveAnchor() async throws -> RouteLocationAnchor
}

public struct FixedRouteLocationAnchorProvider: RouteLocationAnchoring {
    public let anchor: RouteLocationAnchor
    public init(anchor: RouteLocationAnchor) { self.anchor = anchor }
    public func resolveAnchor() async throws -> RouteLocationAnchor { anchor }
}

/// App-facing Core Location adapter.  Permission presentation remains the app's responsibility;
/// this adapter only returns an already-authorized one-shot location.
@MainActor
public final class CurrentLocationAnchorProvider: NSObject, RouteLocationAnchoring, @preconcurrency CLLocationManagerDelegate, @unchecked Sendable {
    private let manager: CLLocationManager
    private var continuation: CheckedContinuation<RouteLocationAnchor, Error>?

    public init(manager: CLLocationManager = CLLocationManager()) {
        self.manager = manager
        super.init()
        manager.delegate = self
    }

    public func resolveAnchor() async throws -> RouteLocationAnchor {
        guard CLLocationManager.locationServicesEnabled() else { throw RoutePlanningIssue.locationUnavailable }
        guard manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse else {
            throw RoutePlanningIssue.locationUnavailable
        }
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            manager.requestLocation()
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last, location.horizontalAccuracy >= 0 else { return }
        finish(with: Result {
            try RouteLocationAnchor(
                source: .currentLocation,
                coordinate: GeographicPoint(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
            )
        })
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(with: .failure(RoutePlanningIssue.locationUnavailable))
    }

    private func finish(with result: Result<RouteLocationAnchor, Error>) {
        let current = continuation
        continuation = nil
        current?.resume(with: result)
    }
}

public struct RoutePlanningContext: Codable, Equatable, Sendable {
    public let anchor: GeographicPoint
    public let targetDistanceMeters: Double
    public let headingDegrees: Double

    public init(anchor: GeographicPoint, targetDistanceMeters: Double, headingDegrees: Double = 0) throws {
        guard targetDistanceMeters.isFinite, (100...50_000).contains(targetDistanceMeters),
              headingDegrees.isFinite, (0...360).contains(headingDegrees) else { throw RoutePlanningIssue.invalidContext }
        self.anchor = anchor
        self.targetDistanceMeters = targetDistanceMeters
        self.headingDegrees = headingDegrees
    }

    public init(anchor: RouteLocationAnchor, targetDistanceMeters: Double, headingDegrees: Double = 0) throws {
        try self.init(anchor: anchor.coordinate, targetDistanceMeters: targetDistanceMeters, headingDegrees: headingDegrees)
    }
}

public struct RouteScore: Codable, Equatable, Sendable {
    public let shapeFidelity: Double
    public let distanceFit: Double
    public let complexityPenalty: Double
    public let total: Double

    public init(shapeFidelity: Double, distanceFit: Double, complexityPenalty: Double, total: Double) throws {
        guard [shapeFidelity, distanceFit, complexityPenalty].allSatisfy({ $0.isFinite && (0...1).contains($0) }),
              total.isFinite, (0.01...100).contains(total) else { throw RoutePlanningIssue.invalidCandidate }
        self.shapeFidelity = shapeFidelity
        self.distanceFit = distanceFit
        self.complexityPenalty = complexityPenalty
        self.total = total
    }
}

public enum RouteFeasibility: Codable, Equatable, Sendable { case feasible(RouteScore), unavailable(RoutePlanningIssue) }
public enum RouteEntitlement: String, Codable, Sendable { case free, pro, precisionTrial }
public enum RouteCapabilityReason: String, Codable, Sendable { case none, requiresProOrTrial, candidateLimitExceeded }

public struct RouteCapabilityRequest: Codable, Equatable, Sendable {
    public let mode: RouteGenerationMode
    public let requestedCandidateLimit: Int
    public let entitlement: RouteEntitlement
    public init(mode: RouteGenerationMode, requestedCandidateLimit: Int, entitlement: RouteEntitlement) {
        self.mode = mode; self.requestedCandidateLimit = requestedCandidateLimit; self.entitlement = entitlement
    }
}

public struct RouteCapability: Codable, Equatable, Sendable {
    public let isAvailable: Bool
    public let maximumCandidateLimit: Int
    public let reason: RouteCapabilityReason?
    public init(isAvailable: Bool, maximumCandidateLimit: Int, reason: RouteCapabilityReason?) {
        self.isAvailable = isAvailable; self.maximumCandidateLimit = maximumCandidateLimit; self.reason = reason
    }
}

public protocol RouteCandidateScoring: Sendable { func score(candidate: RouteCandidate, request: RouteGenerationRequest, context: RoutePlanningContext) throws -> RouteScore }
public protocol RouteCandidateValidating: Sendable { func validate(candidate: RouteCandidate, request: RouteGenerationRequest, context: RoutePlanningContext) throws -> RouteFeasibility }
public protocol RouteCapabilityResolving: Sendable { func resolve(_ request: RouteCapabilityRequest) -> RouteCapability }
public protocol MapRoutePlanning: Sendable { func generate(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] }

public struct DefaultRouteCapabilityResolver: RouteCapabilityResolving {
    public init() {}
    public func resolve(_ request: RouteCapabilityRequest) -> RouteCapability {
        switch (request.entitlement, request.mode) {
        case (.free, .standard):
            return request.requestedCandidateLimit == 1
                ? RouteCapability(isAvailable: true, maximumCandidateLimit: 1, reason: nil)
                : RouteCapability(isAvailable: false, maximumCandidateLimit: 1, reason: .candidateLimitExceeded)
        case (.pro, _):
            return (3...5).contains(request.requestedCandidateLimit)
                ? RouteCapability(isAvailable: true, maximumCandidateLimit: 5, reason: nil)
                : RouteCapability(isAvailable: false, maximumCandidateLimit: 5, reason: .candidateLimitExceeded)
        case (.precisionTrial, .enhanced):
            return request.requestedCandidateLimit == 1
                ? RouteCapability(isAvailable: true, maximumCandidateLimit: 1, reason: nil)
                : RouteCapability(isAvailable: false, maximumCandidateLimit: 1, reason: .candidateLimitExceeded)
        default:
            return RouteCapability(isAvailable: false, maximumCandidateLimit: 0, reason: .requiresProOrTrial)
        }
    }
}

public struct DefaultRouteCandidateScorer: RouteCandidateScoring {
    public init() {}
    public func score(candidate: RouteCandidate, request: RouteGenerationRequest, context: RoutePlanningContext) throws -> RouteScore {
        let actualDistance = haversineLength(candidate.localPath.points)
        guard actualDistance.isFinite, actualDistance > 0 else { throw RoutePlanningIssue.invalidCandidate }
        let distanceFit = max(0, 1 - abs(actualDistance - context.targetDistanceMeters) / context.targetDistanceMeters)
        let fidelity = normalizedShapeFidelity(actual: candidate.localPath.points, requested: request.shapeSpec.normalizedPath)
        let pointCount = candidate.normalizedPath.strokes.reduce(0) { $0 + $1.points.count }
        let complexity = min(1, Double(max(0, pointCount - 2)) / 2046)
        let total = max(0.01, min(100, 100 * (0.70 * fidelity + 0.30 * distanceFit - 0.10 * complexity)))
        return try RouteScore(shapeFidelity: fidelity, distanceFit: distanceFit, complexityPenalty: complexity, total: total)
    }
}

public struct DefaultRouteCandidateValidator: RouteCandidateValidating {
    public init() {}
    public func validate(candidate: RouteCandidate, request: RouteGenerationRequest, context: RoutePlanningContext) throws -> RouteFeasibility {
        guard candidate.normalizedPath == request.shapeSpec.normalizedPath else { return .unavailable(.invalidCandidate) }
        let actualDistance = haversineLength(candidate.localPath.points)
        guard actualDistance.isFinite, actualDistance > 0,
              abs(actualDistance - context.targetDistanceMeters) / context.targetDistanceMeters <= 0.02 else {
            return .unavailable(.invalidCandidate)
        }
        let score = try DefaultRouteCandidateScorer().score(candidate: candidate, request: request, context: context)
        guard score.shapeFidelity >= 0.65 else { return .unavailable(.invalidCandidate) }
        return .feasible(score)
    }
}

/// Deterministic, geometry-only provider used by Demo Mode and automated tests. It is never a
/// road-safety assertion and is selected explicitly by the caller.
public struct SyntheticRouteProvider: RouteProviding {
    public let context: RoutePlanningContext
    public init(context: RoutePlanningContext) { self.context = context }

    public func generate(_ request: RouteGenerationRequest) async throws -> [RouteCandidate] {
        let source = request.shapeSpec.normalizedPath.strokes.flatMap(\.points)
        guard source.count >= 2 else { throw RoutePlanningIssue.noCandidate }
        let arc = normalizedArcLength(source)
        guard arc.isFinite, arc > 0, abs(cos(context.anchor.latitude * .pi / 180)) > 0.000_001 else { throw RoutePlanningIssue.noCandidate }
        return try (0..<request.candidateLimit).map { index in
            let angle = (context.headingDegrees + Double(index) * 7) * .pi / 180
            let scale = context.targetDistanceMeters / arc
            let points = try source.map { point -> GeographicPoint in
                let east = ((point.x - 0.5) * cos(angle) - (point.y - 0.5) * sin(angle)) * scale
                let north = ((point.x - 0.5) * sin(angle) + (point.y - 0.5) * cos(angle)) * scale
                return try GeographicPoint(
                    latitude: context.anchor.latitude + north / earthRadiusMeters * 180 / .pi,
                    longitude: context.anchor.longitude + east / (earthRadiusMeters * cos(context.anchor.latitude * .pi / 180)) * 180 / .pi
                )
            }
            let path = try LocalRoutePath(points: points)
            let provisional = try RouteCandidate(id: RouteID(rawValue: stableRouteUUID(request, context, index)), normalizedPath: request.shapeSpec.normalizedPath, localPath: path, estimatedDistanceMeters: haversineLength(points), score: 1)
            let score = try DefaultRouteCandidateScorer().score(candidate: provisional, request: request, context: context)
            return try RouteCandidate(id: provisional.id, normalizedPath: provisional.normalizedPath, localPath: path, estimatedDistanceMeters: provisional.estimatedDistanceMeters, score: score.total)
        }
    }
}

/// Converts the canonical (non-geographic) shape into bounded ordered waypoints. This is the
/// only coordinate projection used by MapKit planning; AI providers never participate in it.
public protocol WalkingRouteWaypointProjecting: Sendable {
    func waypoints(for request: RouteGenerationRequest, context: RoutePlanningContext, candidateIndex: Int) throws -> [GeographicPoint]
}

public struct DeterministicWalkingWaypointProjector: WalkingRouteWaypointProjecting {
    public init() {}

    public func waypoints(for request: RouteGenerationRequest, context: RoutePlanningContext, candidateIndex: Int) throws -> [GeographicPoint] {
        let source = request.shapeSpec.normalizedPath.strokes.flatMap(\.points)
        let arc = normalizedArcLength(source)
        guard source.count >= 2, arc > 0, abs(cos(context.anchor.latitude * .pi / 180)) > 0.000_001 else { throw RoutePlanningIssue.invalidContext }
        let angle = (context.headingDegrees + Double(candidateIndex) * 7) * .pi / 180
        let scale = context.targetDistanceMeters / arc
        let projected = try source.map { point -> GeographicPoint in
            let east = ((point.x - 0.5) * cos(angle) - (point.y - 0.5) * sin(angle)) * scale
            let north = ((point.x - 0.5) * sin(angle) + (point.y - 0.5) * cos(angle)) * scale
            return try GeographicPoint(
                latitude: context.anchor.latitude + north / earthRadiusMeters * 180 / .pi,
                longitude: context.anchor.longitude + east / (earthRadiusMeters * cos(context.anchor.latitude * .pi / 180)) * 180 / .pi
            )
        }
        var waypoints = subsample(projected, maximumCount: 12)
        if let first = waypoints.first, let last = waypoints.last, haversineDistance(first, last) > 3 {
            waypoints.append(first)
        }
        return waypoints
    }

    private func subsample(_ points: [GeographicPoint], maximumCount: Int) -> [GeographicPoint] {
        guard points.count > maximumCount else { return points }
        let stride = Double(points.count - 1) / Double(maximumCount - 1)
        return (0..<maximumCount).map { points[Int((Double($0) * stride).rounded())] }
    }
}

/// Production walking adapter. It obtains every leg from MapKit, concatenates those road
/// polylines in shape order, then rejects routes that do not meet distance and shape fidelity.
public struct MapKitRouteProvider: MapRoutePlanning {
    public let waypointProjector: any WalkingRouteWaypointProjecting
    public init(waypointProjector: any WalkingRouteWaypointProjecting = DeterministicWalkingWaypointProjector()) {
        self.waypointProjector = waypointProjector
    }

    public func generate(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] {
        var candidates: [RouteCandidate] = []
        for index in 0..<request.candidateLimit {
            try Task.checkCancellation()
            // The walking network changes the length of a geometric projection. Re-project from
            // MapKit's measured length, while retaining the original strict validation contract.
            var projectedDistance = context.targetDistanceMeters
            for _ in 0..<4 {
                let projectionContext = try RoutePlanningContext(anchor: context.anchor, targetDistanceMeters: projectedDistance, headingDegrees: context.headingDegrees)
                guard let points = try await roadPath(request: request, context: projectionContext, candidateIndex: index) else { break }
                let localPath = try LocalRoutePath(points: points)
                let distance = haversineLength(points)
                guard distance.isFinite, distance > 0 else { break }
                let identifier = RouteID(rawValue: stableRouteUUID(request, context, index))
                let provisional = try RouteCandidate(id: identifier, normalizedPath: request.shapeSpec.normalizedPath, localPath: localPath, estimatedDistanceMeters: distance, score: 1)
                let score = try DefaultRouteCandidateScorer().score(candidate: provisional, request: request, context: context)
                let candidate = try RouteCandidate(id: identifier, normalizedPath: request.shapeSpec.normalizedPath, localPath: localPath, estimatedDistanceMeters: distance, score: score.total)
                if case .feasible = try DefaultRouteCandidateValidator().validate(candidate: candidate, request: request, context: context) {
                    candidates.append(candidate)
                    break
                }
                let adjustedDistance = projectedDistance * context.targetDistanceMeters / distance
                guard adjustedDistance.isFinite, (100...50_000).contains(adjustedDistance) else { break }
                projectedDistance = adjustedDistance
            }
        }
        guard !candidates.isEmpty else { throw RoutePlanningIssue.noCandidate }
        return candidates
    }

    private func roadPath(request: RouteGenerationRequest, context: RoutePlanningContext, candidateIndex: Int) async throws -> [GeographicPoint]? {
        let waypoints = try waypointProjector.waypoints(for: request, context: context, candidateIndex: candidateIndex)
        guard waypoints.count >= 2 else { return nil }
        var points: [GeographicPoint] = []
        for pair in zip(waypoints, waypoints.dropFirst()) {
            let route = try await walkingRoute(from: pair.0, to: pair.1)
            let leg = coordinates(from: route.polyline)
            guard leg.count >= 2 else { return nil }
            if let previous = points.last, haversineDistance(previous, leg[0]) > 30 { return nil }
            if points.isEmpty { points.append(contentsOf: leg) }
            else { points.append(contentsOf: leg.dropFirst()) }
        }
        return points.count >= 2 ? points : nil
    }

    private func walkingRoute(from source: GeographicPoint, to destination: GeographicPoint) async throws -> MKRoute {
        let request = MKDirections.Request()
        request.transportType = .walking
        request.requestsAlternateRoutes = false
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: source.latitude, longitude: source.longitude)))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: destination.latitude, longitude: destination.longitude)))
        do {
            let response = try await MKDirections(request: request).calculate()
            guard let route = response.routes.first else { throw RoutePlanningIssue.noCandidate }
            return route
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw RoutePlanningIssue.providerUnavailable
        }
    }

    private func coordinates(from polyline: MKPolyline) -> [GeographicPoint] {
        let mapPoints = polyline.points()
        return (0..<polyline.pointCount).compactMap { index in
            let coordinate = mapPoints[index].coordinate
            return try? GeographicPoint(latitude: coordinate.latitude, longitude: coordinate.longitude)
        }
    }
}

public struct DemoRouteFixture: Sendable {
    public let shapeSpec: ShapeSpec
    public let request: RouteGenerationRequest
    public let planningContext: RoutePlanningContext
    public let candidate: RouteCandidate

    public static func heart() async throws -> DemoRouteFixture {
        let shape = try DefaultShapeTemplateProvider().makeShape(TemplateShapeRequest(template: .heart))
        let request = try RouteGenerationRequest(shapeSpec: shape, mode: .standard, candidateLimit: 1)
        let context = try RoutePlanningContext(anchor: GeographicPoint(latitude: 0, longitude: 0), targetDistanceMeters: 1_000)
        let candidate = try await SyntheticRouteProvider(context: context).generate(request)[0]
        return DemoRouteFixture(shapeSpec: shape, request: request, planningContext: context, candidate: candidate)
    }
}

private let earthRadiusMeters = 6_371_000.0

private func normalizedArcLength(_ points: [NormalizedPoint]) -> Double {
    var result = 0.0
    for index in points.indices.dropFirst() {
        let previous = points[index - 1]
        let current = points[index]
        result += hypot(current.x - previous.x, current.y - previous.y)
    }
    return result
}

private func haversineLength(_ points: [GeographicPoint]) -> Double {
    zip(points, points.dropFirst()).reduce(0) { partial, pair in
        let latitudeDelta = (pair.1.latitude - pair.0.latitude) * .pi / 180
        let longitudeDelta = (pair.1.longitude - pair.0.longitude) * .pi / 180
        let a = pow(sin(latitudeDelta / 2), 2)
            + cos(pair.0.latitude * .pi / 180) * cos(pair.1.latitude * .pi / 180) * pow(sin(longitudeDelta / 2), 2)
        return partial + earthRadiusMeters * 2 * atan2(sqrt(a), sqrt(max(0, 1 - a)))
    }
}

private func normalizedShapeFidelity(actual: [GeographicPoint], requested: NormalizedPath) -> Double {
    let requestedPoints = requested.strokes.flatMap(\.points)
    guard actual.count >= 2, requestedPoints.count >= 2 else { return 0 }
    let normalizedActual = normalize(actual.map { ($0.longitude, $0.latitude) })
    let normalizedRequested = normalize(requestedPoints.map { ($0.x, $0.y) })
    let count = 32
    let actualSamples = resample(normalizedActual, count: count)
    let requestedSamples = resample(normalizedRequested, count: count)
    let averageDistance = zip(actualSamples, requestedSamples).reduce(0.0) { partial, pair in
        partial + hypot(pair.0.0 - pair.1.0, pair.0.1 - pair.1.1)
    } / Double(count)
    return max(0, min(1, 1 - averageDistance / sqrt(2)))
}

private func normalize(_ points: [(Double, Double)]) -> [(Double, Double)] {
    let minX = points.map(\.0).min() ?? 0, maxX = points.map(\.0).max() ?? 0
    let minY = points.map(\.1).min() ?? 0, maxY = points.map(\.1).max() ?? 0
    let extent = max(maxX - minX, maxY - minY)
    guard extent > 0 else { return Array(repeating: (0.5, 0.5), count: points.count) }
    return points.map { (($0.0 - minX) / extent, ($0.1 - minY) / extent) }
}

private func resample(_ points: [(Double, Double)], count: Int) -> [(Double, Double)] {
    guard points.count > 1, count > 1 else { return points }
    return (0..<count).map { sample in
        let position = Double(sample) * Double(points.count - 1) / Double(count - 1)
        let lower = Int(position.rounded(.down)), upper = min(points.count - 1, lower + 1)
        let fraction = position - Double(lower)
        return (points[lower].0 + (points[upper].0 - points[lower].0) * fraction, points[lower].1 + (points[upper].1 - points[lower].1) * fraction)
    }
}

private func haversineDistance(_ lhs: GeographicPoint, _ rhs: GeographicPoint) -> Double {
    let latitudeDelta = (rhs.latitude - lhs.latitude) * .pi / 180
    let longitudeDelta = (rhs.longitude - lhs.longitude) * .pi / 180
    let a = pow(sin(latitudeDelta / 2), 2) + cos(lhs.latitude * .pi / 180) * cos(rhs.latitude * .pi / 180) * pow(sin(longitudeDelta / 2), 2)
    return earthRadiusMeters * 2 * atan2(sqrt(a), sqrt(max(0, 1 - a)))
}

private func isValidCoordinate(_ point: GeographicPoint) -> Bool {
    point.latitude.isFinite && point.longitude.isFinite && (-90...90).contains(point.latitude) && (-180...180).contains(point.longitude)
}

private func stableRouteUUID(_ request: RouteGenerationRequest, _ context: RoutePlanningContext, _ index: Int) -> UUID {
    var hash: UInt64 = 1_469_598_103_934_665_603
    for byte in "\(request.shapeSpec.id.rawValue.uuidString)|\(context.anchor.latitude)|\(context.anchor.longitude)|\(context.targetDistanceMeters)|\(context.headingDegrees)|\(index)".utf8 {
        hash ^= UInt64(byte); hash &*= 1_099_511_628_211
    }
    let secondary = hash ^ 0x9e37_79b9_7f4a_7c15
    func byte(_ value: UInt64) -> UInt8 { UInt8(truncatingIfNeeded: value) }
    return UUID(uuid: (byte(hash >> 56), byte(hash >> 48), byte(hash >> 40), byte(hash >> 32), byte(hash >> 24), byte(hash >> 16), 0x50, byte(hash), 0x80, byte(secondary >> 48), byte(secondary >> 40), byte(secondary >> 32), byte(secondary >> 24), byte(secondary >> 16), byte(secondary >> 8), byte(secondary)))
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

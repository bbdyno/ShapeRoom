import CoreLocation
import Foundation
import MapKit
import Domain
import ShapeIntelligence
import PrivacyKit

public enum RoutePlanningIssue: Error, Codable, Equatable, Sendable {
    case invalidContext, noCandidate, providerUnavailable, invalidCandidate, unsupportedCapability, locationUnavailable, requestInProgress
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

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let source = try values.decode(RouteLocationSource.self, forKey: .source)
        let coordinate = try values.decode(GeographicPoint.self, forKey: .coordinate)
        let label = try values.decodeIfPresent(String.self, forKey: .label)
        self.init(source: source, coordinate: coordinate, label: label)
    }

    private enum CodingKeys: String, CodingKey { case source, coordinate, label }
}

public protocol RouteLocationAnchoring: Sendable {
    func resolveAnchor() async throws -> RouteLocationAnchor
}

public struct FixedRouteLocationAnchorProvider: RouteLocationAnchoring {
    public let anchor: RouteLocationAnchor
    public init(anchor: RouteLocationAnchor) { self.anchor = anchor }
    public func resolveAnchor() async throws -> RouteLocationAnchor { anchor }
}

public enum RouteLocationAuthorizationStatus: Equatable, Sendable {
    case notDetermined
    case restricted
    case denied
    case authorized
}

/// Small injectable boundary around CLLocationManager. It owns one callback at a time and lets
/// tests model authorization, overlap, cancellation, and failure without showing a prompt.
@MainActor
public protocol RouteLocationManagerBridging: AnyObject {
    var authorizationStatus: RouteLocationAuthorizationStatus { get }
    func requestWhenInUseAuthorization(
        _ completion: @escaping (Result<RouteLocationAuthorizationStatus, RoutePlanningIssue>) -> Void
    )
    func requestCurrentLocation(_ completion: @escaping (Result<GeographicPoint, RoutePlanningIssue>) -> Void)
    func cancelCurrentLocationRequest()
}

@MainActor
public final class CoreLocationManagerBridge: NSObject, RouteLocationManagerBridging, @preconcurrency CLLocationManagerDelegate {
    private let manager: CLLocationManager
    private var authorizationCompletion: ((Result<RouteLocationAuthorizationStatus, RoutePlanningIssue>) -> Void)?
    private var locationCompletion: ((Result<GeographicPoint, RoutePlanningIssue>) -> Void)?

    public init(manager: CLLocationManager = CLLocationManager()) {
        self.manager = manager
        super.init()
        self.manager.delegate = self
    }

    public var authorizationStatus: RouteLocationAuthorizationStatus {
        switch manager.authorizationStatus {
        case .notDetermined: .notDetermined
        case .restricted: .restricted
        case .denied: .denied
        case .authorizedAlways, .authorizedWhenInUse: .authorized
        @unknown default: .denied
        }
    }

    public func requestWhenInUseAuthorization(
        _ completion: @escaping (Result<RouteLocationAuthorizationStatus, RoutePlanningIssue>) -> Void
    ) {
        guard authorizationCompletion == nil, locationCompletion == nil else {
            completion(.failure(.requestInProgress))
            return
        }
        guard authorizationStatus == .notDetermined else {
            completion(.success(authorizationStatus))
            return
        }
        authorizationCompletion = completion
        manager.requestWhenInUseAuthorization()
    }

    public func requestCurrentLocation(_ completion: @escaping (Result<GeographicPoint, RoutePlanningIssue>) -> Void) {
        guard authorizationCompletion == nil, locationCompletion == nil else {
            completion(.failure(.requestInProgress))
            return
        }
        guard authorizationStatus == .authorized else {
            completion(.failure(.locationUnavailable))
            return
        }
        locationCompletion = completion
        manager.requestLocation()
    }

    public func cancelCurrentLocationRequest() {
        manager.stopUpdatingLocation()
        finishAuthorization(.failure(.locationUnavailable))
        finishLocation(.failure(.locationUnavailable))
    }

    public func locationManagerDidChangeAuthorization(_: CLLocationManager) {
        let status = authorizationStatus
        guard status != .notDetermined else { return }
        finishAuthorization(.success(status))
    }

    public func locationManager(_: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last, location.horizontalAccuracy >= 0 else { return }
        do { finishLocation(.success(try GeographicPoint(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude))) }
        catch { finishLocation(.failure(.locationUnavailable)) }
    }

    public func locationManager(_: CLLocationManager, didFailWithError _: Error) {
        finishLocation(.failure(.locationUnavailable))
    }

    private func finishAuthorization(_ result: Result<RouteLocationAuthorizationStatus, RoutePlanningIssue>) {
        let pending = authorizationCompletion
        authorizationCompletion = nil
        pending?(result)
    }

    private func finishLocation(_ result: Result<GeographicPoint, RoutePlanningIssue>) {
        let pending = locationCompletion
        locationCompletion = nil
        pending?(result)
    }
}

/// App-facing Core Location adapter. The caller presents its explanatory primer first; this
/// adapter then requests When In Use authorization when needed and resumes with one location.
/// Cancellation and overlap have one terminal result and clear stored callbacks before resuming.
@MainActor
public final class CurrentLocationAnchorProvider: RouteLocationAnchoring, @unchecked Sendable {
    private let bridge: any RouteLocationManagerBridging
    private var continuation: CheckedContinuation<RouteLocationAnchor, Error>?

    public convenience init(manager: CLLocationManager = CLLocationManager()) {
        self.init(bridge: CoreLocationManagerBridge(manager: manager))
    }

    public init(bridge: any RouteLocationManagerBridging) { self.bridge = bridge }

    public func resolveAnchor() async throws -> RouteLocationAnchor {
        guard continuation == nil else { throw RoutePlanningIssue.requestInProgress }
        return try await withTaskCancellationHandler(operation: {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                guard self.continuation == nil else {
                    continuation.resume(throwing: RoutePlanningIssue.requestInProgress)
                    return
                }
                self.continuation = continuation
                self.beginAuthorizationOrLocationRequest()
            }
        }, onCancel: { [weak self] in
            Task { @MainActor in self?.cancelPendingRequest() }
        })
    }

    private func beginAuthorizationOrLocationRequest() {
        switch bridge.authorizationStatus {
        case .notDetermined:
            bridge.requestWhenInUseAuthorization { [weak self] result in
                self?.finishAuthorization(result)
            }
        case .authorized:
            requestCurrentLocation()
        case .restricted, .denied:
            finish(.failure(.locationUnavailable))
        }
    }

    private func finishAuthorization(
        _ result: Result<RouteLocationAuthorizationStatus, RoutePlanningIssue>
    ) {
        switch result {
        case .success(.authorized):
            requestCurrentLocation()
        case .success(.notDetermined), .success(.restricted), .success(.denied):
            finish(.failure(.locationUnavailable))
        case .failure(let issue):
            finish(.failure(issue))
        }
    }

    private func requestCurrentLocation() {
        guard continuation != nil else { return }
        bridge.requestCurrentLocation { [weak self] result in self?.finish(result) }
    }

    private func cancelPendingRequest() {
        let pending = continuation
        continuation = nil
        bridge.cancelCurrentLocationRequest()
        pending?.resume(throwing: CancellationError())
    }

    private func finish(_ result: Result<GeographicPoint, RoutePlanningIssue>) {
        let pending = continuation
        continuation = nil
        switch result {
        case .success(let coordinate): pending?.resume(returning: RouteLocationAnchor(source: .currentLocation, coordinate: coordinate))
        case .failure(let issue): pending?.resume(throwing: issue)
        }
    }
}

public struct RouteDistancePreference: Codable, Equatable, Sendable {
    public let minimumDistanceMeters: Double
    public let preferredDistanceMeters: Double
    public let maximumDistanceMeters: Double

    public init(
        minimumDistanceMeters: Double,
        maximumDistanceMeters: Double,
        preferredDistanceMeters: Double? = nil
    ) throws {
        let preferredDistanceMeters = preferredDistanceMeters
            ?? (minimumDistanceMeters + maximumDistanceMeters) / 2
        guard [minimumDistanceMeters, preferredDistanceMeters, maximumDistanceMeters].allSatisfy(\.isFinite),
              (100...50_000).contains(minimumDistanceMeters),
              (100...50_000).contains(maximumDistanceMeters),
              minimumDistanceMeters <= preferredDistanceMeters,
              preferredDistanceMeters <= maximumDistanceMeters else {
            throw RoutePlanningIssue.invalidContext
        }
        self.minimumDistanceMeters = minimumDistanceMeters
        self.preferredDistanceMeters = preferredDistanceMeters
        self.maximumDistanceMeters = maximumDistanceMeters
    }

    public init(targetDistanceMeters: Double, toleranceFraction: Double = 0.35) throws {
        guard targetDistanceMeters.isFinite,
              toleranceFraction.isFinite,
              (0...0.75).contains(toleranceFraction) else {
            throw RoutePlanningIssue.invalidContext
        }
        try self.init(
            minimumDistanceMeters: max(100, targetDistanceMeters * (1 - toleranceFraction)),
            maximumDistanceMeters: min(50_000, targetDistanceMeters * (1 + toleranceFraction)),
            preferredDistanceMeters: targetDistanceMeters
        )
    }

    public func contains(_ distanceMeters: Double) -> Bool {
        distanceMeters.isFinite && (minimumDistanceMeters...maximumDistanceMeters).contains(distanceMeters)
    }

    public func fit(for distanceMeters: Double) -> Double {
        guard distanceMeters.isFinite, distanceMeters > 0 else { return 0 }
        if contains(distanceMeters) { return 1 }
        let boundary = distanceMeters < minimumDistanceMeters ? minimumDistanceMeters : maximumDistanceMeters
        return max(0, 1 - abs(distanceMeters - boundary) / preferredDistanceMeters)
    }

    fileprivate var searchTargets: [Double] {
        let lowerQuarter = minimumDistanceMeters + (maximumDistanceMeters - minimumDistanceMeters) * 0.25
        let upperQuarter = minimumDistanceMeters + (maximumDistanceMeters - minimumDistanceMeters) * 0.75
        return [
            preferredDistanceMeters,
            lowerQuarter,
            upperQuarter,
            minimumDistanceMeters,
            maximumDistanceMeters,
        ].reduce(into: []) { result, value in
            if !result.contains(where: { abs($0 - value) < 1 }) { result.append(value) }
        }
    }
}

public struct RoutePlanningContext: Codable, Equatable, Sendable {
    public let anchor: GeographicPoint
    public let distancePreference: RouteDistancePreference
    public let headingDegrees: Double
    public var targetDistanceMeters: Double { distancePreference.preferredDistanceMeters }
    public var minimumDistanceMeters: Double { distancePreference.minimumDistanceMeters }
    public var maximumDistanceMeters: Double { distancePreference.maximumDistanceMeters }

    public init(anchor: GeographicPoint, targetDistanceMeters: Double, headingDegrees: Double = 0) throws {
        try self.init(
            anchor: anchor,
            distancePreference: RouteDistancePreference(targetDistanceMeters: targetDistanceMeters),
            headingDegrees: headingDegrees
        )
    }

    public init(
        anchor: GeographicPoint,
        distancePreference: RouteDistancePreference,
        headingDegrees: Double = 0
    ) throws {
        guard headingDegrees.isFinite, (0...360).contains(headingDegrees) else { throw RoutePlanningIssue.invalidContext }
        self.anchor = anchor
        self.distancePreference = distancePreference
        self.headingDegrees = headingDegrees
    }

    public init(anchor: RouteLocationAnchor, targetDistanceMeters: Double, headingDegrees: Double = 0) throws {
        try self.init(anchor: anchor.coordinate, targetDistanceMeters: targetDistanceMeters, headingDegrees: headingDegrees)
    }

    public init(
        anchor: RouteLocationAnchor,
        distancePreference: RouteDistancePreference,
        headingDegrees: Double = 0
    ) throws {
        try self.init(anchor: anchor.coordinate, distancePreference: distancePreference, headingDegrees: headingDegrees)
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let target = try values.decode(Double.self, forKey: .targetDistanceMeters)
        let preference: RouteDistancePreference
        if let minimum = try values.decodeIfPresent(Double.self, forKey: .minimumDistanceMeters),
           let maximum = try values.decodeIfPresent(Double.self, forKey: .maximumDistanceMeters) {
            preference = try RouteDistancePreference(
                minimumDistanceMeters: minimum,
                maximumDistanceMeters: maximum,
                preferredDistanceMeters: target
            )
        } else {
            preference = try RouteDistancePreference(targetDistanceMeters: target)
        }
        try self.init(
            anchor: values.decode(GeographicPoint.self, forKey: .anchor),
            distancePreference: preference,
            headingDegrees: values.decodeIfPresent(Double.self, forKey: .headingDegrees) ?? 0
        )
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(anchor, forKey: .anchor)
        try values.encode(targetDistanceMeters, forKey: .targetDistanceMeters)
        try values.encode(minimumDistanceMeters, forKey: .minimumDistanceMeters)
        try values.encode(maximumDistanceMeters, forKey: .maximumDistanceMeters)
        try values.encode(headingDegrees, forKey: .headingDegrees)
    }

    private enum CodingKeys: String, CodingKey {
        case anchor, targetDistanceMeters, minimumDistanceMeters, maximumDistanceMeters, headingDegrees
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

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(shapeFidelity: values.decode(Double.self, forKey: .shapeFidelity), distanceFit: values.decode(Double.self, forKey: .distanceFit), complexityPenalty: values.decode(Double.self, forKey: .complexityPenalty), total: values.decode(Double.self, forKey: .total))
    }

    private enum CodingKeys: String, CodingKey { case shapeFidelity, distanceFit, complexityPenalty, total }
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

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let limit = try values.decode(Int.self, forKey: .requestedCandidateLimit)
        guard (1...5).contains(limit) else { throw RoutePlanningIssue.invalidContext }
        self.init(mode: try values.decode(RouteGenerationMode.self, forKey: .mode), requestedCandidateLimit: limit, entitlement: try values.decode(RouteEntitlement.self, forKey: .entitlement))
    }

    private enum CodingKeys: String, CodingKey { case mode, requestedCandidateLimit, entitlement }
}

public struct RouteCapability: Codable, Equatable, Sendable {
    public let isAvailable: Bool
    public let maximumCandidateLimit: Int
    public let reason: RouteCapabilityReason?
    public init(isAvailable: Bool, maximumCandidateLimit: Int, reason: RouteCapabilityReason?) {
        self.isAvailable = isAvailable; self.maximumCandidateLimit = maximumCandidateLimit; self.reason = reason
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let maximum = try values.decode(Int.self, forKey: .maximumCandidateLimit)
        guard (0...5).contains(maximum) else { throw RoutePlanningIssue.invalidContext }
        self.init(isAvailable: try values.decode(Bool.self, forKey: .isAvailable), maximumCandidateLimit: maximum, reason: try values.decodeIfPresent(RouteCapabilityReason.self, forKey: .reason))
    }

    private enum CodingKeys: String, CodingKey { case isAvailable, maximumCandidateLimit, reason }
}

public protocol RouteCandidateScoring: Sendable { func score(candidate: RouteCandidate, request: RouteGenerationRequest, context: RoutePlanningContext) throws -> RouteScore }
public protocol RouteCandidateValidating: Sendable { func validate(candidate: RouteCandidate, request: RouteGenerationRequest, context: RoutePlanningContext) throws -> RouteFeasibility }
public protocol RouteCapabilityResolving: Sendable { func resolve(_ request: RouteCapabilityRequest) -> RouteCapability }
public protocol MapRoutePlanning: Sendable { func generate(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] }
public protocol RouteSearchEngine: Sendable { func search(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] }
public protocol CanvasFinding: Sendable { func findCanvas(near anchor: RouteLocationAnchor, targetDistanceMeters: Double, headingDegrees: Double) throws -> RoutePlanningContext }

public struct DefaultCanvasFinder: CanvasFinding {
    public init() {}
    public func findCanvas(near anchor: RouteLocationAnchor, targetDistanceMeters: Double, headingDegrees: Double = 0) throws -> RoutePlanningContext {
        try RoutePlanningContext(anchor: anchor, targetDistanceMeters: targetDistanceMeters, headingDegrees: headingDegrees)
    }
}

public struct ProviderRouteSearchEngine: RouteSearchEngine {
    public let provider: any MapRoutePlanning
    public let validator: any RouteCandidateValidating
    public init(provider: any MapRoutePlanning, validator: any RouteCandidateValidating = DefaultRouteCandidateValidator()) {
        self.provider = provider
        self.validator = validator
    }
    public func search(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] {
        let candidates = try await provider.generate(request, context: context)
        let accepted = try candidates.compactMap { candidate -> RouteCandidate? in
            if case .feasible = try validator.validate(candidate: candidate, request: request, context: context) { return candidate }
            return nil
        }.sorted { lhs, rhs in
            lhs.score == rhs.score ? lhs.id.rawValue.uuidString < rhs.id.rawValue.uuidString : lhs.score > rhs.score
        }
        guard !accepted.isEmpty else { throw RoutePlanningIssue.noCandidate }
        return accepted
    }
}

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
        let distanceFit = context.distancePreference.fit(for: actualDistance)
        let fidelity = normalizedShapeFidelity(actual: candidate.localPath.points, requested: request.shapeSpec.normalizedPath)
        // Requested detail is not a defect: a cat, fish, or user sketch needs its corners to
        // remain visible. Complexity is reported separately, but it must not let distance hide a
        // poor silhouette. Keep the public score primarily shape-driven.
        let complexity = 0.0
        let total = max(0.01, min(100, 100 * (0.85 * fidelity + 0.15 * distanceFit)))
        return try RouteScore(shapeFidelity: fidelity, distanceFit: distanceFit, complexityPenalty: complexity, total: total)
    }
}

public struct DefaultRouteCandidateValidator: RouteCandidateValidating {
    public init() {}
    public func validate(candidate: RouteCandidate, request: RouteGenerationRequest, context: RoutePlanningContext) throws -> RouteFeasibility {
        guard candidate.normalizedPath == request.shapeSpec.normalizedPath else { return .unavailable(.invalidCandidate) }
        let actualDistance = haversineLength(candidate.localPath.points)
        guard actualDistance.isFinite, actualDistance > 0,
              context.distancePreference.contains(actualDistance) else {
            return .unavailable(.invalidCandidate)
        }
        let score = try DefaultRouteCandidateScorer().score(candidate: candidate, request: request, context: context)
        // A route that a person cannot identify is not a ShapeRoom candidate. Distance fit cannot
        // compensate for a broken silhouette.
        guard score.shapeFidelity >= RouteQuality.minimumRecognizableShapeFidelity else {
            return .unavailable(.invalidCandidate)
        }
        return .feasible(score)
    }
}

/// Deterministic, geometry-only provider used by Demo Mode and automated tests. It is never a
/// road-safety assertion and is selected explicitly by the caller.
public struct SyntheticRouteProvider: RouteProviding {
    public let context: RoutePlanningContext
    public init(context: RoutePlanningContext) { self.context = context }

    public func generate(_ request: RouteGenerationRequest) async throws -> [RouteCandidate] {
        let source = routingShapePoints(for: request)
        guard source.count >= 2 else { throw RoutePlanningIssue.noCandidate }
        let arc = normalizedArcLength(source)
        guard arc.isFinite, arc > 0, abs(cos(context.anchor.latitude * .pi / 180)) > 0.000_001 else { throw RoutePlanningIssue.noCandidate }
        return try (0..<request.candidateLimit).map { index in
            let angle = (context.headingDegrees + Double(index) * 7) * .pi / 180
            let scale = context.targetDistanceMeters / arc
            let points = try source.map { point -> GeographicPoint in
                let horizontal = point.x - 0.5
                // SwiftUI canvas y grows downward while latitude grows northward. Inverting here
                // keeps the route on the map visually consistent with the selected shape preview.
                let vertical = 0.5 - point.y
                let east = (horizontal * cos(angle) - vertical * sin(angle)) * scale
                let north = (horizontal * sin(angle) + vertical * cos(angle)) * scale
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
        let source = routingShapePoints(for: request)
        let arc = normalizedArcLength(source)
        guard source.count >= 2, arc > 0, abs(cos(context.anchor.latitude * .pi / 180)) > 0.000_001 else { throw RoutePlanningIssue.invalidContext }
        let angle = (context.headingDegrees + Double(candidateIndex) * 7) * .pi / 180
        let scale = context.targetDistanceMeters / arc
        let projected = try source.map { point -> GeographicPoint in
            let horizontal = point.x - 0.5
            let vertical = 0.5 - point.y
            let east = (horizontal * cos(angle) - vertical * sin(angle)) * scale
            let north = (horizontal * sin(angle) + vertical * cos(angle)) * scale
            return try GeographicPoint(
                latitude: context.anchor.latitude + north / earthRadiusMeters * 180 / .pi,
                longitude: context.anchor.longitude + east / (earthRadiusMeters * cos(context.anchor.latitude * .pi / 180)) * 180 / .pi
            )
        }
        return projected
    }
}

public struct WalkingRouteLeg: Equatable, Sendable {
    public let points: [GeographicPoint]
    public init(points: [GeographicPoint]) throws {
        guard points.count >= 2 else { throw RoutePlanningIssue.noCandidate }
        self.points = points
    }
}

/// Injectable live-routing seam. Tests provide a deterministic leg provider and never invoke
/// MKDirections or the network.
public protocol WalkingRouteLegProviding: Sendable {
    func walkingLeg(from source: GeographicPoint, to destination: GeographicPoint) async throws -> WalkingRouteLeg
}

public struct MapKitWalkingRouteLegProvider: WalkingRouteLegProviding {
    public init() {}

    public func walkingLeg(from source: GeographicPoint, to destination: GeographicPoint) async throws -> WalkingRouteLeg {
        let request = MKDirections.Request()
        request.transportType = .walking
        request.requestsAlternateRoutes = false
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: source.latitude, longitude: source.longitude)))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: destination.latitude, longitude: destination.longitude)))
        let directions = MKDirections(request: request)
        do {
            return try await withTaskCancellationHandler(operation: {
                try Task.checkCancellation()
                let response = try await directions.calculate()
                guard let route = response.routes.first else { throw RoutePlanningIssue.noCandidate }
                let mapPoints = route.polyline.points()
                let points = (0..<route.polyline.pointCount).compactMap { index in
                    let coordinate = mapPoints[index].coordinate
                    return try? GeographicPoint(latitude: coordinate.latitude, longitude: coordinate.longitude)
                }
                return try WalkingRouteLeg(points: points)
            }, onCancel: { directions.cancel() })
        } catch is CancellationError {
            throw CancellationError()
        } catch let issue as RoutePlanningIssue {
            throw issue
        } catch let error as NSError where error.domain == MKErrorDomain
            && (error.code == MKError.Code.directionsNotFound.rawValue
                || error.code == MKError.Code.placemarkNotFound.rawValue) {
            throw RoutePlanningIssue.noCandidate
        } catch {
            throw RoutePlanningIssue.providerUnavailable
        }
    }
}

/// Production walking adapter. It obtains every leg through an injected seam, concatenates road
/// polylines in shape order, and never falls back to SyntheticRouteProvider on a live failure.
public struct MapKitRouteProvider: MapRoutePlanning {
    public let waypointProjector: any WalkingRouteWaypointProjecting
    public let legProvider: any WalkingRouteLegProviding
    public let minimumShapeFidelity: Double

    public init(
        waypointProjector: any WalkingRouteWaypointProjecting = DeterministicWalkingWaypointProjector(),
        legProvider: any WalkingRouteLegProviding = MapKitWalkingRouteLegProvider(),
        minimumShapeFidelity: Double = 0.75
    ) {
        self.waypointProjector = waypointProjector
        self.legProvider = legProvider
        self.minimumShapeFidelity = min(1, max(0, minimumShapeFidelity))
    }

    public func generate(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] {
        var candidates: [RouteCandidate] = []
        var nearbyAlternatives: [RouteCandidate] = []
        var providerFailureCount = 0
        var attemptedPlanCount = 0
        let desiredCandidateCount = request.candidateLimit
        let headingOffsets = [0.0, 45.0, 315.0, 90.0, 270.0, 135.0, 225.0, 180.0]
        let distanceTargets = context.distancePreference.searchTargets

        // Candidate limits control what the user receives, not how thoroughly the local solver
        // searches. Explore multiple rotations and return only the best requested road routes.
        for (trialIndex, headingOffset) in headingOffsets.enumerated() {
            try Task.checkCancellation()
            attemptedPlanCount += 1
            let desiredDistance = distanceTargets[trialIndex % distanceTargets.count]
            var projectedDistance = desiredDistance
            let heading = (context.headingDegrees + headingOffset).truncatingRemainder(dividingBy: 360)

            do {
                // Road snapping changes geometric length. Refine twice after the initial pass,
                // while retaining the same road-only validation boundary.
                for _ in 0..<3 {
                    let projectionContext = try RoutePlanningContext(
                        anchor: context.anchor,
                        targetDistanceMeters: projectedDistance,
                        headingDegrees: heading
                    )
                    guard let points = try await roadPath(request: request, context: projectionContext, candidateIndex: 0) else { break }
                    let localPath = try LocalRoutePath(points: points)
                    let distance = haversineLength(points)
                    guard distance.isFinite, distance > 0 else { break }
                    let identifier = RouteID(rawValue: stableRouteUUID(request, context, trialIndex))
                    let provisional = try RouteCandidate(
                        id: identifier,
                        normalizedPath: request.shapeSpec.normalizedPath,
                        localPath: localPath,
                        estimatedDistanceMeters: distance,
                        score: 1
                    )
                    let score = try DefaultRouteCandidateScorer().score(candidate: provisional, request: request, context: context)
                    let candidate = try RouteCandidate(
                        id: identifier,
                        normalizedPath: request.shapeSpec.normalizedPath,
                        localPath: localPath,
                        estimatedDistanceMeters: distance,
                        expectedDurationSeconds: Int((distance / 1.25).rounded()),
                        score: score.total
                    )
                    if context.distancePreference.contains(distance),
                       score.shapeFidelity >= minimumShapeFidelity {
                        candidates.append(candidate)
                        break
                    }
                    // MapKit must follow the street graph, so a recognisable course can land just
                    // outside the selected preset. Keep a bounded alternative instead of losing
                    // the only usable road route; Create labels its actual distance before save.
                    if context.distancePreference.containsNearbyAlternative(distance),
                       score.shapeFidelity >= minimumShapeFidelity {
                        nearbyAlternatives.append(candidate)
                    }
                    let adjustedDistance = projectedDistance * desiredDistance / distance
                    guard adjustedDistance.isFinite, (100...50_000).contains(adjustedDistance) else { break }
                    projectedDistance = adjustedDistance
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch let issue as RoutePlanningIssue {
                if issue == .providerUnavailable { providerFailureCount += 1 }
            }

            // A free/standard request promises one route. Continuing after an acceptable result
            // only adds latency and makes Apple Maps throttling more likely.
            if desiredCandidateCount == 1, !candidates.isEmpty {
                break
            }
            if candidates.count >= desiredCandidateCount,
               candidates.max(by: { $0.score < $1.score })?.score ?? 0 >= 78 {
                break
            }
            if candidates.isEmpty, !nearbyAlternatives.isEmpty, trialIndex >= 1 {
                break
            }
        }

        guard !candidates.isEmpty else {
            if !nearbyAlternatives.isEmpty {
                return Array(
                    nearbyAlternatives
                        .sorted { lhs, rhs in
                            lhs.score == rhs.score
                                ? lhs.id.rawValue.uuidString < rhs.id.rawValue.uuidString
                                : lhs.score > rhs.score
                        }
                        .prefix(desiredCandidateCount)
                )
            }
            if providerFailureCount == attemptedPlanCount { throw RoutePlanningIssue.providerUnavailable }
            throw RoutePlanningIssue.noCandidate
        }
        return Array(
            candidates
                .sorted { lhs, rhs in
                    lhs.score == rhs.score
                        ? lhs.id.rawValue.uuidString < rhs.id.rawValue.uuidString
                        : lhs.score > rhs.score
                }
                .prefix(desiredCandidateCount)
        )
    }

    private func roadPath(request: RouteGenerationRequest, context: RoutePlanningContext, candidateIndex: Int) async throws -> [GeographicPoint]? {
        let waypoints = try waypointProjector.waypoints(for: request, context: context, candidateIndex: candidateIndex)
        guard waypoints.count >= 2 else { return nil }
        var points: [GeographicPoint] = []
        for pair in zip(waypoints, waypoints.dropFirst()) {
            try Task.checkCancellation()
            let leg: WalkingRouteLeg
            do { leg = try await legProvider.walkingLeg(from: pair.0, to: pair.1) }
            catch is CancellationError { throw CancellationError() }
            catch let issue as RoutePlanningIssue { throw issue }
            catch { throw RoutePlanningIssue.providerUnavailable }
            guard leg.points.count >= 2 else { return nil }
            if let previous = points.last, let first = leg.points.first, haversineDistance(previous, first) > 30 { return nil }
            if points.isEmpty { points.append(contentsOf: leg.points) }
            else { points.append(contentsOf: leg.points.dropFirst()) }
        }
        return points.count >= 2 ? points : nil
    }
}

private enum RouteQuality {
    /// Below this point live road paths routinely lose the defining corners or lobes of the
    /// requested shape. Returning no candidate is more honest than labelling one of those paths.
    static let minimumRecognizableShapeFidelity = 0.75
}

private extension RouteDistancePreference {
    func containsNearbyAlternative(_ distanceMeters: Double) -> Bool {
        guard distanceMeters.isFinite else { return false }
        return (minimumDistanceMeters / 1.5...maximumDistanceMeters * 1.5).contains(distanceMeters)
    }
}

public enum LocalRouteProjectRepositoryError: Error, Equatable, Sendable {
    case corruptStore
    case scopeMismatch
    case projectConflict
    case writeFailed
}

private struct StoredRouteProjects: Codable, Sendable {
    let version: Int
    let scope: RouteProjectProfileScope
    let projects: [RouteProject]

    init(scope: RouteProjectProfileScope, projects: [RouteProject]) {
        self.version = 1
        self.scope = scope
        self.projects = projects
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let version = try values.decode(Int.self, forKey: .version)
        guard version == 1 else { throw LocalRouteProjectRepositoryError.corruptStore }
        self.version = version
        self.scope = try values.decode(RouteProjectProfileScope.self, forKey: .scope)
        self.projects = try values.decode([RouteProject].self, forKey: .projects)
    }

    private enum CodingKeys: String, CodingKey { case version, scope, projects }
}

/// Atomic, profile-scoped implementation of Domain.RouteProjectRepository. The only quota value
/// it returns is derived after both the write and validating reload succeed; RouteCore never calls
/// PurchaseKit itself.
public actor LocalRouteProjectRepository: RouteProjectRepository {
    private let scope: RouteProjectProfileScope
    private let storeURL: URL
    private let fileManager: FileManager

    public init(profileScope: RouteProjectProfileScope, storageDirectory: URL, fileManager: FileManager = .default) {
        self.scope = profileScope
        self.storeURL = storageDirectory.appendingPathComponent("route-projects-\(profileScope.rawValue.uuidString.lowercased()).json", isDirectory: false)
        self.fileManager = fileManager
    }

    public func persist(_ project: RouteProject) async throws -> PersistedRouteProject {
        var state = try loadState()
        guard state.scope == scope else { throw LocalRouteProjectRepositoryError.scopeMismatch }
        if let existing = state.projects.first(where: { $0.id == project.id }) {
            guard existing == project else { throw LocalRouteProjectRepositoryError.projectConflict }
            return persistedIdentity(for: existing)
        }
        state = StoredRouteProjects(scope: scope, projects: state.projects + [project])
        try atomicallyWrite(state)
        let verified = try loadState()
        guard verified.scope == scope, verified.projects.contains(project) else { throw LocalRouteProjectRepositoryError.writeFailed }
        return persistedIdentity(for: project)
    }

    public func projects() async throws -> [RouteProject] {
        let state = try loadState()
        guard state.scope == scope else { throw LocalRouteProjectRepositoryError.scopeMismatch }
        return state.projects
    }

    private func persistedIdentity(for project: RouteProject) -> PersistedRouteProject {
        PersistedRouteProject(projectID: project.id, quotaConsumptionID: RouteQuotaConsumptionID(rawValue: project.id.rawValue))
    }

    private func loadState() throws -> StoredRouteProjects {
        guard fileManager.fileExists(atPath: storeURL.path) else { return StoredRouteProjects(scope: scope, projects: []) }
        do {
            let bytes = try Data(contentsOf: storeURL)
            let state = try JSONDecoder().decode(StoredRouteProjects.self, from: bytes)
            guard state.scope == scope else { throw LocalRouteProjectRepositoryError.scopeMismatch }
            return state
        } catch let failure as LocalRouteProjectRepositoryError {
            throw failure
        } catch {
            throw LocalRouteProjectRepositoryError.corruptStore
        }
    }

    private func atomicallyWrite(_ state: StoredRouteProjects) throws {
        do {
            try fileManager.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let bytes = try JSONEncoder().encode(state)
            try bytes.write(to: storeURL, options: .atomic)
        } catch {
            throw LocalRouteProjectRepositoryError.writeFailed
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

/// Produces a bounded drawing path without throwing away the corners that make a shape
/// recognizable. Stroke order is preserved because it is part of the user's drawing intent;
/// MapKit supplies the walkable connector between consecutive strokes.
private func routingShapePoints(for request: RouteGenerationRequest) -> [NormalizedPoint] {
    let strokes = request.shapeSpec.normalizedPath.strokes
    let maximumCount = max(request.mode == .enhanced ? 32 : 18, strokes.count * 2)
    let sourceCount = strokes.reduce(0) { $0 + $1.points.count }

    // Intermediate points on a straight template edge add no silhouette information, but every
    // one creates another network request and another chance for MKDirections to reject a leg.
    // Keep all authored vertices when they already fit the bounded budget; only complex sketches
    // need curvature-preserving reduction.
    guard sourceCount > maximumCount else { return strokes.flatMap(\.points) }

    let minimumPerStroke = 2
    let reserved = min(maximumCount, strokes.count * minimumPerStroke)
    let remaining = max(0, maximumCount - reserved)
    let lengths = strokes.map { normalizedArcLength($0.points) }
    let totalLength = lengths.reduce(0, +)
    var allocations = strokes.indices.map { index in
        let proportional = totalLength > 0 ? Int((Double(remaining) * lengths[index] / totalLength).rounded(.down)) : 0
        return min(strokes[index].points.count, minimumPerStroke + proportional)
    }
    var unallocated = maximumCount - allocations.reduce(0, +)
    while unallocated > 0 {
        guard let index = allocations.indices.first(where: { allocations[$0] < strokes[$0].points.count }) else { break }
        allocations[index] += 1
        unallocated -= 1
    }

    return zip(strokes, allocations).flatMap { stroke, count in
        curvaturePreservingSamples(stroke.points, count: count)
    }
}

private func curvaturePreservingSamples(_ points: [NormalizedPoint], count: Int) -> [NormalizedPoint] {
    guard points.count > count, count >= 2 else { return points }
    var selected: Set<Int> = [0, points.count - 1]
    var rankedCorners: [(index: Int, turn: Double)] = []
    for index in 1..<(points.count - 1) {
        let previous = points[index - 1]
        let current = points[index]
        let next = points[index + 1]
        let incoming = atan2(current.y - previous.y, current.x - previous.x)
        let outgoing = atan2(next.y - current.y, next.x - current.x)
        let angleDelta = outgoing - incoming
        let turn = abs(atan2(sin(angleDelta), cos(angleDelta)))
        rankedCorners.append((index: index, turn: turn))
    }
    rankedCorners.sort { lhs, rhs in
        lhs.turn == rhs.turn ? lhs.index < rhs.index : lhs.turn > rhs.turn
    }
    for corner in rankedCorners.prefix(max(0, count - 2)) { selected.insert(corner.index) }

    if selected.count < count {
        let stride = Double(points.count - 1) / Double(count - 1)
        for sample in 0..<count where selected.count < count {
            selected.insert(Int((Double(sample) * stride).rounded()))
        }
    }
    return selected.sorted().map { points[$0] }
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
    // Longitude grows right, but latitude grows up while the normalized drawing canvas grows
    // down. Longitude degrees also shrink with latitude, so compare in a local metric projection
    // instead of distorting every non-equatorial route.
    let referenceLatitude = actual.reduce(0.0) { $0 + $1.latitude } / Double(actual.count)
    let longitudeScale = cos(referenceLatitude * .pi / 180)
    let normalizedActual = normalize(actual.map { ($0.longitude * longitudeScale, -$0.latitude) })
    let normalizedRequested = normalize(requestedPoints.map { ($0.x, $0.y) })
    let count = 64
    let actualSamples = resampleByArcLength(normalizedActual, count: count)
    let requestedSamples = resampleByArcLength(normalizedRequested, count: count)
    let closed = endpointDistance(normalizedRequested) < 0.08
    let shifts = closed ? Array(0..<count) : [0]
    var bestError = Double.greatestFiniteMagnitude
    for reversed in [false, true] {
        let oriented = reversed ? Array(actualSamples.reversed()) : actualSamples
        for shift in shifts {
            let shifted = Array(oriented[shift...]) + Array(oriented[..<shift])
            bestError = min(bestError, procrustesError(shifted, requestedSamples))
        }
    }
    return max(0, min(1, 1 - bestError / 0.55))
}

private func normalize(_ points: [(Double, Double)]) -> [(Double, Double)] {
    let minX = points.map(\.0).min() ?? 0, maxX = points.map(\.0).max() ?? 0
    let minY = points.map(\.1).min() ?? 0, maxY = points.map(\.1).max() ?? 0
    let extent = max(maxX - minX, maxY - minY)
    guard extent > 0 else { return Array(repeating: (0.5, 0.5), count: points.count) }
    return points.map { (($0.0 - minX) / extent, ($0.1 - minY) / extent) }
}

private func resampleByArcLength(_ points: [(Double, Double)], count: Int) -> [(Double, Double)] {
    guard points.count > 1, count > 1 else { return points }
    let lengths = zip(points, points.dropFirst()).map { hypot($1.0 - $0.0, $1.1 - $0.1) }
    let total = lengths.reduce(0, +)
    guard total > 0 else { return Array(repeating: points[0], count: count) }
    return (0..<count).map { sample in
        let target = total * Double(sample) / Double(count - 1)
        var accumulated = 0.0
        for (index, length) in lengths.enumerated() {
            if accumulated + length >= target || index == lengths.indices.last {
                let fraction = length > 0 ? (target - accumulated) / length : 0
                return (
                    points[index].0 + (points[index + 1].0 - points[index].0) * fraction,
                    points[index].1 + (points[index + 1].1 - points[index].1) * fraction
                )
            }
            accumulated += length
        }
        return points.last!
    }
}

private func endpointDistance(_ points: [(Double, Double)]) -> Double {
    guard let first = points.first, let last = points.last else { return .infinity }
    return hypot(last.0 - first.0, last.1 - first.1)
}

/// Rotation- and scale-tolerant ordered silhouette error. Rotation is a route-placement choice,
/// not a different shape, so the comparison aligns both paths before measuring them.
private func procrustesError(_ actual: [(Double, Double)], _ requested: [(Double, Double)]) -> Double {
    guard actual.count == requested.count, !actual.isEmpty else { return .infinity }
    let actualCenter = (
        actual.reduce(0.0) { $0 + $1.0 } / Double(actual.count),
        actual.reduce(0.0) { $0 + $1.1 } / Double(actual.count)
    )
    let requestedCenter = (
        requested.reduce(0.0) { $0 + $1.0 } / Double(requested.count),
        requested.reduce(0.0) { $0 + $1.1 } / Double(requested.count)
    )
    let centeredActual = actual.map { ($0.0 - actualCenter.0, $0.1 - actualCenter.1) }
    let centeredRequested = requested.map { ($0.0 - requestedCenter.0, $0.1 - requestedCenter.1) }
    let actualNorm = sqrt(centeredActual.reduce(0.0) { $0 + $1.0 * $1.0 + $1.1 * $1.1 })
    let requestedNorm = sqrt(centeredRequested.reduce(0.0) { $0 + $1.0 * $1.0 + $1.1 * $1.1 })
    guard actualNorm > 0, requestedNorm > 0 else { return .infinity }
    let unitActual = centeredActual.map { ($0.0 / actualNorm, $0.1 / actualNorm) }
    let unitRequested = centeredRequested.map { ($0.0 / requestedNorm, $0.1 / requestedNorm) }
    let dot = zip(unitActual, unitRequested).reduce(0.0) { $0 + $1.0.0 * $1.1.0 + $1.0.1 * $1.1.1 }
    let cross = zip(unitActual, unitRequested).reduce(0.0) { $0 + $1.0.0 * $1.1.1 - $1.0.1 * $1.1.0 }
    let angle = atan2(cross, dot)
    let cosine = cos(angle)
    let sine = sin(angle)
    let squared = zip(unitActual, unitRequested).reduce(0.0) { partial, pair in
        let rotated = (
            pair.0.0 * cosine - pair.0.1 * sine,
            pair.0.0 * sine + pair.0.1 * cosine
        )
        return partial + pow(rotated.0 - pair.1.0, 2) + pow(rotated.1 - pair.1.1, 2)
    }
    return sqrt(squared)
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

import Foundation
import Domain
#if canImport(CoreLocation)
import CoreLocation
#endif

/// Guide Only is route guidance, not a recorded workout. Any temporary trace is local and deletable.
public enum RouteGuidanceState: Equatable, Sendable { case ready, permissionDenied, guiding, offRoute, paused, completed }
public struct GuidanceCompletion: Equatable, Sendable { public let distanceMeters: Double; public let durationSeconds: Int; public let usedTemporaryLocalTrace: Bool; public init(distanceMeters: Double, durationSeconds: Int, usedTemporaryLocalTrace: Bool) { self.distanceMeters = distanceMeters; self.durationSeconds = durationSeconds; self.usedTemporaryLocalTrace = usedTemporaryLocalTrace } }
@MainActor public protocol RouteGuiding: Sendable {
    func beginGuideOnly() async -> RouteGuidanceState
    func pause()
    func resume()
    func temporaryLocalPath() async -> LocalRoutePath?
    func temporaryTrace() async -> RecordedWorkoutTrace?
    func discardTemporaryTrace() async
}
@MainActor public extension RouteGuiding {
    func temporaryLocalPath() async -> LocalRoutePath? { nil }
    func temporaryTrace() async -> RecordedWorkoutTrace? {
        guard let localPath = await temporaryLocalPath() else { return nil }
        return RecordedWorkoutTrace(localPath: localPath)
    }
}

#if canImport(CoreLocation)
@MainActor public final class CoreLocationGuideOnly: NSObject, @preconcurrency CLLocationManagerDelegate, @unchecked Sendable, RouteGuiding {
    private let manager: CLLocationManager; private let plannedRoute: LocalRoutePath; private let offRouteToleranceMeters: Double; private var temporaryTrace: [CLLocation] = []
    public private(set) var state: RouteGuidanceState = .ready
    public private(set) var latestCue = ""
    public init(plannedRoute: LocalRoutePath, offRouteToleranceMeters: Double = 35, manager: CLLocationManager = CLLocationManager()) { self.plannedRoute = plannedRoute; self.offRouteToleranceMeters = offRouteToleranceMeters; self.manager = manager; super.init(); self.manager.delegate = self; self.manager.desiredAccuracy = kCLLocationAccuracyBest }
    public func beginGuideOnly() async -> RouteGuidanceState {
        guard CLLocationManager.locationServicesEnabled() else { state = .permissionDenied; return state }
        switch manager.authorizationStatus { case .denied, .restricted: state = .permissionDenied; return state; case .notDetermined: manager.requestWhenInUseAuthorization(); return .ready; default: manager.startUpdatingLocation(); state = .guiding; latestCue = "Guide Only started. No workout is being recorded."; return state }
    }
    public func pause() { manager.stopUpdatingLocation(); state = .paused }
    public func resume() { manager.startUpdatingLocation(); state = .guiding }
    public func temporaryLocalPath() async -> LocalRoutePath? {
        let points = temporaryTrace.compactMap { try? GeographicPoint(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
        return try? LocalRoutePath(points: points)
    }
    public func discardTemporaryTrace() async { temporaryTrace.removeAll(keepingCapacity: false); manager.stopUpdatingLocation(); latestCue = "Temporary local trace deleted." }
    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted { state = .permissionDenied } }
    public func locationManager(_: CLLocationManager, didUpdateLocations locations: [CLLocation]) { guard state == .guiding else { return }; let valid = locations.filter { $0.horizontalAccuracy >= 0 }; temporaryTrace.append(contentsOf: valid); guard let latest = valid.last else { return }; let distance = plannedRoute.points.map { haversineMeters(latest.coordinate.latitude, latest.coordinate.longitude, $0.latitude, $0.longitude) }.min() ?? .infinity; if distance > offRouteToleranceMeters { state = .offRoute; latestCue = "You may be off route. Return toward the planned line." } else { latestCue = "On route guidance active." } }
}
#else
public struct CoreLocationGuideOnly: RouteGuiding { public init() {} ; public func beginGuideOnly() async -> RouteGuidanceState { .permissionDenied }; public func pause() {}; public func resume() {}; public func discardTemporaryTrace() async {} }
#endif

@MainActor public final class DemoRouteGuidance: RouteGuiding, @unchecked Sendable {
    private var temporaryTracePath: LocalRoutePath?
    public init(plannedRoute: LocalRoutePath? = nil) { self.temporaryTracePath = plannedRoute }
    public func beginGuideOnly() async -> RouteGuidanceState { .guiding }
    public func pause() {}
    public func resume() {}
    public func temporaryLocalPath() async -> LocalRoutePath? { temporaryTracePath }
    public func discardTemporaryTrace() async { temporaryTracePath = nil }
}

private func haversineMeters(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double { let dLat = (lat2 - lat1) * .pi / 180; let dLon = (lon2 - lon1) * .pi / 180; let a = pow(sin(dLat / 2), 2) + cos(lat1 * .pi / 180) * cos(lat2 * .pi / 180) * pow(sin(dLon / 2), 2); return 6_371_000 * 2 * atan2(sqrt(a), sqrt(max(0, 1 - a))) }

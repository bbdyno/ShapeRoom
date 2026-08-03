import Foundation

public enum WorkoutTrackingBoundary { public static let isBootstrap = true }

public enum DemoEvent: Sendable { case ready, active, offRoute, paused, ended }
public protocol WorkoutSessionProviding: Sendable { func startLive() async throws; func demoEvents() -> AsyncStream<DemoEvent> }
public enum WorkoutTrackingError: Error, Sendable { case unavailable }
public struct UnavailableWorkoutSessionProvider: WorkoutSessionProviding { public init() {} ; public func startLive() async throws { throw WorkoutTrackingError.unavailable }; public func demoEvents() -> AsyncStream<DemoEvent> { AsyncStream { continuation in continuation.yield(.ready); continuation.yield(.active); continuation.yield(.offRoute); continuation.finish() } } }

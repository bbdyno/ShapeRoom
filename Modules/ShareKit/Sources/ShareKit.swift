import Foundation
import Domain
import PrivacyKit

public enum SharedRouteMode: String, Codable, Sendable { case normalizedOnly, sameCourseFollow }
public enum SharedPlannedRouteError: Error, Equatable, Sendable { case unsupportedVersion, invalidMode, invalidCourse, invalidEnvelope }
public struct SharedPlannedRoute: Codable, Equatable, Sendable { public let version: Int; public let mode: SharedRouteMode; public let capsule: RouteCapsule; public let plannedCourse: MaskedPlannedCourse?; public init(version: Int = 1, mode: SharedRouteMode, capsule: RouteCapsule, plannedCourse: MaskedPlannedCourse? = nil) throws { guard version == 1 else { throw SharedPlannedRouteError.unsupportedVersion }; guard (mode == .normalizedOnly && plannedCourse == nil) || (mode == .sameCourseFollow && plannedCourse != nil) else { throw SharedPlannedRouteError.invalidMode }; self.version = version; self.mode = mode; self.capsule = capsule; self.plannedCourse = plannedCourse } }
public protocol SharedPlannedRouteCoding: Sendable { func encode(_ route: SharedPlannedRoute) throws -> Data; func decode(_ data: Data) throws -> SharedPlannedRoute }
public struct JSONSharedPlannedRouteCodec: SharedPlannedRouteCoding { public init() {} ; public func encode(_ route: SharedPlannedRoute) throws -> Data { try JSONEncoder().encode(route) }; public func decode(_ data: Data) throws -> SharedPlannedRoute { do { return try JSONDecoder().decode(SharedPlannedRoute.self, from: data) } catch { throw SharedPlannedRouteError.invalidEnvelope } } }
public struct RouteCapsuleFactory: Sendable { public init() {} ; public func makeCapsule(from candidate: RouteCandidate, shapeID: ShapeID) throws -> RouteCapsule { try RouteCapsule(shapeID: shapeID, routeID: candidate.id, normalizedPath: candidate.normalizedPath, estimatedDistanceMeters: candidate.estimatedDistanceMeters) } }

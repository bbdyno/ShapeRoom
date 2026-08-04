import Foundation
import Domain
import PrivacyKit

public enum SharedRouteMode: String, Codable, Equatable, Hashable, Sendable { case normalizedOnly, sameCourseFollow }

public enum SharedPlannedRouteError: Error, Equatable, Sendable {
    case unsupportedVersion
    case invalidMode
    case invalidCourse
    case invalidEnvelope
    case invalidIntegrity
}

public struct SharedRouteIntegrity: Codable, Equatable, Hashable, Sendable {
    public let version: Int
    public let digest: String

    public init(version: Int = 1, digest: String) throws {
        guard version == 1, digest.range(of: "^[0-9a-f]{16}$", options: .regularExpression) != nil else {
            throw SharedPlannedRouteError.invalidIntegrity
        }
        self.version = version
        self.digest = digest
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(version: values.decode(Int.self, forKey: .version), digest: values.decode(String.self, forKey: .digest))
    }

    private enum CodingKeys: String, CodingKey { case version, digest }
}

/// Version one is the legacy normalized-only import envelope. Version two is the current
/// integrity-protected export; its same-course mode can contain only a revalidated masked planned
/// course. It has no conversion from RecordedWorkoutTrace.
public struct SharedPlannedRoute: Codable, Equatable, Hashable, Sendable {
    public let version: Int
    public let mode: SharedRouteMode
    public let capsule: RouteCapsule
    public let plannedCourse: MaskedPlannedCourse?
    public let capabilities: [RouteCapsuleCapability]
    public let integrity: SharedRouteIntegrity?

    public init(
        version: Int = 2,
        mode: SharedRouteMode,
        capsule: RouteCapsule,
        plannedCourse: MaskedPlannedCourse? = nil,
        capabilities: [RouteCapsuleCapability]? = nil,
        integrity: SharedRouteIntegrity? = nil
    ) throws {
        guard version == 1 || version == 2 else { throw SharedPlannedRouteError.unsupportedVersion }
        let expectedCapabilities: [RouteCapsuleCapability]
        switch mode {
        case .normalizedOnly:
            guard plannedCourse == nil else { throw SharedPlannedRouteError.invalidMode }
            expectedCapabilities = [.remix]
        case .sameCourseFollow:
            guard plannedCourse != nil else { throw SharedPlannedRouteError.invalidCourse }
            expectedCapabilities = [.remix, .sameCourseFollow]
        }
        let resolvedCapabilities = (capabilities ?? expectedCapabilities).sorted { $0.rawValue < $1.rawValue }
        guard resolvedCapabilities == expectedCapabilities.sorted(by: { $0.rawValue < $1.rawValue }) else {
            throw SharedPlannedRouteError.invalidMode
        }
        if version == 1 {
            guard mode == .normalizedOnly, capsule.version == 1, integrity == nil else { throw SharedPlannedRouteError.invalidEnvelope }
        } else {
            guard capsule.version == 2 else { throw SharedPlannedRouteError.invalidEnvelope }
            let expectedIntegrity = try Self.integrityFor(mode: mode, capsule: capsule, plannedCourse: plannedCourse, capabilities: resolvedCapabilities)
            guard integrity == nil || integrity == expectedIntegrity else { throw SharedPlannedRouteError.invalidIntegrity }
        }
        self.version = version
        self.mode = mode
        self.capsule = capsule
        self.plannedCourse = plannedCourse
        self.capabilities = resolvedCapabilities
        self.integrity = version == 2 ? try Self.integrityFor(mode: mode, capsule: capsule, plannedCourse: plannedCourse, capabilities: resolvedCapabilities) : nil
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let version = try values.decode(Int.self, forKey: .version)
        let integrity = try values.decodeIfPresent(SharedRouteIntegrity.self, forKey: .integrity)
        guard version != 2 || integrity != nil else { throw SharedPlannedRouteError.invalidIntegrity }
        try self.init(
            version: version,
            mode: values.decode(SharedRouteMode.self, forKey: .mode),
            capsule: values.decode(RouteCapsule.self, forKey: .capsule),
            plannedCourse: values.decodeIfPresent(MaskedPlannedCourse.self, forKey: .plannedCourse),
            capabilities: values.decodeIfPresent([RouteCapsuleCapability].self, forKey: .capabilities),
            integrity: integrity
        )
    }

    private enum CodingKeys: String, CodingKey { case version, mode, capsule, plannedCourse, capabilities, integrity }

    private static func integrityFor(mode: SharedRouteMode, capsule: RouteCapsule, plannedCourse: MaskedPlannedCourse?, capabilities: [RouteCapsuleCapability]) throws -> SharedRouteIntegrity {
        let course = plannedCourse.map { value in
            "\(value.version)|\(value.appliedEndpointTrimMeters.bitPattern)|\(value.coordinateDecimalPlaces)|" + value.points.map { "\($0.latitude.bitPattern):\($0.longitude.bitPattern)" }.joined(separator: ",")
        } ?? "none"
        let input = "\(mode.rawValue)|\(capsule.version)|\(capsule.shapeID.rawValue.uuidString.lowercased())|\(capsule.routeID.rawValue.uuidString.lowercased())|\(capsule.integrity?.digest ?? "legacy")|\(capabilities.map(\.rawValue).joined(separator: ","))|\(course)"
        // Inputs are restricted to canonical Domain/PrivacyKit values before this point.
        return try SharedRouteIntegrity(digest: fnv1a64(input.utf8))
    }
}

public protocol SharedPlannedRouteCoding: Sendable {
    func encode(_ route: SharedPlannedRoute) throws -> Data
    func decode(_ data: Data) throws -> SharedPlannedRoute
}

public struct JSONSharedPlannedRouteCodec: SharedPlannedRouteCoding {
    public init() {}
    public func encode(_ route: SharedPlannedRoute) throws -> Data { try JSONEncoder().encode(route) }
    public func decode(_ data: Data) throws -> SharedPlannedRoute {
        do { return try JSONDecoder().decode(SharedPlannedRoute.self, from: data) }
        catch let error as SharedPlannedRouteError { throw error }
        catch { throw SharedPlannedRouteError.invalidEnvelope }
    }
}

public struct RouteCapsuleFactory: Sendable {
    public init() {}

    public func makeCapsule(from candidate: RouteCandidate, shapeID: ShapeID) throws -> RouteCapsule {
        return try RouteCapsule(
            shapeID: shapeID,
            routeID: candidate.id,
            normalizedPath: candidate.normalizedPath,
            estimatedDistanceMeters: candidate.estimatedDistanceMeters
        )
    }

    /// The caller must select this decision explicitly. The factory accepts a planned candidate,
    /// never RecordedWorkoutTrace or imported-workout data.
    public func makeSharedRoute(
        from candidate: RouteCandidate,
        shapeID: ShapeID,
        shareActualPlannedCourse: Bool,
        policy: PrivacyMaskPolicy? = nil
    ) throws -> SharedPlannedRoute {
        let capsule = try makeCapsule(from: candidate, shapeID: shapeID)
        guard shareActualPlannedCourse else { return try SharedPlannedRoute(mode: .normalizedOnly, capsule: capsule) }
        let planned = try PlannedCoursePolyline(points: candidate.localPath.points.map { try PlannedCoursePoint(latitude: $0.latitude, longitude: $0.longitude) })
        let masked = try PlannedCoursePrivacyMasker().mask(planned, policy: policy ?? PrivacyMaskPolicy())
        return try SharedPlannedRoute(mode: .sameCourseFollow, capsule: capsule, plannedCourse: masked)
    }
}

private func fnv1a64<T: Sequence>(_ bytes: T) -> String where T.Element == UInt8 {
    var hash: UInt64 = 1_469_598_103_934_665_603
    for byte in bytes { hash ^= UInt64(byte); hash &*= 1_099_511_628_211 }
    return String(format: "%016llx", hash)
}

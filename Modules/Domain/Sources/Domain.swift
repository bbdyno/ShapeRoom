import Foundation

public enum DomainError: Error, Equatable, Sendable {
    case unsupportedVersion
    case nonFiniteCoordinate
    case coordinateOutOfRange
    case invalidStrokeCount
    case invalidPointCount
    case invalidCandidateLimit
    case invalidDistance
    case invalidScore
    case invalidDuration
    case invalidCapsule
    case invalidIntegrity
    case invalidCapability
    case invalidProject
    case invalidProfileScope
}

private func checkedFinite(_ value: Double, range: ClosedRange<Double>) throws {
    guard value.isFinite else { throw DomainError.nonFiniteCoordinate }
    guard range.contains(value) else { throw DomainError.coordinateOutOfRange }
}

private func checkedPositiveFinite(_ value: Double, error: DomainError) throws {
    guard value.isFinite, value > 0 else { throw error }
}

private func checkedNonNegativeFinite(_ value: Double, error: DomainError) throws {
    guard value.isFinite, value >= 0 else { throw error }
}

public struct ShapeID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
    public init(from decoder: Decoder) throws { self.init(rawValue: try decoder.singleValueContainer().decode(UUID.self)) }
    public func encode(to encoder: Encoder) throws { var container = encoder.singleValueContainer(); try container.encode(rawValue) }
}

public struct RouteID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
    public init(from decoder: Decoder) throws { self.init(rawValue: try decoder.singleValueContainer().decode(UUID.self)) }
    public func encode(to encoder: Encoder) throws { var container = encoder.singleValueContainer(); try container.encode(rawValue) }
}

public struct RoomID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
    public init(from decoder: Decoder) throws { self.init(rawValue: try decoder.singleValueContainer().decode(UUID.self)) }
    public func encode(to encoder: Encoder) throws { var container = encoder.singleValueContainer(); try container.encode(rawValue) }
}

public struct CompletionID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
    public init(from decoder: Decoder) throws { self.init(rawValue: try decoder.singleValueContainer().decode(UUID.self)) }
    public func encode(to encoder: Encoder) throws { var container = encoder.singleValueContainer(); try container.encode(rawValue) }
}

/// Opaque local scope supplied by composition. It deliberately has no account, nickname, or
/// storage-path representation.
public struct RouteProjectProfileScope: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
    public init(from decoder: Decoder) throws { self.init(rawValue: try decoder.singleValueContainer().decode(UUID.self)) }
    public func encode(to encoder: Encoder) throws { var container = encoder.singleValueContainer(); try container.encode(rawValue) }
}

public struct RouteProjectID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
    public init(from decoder: Decoder) throws { self.init(rawValue: try decoder.singleValueContainer().decode(UUID.self)) }
    public func encode(to encoder: Encoder) throws { var container = encoder.singleValueContainer(); try container.encode(rawValue) }
}

/// Passed to PurchaseKit only by a later composition layer after the local write succeeds.
public struct RouteQuotaConsumptionID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID) { self.rawValue = rawValue }
    public init(from decoder: Decoder) throws { self.init(rawValue: try decoder.singleValueContainer().decode(UUID.self)) }
    public func encode(to encoder: Encoder) throws { var container = encoder.singleValueContainer(); try container.encode(rawValue) }
}

public struct NormalizedPoint: Codable, Equatable, Hashable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) throws {
        try checkedFinite(x, range: 0...1)
        try checkedFinite(y, range: 0...1)
        self.x = x
        self.y = y
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(x: values.decode(Double.self, forKey: .x), y: values.decode(Double.self, forKey: .y))
    }

    private enum CodingKeys: String, CodingKey { case x, y }
}

public struct NormalizedStroke: Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let points: [NormalizedPoint]

    public init(id: UUID = UUID(), points: [NormalizedPoint]) throws {
        guard (2...2048).contains(points.count) else { throw DomainError.invalidPointCount }
        self.id = id
        self.points = points
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(id: values.decode(UUID.self, forKey: .id), points: values.decode([NormalizedPoint].self, forKey: .points))
    }

    private enum CodingKeys: String, CodingKey { case id, points }
}

public struct NormalizedPath: Codable, Equatable, Hashable, Sendable {
    public let strokes: [NormalizedStroke]

    public init(strokes: [NormalizedStroke]) throws {
        guard (1...16).contains(strokes.count) else { throw DomainError.invalidStrokeCount }
        self.strokes = strokes
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(strokes: values.decode([NormalizedStroke].self, forKey: .strokes))
    }

    private enum CodingKeys: String, CodingKey { case strokes }
}

public struct GeographicPoint: Codable, Equatable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) throws {
        try checkedFinite(latitude, range: -90...90)
        try checkedFinite(longitude, range: -180...180)
        self.latitude = latitude
        self.longitude = longitude
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(latitude: values.decode(Double.self, forKey: .latitude), longitude: values.decode(Double.self, forKey: .longitude))
    }

    private enum CodingKeys: String, CodingKey { case latitude, longitude }
}

/// Geographic geometry remains local. This type has no share/capsule conversion API.
public struct LocalRoutePath: Codable, Equatable, Hashable, Sendable {
    public let points: [GeographicPoint]

    public init(points: [GeographicPoint]) throws {
        guard (2...2048).contains(points.count) else { throw DomainError.invalidPointCount }
        self.points = points
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(points: values.decode([GeographicPoint].self, forKey: .points))
    }

    private enum CodingKeys: String, CodingKey { case points }
}

/// Raw imported or Guide Only geometry. It intentionally is not Codable and cannot be put in a
/// RouteCapsule or a persistence/share payload by the Domain API.
public struct RecordedWorkoutTrace: Equatable, Sendable {
    public let localPath: LocalRoutePath
    public init(localPath: LocalRoutePath) { self.localPath = localPath }
}

public enum ShapeTemplate: String, Codable, Equatable, Hashable, Sendable {
    case heart, star, dog, cat, lightning, crown, fish, initial, customSketch
}

public enum ShapeOrigin: String, Codable, Equatable, Hashable, Sendable { case template, sketch, intent }
public enum RouteGenerationMode: String, Codable, Equatable, Hashable, Sendable { case standard, enhanced }

public struct ShapeSpec: Codable, Equatable, Hashable, Sendable {
    public let id: ShapeID
    public let template: ShapeTemplate?
    public let origin: ShapeOrigin
    public let normalizedPath: NormalizedPath
    /// Retained spelling for source compatibility. ShapeSpec schema version is always one.
    public let version: Int
    public var schemaVersion: Int { version }

    public init(id: ShapeID, template: ShapeTemplate?, origin: ShapeOrigin, normalizedPath: NormalizedPath, version: Int = 1) throws {
        guard version == 1 else { throw DomainError.unsupportedVersion }
        if origin == .template {
            guard let template, template != .customSketch else { throw DomainError.invalidProject }
        }
        if origin == .sketch, template == .customSketch { throw DomainError.invalidProject }
        self.id = id
        self.template = template
        self.origin = origin
        self.normalizedPath = normalizedPath
        self.version = version
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: values.decode(ShapeID.self, forKey: .id),
            template: values.decodeIfPresent(ShapeTemplate.self, forKey: .template),
            origin: values.decode(ShapeOrigin.self, forKey: .origin),
            normalizedPath: values.decode(NormalizedPath.self, forKey: .normalizedPath),
            version: values.decode(Int.self, forKey: .version)
        )
    }

    private enum CodingKeys: String, CodingKey { case id, template, origin, normalizedPath, version }
}

public struct RouteGenerationRequest: Codable, Equatable, Hashable, Sendable {
    public let shapeSpec: ShapeSpec
    public let mode: RouteGenerationMode
    public let candidateLimit: Int

    public init(shapeSpec: ShapeSpec, mode: RouteGenerationMode, candidateLimit: Int) throws {
        guard (1...5).contains(candidateLimit) else { throw DomainError.invalidCandidateLimit }
        self.shapeSpec = shapeSpec
        self.mode = mode
        self.candidateLimit = candidateLimit
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(shapeSpec: values.decode(ShapeSpec.self, forKey: .shapeSpec), mode: values.decode(RouteGenerationMode.self, forKey: .mode), candidateLimit: values.decode(Int.self, forKey: .candidateLimit))
    }

    private enum CodingKeys: String, CodingKey { case shapeSpec, mode, candidateLimit }
}

public struct RouteCandidate: Codable, Equatable, Hashable, Sendable {
    public let id: RouteID
    public let normalizedPath: NormalizedPath
    /// Local planned geometry; it is never accepted by RouteCapsule.
    public let localPath: LocalRoutePath
    public let estimatedDistanceMeters: Double
    public let expectedDurationSeconds: Int
    public let score: Double

    public init(
        id: RouteID,
        normalizedPath: NormalizedPath,
        localPath: LocalRoutePath,
        estimatedDistanceMeters: Double,
        expectedDurationSeconds: Int = 0,
        score: Double
    ) throws {
        try checkedPositiveFinite(estimatedDistanceMeters, error: .invalidDistance)
        guard expectedDurationSeconds >= 0 else { throw DomainError.invalidDuration }
        try checkedNonNegativeFinite(score, error: .invalidScore)
        self.id = id
        self.normalizedPath = normalizedPath
        self.localPath = localPath
        self.estimatedDistanceMeters = estimatedDistanceMeters
        self.expectedDurationSeconds = expectedDurationSeconds
        self.score = score
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: values.decode(RouteID.self, forKey: .id),
            normalizedPath: values.decode(NormalizedPath.self, forKey: .normalizedPath),
            localPath: values.decode(LocalRoutePath.self, forKey: .localPath),
            estimatedDistanceMeters: values.decode(Double.self, forKey: .estimatedDistanceMeters),
            expectedDurationSeconds: values.decodeIfPresent(Int.self, forKey: .expectedDurationSeconds) ?? 0,
            score: values.decode(Double.self, forKey: .score)
        )
    }

    private enum CodingKeys: String, CodingKey { case id, normalizedPath, localPath, estimatedDistanceMeters, expectedDurationSeconds, score }
}

public enum RouteCapsuleCapability: String, Codable, Equatable, Hashable, Sendable { case remix, sameCourseFollow }
public enum RouteCapsuleIntegrityAlgorithm: String, Codable, Equatable, Hashable, Sendable { case fnv1a64 }

/// Integrity metadata for the normalized capsule core. A planned course is protected by the
/// ShareKit envelope integrity because Domain intentionally does not depend on PrivacyKit.
public struct RouteCapsuleIntegrity: Codable, Equatable, Hashable, Sendable {
    public let version: Int
    public let algorithm: RouteCapsuleIntegrityAlgorithm
    public let digest: String

    public init(version: Int = 1, algorithm: RouteCapsuleIntegrityAlgorithm = .fnv1a64, digest: String) throws {
        guard version == 1, algorithm == .fnv1a64, digest.range(of: "^[0-9a-f]{16}$", options: .regularExpression) != nil else {
            throw DomainError.invalidIntegrity
        }
        self.version = version
        self.algorithm = algorithm
        self.digest = digest
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(version: values.decode(Int.self, forKey: .version), algorithm: values.decode(RouteCapsuleIntegrityAlgorithm.self, forKey: .algorithm), digest: values.decode(String.self, forKey: .digest))
    }

    private enum CodingKeys: String, CodingKey { case version, algorithm, digest }
}

/// v1 is accepted only for normalized legacy import. v2 is the current normalized capsule core.
/// A same-course Follow claim is valid only in ShareKit's revalidated masked-course envelope.
public struct RouteCapsule: Codable, Equatable, Hashable, Sendable {
    public let version: Int
    public let shapeID: ShapeID
    public let routeID: RouteID
    public let normalizedPath: NormalizedPath
    public let estimatedDistanceMeters: Double
    public let capabilities: [RouteCapsuleCapability]
    public let integrity: RouteCapsuleIntegrity?

    public init(
        version: Int = 2,
        shapeID: ShapeID,
        routeID: RouteID,
        normalizedPath: NormalizedPath,
        estimatedDistanceMeters: Double,
        capabilities: [RouteCapsuleCapability] = [.remix],
        integrity: RouteCapsuleIntegrity? = nil
    ) throws {
        guard version == 1 || version == 2 else { throw DomainError.unsupportedVersion }
        try checkedPositiveFinite(estimatedDistanceMeters, error: .invalidDistance)
        let canonicalCapabilities = try Self.checkedCapabilities(capabilities, version: version)
        let expected = try Self.integrityFor(shapeID: shapeID, routeID: routeID, normalizedPath: normalizedPath, estimatedDistanceMeters: estimatedDistanceMeters, version: version, capabilities: canonicalCapabilities)
        if version == 1 {
            guard integrity == nil else { throw DomainError.invalidIntegrity }
        } else {
            guard integrity == nil || integrity == expected else { throw DomainError.invalidIntegrity }
        }
        self.version = version
        self.shapeID = shapeID
        self.routeID = routeID
        self.normalizedPath = normalizedPath
        self.estimatedDistanceMeters = estimatedDistanceMeters
        self.capabilities = canonicalCapabilities
        self.integrity = version == 2 ? expected : nil
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let version = try values.decode(Int.self, forKey: .version)
        let integrity = try values.decodeIfPresent(RouteCapsuleIntegrity.self, forKey: .integrity)
        guard version != 2 || integrity != nil else { throw DomainError.invalidIntegrity }
        try self.init(
            version: version,
            shapeID: values.decode(ShapeID.self, forKey: .shapeID),
            routeID: values.decode(RouteID.self, forKey: .routeID),
            normalizedPath: values.decode(NormalizedPath.self, forKey: .normalizedPath),
            estimatedDistanceMeters: values.decode(Double.self, forKey: .estimatedDistanceMeters),
            capabilities: values.decodeIfPresent([RouteCapsuleCapability].self, forKey: .capabilities) ?? [.remix],
            integrity: integrity
        )
    }

    private enum CodingKeys: String, CodingKey { case version, shapeID, routeID, normalizedPath, estimatedDistanceMeters, capabilities, integrity }

    private static func checkedCapabilities(_ values: [RouteCapsuleCapability], version: Int) throws -> [RouteCapsuleCapability] {
        guard !values.isEmpty, Set(values).count == values.count, values.contains(.remix), !values.contains(.sameCourseFollow) else {
            throw DomainError.invalidCapability
        }
        guard version == 2 || values == [.remix] else { throw DomainError.invalidCapability }
        return values.sorted { $0.rawValue < $1.rawValue }
    }

    private static func integrityFor(shapeID: ShapeID, routeID: RouteID, normalizedPath: NormalizedPath, estimatedDistanceMeters: Double, version: Int, capabilities: [RouteCapsuleCapability]) throws -> RouteCapsuleIntegrity {
        let payload = "v=\(version)|shape=\(shapeID.rawValue.uuidString.lowercased())|route=\(routeID.rawValue.uuidString.lowercased())|distance=\(estimatedDistanceMeters.bitPattern)|caps=\(capabilities.map(\.rawValue).joined(separator: ","))|path=\(normalizedPathDigest(normalizedPath))"
        // This input is constructed entirely from already validated normalized fields.
        return try RouteCapsuleIntegrity(digest: fnv1a64(payload.utf8))
    }
}

public struct RouteProject: Codable, Equatable, Hashable, Sendable {
    public let id: RouteProjectID
    public let shapeSpec: ShapeSpec
    public let selectedCandidate: RouteCandidate

    /// Defaults to the selected candidate identifier so retried logical selection has one stable
    /// project/consumption identity even after the repository actor is recreated.
    public init(id: RouteProjectID? = nil, shapeSpec: ShapeSpec, selectedCandidate: RouteCandidate) throws {
        guard selectedCandidate.normalizedPath == shapeSpec.normalizedPath else {
            throw DomainError.invalidProject
        }
        self.id = id ?? RouteProjectID(rawValue: selectedCandidate.id.rawValue)
        self.shapeSpec = shapeSpec
        self.selectedCandidate = selectedCandidate
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(id: values.decode(RouteProjectID.self, forKey: .id), shapeSpec: values.decode(ShapeSpec.self, forKey: .shapeSpec), selectedCandidate: values.decode(RouteCandidate.self, forKey: .selectedCandidate))
    }

    private enum CodingKeys: String, CodingKey { case id, shapeSpec, selectedCandidate }
}

public struct PersistedRouteProject: Codable, Equatable, Hashable, Sendable {
    public let projectID: RouteProjectID
    public let quotaConsumptionID: RouteQuotaConsumptionID

    public init(projectID: RouteProjectID, quotaConsumptionID: RouteQuotaConsumptionID) {
        self.projectID = projectID
        self.quotaConsumptionID = quotaConsumptionID
    }
}

/// Persistence boundary between Domain and RouteCore. It exposes only immutable opaque IDs, never
/// a file URL, account identity, or a PurchaseKit side effect.
public protocol RouteProjectRepository: Sendable {
    func persist(_ project: RouteProject) async throws -> PersistedRouteProject
    func projects() async throws -> [RouteProject]
}

public enum CompletionEvidenceKind: String, Codable, Equatable, Hashable, Sendable {
    case matchedWorkoutRoute, guideOnlyTrace, importedFile, workoutWithoutRoute, manual
}

public protocol ShapeSpecValidating: Sendable { func validate(_ spec: ShapeSpec) throws }
public protocol RouteProviding: Sendable { func generate(_ request: RouteGenerationRequest) async throws -> [RouteCandidate] }
public protocol RouteCapsuleCoding: Sendable {
    func encode(_ capsule: RouteCapsule) throws -> Data
    func decode(_ data: Data) throws -> RouteCapsule
}

public struct DefaultShapeSpecValidator: ShapeSpecValidating {
    public init() {}
    public func validate(_ spec: ShapeSpec) throws {
        guard spec.version == 1 else { throw DomainError.unsupportedVersion }
    }
}

public struct JSONRouteCapsuleCodec: RouteCapsuleCoding {
    public init() {}
    public func encode(_ capsule: RouteCapsule) throws -> Data { try JSONEncoder().encode(capsule) }
    public func decode(_ data: Data) throws -> RouteCapsule {
        do { return try JSONDecoder().decode(RouteCapsule.self, from: data) }
        catch let error as DomainError { throw error }
        catch { throw DomainError.invalidCapsule }
    }
}

private func normalizedPathDigest(_ path: NormalizedPath) -> String {
    let contents = path.strokes.map { stroke in
        let points = stroke.points.map { "\($0.x.bitPattern):\($0.y.bitPattern)" }.joined(separator: ",")
        return "\(stroke.id.uuidString.lowercased()):\(points)"
    }.joined(separator: ";")
    return fnv1a64(contents.utf8)
}

private func fnv1a64<T: Sequence>(_ bytes: T) -> String where T.Element == UInt8 {
    var hash: UInt64 = 1_469_598_103_934_665_603
    for byte in bytes { hash ^= UInt64(byte); hash &*= 1_099_511_628_211 }
    return String(format: "%016llx", hash)
}

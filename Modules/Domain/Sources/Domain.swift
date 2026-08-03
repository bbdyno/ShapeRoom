import Foundation

public struct ShapeID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}
public struct RouteID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}
public struct RoomID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}
public struct CompletionID: Codable, Equatable, Hashable, Sendable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}

public enum DomainError: Error, Equatable, Sendable {
    case unsupportedVersion, nonFiniteCoordinate, coordinateOutOfRange
    case invalidStrokeCount, invalidPointCount, invalidCandidateLimit
    case invalidDistance, invalidScore, invalidCapsule
}

private func checkedFinite(_ value: Double, range: ClosedRange<Double>) throws {
    guard value.isFinite else { throw DomainError.nonFiniteCoordinate }
    guard range.contains(value) else { throw DomainError.coordinateOutOfRange }
}

public struct NormalizedPoint: Codable, Equatable, Hashable, Sendable {
    public let x: Double
    public let y: Double
    public init(x: Double, y: Double) throws {
        try checkedFinite(x, range: 0...1)
        try checkedFinite(y, range: 0...1)
        self.x = x; self.y = y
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
        self.id = id; self.points = points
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
        self.latitude = latitude; self.longitude = longitude
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(latitude: values.decode(Double.self, forKey: .latitude), longitude: values.decode(Double.self, forKey: .longitude))
    }
    private enum CodingKeys: String, CodingKey { case latitude, longitude }
}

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
    public let version: Int
    public init(id: ShapeID, template: ShapeTemplate?, origin: ShapeOrigin, normalizedPath: NormalizedPath, version: Int = 1) throws {
        guard version == 1 else { throw DomainError.unsupportedVersion }
        self.id = id; self.template = template; self.origin = origin; self.normalizedPath = normalizedPath; self.version = version
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(id: values.decode(ShapeID.self, forKey: .id), template: values.decodeIfPresent(ShapeTemplate.self, forKey: .template), origin: values.decode(ShapeOrigin.self, forKey: .origin), normalizedPath: values.decode(NormalizedPath.self, forKey: .normalizedPath), version: values.decode(Int.self, forKey: .version))
    }
    private enum CodingKeys: String, CodingKey { case id, template, origin, normalizedPath, version }
}

public struct RouteGenerationRequest: Codable, Equatable, Hashable, Sendable {
    public let shapeSpec: ShapeSpec
    public let mode: RouteGenerationMode
    public let candidateLimit: Int
    public init(shapeSpec: ShapeSpec, mode: RouteGenerationMode, candidateLimit: Int) throws {
        guard (1...5).contains(candidateLimit) else { throw DomainError.invalidCandidateLimit }
        self.shapeSpec = shapeSpec; self.mode = mode; self.candidateLimit = candidateLimit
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
    public let localPath: LocalRoutePath
    public let estimatedDistanceMeters: Double
    public let score: Double
    public init(id: RouteID, normalizedPath: NormalizedPath, localPath: LocalRoutePath, estimatedDistanceMeters: Double, score: Double) throws {
        guard estimatedDistanceMeters.isFinite, estimatedDistanceMeters > 0 else { throw DomainError.invalidDistance }
        guard score.isFinite, score > 0 else { throw DomainError.invalidScore }
        self.id = id; self.normalizedPath = normalizedPath; self.localPath = localPath; self.estimatedDistanceMeters = estimatedDistanceMeters; self.score = score
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(id: values.decode(RouteID.self, forKey: .id), normalizedPath: values.decode(NormalizedPath.self, forKey: .normalizedPath), localPath: values.decode(LocalRoutePath.self, forKey: .localPath), estimatedDistanceMeters: values.decode(Double.self, forKey: .estimatedDistanceMeters), score: values.decode(Double.self, forKey: .score))
    }
    private enum CodingKeys: String, CodingKey { case id, normalizedPath, localPath, estimatedDistanceMeters, score }
}

public struct RouteCapsule: Codable, Equatable, Hashable, Sendable {
    public let version: Int
    public let shapeID: ShapeID
    public let routeID: RouteID
    public let normalizedPath: NormalizedPath
    public let estimatedDistanceMeters: Double
    public init(version: Int = 1, shapeID: ShapeID, routeID: RouteID, normalizedPath: NormalizedPath, estimatedDistanceMeters: Double) throws {
        guard version == 1 else { throw DomainError.unsupportedVersion }
        guard estimatedDistanceMeters.isFinite, estimatedDistanceMeters > 0 else { throw DomainError.invalidDistance }
        self.version = version; self.shapeID = shapeID; self.routeID = routeID; self.normalizedPath = normalizedPath; self.estimatedDistanceMeters = estimatedDistanceMeters
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(version: values.decode(Int.self, forKey: .version), shapeID: values.decode(ShapeID.self, forKey: .shapeID), routeID: values.decode(RouteID.self, forKey: .routeID), normalizedPath: values.decode(NormalizedPath.self, forKey: .normalizedPath), estimatedDistanceMeters: values.decode(Double.self, forKey: .estimatedDistanceMeters))
    }
    private enum CodingKeys: String, CodingKey { case version, shapeID, routeID, normalizedPath, estimatedDistanceMeters }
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


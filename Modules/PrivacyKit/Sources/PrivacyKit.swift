import Foundation

public enum PrivacyMaskError: Error, Equatable, Sendable {
    case invalidCoordinate
    case invalidPolicy
    case routeTooShortToMask
    case invalidPolyline
}

public struct PlannedCoursePoint: Codable, Equatable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) throws {
        guard latitude.isFinite, longitude.isFinite, (-90...90).contains(latitude), (-180...180).contains(longitude) else {
            throw PrivacyMaskError.invalidCoordinate
        }
        self.latitude = latitude
        self.longitude = longitude
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(latitude: values.decode(Double.self, forKey: .latitude), longitude: values.decode(Double.self, forKey: .longitude))
    }

    private enum CodingKeys: String, CodingKey { case latitude, longitude }
}

public struct PlannedCoursePolyline: Codable, Equatable, Hashable, Sendable {
    public let points: [PlannedCoursePoint]

    public init(points: [PlannedCoursePoint]) throws {
        guard (2...2048).contains(points.count) else { throw PrivacyMaskError.invalidPolyline }
        self.points = points
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(points: values.decode([PlannedCoursePoint].self, forKey: .points))
    }

    private enum CodingKeys: String, CodingKey { case points }
}

public struct PrivacyMaskPolicy: Codable, Equatable, Hashable, Sendable {
    public let endpointTrimMeters: Double
    public let coordinateDecimalPlaces: Int

    public init(endpointTrimMeters: Double = 150, coordinateDecimalPlaces: Int = 5) throws {
        guard endpointTrimMeters.isFinite, (50...1000).contains(endpointTrimMeters), (4...6).contains(coordinateDecimalPlaces) else {
            throw PrivacyMaskError.invalidPolicy
        }
        self.endpointTrimMeters = endpointTrimMeters
        self.coordinateDecimalPlaces = coordinateDecimalPlaces
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(endpointTrimMeters: values.decode(Double.self, forKey: .endpointTrimMeters), coordinateDecimalPlaces: values.decode(Int.self, forKey: .coordinateDecimalPlaces))
    }

    private enum CodingKeys: String, CodingKey { case endpointTrimMeters, coordinateDecimalPlaces }
}

/// A revalidated, endpoint-masked planned course. This value is never a workout trace.
public struct MaskedPlannedCourse: Codable, Equatable, Hashable, Sendable {
    public let version: Int
    public let points: [PlannedCoursePoint]
    public let appliedEndpointTrimMeters: Double
    public let coordinateDecimalPlaces: Int

    public init(version: Int = 1, points: [PlannedCoursePoint], appliedEndpointTrimMeters: Double, coordinateDecimalPlaces: Int) throws {
        guard version == 1 else { throw PrivacyMaskError.invalidPolicy }
        _ = try PlannedCoursePolyline(points: points)
        _ = try PrivacyMaskPolicy(endpointTrimMeters: appliedEndpointTrimMeters, coordinateDecimalPlaces: coordinateDecimalPlaces)
        guard !hasZeroLengthOnlyGeometry(points) else { throw PrivacyMaskError.invalidPolyline }
        self.version = version
        self.points = points
        self.appliedEndpointTrimMeters = appliedEndpointTrimMeters
        self.coordinateDecimalPlaces = coordinateDecimalPlaces
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            version: values.decode(Int.self, forKey: .version),
            points: values.decode([PlannedCoursePoint].self, forKey: .points),
            appliedEndpointTrimMeters: values.decode(Double.self, forKey: .appliedEndpointTrimMeters),
            coordinateDecimalPlaces: values.decode(Int.self, forKey: .coordinateDecimalPlaces)
        )
    }

    private enum CodingKeys: String, CodingKey { case version, points, appliedEndpointTrimMeters, coordinateDecimalPlaces }
}

public protocol PlannedCourseMasking: Sendable {
    func mask(_ source: PlannedCoursePolyline, policy: PrivacyMaskPolicy) throws -> MaskedPlannedCourse
}

/// Name retained in the frozen route-stack vocabulary.
public typealias PrivacyMasking = PlannedCourseMasking

public struct PlannedCoursePrivacyMasker: PlannedCourseMasking {
    public init() {}

    public func mask(_ source: PlannedCoursePolyline, policy: PrivacyMaskPolicy) throws -> MaskedPlannedCourse {
        let segments = try nonZeroSegments(source.points)
        guard let total = segments.last?.endDistance, total > policy.endpointTrimMeters * 2 else {
            throw PrivacyMaskError.routeTooShortToMask
        }

        let start = try point(at: policy.endpointTrimMeters, in: segments)
        let end = try point(at: total - policy.endpointTrimMeters, in: segments)
        var retained = [start]
        for (index, point) in source.points.enumerated().dropFirst().dropLast() {
            let distanceAtPoint = cumulativeDistance(toPointAt: index, segments: segments)
            if distanceAtPoint > policy.endpointTrimMeters, distanceAtPoint < total - policy.endpointTrimMeters {
                retained.append(point)
            }
        }
        retained.append(end)

        let factor = pow(10, Double(policy.coordinateDecimalPlaces))
        let rounded = try retained.map {
            try PlannedCoursePoint(latitude: ($0.latitude * factor).rounded() / factor, longitude: ($0.longitude * factor).rounded() / factor)
        }
        guard rounded.count >= 2, !hasZeroLengthOnlyGeometry(rounded) else { throw PrivacyMaskError.routeTooShortToMask }
        return try MaskedPlannedCourse(points: rounded, appliedEndpointTrimMeters: policy.endpointTrimMeters, coordinateDecimalPlaces: policy.coordinateDecimalPlaces)
    }
}

private struct CourseSegment {
    let start: PlannedCoursePoint
    let end: PlannedCoursePoint
    let startDistance: Double
    let endDistance: Double
    let endSourceIndex: Int
}

private func nonZeroSegments(_ points: [PlannedCoursePoint]) throws -> [CourseSegment] {
    var result: [CourseSegment] = []
    var accumulated = 0.0
    for index in points.indices.dropFirst() {
        let length = distance(points[index - 1], points[index])
        guard length.isFinite, length >= 0 else { throw PrivacyMaskError.invalidPolyline }
        guard length > 0.000_001 else { continue }
        result.append(CourseSegment(start: points[index - 1], end: points[index], startDistance: accumulated, endDistance: accumulated + length, endSourceIndex: index))
        accumulated += length
    }
    guard !result.isEmpty else { throw PrivacyMaskError.invalidPolyline }
    return result
}

private func point(at target: Double, in segments: [CourseSegment]) throws -> PlannedCoursePoint {
    guard target.isFinite, let segment = segments.first(where: { target <= $0.endDistance }) else { throw PrivacyMaskError.invalidPolyline }
    let length = segment.endDistance - segment.startDistance
    guard length > 0 else { throw PrivacyMaskError.invalidPolyline }
    let ratio = min(1, max(0, (target - segment.startDistance) / length))
    return try PlannedCoursePoint(
        latitude: segment.start.latitude + (segment.end.latitude - segment.start.latitude) * ratio,
        longitude: segment.start.longitude + (segment.end.longitude - segment.start.longitude) * ratio
    )
}

private func cumulativeDistance(toPointAt sourceIndex: Int, segments: [CourseSegment]) -> Double {
    segments.last(where: { $0.endSourceIndex <= sourceIndex })?.endDistance ?? 0
}

private func hasZeroLengthOnlyGeometry(_ points: [PlannedCoursePoint]) -> Bool {
    zip(points, points.dropFirst()).allSatisfy { distance($0.0, $0.1) <= 0.000_001 }
}

private func distance(_ a: PlannedCoursePoint, _ b: PlannedCoursePoint) -> Double {
    let radius = 6_371_000.0
    let latitudeDelta = (b.latitude - a.latitude) * .pi / 180
    let longitudeDelta = (b.longitude - a.longitude) * .pi / 180
    let value = pow(sin(latitudeDelta / 2), 2)
        + cos(a.latitude * .pi / 180) * cos(b.latitude * .pi / 180) * pow(sin(longitudeDelta / 2), 2)
    return 2 * radius * atan2(sqrt(max(0, value)), sqrt(max(0, 1 - value)))
}

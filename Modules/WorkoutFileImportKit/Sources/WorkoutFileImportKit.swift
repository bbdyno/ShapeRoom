import Foundation
import Domain

public enum WorkoutFileKind: String, Codable, CaseIterable, Sendable { case gpx, fit, tcx, unsupported }
public struct WorkoutFileImportRequest: Equatable, Sendable { public let fileName: String; public let kind: WorkoutFileKind; public let data: Data; public init(fileName: String, kind: WorkoutFileKind, data: Data = Data()) { self.fileName = fileName; self.kind = kind; self.data = data } }
public enum WorkoutFileImportFailure: Error, Equatable, Sendable { case unsupported, corrupt, parserUnavailable, missingRoute }
public struct ParsedWorkoutFile: Equatable, Sendable {
    public let kind: WorkoutFileKind; public let pointCount: Int; public let durationSeconds: Int?; public let localPath: LocalRoutePath?
    public init(kind: WorkoutFileKind, pointCount: Int, durationSeconds: Int?, localPath: LocalRoutePath? = nil) { self.kind = kind; self.pointCount = pointCount; self.durationSeconds = durationSeconds; self.localPath = localPath }
    public var recordedTrace: RecordedWorkoutTrace? { localPath.map(RecordedWorkoutTrace.init(localPath:)) }
}
public enum WorkoutFileImportResult: Equatable, Sendable { case accepted(ParsedWorkoutFile), rejected(WorkoutFileImportFailure) }
public protocol WorkoutFileParsing: Sendable { func parse(_ request: WorkoutFileImportRequest) -> WorkoutFileImportResult }
public protocol WorkoutFileImporting: Sendable { func validate(_ request: WorkoutFileImportRequest) -> WorkoutFileImportResult }
public protocol PlannedRouteGPXExporting: Sendable {
    /// Compatibility entry point; callers must pass the selected planned-route path only.
    func export(_ path: LocalRoutePath) -> Data
    func export(selectedCandidate: RouteCandidate) -> Data
}

public struct ImportedPlannedRoute: Equatable, Sendable {
    public let shapeSpec: ShapeSpec
    public let candidate: RouteCandidate

    public init(shapeSpec: ShapeSpec, candidate: RouteCandidate) {
        self.shapeSpec = shapeSpec
        self.candidate = candidate
    }
}

public enum PlannedRouteFileImportResult: Equatable, Sendable {
    case accepted(ImportedPlannedRoute)
    case rejected(WorkoutFileImportFailure)
}

public protocol PlannedRouteFileImporting: Sendable {
    func importRoute(_ request: WorkoutFileImportRequest) -> PlannedRouteFileImportResult
}

/// Imports a user-authored geographic course as a planned route. This intentionally does not
/// create a recorded workout or completion: the imported coordinates remain the course the user
/// chose to follow and are persisted only through the local RouteProject repository.
public struct LocalPlannedRouteFileImporter: PlannedRouteFileImporting {
    private let workoutImporter = LocalWorkoutFileImporter()

    public init() {}

    public func importRoute(_ request: WorkoutFileImportRequest) -> PlannedRouteFileImportResult {
        switch workoutImporter.validate(request) {
        case .rejected(let failure):
            return .rejected(failure)
        case .accepted(let parsed):
            guard let localPath = parsed.localPath,
                  let normalizedPath = try? normalizedPath(for: localPath),
                  let shapeSpec = try? ShapeSpec(
                    id: ShapeID(),
                    template: nil,
                    origin: .sketch,
                    normalizedPath: normalizedPath
                  ),
                  let candidate = try? RouteCandidate(
                    id: RouteID(),
                    normalizedPath: normalizedPath,
                    localPath: localPath,
                    estimatedDistanceMeters: routeLength(localPath.points),
                    expectedDurationSeconds: max(1, Int((routeLength(localPath.points) / 1.35).rounded())),
                    score: 100
                  ) else {
                return .rejected(.missingRoute)
            }
            return .accepted(ImportedPlannedRoute(shapeSpec: shapeSpec, candidate: candidate))
        }
    }

    private func normalizedPath(for path: LocalRoutePath) throws -> NormalizedPath {
        let points = path.points
        guard let minimumLatitude = points.map(\.latitude).min(),
              let maximumLatitude = points.map(\.latitude).max(),
              !points.isEmpty else {
            throw WorkoutFileImportFailure.missingRoute
        }
        let referenceLatitude = points.reduce(0.0) { $0 + $1.latitude } / Double(points.count)
        let longitudeScale = cos(referenceLatitude * .pi / 180)
        let projectedLongitudes = points.map { $0.longitude * longitudeScale }
        guard let minimumLongitude = projectedLongitudes.min(),
              let maximumLongitude = projectedLongitudes.max() else {
            throw WorkoutFileImportFailure.missingRoute
        }
        let latitudeExtent = maximumLatitude - minimumLatitude
        let longitudeExtent = maximumLongitude - minimumLongitude
        let extent = max(latitudeExtent, longitudeExtent)
        guard extent.isFinite, extent > 0 else { throw WorkoutFileImportFailure.missingRoute }
        let normalized = try zip(points, projectedLongitudes).map { point, projectedLongitude in
            try NormalizedPoint(
                x: 0.04 + 0.92 * (projectedLongitude - minimumLongitude) / extent,
                y: 0.04 + 0.92 * (maximumLatitude - point.latitude) / extent
            )
        }
        return try NormalizedPath(strokes: [try NormalizedStroke(points: normalized)])
    }

    private func routeLength(_ points: [GeographicPoint]) -> Double {
        zip(points, points.dropFirst()).reduce(0) { total, pair in
            let latitudeDelta = (pair.1.latitude - pair.0.latitude) * .pi / 180
            let longitudeDelta = (pair.1.longitude - pair.0.longitude) * .pi / 180
            let firstLatitude = pair.0.latitude * .pi / 180
            let secondLatitude = pair.1.latitude * .pi / 180
            let haversine = sin(latitudeDelta / 2) * sin(latitudeDelta / 2)
                + cos(firstLatitude) * cos(secondLatitude)
                * sin(longitudeDelta / 2) * sin(longitudeDelta / 2)
            return total + 6_371_000 * 2 * atan2(sqrt(haversine), sqrt(max(0, 1 - haversine)))
        }
    }
}

public struct LocalPlannedRouteGPXExporter: PlannedRouteGPXExporting {
    public init() {}
    public func export(_ path: LocalRoutePath) -> Data {
        let points = path.points.map { "<trkpt lat=\"\($0.latitude)\" lon=\"\($0.longitude)\"/>" }.joined()
        return Data("<?xml version=\"1.0\" encoding=\"UTF-8\"?><gpx version=\"1.1\" creator=\"ShapeRoom\"><trk><name>ShapeRoom planned route</name><trkseg>\(points)</trkseg></trk></gpx>".utf8)
    }
    public func export(selectedCandidate: RouteCandidate) -> Data { export(selectedCandidate.localPath) }
}

public struct LocalWorkoutFileImporter: WorkoutFileImporting {
    private let gpx = GPXFileParser(); private let tcx = TCXFileParser(); private let fit = FITFileParser()
    public init() {}
    public func validate(_ request: WorkoutFileImportRequest) -> WorkoutFileImportResult { switch request.kind { case .gpx: gpx.parse(request); case .tcx: tcx.parse(request); case .fit: fit.parse(request); case .unsupported: .rejected(.unsupported) } }
}

public struct GPXFileParser: WorkoutFileParsing {
    public init() {}
    public func parse(_ request: WorkoutFileImportRequest) -> WorkoutFileImportResult { guard request.data.count > 0, let stats = XMLTrackParser(root: "gpx", pointElement: "trkpt", latitudeAttribute: "lat", longitudeAttribute: "lon").parse(request.data), let path = try? LocalRoutePath(points: stats.points) else { return .rejected(.corrupt) }; return .accepted(.init(kind: .gpx, pointCount: stats.pointCount, durationSeconds: stats.durationSeconds, localPath: path)) }
}

public struct TCXFileParser: WorkoutFileParsing {
    public init() {}
    public func parse(_ request: WorkoutFileImportRequest) -> WorkoutFileImportResult { guard request.data.count > 0, let stats = XMLTrackParser(root: "TrainingCenterDatabase", pointElement: "Trackpoint", latitudeAttribute: nil, longitudeAttribute: nil).parse(request.data), let path = try? LocalRoutePath(points: stats.points) else { return .rejected(.corrupt) }; return .accepted(.init(kind: .tcx, pointCount: stats.pointCount, durationSeconds: stats.durationSeconds, localPath: path)) }
}

/// FIT needs a binary profile decoder. This boundary validates the FIT header and rejects corrupt input instead of treating bytes as a route.
public struct FITFileParser: WorkoutFileParsing {
    public init() {}
    public func parse(_ request: WorkoutFileImportRequest) -> WorkoutFileImportResult {
        guard request.data.count >= 12 else { return .rejected(.corrupt) }
        let signature = Data(".FIT".utf8)
        guard request.data.subdata(in: 8..<12) == signature else { return .rejected(.corrupt) }
        return .rejected(.parserUnavailable)
    }
}

private struct XMLTrackStats { let pointCount: Int; let durationSeconds: Int?; let points: [GeographicPoint] }
private final class XMLTrackParser: NSObject, XMLParserDelegate {
    private let root: String; private let pointElement: String; private let latitudeAttribute: String?; private let longitudeAttribute: String?
    private var hasRoot = false; private var pointCount = 0; private var valid = true; private var timestamps: [Date] = []; private var points: [GeographicPoint] = []; private var element = ""; private var text = ""; private var pendingLatitude: Double?; private var pendingLongitude: Double?
    init(root: String, pointElement: String, latitudeAttribute: String?, longitudeAttribute: String?) { self.root = root; self.pointElement = pointElement; self.latitudeAttribute = latitudeAttribute; self.longitudeAttribute = longitudeAttribute }
    func parse(_ data: Data) -> XMLTrackStats? { let parser = XMLParser(data: data); parser.delegate = self; guard parser.parse(), hasRoot, valid, points.count >= 2 else { return nil }; let duration = timestamps.count >= 2 ? Int(timestamps.last!.timeIntervalSince(timestamps.first!)) : nil; return .init(pointCount: pointCount, durationSeconds: duration, points: points) }
    func parser(_: XMLParser, didStartElement elementName: String, namespaceURI _: String?, qualifiedName _: String?, attributes attributeDict: [String : String] = [:]) { element = elementName; text = ""; if elementName == root { hasRoot = true }; if elementName == pointElement { if let latitudeAttribute, let longitudeAttribute { guard let lat = Double(attributeDict[latitudeAttribute] ?? ""), let lon = Double(attributeDict[longitudeAttribute] ?? ""), let point = try? GeographicPoint(latitude: lat, longitude: lon) else { valid = false; return }; pointCount += 1; points.append(point) } else { pendingLatitude = nil; pendingLongitude = nil } } }
    func parser(_: XMLParser, foundCharacters string: String) { text += string }
    func parser(_: XMLParser, didEndElement elementName: String, namespaceURI _: String?, qualifiedName _: String?) { let value = text.trimmingCharacters(in: .whitespacesAndNewlines); if elementName == "LatitudeDegrees" { pendingLatitude = Double(value) }; if elementName == "LongitudeDegrees" { pendingLongitude = Double(value) }; if elementName == "time", let date = ISO8601DateFormatter().date(from: value) { timestamps.append(date) }; if elementName == pointElement, latitudeAttribute == nil { guard let lat = pendingLatitude, let lon = pendingLongitude, let point = try? GeographicPoint(latitude: lat, longitude: lon) else { valid = false; return }; pointCount += 1; points.append(point) } }
}

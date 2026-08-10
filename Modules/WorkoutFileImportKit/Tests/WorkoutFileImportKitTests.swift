import XCTest
@testable import WorkoutFileImportKit
import Domain

final class WorkoutFileImportKitTests: XCTestCase {
    func testUnsupportedAndCorruptFilesAreRejected() {
        XCTAssertEqual(LocalWorkoutFileImporter().validate(.init(fileName: "trace.txt", kind: .unsupported)), .rejected(.unsupported))
        XCTAssertEqual(GPXFileParser().parse(.init(fileName: "a.gpx", kind: .gpx, data: Data("<gpx><trkpt lat=\"91\" lon=\"0\"/></gpx>".utf8))), .rejected(.corrupt))
        XCTAssertEqual(TCXFileParser().parse(.init(fileName: "a.tcx", kind: .tcx, data: Data("<TrainingCenterDatabase><Trackpoint><Position><LatitudeDegrees>0</LatitudeDegrees></Position></Trackpoint></TrainingCenterDatabase>".utf8))), .rejected(.corrupt))
    }

    func testGPXAndTCXAreLocalParseBoundaries() throws {
        let gpx = Data("<gpx><trk><trkseg><trkpt lat=\"37.5\" lon=\"127.0\"/><trkpt lat=\"37.5001\" lon=\"127.0001\"/></trkseg></trk></gpx>".utf8)
        guard case .accepted(let parsedGPX) = GPXFileParser().parse(.init(fileName: "route.gpx", kind: .gpx, data: gpx)) else { return XCTFail("expected GPX") }
        XCTAssertEqual(parsedGPX.recordedTrace?.localPath.points.count, 2)
        let tcx = Data("<TrainingCenterDatabase><Activities><Activity><Lap><Track><Trackpoint><Position><LatitudeDegrees>37.5</LatitudeDegrees><LongitudeDegrees>127</LongitudeDegrees></Position></Trackpoint><Trackpoint><Position><LatitudeDegrees>37.5001</LatitudeDegrees><LongitudeDegrees>127.0001</LongitudeDegrees></Position></Trackpoint></Track></Lap></Activity></Activities></TrainingCenterDatabase>".utf8)
        guard case .accepted(let parsedTCX) = TCXFileParser().parse(.init(fileName: "route.tcx", kind: .tcx, data: tcx)) else { return XCTFail("expected TCX") }
        XCTAssertEqual(parsedTCX.localPath?.points.count, 2)
    }

    func testFITHeaderAndPlannedOnlyExporterBoundary() throws {
        var bytes = Data(repeating: 0, count: 12)
        bytes.replaceSubrange(8..<12, with: Data(".FIT".utf8))
        XCTAssertEqual(FITFileParser().parse(.init(fileName: "a.fit", kind: .fit, data: bytes)), .rejected(.parserUnavailable))
        let normalized = try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 1)])])
        let local = try LocalRoutePath(points: [try GeographicPoint(latitude: 37.5, longitude: 127), try GeographicPoint(latitude: 37.5001, longitude: 127.0001)])
        let candidate = try RouteCandidate(id: RouteID(), normalizedPath: normalized, localPath: local, estimatedDistanceMeters: 20, score: 1)
        let text = try XCTUnwrap(String(data: LocalPlannedRouteGPXExporter().export(selectedCandidate: candidate), encoding: .utf8))
        XCTAssertTrue(text.contains("ShapeRoom planned route"))
        XCTAssertFalse(text.contains("HealthKit"))
    }

    func testGPXCanBecomeAPlannedRouteWithoutBecomingACompletion() throws {
        let data = Data("<gpx><trk><trkseg><trkpt lat=\"37.5\" lon=\"127.0\"/><trkpt lat=\"37.501\" lon=\"127.001\"/><trkpt lat=\"37.5\" lon=\"127.002\"/></trkseg></trk></gpx>".utf8)
        let result = LocalPlannedRouteFileImporter().importRoute(
            WorkoutFileImportRequest(fileName: "my-course.gpx", kind: .gpx, data: data)
        )

        guard case .accepted(let imported) = result else {
            return XCTFail("Expected a planned route")
        }
        XCTAssertNil(imported.shapeSpec.template)
        XCTAssertEqual(imported.shapeSpec.origin, .sketch)
        XCTAssertEqual(imported.candidate.localPath.points.count, 3)
        XCTAssertEqual(imported.candidate.score, 100)
        XCTAssertGreaterThan(imported.candidate.estimatedDistanceMeters, 100)
    }
}

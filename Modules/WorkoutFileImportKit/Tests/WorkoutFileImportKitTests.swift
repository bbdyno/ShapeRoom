import XCTest
@testable import WorkoutFileImportKit

final class WorkoutFileImportKitTests: XCTestCase {
    func testUnsupportedFilesAreRejected() { XCTAssertEqual(LocalWorkoutFileImporter().validate(.init(fileName: "trace.txt", kind: .unsupported)), .rejected(.unsupported)) }
    func testCorruptGPXIsRejected() { XCTAssertEqual(GPXFileParser().parse(.init(fileName: "a.gpx", kind: .gpx, data: Data("<gpx><trkpt lat=\"91\" lon=\"0\"/></gpx>".utf8))), .rejected(.corrupt)) }
    func testFITHeaderIsValidatedBeforeBoundaryRejection() { var bytes = Data(repeating: 0, count: 12); bytes.replaceSubrange(8..<12, with: Data(".FIT".utf8)); XCTAssertEqual(FITFileParser().parse(.init(fileName: "a.fit", kind: .fit, data: bytes)), .rejected(.parserUnavailable)) }
}

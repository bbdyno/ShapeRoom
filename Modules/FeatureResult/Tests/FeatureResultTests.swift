import XCTest
@testable import FeatureResult
import Domain

final class FeatureResultTests: XCTestCase {
    @MainActor
    func testManualEntryIsLocalOnly() async {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("results-\(UUID()).json")
        let model = ResultTimelineViewModel(repository: FileLocalResultTimelineRepository(fileURL: url))
        let entry = await model.append(projectID: RouteProjectID(), distanceMeters: 1_000, durationSeconds: 600, isManual: true)
        XCTAssertEqual(entry?.normalizedArtworkAvailable, false)
        XCTAssertEqual(model.entries.count, 1)
    }
}

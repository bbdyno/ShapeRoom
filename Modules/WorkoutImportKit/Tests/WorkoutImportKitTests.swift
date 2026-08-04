import XCTest
@testable import WorkoutImportKit

final class WorkoutImportKitTests: XCTestCase { func testUnavailableImporterHasNoFallbackWorkoutWrite() async { let value = await UnavailableWorkoutImporter().importWorkout(forRouteID: UUID(), source: .healthKitReadOnly); guard case .failure(let issue) = value else { return XCTFail("Expected unavailable") }; XCTAssertEqual(issue, .unavailable) } }

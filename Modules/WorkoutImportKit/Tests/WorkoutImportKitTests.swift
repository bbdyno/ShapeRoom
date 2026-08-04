import XCTest
@testable import WorkoutImportKit

final class WorkoutImportKitTests: XCTestCase {
    func testUnavailableImporterHasNoFallbackWorkoutWrite() async {
        let value = await UnavailableWorkoutImporter().importWorkout(forRouteID: UUID(), source: .healthKitReadOnly)
        guard case .failure(let issue) = value else { return XCTFail("Expected unavailable") }
        XCTAssertEqual(issue, .unavailable)
        let readiness = await UnavailableWorkoutImporter().authorizationReadiness()
        let requested = await UnavailableWorkoutImporter().requestReadAuthorization()
        XCTAssertEqual(readiness, .unavailable)
        XCTAssertEqual(requested, .unavailable)
    }

    func testDemoImporterRequiresExplicitCommitAndKeepsTraceLocal() async {
        let importer = DemoWorkoutImporter()
        let result = await importer.importWorkout(forRouteID: UUID(), source: .healthKitReadOnly)
        guard case .success(let summary) = result else { return XCTFail("Expected deterministic import") }
        XCTAssertEqual(summary.recordedTrace.localPath, summary.localPath)
        XCTAssertEqual(summary.source, .healthKitReadOnly)
        XCTAssertGreaterThan(summary.localPath.points.count, 1)
    }

    func testDemoFailureMatrixIsDeterministic() async {
        for scenario in [DemoImportScenario.missingRoute, .multipleWorkouts, .duplicate, .permissionDenied] {
            let result = await DemoWorkoutImporter(scenario: scenario).importWorkout(forRouteID: UUID(), source: .healthKitReadOnly)
            guard case .failure = result else { return XCTFail("Expected failure for \(scenario)") }
        }
        let values = await DemoWorkoutImporter(scenario: .multipleWorkouts).candidateWorkouts(forRouteID: UUID(), source: .healthKitReadOnly)
        XCTAssertEqual(values.count, 2)
    }
}

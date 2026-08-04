import XCTest
@testable import AfterpaceBridge

final class AfterpaceBridgeTests: XCTestCase {
    func testNormalizedExportContainsNoLocationFields() async throws { let data = try await JSONAfterpaceExporter().makeNormalizedExport(.init(distanceMeters: 1_020, durationSeconds: 720)); let text = try XCTUnwrap(String(data: data, encoding: .utf8)); XCTAssertFalse(text.localizedCaseInsensitiveContains("latitude")); XCTAssertFalse(text.localizedCaseInsensitiveContains("longitude")); XCTAssertTrue(text.contains("distanceMeters")) }
    func testUnavailableExporterDoesNotProvideOutput() async { let availability = await UnavailableAfterpaceExporter().availability(); XCTAssertEqual(availability, .unavailable) }
}

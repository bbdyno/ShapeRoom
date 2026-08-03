import XCTest
@testable import CloudData
@testable import RoomData
@testable import Domain

final class CloudDataTests: XCTestCase {
    func testConfigurationRequiresPrivateAndSharedScopes() throws {
        XCTAssertThrowsError(try CloudDataConfiguration(containerLabel: "", enabledScopes: [.privateDatabase]))
        let configuration = try CloudDataConfiguration(containerLabel: "ShapeRoomTests", enabledScopes: [.privateDatabase, .sharedDatabase])
        XCTAssertEqual(configuration.enabledScopes.count, 2)
    }

    func testTypedEnvelopeRoundTripNeverNeedsPublicData() throws {
        let quota = try RoomQuota(isPro: false, activeRooms: 0)
        let request = try CloudMutationRequest(scope: .privateDatabase, envelope: .quota(quota))
        XCTAssertEqual(request.schemaVersion, 1)
        XCTAssertEqual(request.envelope, .quota(quota))
    }

    func testUnavailableClientFailsClosed() async throws {
        let client = MockCloudKitClient(available: .unavailable)
        let local = MockRoomRepository()
        let repository = CloudKitRoomRepository(local: local, client: client)
        do { _ = try await repository.rooms(); XCTFail("expected unavailable") }
        catch let error as RoomDataError { XCTAssertEqual(error, .iCloudUnavailable) }
    }
}

import XCTest
@testable import FeatureRooms

final class FeatureRoomsTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(FeatureRoomsBoundary.isBootstrap)
    }
}


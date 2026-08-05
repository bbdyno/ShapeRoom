import XCTest
@testable import FeatureRooms
import Domain
import RoomData

final class FeatureRoomsTests: XCTestCase {
    @MainActor
    func testUnavailableICloudLeavesNoSeededRooms() async {
        let model = RoomsViewModel(experience: UnavailableRoomsExperience())
        await model.load()
        XCTAssertEqual(model.access, .iCloudUnavailable(.retry))
        XCTAssertTrue(model.rooms.isEmpty)
    }
}

private struct UnavailableRoomsExperience: RoomExperienceProviding {
    func accessState() async -> RoomAccessState { .iCloudUnavailable(.retry) }
    func rooms() async throws -> [RoomSummary] { [] }
    func shareableRoutes() async throws -> [RoomShareableRoute] { [] }
    func shareRoute(_ routeID: RouteProjectID, to roomID: RoomID) async throws { throw RoomDataError.iCloudUnavailable }
    func createRoom(title: String) async throws -> RoomSummary { throw RoomDataError.iCloudUnavailable }
    func refresh() async throws { throw RoomDataError.iCloudUnavailable }
}

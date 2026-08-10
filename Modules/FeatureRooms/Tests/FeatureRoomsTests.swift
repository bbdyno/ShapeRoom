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

    @MainActor
    func testRoomDetailActionsReachTheExperienceAndRefreshVisibleState() async throws {
        let roomID = RoomID()
        let memberID = RoomMemberID()
        let resultID = UUID()
        let experience = RecordingRoomExperience(roomID: roomID)
        let model = RoomDetailViewModel(roomID: roomID, experience: experience)

        await model.load()
        await model.publish(RoomShareableResult(id: resultID, distanceMeters: 1_234, completionLabel: "matched"))
        await model.advanceChallenge()
        await model.react(to: "result-1", emoji: .heart)
        await model.report(memberID)
        await model.block(memberID)

        let events = await experience.events
        XCTAssertEqual(
            events,
            [
                .publish(resultID, roomID),
                .advance(roomID),
                .react("result-1", roomID, .heart),
                .report(memberID, roomID, .safety),
                .block(memberID),
            ]
        )
        XCTAssertEqual(model.detail?.id, roomID)
        XCTAssertEqual(model.message, "Member blocked on this device and in your private iCloud data.")
    }
}

private actor RecordingRoomExperience: RoomExperienceProviding {
    enum Event: Equatable {
        case publish(UUID, RoomID)
        case advance(RoomID)
        case react(String, RoomID, RoomReactionEmoji)
        case report(RoomMemberID, RoomID, RoomReportReason)
        case block(RoomMemberID)
    }

    let roomID: RoomID
    var events: [Event] = []

    init(roomID: RoomID) { self.roomID = roomID }

    func accessState() async -> RoomAccessState { .ready }
    func rooms() async throws -> [RoomSummary] { [] }
    func roomDetail(_ roomID: RoomID) async throws -> RoomDetailSnapshot {
        RoomDetailSnapshot(id: roomID, title: "Test room", members: [], challenge: nil)
    }
    func shareableRoutes() async throws -> [RoomShareableRoute] { [] }
    func shareableResults() async throws -> [RoomShareableResult] { [] }
    func shareRoute(_ routeID: RouteProjectID, to roomID: RoomID) async throws {}
    func createRoom(title: String) async throws -> RoomSummary {
        RoomSummary(id: roomID, title: title, memberCount: 1, challengeState: nil)
    }
    func refresh() async throws {}
    func publishResult(_ resultID: UUID, to roomID: RoomID) async throws {
        events.append(.publish(resultID, roomID))
    }
    func advanceChallenge(_ roomID: RoomID) async throws { events.append(.advance(roomID)) }
    func react(to resultID: String, in roomID: RoomID, emoji: RoomReactionEmoji) async throws {
        events.append(.react(resultID, roomID, emoji))
    }
    func report(memberID: RoomMemberID, in roomID: RoomID, reason: RoomReportReason) async throws {
        events.append(.report(memberID, roomID, reason))
    }
    func block(memberID: RoomMemberID) async throws { events.append(.block(memberID)) }
}

private struct UnavailableRoomsExperience: RoomExperienceProviding {
    func accessState() async -> RoomAccessState { .iCloudUnavailable(.retry) }
    func rooms() async throws -> [RoomSummary] { [] }
    func roomDetail(_ roomID: RoomID) async throws -> RoomDetailSnapshot { throw RoomDataError.iCloudUnavailable }
    func shareableRoutes() async throws -> [RoomShareableRoute] { [] }
    func shareRoute(_ routeID: RouteProjectID, to roomID: RoomID) async throws { throw RoomDataError.iCloudUnavailable }
    func createRoom(title: String) async throws -> RoomSummary { throw RoomDataError.iCloudUnavailable }
    func refresh() async throws { throw RoomDataError.iCloudUnavailable }
}

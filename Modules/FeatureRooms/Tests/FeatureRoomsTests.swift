import XCTest
@testable import FeatureRooms
import RoomData
import PurchaseKit
import Domain

@MainActor final class FeatureRoomsTests: XCTestCase {
    func testDemoRoomsArePrivateFixture() async { let model = RoomsViewModel(reminders: NoopReminder()); await model.load(); XCTAssertEqual(model.rooms.count, 1); XCTAssertEqual(model.logs.values.flatMap { $0 }.count, 0) }
    func testReportRequiresConfirmation() async { let model = RoomsViewModel(reminders: NoopReminder()); await model.load(); let roomID = try! XCTUnwrap(model.rooms.first?.id); let memberID = UUID(); model.confirmation = .report(roomID: roomID, memberID: memberID); await model.confirm(); XCTAssertEqual(model.message, "Report submitted locally.") }

    func testReportAndBlockUseExactSelectedMember() async throws {
        let host = try RoomMember(id: RoomMemberID(), role: .host, initials: "H")
        let first = try RoomMember(id: RoomMemberID(), role: .member, initials: "A")
        let selected = try RoomMember(id: RoomMemberID(), role: .member, initials: "B")
        let room = try PrivateRoom(id: RoomID(), title: "Targeted", hostID: host.id, members: [host, first, selected])
        let repository = LocalRoomRepository(rooms: [room])
        let experience = RepositoryRoomExperience(repository: repository)

        try await experience.report(memberID: selected.id.rawValue, roomID: room.id.rawValue)
        try await experience.block(memberID: first.id.rawValue, roomID: room.id.rawValue)

        let selectedReported = await repository.isReported(selected.id)
        let firstReported = await repository.isReported(first.id)
        let firstBlocked = await repository.isBlocked(first.id)
        let selectedBlocked = await repository.isBlocked(selected.id)
        XCTAssertTrue(selectedReported)
        XCTAssertFalse(firstReported)
        XCTAssertTrue(firstBlocked)
        XCTAssertFalse(selectedBlocked)
    }
    func testProWeeklyGuestMissionPersistsAndConsumesOnePass() async throws {
        let repository = RoomRepositoryFactory.localSeeded()
        let defaults = UserDefaults(suiteName: "FeatureRoomsTests.\(UUID().uuidString)")!
        let ledger = ProjectQuotaLedger(defaults: defaults, namespace: "quota")
        let rooms = await repository.rooms()
        let room = try XCTUnwrap(rooms.first)
        let roomID = room.id
        let experience = RepositoryRoomExperience(repository: repository, purchases: ProPurchaseProvider(), identityDefaults: defaults, quotaLedger: ledger, currentMemberID: room.hostID)
        try await experience.scheduleMission(roomID: roomID.rawValue, repeats: true, grantsGuestPass: true)
        let loadedMission = try await repository.challenge(roomID: roomID)
        let mission = try XCTUnwrap(loadedMission)
        XCTAssertEqual(mission.repeatCadence, .weekly)
        XCTAssertEqual(mission.guestRoutePass, .granted)
        let remaining = await ledger.snapshot(state: .pro).guestPassRemaining
        XCTAssertEqual(remaining, 3)
    }
    func testExhaustedGuestPassNeverPersistsScheduledMission() async throws {
        let repository = RoomRepositoryFactory.localSeeded()
        let defaults = UserDefaults(suiteName: "FeatureRoomsTests.\(UUID().uuidString)")!
        let ledger = ProjectQuotaLedger(defaults: defaults, namespace: "quota")
        for _ in 0..<4 { _ = await ledger.consumeAfterSuccessfulPersistence(.guestPassMission, state: .pro, persistenceID: UUID()) }
        let rooms = await repository.rooms(); let room = try XCTUnwrap(rooms.first); let roomID = room.id
        let experience = RepositoryRoomExperience(repository: repository, purchases: ProPurchaseProvider(), identityDefaults: defaults, quotaLedger: ledger, currentMemberID: room.hostID)
        let before = try await repository.challenge(roomID: roomID)
        await XCTAssertThrowsErrorAsync { try await experience.scheduleMission(roomID: roomID.rawValue, repeats: true, grantsGuestPass: true) }
        let after = try await repository.challenge(roomID: roomID)
        XCTAssertEqual(after, before)
    }
    func testNonHostCannotReplaceMissionEvenWhenPro() async throws {
        let repository = RoomRepositoryFactory.localSeeded()
        let rooms = await repository.rooms()
        let room = try XCTUnwrap(rooms.first)
        let defaults = UserDefaults(suiteName: "FeatureRoomsTests.\(UUID().uuidString)")!
        let experience = RepositoryRoomExperience(repository: repository, purchases: ProPurchaseProvider(), identityDefaults: defaults, quotaLedger: ProjectQuotaLedger(defaults: defaults, namespace: "quota"), currentMemberID: RoomMemberID())
        let before = try await repository.challenge(roomID: room.id)

        await XCTAssertThrowsErrorAsync { try await experience.scheduleMission(roomID: room.id.rawValue, repeats: true, grantsGuestPass: false) }

        let after = try await repository.challenge(roomID: room.id)
        XCTAssertEqual(after, before)
    }
    func testSignedOutMemberCannotCreateOrJoinRoom() async throws {
        let repository = LocalRoomRepository()
        let experience = RepositoryRoomExperience(repository: repository, memberSession: SignedOutRoomMemberSession())
        await XCTAssertThrowsErrorAsync { _ = try await experience.createRoom(title: "Blocked") }
        await XCTAssertThrowsErrorAsync { try await experience.joinRoom(code: UUID().uuidString) }
    }
    func testAuthenticatedProfileIDIsStoredOnCreatedRoomMember() async throws {
        let memberID = RoomMemberID()
        let identity = try RoomMemberSessionIdentity(memberID: memberID, profileID: "member-profile-123", initials: "PD")
        let repository = LocalRoomRepository()
        let experience = RepositoryRoomExperience(repository: repository, memberSession: StaticRoomMemberSession(identity: identity))
        _ = try await experience.createRoom(title: "Profile room")
        let createdRooms = await repository.rooms()
        let room = try XCTUnwrap(createdRooms.first)
        XCTAssertEqual(room.hostID, memberID)
        XCTAssertEqual(room.members.first?.profileID, "member-profile-123")
    }

    func testSignedOutSocialActionShowsSignInPrompt() async {
        let model = RoomsViewModel(provider: SignedOutReactionExperience(), reminders: NoopReminder())
        await model.react(to: RoomLogDisplayModel(author: "A", summary: "shape", reactions: [:]), in: RoomDisplayModel(title: "Room", memberCount: 1, activeMission: "Mission"))
        XCTAssertEqual(model.socialAccess, .signInRequired)
        XCTAssertEqual(model.message, "Sign in to create, join, share, and react in private rooms.")
    }
}
private struct NoopReminder: RoomReminderScheduling { func schedule(roomID: UUID, title: String, at date: Date) async throws {}; func cancel(roomID: UUID) async {} }
private struct SignedOutReactionExperience: RoomExperienceProviding {
    func rooms() async -> [RoomDisplayModel] { [] }
    func react(logID: UUID, roomID: UUID) async throws { throw RoomDataError.authenticationRequired }
    func report(memberID: UUID, roomID: UUID) async throws {}
    func block(memberID: UUID, roomID: UUID) async throws {}
}
private struct ProPurchaseProvider: PurchaseProviding {
    func state() async -> PurchaseState { .pro }
    func availableOffers() async -> [ProProductOffer] { [] }
    func beginExplicitProAction(_ action: ProAction) async -> PurchaseState { .pro }
    func purchase(_ product: ProProduct) async -> PurchaseState { .pro }
}

private func XCTAssertThrowsErrorAsync(_ expression: @escaping () async throws -> Void, file: StaticString = #filePath, line: UInt = #line) async {
    do { try await expression(); XCTFail("Expected an error", file: file, line: line) } catch {}
}

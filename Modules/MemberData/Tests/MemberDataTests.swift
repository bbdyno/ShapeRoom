import XCTest
@testable import MemberData

final class MemberDataTests: XCTestCase {
    func testLocalSessionRestoresOnlyAfterProfileExists() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("member-\(UUID().uuidString).json"); defer { try? FileManager.default.removeItem(at: url) }
        let repository = LocalMemberRepository(fileURL: url); let service = MemberSessionService(sessions: repository, profiles: repository)
        let profile = try await service.establish(id: .init(rawValue: "apple.subject"), method: .apple, suggestedName: "Mina")
        let restored = try await service.restore(); XCTAssertEqual(restored, profile); await service.signOut(); let afterSignOut = try await service.restore(); XCTAssertNil(afterSignOut)
    }
    func testDeletionRemovesLocalProfileAndRetainsRequest() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("member-delete-\(UUID().uuidString).json"); defer { try? FileManager.default.removeItem(at: url) }
        let repository = LocalMemberRepository(fileURL: url); let service = MemberSessionService(sessions: repository, profiles: repository)
        let profile = try await service.establish(id: .init(rawValue: "apple.delete"), method: .apple, suggestedName: "Delete Me")
        try await service.requestDeletion(profile)
        let removed = try await repository.profile(for: profile.id)
        let session = await repository.restoreSession()
        let requested = await repository.hasDeletionRequest(for: profile.id)
        XCTAssertNil(removed); XCTAssertNil(session); XCTAssertTrue(requested)
    }
}

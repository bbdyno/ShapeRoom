import XCTest
@testable import MemberData

final class MemberDataTests: XCTestCase {
    func testSkipCreatesCompletedLocalProfile() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("member-profile-\(UUID()).json")
        let service = LocalProfileService(repository: FileLocalProfileRepository(fileURL: url))
        let profile = try await service.skip()
        XCTAssertTrue(profile.onboardingCompleted)
        let reloadedProfile = try await service.load()
        XCTAssertEqual(reloadedProfile, profile)
    }

    func testNicknameValidationAndReset() async throws {
        XCTAssertThrowsError(try LocalUserProfile(nickname: "", avatarStyle: .heart, onboardingCompleted: true))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("member-reset-\(UUID()).json")
        let service = LocalProfileService(repository: FileLocalProfileRepository(fileURL: url))
        _ = try await service.complete(nickname: "Local Runner", avatarStyle: .star, preferredLanguage: .english, visibility: .localOnly)
        try await service.reset()
        let resetProfile = try await service.load()
        XCTAssertNil(resetProfile)
    }
}

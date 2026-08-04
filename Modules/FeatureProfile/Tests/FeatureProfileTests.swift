import XCTest
@testable import FeatureProfile
import MemberData

final class FeatureProfileTests: XCTestCase {
    @MainActor
    func testLocalProfileLoadsWithoutAccountState() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("profile-\(UUID()).json")
        let service = LocalProfileService(repository: FileLocalProfileRepository(fileURL: url))
        _ = try await service.complete(nickname: "Runner", avatarStyle: .heart, preferredLanguage: .device, visibility: .localOnly)
        let model = ProfileViewModel(service: service)
        await model.load()
        XCTAssertEqual(model.profile?.nickname, "Runner")
    }
}

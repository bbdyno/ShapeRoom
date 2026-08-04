import XCTest
@testable import FeatureAccount
@testable import MemberData

@MainActor final class FeatureAccountTests: XCTestCase {
    func testDemoRequiresExplicitEnablement() async { let disabled = ExplicitDemoAccountAuthenticator(enabled: false); do { _ = try await disabled.authenticate(); XCTFail("Expected disabled") } catch let error as MemberDataError { XCTAssertEqual(error, .demoDisabled) } catch { XCTFail("Unexpected error") } }
    func testRestoreRecoversDisplayName() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("account-\(UUID().uuidString).json"); defer { try? FileManager.default.removeItem(at: url) }
        let repository = LocalMemberRepository(fileURL: url); let service = MemberSessionService(sessions: repository, profiles: repository)
        _ = try await service.establish(id: .init(rawValue: "demo.restore"), method: .demo, suggestedName: "Restored Name")
        let model = AccountViewModel(service: service, apple: ExplicitDemoAccountAuthenticator(enabled: true), demo: ExplicitDemoAccountAuthenticator(enabled: true))
        await model.restore()
        XCTAssertEqual(model.displayName, "Restored Name")
    }
}

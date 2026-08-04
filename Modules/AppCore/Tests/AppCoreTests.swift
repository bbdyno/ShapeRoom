import XCTest
@testable import AppCore

@MainActor final class AppCoreTests: XCTestCase {
    func testTabOrderAndReselectClearsRoute() {
        XCTAssertEqual(AppTab.allCases, [.create, .run, .rooms, .profile])
        let coordinator = AppCoordinator(); coordinator.launchDemo(); coordinator.select(.run)
        XCTAssertNil(coordinator.navigation.activeRoute)
    }
    func testModalPriorityKeepsSafetyOverPaywall() { let coordinator = AppCoordinator(); coordinator.present(.paywall); coordinator.present(.safety); coordinator.present(.hint); XCTAssertEqual(coordinator.modal, .safety) }
    func testKoreanAndEnglishLocalizationBoundary() { XCTAssertEqual(SRStrings.text("retry", locale: "en"), "Retry"); XCTAssertEqual(SRStrings.text("retry", locale: "ko"), "다시 시도"); XCTAssertEqual(SRStrings.text("demo.start", locale: "ko"), "데모 시작") }
}

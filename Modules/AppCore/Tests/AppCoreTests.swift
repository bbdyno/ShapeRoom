import XCTest
@testable import AppCore
import Domain

final class AppCoreTests: XCTestCase {
    @MainActor
    func testExactFourTabsAndReselectClearsResultDestination() {
        XCTAssertEqual(AppTab.allCases, [.create, .rooms, .results, .me])
        let coordinator = AppCoordinator()
        coordinator.showLocalResult(UUID())
        XCTAssertEqual(coordinator.navigation.selectedTab, .results)
        coordinator.select(.results)
        XCTAssertNil(coordinator.navigation.resultDestination)
    }

    @MainActor
    func testRunIsIndependentPresentation() {
        let coordinator = AppCoordinator()
        let project = RouteProjectID()
        coordinator.presentRun(for: project, origin: .create)
        XCTAssertEqual(coordinator.runPresentation?.projectID, project)
        XCTAssertEqual(coordinator.navigation.selectedTab, .create)
        coordinator.dismissRun()
        XCTAssertNil(coordinator.runPresentation)
    }

    @MainActor
    func testModalPriorityPrefersSafety() {
        let coordinator = AppCoordinator()
        coordinator.present(.paywall)
        coordinator.present(.safety)
        coordinator.present(.hint)
        XCTAssertEqual(coordinator.modal, .safety)
    }
}

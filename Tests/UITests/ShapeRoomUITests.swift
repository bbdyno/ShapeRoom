import XCTest

final class ShapeRoomUITests: XCTestCase {
    func testCreateIsAvailableAfterLocalOnlyOnboardingAndSavesARoute() {
        let app = launchReadyLocalApp()
        XCTAssertTrue(app.descendants(matching: .any)["tab.create"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.descendants(matching: .any)["account.gate"].exists)

        tap(app.buttons["Generate local preview"], named: "Generate local preview")
        tap(app.buttons["Local route candidate"], named: "Local route candidate")
        let saveLocalRoute = app.buttons["Save local route"]
        for _ in 0..<4 where !saveLocalRoute.isHittable {
            app.swipeUp()
        }
        tap(saveLocalRoute, named: "Save local route")

        XCTAssertTrue(app.descendants(matching: .any)["run.fullscreen"].waitForExistence(timeout: 8))
        tap(app.buttons["Save manual local result"], named: "Save manual local result")
        tap(app.buttons["Continue"], named: "Continue")
        tap(app.buttons["Save local result"], named: "Save local result")
        XCTAssertTrue(app.descendants(matching: .any)["tab.results"].waitForExistence(timeout: 8))
    }

    func testRoomsTabMakesItsICloudOnlyBoundaryVisible() {
        let app = launchReadyLocalApp()
        tap(app.buttons["tab.rooms"], named: "Rooms tab")

        XCTAssertTrue(app.descendants(matching: .any)["tab.rooms"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Private, invitation-only rooms"].exists)
        XCTAssertTrue(app.staticTexts["Rooms need iCloud"].waitForExistence(timeout: 8))
        tap(app.buttons["Continue in Create"], named: "Continue in Create")
        XCTAssertTrue(app.descendants(matching: .any)["tab.create"].waitForExistence(timeout: 8))
    }

    func testResultsTabShowsTheLocalTimelineAndPrivateRecapBoundary() {
        let app = launchReadyLocalApp()
        tap(app.buttons["tab.results"], named: "Results tab")

        XCTAssertTrue(app.descendants(matching: .any)["tab.results"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Local result timeline"].exists)
        XCTAssertTrue(app.staticTexts["Room recap"].exists)
        XCTAssertTrue(app.staticTexts["Results remain on this iPhone unless you explicitly preview a sanitized private-room share."].exists)
    }

    func testMeTabShowsTheLocalProfileWithoutAnAccountGate() {
        let app = launchReadyLocalApp()
        tap(app.buttons["tab.me"], named: "Me tab")

        XCTAssertTrue(app.descendants(matching: .any)["tab.me"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Your local ShapeRoom"].exists)
        XCTAssertTrue(app.staticTexts["There is no ShapeRoom account to sign in to. Your profile is stored on this iPhone."].exists)
        XCTAssertTrue(app.buttons["Compare Free and Pro"].waitForExistence(timeout: 8))
    }

    private func launchReadyLocalApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let onboarding = app.descendants(matching: .any)["onboarding.local"]
        if onboarding.waitForExistence(timeout: 3) {
            tap(app.buttons["Skip for now"], named: "Skip for now")
        }
        XCTAssertTrue(app.buttons["tab.create"].waitForExistence(timeout: 8), "Local onboarding must reach Create without an account sign-in.")
        return app
    }

    private func tap(_ element: XCUIElement, named name: String, timeout: TimeInterval = 8) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Expected \(name) to exist.")
        XCTAssertTrue(element.isHittable, "Expected \(name) to be visible and hittable.")
        element.tap()
    }
}

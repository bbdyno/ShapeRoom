import XCTest

final class ShapeRoomUITests: XCTestCase {
    func testCreateExposesRealShapeInputsAndPlannedRouteImport() {
        let app = launchReadyLocalApp()
        XCTAssertTrue(app.buttons["Create"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.descendants(matching: .any)["account.gate"].exists)

        tap(app.buttons["Change"], named: "Change route source")
        XCTAssertTrue(app.staticTexts["Route source"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Template"].exists)
        XCTAssertTrue(app.buttons["Sketch"].exists)
        XCTAssertTrue(app.buttons["Text prompt"].exists)
        XCTAssertTrue(app.buttons["Multi-line · Pro"].exists)
        tap(app.buttons["Text prompt"], named: "Text prompt source")
        XCTAssertTrue(app.textFields["create.text-shape"].waitForExistence(timeout: 3))
        tap(app.buttons["Done"], named: "Done editing route")
        XCTAssertTrue(app.buttons["create.generate"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["create.import.planned-route"].exists)
    }

    func testRoomsTabMakesItsICloudOnlyBoundaryVisible() {
        let app = launchReadyLocalApp()
        tapTab(app, identifier: "tab.rooms", label: "Rooms")

        XCTAssertTrue(app.descendants(matching: .any)["tab.rooms"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Private, invitation-only rooms"].exists)
        XCTAssertTrue(app.staticTexts["Rooms need iCloud"].waitForExistence(timeout: 8))
        tap(app.buttons["Continue in Create"], named: "Continue in Create")
        XCTAssertTrue(app.descendants(matching: .any)["tab.create"].waitForExistence(timeout: 8))
    }

    func testResultsTabShowsTheLocalTimelineAndPrivateRecapBoundary() {
        let app = launchReadyLocalApp()
        tapTab(app, identifier: "tab.results", label: "Results")

        XCTAssertTrue(app.descendants(matching: .any)["tab.results"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Local result timeline"].exists)
        XCTAssertTrue(app.staticTexts["Results remain on this iPhone unless you explicitly preview a sanitized private-room share."].exists)
    }

    func testMeTabShowsTheLocalProfileWithoutAnAccountGate() {
        let app = launchReadyLocalApp()
        tapTab(app, identifier: "tab.me", label: "Me")

        XCTAssertTrue(app.descendants(matching: .any)["tab.me"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Your local ShapeRoom"].exists)
        XCTAssertTrue(app.staticTexts["There is no ShapeRoom account to sign in to. Your profile is stored on this iPhone."].exists)
        XCTAssertTrue(app.buttons["Compare Free and Pro"].waitForExistence(timeout: 8))
    }

#if DEBUG
    func testDebugProModeUnlocksPaidCreateControlsWithoutAStoreTransaction() {
        let app = launchReadyLocalApp()
        tapTab(app, identifier: "tab.me", label: "Me")

        let toggle = app.buttons["debug.pro-mode.toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 8))
        toggle.tap()
        XCTAssertTrue(app.buttons["Disable Pro test mode"].waitForExistence(timeout: 8))
        app.terminate()

        let proApp = launchReadyLocalApp(debugProMode: true)
        tapTab(proApp, identifier: "tab.me", label: "Me")
        XCTAssertTrue(proApp.buttons["Disable Pro test mode"].waitForExistence(timeout: 8))
        tapTab(proApp, identifier: "tab.create", label: "Create")
        tap(proApp.buttons["create.change-source"], named: "Change route source")
        XCTAssertTrue(proApp.buttons["Multi-line"].waitForExistence(timeout: 8))
        XCTAssertFalse(proApp.buttons["Multi-line · Pro"].exists)
    }
#endif

    private func launchReadyLocalApp(debugProMode: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            debugProMode ? "-ShapeRoomDebugProMode" : "-ShapeRoomDebugProModeOff",
        ]
        app.launchEnvironment["SHAPEROOM_DEBUG_PRO"] = debugProMode ? "1" : "0"
        app.launch()

        let onboarding = app.descendants(matching: .any)["onboarding.local"]
        if onboarding.waitForExistence(timeout: 3) {
            tap(app.buttons["Skip for now"], named: "Skip for now")
        }
        XCTAssertTrue(
            app.buttons["tab.create"].waitForExistence(timeout: 3) || app.buttons["Create"].waitForExistence(timeout: 5),
            "Local onboarding must reach Create without an account sign-in."
        )
        return app
    }

    private func tapTab(_ app: XCUIApplication, identifier: String, label: String) {
        let identified = app.buttons[identifier]
        if identified.waitForExistence(timeout: 2) {
            tap(identified, named: "\(label) tab")
        } else {
            tap(app.buttons[label], named: "\(label) tab")
        }
    }

    private func tap(_ element: XCUIElement, named name: String, timeout: TimeInterval = 8) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Expected \(name) to exist.")
        XCTAssertTrue(element.isHittable, "Expected \(name) to be visible and hittable.")
        element.tap()
    }
}

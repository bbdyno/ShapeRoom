import XCTest

final class ShapeRoomUITests: XCTestCase {
    func testSignedOutLaunchShowsAccountGateWithoutLocationPromptOrMainApp() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-SRResetMemberState", "-SRDisableExternalServices", "YES"]
        app.launch()

        XCTAssertTrue(app.descendants(matching: .any)["account.gate"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["account.apple.signin"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["tab.create"].exists, "Signed-out members must not enter the social app.")
        XCTAssertFalse(app.alerts.firstMatch.exists, "Location permission must not be requested on launch.")
        attachScreenshot(named: "account-gate", from: app)
    }

    func testOfflineDemoTraversesCreateCandidateRouteRunAndResult() {
        continueAfterFailure = false
        let app = launchDemoApp()

        XCTAssertTrue(app.descendants(matching: .any)["tab.create"].waitForExistence(timeout: 8), "Demo account must land on map-first Create.")
        XCTAssertTrue(app.descendants(matching: .any)["create.map"].waitForExistence(timeout: 8), "Create must render a map surface.")
        XCTAssertTrue(app.descendants(matching: .any)["create.location-source"].exists, "Create must expose Current, Search, Center and Pin sources.")
        attachScreenshot(named: "create-map", from: app)
        tapAccessibleElement("create.offline-demo", in: app)
        tapButton("demo.choose", in: app)
        tapAccessibleElement("demo.candidate", in: app)
        tapButton("demo.start", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["run.tracking-method"].waitForExistence(timeout: 8), "Starting Demo must present custom tracking-method cards.")
        tapAccessibleElement("run.method.guideOnly", in: app)
        tapButton("run.method.continue", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["run.guide.map"].waitForExistence(timeout: 8), "Guide Only must render the route on Apple MapKit.")
        XCTAssertTrue(app.staticTexts["demo.event"].waitForExistence(timeout: 8), "Guide Only must enter the active guidance state.")
        tapButton("demo.finish", in: app)
        let confirmation = app.buttons["run.sanitized-confirmation"].firstMatch
        scrollToElement(confirmation, in: app)
        XCTAssertTrue(confirmation.waitForExistence(timeout: 8), "Completion review must require an explicit normalized-share confirmation.")
        confirmation.tap()
        waitForEnabled(app.buttons["run.room-submit"], named: "run.room-submit")
        tapButton("run.room-submit", in: app)
        tapButton("run.reveal-result", in: app)

        XCTAssertTrue(app.staticTexts["result.title"].waitForExistence(timeout: 8), "Finishing Demo must present its result.")
        XCTAssertTrue(app.descendants(matching: .any)["privacy.preview"].exists, "Result must expose its normalized-share privacy state.")
        attachResultScreenshot(from: app)
    }

    func testSeededRoomsExposeMissionCanvasLogsAndRoomActions() {
        continueAfterFailure = false
        let app = launchDemoApp()
        tapButton("tab.dock.rooms", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["tab.rooms"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["room.create"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["room.join"].exists)
        scrollToIdentifier("room.mission", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["room.mission"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["room.canvas-recap"].firstMatch.exists)
        scrollToIdentifier("room.log", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["room.log"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["room.reaction"].firstMatch.exists)
        attachScreenshot(named: "rooms-social-canvas", from: app)
    }

    func testProPolicyUsesCustomFullScreenPlanAndStoreKitOffers() {
        continueAfterFailure = false
        let app = launchDemoApp()
        tapButton("tab.dock.profile", in: app)
        tapButton("pricing.open", in: app, timeout: 8)
        XCTAssertTrue(app.buttons["paywall.dismiss"].waitForExistence(timeout: 8))
        attachScreenshot(named: "paywall-hero", from: app)
        scrollToIdentifier("pricing.plan", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["pricing.plan"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["pricing.purchase"].exists)
        XCTAssertTrue(app.buttons["pricing.restore"].exists)
        app.swipeUp()
        app.swipeUp()
        attachScreenshot(named: "paywall-plans", from: app)
    }

    private func launchDemoApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-SRResetMemberState", "-SRDemoAccount", "-SRDemoFixture", "heart", "-SRDisableExternalServices", "YES"]
        app.launch()
        tapButton("account.demo.signin", in: app, timeout: 8)
        XCTAssertTrue(app.buttons["tab.dock.create"].waitForExistence(timeout: 8))
        return app
    }

    private func tapButton(_ identifier: String, in app: XCUIApplication, timeout: TimeInterval = 5) {
        let target = app.buttons[identifier].firstMatch
        scrollToElement(target, in: app)
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "Expected \(identifier) in the deterministic Demo flow.")
        XCTAssertTrue(target.isHittable, "Expected \(identifier) to be visible and hittable.")
        target.tap()
    }

    private func tapAccessibleElement(_ identifier: String, in app: XCUIApplication, timeout: TimeInterval = 5) {
        let target = app.descendants(matching: .any)[identifier].firstMatch
        scrollToElement(target, in: app)
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "Expected \(identifier) in the deterministic Demo flow.")
        XCTAssertTrue(target.isHittable, "Expected \(identifier) to be visible and hittable.")
        target.tap()
    }

    private func scrollToIdentifier(_ identifier: String, in app: XCUIApplication) {
        scrollToElement(app.descendants(matching: .any)[identifier].firstMatch, in: app)
    }

    private func scrollToElement(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<10 {
            if element.exists && element.isHittable { return }
            app.swipeUp()
        }
    }

    private func waitForEnabled(_ element: XCUIElement, named name: String, timeout: TimeInterval = 5) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: element)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: timeout), .completed, "Expected \(name) to become enabled.")
    }

    private func attachResultScreenshot(from app: XCUIApplication) {
        attachScreenshot(named: "demo-result", from: app)
    }

    private func attachScreenshot(named name: String, from app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

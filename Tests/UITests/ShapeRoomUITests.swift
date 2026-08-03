import XCTest

final class ShapeRoomUITests: XCTestCase {
    func testDemoCreatesCandidateRunsAndShowsPrivacySafeResult() {
        let app = XCUIApplication()
        app.launchArguments = ["-SRDemoFixture", "heart", "-SRDisableExternalServices", "YES"]
        app.launch()
        if app.buttons["onboarding.next"].waitForExistence(timeout: 2) {
            attachScreenshot(named: "onboarding-welcome", from: app)
            for _ in 0..<3 {
                XCTAssertTrue(app.buttons["onboarding.next"].waitForExistence(timeout: 5))
                app.buttons["onboarding.next"].tap()
            }
            XCTAssertTrue(app.buttons["demo.finish"].waitForExistence(timeout: 5))
            app.buttons["demo.finish"].tap()
            for _ in 0..<2 {
                XCTAssertTrue(app.buttons["onboarding.next"].waitForExistence(timeout: 5))
                app.buttons["onboarding.next"].tap()
            }
        }
        XCTAssertTrue(app.staticTexts["tab.create"].waitForExistence(timeout: 5))
        attachScreenshot(named: "create-home", from: app)
        app.buttons["demo.choose"].tap()
        app.buttons["demo.candidate"].tap()
        app.buttons["demo.start"].tap()
        app.buttons["demo.finish"].tap()
        XCTAssertTrue(app.staticTexts["result.title"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["privacy.preview"].exists)
        attachScreenshot(named: "demo-result", from: app)
    }

    private func attachScreenshot(named name: String, from app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

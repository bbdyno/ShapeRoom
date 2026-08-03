import XCTest
@testable import AppCore

final class AppCoreTests: XCTestCase {
    func testBootstrapBoundary() {
        XCTAssertTrue(AppCoreBoundary.isBootstrap)
    }

    func testKoreanAndEnglishLocalizationBoundary() {
        XCTAssertEqual(SRStrings.text("retry", locale: "en"), "Retry")
        XCTAssertEqual(SRStrings.text("retry", locale: "ko"), "다시 시도")
        XCTAssertEqual(SRStrings.text("startDemo", locale: "ko"), "데모 시작")
        XCTAssertEqual(SRStrings.text("demoHeartFixture", locale: "ko"), "하트 · 1.0km · 오프라인 고정 데이터")
    }
}

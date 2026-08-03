import XCTest
@testable import DesignSystem

final class DesignSystemTests: XCTestCase {
    func testFrozenTokenValues() {
        XCTAssertEqual(SRTokens.spacing(.four), 16)
        XCTAssertEqual(SRTokens.spacing(.twelve), 48)
        XCTAssertEqual(SRTokens.size(.hitMinimum), 44)
        XCTAssertEqual(SRTokens.size(.buttonLarge), 56)
        XCTAssertEqual(SRTokens.radius(.card), 16)
        XCTAssertEqual(SRTokens.routeWidth(.candidate), 4)
        XCTAssertEqual(SRTokens.routeWidth(.offRoute, increasedContrast: true), 8)
        XCTAssertEqual(SRTokens.routeDash(.candidate), [8, 6])
        XCTAssertEqual(SRPresentationState.allCases, [.idle, .loading, .empty, .content, .offline, .restricted, .error, .success])
        XCTAssertEqual(SRColorToken.allCases.count, 22)
    }

    func testValidatedDisplayModelsRejectSensitiveOrInvalidValues() throws {
        XCTAssertThrowsError(try SRNormalizedPreviewPoint(x: -0.1, y: 0.5))
        XCTAssertThrowsError(try SRRoutePreviewModel(style: .planned, state: .content, points: [], accessibilitySummary: "Route"))
        XCTAssertThrowsError(try SRQuotaMeterModel(remaining: 2, limit: 1, valueText: "2 of 1"))
        XCTAssertThrowsError(try SRScoreModel(value: 101, label: "Shape score"))
        XCTAssertThrowsError(try SRChallengeCardModel(title: "", shapeSummary: "Heart", timeWindow: "Today", stateLabel: "Active", primaryActionLabel: "Join"))
        let point = try SRNormalizedPreviewPoint(x: 0.2, y: 0.8)
        let preview = try SRRoutePreviewModel(style: .candidate, state: .content, points: [point, point], accessibilitySummary: "Heart route")
        XCTAssertEqual(preview.style, .candidate)
    }

    func testReduceMotionAvoidsRouteAndCameraAnimation() {
        XCTAssertNil(SRTokens.animation(.routeReveal, reduceMotion: true))
        XCTAssertNil(SRTokens.animation(.mapCamera, reduceMotion: true))
        XCTAssertNotNil(SRTokens.animation(.standard, reduceMotion: true))
    }
}

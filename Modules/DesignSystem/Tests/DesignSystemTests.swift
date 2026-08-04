import SwiftUI
import XCTest
@testable import DesignSystem

final class DesignSystemTests: XCTestCase {
    func testFrozenTokenInventoryAndValues() {
        XCTAssertEqual(SRColorToken.allCases.count, 22)
        XCTAssertEqual(SRTypographyToken.allCases.count, 12)
        XCTAssertEqual(SRSpacingToken.allCases.count, 10)
        XCTAssertEqual(SRSizeToken.allCases.count, 10)
        XCTAssertEqual(SRRadiusToken.allCases.count, 5)
        XCTAssertEqual(SRMotionToken.allCases.count, 7)
        XCTAssertEqual(SRRouteStyle.allCases, [.normalized, .planned, .candidate, .visited, .offRoute])
        XCTAssertEqual(SRPresentationState.allCases, [.idle, .loading, .empty, .content, .offline, .restricted, .error, .success])
        XCTAssertEqual(SRComponentState.allCases, [.idle, .pressed, .disabled, .loading, .selected])

        XCTAssertEqual(SRTokens.spacing(.zero), 0)
        XCTAssertEqual(SRTokens.spacing(.four), 16)
        XCTAssertEqual(SRTokens.spacing(.twelve), 48)
        XCTAssertEqual(SRTokens.size(.hitMinimum), 44)
        XCTAssertEqual(SRTokens.size(.buttonRegular), 50)
        XCTAssertEqual(SRTokens.size(.buttonLarge), 56)
        XCTAssertEqual(SRTokens.size(.contentMax), 640)
        XCTAssertEqual(SRTokens.radius(.small), 8)
        XCTAssertEqual(SRTokens.radius(.card), 16)
        XCTAssertEqual(SRTokens.radius(.pill), 999)
        XCTAssertEqual(SRTokens.routeWidth(.planned), 6)
        XCTAssertEqual(SRTokens.routeWidth(.candidate), 4)
        XCTAssertEqual(SRTokens.routeWidth(.offRoute), 5)
        XCTAssertEqual(SRTokens.routeWidth(.offRoute, increasedContrast: true), 8)
        XCTAssertEqual(SRTokens.routeDash(.candidate), [8, 6])
        XCTAssertEqual(SRTokens.routeDash(.offRoute), [3, 5])
        XCTAssertEqual(SRTokens.routeDash(.planned), [])
    }

    func testColorTokensResolveToFrozenLightAndDarkValues() {
        assertColor(SRTokens.colorValue(.backgroundCanvas, scheme: .light), hex: 0xF4F0E6)
        assertColor(SRTokens.colorValue(.backgroundCanvas, scheme: .dark), hex: 0x0C1410)
        assertColor(SRTokens.colorValue(.inkRoute, scheme: .light), hex: 0x163F31)
        assertColor(SRTokens.colorValue(.inkRoute, scheme: .dark), hex: 0xA6EF72)
        assertColor(SRTokens.colorValue(.semanticCritical, scheme: .light), hex: 0xB42318)
        assertColor(SRTokens.colorValue(.semanticCritical, scheme: .dark), hex: 0xFF7B70)
        XCTAssertEqual(SRTokens.colorValue(.scrim, scheme: .light).opacity, 0.322, accuracy: 0.000_1)
        XCTAssertEqual(SRTokens.colorValue(.scrim, scheme: .dark).opacity, 0.541, accuracy: 0.000_1)
    }

    func testValidatedDisplayModelsRejectInvalidValues() throws {
        XCTAssertThrowsError(try SRNormalizedPreviewPoint(x: -0.1, y: 0.5))
        XCTAssertThrowsError(try SRNormalizedPreviewPoint(x: .infinity, y: 0.5))
        XCTAssertThrowsError(try SRRoutePreviewModel(style: .planned, state: .content, points: [], accessibilitySummary: "Route"))
        XCTAssertThrowsError(try SRRoutePreviewModel(style: .planned, state: .content, points: [], accessibilitySummary: ""))
        XCTAssertThrowsError(try SRQuotaMeterModel(remaining: -1, limit: 3, valueText: "-1 of 3"))
        XCTAssertThrowsError(try SRQuotaMeterModel(remaining: 4, limit: 3, valueText: "4 of 3"))
        XCTAssertThrowsError(try SRScoreModel(value: .nan, label: "Shape score"))
        XCTAssertThrowsError(try SRScoreModel(value: 101, label: "Shape score"))
        XCTAssertThrowsError(try SRChallengeCardModel(title: "", shapeSummary: "Heart", timeWindow: "Today", stateLabel: "Active", primaryActionLabel: "Join"))
        XCTAssertThrowsError(try SRStateViewModel(state: .error, title: "Error", message: ""))

        let point = try SRNormalizedPreviewPoint(x: 0.2, y: 0.8)
        let preview = try SRRoutePreviewModel(style: .candidate, state: .content, points: [point, point], accessibilitySummary: "Heart route")
        let unavailableQuota = try SRQuotaMeterModel(remaining: 0, limit: nil, valueText: "Unavailable")
        let score = try SRScoreModel(value: 87, label: "Shape score")

        XCTAssertEqual(preview.style, .candidate)
        XCTAssertNil(unavailableQuota.limit)
        XCTAssertEqual(score.value, 87)
    }

    func testReduceMotionUsesOnlyCrossfadeOrNoAnimation() {
        XCTAssertNil(SRTokens.animation(.routeReveal, reduceMotion: true))
        XCTAssertNil(SRTokens.animation(.mapCamera, reduceMotion: true))
        XCTAssertNotNil(SRTokens.animation(.instant, reduceMotion: true))
        XCTAssertNotNil(SRTokens.animation(.quick, reduceMotion: true))
        XCTAssertNotNil(SRTokens.animation(.standard, reduceMotion: true))
        XCTAssertNotNil(SRTokens.animation(.celebration, reduceMotion: true))
        XCTAssertNotNil(SRTokens.animation(.spring, reduceMotion: true))
    }

    func testComponentVariantsAndAccessibilityInputsCompile() throws {
        let routePoint = try SRNormalizedPreviewPoint(x: 0.15, y: 0.75)
        let routeModel = try SRRoutePreviewModel(
            style: .planned,
            state: .content,
            points: [routePoint, try SRNormalizedPreviewPoint(x: 0.85, y: 0.25)],
            accessibilitySummary: "Planned heart-shaped route"
        )
        let quota = try SRQuotaMeterModel(remaining: 2, limit: 3, valueText: "2 of 3 routes remaining")
        let challenge = try SRChallengeCardModel(
            title: "Weekend heart",
            shapeSummary: "Run a heart-shaped route",
            timeWindow: "Ends Sunday",
            stateLabel: "Active",
            primaryActionLabel: "View route"
        )
        let state = try SRStateViewModel(state: .error, title: "Route unavailable", message: "Try again when you are ready.")
        let score = try SRScoreModel(value: 84, label: "Shape score")

        for style in SRButtonStyle.allCases {
            let button = SRButton(title: "Continue", systemImage: "arrow.right", style: style, size: .regular, isLoading: false, isDisabled: false, accessibilityHint: "Continues to the next step", action: {})
            XCTAssertNotNil(button)
        }

        for size in SRControlSize.allCases {
            let button = SRButton(title: "Continue", systemImage: nil, style: .primary, size: size, isLoading: size == .large, isDisabled: false, accessibilityHint: "Continues to the next step", action: {})
            XCTAssertNotNil(button)
        }

        var views: [AnyView] = [
            AnyView(SRCard(variant: .standard, isTappable: false, accessibilityLabel: "Static project card") { Text("Project") }),
            AnyView(SRCard(variant: .selected, accessibilityLabel: "Selected room", action: {}) { Text("Room") }),
            AnyView(SRCard(variant: .privacy, isTappable: false, accessibilityLabel: "Privacy card") { Text("Only on this iPhone") }),
            AnyView(SRCard(variant: .warning, isTappable: false, accessibilityLabel: "Warning card") { Text("Route needs attention") }),
            AnyView(SRChip(role: .selectable, title: "Heart", systemImage: nil, isSelected: true, isDisabled: false, accessibilityHint: "Selected route shape", action: {})),
            AnyView(SRChip(role: .action, title: "Browse templates", systemImage: nil, isSelected: false, isDisabled: false, accessibilityHint: "Opens templates", action: {})),
            AnyView(SRChip(role: .selectable, title: "Disabled", systemImage: "lock", isSelected: false, isDisabled: true, accessibilityHint: "Unavailable", action: {})),
            AnyView(SRQuotaMeter(model: quota, state: .content, accessibilityLabel: "Route quota", accessibilityHint: "Two routes remain")),
            AnyView(SRQuotaMeter(model: quota, state: .restricted, accessibilityLabel: "Route quota unavailable", accessibilityHint: "Quota is unavailable")),
            AnyView(SRRoutePreview(model: routeModel)),
            AnyView(SRRoomAvatar(kind: .initials, initials: "SR", localImage: nil, size: .avatarRegular, accessibilityLabel: "Room initials SR")),
            AnyView(SRRoomAvatar(kind: .localImage, initials: "", localImage: Image(systemName: "person.fill"), size: .avatarRegular, accessibilityLabel: "Local room avatar")),
            AnyView(SRRoomAvatar(kind: .placeholder, initials: "", localImage: nil, size: .avatarRegular, accessibilityLabel: "Room avatar unavailable")),
            AnyView(SRRoomAvatar(kind: .blocked, initials: "", localImage: nil, size: .avatarRegular, accessibilityLabel: "Room avatar blocked")),
            AnyView(SRChallengeCard(model: challenge, accessibilityLabel: "Weekend heart challenge", action: {})),
            AnyView(SRStateView(model: state, retryTitle: "Try again", retryAction: {})),
            AnyView(SRPrivacyLabel(kind: .localOnly, title: "Only on this iPhone", message: "Your route stays local.", accessibilityHint: "Privacy information")),
            AnyView(SRPrivacyLabel(kind: .normalizedShare, title: "Normalized sharing", message: "Only normalized shape data is shared.", accessibilityHint: "Privacy information")),
            AnyView(SRPrivacyLabel(kind: .permissionPrimer, title: "Location permission", message: "Location is used while you run.", accessibilityHint: "Permission information")),
            AnyView(SRScoreView(model: score, accessibilityLabel: "Shape score", accessibilityHint: "Score out of 100"))
        ]

        for kind in SRBadgeKind.allCases {
            views.append(AnyView(SRBadge(kind: kind, title: kind.rawValue, accessibilityLabel: "\(kind.rawValue) badge")))
        }

        for style in SRRouteStyle.allCases {
            let contentModel = try SRRoutePreviewModel(
                style: style,
                state: .content,
                points: [routePoint, try SRNormalizedPreviewPoint(x: 0.85, y: 0.25)],
                accessibilitySummary: "\(style.rawValue) route"
            )
            views.append(AnyView(SRRoutePreview(model: contentModel)))
        }

        for routeState in [SRPresentationState.empty, .loading, .error, .offline, .restricted] {
            let stateModel = try SRRoutePreviewModel(style: .planned, state: routeState, points: [], accessibilitySummary: "Route \(routeState.rawValue)")
            views.append(AnyView(SRRoutePreview(model: stateModel)))
        }

        for stateKind in [SRPresentationState.loading, .empty, .offline, .restricted, .error, .success] {
            let stateModel = try SRStateViewModel(state: stateKind, title: stateKind.rawValue, message: "Explicit \(stateKind.rawValue) message")
            views.append(AnyView(SRStateView(model: stateModel, retryTitle: stateKind == .error ? "Try again" : nil, retryAction: stateKind == .error ? {} : nil)))
        }

        XCTAssertGreaterThanOrEqual(views.count, 36)
    }

    func testPublicModelsRemainSendable() throws {
        assertSendable(SRRoutePreviewModel.self)
        assertSendable(SRQuotaMeterModel.self)
        assertSendable(SRChallengeCardModel.self)
        assertSendable(SRScoreModel.self)
        assertSendable(SRStateViewModel.self)
    }

    private func assertColor(_ color: SRColorValue, hex: UInt32, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(color.red, Double((hex >> 16) & 0xFF) / 255, accuracy: 0.000_1, file: file, line: line)
        XCTAssertEqual(color.green, Double((hex >> 8) & 0xFF) / 255, accuracy: 0.000_1, file: file, line: line)
        XCTAssertEqual(color.blue, Double(hex & 0xFF) / 255, accuracy: 0.000_1, file: file, line: line)
    }

    private func assertSendable<Value: Sendable>(_ value: Value.Type) {}
}

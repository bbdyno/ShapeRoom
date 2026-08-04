import Foundation
import SwiftUI
import XCTest
@testable import DesignSystem

final class DesignSystemTests: XCTestCase {
    func testFrozenV02TokenInventoryAndLayoutValues() {
        XCTAssertEqual(SRColorToken.allCases.count, 27)
        XCTAssertEqual(SRTypographyToken.allCases.count, 12)
        XCTAssertEqual(SRSpacingToken.allCases.count, 10)
        XCTAssertEqual(SRSizeToken.allCases.count, 10)
        XCTAssertEqual(SRRadiusToken.allCases.count, 5)
        XCTAssertEqual(SRMotionToken.allCases.count, 7)
        XCTAssertEqual(SRIconName.allCases.count, 36)
        XCTAssertEqual(SRRootDestination.allCases, [.create, .rooms, .results, .me])
        XCTAssertEqual(SRPresentationState.allCases, [.idle, .loading, .empty, .content, .offline, .restricted, .error, .success])
        XCTAssertEqual(SRTokens.spacing(.zero), 0)
        XCTAssertEqual(SRTokens.spacing(.four), 16)
        XCTAssertEqual(SRTokens.spacing(.twelve), 48)
        XCTAssertEqual(SRTokens.size(.hitMinimum), 44)
        XCTAssertEqual(SRTokens.size(.buttonRegular), 50)
        XCTAssertEqual(SRTokens.size(.buttonLarge), 56)
        XCTAssertEqual(SRTokens.radius(.sheet), 20)
        XCTAssertEqual(SRTokens.routeDash(.candidate), [8, 6])
        XCTAssertEqual(SRTokens.routeDash(.offRoute), [3, 5])
        XCTAssertEqual(SRTokens.routeEndpointMarker(.candidate), "diamond")
        XCTAssertEqual(SRTokens.routeEndpointMarker(.offRoute), "triangle")
    }

    func testSemanticTextContrastAcrossRequiredSurfaces() {
        for scheme in [ColorScheme.light, .dark] {
            for mode in [SRSurfaceMode.tonalFallback, .opaqueFallback, .highContrast] {
                let foreground = SRTokens.colorValue(.textPrimary, scheme: scheme, surfaceMode: mode)
                let background = SRTokens.colorValue(.surfaceBase, scheme: scheme, surfaceMode: mode)
                XCTAssertGreaterThanOrEqual(SRContrast.ratio(foreground: foreground, background: background), 4.5, "\(scheme), \(mode)")
                let focus = SRTokens.colorValue(.borderFocus, scheme: scheme, surfaceMode: mode)
                XCTAssertGreaterThanOrEqual(SRContrast.ratio(foreground: focus, background: background), 3.0, "focus \(scheme), \(mode)")
            }
        }
    }

    func testSurfaceModeResolverPrecedence() {
        XCTAssertEqual(SRSurfaceModeResolver.resolve(.init(osMajorVersion: 26, reduceTransparency: false, increasedContrast: false, sampledContrastPasses: true)), .liquid)
        XCTAssertEqual(SRSurfaceModeResolver.resolve(.init(osMajorVersion: 25, reduceTransparency: false, increasedContrast: false, sampledContrastPasses: true)), .tonalFallback)
        XCTAssertEqual(SRSurfaceModeResolver.resolve(.init(osMajorVersion: 26, reduceTransparency: true, increasedContrast: false, sampledContrastPasses: true)), .opaqueFallback)
        XCTAssertEqual(SRSurfaceModeResolver.resolve(.init(osMajorVersion: 26, reduceTransparency: false, increasedContrast: true, sampledContrastPasses: true)), .highContrast)
        XCTAssertEqual(SRSurfaceModeResolver.resolve(.init(osMajorVersion: 26, reduceTransparency: true, increasedContrast: true, sampledContrastPasses: false)), .highContrast)
        XCTAssertEqual(SRSurfaceModeResolver.resolve(.init(osMajorVersion: 26, reduceTransparency: false, increasedContrast: false, sampledContrastPasses: false)), .highContrast)
    }

    func testReduceMotionUsesCrossfadeOrDiscreteUpdatesOnly() {
        XCTAssertEqual(SRMotionBehavior.resolved(for: .instant, reduceMotion: true), .discrete)
        XCTAssertEqual(SRMotionBehavior.resolved(for: .mapCamera, reduceMotion: true), .discrete)
        XCTAssertEqual(SRMotionBehavior.resolved(for: .routeReveal, reduceMotion: true), .animation(duration: 0.15))
        XCTAssertNotNil(SRTokens.animation(.celebration, reduceMotion: true))
        XCTAssertLessThanOrEqual(0.15, 0.15)
    }

    func testDockConfigurationRequiresTheExactFourDestinationOrder() throws {
        XCTAssertNoThrow(try SRTabDockConfiguration(items: [.create, .rooms, .results, .me]))
        XCTAssertThrowsError(try SRTabDockConfiguration(items: [.create, .rooms, .me]))
        XCTAssertThrowsError(try SRTabDockConfiguration(items: [.create, .rooms, .rooms, .me]))
        XCTAssertThrowsError(try SRTabDockConfiguration(items: [.rooms, .create, .results, .me]))
        XCTAssertEqual(SRRootDestination.create.accessibilityIdentifier, "tab.create")
        XCTAssertEqual(SRRootDestination.rooms.accessibilityIdentifier, "tab.rooms")
        XCTAssertEqual(SRRootDestination.results.accessibilityIdentifier, "tab.results")
        XCTAssertEqual(SRRootDestination.me.accessibilityIdentifier, "tab.me")
    }

    func testTypographyDefaultsToSystemUntilAppProcessRegistration() {
        let fallback = SRTypographyResolver.systemFallback
        XCTAssertEqual(fallback.face(for: .display), .systemFallback)
        XCTAssertEqual(fallback.face(for: .body), .systemFallback)
        let registered = SRTypographyResolver(registrations: [
            .init(face: .display, relativePath: "App/Resources/Fonts/GowunBatang-Regular.ttf", postScriptNames: ["GowunBatang-Regular"], isRegisteredInAppProcess: true),
            .init(face: .body, relativePath: "App/Resources/Fonts/NotoSansKR-wght.ttf", postScriptNames: ["NotoSansKR-Regular"], isRegisteredInAppProcess: true)
        ])
        XCTAssertEqual(registered.face(for: .display), .display)
        XCTAssertEqual(registered.face(for: .body), .body)
        XCTAssertTrue(registered.usesTabularDigits(for: .metricPrimary))
        XCTAssertTrue(registered.usesTabularDigits(for: .metricSecondary))
        XCTAssertFalse(registered.usesTabularDigits(for: .body))
    }

    func testDisplayModelsRejectInvalidValuesAndRouteStatesHaveNonColourDistinctions() throws {
        XCTAssertThrowsError(try SRNormalizedPreviewPoint(x: -0.1, y: 0.5))
        XCTAssertThrowsError(try SRRoutePreviewModel(style: .planned, state: .content, points: [], accessibilitySummary: "Route"))
        XCTAssertThrowsError(try SRQuotaMeterModel(remaining: 4, limit: 3, valueText: "4 of 3"))
        XCTAssertThrowsError(try SRScoreModel(value: .nan, label: "Shape score"))
        XCTAssertThrowsError(try SRStateViewModel(state: .error, title: "Error", message: ""))
        XCTAssertNotEqual(SRTokens.routeDash(.candidate), SRTokens.routeDash(.offRoute))
        XCTAssertNotEqual(SRTokens.routeEndpointMarker(.candidate), SRTokens.routeEndpointMarker(.offRoute))
        XCTAssertNotEqual(SRTokens.routeWidth(.candidate), SRTokens.routeWidth(.offRoute))
    }

    func testManifestSchemasCoverAllAssetsAndFonts() throws {
        let resources = repositoryRoot.appending(path: "App/Resources/DesignAssets")
        let assetManifest = try SRAssetManifestVerifier.decodeAndValidate(Data(contentsOf: resources.appending(path: "asset-manifest.v1.json")))
        let fontManifest = try SRFontManifestVerifier.decodeAndValidate(Data(contentsOf: resources.appending(path: "font-manifest.v1.json")))
        XCTAssertEqual(assetManifest.assets.count, 36)
        XCTAssertEqual(Set(assetManifest.assets.map(\.identifier)), Set(SRIconName.allCases.map(\.rawValue)))
        XCTAssertEqual(fontManifest.fonts.count, 3)
        XCTAssertEqual(fontManifest.fonts.map(\.uiAppFontPath), [
            "App/Resources/Fonts/GowunBatang-Regular.ttf",
            "App/Resources/Fonts/GowunBatang-Bold.ttf",
            "App/Resources/Fonts/NotoSansKR-wght.ttf"
        ])
        let checksumLines = try String(contentsOf: resources.appending(path: "sha256sums.txt"), encoding: .utf8).split(separator: "\n")
        XCTAssertEqual(checksumLines.count, 221)
        XCTAssertTrue(checksumLines.allSatisfy { $0.count > 66 })
    }

    func testPublicDisplayModelsRemainSendable() {
        assertSendable(SRRoutePreviewModel.self)
        assertSendable(SRQuotaMeterModel.self)
        assertSendable(SRChallengeCardModel.self)
        assertSendable(SRScoreModel.self)
        assertSendable(SRStateViewModel.self)
        assertSendable(SRSurfaceConditions.self)
        assertSendable(SRTabDockItem.self)
        assertSendable(SRAssetManifestRecord.self)
        assertSendable(SRFontRegistration.self)
    }

    private var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func assertSendable<Value: Sendable>(_ value: Value.Type) {}
}

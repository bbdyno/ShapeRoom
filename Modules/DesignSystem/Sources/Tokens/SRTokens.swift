import Foundation
import SwiftUI

/// An RGBA value kept independent of a rendering context for deterministic tests.
public struct SRColorValue: Equatable, Hashable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let opacity: Double

    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }

    public var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

/// v0.2 semantic colour names. Raw values are the stable design-token names.
public enum SRColorToken: String, CaseIterable, Sendable {
    case backgroundCanvas = "background.canvas"
    case backgroundMapControl = "background.mapControl"
    case surfaceBase = "surface.base"
    case surfaceRaised = "surface.raised"
    case surfacePrivacy = "surface.privacy"
    case surfaceLiquid = "surface.liquid"
    case surfaceOpaqueFallback = "surface.opaqueFallback"
    case textPrimary = "text.primary"
    case textSecondary = "text.secondary"
    case textTertiary = "text.tertiary"
    case textInverse = "text.inverse"
    case routePrimary = "route.primary"
    case routeAlternative = "route.alternative"
    case routeVisited = "route.visited"
    case routeOffRoute = "route.offRoute"
    case statusSuccess = "status.success"
    case statusWarning = "status.warning"
    case statusCritical = "status.critical"
    case statusInfo = "status.info"
    case statusLocked = "status.locked"
    case statusReveal = "status.reveal"
    case statusQuota = "status.quota"
    case borderSubtle = "border.subtle"
    case borderStrong = "border.strong"
    case borderFocus = "border.focus"
    case borderHighContrast = "border.highContrast"
    case scrim = "scrim"

    // v0.1 compatibility aliases. They contain no visual values of their own.
    @available(*, deprecated, renamed: "surfaceBase") public static let surfacePrimary = SRColorToken.surfaceBase
    @available(*, deprecated, renamed: "surfaceRaised") public static let surfaceSecondary = SRColorToken.surfaceRaised
    @available(*, deprecated, renamed: "surfaceRaised") public static let surfaceElevated = SRColorToken.surfaceRaised
    @available(*, deprecated, renamed: "routePrimary") public static let inkRoute = SRColorToken.routePrimary
    @available(*, deprecated, renamed: "routePrimary") public static let inkRoutePressed = SRColorToken.routePrimary
    @available(*, deprecated, renamed: "routeAlternative") public static let inkRouteSecondary = SRColorToken.routeAlternative
    @available(*, deprecated, renamed: "routeVisited") public static let inkRouteVisited = SRColorToken.routeVisited
    @available(*, deprecated, renamed: "statusSuccess") public static let semanticSuccess = SRColorToken.statusSuccess
    @available(*, deprecated, renamed: "statusWarning") public static let semanticWarning = SRColorToken.statusWarning
    @available(*, deprecated, renamed: "statusCritical") public static let semanticCritical = SRColorToken.statusCritical
    @available(*, deprecated, renamed: "statusInfo") public static let semanticInfo = SRColorToken.statusInfo
    @available(*, deprecated, renamed: "borderFocus") public static let focus = SRColorToken.borderFocus
}

public enum SRTypographyToken: String, CaseIterable, Sendable {
    case display, title1, title2, title3, body, bodyEmphasis, callout, caption, metricPrimary, metricSecondary, button, badge
}

public enum SRSpacingToken: String, CaseIterable, Sendable {
    case zero = "space.0", one = "space.1", two = "space.2", three = "space.3", four = "space.4", five = "space.5", six = "space.6", eight = "space.8", ten = "space.10", twelve = "space.12"
}

public enum SRSizeToken: String, CaseIterable, Sendable {
    case hitMinimum = "size.hitMinimum"
    case buttonRegular = "size.button.regular"
    case buttonLarge = "size.button.large"
    case iconSmall = "size.icon.small"
    case iconRegular = "size.icon.regular"
    case iconLarge = "size.icon.large"
    case avatarSmall = "size.avatar.small"
    case avatarRegular = "size.avatar.regular"
    case avatarLarge = "size.avatar.large"
    case contentMax = "size.contentMax"
}

public enum SRRadiusToken: String, CaseIterable, Sendable {
    case small = "radius.small", control = "radius.control", card = "radius.card", sheet = "radius.sheet", pill = "radius.pill"

    @available(*, deprecated, renamed: "sheet") public static let sheetSection = SRRadiusToken.sheet
}

public enum SRMotionToken: String, CaseIterable, Sendable {
    case instant, quick, standard, routeReveal, mapCamera, celebration, spring
}

public enum SRRouteStyle: String, CaseIterable, Sendable { case normalized, planned, candidate, visited, offRoute }
public enum SRBadgeKind: String, CaseIterable, Sendable { case demo, pro, privacy, offline, status, reveal, locked }
public enum SRButtonStyle: String, CaseIterable, Sendable { case primary, secondary, tertiary, destructive }
public enum SRControlSize: String, CaseIterable, Sendable { case regular, large }
public enum SRComponentState: String, CaseIterable, Sendable { case idle, pressed, disabled, loading, selected }
public enum SRPresentationState: String, CaseIterable, Sendable { case idle, loading, empty, content, offline, restricted, error, success }
public enum SRPrivacyKind: String, CaseIterable, Sendable { case localOnly, normalizedShare, permissionPrimer }
public enum SRCardVariant: String, CaseIterable, Sendable { case standard, selected, privacy, warning, room, route, result }
public enum SRChipRole: String, CaseIterable, Sendable { case selectable, action }
public enum SRAvatarKind: String, CaseIterable, Sendable { case initials, localImage, placeholder, blocked }

public enum SRDesignSystemError: Error, Equatable, Sendable {
    case invalidDisplayValue
    case invalidDockItems
    case unknownAsset
    case malformedManifest
    case resourceVerificationFailed
}

public struct SRNormalizedPreviewPoint: Equatable, Hashable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) throws {
        guard x.isFinite, y.isFinite, (0...1).contains(x), (0...1).contains(y) else {
            throw SRDesignSystemError.invalidDisplayValue
        }
        self.x = x
        self.y = y
    }
}

/// Display-only route data. Its normalized points are not persisted or exposed to accessibility.
public struct SRRoutePreviewModel: Equatable, Sendable {
    public let style: SRRouteStyle
    public let state: SRPresentationState
    public let points: [SRNormalizedPreviewPoint]
    public let accessibilitySummary: String

    public init(style: SRRouteStyle, state: SRPresentationState, points: [SRNormalizedPreviewPoint], accessibilitySummary: String) throws {
        guard !accessibilitySummary.isEmpty, (state == .content ? points.count >= 2 : true) else {
            throw SRDesignSystemError.invalidDisplayValue
        }
        self.style = style
        self.state = state
        self.points = points
        self.accessibilitySummary = accessibilitySummary
    }
}

public struct SRQuotaMeterModel: Equatable, Sendable {
    public let remaining: Int
    public let limit: Int?
    public let valueText: String

    public init(remaining: Int, limit: Int?, valueText: String) throws {
        guard remaining >= 0, !valueText.isEmpty, limit.map({ $0 >= 0 && remaining <= $0 }) ?? true else {
            throw SRDesignSystemError.invalidDisplayValue
        }
        self.remaining = remaining
        self.limit = limit
        self.valueText = valueText
    }
}

public struct SRChallengeCardModel: Equatable, Sendable {
    public let title: String
    public let shapeSummary: String
    public let timeWindow: String
    public let stateLabel: String
    public let primaryActionLabel: String

    public init(title: String, shapeSummary: String, timeWindow: String, stateLabel: String, primaryActionLabel: String) throws {
        guard !title.isEmpty, !shapeSummary.isEmpty, !timeWindow.isEmpty, !stateLabel.isEmpty, !primaryActionLabel.isEmpty else {
            throw SRDesignSystemError.invalidDisplayValue
        }
        self.title = title
        self.shapeSummary = shapeSummary
        self.timeWindow = timeWindow
        self.stateLabel = stateLabel
        self.primaryActionLabel = primaryActionLabel
    }
}

public struct SRScoreModel: Equatable, Sendable {
    public let value: Double
    public let label: String

    public init(value: Double, label: String) throws {
        guard value.isFinite, (0...100).contains(value), !label.isEmpty else {
            throw SRDesignSystemError.invalidDisplayValue
        }
        self.value = value
        self.label = label
    }
}

public struct SRStateViewModel: Equatable, Sendable {
    public let state: SRPresentationState
    public let title: String
    public let message: String

    public init(state: SRPresentationState, title: String, message: String) throws {
        guard !title.isEmpty, !message.isEmpty else {
            throw SRDesignSystemError.invalidDisplayValue
        }
        self.state = state
        self.title = title
        self.message = message
    }
}

public enum SRContrast {
    public static func ratio(foreground: SRColorValue, background: SRColorValue) -> Double {
        let foregroundLuminance = luminance(foreground)
        let backgroundLuminance = luminance(background)
        return (max(foregroundLuminance, backgroundLuminance) + 0.05) / (min(foregroundLuminance, backgroundLuminance) + 0.05)
    }

    private static func luminance(_ value: SRColorValue) -> Double {
        func linear(_ component: Double) -> Double {
            component <= 0.03928 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(value.red) + 0.7152 * linear(value.green) + 0.0722 * linear(value.blue)
    }
}

public enum SRTokens {
    public static func color(_ token: SRColorToken, scheme: ColorScheme, surfaceMode: SRSurfaceMode = .tonalFallback) -> Color {
        colorValue(token, scheme: scheme, surfaceMode: surfaceMode).color
    }

    public static func colorValue(_ token: SRColorToken, scheme: ColorScheme, surfaceMode: SRSurfaceMode = .tonalFallback) -> SRColorValue {
        let dark = scheme == .dark
        if surfaceMode == .highContrast {
            return highContrastColor(token, dark: dark)
        }

        switch token {
        case .backgroundCanvas: return hex(dark ? 0x0C1410 : 0xF4F0E6)
        case .backgroundMapControl: return hex(dark ? 0x16211B : 0xFFFCF5)
        case .surfaceBase: return hex(dark ? 0x16211B : 0xFFFCF7)
        case .surfaceRaised: return hex(dark ? 0x213027 : 0xEAEBDD)
        case .surfacePrivacy: return hex(dark ? 0x183123 : 0xE7F2E5)
        case .surfaceLiquid: return hex(dark ? 0x203329 : 0xF4F3E9, opacity: 0.82)
        case .surfaceOpaqueFallback: return hex(dark ? 0x14231A : 0xFFFDF7)
        case .textPrimary: return hex(dark ? 0xF4F4E9 : 0x142119)
        case .textSecondary: return hex(dark ? 0xD0D8D1 : 0x4C5B52)
        case .textTertiary: return hex(dark ? 0xAAB7AD : 0x647168)
        case .textInverse: return hex(dark ? 0x102018 : 0xFFFFFF)
        case .routePrimary: return hex(dark ? 0xA6EF72 : 0x163F31)
        case .routeAlternative: return hex(dark ? 0xB2F57B : 0x4E7A20)
        case .routeVisited: return hex(dark ? 0xFF9F95 : 0xB74133)
        case .routeOffRoute: return hex(dark ? 0xFFC66D : 0x8C4F00)
        case .statusSuccess: return hex(dark ? 0x63E49B : 0x116A3B)
        case .statusWarning: return hex(dark ? 0xFFC66D : 0x8C4F00)
        case .statusCritical: return hex(dark ? 0xFF948B : 0x9F1D16)
        case .statusInfo: return hex(dark ? 0x91C5FF : 0x1F5596)
        case .statusLocked: return hex(dark ? 0xC4B9FF : 0x5941A9)
        case .statusReveal: return hex(dark ? 0xFFB7AF : 0xA8324A)
        case .statusQuota: return hex(dark ? 0xECD681 : 0x705B00)
        case .borderSubtle: return hex(dark ? 0x415248 : 0xCED3C7)
        case .borderStrong: return hex(dark ? 0xA8B9AD : 0x64766B)
        case .borderFocus: return hex(dark ? 0xD1FFA6 : 0x174D37)
        case .borderHighContrast: return hex(dark ? 0xFFFFFF : 0x000000)
        case .scrim: return hex(0x000000, opacity: dark ? 0.58 : 0.36)
        }
    }

    public static func font(_ token: SRTypographyToken, resolver: SRTypographyResolver = .systemFallback) -> Font {
        resolver.font(for: token)
    }

    public static func spacing(_ token: SRSpacingToken) -> CGFloat {
        switch token {
        case .zero: return 0
        case .one: return 4
        case .two: return 8
        case .three: return 12
        case .four: return 16
        case .five: return 20
        case .six: return 24
        case .eight: return 32
        case .ten: return 40
        case .twelve: return 48
        }
    }

    public static func size(_ token: SRSizeToken) -> CGFloat {
        switch token {
        case .hitMinimum: return 44
        case .buttonRegular: return 50
        case .buttonLarge: return 56
        case .iconSmall: return 16
        case .iconRegular: return 20
        case .iconLarge: return 28
        case .avatarSmall: return 28
        case .avatarRegular: return 40
        case .avatarLarge: return 56
        case .contentMax: return 640
        }
    }

    public static func radius(_ token: SRRadiusToken) -> CGFloat {
        switch token {
        case .small: return 8
        case .control: return 12
        case .card: return 16
        case .sheet: return 20
        case .pill: return 999
        }
    }

    /// Reduced motion is always a short crossfade or no animation.
    public static func animation(_ token: SRMotionToken, reduceMotion: Bool) -> Animation? {
        if reduceMotion {
            switch token {
            case .routeReveal, .mapCamera, .celebration, .spring:
                return .easeInOut(duration: 0.15)
            case .instant:
                return nil
            case .quick, .standard:
                return .easeInOut(duration: 0.15)
            }
        }
        switch token {
        case .instant: return .easeInOut(duration: 0.10)
        case .quick: return .easeInOut(duration: 0.18)
        case .standard: return .easeInOut(duration: 0.28)
        case .routeReveal: return .easeInOut(duration: 0.65)
        case .mapCamera: return .easeInOut(duration: 0.45)
        case .celebration: return .easeInOut(duration: 0.80)
        case .spring: return .spring(response: 0.34, dampingFraction: 0.86)
        }
    }

    public static func routeWidth(_ style: SRRouteStyle, increasedContrast: Bool = false) -> CGFloat {
        if increasedContrast { return 8 }
        switch style {
        case .normalized, .planned, .visited: return 6
        case .candidate: return 4
        case .offRoute: return 5
        }
    }

    public static func routeDash(_ style: SRRouteStyle) -> [CGFloat] {
        switch style {
        case .candidate: return [8, 6]
        case .offRoute: return [3, 5]
        default: return []
        }
    }

    public static func routeEndpointMarker(_ style: SRRouteStyle) -> String {
        switch style {
        case .normalized, .planned: return "ring"
        case .candidate: return "diamond"
        case .visited: return "filled-circle"
        case .offRoute: return "triangle"
        }
    }

    public static func shadowColor(scheme: ColorScheme) -> Color {
        color(.scrim, scheme: scheme)
    }

    private static func highContrastColor(_ token: SRColorToken, dark: Bool) -> SRColorValue {
        switch token {
        case .textPrimary, .textSecondary, .textTertiary:
            return hex(dark ? 0xFFFFFF : 0x000000)
        case .textInverse:
            return hex(dark ? 0x000000 : 0xFFFFFF)
        case .backgroundCanvas, .backgroundMapControl, .surfaceBase, .surfaceRaised, .surfacePrivacy, .surfaceLiquid, .surfaceOpaqueFallback:
            return hex(dark ? 0x000000 : 0xFFFFFF)
        case .borderSubtle, .borderStrong, .borderFocus, .borderHighContrast:
            return hex(dark ? 0xFFFFFF : 0x000000)
        case .scrim:
            return hex(0x000000, opacity: dark ? 0.70 : 0.45)
        default:
            return colorValue(token, scheme: dark ? .dark : .light, surfaceMode: .opaqueFallback)
        }
    }

    private static func hex(_ value: UInt32, opacity: Double = 1) -> SRColorValue {
        SRColorValue(
            red: Double((value >> 16) & 0xff) / 255,
            green: Double((value >> 8) & 0xff) / 255,
            blue: Double(value & 0xff) / 255,
            opacity: opacity
        )
    }
}

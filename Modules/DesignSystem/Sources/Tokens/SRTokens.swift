import Foundation
import SwiftUI

public struct SRColorValue: Equatable, Hashable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let opacity: Double

    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
        self.red = red; self.green = green; self.blue = blue; self.opacity = opacity
    }

    public var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity) }
}

public enum SRColorToken: String, CaseIterable, Sendable {
    case backgroundCanvas, backgroundMapControl, surfacePrimary, surfaceSecondary, surfaceElevated, surfacePrivacy
    case textPrimary, textSecondary, textTertiary, textInverse, borderSubtle, borderStrong
    case inkRoute, inkRoutePressed, inkRouteSecondary, inkRouteVisited
    case semanticSuccess, semanticWarning, semanticCritical, semanticInfo, focus, scrim
}

public enum SRTypographyToken: String, CaseIterable, Sendable {
    case display, title1, title2, title3, body, bodyEmphasis, callout, caption, metricPrimary, metricSecondary, button, badge
}

public enum SRSpacingToken: String, CaseIterable, Sendable { case zero, one, two, three, four, five, six, eight, ten, twelve }
public enum SRSizeToken: String, CaseIterable, Sendable { case hitMinimum, buttonRegular, buttonLarge, iconSmall, iconRegular, iconLarge, avatarSmall, avatarRegular, avatarLarge, contentMax }
public enum SRRadiusToken: String, CaseIterable, Sendable { case small, control, card, sheetSection, pill }
public enum SRMotionToken: String, CaseIterable, Sendable { case instant, quick, standard, routeReveal, mapCamera, celebration, spring }
public enum SRRouteStyle: String, CaseIterable, Sendable { case normalized, planned, candidate, visited, offRoute }
public enum SRBadgeKind: String, CaseIterable, Sendable { case demo, pro, privacy, offline, status }
public enum SRButtonStyle: String, CaseIterable, Sendable { case primary, secondary, tertiary, destructive }
public enum SRControlSize: String, CaseIterable, Sendable { case regular, large }
public enum SRComponentState: String, CaseIterable, Sendable { case idle, pressed, disabled, loading, selected }
public enum SRPresentationState: String, CaseIterable, Sendable { case idle, loading, empty, content, offline, restricted, error, success }
public enum SRPrivacyKind: String, CaseIterable, Sendable { case localOnly, normalizedShare, permissionPrimer }
public enum SRCardVariant: String, CaseIterable, Sendable { case standard, selected, privacy, warning }
public enum SRChipRole: String, CaseIterable, Sendable { case selectable, action }
public enum SRAvatarKind: String, CaseIterable, Sendable { case initials, localImage, placeholder, blocked }

public enum SRDesignSystemError: Error, Equatable, Sendable { case invalidDisplayValue }

public struct SRNormalizedPreviewPoint: Equatable, Hashable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) throws {
        guard x.isFinite, y.isFinite, (0...1).contains(x), (0...1).contains(y) else { throw SRDesignSystemError.invalidDisplayValue }
        self.x = x; self.y = y
    }
}

public struct SRRoutePreviewModel: Equatable, Sendable {
    public let style: SRRouteStyle
    public let state: SRPresentationState
    public let points: [SRNormalizedPreviewPoint]
    public let accessibilitySummary: String

    public init(style: SRRouteStyle, state: SRPresentationState, points: [SRNormalizedPreviewPoint], accessibilitySummary: String) throws {
        guard !accessibilitySummary.isEmpty, (state == .content ? points.count >= 2 : true) else { throw SRDesignSystemError.invalidDisplayValue }
        self.style = style; self.state = state; self.points = points; self.accessibilitySummary = accessibilitySummary
    }
}

public struct SRQuotaMeterModel: Equatable, Sendable {
    public let remaining: Int
    public let limit: Int?
    public let valueText: String

    public init(remaining: Int, limit: Int?, valueText: String) throws {
        guard remaining >= 0, !valueText.isEmpty, limit.map({ $0 >= 0 && remaining <= $0 }) ?? true else { throw SRDesignSystemError.invalidDisplayValue }
        self.remaining = remaining; self.limit = limit; self.valueText = valueText
    }
}

public struct SRChallengeCardModel: Equatable, Sendable {
    public let title: String
    public let shapeSummary: String
    public let timeWindow: String
    public let stateLabel: String
    public let primaryActionLabel: String

    public init(title: String, shapeSummary: String, timeWindow: String, stateLabel: String, primaryActionLabel: String) throws {
        guard !title.isEmpty, !shapeSummary.isEmpty, !timeWindow.isEmpty, !stateLabel.isEmpty, !primaryActionLabel.isEmpty else { throw SRDesignSystemError.invalidDisplayValue }
        self.title = title; self.shapeSummary = shapeSummary; self.timeWindow = timeWindow; self.stateLabel = stateLabel; self.primaryActionLabel = primaryActionLabel
    }
}

public struct SRScoreModel: Equatable, Sendable {
    public let value: Double
    public let label: String

    public init(value: Double, label: String) throws {
        guard value.isFinite, (0...100).contains(value), !label.isEmpty else { throw SRDesignSystemError.invalidDisplayValue }
        self.value = value; self.label = label
    }
}

public struct SRStateViewModel: Equatable, Sendable {
    public let state: SRPresentationState
    public let title: String
    public let message: String

    public init(state: SRPresentationState, title: String, message: String) throws {
        guard !title.isEmpty, !message.isEmpty else { throw SRDesignSystemError.invalidDisplayValue }
        self.state = state; self.title = title; self.message = message
    }
}

public enum SRTokens {
    public static func color(_ token: SRColorToken, scheme: ColorScheme) -> Color { colorValue(token, scheme: scheme).color }

    public static func colorValue(_ token: SRColorToken, scheme: ColorScheme) -> SRColorValue {
        let dark = scheme == .dark
        switch token {
        case .backgroundCanvas: return hex(dark ? 0x0E1110 : 0xF7F8F5)
        case .backgroundMapControl: return hex(dark ? 0x171B19 : 0xFFFFFF, opacity: dark ? 0.949 : 0.949)
        case .surfacePrimary: return hex(dark ? 0x171B19 : 0xFFFFFF)
        case .surfaceSecondary: return hex(dark ? 0x222824 : 0xEEF1ED)
        case .surfaceElevated: return hex(dark ? 0x2A302C : 0xFFFFFF)
        case .surfacePrivacy: return hex(dark ? 0x192621 : 0xEDF3F0)
        case .textPrimary: return hex(dark ? 0xF3F6F4 : 0x17201C)
        case .textSecondary: return hex(dark ? 0xB6C0BB : 0x52605A)
        case .textTertiary: return hex(dark ? 0x929E98 : 0x75817B)
        case .textInverse: return hex(dark ? 0x0E1110 : 0xFFFFFF)
        case .borderSubtle: return hex(dark ? 0x343C37 : 0xD9DFDB)
        case .borderStrong: return hex(dark ? 0x7F8C85 : 0x87938D)
        case .inkRoute: return hex(dark ? 0x41D6A3 : 0x006F55)
        case .inkRoutePressed: return hex(dark ? 0x78E4BF : 0x00523F)
        case .inkRouteSecondary: return hex(dark ? 0x86A397 : 0x5D756B)
        case .inkRouteVisited: return hex(dark ? 0xB7A2FF : 0x7357C8)
        case .semanticSuccess: return hex(dark ? 0x4CD58A : 0x177245)
        case .semanticWarning: return hex(dark ? 0xFFB84D : 0x9A5A00)
        case .semanticCritical: return hex(dark ? 0xFF7B70 : 0xB42318)
        case .semanticInfo: return hex(dark ? 0x79B8FF : 0x225EA8)
        case .focus: return hex(dark ? 0xA7F2D6 : 0x006F55)
        case .scrim: return hex(0x000000, opacity: dark ? 0.541 : 0.322)
        }
    }

    public static func font(_ token: SRTypographyToken) -> Font {
        switch token {
        case .display: return .largeTitle.bold()
        case .title1: return .title.bold()
        case .title2: return .title2.weight(.semibold)
        case .title3: return .title3.weight(.semibold)
        case .body: return .body
        case .bodyEmphasis: return .body.weight(.semibold)
        case .callout: return .callout
        case .caption: return .caption
        case .metricPrimary: return .title.bold().monospacedDigit()
        case .metricSecondary: return .headline.weight(.semibold).monospacedDigit()
        case .button: return .headline.weight(.semibold)
        case .badge: return .caption2.bold()
        }
    }

    public static func spacing(_ token: SRSpacingToken) -> CGFloat {
        switch token {
        case .zero: return 0; case .one: return 4; case .two: return 8; case .three: return 12
        case .four: return 16; case .five: return 20; case .six: return 24; case .eight: return 32
        case .ten: return 40; case .twelve: return 48
        }
    }

    public static func size(_ token: SRSizeToken) -> CGFloat {
        switch token {
        case .hitMinimum: return 44; case .buttonRegular: return 50; case .buttonLarge: return 56
        case .iconSmall: return 16; case .iconRegular: return 20; case .iconLarge: return 28
        case .avatarSmall: return 28; case .avatarRegular: return 40; case .avatarLarge: return 56; case .contentMax: return 640
        }
    }

    public static func radius(_ token: SRRadiusToken) -> CGFloat {
        switch token { case .small: return 8; case .control: return 12; case .card: return 16; case .sheetSection: return 20; case .pill: return 999 }
    }

    public static func animation(_ token: SRMotionToken, reduceMotion: Bool) -> Animation? {
        if reduceMotion { return token == .routeReveal || token == .mapCamera ? nil : .easeInOut(duration: 0.15) }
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
        switch style { case .normalized, .planned, .visited: return 6; case .candidate: return 4; case .offRoute: return 5 }
    }

    public static func routeDash(_ style: SRRouteStyle) -> [CGFloat] {
        switch style { case .candidate: return [8, 6]; case .offRoute: return [3, 5]; default: return [] }
    }

    private static func hex(_ value: UInt32, opacity: Double = 1) -> SRColorValue {
        SRColorValue(red: Double((value >> 16) & 0xff) / 255, green: Double((value >> 8) & 0xff) / 255, blue: Double(value & 0xff) / 255, opacity: opacity)
    }
}

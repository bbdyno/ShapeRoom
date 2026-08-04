import Foundation

public enum SRRootDestination: String, CaseIterable, Sendable {
    case create
    case rooms
    case results
    case me

    public var accessibilityIdentifier: String { "tab.\(rawValue)" }

    public var icon: SRIconName {
        switch self {
        case .create: return .tabCreate
        case .rooms: return .tabRooms
        case .results: return .tabResults
        case .me: return .tabMe
        }
    }

    public var defaultLabel: String {
        switch self {
        case .create: return "Create"
        case .rooms: return "Rooms"
        case .results: return "Results"
        case .me: return "Me"
        }
    }
}

public enum SRSurfaceMode: String, CaseIterable, Sendable {
    case liquid
    case tonalFallback
    case opaqueFallback
    case highContrast
}

/// Injected conditions make the selection matrix deterministic and independently testable.
public struct SRSurfaceConditions: Equatable, Sendable {
    public let osMajorVersion: Int
    public let reduceTransparency: Bool
    public let increasedContrast: Bool
    public let sampledContrastPasses: Bool

    public init(osMajorVersion: Int, reduceTransparency: Bool, increasedContrast: Bool, sampledContrastPasses: Bool) {
        self.osMajorVersion = osMajorVersion
        self.reduceTransparency = reduceTransparency
        self.increasedContrast = increasedContrast
        self.sampledContrastPasses = sampledContrastPasses
    }
}

public enum SRSurfaceModeResolver {
    public static func resolve(_ conditions: SRSurfaceConditions) -> SRSurfaceMode {
        if conditions.increasedContrast || !conditions.sampledContrastPasses {
            return .highContrast
        }
        if conditions.reduceTransparency {
            return .opaqueFallback
        }
        return conditions.osMajorVersion >= 26 ? .liquid : .tonalFallback
    }
}

public enum SRMotionBehavior: Equatable, Sendable {
    case animation(duration: Double)
    case discrete

    public static func resolved(for token: SRMotionToken, reduceMotion: Bool) -> SRMotionBehavior {
        if reduceMotion {
            return token == .instant || token == .mapCamera ? .discrete : .animation(duration: 0.15)
        }
        switch token {
        case .instant: return .animation(duration: 0.10)
        case .quick: return .animation(duration: 0.18)
        case .standard: return .animation(duration: 0.28)
        case .routeReveal: return .animation(duration: 0.65)
        case .mapCamera: return .animation(duration: 0.45)
        case .celebration: return .animation(duration: 0.80)
        case .spring: return .animation(duration: 0.34)
        }
    }
}

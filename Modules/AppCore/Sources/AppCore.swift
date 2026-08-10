import Foundation
import Observation
import Domain

public enum AppCoreBoundary { public static let isBootstrap = false }

public enum RunOrigin: String, Codable, Hashable, Sendable {
    case create
    case received
    case room
}

/// Navigation retains an opaque project identifier only. It never carries route geometry,
/// imported activity data, HealthKit identifiers, or CloudKit identifiers.
public struct RunPresentation: Identifiable, Equatable, Hashable, Sendable {
    public let projectID: RouteProjectID
    public let origin: RunOrigin

    public var id: RouteProjectID { projectID }

    public init(projectID: RouteProjectID, origin: RunOrigin) {
        self.projectID = projectID
        self.origin = origin
    }
}

public enum ResultDestination: Equatable, Hashable, Sendable {
    case localResult(UUID)
    case roomRecap(UUID)
}

public enum GlobalModal: Int, Identifiable, Sendable {
    case hint = 1
    case paywall = 2
    case importPreview = 3
    case recoverableError = 4
    case systemPermission = 5
    case safety = 6

    public var id: Int { rawValue }
}

public struct AppNavigationState: Equatable, Sendable {
    public var selectedTab: AppTab
    public var resultDestination: ResultDestination?

    public init(selectedTab: AppTab = .create, resultDestination: ResultDestination? = nil) {
        self.selectedTab = selectedTab
        self.resultDestination = resultDestination
    }
}

@MainActor
@Observable
public final class AppCoordinator {
    public let tabs: TabNavigationState
    public let tabBadges: TabBadgeState
    public private(set) var runPresentation: RunPresentation?
    public private(set) var modal: GlobalModal?
    private var resultDestination: ResultDestination?

    public var navigation: AppNavigationState {
        AppNavigationState(selectedTab: tabs.selectedTab, resultDestination: resultDestination)
    }

    public init() {
        tabs = TabNavigationState()
        tabBadges = TabBadgeState()
    }

    public func select(_ tab: AppTab) {
        if tabs.selectedTab == tab {
            resultDestination = nil
        }
        tabs.select(tab)
    }

    public func open(_ deepLink: TabDeepLink) {
        tabs.open(deepLink)
    }

    public func presentRun(for projectID: RouteProjectID, origin: RunOrigin) {
        runPresentation = RunPresentation(projectID: projectID, origin: origin)
    }

    public func dismissRun() { runPresentation = nil }

    public func showLocalResult(_ reference: UUID) {
        resultDestination = .localResult(reference)
        tabs.select(.results)
        runPresentation = nil
    }

    public func showRoomRecap(_ reference: UUID) {
        resultDestination = .roomRecap(reference)
        tabs.open(.route(.result(reference)))
    }

    public func present(_ candidate: GlobalModal) {
        guard modal == nil || candidate.rawValue > (modal?.rawValue ?? 0) else { return }
        modal = candidate
    }

    public func dismissModal() { modal = nil }
}

/// Small presentation strings are kept here while the rebuild has no string catalog. Values are
/// resolved by the active app UI and contain no user data or external identifiers.
public enum SRStrings {
    private static let english: [String: String] = [
        "tab.create": "Create", "tab.rooms": "Rooms", "tab.results": "Results", "tab.me": "Me",
        "continue": "Continue", "skip": "Skip for now", "retry": "Retry", "cancel": "Cancel", "done": "Done",
        "privacy.local": "Original route data stays on this device.",
        "rooms.unavailable": "Rooms need an available iCloud account. Create, Results, and Me still work locally."
    ]
    private static let korean: [String: String] = [
        "tab.create": "만들기", "tab.rooms": "방", "tab.results": "기록", "tab.me": "나",
        "continue": "계속", "skip": "나중에", "retry": "다시 시도", "cancel": "취소", "done": "완료",
        "privacy.local": "원본 경로 데이터는 이 기기에만 저장됩니다.",
        "rooms.unavailable": "방에는 사용 가능한 iCloud 계정이 필요합니다. 만들기, 기록, 나는 로컬에서 계속 사용할 수 있습니다."
    ]

    public static func text(_ key: String, locale: String = Locale.current.language.languageCode?.identifier ?? "en") -> String {
        (locale.hasPrefix("ko") ? korean : english)[key] ?? english[key] ?? key
    }

    public static func localized(_ english: String, _ korean: String, locale: String = Locale.current.language.languageCode?.identifier ?? "en") -> String {
        locale.hasPrefix("ko") ? korean : english
    }
}

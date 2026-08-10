import Foundation
import Observation
import SwiftUI
import Domain

public enum MainTab: String, CaseIterable, Codable, Hashable, Sendable {
    case create
    case rooms
    case results
    case me
}

public typealias AppTab = MainTab

public struct MainTabMetadata: Equatable, Sendable {
    public let tab: MainTab
    public let englishTitle: String
    public let koreanTitle: String
    public let englishHint: String
    public let koreanHint: String
    public let accessibilityIdentifier: String

    public init(tab: MainTab) {
        self.tab = tab
        self.accessibilityIdentifier = "tab.\(tab.rawValue)"
        switch tab {
        case .create:
            englishTitle = "Create"
            koreanTitle = "만들기"
            englishHint = "Create a shape route"
            koreanHint = "모양 코스를 만듭니다"
        case .rooms:
            englishTitle = "Rooms"
            koreanTitle = "방"
            englishHint = "Open private rooms"
            koreanHint = "비공개 방을 엽니다"
        case .results:
            englishTitle = "Results"
            koreanTitle = "기록"
            englishHint = "Review completed routes"
            koreanHint = "완료한 코스 기록을 봅니다"
        case .me:
            englishTitle = "Me"
            koreanTitle = "나"
            englishHint = "Open profile and settings"
            koreanHint = "프로필과 설정을 엽니다"
        }
    }

    public func title(locale: Locale) -> String {
        locale.language.languageCode?.identifier == "ko" ? koreanTitle : englishTitle
    }

    public func accessibilityHint(locale: Locale) -> String {
        locale.language.languageCode?.identifier == "ko" ? koreanHint : englishHint
    }
}

public struct TabAssetProvider: Equatable, Sendable {
    public init() {}

    public func assetName(for tab: MainTab) -> String {
        switch tab {
        case .create: "tab_create"
        case .rooms: "tab_rooms"
        case .results: "tab_results"
        case .me: "tab_me"
        }
    }
}

public enum TabVisibilityPolicy: String, Codable, Equatable, Sendable {
    case visible
    case hiddenForImmersiveFlow
}

public enum TabBarMinimizePolicy: String, Codable, Equatable, Sendable {
    case never
    case onScrollDown
}

public struct TabBarAppearancePolicy: Equatable, Sendable {
    public init() {}

    public func minimizePolicy(for tab: MainTab) -> TabBarMinimizePolicy {
        switch tab {
        case .create: .never
        case .rooms, .results, .me: .onScrollDown
        }
    }
}

public enum MainTabRoute: Hashable, Sendable {
    case room(RoomID)
    case challenge(UUID)
    case result(UUID)
    case course(RouteProjectID)

    public var tab: MainTab {
        switch self {
        case .room, .challenge: .rooms
        case .result: .results
        case .course: .create
        }
    }
}

public enum TabDeepLink: Hashable, Sendable {
    case tab(MainTab)
    case route(MainTabRoute)
}

public enum TabDeepLinkParser {
    public static func parse(_ url: URL) -> TabDeepLink? {
        guard url.scheme?.lowercased() == "shaperoom",
              let destination = url.host?.lowercased() else {
            return nil
        }

        if let tab = MainTab(rawValue: destination) {
            return .tab(tab)
        }

        guard let rawID = url.pathComponents.dropFirst().first,
              let id = UUID(uuidString: rawID) else {
            return nil
        }

        switch destination {
        case "room": return .route(.room(RoomID(rawValue: id)))
        case "challenge": return .route(.challenge(id))
        case "result": return .route(.result(id))
        case "course": return .route(.course(RouteProjectID(rawValue: id)))
        default: return nil
        }
    }
}

@MainActor
@Observable
public final class TabBadgeState {
    public var rooms = 0
    public var results = 0

    public init() {}

    public subscript(tab: MainTab) -> Int {
        get {
            switch tab {
            case .rooms: rooms
            case .results: results
            case .create, .me: 0
            }
        }
        set {
            switch tab {
            case .rooms: rooms = max(0, newValue)
            case .results: results = max(0, newValue)
            case .create, .me: break
            }
        }
    }
}

@MainActor
@Observable
public final class TabNavigationState {
    public var selectedTab: MainTab
    public var createPath = NavigationPath()
    public var roomsPath = NavigationPath()
    public var resultsPath = NavigationPath()
    public var mePath = NavigationPath()
    public var visibility: TabVisibilityPolicy = .visible
    public private(set) var createScrollToTopRevision = 0
    public private(set) var roomsScrollToTopRevision = 0
    public private(set) var resultsScrollToTopRevision = 0
    public private(set) var meScrollToTopRevision = 0

    public init(selectedTab: MainTab = .create) {
        self.selectedTab = selectedTab
    }

    public func select(_ tab: MainTab) {
        guard selectedTab == tab else {
            selectedTab = tab
            return
        }

        if pathCount(for: tab) > 0 {
            popToRoot(tab)
        } else {
            requestScrollToTop(tab)
        }
    }

    public func open(_ deepLink: TabDeepLink) {
        switch deepLink {
        case let .tab(tab):
            selectedTab = tab
        case let .route(route):
            selectedTab = route.tab
            append(route)
        }
    }

    public func setVisibility(_ policy: TabVisibilityPolicy) {
        visibility = policy
    }

    public func popToRoot(_ tab: MainTab) {
        switch tab {
        case .create: createPath = NavigationPath()
        case .rooms: roomsPath = NavigationPath()
        case .results: resultsPath = NavigationPath()
        case .me: mePath = NavigationPath()
        }
    }

    public func scrollToTopRevision(for tab: MainTab) -> Int {
        switch tab {
        case .create: createScrollToTopRevision
        case .rooms: roomsScrollToTopRevision
        case .results: resultsScrollToTopRevision
        case .me: meScrollToTopRevision
        }
    }

    private func append(_ route: MainTabRoute) {
        switch route.tab {
        case .create: createPath.append(route)
        case .rooms: roomsPath.append(route)
        case .results: resultsPath.append(route)
        case .me: mePath.append(route)
        }
    }

    private func pathCount(for tab: MainTab) -> Int {
        switch tab {
        case .create: createPath.count
        case .rooms: roomsPath.count
        case .results: resultsPath.count
        case .me: mePath.count
        }
    }

    private func requestScrollToTop(_ tab: MainTab) {
        switch tab {
        case .create: createScrollToTopRevision &+= 1
        case .rooms: roomsScrollToTopRevision &+= 1
        case .results: resultsScrollToTopRevision &+= 1
        case .me: meScrollToTopRevision &+= 1
        }
    }
}

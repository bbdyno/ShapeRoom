import Combine
import SwiftUI
import UIKit
import AppCore
import DesignSystem

struct AdaptiveMainTabHost<Create: View, Rooms: View, Results: View, Me: View>: View {
    let navigation: TabNavigationState
    let badges: TabBadgeState
    let create: Create
    let rooms: Rooms
    let results: Results
    let me: Me
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                NativeLiquidTabHost(
                    navigation: navigation,
                    badges: badges,
                    create: create,
                    rooms: rooms,
                    results: results,
                    me: me
                )
            } else {
                LegacyLiquidTabHost(
                    navigation: navigation,
                    badges: badges,
                    create: create,
                    rooms: rooms,
                    results: results,
                    me: me
                )
            }
        }
        .tint(SRTokens.color(.routePrimary, scheme: colorScheme))
    }
}

@available(iOS 26.0, *)
struct NativeLiquidTabHost<Create: View, Rooms: View, Results: View, Me: View>: View {
    let navigation: TabNavigationState
    let badges: TabBadgeState
    let create: Create
    let rooms: Rooms
    let results: Results
    let me: Me
    private let assets = TabAssetProvider()
    private let appearance = TabBarAppearancePolicy()
    @Environment(\.locale) private var locale

    var body: some View {
        @Bindable var navigation = navigation

        TabView(selection: selection) {
            Tab(value: MainTab.create) {
                MainTabNavigationRoot(path: $navigation.createPath, content: create)
            } label: {
                MainTabLabel(tab: .create, assets: assets, locale: locale)
            }
            .badge(badges[.create])

            Tab(value: MainTab.rooms) {
                MainTabNavigationRoot(path: $navigation.roomsPath, content: rooms)
            } label: {
                MainTabLabel(tab: .rooms, assets: assets, locale: locale)
            }
            .badge(badges[.rooms])

            Tab(value: MainTab.results) {
                MainTabNavigationRoot(path: $navigation.resultsPath, content: results)
            } label: {
                MainTabLabel(tab: .results, assets: assets, locale: locale)
            }
            .badge(badges[.results])

            Tab(value: MainTab.me) {
                MainTabNavigationRoot(path: $navigation.mePath, content: me)
            } label: {
                MainTabLabel(tab: .me, assets: assets, locale: locale)
            }
            .badge(badges[.me])
        }
        .tabBarMinimizeBehavior(minimizeBehavior)
        .toolbarVisibility(navigation.visibility == .visible ? .visible : .hidden, for: .tabBar)
    }

    private var selection: Binding<MainTab> {
        Binding(
            get: { navigation.selectedTab },
            set: { navigation.select($0) }
        )
    }

    private var minimizeBehavior: TabBarMinimizeBehavior {
        appearance.minimizePolicy(for: navigation.selectedTab) == .onScrollDown ? .onScrollDown : .never
    }
}

struct LegacyLiquidTabHost<Create: View, Rooms: View, Results: View, Me: View>: View {
    let navigation: TabNavigationState
    let badges: TabBadgeState
    let create: Create
    let rooms: Rooms
    let results: Results
    let me: Me
    private let assets = TabAssetProvider()
    @Environment(\.locale) private var locale
    @State private var isKeyboardPresented = false

    var body: some View {
        @Bindable var navigation = navigation

        TabView(selection: selection) {
            MainTabNavigationRoot(path: $navigation.createPath, content: create)
                .tag(MainTab.create)
            MainTabNavigationRoot(path: $navigation.roomsPath, content: rooms)
                .tag(MainTab.rooms)
            MainTabNavigationRoot(path: $navigation.resultsPath, content: results)
                .tag(MainTab.results)
            MainTabNavigationRoot(path: $navigation.mePath, content: me)
                .tag(MainTab.me)
        }
        .toolbarVisibility(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if navigation.visibility == .visible && !isKeyboardPresented {
                LegacyLiquidTabBar(
                    items: legacyItems,
                    selectedID: navigation.selectedTab.rawValue,
                    onSelect: selectLegacyItem
                )
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardPresented = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardPresented = false
        }
    }

    private var selection: Binding<MainTab> {
        Binding(
            get: { navigation.selectedTab },
            set: { navigation.select($0) }
        )
    }

    private var legacyItems: [LegacyLiquidTabItem] {
        MainTab.allCases.map { tab in
            let metadata = MainTabMetadata(tab: tab)
            return LegacyLiquidTabItem(
                id: tab.rawValue,
                title: metadata.title(locale: locale),
                assetName: assets.assetName(for: tab),
                accessibilityHint: metadata.accessibilityHint(locale: locale),
                badgeCount: badges[tab]
            )
        }
    }

    private func selectLegacyItem(_ id: String) {
        guard let tab = MainTab(rawValue: id) else { return }
        navigation.select(tab)
    }
}

private struct MainTabLabel: View {
    let tab: MainTab
    let assets: TabAssetProvider
    let locale: Locale

    var body: some View {
        let metadata = MainTabMetadata(tab: tab)
        Label {
            Text(metadata.title(locale: locale))
        } icon: {
            Image(assets.assetName(for: tab), bundle: .main)
                .renderingMode(.template)
        }
        .accessibilityLabel(metadata.title(locale: locale))
        .accessibilityHint(metadata.accessibilityHint(locale: locale))
        .accessibilityIdentifier(metadata.accessibilityIdentifier)
    }
}

private struct MainTabNavigationRoot<Content: View>: View {
    @Binding var path: NavigationPath
    let content: Content

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationDestination(for: MainTabRoute.self) { route in
                    MainTabRouteDestination(route: route)
                }
        }
    }
}

private struct MainTabRouteDestination: View {
    let route: MainTabRoute

    var body: some View {
        VStack(spacing: SRTokens.spacing(.four)) {
            SRIcon(icon, size: .iconLarge, accessibility: .decorative)
            Text(title)
                .font(SRTokens.font(.title1))
            Text(message)
                .font(SRTokens.font(.body))
                .multilineTextAlignment(.center)
        }
        .padding(SRTokens.spacing(.five))
        .navigationTitle(title)
        .accessibilityIdentifier(accessibilityIdentifier)
    }

    private var icon: SRIconName {
        switch route {
        case .room: .room
        case .challenge: .challenge
        case .result: .result
        case .course: .routeMap
        }
    }

    private var title: String {
        switch route {
        case .room: "Room"
        case .challenge: "Challenge"
        case .result: "Result"
        case .course: "Course"
        }
    }

    private var message: String {
        switch route {
        case .room: "The private room is open without exposing its CloudKit identifier."
        case .challenge: "The private challenge is open without exposing participant data."
        case .result: "The local result is open without exposing recorded route data."
        case .course: "The saved course is open without exposing its coordinates."
        }
    }

    private var accessibilityIdentifier: String {
        switch route {
        case .room: "deep-link.room"
        case .challenge: "deep-link.challenge"
        case .result: "deep-link.result"
        case .course: "deep-link.course"
        }
    }
}

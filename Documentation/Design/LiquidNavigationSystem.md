# ShapeRoom Liquid Navigation System

## Information architecture

The root information architecture is fixed to Create, Rooms, Results, and Me. `MainTab` contains identity only; the app root supplies feature views to `AdaptiveMainTabHost`. Each tab owns a separate `NavigationPath`, so switching tabs does not rebuild or flatten another tab's navigation stack.

## Platform split

- iOS 26 and later use `NativeLiquidTabHost`, SwiftUI `TabView`, and the native `Tab` API. The system tab bar remains visible and receives no custom overlay, blur, capsule, frame mutation, or private hierarchy access.
- iOS 18 through iOS 25 use `LegacyLiquidTabHost`. It hides only the legacy system tab bar and inserts `LegacyLiquidTabBar` with `safeAreaInset(edge: .bottom)`.
- Both branches share `TabNavigationState`, `TabBadgeState`, localized metadata, deep-link parsing, asset names, and reselection behavior.

## Behavior

- Selecting another tab preserves every tab's path.
- Reselecting a tab pops its non-empty path to root. At root it increments a scroll-to-top revision for feature-owned scroll coordination.
- `shaperoom://create`, `rooms`, `results`, and `me` select a tab. `room/<id>`, `challenge/<id>`, `result/<id>`, and `course/<id>` select the owning tab and push an opaque route.
- Accepted CloudKit shares increment the Rooms badge and select Rooms without exposing share metadata to navigation.
- Immersive flows are full-screen presentations. `TabVisibilityPolicy` remains the single explicit control for routed immersive screens.

## Native minimize policy

Create uses `.never`. Rooms, Results, and Me use `.onScrollDown` on iOS 26. No custom scroll-direction detector is installed.

## Ownership

- State and deep links: `Modules/AppCore/Sources/MainTabNavigation.swift`
- Platform host and routing: `App/AdaptiveMainTabHost.swift`
- Legacy surface: `Modules/DesignSystem/Sources/Navigation/LegacyLiquidTabBar.swift`
- Root composition: `App/RootView.swift`

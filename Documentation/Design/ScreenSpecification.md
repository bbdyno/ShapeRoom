# Screen Specification

The canonical screen contracts remain in `NavigationAndScreens.v0.3.md` and `ScreenSpecs.v0.1.md`. Adaptive root navigation is superseded by `LiquidNavigationSystem.md`: Create, Rooms, Results, and Me are independent navigation roots, while onboarding, Run, paywall, route comparison, guide-only maps, and privacy previews may use full-screen immersive presentation.

Feature screens must request tab visibility through `TabVisibilityPolicy`; child screens must not add independent root tab overlays.

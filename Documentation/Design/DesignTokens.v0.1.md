# ShapeRoom Design Tokens v0.1

## Implementation contract

DesignSystem exposes semantic Swift values; feature code must not use literal colors, spacing, corner radii, shadows, route widths, or animation durations. Names below are source-stable for v0.1. Colors use sRGB hex and require light/dark asset variants or an equivalent `Color` initializer. All values are points or seconds unless stated otherwise.

## Color

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `color.background.canvas` | `#F7F8F5` | `#0E1110` | App background |
| `color.background.mapControl` | `#FFFFFFF2` | `#171B19F2` | Legible controls above maps |
| `color.surface.primary` | `#FFFFFF` | `#171B19` | Cards and sheets |
| `color.surface.secondary` | `#EEF1ED` | `#222824` | Grouped controls |
| `color.surface.elevated` | `#FFFFFF` | `#2A302C` | Menus and raised cards |
| `color.surface.privacy` | `#EDF3F0` | `#192621` | Privacy explanations |
| `color.text.primary` | `#17201C` | `#F3F6F4` | Primary text |
| `color.text.secondary` | `#52605A` | `#B6C0BB` | Supporting text |
| `color.text.tertiary` | `#75817B` | `#929E98` | Metadata |
| `color.text.inverse` | `#FFFFFF` | `#0E1110` | Text over route ink |
| `color.border.subtle` | `#D9DFDB` | `#343C37` | Card boundaries |
| `color.border.strong` | `#87938D` | `#7F8C85` | Input/focus fallback |
| `color.ink.route` | `#006F55` | `#41D6A3` | Primary action and route |
| `color.ink.routePressed` | `#00523F` | `#78E4BF` | Pressed route ink |
| `color.ink.routeSecondary` | `#5D756B` | `#86A397` | Alternative route |
| `color.ink.routeVisited` | `#7357C8` | `#B7A2FF` | Completed path |
| `color.semantic.success` | `#177245` | `#4CD58A` | Confirmed success |
| `color.semantic.warning` | `#9A5A00` | `#FFB84D` | Attention/off-route |
| `color.semantic.critical` | `#B42318` | `#FF7B70` | Destructive/error |
| `color.semantic.info` | `#225EA8` | `#79B8FF` | Neutral information |
| `color.focus` | `#006F55` | `#A7F2D6` | Focus ring |
| `color.scrim` | `#00000052` | `#0000008A` | Blocking overlay |

System accessibility settings may substitute higher-contrast equivalents. Semantic meaning remains unchanged.

## Typography

| Token | SwiftUI style | Weight | Intended use |
| --- | --- | --- | --- |
| `type.display` | `.largeTitle` | `.bold` | Result or onboarding statement |
| `type.title1` | `.title` | `.bold` | Screen title |
| `type.title2` | `.title2` | `.semibold` | Section decision |
| `type.title3` | `.title3` | `.semibold` | Card title |
| `type.body` | `.body` | `.regular` | Primary content |
| `type.bodyEmphasis` | `.body` | `.semibold` | Important inline content |
| `type.callout` | `.callout` | `.regular` | Supporting action copy |
| `type.caption` | `.caption` | `.regular` | Metadata and badge context |
| `type.metricPrimary` | `.title` | `.bold`, monospaced digits | Active-run primary metric |
| `type.metricSecondary` | `.headline` | `.semibold`, monospaced digits | Other run metrics |
| `type.button` | `.headline` | `.semibold` | Primary and secondary buttons |
| `type.badge` | `.caption2` | `.bold` | Short status badges |

All tokens use `Font` semantic styles and scale without custom maximum sizes. Components reflow at accessibility sizes.

## Spacing and sizing

| Token | Value | Use |
| --- | ---: | --- |
| `space.0` | 0 | Intentional edge contact only |
| `space.1` | 4 | Inline icon gap |
| `space.2` | 8 | Tight content group |
| `space.3` | 12 | Control internals |
| `space.4` | 16 | Default stack and screen gutter |
| `space.5` | 20 | Card inset |
| `space.6` | 24 | Section separation |
| `space.8` | 32 | Major section separation |
| `space.10` | 40 | Hero separation |
| `space.12` | 48 | Large transition gap |
| `size.hitMinimum` | 44 | Minimum interactive dimension |
| `size.buttonRegular` | 50 | Default button height |
| `size.buttonLarge` | 56 | Run and primary bottom action |
| `size.iconSmall` | 16 | Inline symbol |
| `size.iconRegular` | 20 | Control symbol |
| `size.iconLarge` | 28 | Status symbol |
| `size.avatarSmall` | 28 | Compact member row |
| `size.avatarRegular` | 40 | Standard member row |
| `size.avatarLarge` | 56 | Member detail |
| `size.contentMax` | 640 | Readable form width on large iPhone/landscape |

## Radius, border, and elevation

| Token | Value |
| --- | ---: |
| `radius.small` | 8 |
| `radius.control` | 12 |
| `radius.card` | 16 |
| `radius.sheetSection` | 20 |
| `radius.pill` | 999 |
| `border.hairline` | `1 / displayScale` |
| `border.focus` | 3 |
| `elevation.card.color` | `#00000014` light / `#00000000` dark |
| `elevation.card.radius` | 8 |
| `elevation.card.y` | 2 |
| `elevation.overlay.color` | `#00000024` light / `#00000066` dark |
| `elevation.overlay.radius` | 20 |
| `elevation.overlay.y` | 8 |

Dark mode uses borders and tonal separation before shadow.

## Route and map overlay

| Token | Value |
| --- | --- |
| `route.width.normal` | 6 |
| `route.width.secondary` | 4 |
| `route.width.alert` | 5 |
| `route.width.highContrast` | 8 |
| `route.dash.candidate` | `[8, 6]` |
| `route.dash.alert` | `[3, 5]` |
| `route.anchorDiameter` | 12 |
| `route.userMarkerDiameter` | 18 |
| `map.controlInset` | 12 |
| `map.cardMaxHeightFraction` | 0.42 |

Planned, visited, and warning strokes also differ by text label, dash, or adjacent marker. Color is never the sole distinction.

## Motion

| Token | Value | Reduce Motion |
| --- | --- | --- |
| `motion.instant` | 0.10 | 0.10 crossfade |
| `motion.quick` | 0.18 | 0.12 crossfade |
| `motion.standard` | 0.28 | 0.15 crossfade |
| `motion.routeReveal` | 0.65 | none; route appears complete |
| `motion.mapCamera` | 0.45 | none; camera updates directly |
| `motion.celebration` | 0.80 | one 0.15 crossfade |
| `motion.spring.response` | 0.34 | no spring |
| `motion.spring.dampingFraction` | 0.86 | no spring |

No required state transition exceeds 0.8 seconds. Continuous decorative animation is prohibited.

## Component contracts

| Component | Required variants |
| --- | --- |
| `SRButton` | primary, secondary, tertiary, destructive; regular/large; idle, pressed, disabled, loading |
| `SRCard` | standard, selected, privacy, warning; tappable/static |
| `SRBadge` | Demo, Pro, privacy, offline, status |
| `SRChip` | selectable/action; idle, selected, disabled |
| `SRQuotaMeter` | remaining, exhausted, unavailable; numeric label always visible |
| `SRRoutePreview` | normalized, planned, candidate, visited, off-route; empty/loading/error |
| `SRRoomAvatar` | initials, local image, placeholder, blocked |
| `SRChallengeCard` | upcoming, active, joined, completed, closed |
| `SRStateView` | loading, empty, offline, error, restricted, success |
| `SRPrivacyLabel` | local-only, normalized-share, permission-primer |
| `SRScoreView` | value plus text label; never ranking |

Every component exposes a semantic accessibility label/value and supports a vertical layout at accessibility Dynamic Type sizes. Feature modules supply localized strings; DesignSystem owns no product decisions.

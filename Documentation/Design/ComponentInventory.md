# ShapeRoom Component Inventory

Status: `FROZEN_FOR_IMPLEMENTATION`

| Component | Required variants | Accessibility requirement |
| --- | --- | --- |
| `SRButton` | primary, secondary, tertiary, destructive; loading/disabled | 44 pt, outcome label/hint |
| `SRIcon` | custom asset, decorative, meaningful | no duplicated VoiceOver output |
| `SRCard` | standard, selected, privacy, warning, room, route, result | grouped reading order |
| `SRChip` | selectable, action, disabled | selected trait and state value |
| `SRBadge` | Demo, Pro, privacy, offline, reveal, locked | adjacent object owns spoken meaning |
| `SRTabDock` | liquid, fallback, opaque, high-contrast | visible labels, selected trait |
| `SRNavigationChrome` | title/back/close/context action | no duplicate title announcement |
| `SRMapOverlay` | location, candidate, route, privacy, error | map summary and 44 pt controls |
| `SRBottomSheet` | standard, safety, paywall, import | scrolls at AX sizes |
| `SRRoutePreview` | planned, candidate, visited, off-route, normalized | one route summary |
| `SRRoomAvatar` | supplied style, initials, blocked | no inferred identity |
| `SRStateView` | loading, empty, offline, restricted, error, success | focus to error/success outcome |
| `SRResultCard` | local, shared, manual, demo, reveal | normalized/local disclosure |

Every component is previewed in light, dark, increased contrast, AX Dynamic
Type, Reduce Motion, and Reduce Transparency configurations. Components that
need a visual material receive it only through the surface adapter.

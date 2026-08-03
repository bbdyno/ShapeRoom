# ShapeRoom Visual Direction v0.1

## Concept: quiet field notes

The interface should feel like a runner's field notebook over a living map: calm neutral surfaces, one vivid route color, compact annotations, and generous space around the current decision. It is active without looking competitive and technical without looking clinical.

Three visual layers establish hierarchy:

1. **Terrain:** map or soft canvas, visually subordinate to controls.
2. **Route ink:** the chosen shape or route, always the strongest chromatic signal.
3. **Field cards:** opaque or material-backed decisions, metrics, and privacy guidance.

## Color use

- `inkRoute` is reserved for the selected shape, planned route, progress, primary actions, and focus accents.
- `inkRouteVisited` distinguishes completed path from remaining path with pattern and label support.
- Semantic success, warning, and critical colors appear only with an icon and text.
- Neutral backgrounds carry most content. Avoid large saturated fills during running.
- Privacy surfaces use the neutral `surfacePrivacy` with a shield icon; privacy must not look like an error.
- Free and Pro use the same base palette. Pro is indicated by the `PRO` badge and capability copy, not a separate luxury theme.

Exact light/dark values are frozen in `DesignTokens.v0.1.md`.

## Maps and paths

- Desaturate nonessential map labels and points of interest where MapKit configuration permits; never reduce road legibility.
- Planned route: `route.width.normal`, round caps and joins, solid `inkRoute`.
- Completed route: same geometry using `inkRouteVisited`; remaining route retains `inkRoute`.
- Alternative candidate: `route.width.secondary`, `route.dash.candidate`, `inkRouteSecondary`.
- Off-route connector: `route.width.alert`, `route.dash.alert`, semantic warning color. It never replaces the actual route.
- Normalize map overlays to high-contrast equivalents when Increase Contrast is active.
- A normalized recap is presented on a coordinate-free canvas. Do not place it over a geographic map.

## Shape language

- Shape thumbnails use one continuous-feeling stroke with round ends even when the canonical value contains multiple strokes.
- Templates are named and icon-supported; silhouettes alone are insufficient.
- Candidate cards show a small shape thumbnail before metrics so users compare form before score.
- A shape score is shown as text and a 0–100 meter, never as stars or a public ranking.

## Typography and numerals

- Use San Francisco through SwiftUI semantic text styles only.
- Navigation and decisions use sentence case. Avoid all caps except the short `PRO` and `DEMO` badges.
- Running metrics use monospaced digits while retaining their semantic Dynamic Type style.
- Use tabular, locale-aware numeric formatting. Never bake unit abbreviations into accessibility labels.
- Limit supporting paragraphs to a readable measure; at accessibility sizes, use full-width stacked layouts.

## Components

- **Primary button:** filled route ink, one concise verb, optional leading system symbol.
- **Secondary button:** neutral surface with outline; it must not compete with the primary action.
- **Cards:** radius `radius.card`, subtle border before shadow, content grouped by task.
- **Chips:** selection, filter, or status only. Action chips include a verb.
- **Badges:** `DEMO`, `PRO`, offline, privacy, and challenge state. Every badge has readable text.
- **Quota meter:** numeric remaining/limit text plus progress; never color-only.
- **Room avatar:** initials or user-selected local representation. No inferred imagery or public profile affordance.
- **Challenge card:** shape, time window, participation state, and one primary action.

## Iconography and imagery

- Prefer familiar SF Symbols and pair unfamiliar symbols with text.
- Do not use a pin alone for privacy, a lock alone for purchase, or a trophy for room completion.
- Product imagery is limited to shapes, route previews, and normalized recaps. No stock athletes, public feed imagery, or generated city claims.
- User-selected input images remain an input affordance and are never used as room or result decoration.

## Motion character

Motion is short, direct, and spatially truthful. Route strokes may reveal along their actual geometry; cards may crossfade or move a short distance; map camera changes must preserve orientation. Celebration is one subtle completion pulse. Detailed timings and Reduce Motion substitutions are in `StateAccessibilityMotion.v0.1.md`.

## Theme and platform behavior

- Support light, dark, Increased Contrast, Differentiate Without Color, Reduce Transparency, and Smart Invert.
- Prefer SwiftUI materials only where text contrast remains deterministic; otherwise use opaque surface tokens.
- Respect safe areas and one-handed reach. Persistent bottom controls sit above the tab bar or system home indicator.
- Landscape is supported for recovery and accessibility, but the optimized layout is portrait iPhone.

## Prohibited direction

- No public-social feed visual language, follower counters, podiums, heat maps of people, or live member dots.
- No faux-neon fitness dashboard, excessive gradients, glass over dense maps, or continuous ambient animation.
- No color-coded safety guarantees, hidden disabled actions, or urgency countdowns for purchase.

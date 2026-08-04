# ShapeRoom Design Tokens v0.2

Status: `FROZEN_FOR_IMPLEMENTATION`  
Supersedes: `DesignTokens.v0.1.md`

## Rule

`DesignSystem` is the only implementation source for semantic colour,
typography, spacing, radius, border, elevation, motion, icon size, and surface
tokens. Feature code uses names, never literal visual values.

## Token families

| Family | Required semantic names |
| --- | --- |
| canvas | `background.canvas`, `background.mapControl`, `surface.base`, `surface.raised`, `surface.privacy`, `surface.liquid`, `surface.opaqueFallback` |
| ink | `text.primary`, `text.secondary`, `text.tertiary`, `text.inverse`, `route.primary`, `route.alternative`, `route.visited`, `route.offRoute` |
| status | `status.success`, `status.warning`, `status.critical`, `status.info`, `status.locked`, `status.reveal`, `status.quota` |
| borders | `border.subtle`, `border.strong`, `border.focus`, `border.highContrast` |
| type | `display`, `title1`, `title2`, `title3`, `body`, `bodyEmphasis`, `callout`, `caption`, `metricPrimary`, `metricSecondary`, `button`, `badge` |
| layout | `space.0/1/2/3/4/5/6/8/10/12`, `size.hitMinimum`, `size.icon.{small,regular,large}`, `radius.{small,control,card,sheet,pill}` |
| motion | `instant`, `quick`, `standard`, `routeReveal`, `mapCamera`, `celebration`, `spring` |

Light, dark, Increased Contrast, and opaque-fallback variants are required for
every surface/ink combination used in product chrome. Normal text requires a
minimum 4.5:1 contrast ratio, large text and controls 3:1, and focus treatment
3:1 against adjacent surfaces. Colour never carries the only state meaning.

## Motion and density

No required transition exceeds 0.8 seconds. Reduce Motion replaces route/map/
counter/spring effects with a 0.15-second crossfade or discrete update. Cards
prioritize tonal separation and a hairline border before shadows; dark mode
uses minimal shadow. Map overlays reserve space for route and attribution.

## Token verification

Unit tests calculate contrast, verify light/dark/opaque resolution, route dash
and non-colour state distinctions, reduced-motion output, 44 pt controls, and
that every public component accepts only semantic styling inputs.

# ShapeRoom State, Accessibility, and Motion v0.2

Status: `FROZEN_FOR_IMPLEMENTATION`  
Supersedes: `StateAccessibilityMotion.v0.1.md`

## Shared presentation states

Every asynchronous surface explicitly renders `idle`, `loading`, `content`,
`empty`, `offline`, `restricted`, `error`, or `success`. Loading preserves the
last valid layout and becomes a clear slow-state after eight seconds. Retry is
idempotent. Errors omit coordinates, source-app names, identifiers, CloudKit
records, purchase payloads, and raw files.

`restricted` distinguishes iCloud unavailable, permission denied, entitlement,
quota, and unsupported capability. A room iCloud restriction keeps Create,
Results, and Me usable. A permission prompt follows an in-context primer only.

## Accessibility contract

- Support all Dynamic Type accessibility sizes without caps. At large sizes,
  horizontal controls and metrics stack; dock labels remain visible; sheets and
  long screens scroll.
- Reading order is title, state, essential content, primary action, secondary
  action. Decorative artwork is hidden. Controls announce an outcome, not an
  icon name.
- Route previews expose one summary; vertices are not focusable. Status uses
  text, icon, and pattern/shape in addition to colour.
- All controls are at least 44 × 44 pt with deterministic Switch Control and
  keyboard order. Essential flows have a non-drag/non-precise-drawing path.
- Respect Bold Text, Button Shapes, Differentiate Without Color, Smart Invert,
  grayscale, Increased Contrast, Reduce Motion, and Reduce Transparency.
- After an error, focus moves to its title; after success, focus moves to the
  resulting object or primary continuation.

## Motion substitutions

| Interaction | Standard | Reduce Motion |
| --- | --- | --- |
| Route completion | route reveal, max 0.65 s | complete route plus 0.15 s fade |
| Candidate selection | short ink/border emphasis | instant ink/border change |
| Map camera | max 0.45 s ease | direct camera update |
| Result | one route pulse and count | static result plus crossfade |
| Liquid surface | state-aware morph | opaque/discrete surface update |

No flashing, looping, parallax, particle effect, or high-frequency location
animation is allowed. Haptics supplement but never replace visible/spoken state.

## Required automated proof

UI tests launch an accessibility Dynamic Type configuration and a forced opaque
surface configuration; they assert visible labels, hittable controls, route
result transition, and dock reachability. Component tests cover enabled,
disabled, loading, selected, error, high-contrast, reduced-motion, and reduced-
transparency variants. Screenshots are retained for light/dark/AX review.

# ShapeRoom Liquid Navigation v0.1

Status: `FROZEN_FOR_IMPLEMENTATION`

## Adapter contract

`SRSurfaceChrome` and `SRNavigationChrome` select one of these modes without
changing hierarchy, spacing, hit targets, icon/label pairings, or navigation
behaviour:

| Condition | Mode |
| --- | --- |
| iOS 26+, normal transparency/contrast | restrained Liquid Glass surface |
| iOS 18–25 | crafted capsule/tonal fallback surface |
| Reduce Transparency | opaque semantic surface |
| Increased Contrast or insufficient sampled contrast | opaque high-contrast surface |

Liquid Glass is an enhancement, not an identity dependency. It may be used for
the persistent dock, navigation header, map controls, and bottom sheets, never
as a translucent layer that hides route/map labels or makes text contrast
non-deterministic. The fallback must look intentional and product-quality—not a
stock tab bar or a temporary rectangle.

## Interaction

Selection may use brief shape/ink emphasis. Reduce Motion uses a discrete or
0.15-second fade. The dock has four equal reachable targets, visible labels,
selected accessibility trait, safe-area clearance, and no material-only state
signal.

## Proof

Component tests assert the mode resolver for OS availability, Reduce
Transparency, and contrast conditions. UI tests force opaque fallback and
capture the dock/header/sheet while asserting identifiers, labels, visibility,
and hitability. Light/dark captures prove the fallback and liquid modes retain
the same information architecture.

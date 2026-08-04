# ShapeRoom Design Baseline v0.1

Status: `FROZEN_FOR_IMPLEMENTATION`  
Effective: 2026-08-06  
Master input SHA-256: `9a26a15ad9522dea80def6531e305ffd23d6831db247ddb3a6121b02c62bf824`

## Purpose

ShapeRoom is a warm, lively GPS-art running product: a person makes a shape,
finds a runnable route, completes it with their preferred recorder or Guide
Only, and optionally adds a privacy-safe result to a small private room. The
visual system must feel friendly and crafted without becoming childish, generic
SaaS, or a neon performance dashboard.

This baseline supersedes prior design direction where it conflicts. It is the
normative source for the entry model, product information architecture, visual
quality bar, accessibility, icon, font, and liquid/fallback navigation rules.

## Non-negotiable product entry

- A person can create local routes, keep a local profile, use Results, and use
  Me without Sign in with Apple, email/password, or any other app account.
- First launch shows local onboarding, never an authentication gate and never a
  system permission prompt. A nickname and supplied avatar style are local
  profile choices; a sensible default and Skip path are available.
- Rooms uses the device's iCloud/CloudKit availability only when a person tries
  to create, join, or synchronize a private room. It must offer retry and local
  continuation, not an unrelated identity provider.
- Local onboarding state, quota, entitlement, room membership, and profile
  state are distinct concepts. This design contract does not collapse them into
  one "signed in" state.

## Information architecture

The only persistent destinations are, in order: **Create**, **Rooms**,
**Results**, and **Me**. Run is a focused in-flow experience launched from a
saved/received route or room challenge and returns to Result detail. It is not
a persistent fifth destination or tab. Product chrome is ShapeRoom-owned; a
stock `TabView`, stock navigation bar, or system-only symbol set is not final
product chrome.

## Visual quality and truthfulness

- Use semantic tokens, the component inventory, and actual custom assets.
  Feature code must not invent raw colors, type sizes, material recipes, corner
  radii, shadows, or icon names.
- SF Symbols may be used only for temporary development diagnostics or explicit
  platform-owned system UI. They are prohibited in final tab, navigation,
  route, room, result, privacy, Pro, and primary-action chrome.
- A custom font is not considered integrated until the bundled files, exact
  license, postscript names, registration result, and fallback behavior are
  recorded. A font slot without those files is a truthful asset blocker, not a
  completed custom-font claim.
- A generated or supplied icon is not complete until it is in the app asset
  catalogue, appears in light and dark mode, and passes small/large visual and
  accessibility checks. No empty or alias-only image set is accepted.

## Required evidence

Automated acceptance must cover a fresh local onboarding path; the four
destinations; Create-to-Run-to-Results; iCloud-unavailable Rooms; result and
recap screens; light/dark; accessibility Dynamic Type; Reduce Motion; and
Reduce Transparency fallback. Screenshot artifacts support, but never replace,
semantic UI assertions for text, visibility, hit target, and state transition.

## Linked normative documents

- `NavigationAndScreens.v0.3.md`
- `UXPrinciples.v0.2.md`
- `VisualDirection.v0.2.md`
- `DesignTokens.v0.2.md`
- `StateAccessibilityMotion.v0.2.md`
- `BrandSystem.md`, `ColorSystem.md`, `TypographySystem.md`
- `IconographySystem.md`, `ComponentInventory.md`, `FontStrategy.md`
- `LiquidNavigation.v0.1.md`, `ScreenSpecs.v0.1.md`

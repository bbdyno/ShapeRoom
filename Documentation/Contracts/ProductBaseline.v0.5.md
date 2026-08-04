# ShapeRoom Product + Implementation Baseline v0.5

Status: `APPROVED_FOR_IMPLEMENTATION`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06
Authoritative request SHA-256: `9a26a15ad9522dea80def6531e305ffd23d6831db247ddb3a6121b02c62bf824`
Supersedes: `ProductBaseline.v0.4.md`

This baseline supersedes every incompatible account-gate, Sign in with Apple,
navigation, monetization, social, design, and completion requirement in v0.4 or
an older document. ShapeRoom is a separate app from AFTERPACE. AFTERPACE itself
is not modified; this repository owns only a versioned export bridge.

## Normative set and precedence

1. The request captured by `.notdone/requests/SR-REBUILD-003.md` is authoritative.
2. Its model-only amendment requires Sol/xhigh for orchestration, product,
   design, plan review, and independent review, and Terra/xhigh for native
   planning, implementation, and self-verification.
3. This baseline and the following same-goal revisions are normative:
   `DomainContract.v0.2.md`, `Ownership.v0.4.md`,
   `Documentation/Product/RoomMechanics.v0.2.md`,
   `Documentation/Product/Monetization.v0.3.md`, and
   `Documentation/Design/NavigationAndScreens.v0.3.md`.
4. Older documents are historical evidence only where they conflict with this
   set. Workers must report `CONTRACT_CHANGE_REQUIRED` rather than reinterpret a
   frozen rule.

## Product promise and entry

ShapeRoom turns a chosen shape into a runnable course and lets trusted people
run that shape in their own regions, submit privacy-filtered results to a small
private room, reveal them together, and create a recap.

- Personal route creation, saved projects, local results, profile settings, and
  basic import/guidance work without membership or authentication.
- A first launch enters local onboarding, not an account gate or paywall.
- Onboarding creates a durable local profile with nickname, avatar, preferred
  language, visibility scope, and completion state. No email/password flow or
  custom authentication server exists.
- Sign in with Apple is not required and is outside this MVP's production entry
  path.
- Creating, joining, or synchronizing a room requires an available iCloud
  account because rooms use CloudKit and CKShare. iCloud unavailability never
  blocks local Create, Results, or Me capabilities.
- A CloudKit profile is an opaque, room-scoped projection of the local profile;
  it is not a public identity or authentication subject.
- Demo/debug fixtures require explicit development launch configuration and
  never seed production state.

The root navigation is exactly `Create`, `Rooms`, `Results`, and `Me`. Tracking,
HealthKit import, Guide Only, completion review, and sharing are contextual
flows, not a fifth destination or a `Run` tab.

## Required connected journey

1. Complete or resume local onboarding without an account or permission prompt.
2. Choose a template, one-line sketch, text/initials, entitled natural-language
   input, or entitled image/multiline input and create canonical `ShapeSpec`.
3. Choose current location or a searched, map-centered, or dropped-pin region;
   explain location use before requesting When In Use authorization.
4. Choose a distance preset or entitled custom distance, then Standard,
   Precision, or Pro Labs as entitled.
5. Use `RouteProvider` through MapKit to generate, validate, score, compare, and
   honestly reject road-aware candidates. Synthetic fixtures are explicit.
6. Persist a selected `RouteProject`, then consume the applicable quota exactly
   once. A failure, cancellation, or validator rejection consumes nothing.
7. Save, export/import a Route Capsule, share a privacy-masked planned route,
   Follow it, Remix near the recipient, or Fork when Pro.
8. Choose a preferred recorder/read-only HealthKit import, GPX, supported file
   boundary, Guide Only, or manual completion with an explicit proof grade.
9. Match planned and actual paths locally, review the completion, and approve a
   separate sanitized share preview.
10. Keep the result local or submit approved metadata to a private room, perform
    Blind Reveal, react, and view a basic or entitled advanced recap.

## Route and local intelligence

The required route stack is `ShapeSpec`, `ShapeInput`, `ShapeInterpreter`,
`RouteProvider`, `MapKitRouteProvider`, `SyntheticRouteProvider`,
`RouteSearchEngine`, `RouteValidator`, `RouteScorer`, `CanvasFinder`, and
`PrivacyMasking`.

- MapKit is the production map and road-routing default behind `RouteProvider`.
- Core ML and Vision are local adapters. Foundation Models may translate natural
  language into structured intent only when the runtime reports support.
- No external LLM is required. Unsupported intelligence fails honestly and
  retains a deterministic template/sketch/text path.
- Standard, Precision, and Pro Labs are capability modes, not guarantees of
  feasibility or safety. Candidate comparison exposes distance, score, and
  trade-offs.
- Route Capsule semantics are frozen in `DomainContract.v0.2.md`: normalized
  shape/result geometry, privacy-masked planned-course geometry, and recorded
  workout GPS are distinct and must never collapse into one representation.

## Import-first workout contract

ShapeRoom is not an independent workout recorder.

- It never creates `HKWorkoutSession`, writes a workout/route to HealthKit,
  updates rings, or publishes heart rate, calories, pace, source app, HealthKit
  UUID, exact timestamp, or raw workout coordinates.
- HealthKit access is read-only and limited to Workout and Workout Route after a
  saved route and explicit primer.
- Required states include permission denied/revoked, route missing, no match,
  multiple matches, duplicate import, GPX import, malformed/unsupported FIT and
  TCX boundaries, Guide Only temporary local trace, and manual completion
  without route proof.
- `WorkoutImportKit`, `CompletionMatchingKit`, `RouteGuidanceKit`,
  `WorkoutFileImportKit`, and `PublishedResultKit` implement this boundary.
- Publishing always requires a separate sanitized preview and explicit approval.

## Social and server boundary

Social behavior is defined by `RoomMechanics.v0.2.md`: invitation-only rooms of
at most 12 people, Same Shape Different City, Blind Reveal, Follow, Remix,
Challenge, Guest Route Pass, one-line messages, emoji reactions, block/report,
and recaps. There is no public search, follower graph, feed, leaderboard, DM,
free-form chat, photo feed, or live member location.

There is no independently deployed custom server. Production persistence uses:

- CloudKit Private Database for profile settings, quota/entitlement cache,
  block list, favorites, import snapshots, and route project metadata;
- CloudKit Shared Database and CKShare for room, membership, challenge,
  ShapeSpec share, route-share metadata, completion metadata, reaction, and
  recap metadata;
- minimal CloudKit Public Database for global templates, feature flags, notices,
  and report-intake metadata;
- StoreKit 2, APNs, and local notifications only as their capabilities require.

Every CloudKit record type has a documented size budget and boundary test. Raw
location streams, workout routes, health samples, exact home area, and original
personal media are prohibited. Production and mock implementations exist for
all repositories named in `Ownership.v0.4.md`, with an explicit iCloud-
unavailable state and no fabricated synchronization.

## Monetization

`Monetization.v0.3.md` is normative. ShapeRoom is a free download with Pro
monthly/yearly products, Founding Offer-ready configuration, restore, manage-
subscription entry, and win-back-ready entitlement architecture. StoreKit is
the pricing and entitlement authority. Safety, privacy, received-route Follow,
room joining/participation, HealthKit connection, and basic completion are never
paywalled. Expiry or revocation never deletes user data.

## Design and accessibility

The implementation must use the approved design contract and code in
`Modules/DesignSystem/**`: brand and semantic colors, light/dark modes, spacing,
radius, typography, motion, elevation, material, privacy, cards, avatars,
buttons, chips, custom tab/navigation, map overlays, and bottom sheets.

- The direction is cute, warm, intimate, lively, and refined, with running and
  art energy; it must not copy Setlog or resemble generic SaaS/fitness chrome.
- Primary tab, room, challenge, route, privacy, Pro, result, and sharing icons
  are final custom assets, not SF Symbols or primitive placeholder geometry.
- A legally bundleable custom-font strategy supports Korean, English, Dynamic
  Type, and fallback. A font slot without an actual approved font is not
  typography completion.
- Supported OS versions use liquid-style surfaces/navigation; other versions
  use a polished glass/blur/capsule or system fallback through adapters.
  Reduce Transparency, Increased Contrast, dark mode, and Reduce Motion are
  first-class states.

## Completion and evidence

Completion is governed by `.notdone/contracts/SR-REBUILD-003.completion.json`.
It requires successful Tuist generation, simulator build, unit/integration/UI
tests, connected core/social/monetization flows, both CloudKit and mock
repositories, iCloud fallback, applied design system, actual custom icons and
fonts, liquid/fallback navigation, screenshot proof, and NotDone validation.
Source-marker or worker-prose checks are never behavioral proof.

The only reportable final states are `LOCAL_MVP_COMPLETE`,
`LOCAL_MVP_COMPLETE_AWAITING_EXTERNAL_ASSETS`,
`LOCAL_MVP_COMPLETE_AWAITING_EXTERNAL_EVIDENCE`, and
`BLOCKED_WITH_EXACT_CAUSE`. Missing final icons or fonts cannot be reported as
`LOCAL_MVP_COMPLETE`.

# ShapeRoom Product + Implementation Baseline v0.4

Status: `APPROVED_FOR_IMPLEMENTATION`
Parent goal: `SR-MVP-002`
Effective: 2026-08-04
Supersedes: `ProductBaseline.v0.3.md`

This baseline adds the product-entry, social identity, custom visual system,
and verification requirements omitted from v0.3. `Monetization.v0.2.md`,
`Ownership.v0.3.md`, `NavigationAndScreens.v0.2.md`, and
`ReferenceAudit.v0.1.md` are normative.

## Product entry and social identity

- A signed-out production launch is blocked by the account gate. It cannot
  enter the social app, seed a member, or show main destinations.
- Sign in with Apple is the production identity path. The Apple subject remains
  private to MemberData/app composition; RoomData receives a separate opaque
  social profile ID.
- The explicit Demo account and seeded repositories require launch flags.
  Production accounts start with empty project/room state.
- Sign-out and account deletion clear account-scoped sensitive caches and queued
  room synchronization state.

## Required integrated vertical slice

1. Enter through the account gate and persist a stable member profile.
2. Select template, sketch, natural-language/text/photo input as entitled.
3. Choose current, searched, map-center, or dropped-pin location.
4. Explain and request location only after the Current action.
5. Generate and render road-aware Apple MapKit walking candidates on the map.
6. Persist the selected project before consuming its Standard/Precision quota.
7. Use a preferred recorder/read-only Health import, GPX, Guide Only, file
   import, or manual completion with explicit proof differences.
8. Approve a separate normalized share artifact, contribute it to an
   invitation-only room, react, and review the group canvas.
9. Schedule local reminders only from an explicit post-room action.
10. Compare Free/Pro, purchase configured StoreKit products, and restore an
    existing entitlement without a launch-time paywall.

## Map and local intelligence

Apple MapKit is the free/global iPhone default. CoreML and Vision provide the
all-device local shape path; Foundation Models may convert text to structured
intent only when locally available. Optional ML Kit is an adapter, not a
mandatory dependency. External LLM availability is never required. Intelligence
returns shape intent; MapKit returns road geometry.

## Workout import-first override

- ShapeRoom never creates an `HKWorkoutSession`, writes workouts/routes, updates
  rings, or claims calories/heart rate tracking.
- HealthKit access is read-only, follows a saved route and an explicit import
  choice, and is limited to Workout and Workout Route.
- Guide Only owns local cues and a deletable temporary trace; it is not a
  workout recorder.
- Required failure states include denied/revoked permission, no route, no
  match, multiple matches, malformed GPX/FIT/TCX, duplicate import, and manual
  completion without route proof.

## Data and server boundary

- Business data flows through repository protocols. Runtime production
  repositories are empty and account-scoped; explicit Demo repositories seed
  meaningful candidates, rooms, missions, completions, reactions, and recaps.
- CloudKit Private/Shared Database plus CKShare is the remote boundary. There
  is no mandatory custom server.
- HealthKit identifiers, source application, exact timestamps, raw metrics,
  pace, calories, heart rate, authentication subjects, and absolute workout
  coordinates never enter CloudKit.
- Only `PublishedResultKit` output—normalized art and coarse approved completion
  state—may enter the room/cloud publish path.

## Visual and interaction baseline

- ShapeRoom owns its dock, cards, chips, input treatment, state surfaces,
  confirmations, and full-screen Pro/result composition.
- Warm canvas, deep route ink, electric route lime, and social coral are semantic
  product colors. Arbitrary direct colors and blur-heavy material stacks are not
  allowed in feature UI.
- Stock `TabView`, segmented `Picker`, `List`, duplicate navigation titles, and
  permission prompts on launch are rejected product chrome.

## Completion evidence

Completion requires contract scans, generated-project validation, a signed
simulator build-for-testing, all module/integration tests, three product UI
tests (account/permission, Create-to-Result, Rooms, Free/Pro), retained visual attachments,
and honest separation of simulator proof from CloudKit/APNs/physical-device
evidence. Source string presence alone is never completion.

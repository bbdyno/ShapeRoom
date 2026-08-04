# ShapeRoom Product + Implementation Baseline v0.3

Status: `APPROVED_FOR_IMPLEMENTATION`
Parent goal: `SR-MVP-002`
Effective: 2026-08-04
Supersedes: `ProductBaseline.v0.2.md`

This revision records the user's explicit contract change after the v0.2
implementation incorrectly treated production capabilities as non-goals.
The original master request remains authoritative; a passing static marker or
the absence of a framework API is not product evidence.

## Required integrated vertical slice

The application must expose a connected user flow, backed by repositories:

1. Select a template, sketch, natural-language/text/photo input as entitled.
2. Choose current location, searched location, map center, or dropped pin.
3. Request location permission only after an explanatory primer.
4. Generate road-aware walking candidates with Apple MapKit, while retaining a
   clearly labeled offline Demo fixture.
5. Inspect candidate geometry and metrics on a map, then choose a preferred
   workout app + HealthKit import, GPX export, Guide Only, or manual import.
6. Match an imported workout or Guide Only local trace to the planned route,
   review the result, and explicitly create a sanitized share artifact.
7. Follow a received route or contribute a normalized completion to a private
   room mission without exposing live member location or raw recorded GPS.
8. Produce reactions and a basic/advanced group canvas recap from repository
   state.
9. Schedule local mission reminders and expose CloudKit remote-change/deep-link
   boundaries without claiming unverified production push delivery.

## Map and intelligence boundary

- Apple MapKit and CoreLocation are the default global iPhone implementation.
- CoreML and Vision provide the deterministic all-device shape-processing
  path. Foundation Models may convert natural-language intent into structured
  shape and route preferences only when the runtime reports availability.
- Intelligence adapters never invent or return recorded GPS. MapKit constructs
  road routes; deterministic validation checks distance, continuity, safety
  constraints, and shape similarity.
- External LLM service availability is not required for creation or Demo Mode.

## Workout import-first override

- ShapeRoom does not create an `HKWorkoutSession`, write workouts or routes to
  HealthKit, update activity rings, calculate calories/heart rate, or compete
  with the member's preferred workout recorder.
- HealthKit access is read-only and requested only after a route exists and the
  member chooses import. The minimum read types are Workout and Workout Route.
- Guide Only may show current location, planned route, next cue, remaining
  distance, and off-route guidance, and may keep a deletable temporary local
  trace. It never represents itself as a workout recorder.
- Required states are route present/missing, no match, multiple matches,
  denied/revoked authorization, duplicate import, external source without a
  route, malformed file, and manual completion without route proof.
- Import fallback order is HealthKit workout route, Guide Only local trace,
  GPX, FIT boundary, TCX boundary, then manual completion.

## Data boundary

- Feature models depend on repository protocols rather than concrete CloudKit
  or fixture types.
- Demo repositories ship meaningful sample projects, candidates, rooms,
  members, missions, completions, reactions, and recaps.
- Local persistence remains functional offline. CloudKit/CKShare is an adapter,
  not a silent alias for an in-memory repository.
- Raw workout GPS stays local; only normalized or privacy-masked planned route
  data can cross the room/share boundary.
- HealthKit identifiers, source application, exact workout timestamps, raw
  metrics, pace, calories, heart rate, and absolute workout coordinates never
  enter CloudKit. Room submission requires explicit confirmation and produces
  a separate `PublishedShapeResult` with irreversible normalized artwork and a
  coarse completion band. Until App Review policy is confirmed, the
  conservative fallback shares only mission/ShapeSpec identity and an approved
  completion state.

## Monetization

`Documentation/Product/Monetization.v0.2.md` is normative for pricing,
entitlements, quota accounting, paywall placement, StoreKit identifiers, and
initial-launch exclusions.

## Completion evidence

Completion requires generated-project validation, a simulator build, module
and integration tests that assert repository state and quota consumption, and
UI smoke plus visual evidence for the integrated Create, Run, Rooms, and Me
surfaces. Framework zero-match checks and string-presence checks are not
completion evidence.

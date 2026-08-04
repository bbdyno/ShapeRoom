# ShapeRoom ownership contract v0.2

Status: `APPROVED_FOR_IMPLEMENTATION`
Effective: 2026-08-04
Supersedes: `Ownership.v0.1.md`

- `Domain` owns canonical normalized shapes, local route value types, and route
  capsule identities. It has no framework or persistence dependency.
- `ShapeIntelligence` owns structured shape intent and local CoreML, Vision,
  optional Foundation Models, and optional ML Kit adapter boundaries.
- `RouteCore` owns MapKit walking-route planning, geographic candidates, anchor
  resolution, validation, and deterministic offline fixtures.
- `WorkoutImportKit` owns read-only HealthKit Workout and Workout Route import.
  It never writes HealthKit data or creates an `HKWorkoutSession`.
- `RouteGuidanceKit` owns Guide Only location/cue state and temporary local
  traces. It is not a workout recorder.
- `WorkoutFileImportKit` owns local GPX/TCX parsing and the explicit FIT decoder
  availability boundary.
- `CompletionMatchingKit` owns local planned-versus-imported path matching and
  explainable coarse confidence.
- `PublishedResultKit` is the only module allowed to convert a local result
  into explicitly approved, normalized publishable content.
- `RoomData` owns repository protocols, local persistence, offline mutations,
  seeded demo rooms, missions, reactions, and recaps.
- `CloudData` owns CloudKit Private/Shared Database and CKShare synchronization.
  It accepts publishable normalized content only and never raw workout data.
- `PurchaseKit` owns StoreKit entitlements, persistent quota accounting, and
  capability rules. StoreKit display prices are authoritative.
- Feature modules own user intent and UI state. The app root owns dependency
  composition and shared navigation, not business-data mutation.

Raw GPS, HealthKit identifiers/source/exact timestamps, heart rate, calories,
pace, and original media never cross the CloudData boundary.

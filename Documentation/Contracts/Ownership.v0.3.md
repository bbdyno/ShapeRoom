# ShapeRoom ownership contract v0.3

Status: `APPROVED_FOR_IMPLEMENTATION`
Effective: 2026-08-04
Supersedes: `Ownership.v0.2.md`

- `Domain` owns canonical normalized shape and route identities.
- `MemberData` owns durable local member profiles, account-session persistence,
  profile updates, sign-out, and local account deletion state.
- `FeatureAccount` owns Sign in with Apple, the explicit Demo authenticator, the
  signed-out gate, and account/profile intent. It does not own room data.
- The app composition root hashes the private authentication subject into a
  separate stable social identity and scopes room files per social profile.
- `ShapeIntelligence` owns deterministic intent plus local CoreML/Vision,
  optional Foundation Models, and optional ML Kit adapter boundaries.
- `RouteCore` owns Apple MapKit walking-route planning, anchor resolution,
  candidate validation, and explicit deterministic offline fixtures.
- `WorkoutImportKit`, `WorkoutFileImportKit`, `RouteGuidanceKit`, and
  `CompletionMatchingKit` own read-only completion acquisition and local proof.
  None creates a workout session or writes HealthKit.
- `PublishedResultKit` is the sole local-result to approved normalized-payload
  conversion boundary.
- `RoomData` owns repository contracts, per-account local room persistence,
  missions, exact-member safety actions, completions, reactions, and recaps.
  Its production factory starts empty; seeding is an explicit Demo factory.
- `CloudData` owns CloudKit Private/Shared Database and CKShare synchronization.
  It never accepts raw workout GPS or authentication subjects.
- `PurchaseKit` owns StoreKit entitlements, localized offers, purchase restore,
  durable quota accounting, and capability resolution.
- Feature modules own UI state and user intent. `DesignSystem` owns tokens and
  product chrome; the root composes dependencies and navigation.

Logout and account deletion clear member-scoped room caches, accepted-share
references, and queued CloudKit mutations. Raw GPS, HealthKit source IDs/exact
timestamps, heart rate, calories, pace, authentication subjects, and original
media never cross the CloudData boundary.

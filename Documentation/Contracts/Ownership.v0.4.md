# ShapeRoom ownership contract v0.4

Status: `FROZEN`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06
Supersedes: `Ownership.v0.3.md`

This revision removes production account-session, Sign in with Apple, and
signed-out gate ownership. Local use has a durable local profile; iCloud is a
capability boundary for rooms, not an application login.

## Identity and composition

- `MemberData` owns `LocalUserProfile`, local persistence, profile editing,
  onboarding completion, nickname, avatar choice, preferred language,
  visibility scope, blocked-user identifiers, report state, and projections of
  quota, entitlement, and room-membership state. It owns no authentication
  subject or signed-in/signed-out state.
- `MemberData` defines the `CloudUserProfileRepository` contract. `CloudData`
  exposes a room-scoped `CloudProfileProjectionStore` over opaque projection
  values without importing `MemberData`. App composition owns the
  `CloudUserProfileRepositoryAdapter` that conforms to the MemberData contract
  and delegates to that CloudData store, avoiding a target cycle.
  Visibility values are `localOnly` and `roomMembers`; there is no public scope.
- `FeatureOnboarding` creates or resumes the local profile and explains product,
  privacy, and optional capabilities. It does not authenticate or issue system
  permission prompts on launch.
- `FeatureProfile` owns Me-screen intent for profile, language, privacy, block,
  reports, quota, entitlement, restore, manage subscription, and local-data
  deletion.
- `FeatureAccount` is not a production entry dependency. Existing account/demo
  code may only be removed, migrated, or isolated behind explicit development
  configuration; it cannot gate the root application.
- The app composition root owns dependency construction, local installation
  identity, environment selection, and navigation. It does not mutate business
  data directly.

Resetting the local profile deletes local profile-linked sensitive caches after
confirmation. It does not pretend to delete CloudKit shared records owned by
other participants. Leaving rooms, deleting CloudKit profile projections, and
local reset are distinct operations with distinct outcomes.

## Shape, route, import, and publication

- `Domain` owns canonical immutable values and the representation boundaries in
  `DomainContract.v0.2.md`; it has no UI, framework, or persistence dependency.
- `ShapeIntelligence` owns deterministic interpretation plus local Core ML,
  Vision, optional Foundation Models, and adapter capability reporting. It
  returns structured intent, not road geometry.
- `RouteCore` owns `RouteProvider`, MapKit and Synthetic providers, anchor
  resolution, search, Canvas Finder, candidate validation/scoring, privacy mask
  invocation, and honest no-route results.
- `ShareKit` owns Route Capsule v1/v2 import/export, integrity validation,
  capability negotiation, and the explicit planned-course sharing envelope.
- `RouteProjectRepository` is defined at the route/domain boundary. Its local
  implementation owns full projects and geographic candidates; the CloudKit
  adapter stores permitted project metadata only.
- `WorkoutImportKit` owns read-only HealthKit Workout and Workout Route access.
- `WorkoutFileImportKit` owns GPX import and explicit FIT/TCX capability/error
  boundaries.
- `RouteGuidanceKit` owns Guide Only cues and deletable temporary local traces;
  it never creates a HealthKit workout.
- `CompletionMatchingKit` owns local planned-versus-observed matching,
  completion bands, ambiguity, and explainable proof grades.
- `PublishedResultKit` is the sole conversion boundary from a local completion
  to an approved normalized publication payload.
- `AfterpaceBridge` owns a versioned export payload assembled only from fields
  allowed by `PublishedResultKit`; it never modifies AFTERPACE.

## Rooms, CloudKit, and notifications

- `RoomData` owns `RoomRepository`, room/member/challenge state machines,
  memberships, invitations, sanitized submissions, Blind Reveal visibility,
  reactions, one-line messages, report/block behavior, and recap models.
- `CloudKitRoomRepository` in `CloudData` owns Private/Shared Database and
  CKShare operations, conflict handling, remote-change intake, retry policy, and
  iCloud capability reporting. It accepts only Domain-approved share values.
- `MockRoomRepository` owns deterministic simulator/test fixtures and is never a
  production seed factory.
- `ResultPublishingRepository` coordinates approved `PublishedShapeResult`
  persistence; it cannot accept local workout/import types.
- `CloudData` owns the minimal Public Database adapters for templates, feature
  flags, notices, and report-intake metadata. Public discovery of people or
  rooms is prohibited.
- `UserNotifications` adapters own explicit local reminders and APNs/deep-link
  boundaries. RoomData owns the reminder intent; notification delivery does not
  mutate room truth.

iCloud-unavailable behavior is an explicit repository state. Local creation,
local results, cached read-only room summaries where valid, and retry guidance
remain available; create/join/submit never report remote success without it.

## Purchase and quota

- `PurchaseKit` owns StoreKit 2 product loading, transaction observation,
  entitlement state, purchase, restore, manage-subscription entry, Founding and
  win-back offer capability, and Free/Pro capability resolution.
- `EntitlementRepository` exposes verified StoreKit-derived state. Keychain and
  CloudKit values are caches only and never grant Pro against StoreKit truth.
- `UsageQuotaRepository` owns idempotent successful-project consumption,
  refinements, Precision Preview, Guest Route Pass exemption, cycle identity,
  local persistence, keychain anti-rollback state, CloudKit reconciliation, and
  conflict audit.
- Features ask PurchaseKit for a capability decision; they do not duplicate
  tier limits or decrement counters.

## Design and feature boundaries

`DesignSystem` owns tokens, custom assets, typography registration, reusable
components, surface/navigation adapters, and accessibility behavior. Feature
modules own screen composition and user intent. The stable feature destinations
are `FeatureCreate`, `FeatureRooms`, `FeatureResult`, and `FeatureProfile`;
tracking/import/review and paywall are contextual flows.

No module may pass raw GPS, HealthKit UUID/source/exact timestamp, heart rate,
calories, pace, original media, authentication subject, or exact home area into
CloudData, RoomData publication, analytics, logs, or AFTERPACE export.

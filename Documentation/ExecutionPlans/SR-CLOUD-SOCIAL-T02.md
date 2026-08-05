# SR-CLOUD-SOCIAL-T02 — Rebuild CloudKit Social Boundary ExecPlan

Status: `READY_AFTER_SOL_PLAN_REVIEW`  
Parent goal: `SR-REBUILD-003`  
Native planning route: `gpt-5.6-terra` / `xhigh`  
Implementation route: `gpt-5.6-terra` / `xhigh`  
Independent verifier: `INTEGRATION_VERIFIER` / `gpt-5.6-sol` / `xhigh` / read-only  
Human verification: `false`

This plan supersedes the implementation guidance of the historical
`SR-CLOUDKIT-T01` for this rebuild task. It neither edits nor re-certifies that
historical plan or any `SR-MVP-002` proof.

## 1. Task ID

`SR-RB-CLOUD-SOCIAL-T01`, whose immutable task contract is
`.notdone/tasks/SR-RB-CLOUD-SOCIAL-T01.json`. This document is the Terra
implementation plan for that task; the implementation worker must not edit the
plan or task JSON.

## 2. Goal

Implement the production-shaped, injected CloudKit and deterministic mock
boundary for invitation-only Shape Rooms: local-profile-to-room projection,
create/invite/accept/join, challenge lifecycle, approved-result submission,
Blind Reveal, reactions, report/block, and recap. The boundary must use typed,
allowlisted CloudKit fields in Private, Shared, and minimal Public databases,
honor every record budget, and retain an honest iCloud-unavailable/offline
state. It must never require application authentication for local use.

## 3. User-visible outcome

A person can continue local onboarding, Create, Results, and Me with a durable
local profile and without an account, iCloud, or CloudKit prompt. At a Rooms
create, invite acceptance, sync, submission, or reaction action, the room
access gate answers iCloud availability before attempting the mutation. An
available host can create an invitation-only room and share it; an accepted
participant writes only their permitted member/result/reaction children in the
accepted custom shared zone. An unavailable account provides retry/settings
guidance and preserves permitted local work or a valid cached read-only room
summary; it never claims a local mutation was shared.

## 4. Non-goals

- No application login, email/password, Sign in with Apple requirement,
  authentication subject, custom backend, Firebase, HTTP fallback, public
  people/room discovery, follower graph, feed, ranking, DM, free-form chat,
  photo feed, live presence, or live member location.
- No `Project.swift`, app composition, entitlement, CloudKit Dashboard,
  signing/container provisioning, notification/deep-link lifecycle, StoreKit,
  purchase/quota implementation, UI, route generation, import, or AFTERPACE
  implementation change. The purchase worker remains the entitlement and
  `UsageQuotaRepository` authority; this task only consumes a typed room-use
  capability snapshot and Guest Route Pass answer.
- No raw GPS or planned-route geography, workout route/sample, HealthKit UUID
  or source, exact workout time, pace, calories, heart rate, home area,
  original media, account identifier, credential, StoreKit transaction ID, or
  arbitrary record blob. No live CloudKit, account, CKShare, Dashboard-role,
  APNs, or two-person test is asserted by automated completion.
- No change outside the exact task paths in section 7 and no Git commit,
  reset, checkout, push, record deletion, schema deployment, or entitlement
  change.

## 5. Common S0 context, owned-path T0/T1, and later integrated S1

ROOT records the common dispatch context `S0` once for the rebuild wave. `S0`
is not a clean-tree or exclusivity claim: it records `git rev-parse HEAD` only
as context, complete `git status --porcelain=v1 --untracked-files=all`, the
request/contract/routing hashes, and the shared worktree byte inventory needed
to identify pre-existing edits. It allows concurrent or interleaved sibling
tasks to change their own disjoint allowlists after dispatch. This task must
not attribute, reject, overwrite, or require the absence of those sibling
changes.

Immediately before its first implementation edit, the worker records task
snapshot `T0`: a sorted, NUL-safe path/type/size/SHA-256 manifest of every
existing file and symlink under the four owned product/config roots in section
7 (`Modules/RoomData/**`, `Modules/CloudData/**`,
`Modules/PublishedResultKit/**`, and `Config/CloudKit/**`), plus explicit absent
root/path markers where applicable. The task proof root is inventoried
separately because writing proof must not appear as a product change.

After implementation and before self-verification conclusions, the worker
records `T1` by the identical owned-product-path procedure. The `T0 → T1`
byte/path comparison is this task's source claim. Every changed/added/deleted
product/config byte must be under those four roots; proof artifacts may change
only under `.notdone/proofs/SR-RB-CLOUD-SOCIAL-T01/**`. Changes elsewhere are
permitted only as independently owned sibling work and are neither included in
nor invalidated by this task's T0/T1 result. If any overlap occurs inside this
task's owned roots, stop and route the ownership collision to ROOT.

The task handoff records `verified_task_snapshot=T1`. After all implementation
tasks converge, ROOT/final verification later freezes a separate integrated,
product-only `S1` across the assembled application source/configuration/build
inputs. This worker does not create or claim that integrated S1. Proof writes
receive their own byte manifest, and the worker recomputes T1 after proof to
show that proof recording changed no owned product/config byte. No step relies
on a new Git commit, handoff SHA, or commit-range comparison.

## 6. Frozen inputs and gates

Read and obey, in precedence order:

1. `.notdone/requests/SR-REBUILD-003.md` and its request SHA.
2. `.notdone/contracts/SR-REBUILD-003.completion.json`.
3. `Documentation/Contracts/ProductBaseline.v0.5.md`,
   `Documentation/Contracts/Ownership.v0.4.md`, and
   `Documentation/Contracts/DomainContract.v0.2.md`.
4. `Documentation/Product/RoomMechanics.v0.2.md` and the applicable frozen
   monetization/entitlement rules supplied by the Purchase task.
5. `Documentation/Contracts/CloudDataContract.v0.1.md`,
   `Documentation/Contracts/RepositoryContracts.v0.1.md`, and
   `Documentation/Contracts/RecordSizeBudgets.v0.1.md`.
6. `Documentation/ExecutionPlans/SR-REBUILD-003.md`, this plan, and the task
   JSON above.

`CloudDataContract.v0.1`, `RepositoryContracts.v0.1`, and
`RecordSizeBudgets.v0.1` are marked proposed for Sol review. Before a worker
uses an interpretation not already frozen by the higher-precedence contract,
ROOT obtains the required Sol/xhigh contract/plan review. A contradiction,
missing Domain v0.2 type, missing Purchase capability contract, or need to
change another owner's path is `CONTRACT_CHANGE_REQUIRED`, not a local
reinterpretation.

## 7. Exact implementation allowlist

The implementation worker may change only these task-contract paths:

```text
Modules/RoomData/**
Modules/CloudData/**
Modules/PublishedResultKit/**
Config/CloudKit/**
.notdone/proofs/SR-RB-CLOUD-SOCIAL-T01/**
```

`Modules/RoomData` owns room models, state machines, repository contracts, the
local/cache implementation, and deterministic mock fixtures.
`Modules/CloudData` owns typed record mapping, injected CloudKit transport,
Private/Shared/minimal-Public adapters, account gating, accepted-zone storage,
bounded queues, and synchronization. `Modules/PublishedResultKit` remains the
sole explicit approval/sanitization conversion from local completion evidence
to an immutable `PublishedShapeResult`. `Config/CloudKit` contains only a
non-secret typed-schema/example configuration. The proof root contains only
redacted evidence.

## 8. Paths that must not change

Do not edit `Project.swift`, `Workspace.swift`, `App/**`, `Tests/**`,
`Harness/**`, `scripts/**`, `.codex/**`, `Documentation/Contracts/**`,
`Documentation/Product/**`, `Documentation/Design/**`, `.notdone/tasks/**`,
`.notdone/requests/**`, `.notdone/contracts/**`, any historical proof/plan,
`Modules/Domain/**`, `Modules/ShareKit/**`, `Modules/PrivacyKit/**`,
`Modules/PurchaseKit/**`, `Modules/MemberData/**`, all feature modules,
`AfterpaceBridge/**`, or generated Xcode/build files. In particular, this task
does not solve stale Harness assertions or application composition; report the
exact owner and failed condition to ROOT.

## 9. Current-state audit and required reconciliation

The current source is a useful implementation base but is not rebuild proof and
does not meet the new contract. Reconcile these concrete gaps rather than
adding compatibility aliases that preserve the prohibited surface:

- `RoomMemberSessionIdentity`, `SignedOutRoomMemberSession`, provider/social
  profile fields, logout semantics, and profile-derived file names embody the
  obsolete account/session model. Replace it with a local-profile-scoped,
  opaque room-member projection supplied at an iCloud-gated room action. It has
  nickname, built-in avatar style, language, room role, and opaque room profile
  ID only; no provider subject or globally searchable identity.
- `RoomChallengeState` (`upcoming`, `joined`, `closed`), raw `RouteCapsule`,
  `NormalizedCompletion.completedAt`, `RoomRecap.routeLogs`, and permissive
  reaction fields cannot implement the frozen scheduled → active → completed
  → revealed → archived lifecycle or the publication boundary. Replace them
  with validated values that reference approved normalized shape/result data,
  coarse proof/completion bands, bounded messages, and no exact workout time.
- Current `CloudMutationRequest`/`CloudRecordEnvelope`, file queues, and
  `AppleCloudKitClient.makeRecord` serialize a generic JSON `payload` `Data`
  blob. Remove that representation and all persisted envelope/blob escape
  hatches. CloudKit reads and writes individual typed allowlisted fields.
- `CloudShareReference.shareURL`, record names/change tags exposed as strings,
  two-scope configuration, cross-scope translation, default local success, and
  CloudKit client construction/record graph assumptions require replacement by
  opaque handles/versions, exact accepted-zone references, explicit
  Private/Shared/minimal-Public operations, and account-scoped unavailable
  behavior.
- The existing CloudKit example contains `normalizedRouteData`,
  `normalizedArtworkData`, exact creation/update/user approval times, and an
  obsolete account phrase. Replace it with the typed V2 record names/fields and
  an external-evidence disclaimer; it contains neither secrets nor dashboard
  mutation instructions.
- Existing tests cover only a subset and currently treat unavailable completion
  submission as confirmed. Replace/add deterministic behavioral tests for the
  full lifecycle, typed fields, budgets, queues, access states, and privacy
  denial. Keep genuine compatible behavior only when it passes the new tests.

## 10. Data classifications and publication boundary

| Class | May enter this task | May persist remotely | Never remotely persist |
| --- | --- | --- | --- |
| Local profile | opaque local scope and selected profile values | room-scoped member snapshot after a successful room action | authentication subject, email, phone, globally public identity |
| Shape/challenge | validated normalized `ShapeSpec`, bounded scheduling and policy | typed normalized stroke/point children and route-share metadata | geographic route, source text/image, capsule blob |
| Local completion | only the non-Codable `ApprovedPublishedShapeResult` passes directly from PublishedResultKit into CloudData's `ResultPublishingRepository` | only extracted typed `PublishedShapeResult` metadata and normalized artwork after capability validation | approval capability, workout GPS, HealthKit/source ID, exact time, metrics, media |
| Cloud synchronization | typed record fields, opaque local IDs, expected version, accepted-zone reference | allowed field set only | `Data`, payload, generic JSON/Base64 envelope, dictionary, asset workaround |
| Safety | opaque target IDs, fixed reason code, local state | private block; narrow Public report intake only if allowed | report text, reporter profile, location, health data |

All public values, requests, results, and errors introduced or changed are
immutable `Codable`, `Equatable`, `Hashable`, and `Sendable` where Codable does
not itself violate the non-persisted capability boundary. Decoders must call
the same validating initializer used in normal construction. The non-Codable,
non-forgeable publication approval capability stays in `PublishedResultKit`
and is passed directly to CloudData's `ResultPublishingRepository`. No
CloudData API accepts a local completion, `LocalRoutePath`, or deserialized
approval claim in its place. RoomData never imports, stores, accepts, or owns
the capability; it receives only the validated sanitized published value/state
after CloudData has enforced approval at the publication boundary.

## 11. Typed record model, graph, and budgets

Schema version `2` is the only writer format. Every record has a typed
allowlist, schema version, validated parent/reference, scope, writer rule, and
pre-enqueue byte/count calculation. Unknown record type/version/field, missing
or wrong parent, wrong scope, non-finite normalized point, invalid writer, or
budget overflow fails closed before local queue insertion. No CloudKit record,
public API, or durable cloud-operation queue holds a blob, `Data`, serialized
envelope, Base64 string, arbitrary JSON, untyped dictionary, or generic asset.

| Database | Typed records and ownership | Maximum application payload |
| --- | --- | ---: |
| Private custom zone | `SRRoom` CKShare root; `SRQuotaCycle`, `SRQuotaEvent`; profile-settings/cache, block, import summary, project metadata, accepted-zone/outbound queue values where contract-permitted | room 1,536 B; quota cycle 1,024 B; quota event 512 B |
| Shared accepted custom zone only | `SRRoomMember`, `SRChallenge`, `SRShapeStroke`, `SRShapePoint`, `SRRouteShareMetadata`, `SRPublishedResult`, `SRResultStroke`, `SRResultPoint`, `SRReaction`, `SRRecap` | member 768 B; challenge 3,072 B; stroke 512 B; point 64 B; route metadata 1,024 B; result 1,536 B; reaction 512 B; recap 4,096 B |
| Minimal Public | read-only `SRTemplateMetadata`, `SRFeatureFlag`, `SRAppNotice`; narrowly write-only `SRReportIntake` after external permission evidence | 1,024 B per logical item |

`SRRoom` is written in the host's Private custom zone and atomically related to
its CKShare. Its shared children are read/written only through the accepted
share's exact custom-zone reference, never the shared default zone. Host-only
writes are room root/challenge/shape/route metadata/recap; a participant writes
only its own `SRRoomMember`, approved result, and reaction when permitted.
`SRReportIntake` carries only report ID, opaque room/member IDs, fixed reason,
coarse day, and app version; no public record ever describes a person or room
for discovery.

Before child creation, deterministically resample only the explicitly approved
normalized share representation to at most 16 strokes and 256 finite
`0...1` points. Enforce the documented one/current challenge, 12 members, 12
results, 12 reactions per result, one recap, and 458,752 B complete active
room-zone aggregate limits, including exact-at-limit and one-over behavior.
The original `ShapeSpec`, capsule, local planned course, imported route, and
workout trace remain local. A V2 Cloud record is fields, references, and child
records—not a serialized Swift value.

## 12. Repository and adapter contracts

Keep feature-facing code dependent on protocols. Define or update the following
narrow, Sendable contracts in their owning modules:

- `RoomAccessGating` returns `ready`, `noICloudAccount`, `iCloudUnavailable`,
  `permissionDenied`, or a similarly typed actionable outcome for a named room
  operation. It does not issue app authentication or mutate a room.
- `RoomRepository` exposes local reads plus create, invite preview/accept/join,
  host challenge transition, atomic reveal, visible reaction, report, block,
  recap, leave/archive, pending state, and bounded remote refresh. It stores
  only already-sanitized remote-result views received from the CloudData
  publication/sync boundary—not provider sessions or raw completions.
- `MockRoomRepository` is an actor with injected clock, UUID/ID source,
  profanity filter, access state, and fixtures for every success/failure path.
  It has no network, filesystem, wall-clock, or random timing dependency and
  is selected only explicitly for tests/preview/Demo.
- `CloudKitRoomRepository` decorates local/cache behavior and synchronizes only
  typed mapped operations through an injected `CloudKitTransport`. Construction
  makes no network call and no default-container call. The transport has
  explicit Private, exact Shared-zone, and restricted Public configuration or
  report methods; it cannot perform a generic database/record payload save.
- `CloudProfileProjectionStore` implements only typed persistence for the
  opaque room-scoped profile projection named in Ownership v0.4. It imports no
  `MemberData` type and has no authentication, discovery, or global profile
  responsibility. The later iOS task owns the App-composition
  `CloudUserProfileRepositoryAdapter` that conforms to MemberData's protocol
  and delegates to this store.
- `ResultPublishingRepository` accepts only the explicit
  `ApprovedPublishedShapeResult` and records a pending operation only after
  local approval. A resumed persisted intent requires a fresh explicit approval
  before upload if the in-memory capability no longer exists.

The task cannot edit `Project.swift`, whose target DAG deliberately has
`CloudData` depend on both `RoomData` and `PublishedResultKit` while `RoomData`
does not depend on `PublishedResultKit`. Therefore `RoomData` must not import
or name `ApprovedPublishedShapeResult`, and it must not expose a direct
`submit(localCompletion:)` convenience. `ResultPublishingRepository` is the
only feature-facing publish entry: the PublishedResultKit value/capability
passes directly into CloudData, CloudData verifies it and maps only its
sanitized published value into typed result records, then refreshes RoomData
with validated published value/state. Neither the capability nor its ownership
passes through RoomData. This preserves the manifest and makes the approval
boundary enforceable without a forbidden project edit.

The production CloudKit transport receives an injected configured container or
database interfaces and wraps callbacks exactly once. It may use a named
container adapter but not `CKContainer.default`, credentials, or initialization
network I/O. Its share preparation exposes an ephemeral system-share action
only after the atomic root/share save succeeds; persisted/public values retain
only an opaque share/accepted-zone handle, never a CKRecord name, participant
identifier, serialized `CKShare`, or share URL.

## 13. Room, challenge, reveal, and recap lifecycle

The repository makes these transitions explicit, validated, monotonic, and
idempotent. A remote revision/server time wins over device-clock disagreement;
no state moves backward.

```text
local profile
  -> RoomAccessGating(room action)
  -> host create (quota capability checked) -> Private SRRoom + atomic CKShare
  -> invite preview -> accept/decline -> exact shared-zone join
  -> challenge scheduled -> active -> completed -> revealed -> archived
  -> PublishedResultKit explicit approval
  -> CloudData ResultPublishingRepository -> typed submit/pending/synchronized
  -> RoomData sanitized published value/state
  -> [Blind] atomic all-result reveal -> visible reaction -> recap
  -> leave/archive (separate from local-profile deletion)
```

- Create validates invitation-only visibility, host snapshot, 1...12 members,
  Free 1/Pro 10 active-room capability, and iCloud. It does not perform a
  purchase; a declined capability returns the Purchase-owned decision. Local
  personal data remains usable if create fails.
- Invite preview distinguishes expired, revoked, full, blocked, malformed,
  already-joined, no-account, permission-denied, and unavailable outcomes. It
  shows only allowed host/room/challenge summary fields. Acceptance stores an
  account-scoped accepted-zone reference before the participant's permitted
  `SRRoomMember` child write.
- Challenge supports Same Shape Different City (normalized shape), Follow
  (explicitly privacy-masked planned route received free), Remix, bounded
  scheduled/repeating Pro host controls, a Pro-host Guest Route Pass, and
  independent recurrence instances. It never upgrades a recipient, consumes
  a personal quota, or turns planned geometry into result proof.
- `ResultPublishingRepository` accepts one approved normalized result per
  policy, rejects late or invalid data, and is idempotent by opaque result ID.
  It writes the typed result records and then refreshes RoomData's sanitized
  remote-result view. Replacement before end is an explicit revision/audit
  path; it never changes the scheduled end.
- A Blind challenge returns only the caller's approved result plus aggregate
  submitted/not-submitted status until `completed`. Reveal is one revisioned
  bulk visibility operation; partial reveal, pre-reveal message/proof/artwork,
  and reaction visibility are invalid. A non-blind result is visible after
  successful submit but still passes the revealed transition before recap.
- Reactions target only visible result/recap data, use a finite allowlist, and
  are idempotent/author-scoped. A one-line message is length-bounded and passes
  the injected profanity adapter (`allowed`, `flagged`, `unavailable`), with
  conservative treatment for unavailable moderation.
- Basic recap is coordinate-free participation/result-grid/count/distance-band/
  reveal summary without rank. It has a typed, bounded advanced-theme/bridge
  eligibility value for a later entitled owner; it emits no video, raw location,
  or AFTERPACE payload in this task.

## 14. Local profile, iCloud gate, entitlement, and safety policy

Local onboarding creates or restores a durable local profile outside this task;
the room layer receives its opaque local scope and selected values only when a
room action is requested. No RoomData or CloudData default can represent
"signed out," create a provider identity, or make an app-wide account gate.
iCloud is required only for room create/join/sync/submit/react/report transport
operations. Cached summaries remain read-only only while their exact account
scope is valid. Demo room data is explicitly launch-configured and never a
production seed or fake sync success.

Room quota is an input from the Purchase-owned capability/usage contract:
Free hosts one active room, Pro hosts up to ten, and joining/base participation,
received Follow, safety/privacy, Health import, and basic completion are never
paywalled. A Pro-host Guest Route Pass grants only the named mission route
capability to a Free participant and consumes neither personal project quota
nor an entitlement. StoreKit truth remains outside this task; caches do not
mint Pro.

Block state is Private and account-scoped. A block prevents relevant future
invite/join/result visibility and hides target content locally where policy
requires. Report immediately hides locally and records pending/sent/failed
state; a network report write occurs only through minimal Public write-only
intake after the separately evidenced role allows it. Neither action exposes
the reporter, changes a ranking, nor becomes a social signal.

## 15. Dependency and ownership graph

```text
Domain v0.2 / ShareKit / PrivacyKit (owned by Route Core)
                 │ approved normalized values only
                 ▼
PublishedResultKit ── ApprovedPublishedShapeResult/capability ──► CloudData
                                                                  │
                                           ResultPublishingRepository
                                                                  │
                                      typed CloudKit publication boundary
                                                                  │
                                    sanitized published value/state only
                                                                  ▼
                                                              RoomData

MemberData local profile ── App adapter ──► CloudData profile-projection store
PurchaseKit capability / Guest Pass ─────────────────► RoomData / CloudData

CloudData / CloudKitRoomRepository
 ├─ Private custom zone + CKShare
 ├─ exact accepted Shared zone
 └─ minimal Public config/report
```

`RoomData` may depend only on its existing approved Domain/PrivacyKit/ShareKit
values; it does not depend on PublishedResultKit. `CloudData` may depend on
RoomData and PublishedResultKit plus the same foundation/domain boundaries.
Neither direction may depend on an App or Feature module, Purchase
implementation, MemberData implementation or protocol, HealthKit, route provider, server
SDK, or UI. If the current target DAG cannot express a needed frozen interface
without editing a forbidden manifest, stop for ROOT rather than creating a
cycle or a shadow type.

## 16. Concurrency, remote changes, and offline queues

All mutable stores, mocks, accepted-zone registries, and queues are actors (or
have a documented equivalent isolation boundary). Capture an expected opaque
version, scope, and account/profile scope before suspension; serialize a
room/result/reaction idempotency key so duplicate taps, callbacks, and replay
cannot duplicate data. Callback bridges honor cancellation and resume exactly
once; no detached retry task or implicit timer owns room truth.

Local mutation succeeds only according to its stated local state. A permitted
syncable operation enters a typed, account-scoped ordered queue after local
success and before remote acknowledgement. Transient unavailable/retryable
errors retain it; permanent validation, quota/capability, block, permission,
or cancellation errors do not retry. A conflict retains the local operation and
returns the current authoritative revision for explicit reconciliation. On
account mismatch, profile deletion, or scope change, cancel in-flight work and
remove only that scope's cache, accepted zones, queues, blocks, reports, and
keys; never upload it under another account or delete remote shared records.

Remote notification intake is a bounded refresh hook only: the app lifecycle
later invokes it with an account-scoped accepted-zone reference. There is no
subscription installation, share acceptance, network call, or remote change
side effect during repository initialization. Offline/unavailable conditions
never fabricate an acknowledgement, advance reveal, or make stale cache appear
as current remote truth.

## 17. Error handling

Use typed, non-sensitive errors/outcomes for invalid local profile/member/room/
challenge/result/reaction, invitation expired/revoked/full/blocked/malformed/
already joined, quota/capability, iCloud unavailable/no account/permission,
offline, conflict(current opaque revision), retryable, cancellation, schema or
migration incompatibility, budget overflow, unavailable moderation, prohibited
publication, report pending/failed, and share/accepted-zone failure. Errors
contain category and, where necessary, opaque IDs/revisions only—never a
coordinate, exact time, CK record/share/participant value, profile subject,
raw payload, credential, or user message.

Malformed remote records quarantine/fail closed and surface a typed migration
or validation error. They do not repair, truncate, decode an old blob, silently
drop a queued local result, or report success. Cancellation returns control to
the initiating context and is not translated to a completed create/join/share/
reveal/submission. Over-budget publication preserves the local result and asks
for an explicit new simplified approved artifact; it consumes no quota.

## 18. Privacy, security, and public-boundary checks

The mapper has one allowlist per record type and validates all incoming keys
before model construction. It enforces normalized finite point coordinates
only in typed point children; fields called or containing latitude, longitude,
CLLocation, local path, recorded sample/GPS, HealthKit, exact workout time,
source application, metric, media, credential, token, secret, record name,
share URL, participant ID, provider subject, or transaction ID are rejected.
Comments and diagnostics must not normalize prohibited data into logs.

Static and behavioral checks prove that no owned production source uses
`CKContainer.default`, a custom server/fallback HTTP client, Firebase, a
generic CloudKit `payload`, public/persisted `Data`, arbitrary JSON/Base64
envelope, generic dictionary, `CKAsset` geometry, a shared-default-zone write,
or a directly accepted local workout type. The Public adapter admits only the
four named record types and permits only config reads plus constrained report
intake; it cannot list rooms/members/results or discover a person.

## 19. Migration, compatibility, and cleanup

Cloud schema V2 typed fields replace the historical V1 opaque envelope. The
implementation must quarantine V1/unknown records and old pending opaque
operations as incompatible; it must not decode, upload, transform, silently
delete, or claim to migrate them. A dual-read, user-retention, and cleanup plan
requires a future approved task. Preserve only source-compatible public APIs
whose semantics meet this plan; remove or make internal obsolete session/blob
APIs rather than offering an escaping compatibility overload.

The common S0 context and task-owned T0/T1 evidence record the compatibility
decision and any migration failure fixture. The later integrated S1 consumes
the accepted task output but is not created by this worker. A local profile
reset clears precisely its local sensitive cache after confirmation. Leaving a
room, deleting the local profile projection, cancelling queue work, and online
remote leave/delete are separate outcomes. This task does not erase unrelated
local profiles, other-account cache, or any remote record as cleanup.

## 20. Required edge-case matrix

Cover at least the following deterministic boundaries:

- local profile available versus no iCloud account, unavailable, permission
  denied, changed account, stale valid cache, and explicit Demo;
- Free active rooms 0/1/2 and Pro 9/10/11; member capacity 1/12/13; duplicate
  host/member, host-only write, participant own/not-own child write;
- invite valid, expired, revoked, full, blocked in both directions, malformed,
  duplicate accept, already joined, exact accepted zone, and shared default zone
  rejection;
- scheduled/active/completed/revealed/archived transitions, backward/duplicate
  transition, device-clock disagreement, recurrence isolation, late/replaced/
  duplicate submission, and Guest Route Pass;
- blind self-versus-other visibility, offline concealment, all-or-nothing
  reveal, non-blind visibility, reaction-before/after reveal, finite emoji,
  message empty/exact-limit/one-over, moderation allowed/flagged/unavailable;
- report hide/pending/sent/failed, block future effects, no report text or
  reporter disclosure, public intake denied when external role is absent;
- mapper exact field sets, unknown field/type/version/parent/scope rejection,
  each record exact-byte/one-byte-over and exact-count/one-over, aggregate
  458,752 B/one-over, invalid/resampled normalized geometry;
- offline before/after local mutation, ordered replay, 0/1/max retry,
  permanent error, cancellation, duplicate acknowledgement, conflict,
  malformed remote record, queue scope mismatch, and account/profile deletion.

## 21. Automated tests

Keep focused XCTest coverage in the three owned modules and use only injected
mocks/fakes. `RoomDataTests` covers validated decoding, local profile projection,
capacity/invites/membership/roles, every challenge/reveal transition, sanitized
published value/state, replacement/idempotency, Guest Pass, visibility,
reaction/message/moderation, report/block, recap, deterministic mock, queue,
conflict, offline, scoped clearing, and rejection of raw completion inputs.
`PublishedResultKitTests` covers explicit review, one-line bounds, normalized
sanitization, fail-closed policy, and the impossibility of creating a
remote-approved result from local raw completion data or a decoded capability.

`CloudDataTests` covers every typed record mapper round trip and illegal field
rejection; record graph/scope/writer ownership; exact accepted-zone
participant writes; atomic host room/CKShare sequence; Private/Shared/minimal
Public restrictions; schema V1 quarantine; every budget boundary; bounded
resampling; direct capability receipt and validation by
`ResultPublishingRepository`; proof that RoomData never receives the
capability; injected transport's no-init-call guarantee; no-account/unavailable
states; retry/conflict/replay/cancellation; scoped queue deletion; remote
refresh; and report intake permission failure. Add source-policy tests that
inspect only owned production source and config for the banned blob, raw-data,
server, default-container, and shared-default-zone constructs. Tests must never
contact CloudKit, read a real account, use a wall clock, or accept source scans
as a substitute for the behavioral lifecycle tests.

## 22. Verification commands

Run after T1 preparation from repository root; capture command, working
directory, tool version, redacted stdout/stderr, exit code, and the T1 manifest
SHA in proof. Resolve a simulator once through the existing local tooling;
never substitute a different test destination silently.

```text
scripts/verification/run_tuist.sh generate --no-open
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" -only-testing:RoomDataTests -only-testing:CloudDataTests -only-testing:PublishedResultKitTests test
Harness/tests/test_g0_bootstrap.sh
! rg -n --glob '*.swift' 'CKContainer\\.default|Firebase|URLSession|https?://|API[_-]?KEY|BEGIN (RSA|PRIVATE) KEY|publicDatabase.*(Room|Member|Result)|sharedCloudDatabase.*default' Modules/RoomData/Sources Modules/CloudData/Sources Modules/PublishedResultKit/Sources
! rg -n --glob '*.swift' '\\b(payload|Data|Base64|JSONEncoder|JSONDecoder|CKAsset)\\b' Modules/CloudData/Sources Modules/RoomData/Sources
! rg -n --glob '*.swift' '\\b(latitude|longitude|CLLocation|LocalRoutePath|HKWorkout|recorded(GPS|Sample)|providerSubject|shareURL)\\b' Modules/RoomData/Sources Modules/CloudData/Sources Modules/PublishedResultKit/Sources
git diff --check
```

The negated scans pass only with no match. Their expected absence must not be
achieved by excluding a production source file from the scan. Before the final
command, run the T0/T1 owned-path byte comparator; after proof write, recompute
and compare T1 for the four owned product/config roots. Sibling-task changes in
disjoint roots neither pass nor fail this comparator. Exit `0` is PASS,
`1` is asserted source/build/test/privacy/budget failure, `2` is invalid
input/schema, and `3` is unavailable tool/simulator or unstable source state.
Only one clean retry is allowed for a documented transient simulator/toolchain
failure; assertion, schema, privacy, routing, manifest, policy, and test
failures receive no retry.

## 23. Required proof and handoff

The worker writes only this redacted artifact set:

```text
.notdone/proofs/SR-RB-CLOUD-SOCIAL-T01/
  common-s0-context-hash.txt
  t0-owned-path-byte-manifest.tsv
  t1-owned-path-byte-manifest.tsv
  t0-t1-owned-path-comparison.txt
  t1-after-proof-byte-comparison.txt
  proof-artifact-byte-manifest.tsv
  request-task-plan-routing-hashes.txt
  model-attestation.json
  changed-files.txt
  typed-record-schema-and-budget-matrix.json
  mock-lifecycle-matrix.json
  privacy-static-check.txt
  command-log.md
  stdout.log
  stderr.log
  exit-codes.json
  test-summary.txt
  self-verification.md
  terra-handoff.md
  sol-read-only-verification.md
  final-status.txt
```

Artifacts contain only normalized fixtures and redacted command output: no raw
coordinates, HealthKit ID, CloudKit record/share/zone/participant value,
account/profile identifier, credential, transaction ID, exact workout time, or
unredacted user message. `model-attestation.json` records requested and
resolved Terra/xhigh planning, implementation, and self-verification routing;
the handoff records T1 exactly and identifies live CloudKit/Dashboard/two-user
evidence as unperformed external evidence.

After Terra self-verification, Sol/xhigh performs read-only inspection only:
recompute/compare T1 and the post-proof owned-path manifests, inspect task/plan/
routing hashes and proof manifests, review the static-scan and XCTest summaries,
and run no proof-writing command or worktree-changing command. Disjoint sibling
edits are preserved and ignored by this task-local comparison. ROOT stores the
unmodified Sol review. A route mismatch, absent T1, or Sol mutation attempt is
BLOCKED, never an equivalent PASS.

## 24. Rollback strategy

Before integration, discard only the identified task-local worktree changes by
a deliberate user/ROOT-approved operation; do not use broad reset or checkout.
After integration, revert only the exact owned source/config/proof paths with a
new bounded review. Never delete a CloudKit record, accepted share, remote
participant data, entitlement cache, or pending local operation as rollback.
The common S0 context and T0/T1 owned-path manifests locate the exact task bytes
to reverse without relying on a commit boundary or touching sibling work.

## 25. Known uncertainty and external evidence

Automated mocks and injected transport tests do not prove a signed-in iCloud
account, entitlement/container configuration, CloudKit Dashboard schema/roles,
Public report-intake permission, CKShare URL/acceptance between two accounts,
APNs remote notification, network behavior, or production service quota. These
remain explicitly listed external evidence and must not be represented as local
CloudKit success. The task can achieve only its local source/test/proof state;
goal-level final state remains governed by the completion contract.

## 26. Execution order and routing

1. ROOT validates the task dependency, records the common S0 context, and
   records the exact Terra/xhigh route and plan review request.
2. Terra/xhigh author/worker receives Sol/xhigh plan approval; resolve any
   `CONTRACT_CHANGE_REQUIRED` before code work, then records task-local T0.
3. Terra/xhigh replaces obsolete session/blob models with validated local-profile
   projections, room state machines, and PublishedResultKit approval boundary.
4. Terra/xhigh implements typed V2 records, budgeter, injected transport,
   accepted-zone CKShare lifecycle, constrained minimal Public adapter, scoped
   queues, deterministic mocks, and non-secret config example.
5. Terra/xhigh adds the lifecycle, budget, privacy, failure, and source-policy
   tests; records T1; runs section 22; then writes self-proof and handoff.
6. Sol/xhigh independently reviews T1 and proof read-only. ROOT records the
   unmodified result and forwards the task only on PASS. After all sibling
   implementations converge, ROOT/final verification freezes integrated
   product-only S1 separately.

No model/reasoning substitution is allowed. Because this environment exposed
the Terra plan-author contract but not a separate native Plan-mode tool, the
planning attestation must state `PLAN_MODE_COMPATIBILITY_FALLBACK`; it is an
execution-surface label, not a fallback model or reasoning level.

## 27. Completion criteria

`SR-RB-CLOUD-SOCIAL-T01` is complete only when the common S0 context and T0/T1
prove this task's exact owned-path delta while preserving disjoint sibling
edits; all affected source is free of account-gate, raw-data, blob, server,
and default/shared-zone escape hatches; RoomData implements the full bounded
room/challenge/sanitized-result-state/reveal/reaction/report/block/recap
lifecycle; PublishedResultKit sends its capability directly to CloudData's
`ResultPublishingRepository`; RoomData never receives or owns that capability;
CloudData writes and reads only typed, budgeted Private/Shared/minimal-Public
records through injected adapters; mocks/offline/no-account/conflict/retry and
scoped cleanup are behaviorally tested; required commands pass; Terra/xhigh
self-proof names `T1`; and Sol/xhigh gives an unmodified read-only PASS. The
integrated product-only S1 is a later ROOT/final-verification artifact and is
not claimed by this task.

It must still state the external CloudKit evidence gap honestly and must not
claim any goal-level final state, production deployment, or live social sync.

### Planning model attestation

```yaml
agent_name: TERRA_PLAN_AUTHOR
task_id: SR-RB-CLOUD-SOCIAL-T01
parent_goal_id: SR-REBUILD-003
requested_model: gpt-5.6-terra
resolved_model: gpt-5.6-terra
requested_reasoning: xhigh
resolved_reasoning: xhigh
plan_mode: PLAN_MODE_COMPATIBILITY_FALLBACK
implementation_model: gpt-5.6-terra
implementation_reasoning: xhigh
verifier_model: gpt-5.6-sol
verifier_reasoning: xhigh
verifier_access: read-only
commit_required: false
source_snapshots: [common_S0_context, task_T0, task_T1]
integrated_product_snapshot: S1_later_by_ROOT
implementation_allowed_paths:
  - Modules/RoomData/**
  - Modules/CloudData/**
  - Modules/PublishedResultKit/**
  - Config/CloudKit/**
  - .notdone/proofs/SR-RB-CLOUD-SOCIAL-T01/**
human_verification: false
```

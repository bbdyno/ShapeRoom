# SR-ROUTE-CORE-T02 — Rebuild Route, Local Intelligence, and Import-First Core ExecPlan

Status: `PROPOSED_FOR_SOL_XHIGH_REVIEW`
Parent goal: `SR-REBUILD-003`
Worker: `ROUTE_ML_WORKER` (`gpt-5.6-terra`, `xhigh`)
Independent verifier: `INTEGRATION_VERIFIER` (`gpt-5.6-sol`, `xhigh`, read-only)
Human verification: `false`

Routing: Terra/xhigh native plan → Sol/xhigh read-only plan review →
Terra/xhigh implementation and self-verification → Sol/xhigh read-only
independent verification. No model or reasoning fallback.

## 1. Goal

Implement the frozen Domain v0.2 route representations and make the existing
local route, intelligence, planned-course privacy, sharing, and import-first
completion boundaries deterministic, testable, and fail-closed without widening
their product or persistence scope. Domain defines the public `RouteProject`
repository/value handoff; RouteCore owns the atomic profile-scoped local
implementation. The result must preserve a functional offline Demo while
ensuring that Apple-framework availability never creates a hidden network,
location, model, HealthKit-write, or raw-workout-data fallback.

## 2. User-visible outcome

Create can always use a deterministic template/sketch and local Demo candidate.
When a member explicitly chooses a live feature, the app either obtains an
authorized current anchor, locally interprets an input, or requests road walking
geometry through the selected MapKit adapter; otherwise it presents an explicit
unavailable/denied/no-candidate state and retains the draft. Completion uses
only an explicitly selected, read-only imported path or the deletable Guide Only
trace, then returns aggregate matching evidence. Sharing remains normalized by
default and may include only a separately endpoint-masked planned course. A
validated selected candidate persists through RouteCore's public repository
handoff and returns one stable project/consumption identifier only after atomic
local persistence succeeds.

## 3. Non-goals

- No changes to `Project.swift`, app composition, feature UI,
  entitlement/configuration files, CloudKit/RoomData/PublishedResultKit,
  StoreKit, or generated Xcode artifacts.
- No custom server, external LLM, model download, bundled model asset, geocoder,
  real MapKit/network assertion, device authorization assertion, or live
  HealthKit query assertion.
- No `HKWorkoutSession`, workout/route write, activity-ring update, calorie or
  heart-rate tracking, raw-workout persistence, raw-workout sharing, or new
  completion claim.
- No migration of existing persisted UserDefaults values. Account scoping of
  import de-duplication is an app-composition/MemberData change and is outside
  this bounded task; do not silently invent an account identifier here.
- No edit to the current `FeatureCreate` actor or its direct JSON repository.
  `SR-RB-IOS-APP-T01` later migrates that actor to consume this task's public
  Domain/RouteCore handoff; this task supplies the contract and concrete local
  actor only.

## 4. Shared S0 context and task-owned T0/T1 manifests

Start only after ROOT records the approved rebuild snapshot `S0` required by
`SR-REBUILD-003`: the observed `HEAD` as context, complete porcelain status, a
sorted product-source manifest, and SHA-256 hashes of every tracked diff and
untracked source byte, this plan, the task JSON, `.codex/config.toml`, and the
selected worker TOML. `S0` is shared context, not a clean-worktree, staging, or
Git baseline requirement; unrelated pre-existing bytes and disjoint sibling
work may remain dirty and attributable to S0.

Before this worker writes, ROOT freezes `T0`, a sorted byte manifest for only
this task's section 7 source and test paths. After implementation and before
writable self-verification, ROOT freezes `T1` in the same owned-path form plus
the T0-to-T1 changed-file manifest. Every changed owned-path byte must be in
section 7. Changes by a disjoint sibling outside these paths are allowed and do
not invalidate T0/T1. Proof recording may add only this task's proof files and
must not alter a T1-owned source or test byte.

ROOT creates the integrated product-only `S1` only after the disjoint workstreams
are brought together. It is neither a task gate nor a task proof claim here.
This plan supersedes only the reusable core portions of `SR-ROUTE-ML-T01`; it
does not re-certify the historical 19-module G0 graph. No Git commit is
authorized by this plan.

## 5. Frozen inputs

- `.notdone/requests/SR-REBUILD-003.md`
- `Documentation/Contracts/ProductBaseline.v0.5.md`
- `Documentation/Contracts/Ownership.v0.4.md`
- `Documentation/Contracts/DomainContract.v0.2.md`
- `Documentation/Contracts/RecordSizeBudgets.v0.1.md`
- `Documentation/Design/DesignBaseline.v0.1.md`
- `Documentation/Product/HealthImportFlow.v0.1.md`
- `Documentation/ExecutionPlans/SR-REBUILD-003.md`
- This plan and `.notdone/tasks/SR-RB-ROUTE-CORE-T01.json`
- The current public Domain types and module DAG in `Project.swift`

This task owns implementation of frozen Domain v0.2 alongside RouteCore and the
import/trace modules. If a needed correction requires a manifest, feature,
CloudData, PublishedResultKit, or entitlement change, stop and return
`CONTRACT_CHANGE_REQUIRED` with the precise new contract request.

## 6. Current implementation state and audit reconciliation

The following production code is reusable and must be retained behind focused
tests rather than rewritten:

- `Domain`: v1 normalized shape/local-route invariants, validated geometry,
  `RouteCandidate`, and normalized v1 capsule codec provide the migration base.
  This task upgrades them to the frozen v0.2 v1-import/v2-export contract.

- `ShapeIntelligence`: deterministic named templates/initial glyphs, sketch
  normalization, transforms, anchors, deterministic intent, CoreML/Vision,
  Foundation Models, and ML Kit availability boundaries.
- `RouteCore`: explicit location-anchor provenance, fixed anchors, deterministic
  synthetic candidates, FNV-derived route IDs, capability resolution, candidate
  scoring/validation, waypoint projection, and a MapKit walking provider.
- `PrivacyKit`: v1 endpoint trimming and coordinate rounding for a planned
  course only.
- `ShareKit`: normalized-only versus masked-same-course envelope and capsule
  factory.
- `WorkoutImportKit`, `WorkoutFileImportKit`, `RouteGuidanceKit`, and
  `CompletionMatchingKit`: read-only import, planned-route GPX, transient Guide
  Only trace, and aggregate-only local matching boundaries.

The audit found these remaining gaps:

1. The current module tests instantiate `MapKitRouteProvider` but do not run it,
   and do not cover `CurrentLocationAnchorProvider`, a real CoreML/Vision
   classification path, or Foundation Models availability.
2. `CurrentLocationAnchorProvider` stores one continuation without an explicit
   overlap, cancellation, or terminal-state policy. A cancelled or overlapping
   request can otherwise leave a stale continuation.
3. `MapKitRouteProvider` calls `MKDirections` through a private method, so retry,
   discontinuity, empty-leg, cancellation, and provider-failure behavior cannot
   be unit-tested without network access.
4. Several public `Codable` RouteCore, ShapeIntelligence, PrivacyKit, ShareKit,
   and completion-evidence values use synthesized decoding, which can bypass
   their validating initializers. In particular, a corrupted share envelope can
   bypass its v1/mode invariant today.
5. Privacy masking still relies on equality-based distance lookup and forced
   unwraps. Duplicate/zero-length segments and decoder-corrupted values need a
   typed, fail-closed path.
6. Direct coverage is too shallow for all template/initial invalidity, transform
   bounds, decoder rejection, candidate ordering, capability table, masked
   envelope modes, GPX/TCX parsing, Guide Only cleanup, and matching edge cases.
7. The current source has no frozen-v0.2 `RouteProject`, `RouteSearchEngine`,
   `CanvasFinder`, v2 capsule integrity/capability negotiation, or explicit
   recorded-workout-trace representation. These are implementation gaps, not
   names that may be papered over by a source scan.
8. `FeatureCreate` currently owns a direct `RouteProject` JSON actor. It has no
   Domain-owned repository/value handoff, no atomic profile-scoped storage,
   no typed corrupt-data result, and no returned immutable quota-consumption
   identifier. This task establishes that public handoff in Domain and the
   RouteCore actor; the later iOS task migrates FeatureCreate to consume it.

The earlier Route/ML prohibition on `MKDirections`, `CLLocationManager`,
CoreML/Vision, and Foundation Models is superseded by ProductBaseline v0.5 and
Ownership v0.4. Their live outputs are still external/device evidence, not
simulator completion proof.

## 7. Changed and new files

Only these implementation paths are authorized:

```text
Modules/Domain/Sources/**
Modules/Domain/Tests/**
Modules/ShapeIntelligence/Sources/**
Modules/ShapeIntelligence/Tests/**
Modules/RouteCore/Sources/**
Modules/RouteCore/Tests/**
Modules/PrivacyKit/Sources/**
Modules/PrivacyKit/Tests/**
Modules/ShareKit/Sources/**
Modules/ShareKit/Tests/**
Modules/WorkoutImportKit/Sources/**
Modules/WorkoutImportKit/Tests/**
Modules/WorkoutFileImportKit/Sources/**
Modules/WorkoutFileImportKit/Tests/**
Modules/RouteGuidanceKit/Sources/**
Modules/RouteGuidanceKit/Tests/**
Modules/CompletionMatchingKit/Sources/**
Modules/CompletionMatchingKit/Tests/**
.notdone/proofs/SR-RB-ROUTE-CORE-T01/**
```

The implementation worker must not edit this plan or its task contract.
Section 7 already authorizes the Domain and RouteCore source/test paths needed
for the protocol, value contract, concrete actor, persistence fixtures, and
repository tests; no FeatureCreate path is required or permitted.

## 8. Files that must not change

`Modules/PublishedResultKit/**`, `Modules/RoomData/**`,
`Modules/CloudData/**`, `Modules/MemberData/**`, all `Feature*` modules,
`App/**`, `Tests/**`, `Project.swift`, `Workspace.swift`, `Config/**`,
`Harness/**`, `scripts/**`, `.codex/**`, historical plans/proofs/tasks, and
generated `.xcodeproj`, `.xcworkspace`, `Derived`, or build directories.
The existing FeatureCreate actor remains unchanged in this task and is migrated
only by the later `SR-RB-IOS-APP-T01` workstream.

## 9. Data model and privacy boundary

| Value | Classification | Allowed use | Must never do |
| --- | --- | --- | --- |
| `ShapeSpec` | normalized canonical geometry | draft, deterministic planning, Remix, normalized share | contain latitude/longitude, input text, image, raw workout, or credentials |
| `RouteCapsule` v1/v2 | versioned share intent | v1 normalized import; v2 normalized shape plus explicit integrity-checked masked planned course | contain recorded workout GPS, live location, HealthKit/source identifiers, exact timestamps, or credentials |
| `RouteCandidate.localPath`, `RoutePlanningContext.anchor` | local planned geometry | MapKit planning, preview, matching | enter `RouteCapsule`, CloudKit, RoomData, navigation/restoration, or logs |
| `RouteProject` / persisted-project result | profile-scoped local route value | validated local persistence and one immutable quota-consumption handoff after success | expose a storage path, account identity, or local geometry to a capsule, CloudKit, RoomData, analytics, or AFTERPACE |
| `MaskedPlannedCourse` | explicit same-course planned share | only `SharedPlannedRoute.sameCourseFollow` | preserve original endpoints or accept unvalidated decode |
| `RecordedWorkoutTrace` / `ImportedWorkoutSummary.localPath`, Guide Only temporary trace | raw local workout/location trace | immediate local matching only | enter a capsule, room, recap, CloudKit, AFTERPACE payload, logs, or post-delete cache |
| `PlannedRouteMatch` | aggregate completion evidence | local result review | include actual-path coordinates, HealthKit IDs, source app, timestamps, or raw metrics |

All public `Codable` values introduced or touched in this task must decode raw
fields and delegate to the same checked initializer used by normal construction.
Validation failures expose only typed non-sensitive errors. `RecordedWorkoutTrace`
must have no share/persistence codec; its exact public visibility and coding
conformance must follow the frozen Domain v0.2 and Health Import Flow
boundaries before implementation.
Keep current public names where possible; a public API change requires a
documented compatibility note and an implementation-time Sol review.

`Domain` defines the public `RouteProjectRepository` protocol and immutable,
validated value contract for `RouteProject`, a persisted-project result, and
the opaque profile scope supplied by composition. The successful result carries
the persisted project identifier and immutable quota-consumption identifier;
replaying the same logical project returns the exact same values. Domain's
contract exposes neither a file URL nor persistence-framework types and does
not call PurchaseKit.

## 10. APIs and protocols

Implement the frozen Domain v0.2 route-representation contract: v1 capsules
import normalized-only; v2 exports carry only validated `ShapeSpec`, coarse
mode/distance, integrity/capability metadata, and an explicit revalidated
masked planned course. `RecordedWorkoutTrace` has no capsule/share conversion.

Keep compatible existing protocols and introduce only the frozen v0.5 route
stack (`ShapeInput`, `ShapeInterpreter`, `RouteProvider`, `RouteSearchEngine`,
`RouteValidator`, `RouteScorer`, `CanvasFinder`, `PrivacyMasking`) in owned
modules. Add narrowly scoped injectable
adapters only where they permit deterministic tests without invoking Apple
services:

- A RouteCore location-manager bridge owns one in-flight request, terminal
  cleanup, cancellation, and authorization mapping. The concrete bridge wraps
  `CLLocationManager`; test fakes synthesize authorization, a location, error,
  cancellation, and overlap without a permission prompt.
- A RouteCore walking-leg-routing seam lets `MapKitRouteProvider` inject a
  default MapKit leg adapter or a test double. The provider must preserve its
  existing bounded four-pass distance convergence, cancellation propagation,
  leg continuity rejection, and `providerUnavailable` mapping.
- ShapeIntelligence adapters retain the public `ShapeIntentInterpreting` result
  type. They may expose internal test seams for classifier/model availability,
  but no seam may return coordinates, routes, source image bytes, or raw text.

`SyntheticRouteProvider` remains the only automatic offline fallback. A live
MapKit failure must not silently substitute a synthetic route; the caller makes
that explicit choice. An unavailable CoreML/Vision/Foundation Models/ML Kit
adapter must return `modelUnavailable`/`unavailable`, after which the caller can
select deterministic template or sketch input explicitly.

`RouteCore` owns `LocalRouteProjectRepository`, an actor conforming to the
Domain protocol. It receives an opaque profile scope and local-store location
through injection, validates before it writes, serializes mutation, writes by
atomic replacement, reloads through the same validating decoder, and isolates
each profile scope. Its idempotency key is the immutable persisted-project/
consumption identity: a replay never adds a second project or returns a new
quota identifier. A corrupt store is a typed failure, never an empty silently
replaced collection. The actor has no PurchaseKit dependency; a later caller
passes its returned consumption identifier to `UsageQuotaRepository` only after
successful persistence.

## 11. State flow

```text
template | sketch | explicit local intent
  -> validated ShapeSpec
  -> explicit anchor (fixed/current/search/map-center/pin)
  -> explicit capability answer
  -> RouteSearchEngine / CanvasFinder
  -> SyntheticRouteProvider (Demo) | MapKitRouteProvider (live)
  -> strict candidate validation
  -> validated Domain RouteProject
  -> RouteCore LocalRouteProjectRepository atomic profile-scoped persistence
  -> persisted project + immutable consumption identifier
  -> later iOS composition hands identifier to PurchaseKit after persistence
  -> [optional explicit same-course] privacy mask -> ShareKit v2 envelope

explicit Health import | parsed GPX/TCX | transient Guide Only trace
  -> local-only LocalRoutePath
  -> CompletionMatchingKit aggregate evidence
  -> separate PublishedResultKit boundary (outside this task)
```

Cancellation, denial, model absence, provider failure, corrupt decode, malformed
file, no route, duplicate import, and no match retain the draft or return a
typed failure. None may create a route, consume quota, persist a raw trace, or
publish data.

## 12. Dependency DAG

```text
Domain: v0.2 implementation and RouteProjectRepository/value handoff owned by this task
PrivacyKit: —
ShapeIntelligence: Domain, PrivacyKit
RouteCore: Domain, PrivacyKit, ShapeIntelligence
ShareKit: Domain, PrivacyKit
WorkoutImportKit: Domain, PrivacyKit, RouteCore
WorkoutFileImportKit: Domain, PrivacyKit, RouteCore
RouteGuidanceKit: Domain, PrivacyKit, RouteCore
CompletionMatchingKit: Domain, PrivacyKit, RouteCore
FeatureCreate: consumes Domain/RouteCore repository handoff later in SR-RB-IOS-APP-T01
PurchaseKit: consumes only the returned immutable consumption identifier later
```

Do not add cycles or dependencies on Feature modules, CloudData, RoomData,
PublishedResultKit, StoreKit, or an external SDK.

## 13. Concurrency

Public value/protocol `Sendable` promises remain valid. Keep location and Guide
Only state `@MainActor`; isolate mutable continuation/trace state there. A
location request must have exactly one terminal outcome, clear state before
resuming, stop the underlying request on cancellation, and reject/finish a
second request deterministically. MapKit and HealthKit callback bridges must
resume exactly once, propagate cancellation, and not detach unstructured work.

`LocalRouteProjectRepository` is an actor and owns all read-modify-write
serialization for one injected profile scope. It must validate decoded and
incoming values before publication, atomically replace only its scoped file,
and return a stable persisted/consumption identity across concurrent replays
and actor re-creation. A write/decode/scope failure returns no consumption
identifier, so no caller can initiate quota consumption from that attempt.

## 14. Error handling

- MapKit leg failure, empty route, discontinuity, invalid geometry, unavailable
  service, and cancellation map to the existing typed RouteCore outcomes.
- CoreML/Vision model absence, Foundation Models availability failure, and no
  linked ML Kit adapter are unavailable states, never guessed output.
- Invalid Codable fields, privacy policy, duplicate/zero-length masking input,
  corrupt envelope, malformed GPX/TCX/FIT, and invalid matcher tolerance fail
  closed with typed errors or existing rejected results.
- HealthKit failure maps to the existing read-only import outcomes. Do not
  report authorization as granted merely because the API call returned.
- RouteProject persistence rejects an invalid candidate, malformed project,
  corrupt local store, scope mismatch, I/O failure, or partial-write recovery
  with a typed non-sensitive error. It neither treats corruption as an empty
  collection nor exposes a persisted/consumption identifier on failure.

Errors must not contain a coordinate, request text, route ID, HealthKit ID,
source-app name, payload bytes, or account data.

## 15. Privacy

No raw image, input text, local planned geometry, actual workout path, temporary
trace, HealthKit identifier, source-app identifier, exact timestamp, pace,
calories, or heart-rate value may cross the allowed modules' public share or
completion boundary. `RouteCapsule` and normalized-only JSON must be scanned
for geographic and prohibited fields. The masker accepts planned geometry only;
it never receives an imported workout or Guide Only trace. GPX export is only
for an explicitly selected planned route, never for a raw trace.

Full local RouteProject geometry remains profile-scoped behind the RouteCore
repository. It never enters a capsule, CloudKit record, RoomData, published
result, analytics, logs, or AFTERPACE payload. The Domain repository contract
uses an opaque scope and opaque identifiers only; it must not contain a
nickname, account subject, or storage path.

## 16. Entitlements and system boundaries

No entitlement, signing, privacy-manifest, location usage-description, or
HealthKit capability change is authorized. Production Apple adapters may compile
and be invoked only through explicit caller intent. Simulator tests use fakes or
the offline Demo and make no assertion about live MapKit, real permission,
Foundation Models availability, HealthKit data, or ML model quality.

## 17. Migration

`RouteCapsule` imports normalized v1 and exports v2. Reject unknown required
versions, invalid integrity metadata, v1 Follow claims, and a v2 masked-course
envelope that fails revalidation. Existing local import de-duplication remains
local and is not migrated here. This task does not import or rewrite the legacy
FeatureCreate JSON store. The later `SR-RB-IOS-APP-T01` task removes/migrates
the current FeatureCreate actor to the public Domain/RouteCore handoff and owns
its feature wiring. Any other persisted model, route, or account-scoping change
requires a separate migration/ownership plan.

## 18. Edge cases

- Each named template, `.initial`, `.customSketch`, non-ASCII/missing initial,
  empty/zero-extent/over-16 sketch, resampling, RDP endpoints, transform bounds,
  anchor tie ordering, and malformed decoded ShapeIntelligence values.
- Pole/invalid context, FNV UUID bytes, candidate order/count, target-fit,
  capability Free/Pro/trial matrix, MapKit retry, empty leg, discontinuity,
  cancellation, live failure, and location overlap/cancellation/denial.
- Duplicate/zero-length/short/interpolated planned polyline, invalid policy,
  endpoint exclusion, rounding, malformed decoded mask, v1 import/v2 export,
  integrity/capability/Follow claims, normalized-only forbidden fields, and
  corrupt envelope.
- Explicit Health import only after selected route, denied/missing/multiple/
  duplicate route states, bounded route read, GPX/TCX valid and corrupt input,
  FIT parser-unavailable result, Guide Only pause/resume/off-route/discard, and
  matcher exact/reverse/off-route/malformed/empty cases.
- Valid persistence/reload across a new repository actor, replayed concurrent
  persistence, corrupt/partial store bytes, profile-scope isolation, and a
  write failure that returns no quota-consumption handoff.

## 19. Tests

Keep one XCTest bundle per owned module and add deterministic module tests only.

- `ShapeIntelligenceTests`: exhaustive templates and invalid initials; sketch
  validation/endpoint/point-limit tests; transform/anchor ordering; validated
  decoding; deterministic fallback; fake Vision/CoreML and Foundation Models
  availability/allow-list/unavailable cases; ML Kit unavailable.
- `RouteCoreTests`: synthetic three-candidate identity/order/distance/score;
  candidate validator matrix and capability table; fake location bridge for
  success, denied, failure, cancellation, and overlap; fake MapKit legs for
  success, retry, discontinuity, no candidate, cancellation, and unavailable;
  LocalRouteProjectRepository atomic persistence/reload, idempotent concurrent
  replay with the same project/consumption ID, corrupt-data rejection,
  profile-scope isolation, and persistence failure before a fake quota consumer
  can receive an identifier.
- `PrivacyKitTests`: validated decoding, invalid bounds/policy, duplicate and
  zero-length paths, exact endpoint trim/interpolation/rounding, endpoint
  exclusion, and no forced-unwrap path.
- `DomainTests`: validated RouteProject/repository-value contract, opaque scope
  and identifier invariants, plus legacy v1 import, v2 export/import, invalid
  integrity metadata, Follow-without-masked-course, recorded-sample exclusion,
  and representation invariants.
- `ShareKitTests`: capsule factory, v1 normalized-only import, v2 integrity/
  capability validation, invalid modes, corrupt decode, same-course requirement,
  and normalized JSON exclusion scan.
- `WorkoutImportKitTests`: unavailable and deterministic importer matrices;
  no HealthKit-write symbols; import is finalized only after a separate caller
  action. Do not query a real HealthKit store.
- `WorkoutFileImportKitTests`: valid/corrupt GPX and TCX, FIT header/rejection,
  planned-only GPX export, and file bytes never becoming a share payload.
- `RouteGuidanceKitTests`: Demo state sequence, temporary trace local/delete
  behavior, and fake CoreLocation denied/off-route/pause/resume behavior.
- `CompletionMatchingKitTests`: exact, partial, reverse, off-route, malformed,
  empty, and aggregate-evidence-only outputs.

## 20. Verification commands

Run from the repository root against ROOT-frozen `T1`; record the exact T1
manifest identifier in every result. The T0-to-T1 owned-path manifest, not a
Git range, is the exclusive allowed-path comparison; `S0` is shared context
only, and the later integrated product-only S1 is out of scope:

```text
scripts/verification/run_tuist.sh generate --no-open
scripts/verification/scan_contracts.sh
Harness/tests/test_g0_bootstrap.sh
git diff --check
! rg -n 'HKWorkoutSession|HKWorkoutBuilder|HKWorkoutRouteBuilder|HKQuantitySample|HKHealthStore.*save' Modules/{WorkoutImportKit,WorkoutFileImportKit,RouteGuidanceKit,CompletionMatchingKit}/Sources
! rg -n 'latitude|longitude|localPath' .notdone/proofs/SR-RB-ROUTE-CORE-T01/normalized-share.json
```

The worker also runs the affected module test bundles plus the existing
scheme-wide test action. The final two scans must record an empty result; their
operands must be an actual generated normalized-only JSON artifact, not source
text. Required tools/simulator unavailable is exit `3`; source/build/test or
contract failure is exit `1`.

## 21. Expected proof

```text
.notdone/proofs/SR-RB-ROUTE-CORE-T01/shared-s0-context.json
.notdone/proofs/SR-RB-ROUTE-CORE-T01/t0-owned-path-manifest.json
.notdone/proofs/SR-RB-ROUTE-CORE-T01/t1-owned-path-manifest.json
.notdone/proofs/SR-RB-ROUTE-CORE-T01/t0-t1-changed-files.txt
.notdone/proofs/SR-RB-ROUTE-CORE-T01/exit-codes.json
.notdone/proofs/SR-RB-ROUTE-CORE-T01/model-attestation.json
.notdone/proofs/SR-RB-ROUTE-CORE-T01/self-verification.md
.notdone/proofs/SR-RB-ROUTE-CORE-T01/stdout.log
.notdone/proofs/SR-RB-ROUTE-CORE-T01/stderr.log
.notdone/proofs/SR-RB-ROUTE-CORE-T01/test-commands.md
.notdone/proofs/SR-RB-ROUTE-CORE-T01/route-adapter-matrix.json
.notdone/proofs/SR-RB-ROUTE-CORE-T01/route-project-repository-matrix.json
.notdone/proofs/SR-RB-ROUTE-CORE-T01/privacy-share-static-check.txt
.notdone/proofs/SR-RB-ROUTE-CORE-T01/health-read-only-static-check.txt
.notdone/proofs/SR-RB-ROUTE-CORE-T01/normalized-share.json
.notdone/proofs/SR-RB-ROUTE-CORE-T01/handoff.md
.notdone/proofs/SR-RB-ROUTE-CORE-T01/verification.json
.notdone/proofs/SR-RB-ROUTE-CORE-T01/final-status.txt
```

Proof binds all results to `T1`, records the shared S0 context plus plan/task/
routing hashes, and distinguishes fake-adapter/simulator results from
unperformed live MapKit, authorization, Foundation Models, ML quality, and
HealthKit evidence. Proof writing and ROOT's later saved Sol review must leave
the T1-owned source/test bytes unchanged; the later integrated product-only S1
is out of scope.

## 22. Recovery boundary

This plan authorizes no Git commit, merge, reset, checkout, branch rewrite, or
automatic destructive recovery. If a validation or allowed-path check fails,
stop, preserve shared S0 plus T0/T1 and all evidence, and return `FAIL` with
the first exact failure. ROOT decides any later recovery action. Do not delete
another workstream's proof or alter bytes outside section 7.

## 23. Known uncertainty

Road results, location authorization, Foundation Models availability, Vision/
CoreML quality, HealthKit workout/route visibility, and physical-device Guide
Only behavior cannot be certified by this task. They remain unavailable or
human/device evidence; unit tests certify only deterministic seams and
fail-closed behavior.

## 24. Contract deviation

None. This plan uses the later approved MapKit/CoreLocation/CoreML/Vision/
Foundation Models boundaries, not the superseded offline-only Route/ML plan.
If the task needs to publish raw geometry, add a server, write HealthKit, make
an out-of-contract Domain change, consume quota inside RouteCore, or widen a
storage/account boundary, it must return `CONTRACT_CHANGE_REQUIRED`.

## 25. Implementation order

1. Record ROOT's shared S0 context, freeze task-owned T0, and add decoder,
   invariant, and repository-contract tests that expose current failures
   without changing frozen modules.
2. Define the validated Domain RouteProjectRepository/value handoff and add
   RouteCore's atomic, profile-scoped LocalRouteProjectRepository with
   persistence/reload/idempotency/corruption/scope/failure-before-quota tests.
3. Add validated decoding and privacy/share hardening, including zero-length
   masking behavior and normalized-only JSON proof.
4. Extract testable location and MapKit seams; preserve explicit Demo versus
   live-provider selection and cancellation semantics.
5. Harden intelligence availability/fallback boundaries and add deterministic
   test doubles, without model assets or remote calls.
6. Add import/file/guidance/matching privacy and failure-matrix tests.
7. Freeze task-owned T1, run all required verification, write proof, and hand
   to Sol for read-only independent review. At most two focused remediation
   cycles are permitted.

## 26. Completion criteria

- T0/T1 owned-path byte-manifest comparison proves this task changed only
  section 7 paths; concurrent disjoint sibling paths remain outside this task's
  comparison and proof-only additions remain under this task's proof path.
- All touched public Codable values reject malformed/out-of-range/version/mode
  input through validated initializers.
- Domain defines the validated public RouteProjectRepository/value contract and
  RouteCore's LocalRouteProjectRepository atomically persists only its injected
  profile scope, reloads exactly, returns an idempotent project/consumption ID,
  and never offers a quota handoff on a failed write. FeatureCreate migration is
  deferred to `SR-RB-IOS-APP-T01`.
- Live Apple adapters are explicitly injectable, cancellable where applicable,
  and never silently fall back to a synthetic route or invented intent.
- Offline Demo remains deterministic and requires no Apple service.
- Normalized, masked planned, and raw workout/temporary-trace boundaries remain
  structurally separate and are exercised by tests/static proof.
- No HealthKit write/session API, raw-workout publication, new server, or
  feature/manifest/out-of-contract Domain change appears.
- Generated-project validation, affected module tests, scheme-wide tests,
  contract scan, and `git diff --check` pass when the environment exists.
- Terra `xhigh` proof is coherent and Sol `xhigh` read-only review returns
  `PASS`; human verification remains false.

## 27. Model attestation

The worker must record the resolved model rather than copying this template:

```yaml
agent_name: ROUTE_ML_WORKER
task_id: SR-RB-ROUTE-CORE-T01
requested_model: gpt-5.6-terra
requested_reasoning: xhigh
resolved_model: <recorded-at-dispatch>
resolved_reasoning: <recorded-at-dispatch>
sandbox_mode: workspace-write
independent_verifier: gpt-5.6-sol/xhigh/read-only
human_verification: false
shared_context_snapshot: S0
verified_source_snapshot: T1
```

# SR-PURCHASE-T02 — StoreKit, entitlement, and quota rebuild ExecPlan

Status: `PROPOSED_FOR_SOL_XHIGH_REVIEW`
Parent goal: `SR-REBUILD-003`
Worker: `PURCHASE_WORKER` (`gpt-5.6-terra`, `xhigh`)
Independent verifier: `INTEGRATION_VERIFIER` (`gpt-5.6-sol`, `xhigh`, read-only)
Human verification: `false`

Routing: Terra/xhigh native plan → Sol/xhigh read-only plan review →
Terra/xhigh implementation and self-verification → Sol/xhigh read-only
independent verification. No model or reasoning fallback.

## 1. Goal

Implement `SR-RB-PURCHASE-T01` solely in `PurchaseKit`: a StoreKit 2-derived
entitlement lifecycle, the frozen Free/Pro capability and paywall decisions,
and an idempotent success-only quota ledger with reconciliable local, Keychain,
and Private-CloudKit seams. StoreKit is the only authority for production
prices, offers, transaction validity, and entitlement. The result must be
deterministic under injected test clients and must preserve existing user data
when a subscription ends, is refunded, or is revoked.

## 2. User-visible outcome

A feature can ask one typed PurchaseKit API whether an explicitly attempted
action is available, must present the contextual paywall, or remains a
guaranteed Free path. Paywall offers contain only StoreKit-supplied localized
prices and eligible offer metadata. Purchase, cancellation, pending purchase,
restore, foreground refresh, transaction updates, and subscription-management
entry return an honest typed outcome; no result fabricates Pro or a price.

After a selected route has actually persisted, the feature can append one
idempotent quota event keyed by that persisted project ID. Quota reconciliation
eventually merges permitted private/local records without deleting a project or
double-counting a retry.

## 3. Non-goals

- No Feature, App, AppCore, MemberData, RouteCore, RoomData, CloudData,
  AfterpaceBridge, project-manifest, signing, entitlement-file, product-catalog,
  App Store Connect, or generated-Xcode-artifact edit.
- No custom server, receipt upload, account requirement, public/shared CloudKit
  entitlement or quota record, fixed production price, synthetic Founding or
  win-back eligibility, auto-selected subscription, dark pattern, or automatic
  replay of the initiating mutation after a purchase.
- No route persistence, room mutation, UI presentation, analytics upload, raw
  GPS/HealthKit data, CloudKit record name, account subject, transaction ID,
  renewal payload, or localized StoreKit error in a log, proof, or user-facing
  error.
- No live StoreKit sandbox purchase, production product configuration, grace/
  billing-retry transition, refund/revocation, or subscription-management
  navigation claim from local tests.

## 4. Shared S0 context and task-owned T0/T1 manifests

ROOT supplies the approved rebuild snapshot `S0` required by
`SR-REBUILD-003`: observed `HEAD` as context, complete porcelain status, a
sorted product-source manifest, and SHA-256 hashes of every tracked diff and
untracked source byte, this plan, the task JSON, `.codex/config.toml`, and the
selected `.codex/agents/purchase-worker.toml`. `S0` is shared context, not a clean-worktree, staging, or
Git baseline requirement; pre-existing dirty bytes and disjoint sibling work
remain attributable to S0.

Before this worker writes, ROOT freezes `T0`, a sorted byte manifest for only
this task's section 7 `Modules/PurchaseKit/**` source and test paths. After
implementation and before writable self-verification, ROOT freezes `T1` in the
same owned-path form plus the T0-to-T1 changed-file manifest. Every changed
owned-path byte must be in section 7. Changes by a disjoint sibling outside
these paths are allowed and do not invalidate T0/T1. Proof recording may add
only this task's proof files and must not alter a T1-owned source or test byte.

ROOT creates the integrated product-only `S1` only after the disjoint workstreams
are brought together. It is neither a task gate nor a task proof claim here.
No Git commit is authorized by this plan.

## 5. Frozen inputs

- `.notdone/requests/SR-REBUILD-003.md`
- `.notdone/tasks/SR-RB-PURCHASE-T01.json`
- `Documentation/ExecutionPlans/SR-REBUILD-003.md`
- `Documentation/Contracts/ProductBaseline.v0.5.md`
- `Documentation/Contracts/Ownership.v0.4.md`
- `Documentation/Contracts/RepositoryContracts.v0.1.md`
- `Documentation/Product/Monetization.v0.3.md`
- `Documentation/Product/FreeProMatrix.v0.2.md`
- `Documentation/Product/EntitlementQuotaLifecycle.v0.1.md`
- `Documentation/Contracts/RecordSizeBudgets.v0.1.md`
- The current `Modules/PurchaseKit` public API and tests

`Monetization.v0.3.md` is normative if a summary conflicts. Any need to alter
a frozen input or depend on another module's concrete persistence type stops
the task with `CONTRACT_CHANGE_REQUIRED` and the exact requested amendment.

## 6. Current implementation state and audit reconciliation

The current bootstrap implementation cannot satisfy the frozen contract:

1. `PurchaseState` collapses all verified entitlement states into `pro`, mixes
   purchase cancellation with entitlement state, and cannot report freshness.
2. The static product enum exposes fallback Korean prices and a synthetic
   `foundingAnnual` product, while production pricing and offer eligibility must
   come from StoreKit.
3. The StoreKit adapter has no serialized transaction-update observer,
   foreground lifecycle, verified subscription-term classification, durable
   idempotence, or manage-subscription entry.
4. `DemoPurchaseProvider` can grant Pro without a verified StoreKit
   transaction; production state must never do so.
5. The `UserDefaults.standard` counter is not profile-scoped, has no Keychain
   anti-rollback state, has an invented four-pass Guest Pass cap, and lacks
   typed local/private reconciliation and conflict evidence.
6. Existing tests cover a small durable-counter path only; they do not cover
   lifecycle, policy prohibitions, transaction concurrency, reconciliation, or
   sensitive-data exclusion.

The worker replaces or retires only these PurchaseKit internals. Existing
cross-module callers are not edited here; compatibility changes must be
documented and represented by PurchaseKit-owned typed adapters rather than
reinstating forbidden fallback behavior.

## 7. Changed and new files

Only the task-contract paths below may change:

```text
Modules/PurchaseKit/**
.notdone/proofs/SR-RB-PURCHASE-T01/**
```

The worker must not edit this plan or its task JSON. New implementation files
remain under `Modules/PurchaseKit/Sources`; all deterministic fakes, fixtures,
and test helpers remain under `Modules/PurchaseKit/Tests`.

## 8. Files that must not change

All paths other than section 7 are frozen for this task, including `App/**`,
all other `Modules/**`, `Tests/**`, `Project.swift`, `Workspace.swift`,
`Config/**`, `Harness/**`, `scripts/**`, `.codex/**`, `Documentation/**`,
`.notdone/tasks/**`, historical proofs, generated `.xcodeproj`,
`.xcworkspace`, `Derived`, and build-result directories. Feature UI and
composition consume the typed API in their separately owned task; they are not
edited to compensate for this implementation.

## 9. Entitlement, offer, and quota data model

Define one public code enum for entitlement, with exactly these cases:

```swift
unknown, refreshing, free, active, gracePeriod, billingRetry,
expired, refunded, revoked, pending, unavailable
```

`gracePeriod` is the code spelling for an App Store subscription's product-term
grace period only. Human presentation may say “grace”, but there is no code
case named `grace` and it must not be reused for a generic delay, pending
purchase, or permission state. A snapshot carries a non-sensitive verification
provenance and freshness value, never a raw transaction or renewal payload.

`active`, `gracePeriod`, and `billingRetry` grant Pro only while backed by a
verified StoreKit entitlement. `pending` grants nothing. `expired`, `refunded`,
and `revoked` retain projects, imports, room history, results, and exports but
make future Pro-only creation/editing unavailable. `unavailable` may expose a
last-verified status with an explicit freshness label but cannot manufacture or
extend Pro from a Boolean cache; at most it may honor the still-unexpired window
of a previously verified StoreKit snapshot.

Use opaque, Sendable identifiers for quota cycles, event IDs, persisted project
IDs, and per-project refinement identities. A quota event contains only an
allowlisted event kind, opaque idempotency key, cycle identity, monotonic trust
time marker, and conflict/reconciliation state. It contains no coordinates,
HealthKit data, StoreKit transaction ID, account subject, nickname, or
CloudKit record name.

## 10. APIs and protocols

Implement and retain only PurchaseKit-owned, Sendable contracts:

- `EntitlementRepository` exposes current snapshot, serialized refresh,
  product/eligible-offer loading, purchase outcome, restore, transaction-update
  observation, foreground refresh, and an explicit manage-subscription request.
- `StoreKitClient` is an injectable boundary for product loading, purchase,
  current-entitlement inspection, transaction updates, restore synchronization,
  and manage-subscription invocation. The production client alone imports and
  calls StoreKit 2; test clients are deterministic and never contact Apple.
- `CapabilityResolver` accepts an explicit action and typed quota/context
  snapshot, then returns `available`, `requiresPaywall`, or `unavailable` with
  a stable, non-localized reason and the Free alternative where one exists.
- `UsageQuotaRepository` exposes snapshot, append-after-persistence,
  successful-refinement recording, pending-event recovery, and reconciliation.
  It accepts the RouteProject persistence result from its caller; it never
  creates a route or infers persistence from a button tap.
- A profile-scoped local ledger, Keychain anti-rollback store, and typed Private
  CloudKit quota-store protocol are injected seams. The private remote adapter
  must receive only allowlisted quota cycle/event values. No PurchaseKit public
  contract exposes a CloudKit SDK record, global singleton, or shared/public
  database operation.

The product catalog accepts configurable monthly and annual identifiers, using
the frozen defaults only as configuration defaults. A Founding or win-back
offer is an eligible StoreKit offer attached to a loaded product, never a
hard-coded product, price label, or eligibility flag. Production offers without
a StoreKit localized price are unavailable; there is no production fallback
price API. A test-only fake replaces the current Demo path that could grant
unverified Pro.

## 11. Lifecycle and state flow

```text
launch / foreground / restore / verified update
  -> serialized refresh
  -> verified StoreKit classification
  -> free | active | gracePeriod | billingRetry | expired | refunded | revoked
     | pending | unavailable

explicit Pro action or explained quota boundary
  -> CapabilityResolver
  -> available Free alternative | contextual paywall intent
  -> StoreKit-supplied offer selection by the person
  -> purchase cancelled | pending | verified update | unavailable
  -> refresh capability; never replay the initiating mutation automatically

persisted RouteProject ID
  -> UsageQuotaRepository append exactly once
  -> local pending ledger / Keychain watermark / permitted private typed store
  -> union by stable event ID, recompute, bounded conflict retry, new snapshot
```

The coordinating actor serializes purchase, restore, foreground refresh,
transaction updates, subscription-management entry, and entitlement publication.
Each verified transaction is processed and finished at most once after its
state has been incorporated; an unverified transaction is never used to grant
capability. Cancellation is a purchase outcome, not an entitlement enum case.
Observer start/stop is explicit and idempotent, has one owner, handles
out-of-order/duplicate updates, and never launches a detached observer that
outlives the repository.

## 12. Dependency DAG

```text
Domain: existing immutable identifiers only
PurchaseKit: Domain, Foundation, conditional StoreKit 2 / Security / CloudKit seams
FeatureCreate, FeatureRooms, FeatureResult, FeaturePaywall, FeatureProfile: PurchaseKit (outside this task)
MemberData / App composition: inject opaque profile scope and concrete stores (outside this task)
```

Do not add a dependency on Feature modules, App, RoomData, CloudData,
AfterpaceBridge, a custom backend, or an external purchase SDK. The task may
define protocol boundaries for those owners but may not edit their concrete
implementation.

## 13. Concurrency and idempotence

The entitlement coordinator and quota ledger are actors. A refresh/update/
restore/purchase operation has one serialized terminal result and publishes a
monotonic snapshot revision. Cancellation stops the caller's wait without
turning a cancelled operation into success; an already received verified update
is still processed once by the observer. Product loading cannot race an older
offer response over a newer entitlement snapshot.

Quota append is atomic per profile scope and stable event ID. Duplicate
persistence callbacks, retry after an interrupted process, duplicate remote
event delivery, and reconciliation re-entry must result in one count. The
trusted cycle watermark never moves backward. Separate offline devices may
temporarily exceed a limit, but later reconciliation blocks future creation and
records the conflict without removing a project.

## 14. Error handling

- Missing products, unavailable StoreKit, unverified transactions, restore
  failure, unsupported management entry, and transaction-observer failure map
  to typed unavailable or verified lifecycle outcomes; no raw StoreKit error
  crosses the API boundary.
- User cancellation preserves the initiating UI context and is not styled as a
  failure. Pending purchase is explicit, retryable refresh state and grants no
  Pro capability.
- Unknown/invalid product identifiers, impossible subscription-term mapping,
  malformed cached data, unknown quota event kinds, stale profile scope,
  Keychain failure, private-store failure, or an invalid reconciliation response
  fail closed and preserve local data.
- A failure before or during candidate validation, route persistence, quota
  append preparation, refinement, Guest Pass preview/decline/acceptance retry,
  or reconciliation must not silently consume a project allowance.

Errors, diagnostics, and proof summaries use bounded category enums only and
never include product transaction identifiers, renewal details, account data,
coordinates, HealthKit identifiers, source apps, or raw error payloads.

## 15. Privacy and storage boundary

Entitlement cache, renewal information, and transaction identifiers never enter
shared/public CloudKit, RoomData, route capsules, published results, AFTERPACE
payloads, analytics, or logs. Private CloudKit quota reconciliation receives
typed, budgeted `SRQuotaCycle`/`SRQuotaEvent` data only, within the
`RecordSizeBudgets.v0.1` rows. It may not use a blob, generic dictionary, raw
receipt, or transaction payload.

Local ledger and Keychain namespaces derive from the injected opaque local
profile scope. They must not use `.standard` UserDefaults, a nickname, room
title, authentication subject, or global shared namespace. A profile deletion
or iCloud mismatch is composed by the owning MemberData/App task; PurchaseKit
provides narrowly scoped clear/cancel seams and does not invent an account
identity.

## 16. Capability and paywall policy

Centralize the frozen matrix in `CapabilityResolver`; features must not duplicate
limits or decrement counters. Free allows four successfully persisted Standard
projects per cycle, one lifetime Precision Preview that is consumed only after a
Precision project successfully persists, one primary valid candidate, three successful basic
refinements per Free Standard project, one active hosted room, text/initials,
templates, one-line sketch, preset distance, basic Canvas Finder, receipt/
import, received Follow, Remix, HealthKit/GPX/Guide Only/basic matching,
privacy/safety, room join/participation, basic recap, and Guest Pass
participation without personal project quota.

Pro allows 60 successfully persisted Standard projects and 30 Precision
projects per cycle, three to five valid candidates, entitled advanced shape and
editing actions, custom distance, up to ten active rooms, Guest Pass mission
hosting with no invented numeric cap, scheduled/repeating missions, advanced
recap, and AFTERPACE export. Explicit paywall triggers are only the fifth Free
Standard save attempt, Precision after the lifetime preview is unavailable,
natural-language/image input, Fork, second active room, scheduled/repeating
mission, advanced recap, and a clearly labeled Pro-only action such as custom
distance, expanded Canvas Finder, segment regeneration, or Pro Labs.

Paywall is prohibited at download, first launch, onboarding, received capsule
or Follow, invitation acceptance/base room participation, HealthKit connection,
basic completion/result, privacy/safety, restore, and manage-subscription
entry. A valid decision includes remaining Free allowance and a usable Free
alternative before a contextual paywall intent; dismissal returns to its
initiating context. The resolver never emits countdown, scarcity, forced-plan,
blocked-dismiss, or background-purchase behavior.

## 17. Migration and compatibility

Replace the coarse `free/pro/unavailable/cancelled/pending` state with the
frozen entitlement snapshot and separate purchase outcome. Remove static
fallback-price behavior and the synthetic Founding-product assumption. Existing
local counter data is imported only through a validating, profile-scoped legacy
adapter; unknown keys or a missing trustworthy scope are ignored rather than
silently counted. The new cycle watermark prevents a clock rollback from minting
quota.

No migration changes another module, a manifest, CloudKit schema, or existing
route/room data. A feature-facing API break must retain a small deprecated
PurchaseKit adapter only when it cannot display a price, grant Pro, or weaken a
policy; otherwise it is a precise follow-up request for the app/feature owner.

## 18. Edge cases

- Empty, duplicate, unverified, reordered, revoked, expired, grace-period,
  billing-retry, pending, and unavailable StoreKit observations.
- Foreground refresh racing restore, purchase, management entry, observer start/
  stop, duplicate transactions, completion after caller cancellation, and
  transaction finish after a process interruption.
- Missing monthly/annual product, locale change, no eligible Founding/win-back
  offer, price absent, product changed between load and purchase, and no
  production StoreKit availability.
- Fourth/fifth Free Standard persistence, 60th/61st Pro Standard persistence,
  lifetime Precision and 30th/31st Pro Precision persistence, three/four Free
  refinements, one/two Free rooms, and a Guest Pass mission without an invented
  cap.
- Candidate/validator/persistence/refinement/remote failure, cancellation,
  offline mode, duplicate persisted ID, delayed local write, out-of-order
  private event, same event on multiple devices, conflict retry exhaustion,
  trusted-time advance, device-clock rollback, and a stale cache.

## 19. Tests

Keep tests in `Modules/PurchaseKit/Tests` and use deterministic StoreKit,
Keychain, local-ledger, private-store, time, and manage-subscription fakes.
They must prove:

- all eleven entitlement states and their capability grants; specifically,
  `.gracePeriod` is a verified subscription-term state and pending/cancelled
  cannot be misclassified as grace;
- current entitlement refresh, one transaction-update observer, duplicate/out-
  of-order updates, finish-once behavior, foreground refresh, purchase
  success/cancel/pending/unverified/unavailable, restore, and explicit
  subscription-management outcomes;
- StoreKit-only localized prices/eligible offers, no fixed display-price or
  synthetic Founding eligibility, and no implicit Demo grant;
- every Free/Pro limit and all allowed paywall triggers, all no-paywall paths,
  Free alternatives, dismissal/no-auto-replay semantics, candidate count, and
  active-room decisions;
- append only after an injected successful RouteProject persistence result;
  no consumption on open/preview/generation/cancellation/offline/provider/
  validator/persistence/refinement failure; duplicate persistence ID; one
  lifetime Free Precision; three Free refinements; and Guest Pass participant
  exemption/host idempotence;
- profile scoping, Keychain anti-rollback, trusted-time cycle rollover,
  clock rollback, local/private union, offline multi-device overage, bounded
  conflict retry, data retention after expiry/refund/revocation, and no silent
  project deletion; and
- static/source-safe checks that reject `.standard` ledger use, production
  fallback prices, public/shared CloudKit writes, raw StoreKit/renewal data in
  logs/proof fixtures, and direct StoreKit calls outside the production client.

No test contacts StoreKit, App Store Connect, iCloud, or a real Apple account.

## 20. Verification commands

Run from the repository root against ROOT-frozen `T1`; record the exact T1
manifest identifier in every result. The T0-to-T1 owned-path comparison is the
allowed-path authority; `S0` supplies shared context only. Do not substitute a
Git range, a presumed clean baseline, or the later integrated product-only S1.

```text
scripts/verification/run_tuist.sh generate --no-open
Harness/tests/test_g0_bootstrap.sh
git diff --check
```

The bootstrap command executes the generated ShapeRoom test action, including
`PurchaseKitTests`. Record its XCResult/test summary and the PurchaseKit static
policy test output. Exit `0` is PASS; `1` is assertion, policy, hash, or test
failure; `2` is malformed task/proof input; `3` is unavailable Tuist/tooling/
simulator or source-manifest instability. Only one fresh retry is allowed for a
transient toolchain/simulator failure; assertion, privacy, policy, routing,
schema, and source-hash failures receive no retry.

## 21. Expected proof

```text
.notdone/proofs/SR-RB-PURCHASE-T01/shared-s0-context.json
.notdone/proofs/SR-RB-PURCHASE-T01/t0-owned-path-manifest.json
.notdone/proofs/SR-RB-PURCHASE-T01/t1-owned-path-manifest.json
.notdone/proofs/SR-RB-PURCHASE-T01/t0-t1-changed-files.txt
.notdone/proofs/SR-RB-PURCHASE-T01/input-hashes.json
.notdone/proofs/SR-RB-PURCHASE-T01/model-attestation.json
.notdone/proofs/SR-RB-PURCHASE-T01/entitlement-lifecycle-matrix.json
.notdone/proofs/SR-RB-PURCHASE-T01/capability-paywall-matrix.json
.notdone/proofs/SR-RB-PURCHASE-T01/quota-reconciliation-matrix.json
.notdone/proofs/SR-RB-PURCHASE-T01/purchase-policy-static-check.txt
.notdone/proofs/SR-RB-PURCHASE-T01/test-commands.md
.notdone/proofs/SR-RB-PURCHASE-T01/exit-codes.json
.notdone/proofs/SR-RB-PURCHASE-T01/stdout.log
.notdone/proofs/SR-RB-PURCHASE-T01/stderr.log
.notdone/proofs/SR-RB-PURCHASE-T01/self-verification.md
.notdone/proofs/SR-RB-PURCHASE-T01/external-evidence.md
.notdone/proofs/SR-RB-PURCHASE-T01/source-proof-integrity.json
.notdone/proofs/SR-RB-PURCHASE-T01/handoff.md
.notdone/proofs/SR-RB-PURCHASE-T01/final-status.txt
```

Proof binds all results to `T1`, records the shared S0 context, plan/task/routing
hashes, and requested/resolved model, and distinguishes deterministic fake
results from external StoreKit evidence. The source/proof integrity result
proves that writing proof and ROOT's later saved review changed no T1-owned
source or test byte. The later integrated product-only S1 is out of scope.

## 22. Recovery boundary

This plan authorizes no Git commit, merge, reset, checkout, branch rewrite, or
automatic destructive recovery. If verification, policy, or allowed-path
comparison fails, stop, preserve shared S0 plus T0/T1 and the first failing
evidence, and return `FAIL`. ROOT decides any later recovery action. Do not
delete another workstream's proof or alter bytes outside section 7.

## 23. Known uncertainty

Local tests cannot certify actual App Store Connect product configuration,
localized price/offer availability, sandbox purchase, grace-period/billing-
retry lifecycle, refund/revocation timing, subscription-management UI, or
production Private-CloudKit behavior. Those remain explicit external evidence.
An unavailable service remains an honest typed state, not a test skip or a
manufactured entitlement.

## 24. Contract deviation

None. This plan implements the frozen StoreKit-first, privacy-preserving,
success-only quota policy. A request to retain a fixed price, make a Demo
purchase grant production Pro, use a custom server, transfer StoreKit data to
shared/public storage, add a quota cap for Guest Pass hosting, charge before
persistence, or change Feature/CloudData/manifest ownership is
`CONTRACT_CHANGE_REQUIRED`.

## 25. Implementation order

1. Record shared S0 context, freeze task-owned T0, and add focused failing PurchaseKit tests for the lifecycle,
   `gracePeriod`, StoreKit-only offer contract, matrix decisions, and ledger
   invariants.
2. Replace coarse state/product abstractions with validated entitlement,
   purchase-outcome, catalog, and injected StoreKit-client contracts; remove
   production fallback-price and unverified-Demo paths.
3. Implement the serial entitlement coordinator: refresh, current-entitlement
   classification, transaction updates, purchase, restore, and management
   entry with finish-once/cancellation behavior.
4. Centralize the Free/Pro/paywall resolver and implement the profile-scoped
   quota event ledger, Keychain watermark, private typed-store seam, and
   reconciliation/conflict behavior.
5. Complete failure, privacy, concurrency, and reconciliation tests; freeze
   task-owned T1; run all verification; write Terra self-proof; then hand the unchanged
   worktree and proof to Sol for read-only review. At most two focused
   remediation cycles are permitted.

## 26. Completion criteria

- T0/T1 owned-path byte-manifest comparison proves this task changed only
  section 7 paths; concurrent disjoint sibling paths remain outside this task's
  comparison and proof-only additions remain under this task's proof path.
- The exact entitlement enum includes code case `gracePeriod`, never a generic
  `grace`, and StoreKit-verified active/gracePeriod/billingRetry are the only
  Pro-granting lifecycle states.
- Product price, offer eligibility, transaction validity, restore, updates,
  and management entry use the serialized StoreKit lifecycle; there is no fixed
  production price, synthetic Founding eligibility, or unverified Pro grant.
- One central capability resolver implements every frozen tier limit, paywall
  trigger/prohibition, Free alternative, and retention behavior.
- Quota is atomic, profile-scoped, successful-persistence-only, idempotent,
  anti-rollback, reconcilable through typed private/local/keychain seams, and
  never deletes a project after offline conflict.
- Required generated-project, bootstrap, policy, and diff validation passes
  when the environment exists; otherwise proof reports exit `3` and does not
  claim completion.
- Terra `xhigh` self-proof is coherent, then Sol `xhigh` read-only plan and
  implementation review return `PASS`; human verification remains false.

## 27. Model attestation

The plan author and implementation worker record resolved values rather than
copying a template:

```yaml
agent_name: PURCHASE_WORKER
task_id: SR-RB-PURCHASE-T01
requested_model: gpt-5.6-terra
requested_reasoning: xhigh
resolved_model: <recorded-at-dispatch>
resolved_reasoning: <recorded-at-dispatch>
plan_mode: PLAN_MODE_COMPATIBILITY_FALLBACK
sandbox_mode: workspace-write
independent_verifier: gpt-5.6-sol/xhigh/read-only
human_verification: false
shared_context_snapshot: S0
verified_source_snapshot: T1
```

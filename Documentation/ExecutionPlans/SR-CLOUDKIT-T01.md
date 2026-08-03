# SR-CLOUDKIT-T01 — Private Room / CloudKit Boundary ExecPlan

Author: `TERRA_PLAN_AUTHOR` (`gpt-5.6-terra`, `high`)  
Parent goal: `SR-MVP-002`; planning baseline: `37346a4`; human verification: `false`.

## 1. Task ID

`SR-CLOUDKIT-T01`.

## 2. Goal

Implement deterministic offline-first RoomData and a credential-free, injected
CloudKit private/shared-database boundary for private rooms, challenge,
normalized completion/recap, reaction, report/block, quota, Guest Route Pass,
offline/conflict/retry/migration/iCloud-unavailable, and future CKShare. The
mock is complete automated behavior; tests never contact CloudKit.

## 3. Non-goals

Feature UI/navigation, login, location/live maps, StoreKit execution, live
CKShare/two-account validation, notifications/screenshots/human review; custom
server/Firebase/public DB/discovery/feed/chat/DM/ranking/live location; raw or
recorded GPS, local route, image/unredacted intent, credential, secret; or any
change outside the allowed roots.

## 4. Baseline commit

Plan against `37346a4`. Implement only from the later `PLAN_APPROVED` gate and
record it in proof; reject a frozen-input mismatch.

## 5. Read frozen contract

- `Documentation/Contracts/ProductBaseline.v0.2.md`
- `Documentation/Contracts/DomainContract.v0.1.md`
- `Documentation/Contracts/Ownership.v0.1.md`
- `Documentation/Design/{UXPrinciples,NavigationAndScreens,StateAccessibilityMotion}.v0.1.md`
- `Documentation/ExecutionPlans/SR-G0-T01.md`; master prompt §§8,12,15,17.3,19–20.

## 6. Current implementation state

RoomData is a Foundation marker. CloudData contains only configuration,
untyped `SharedRoomRecord.capsuleData`, and save/list protocol. The arbitrary
`Data` payload cannot model revisions/failures/quotas and can hide prohibited
data, so it is removed. G0 permits RoomData → Domain/PrivacyKit/ShareKit and
CloudData → RoomData plus those modules.

## 7. Changed files

Exact allowlist: `Modules/RoomData/**`, `Modules/CloudData/**`, `CloudKit/**`,
and `.notdone/proofs/SR-CLOUDKIT-T01/**`. New source/tests stay in the first
two roots. `CloudKit/**` is only optional non-secret mapping fixture/schema
material; prefer leaving it untouched.

## 8. New files

Create RoomData `RoomModels`, `RoomRepository`, `MockRoomRepository`,
`RoomQuota`, `RoomDataError`; CloudData `CloudKitConfiguration`,
`CloudKitRecordMapper`, `CloudKitClient`, `CloudKitRoomRepository`,
`CloudDataError`, `RetryPolicy`; focused XCTest/fixtures and task proof. Names
may consolidate, but APIs/tests below are fixed. Replace bootstrap/untyped data
API; do not retain an escape hatch.

## 9. Files that must not change

No `Project.swift`, `App/**`, `Config/**`, contracts/design docs, Domain/
ShareKit/PrivacyKit, other modules, Harness, `.notdone/tasks/**`, prior proof,
generated projects, entitlement/container/account setup, or previous plan.

## 10. Data model

Public RoomData values are immutable `Codable`, `Equatable`, `Hashable`, and
`Sendable`; use Domain `RoomID`, `CompletionID`, `ShapeID`, `RouteID`,
`RouteCapsule`, normalized path only.

```swift
struct RoomMemberID; struct ChallengeID; struct ReactionID; struct RoomRevision
enum RoomMembershipRole { case host, member }
enum RoomVisibility { case invitationOnly }
enum RoomChallengeState { case upcoming, active, joined, completed, closed }
enum BlindRevealState { case concealed, eligible, revealed }
enum GuestRoutePass { case notNeeded, granted }
struct RoomMember; struct PrivateRoom; struct RoomChallenge
struct NormalizedCompletion; struct RoomReaction; struct RoomRecap
struct RoomQuota; struct RoomInvitation; struct RoomMutation; struct RoomSyncResult
```

`PrivateRoom` is invitation-only, 1...12 members, host ID, monotonic revision,
private title/status/current challenge; no discovery/feed/followers/rank/chat/
DM/live-location. `RoomChallenge` has bounded time window/state/reveal,
normalized-only `RouteCapsule`, and Guest Pass. A capsule supports remix/
same-shape generation only; future ShareKit `SharedPlannedRoute` is an explicit
integration dependency, not duplicated or hidden here. `NormalizedCompletion`
has IDs, normalized path, state/timestamp, optional ≤140-grapheme message; no
geography, samples, trace, image, capsule bytes, account/CloudKit/purchase ID.
Reaction is one finite emoji; recap is normalized aggregate/visibility. Quota
is Free max 1 / Pro max 10 active rooms and never makes purchase decisions.

```swift
enum CloudDatabaseScope { case privateDatabase, sharedDatabase }
enum CloudAvailability { case available, unavailable }
struct CloudDataConfiguration; struct CloudShareReference; struct CloudRecordVersion
enum CloudRecordEnvelope: Codable, Equatable, Hashable, Sendable {
  case room(PrivateRoom), challenge(RoomChallenge), completion(NormalizedCompletion)
  case reaction(RoomReaction), recap(RoomRecap), quota(RoomQuota)
}
struct CloudMutationRequest: Codable, Equatable, Hashable, Sendable {
  let schemaVersion: Int; let envelope: CloudRecordEnvelope
}
```

Cloud config requires private/shared scopes and non-secret logical label,
rejecting blank/credential-shaped values. `CloudShareReference` is opaque local
handle/scope—never CKRecordName, participant ID, URL, or serialized `CKShare`.
`CloudMutationRequest` carries exactly one typed v1 Codable envelope; it has no
public `Data` property. If a CloudKit mapper needs bytes internally, a private
codec may hold them only between encode/decode and must never expose/store them.

## 11. APIs and protocol

```swift
protocol RoomRepository: Sendable {
  func rooms() async throws -> [PrivateRoom]
  func invitation(_ invitation: RoomInvitation) async throws -> PrivateRoom
  func create(_ room: PrivateRoom, quota: RoomQuota) async throws -> PrivateRoom
  func join(roomID: RoomID, member: RoomMember) async throws -> PrivateRoom
  func saveChallenge(_ challenge: RoomChallenge, expected: RoomRevision) async throws -> PrivateRoom
  func submit(_ completion: NormalizedCompletion, expected: RoomRevision) async throws -> RoomSyncResult
  func react(_ reaction: RoomReaction, expected: RoomRevision) async throws -> RoomSyncResult
  func recap(roomID: RoomID) async throws -> RoomRecap
  func report(memberID: RoomMemberID, roomID: RoomID) async throws
  func block(memberID: RoomMemberID) async throws
}
actor MockRoomRepository: RoomRepository
protocol RoomMutationQueue: Sendable { func enqueue(_ mutation: RoomMutation) async; func pending() async -> [RoomMutation] }
protocol CloudKitClient: Sendable {
  func accountAvailability() async throws -> CloudAvailability
  func fetch(scope: CloudDatabaseScope, record: CloudRecordVersion?) async throws -> [CloudMutationRequest]
  func save(scope: CloudDatabaseScope, mutation: CloudMutationRequest, expected: CloudRecordVersion?) async throws -> CloudRecordVersion
  func makeShare(for roomID: RoomID) async throws -> CloudShareReference
}
struct CloudKitRoomRepository: RoomRepository
protocol CloudRecordMapping: Sendable { func encode(_ mutation: RoomMutation) throws -> CloudMutationRequest; func decode(_ request: CloudMutationRequest) throws -> RoomMutation }
```

Mock gets injected clock/UUID/fixtures—no network/account/file/random timing—
and fixture controls offline/iCloud unavailable/expired/full/blocked/corrupt
invite/conflict/retryable/duplicate. Duplicate CompletionID returns original
result. Queue sync replays ordered mutations with per-item result. Production
adapter may import CloudKit and adapt injected `CKDatabase`/`CKShare`, but
cannot create default container/embed identifier/call network at init. Tests
use `MockCloudKitClient`; share after host-private record maps invitation-safe
room/challenge/normalized recap only, and failure remains non-public retryable.

## 12. State flow

`draft → quota checked → created|quotaRestricted`; `invite → valid→joined |
expired|full|blocked|corrupt|unavailable`; challenge `upcoming→active→joined→
completed→closed`; completion `local pending→syncing→confirmed|conflictPending|
unavailablePending`; recap `concealed→eligible→revealed`; cloud `available→
queued→upload→acknowledged|retryable|conflict|unavailable`. Optimistic state is
local pending only. Version mismatch returns safe authoritative snapshot plus
retained mutation. Retry is bounded/idempotent. iCloud failure preserves local
creation/Demo and never claims sync. Valid Pro-hosted mission grants Free member
Guest Route Pass without StoreKit/paywall; join/base participation is Free.

## 13. Dependency

RoomData imports Foundation/Domain/PrivacyKit/ShareKit only. CloudData imports
Foundation/CloudKit/Domain/PrivacyKit/ShareKit/RoomData. Depends on G0 PASS and
frozen v0.2/design contracts, not UI. `SharedPlannedRoute` arrives through a
later ShareKit plan; this task cannot invent it.

## 14. Async / concurrency considerations

Mock/queue are actors and public requests/errors are Sendable. Capture expected
revision/idempotency key before suspension; serialize insertion to prevent
duplicate completion/reaction. Client bridges one callback to continuation,
observes cancellation, and retry uses injected bounded scheduler—no detached
task, retry of permanent/block/quota/validation failure, or timing dependence.

## 15. Error handling

`RoomDataError`/`CloudDataError`: `invalidRoom`, `invalidMember`,
`invalidChallenge`, `invalidCompletion`, `invalidReaction`, `invitationExpired`,
`roomFull`, `memberBlocked`, `invitationCorrupted`, `quotaExceeded`,
`duplicateCompletion`, `blindRevealUnavailable`, `conflict(currentRevision)`,
`offline`, `iCloudUnavailable`, `retryable`, `migrationRequired`,
`unsupportedSchema`, `shareUnavailable`, `cancelled`. Errors contain category/
revision only, no payload/coordinate/record/account/share URL/secret.
Cancelled is non-error UI; quota presents Free alternative and feature owns
paywall. Malformed data fails closed/quarantines record, never repairs/discards
local completion/reports success.

## 16. Privacy considerations

Remote fields: private metadata, opaque local IDs, normalized route/completion,
challenge/reveal, one-line message, finite emoji, revision/quota only. Static
checks prohibit GPS/live/local route/image/text/capsule bytes/record IDs/account
identity/credentials/purchase/social discovery/ranking/chat in public remote
model/mapping. Planned geometry only enters via later privacy-masked ShareKit
envelope. Block/report is private safety—not social signal.

## 17. Entitlement considerations

Compiles without real iCloud container/signing/account/entitlement change;
adapter injection has no start-up access. Later approved app wiring may supply
container. Placeholder config is never production evidence. Missing account/
entitlement maps `iCloudUnavailable`/`shareUnavailable`, not crash/server.

## 18. Migration considerations

Mappings require `schemaVersion == 1`; version/change tag remain opaque.
Unknown data returns `migrationRequired`/`unsupportedSchema`. V2 requires new
plan with dual-read before write; no destructive migration, silent conversion,
GPS backfill, or loss of queued v1 mutation.

## 19. Edge cases

1/12/13 members; invalid/duplicate host/member; Free 1/second, Pro 10/11,
quota unavailable; Guest Pass; expired/full/blocked/corrupt invite; capsule
not executable same-course; blind concealment; duplicate/replayed completion;
message 0/140/141; invalid emoji; completion after closed; offline report/block;
offline before/after mutation; unavailable CK/CKShare; 0/1/max retry,
permanent/cancelled/out-of-order ack; revision mismatch/deletion/malformed or
unknown schema; missing client/entitlement; private/shared scope misuse.

## 20. Test list

- Model invariants: invitation-only/cap/roles/time/reveal/normalized completion/
  message/emoji/recap/no forbidden fields.
- Deterministic mock: create/join/Free-Pro quota, lifecycle, Guest Pass,
  invite failures, report/block/reaction/idempotency.
- Queue/conflict: order, retention, retry, unavailable, current revision,
  cancellation/schema/migration handling.
- Cloud mapping: private/shared-only/v1 typed-envelope round trip/forbidden-field
  and public-untyped-`Data` rejection/injected calls/CKShare safe failure/no
  default container/live call.
- Static scan rejects Firebase/http/server keys/GPS/local route/recorded data/
  credentials/public DB/social API; whole scheme remains green.

## 21. Verification commands

Record command/stdout/stderr/exit/tool destination:

```text
tuist generate --no-open
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" -only-testing:RoomDataTests -only-testing:CloudDataTests test
! rg -n "Firebase|URLSession|https?://|API[_-]?KEY|SECRET|password|latitude|longitude|LocalRoutePath|recorded.*GPS|publicDatabase|CKContainer\\.default" Modules/RoomData Modules/CloudData CloudKit
! rg -n "public (let|var).*: Data|public .*Data|capsuleData" Modules/CloudData Modules/RoomData
git diff --check
```

Each negated scan exits 0 only when no forbidden match exists; a match exits 1.
Private bounded codec implementation is tested directly, not manually allowlist-
reviewed. Exit 0 PASS, 1 failure, 3 missing local tool/simulator = INCOMPLETE. Sol/xhigh reruns
all checks at handoff SHA without CloudKit contact.

## 22. Expected proof

`.notdone/proofs/SR-CLOUDKIT-T01/{request-snapshot.md,contract-snapshot.md,
plan-hash.txt,plan-approval.json,model-attestation.json,baseline.txt,
changed-files.txt,git-diff.patch,test-commands.md,stdout.log,stderr.log,
exit-codes.json,handoff.md,final-verifier.md,final-status.txt}`.

## 23. Rollback strategy

Pre-integration discard only worktree. Post-integration revert only allowed
module/optional CloudKit/task-proof paths. No destructive reset/checkout,
remote record deletion, entitlement change, or pending mutation erasure.

## 24. Known uncertainty

Automation cannot prove real account/entitlement/two-person CKShare/production
quota. These are explicitly external human/account evidence, not completion.
Mock/mapping/injected-client/error tests never claim live CloudKit success.

## 25. Contract deviation

None. User authorized Terra/high instead of Luna. This is persisted
`PLAN_MODE_COMPATIBILITY_FALLBACK` under ROOT plan/proof authority. Master
prompt's optional public DB loses to frozen v0.2: private/shared plus CKShare
only.

## 26. Implementation order

1. Remove bootstrap/untyped payload; add validated v1 models/errors.
2. Add deterministic mock, queue, conflict/idempotency/block/report/Guest Pass.
3. Add injected config/mapping/client/CloudKit/CKShare adapter.
4. Add model/mock/mapping/privacy/failure tests.
5. Run automated proof then Sol/xhigh independent verification.

## 27. Completion criteria

Only allowed roots change. Mock covers private cap-12 rooms, Free 1/Pro 10
quota, challenge/reveal/recap, idempotent completion, emoji, report/block,
offline/conflict/retry/unavailable/Guest Pass. Adapter is injected/private-
shared/v1/credential-free with safe CKShare and no server/Firebase. No remote
model carries prohibited GPS/local/secret/social/public-untyped-Data. Build/tests/
scans/diff pass with coherent Terra/high proof and Sol/xhigh PASS; no human or
account verification.

### Planning model attestation

```yaml
agent_name: TERRA_PLAN_AUTHOR
task_id: SR-CLOUDKIT-T01-P
requested_model: gpt-5.6-terra
resolved_model: gpt-5.6-terra
requested_reasoning: high
resolved_reasoning: high
plan_mode: compatibility-fallback-read-only
sandbox_mode: workspace-write-plan-proof-only
baseline_commit: 37346a4
worktree: /Users/bbdyno/Repository/ShareRoom
allowed_paths: [Documentation/ExecutionPlans/SR-CLOUDKIT-T01.md, .notdone/proofs/SR-CLOUDKIT-T01/**]
implementation_model: gpt-5.6-terra
implementation_reasoning: high
verifier_model: gpt-5.6-sol
verifier_reasoning: xhigh
human_verification: false
```

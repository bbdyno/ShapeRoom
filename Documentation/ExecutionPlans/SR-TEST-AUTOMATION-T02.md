# SR-RB-TEST-AUTOMATION-T01 — Rebuild Master Verification ExecPlan

Status: `PLAN_MODE_COMPATIBILITY_FALLBACK`
Plan and implementation: `gpt-5.6-terra` / `xhigh`
Independent verifier: `gpt-5.6-sol` / `xhigh`, read-only
Parent goal: `SR-REBUILD-003`; human verification: `false`.

## 1. Task ID

`SR-RB-TEST-AUTOMATION-T01`, selected only under `SR-REBUILD-003` after every
declared dependency has current PASS proof. It is not a retry or reuse of
historical `SR-TEST-AUTOMATION-T01` evidence.

## 2. Goal

Build the downstream master local verifier: a complete frozen-completion
coverage ledger, deterministic integration/UI tests, source/resource/privacy
gates, safe XCResult attachments, task-owned T1 plus integrated S1-product/C1
NotDone proof. It must prove
actual behavior and visible/accessibility states; source markers, prose,
snapshots, and old PASS records do not substitute.

## 3. Non-goals

- Do not edit `Project.swift`. Its already-present `ShapeRoomIntegrationTests`
  and `ShapeRoomUITests` targets and scheme entries are immutable verified
  inputs preserved by the prerequisite iOS task before that task freezes T1.
  There is no post-dependency ROOT manifest mutation.
- Do not edit app/modules/Harness/config/task/goal/request/completion or product/
  design/data contracts, historical plans/proof, or `.codex/**`.
- Do not alter existing upstream G0 commands or use new master scripts to
  certify upstream tasks. Dependencies retain their task-contract commands.
- Do not use live CloudKit, StoreKit, HealthKit, MapKit routing, account/network
  service, custom server, or a human visual-review substitute.

## 4. Baseline commit

No commit, branch, or source head is assumed. ROOT's common
`S0-rebuild.json` is plan-gate context only; it never rejects a disjoint sibling
change. After dependency handoff confirms the iOS task preserved the existing
test-target manifest entries, the delivered Harness records only this task's
owned-path `T0`:

```sh
Harness/shaperoom-harness source-manifest --scope task --goal SR-REBUILD-003 \
  --task SR-RB-TEST-AUTOMATION-T01 --snapshot T0 \
  --output .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/T0-owned.json
```

Before writable verification, ROOT records `T1` over only
`Tests/IntegrationTests/**`, `Tests/UITests/**`,
`scripts/verification/**`, and
`Documentation/Verification/MasterCompletion.v1.md`, excluding proof output.
Disjoint sibling changes are permitted. Task manifests sort safe regular paths
and hash path, mode, length, content, and aggregate digest; they reject
duplicates, symlinks, special files, and unstable inventory.

ROOT then freezes `S1-product.json` over integrated product source/resources/
configuration/tests/Harness/scripts, explicitly excluding `.notdone/**` and
`Documentation/Verification/**`. ROOT separately freezes `C1-control.json`
over request, frozen contracts, approved plans, and task JSON normalized by
removing `status` and reconciliation fields. Thus final READY-to-PASS task
updates, proof records, and
`Documentation/Verification/RebuildFinalVerification.md` cannot invalidate
S1-product; C1 semantic verification requires unchanged normalized controls,
valid proof/current manifest references, expected `READY -> PASS`, and final
report references to S1/C1 with an allowed state. No Git state is source
identity.

The C1 control set is exactly: (1) the immutable request snapshot; (2) goal
JSON normalized by excluding mutable `status`, `current_gate`, `completed_at`,
`completion_proof`, and `verification_summary`; (3) the completion contract;
(4) every contract named by that goal's `normative_contracts` list; (5) the
integrated `SR-REBUILD-003` plan and exactly these seven T02 plans:
`SR-CLOUD-SOCIAL-T02`, `SR-DESIGN-SYSTEM-T02`, `SR-HARNESS-T02`,
`SR-IOS-APP-T02`, `SR-PURCHASE-T02`, `SR-ROUTE-CORE-T02`, and
`SR-TEST-AUTOMATION-T02`; (6) `.codex/config.toml` and selected
`.codex/agents/*.toml` files; (7) `SR-RB-MODEL-T01` verification and model
catalog; (8) Sol plan approval; and (9) every `SR-RB-*.json` task normalized by
excluding `status`, `reconciled_by`, `reconciled_at`, `verified_at`, and
`verification_result`. No proof record, task-status transition, or final
verification document is a C1 content hash; each is checked only by C1 semantic
and expected-transition validation.

## 5. Read frozen contract

- `.notdone/{requests/SR-REBUILD-003.md,goals/SR-REBUILD-003.json,
  contracts/SR-REBUILD-003.completion.json}` and current task contracts for
  this task, its six dependencies, `SR-RB-PLAN-GATE-T01`, and
  `SR-RB-FINAL-VERIFY-T01`.
- `Documentation/ExecutionPlans/SR-REBUILD-003.md`, this plan, and current
  `Project.swift` test-target/scheme definitions as read-only inputs.
- `Documentation/Contracts/{ProductBaseline.v0.5,DomainContract.v0.2,
  Ownership.v0.4,CloudDataContract.v0.1,RepositoryContracts.v0.1,
  RecordSizeBudgets.v0.1}.md`.
- `Documentation/Product/{RoomMechanics.v0.2,Monetization.v0.3,
  EntitlementQuotaLifecycle.v0.1,HealthImportFlow.v0.1,FreeProMatrix.v0.2}.md`.
- `Documentation/Design/{DesignBaseline.v0.1,NavigationAndScreens.v0.3,
  StateAccessibilityMotion.v0.2,VisualDirection.v0.2,BrandSystem.md,
  FontStrategy.md,IconographySystem.md,LiquidNavigation.v0.1.md}`.
- `Harness/contracts/active-routing.v1.json` and `SR-RB-MODEL-T01` evidence.

Missing behavior/assets or an unmapped completion string fails or returns
`CONTRACT_CHANGE_REQUIRED`; it never narrows the matrix implicitly.

## 6. Current implementation state

Existing fixtures/UI tests and `verify_local_mvp.sh` are historical: they use
old contract revisions, an account-gate expectation, historical proof paths,
no T0/T1 or S1-product/C1-control binding, obsolete navigation assumptions, and no one-to-one rebuild
completion matrix. The current scanner cannot prove local onboarding/four tabs,
current privacy/social/monetization rules, custom brand assets/font,
liquid/fallback states, or routing-proof provenance. No master scan/runner/
readonly verifier or `MasterCompletion.v1.md` exists. Existing result metadata
also includes unnecessary simulator identity. These are gaps to fix, not proof.

## 7. Changed files

Exact implementation allowlist:

```text
Tests/IntegrationTests/**
Tests/UITests/**
scripts/verification/scan_master_completion.sh
scripts/verification/verify_master_completion.sh
scripts/verification/verify_master_readonly.sh
Documentation/Verification/MasterCompletion.v1.md
.notdone/proofs/SR-RB-TEST-AUTOMATION-T01/**
```

Update stale test expectations only in the two test trees. Add the downstream
master scripts and document. Do not edit `scan_contracts.sh`, `run_tuist.sh`,
or G0 bootstrap behavior used by upstream tasks.

## 8. New files

Add strict v1 master fixtures under both permitted fixture directories, focused
`MasterCompletionIntegrationTests.swift` and
`MasterCompletionUITests.swift` (or equivalent current test-tree files), the
three scripts below, and exactly
`Documentation/Verification/MasterCompletion.v1.md`:

```text
scripts/verification/scan_master_completion.sh
scripts/verification/verify_master_completion.sh
scripts/verification/verify_master_readonly.sh
```

All proof/attachment manifests are created only below the selected proof path.

## 9. Files that must not change

Everything outside section 7, especially
`scripts/verification/scan_rebuild_contracts.sh`, `Project.swift`, `Workspace.swift`,
`Tuist/**`, `App/**`, `Modules/**`, `Harness/**`, `scripts/harness/**`,
`Config/**`, `.codex/**`, all task/goal/request/contract files,
`Documentation/Integration/**`, historical plans/proof, and generated Xcode
output. ROOT's separately authorized R2 hunk is input, never worker authority.

## 10. Data model

Use closed versioned documents:

```text
MasterScenarioFixture { schemaVersion: 1, id, contractRequirement, category,
  launchMode, inputs, expectedVisible, expectedBehavior, privacyRules }
MasterUIFixture { schemaVersion: 1, id, appearance, contentSize,
  accessibilityFlags, launchArguments, steps, requiredIdentifiers, attachments }
MasterCoverageRecord { requirement, proofKind, testID|scanID|externalEvidence,
  fixtureID?, status }
AttachmentMetadata { schemaVersion: 1, testIdentifier, fixtureID,
  attachmentName, sha256, pngSignature, taskManifestSHA256, productManifestSHA256 }
```

`MasterCompletion.v1.md` and proof `master-coverage-manifest.json` map every
exact requirement string in the completion contract to behavior test, scan,
proof check, or explicit external-evidence receipt. Unknown/missing strings
fail. Fixtures use normalized mock values only: never coordinates, raw route/
workout data, HealthKit/CloudKit/account/device IDs, secrets, purchase tokens,
source app, URLs, media, user text, or exact product/person timestamps.

## 11. APIs and protocol

Only this downstream task creates:

```text
scripts/verification/scan_master_completion.sh --task-manifest <T1-owned.json>
scripts/verification/verify_master_completion.sh
  --task-manifest <T1-owned.json> --artifacts <task-proof-artifacts>
scripts/verification/verify_master_readonly.sh
  --product-manifest <S1-product.json> --control-manifest <C1-control.json> \
  --proof-dir <task-proof-dir>
```

The T1-owned argument is mandatory for per-task self proof; product/control are
mandatory for final/master review. Absence or mismatch is exit 2/1, never
unbound execution. `scan_master_completion` is read-only: rehash T1 and validate
fixtures/coverage/assets/resources/source policy. `verify_master_completion`
runs the scan, fresh local install, serial build/tests/result bundles, safe
attachment export, then rehashes T1 before PASS.
`verify_master_readonly` opens no simulator/test/write path and emits one
bounded JSON result after S1-product/C1/proof/artifact/provenance validation.
It allows proof/final-report bytes only through C1 semantic transition rules,
never as S1-product content.

## 12. State flow

```text
current dependency proof + verified existing test-target manifest + S0 context -> T0
-> master fixtures/coverage/tests -> ROOT T1 + S1-product + C1-control
-> master static scan -> fresh install -> serial integration/UI matrix
-> XCResult export -> T1/S1-product/C1 recheck -> Terra self proof
-> Sol read-only verification -> ROOT preserves Sol stdout
-> local PASS | FAIL | INCOMPLETE | BLOCKED
```

Every screenshot follows runtime visible/hittable/accessibility assertions;
missing identifier/asset/state or a privacy leak fails before attachment PASS.

## 13. Dependency

Wait directly for `SR-RB-PLAN-GATE-T01` and current PASS from `SR-RB-HARNESS-T01`,
`SR-RB-DESIGN-SYSTEM-T01`, `SR-RB-ROUTE-CORE-T01`,
`SR-RB-CLOUD-SOCIAL-T01`, `SR-RB-PURCHASE-T01`, and
`SR-RB-IOS-APP-T01`. The prerequisite iOS task must preserve and verify the
already-present test targets/scheme before freezing its T1; ROOT hands off its
existing G0 verification. The Harness supplies current routing, T0/T1,
S1-product/C1-control, and
read-only proof interfaces. This task alone creates master scripts; final
verification consumes its fixed S1 proof. No live service dependency exists.

## 14. Async / concurrency considerations

Run serially with fresh install and unique result bundle outside source/proof
scope, bounded UI waits, isolated mocks/defaults/artifact names, no wall-clock
or network routing dependency, and T1/S1-product checks before/after output. No test shares
a writable proof directory. A runner does not poll forever or retry an assertion.

## 15. Error handling

New scripts exit `0` local PASS, `1` behavior/visual/privacy/coverage/hash/
attachment failure, `2` invocation/fixture/coverage/proof schema failure, and
`3` unavailable tooling/simulator, unsafe artifact write, or unstable source.
Output is bounded/redacted. Retry once only after a documented transient
simulator/Xcode service exit 3 with fresh uninstall/result bundle and new
T1/S1-product/C1 checks; record both attempts. Never retry 1/2 or a missing
required resource.

## 16. Privacy considerations

Positive and negative gates prove normalized ShapeSpec/result and explicit
masked planned-course sharing only. They reject raw recorded GPS/HealthKit
samples/IDs, exact workout time/metrics/source app, account/CloudKit identifiers,
home area, credentials, media, public discovery, and unfiltered content from
serializable share/cloud/result APIs, fixtures, logs, accessibility text, and
attachments. UI proves sanitized preview and local-only/import fallback without
reading raw paths.

Export only a named XCResult attachment after PNG magic/SHA checks. Metadata
contains fixture/test name and S1 digest, never UDID/account/raw tree/user data.
Technical task verification timestamps are separate from user/product data.

## 17. Entitlement considerations

Deterministic providers cover Free/Pro limits; persist-success-only and
idempotent quota; Precision; 3–5 candidates; Guest Pass; unavailable/pending/
active/grace/billing-retry/expired/refunded/revoked; restore/manage; and data
retention. They assert forbidden paywalls at launch/onboarding/Follow/room
acceptance/base participation/HealthKit/basic completion/safety/privacy/first
result and every approved contextual trigger. They do not claim external
StoreKit/Sandbox evidence.

## 18. Migration considerations

Fixtures/coverage are v1 and fail closed on unknown version/string. Historical
T01 inputs/results are immutable and not upgraded. Added contract requirements
need versioned fixtures/mapping and a contract gate. S0/S1 and proof manifests
are not app persistence. Tests never mutate real local/CloudKit/quota/room data.

## 19. Edge cases

- Local onboarding/resume/skip without auth, SIWA, location, iCloud, HealthKit,
  or paywall; all four tabs/reselect/contextual Run/result/recap.
- Inputs/Pro gates/invalid shape/no candidate/persist-before-quota/route failure,
  capsule v1/v2/corrupt files, read-only HealthKit outcomes/Guide Only/manual
  matching and sanitized sharing.
- Private 12-member invite/join/leave/block/report, mock/cloud/offline/iCloud
  unavailable distinction, challenge lifecycle/duplicate submit/atomic reveal/
  reaction/recap/Follow/Remix/Guest Pass, and absence of public social features.
- Custom asset/font loadability, light/dark/accessibility size/44pt/contrast/
  reduced-transparency/reduced-motion, empty/loading/offline/restricted/error/
  success focus/order, and absent identifier/asset.
- S1/artifact mutation, stale/malformed PNG/XCResult, collision, external-
  evidence missing, unavailable target/simulator/toolchain.

## 20. Test list

The required coverage ledger maps every completion requirement and these groups:

1. Contract/source/resource: S1/task/routing hashes, no server/auth/Firebase or
   HealthKit-write APIs, CloudKit/record-budget/mock boundaries, no raw fields,
   actual custom icon/font manifest—not SF Symbol/placeholder substitution.
2. Local behavior: anonymous onboarding/profile, Create → candidate → persisted
   route/quota → tracking → review → sanitized share → Result → Results.
3. Route/import/privacy: ShapeSpec/candidate validation, honest failure, capsule
   v1/v2/masking, import-first read-only/fallback/Guide Only/aggregate result,
   denylist scans.
4. Social/data: private mock/cloud/local/offline matrices, capacity/invites/
   states/reveal/recap/reactions/safety/no-public behavior and idempotent limits.
5. Monetization: limits, non-consumption, reconciliation/Guest Pass, entitlement
   transitions, permitted and prohibited paywall paths.
6. Visual/accessibility UI: visible text, identifiers, hittability/dimensions,
   layout transition, focus/order, light/dark/Dynamic Type/Reduce Motion/Reduce
   Transparency, named result/room/recap/paywall screenshots.
7. Proof integrity: result summaries, attachment provenance/redaction, coverage/
   artifact/proof manifests, S1 recheck, Harness self proof, Sol no-write read.

## 21. Verification commands

Terra, after ROOT freezes T1/S1-product/C1-control:

```sh
scripts/verification/scan_master_completion.sh --task-manifest "$T1_OWNED"
scripts/verification/verify_master_completion.sh --task-manifest "$T1_OWNED" \
  --artifacts .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/artifacts
Harness/shaperoom-harness verify-task --goal SR-REBUILD-003 \
  --task SR-RB-TEST-AUTOMATION-T01
Harness/shaperoom-harness collect-proof --goal SR-REBUILD-003 \
  --task SR-RB-TEST-AUTOMATION-T01
git diff --check
```

Sol only:

```sh
scripts/verification/verify_master_readonly.sh \
  --product-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/S1-product.json \
  --control-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/C1-control.json \
  --proof-dir .notdone/proofs/SR-RB-TEST-AUTOMATION-T01
Harness/shaperoom-harness inspect-proof --goal SR-REBUILD-003 \
  --task SR-RB-TEST-AUTOMATION-T01 --task-manifest "$T1_OWNED" --read-only
Harness/shaperoom-harness verify-master --goal SR-REBUILD-003 \
  --task SR-RB-TEST-AUTOMATION-T01 \
  --product-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/S1-product.json \
  --control-manifest .notdone/proofs/SR-RB-TEST-AUTOMATION-T01/C1-control.json --read-only
git diff --check
```

ROOT stores Sol stdout verbatim; Sol writes no proof/source byte.

## 22. Expected proof

Proof contains `T0-owned.json`, `T1-owned.json`, references to
`S0-rebuild.json`,
`.notdone/proofs/SR-RB-TEST-AUTOMATION-T01/S1-product.json` and
`.notdone/proofs/SR-RB-TEST-AUTOMATION-T01/C1-control.json`,
`master-coverage-manifest.json`, `master-scan.json`, `fixture-manifest.json`,
`source-policy-report.json`, `command-ledger.json`, `retry-ledger.json`,
`test-summary-manifest.json`, `attachment-manifest.json`,
`redaction-result.json`, `implementation-attestation.json`,
`self-verification.json`, `artifact-manifest.json`,
`proof-record-manifest.json`, `source-proof-integrity.json`, `proof.json`, and
ROOT's unmodified `sol-readonly-review.json`. `artifacts/` holds only approved
machine summaries/PNGs and safe metadata, all T1/S1-product/C1/task/plan/routing
bound. Proof/final-report bytes are excluded from S1-product but must pass C1
normalized-control and READY-to-PASS semantics. External-evidence rows stay
explicitly pending.

## 23. Rollback strategy

Reverse only section-7 changes in this task worktree while retaining T0/T1 and a
rollback record. Do not reset/force-checkout shared source, delete failure proof,
loosen fixtures/scans, change a contract/task, or modify ROOT's R2 hunk. Return
an upstream failure to its owner through ROOT with the current failing proof.

## 24. Known uncertainty

Integrated upstream bytes, R2 target generation, Xcode/simulator/custom asset
availability, and external CloudKit/StoreKit evidence are unknown. Local tests
prove mocks/offline/system-unavailable paths only; CloudKit dashboard/CKShare
across accounts, MapKit quality, HealthKit data/authorization, StoreKit sandbox,
and asset licensing remain explicit external-evidence rows.

## 25. Contract deviation

None. `PLAN_MODE_COMPATIBILITY_FALLBACK` is not a model fallback. Terra/xhigh
implements/self-verifies; Sol/xhigh is read-only. R2 is a ROOT prerequisite, not
worker authority. Existing G0 remains upstream-only.

## 26. Implementation order

1. Verify the direct plan gate, dependencies/routing, and ROOT R2/G0 handoff;
   consume S0 context and record T0.
2. Write the exact completion ledger and strict fixtures before assertions.
3. Replace stale tests/add deterministic integration and UI tests.
4. Add only downstream master scan/runner/readonly scripts and safe exporter.
5. ROOT freezes T1, S1-product, and C1-control; run serial matrix and recheck
   all three before self-verification/collection.
6. Send Sol only section-21 reads; ROOT records its result unchanged.

## 27. Completion criteria

Only section-7 paths changed; the direct plan gate/dependencies and immutable
existing test-target manifest input are current; T0/T1 cover only owned paths;
S1-product and C1-control agree; every
completion string is mapped; all local behavior,
privacy, visual/accessibility, resource, attachment, and proof-integrity gates
pass; owned bytes equal T1 and integrated product bytes equal S1-product after
proof; C1 confirms READY-to-PASS/proof/final-report semantics; and Sol's reads
agree. Missing required
asset/surface/identifier, unmapped rule, raw leak, source mismatch, or Sol write
is not PASS. This task can report only local automation/proof: outstanding
external evidence remains `LOCAL_MVP_COMPLETE_AWAITING_EXTERNAL_EVIDENCE` or
`BLOCKED_WITH_EXACT_CAUSE` for final verification, never a self-issued
`LOCAL_MVP_COMPLETE`.

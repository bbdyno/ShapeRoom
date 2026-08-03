# SR-TEST-AUTOMATION-T01 — Deterministic Local MVP Verification ExecPlan

Author: `TERRA_PLAN_AUTHOR` (`gpt-5.6-terra`, `high`)  
Parent goal: `SR-MVP-002`; planning baseline: `37346a4`; human verification: `false`.

## 1. Task ID

`SR-TEST-AUTOMATION-T01`.

## 2. Goal

Add deterministic integration/UI-smoke fixtures, automated Demo screenshot
proof, static contract scans, and one verification entrypoint for the local
MVP. It proves the offline flow and contractual negative cases without Apple
accounts, network, CloudKit, StoreKit, real location, or human inspection.

## 3. Non-goals

No production source/module/manifest/config/entitlement change; no Harness
modification; no live CloudKit/CKShare/StoreKit/location/account test; no
custom server/Firebase; no generated screenshot approval; no manual test.

## 4. Baseline commit

Plan against `37346a4`. Implementation begins only from a later approved-plan
gate and records its exact baseline in task proof.

## 5. Read frozen contract

- `Documentation/Contracts/{ProductBaseline.v0.2,DomainContract.v0.1,Ownership.v0.1}.md`
- `Documentation/Design/{NavigationAndScreens,StateAccessibilityMotion,UXPrinciples,DesignTokens}.v0.1.md`
- `.notdone/contracts/SR-MVP-002.completion.json`, G0 plan, master prompt §§8,18–20.

## 6. Current implementation state

G0 supplies 19 module XCTest targets and `Harness/tests/test_g0_bootstrap.sh`.
There is no `Tests/**`, `scripts/verification/**`, `Documentation/Verification/**`,
Demo implementation, integration target, or UI test target. `Project.swift` is
frozen and only includes module unit tests. This task owns an exact manifest
change request; a ROOT-owned pre-approved integration subtask applies it before
drivers/scripts run. The worker never edits the manifest.

## 7. Changed files

Exact allowlist:

```text
Tests/IntegrationTests/**
Tests/UITests/**
scripts/verification/**
Documentation/Verification/**
Documentation/Integration/ManifestChangeRequests/SR-TEST-AUTOMATION-T01.md
.notdone/proofs/SR-TEST-AUTOMATION-T01/**
```

No source, manifest, App, Modules, Config, Harness, or existing test changes.
Only ROOT's separately approved integration subtask may apply the exact
`Project.swift` hunk recorded in this task's manifest request.

## 8. New files

Create `Tests/IntegrationTests/Fixtures/*.json`, `IntegrationScenarios.md`, and
`ShapeRoomIntegrationTests.swift`; `Tests/UITests/Fixtures/*.json`,
`DemoSmokeScenario.md`, and `ShapeRoomUITests.swift`;
`scripts/verification/verify_local_mvp.sh`, `select_simulator.sh`,
`run_demo_smoke.sh`, `scan_contracts.sh`, and `Documentation/Verification/
LocalMVPVerification.v0.1.md`; plus the exact manifest request at
`Documentation/Integration/ManifestChangeRequests/SR-TEST-AUTOMATION-T01.md`.
Scripts are POSIX shell plus Python standard library; outputs/proof names are deterministic.

## 9. Files that must not change

All non-allowlisted paths, especially `Harness/**`, `scripts/harness/**`,
`Project.swift`, `Workspace.swift`, `App/**`, `Modules/**`, `Config/**`,
`.notdone/tasks/**`, contracts/design, and prior proof/ExecPlans. Do not alter
G0 test behavior or manufacture a passing result by rewriting its output.

## 10. Data model

Fixtures are versioned JSON value documents, never app persistence:

```text
ScenarioFixture { schemaVersion: 1, id, category, inputs, expected }
DemoFixture { schemaVersion: 1, id, launchArguments, steps, expectedIdentifiers,
              expectedTextTokens, screenshotName }
```

Allowed category IDs: `free_standard_quota`, `pro_precision_entitlement`,
`guest_route_pass`, `received_follow_free`, `privacy_mask`, `route_validation`,
`corrupt_capsule`, `offline_room`, `duplicate_completion`, `icloud_unavailable`.
Fixture values use normalized points/opaque UUIDs/mock labels only. They exclude
geography, raw/recorded samples, route capsule bytes, credentials, account/CK
record identifiers, user imagery, unredacted intent, server URL, and secret.

## 11. APIs and protocol

Shell interface is stable:

```text
scripts/verification/select_simulator.sh [--require-booted]
scripts/verification/scan_contracts.sh
scripts/verification/run_demo_smoke.sh --udid <UDID> --artifacts <DIR>
scripts/verification/verify_local_mvp.sh [--artifacts <DIR>]
```

`select_simulator` prints exactly one `name=<...> udid=<...>` and exits 3 if
no available iOS simulator. `scan_contracts` validates frozen static policy;
the executable `ShapeRoomIntegrationTests` validates fixture expectations against
the injected deterministic module/app seams. `ShapeRoomUITests` uses
`XCUIApplication` and `XCUIElement` accessibility identifiers `tab-create`,
`demo-candidate`, `route-detail`, `start-demo`, `demo-run`, and `result-summary`;
it launches a debug ShapeRoom binary with deterministic
`-SRDemoFixture`/`-SRDisableExternalServices YES` arguments, waits for known
identifiers, drives Create→candidate→route detail→Demo Run→Result, and captures
a simulator PNG. `verify_local_mvp` runs installed XCTest/XCUITest targets in
fixed order, writes an exit ledger, and never changes source.

The manifest request contains one ROOT-only exact `Project.swift` addition:
`ShapeRoomIntegrationTests` (`.unitTests`, `Tests/IntegrationTests/**`, depends
on `ShapeRoom`) and `ShapeRoomUITests` (`.uiTests`, `Tests/UITests/**`, depends
on `ShapeRoom`), plus both `.testableTarget` entries in the existing shared
`ShapeRoom` scheme test action. No other manifest line is authorized.

## 12. State flow

```text
preflight → static scan → generate → select simulator → build/test
→ integration fixtures → Demo launch → candidate → detail → Demo Run → result
→ screenshot/metadata → proof reconciliation → PASS | FAIL | INCOMPLETE
```

Fixture expectation failures are FAIL. The normal supported environment applies
the ROOT manifest subtask then passes driver/UI smoke. Missing local
tool/simulator/runtime is INCOMPLETE. Screenshot capture follows the actual
identifier sequence and is proof only after Result is present; it is not a
human visual gate. External services remain disabled throughout.

## 13. Dependency

Depends on G0 PASS, frozen product/design contracts, Feature/Create/Run/Result
Demo seams/identifiers, and ROOT's approved manifest integration subtask. It
has no live CloudKit/StoreKit dependency. Existing module tests remain owned by
their modules; this workstream adds separate driver targets only through ROOT.

## 14. Async / concurrency considerations

Scripts run serially, create one explicit artifact directory, trap cleanup,
and never parallel-run simulator or write the same proof. UI polling has a
fixed timeout and bounded 250 ms interval; no indefinite sleep/retry. Retry
only boots/launches once after a transient simulator failure, recording both
attempts; no retry on contract, missing identifier, or fixture mismatch.

## 15. Error handling

Exit codes: `0` PASS; `1` assertion/build/test/static/fixture/UI-flow failure;
`2` malformed invocation/fixture; `3` unavailable tool/simulator/app/UI hook;
`4` artifact write failure. Stdout is concise stage status; stderr is sanitized
and omits launch arguments containing data. A screenshot is deleted on failed
flow and never upgrades incomplete/failure to PASS.

## 16. Privacy considerations

Static scans fail code/fixtures/proof artifacts containing server/Firebase/
URLSession/URL, credentials/secrets, GPS latitude/longitude/`CLLocation`,
`LocalRoutePath`, recorded samples, CK record identifiers, and raw capsule data
in share/room/recap paths. UI launch disables external services; screenshot is
of deterministic normalized mock data, filename has no user/route/account ID,
and no raw accessibility tree is stored.

## 17. Entitlement considerations

The test path requests no entitlement or permission and uses unsigned simulator
build. CloudKit/StoreKit/location/notification/account calls are prohibited in
Demo smoke static scan and launch environment. Missing Apple account/capability
is expected to map to INCOMPLETE/unavailable, not a request for user evidence.

## 18. Migration considerations

Fixtures/schema/document are v1. Unknown version fails 2; additive v2 needs a
new plan with versioned decoder and preserved v1 fixture coverage. Screenshots
and DerivedData are ephemeral proof artifacts, never migration input.

## 19. Edge cases

- Free fourth/fifth Standard project and three/four refinements; one lifetime
  Precision trial, Pro Precision/3–5 candidates, unavailable entitlement.
- Free user joins Pro-hosted mission via Guest Route Pass; received Follow/base
  room/result sharing never paywalled; explicit quota boundary only.
- Invalid normalized point/path/distance/score; corrupted/unsupported capsule;
  privacy-mask absence/recorded GPS leak; offline/iCloud-unavailable room;
  duplicate completion/retry/conflict remains one completion.
- No simulator, boot timeout, UI interruption, missing identifier/binary/Demo
  fixture, accessibility Dynamic Type label token, Reduce Motion, stale image,
  artifact path collision, changed static contract, and unavailable feature.

## 20. Test list

- Fixture contract tests validate all IDs/version/forbidden fields/expected
  outcomes and coverage of quota, entitlement/trial, Guest Pass, free Follow,
  privacy, route validation, corrupted capsule, offline room, duplicate
  completion, iCloud unavailable.
- `scan_contracts.sh` checks public Domain capsule exclusion, no server/Firebase
  markers, paywall prohibitions, room cap/private-only/no social discovery, and
  required four tabs/Demo/accessibility identifiers/text contracts.
- Scheme unit tests execute all current module tests; `ShapeRoomIntegrationTests`
  consumes Integration fixtures after ROOT applies the exact request.
- `ShapeRoomUITests` drives deterministic Demo using `XCUIApplication`/
  `XCUIElement` IDs and records Result PNG/JSON (fixture, UDID, build, IDs, SHA-256).

## 21. Verification commands

```text
Harness/tests/test_g0_bootstrap.sh
scripts/verification/scan_contracts.sh
scripts/verification/select_simulator.sh
scripts/verification/verify_local_mvp.sh --artifacts .notdone/proofs/SR-TEST-AUTOMATION-T01/artifacts
git diff --check
```

`verify_local_mvp` invokes `tuist generate`, resolved-destination
`xcodebuild build-for-testing/test-without-building` including
`ShapeRoomIntegrationTests` and `ShapeRoomUITests`, fixture checks, and UI smoke.
The ROOT manifest request adds both targets and shared-scheme test-action entries
exactly; supported runtime exits 0, while exit 3 is environment INCOMPLETE only.
Sol/xhigh independently reruns G0, static scan, and available local proof path.

## 22. Expected proof

`.notdone/proofs/SR-TEST-AUTOMATION-T01/{request-snapshot.md,contract-snapshot.md,
plan-hash.txt,plan-approval.json,model-attestation.json,baseline.txt,
changed-files.txt,git-diff.patch,test-commands.md,stdout.log,stderr.log,
exit-codes.json,artifacts/demo-result.png,artifacts/demo-result.json,handoff.md,
final-verifier.md,final-status.txt}`.

## 23. Rollback strategy

Before integration discard this task worktree only. After integration, revert
only allowlisted fixtures/scripts/verification docs/proof and separately
recorded ROOT manifest hunk. Never reset, checkout destructively, change Harness, delete application data, or retain
screenshots outside the task proof.

## 24. Known uncertainty

The current baseline lacks drivers/Demo hooks, but this is not an accepted end
state: the owned ROOT manifest subtask and feature dependency must land before
verification. A genuinely unavailable local runtime remains exit 3 environment
INCOMPLETE; on supported simulator/toolchain, driver and Demo smoke must pass.
No human visual assessment substitutes for automated screenshot proof.

## 25. Contract deviation

None. User-authorized `gpt-5.6-terra`/high replaces Luna. This persisted
plan-only write is `PLAN_MODE_COMPATIBILITY_FALLBACK`. The manifest request is
not worker authority: ROOT applies its exact approved hunk in a bounded
integration subtask. Harness/product/privacy/server/entitlement policy is unchanged.

## 26. Implementation order

1. Add fixtures, XCTest/XCUITest drivers, verification doc, exact ROOT manifest request.
2. ROOT applies two test targets and shared-scheme test-action entries.
3. Implement scan/selector/serial entrypoint/Demo artifact metadata.
4. Run targets/UI smoke/G0/static stages, collect proof, then Sol/xhigh review.

## 27. Completion criteria

Only exact allowlist plus separately approved ROOT manifest hunk changes.
Fixtures cover every stated scenario; ROOT applies test-target/scheme entries;
scripts select simulator, static-scan, use no external service, run XCTest/
XCUITest, and capture Result only after actual Demo. Supported runtime passes;
unavailable runtime is exit 3 INCOMPLETE. Harness unchanged, Terra proof coherent,
Sol/xhigh PASS, no human verification.

### Planning model attestation

```yaml
agent_name: TERRA_PLAN_AUTHOR
task_id: SR-TEST-AUTOMATION-T01-P
requested_model: gpt-5.6-terra
resolved_model: gpt-5.6-terra
requested_reasoning: high
resolved_reasoning: high
plan_mode: compatibility-fallback-read-only
sandbox_mode: workspace-write-plan-proof-only
baseline_commit: 37346a4
worktree: /Users/bbdyno/Repository/ShareRoom
allowed_paths: [Documentation/ExecutionPlans/SR-TEST-AUTOMATION-T01.md, .notdone/proofs/SR-TEST-AUTOMATION-T01/**]
implementation_model: gpt-5.6-terra
implementation_reasoning: high
verifier_model: gpt-5.6-sol
verifier_reasoning: xhigh
human_verification: false
```

# SR-RB-HARNESS-T01 — Rebuild Compatibility Harness ExecPlan

Status: `PLAN_MODE_COMPATIBILITY_FALLBACK`
Plan and implementation: `gpt-5.6-terra` / `xhigh`
Independent verifier: `gpt-5.6-sol` / `xhigh`, read-only
Parent goal: `SR-REBUILD-003`; human verification: `false`.

## 1. Task ID

`SR-RB-HARNESS-T01`. Select it only from a contract whose
`parent_goal_id` is `SR-REBUILD-003`. This is a new current task, not a
re-certification of historical `SR-HARNESS-T01` proof or its Luna attestations.

## 2. Goal

Repair the local NotDone-compatible Harness so it safely selects a parent goal,
accepts canonical task-schema v1 plus the exact reconciliation extension,
validates current Terra/xhigh routing, applies rebuild `S0` context and per-task
`T0`/`T1` byte identity, implements and fixture-tests ROOT's later
`S1-product`/`C1-control` interfaces, and exposes a Sol read-only inspection
path. No commit, branch, or source head may
establish source identity.

## 3. Non-goals

- Do not edit product/modules/app/Tuist/configuration, frozen contracts, goals,
  requests, task JSON, `.codex/**`, this plan, or historical evidence.
- Do not create a native `notdone` dependency, custom server, external service
  call, or a product/simulator/visual completion claim.
- Do not rewrite, reinterpret, or accept historical proof as current proof.
  It may only be read and hash-indexed as historical evidence.

## 4. Baseline commit

There is no assumed baseline commit or `HEAD`. ROOT's common
`S0-rebuild.json` is plan-gate context only; it does not reject a disjoint
sibling source change. For this task, ROOT records `T0` before work and `T1`
before self-verification. `T0-owned.json` and `T1-owned.json` hash only
`Harness/**` and `scripts/harness/**`,
excluding `.notdone/proofs/**` and every non-owned path, so sibling work is
permitted. They sort safe regular paths and hash path, mode, byte length, and
content; they reject duplicate, symlink, special, or unstable entries.

After all product implementation, downstream of this Harness task, ROOT freezes
`S1-product.json` over integrated
product source/resources/configuration/tests/Harness/scripts, explicitly
excluding `.notdone/**` and `Documentation/Verification/**`. ROOT separately
freezes `C1-control.json` over request, frozen contracts, approved plans, and
task JSON normalized by removing mutable `status` plus
`reconciled_by`, `reconciled_at`, `verified_at`, and
`verification_result`. Proof records, task READY-to-PASS updates, and later
`Documentation/Verification/RebuildFinalVerification.md` therefore cannot
invalidate S1-product. C1 semantic verification instead requires unchanged
normalized controls, valid current hashes/proof, expected `READY -> PASS`, and
for the final report matching S1/C1 references plus an allowed final state. No
Git revision is source identity.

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

- `.notdone/requests/SR-REBUILD-003.md`, `.notdone/goals/SR-REBUILD-003.json`,
  and `.notdone/contracts/SR-REBUILD-003.completion.json`.
- `.notdone/tasks/SR-RB-{CONTRACT,PLAN-GATE,HARNESS,TEST-AUTOMATION,FINAL-VERIFY}-T01.json`.
- `Documentation/ExecutionPlans/SR-REBUILD-003.md` and this plan.
- `Documentation/Contracts/{ProductBaseline.v0.5,Ownership.v0.4,
  RepositoryContracts.v0.1}.md`.
- `.codex/config.toml`; harness/test/integration-verifier/plan-author agent
  TOML; `SR-RB-MODEL-T01` task plus its `commands.md` and `verification.json`.

A conflict is `CONTRACT_CHANGE_REQUIRED`, never worker reinterpretation.

## 6. Current implementation state

The shell launcher embeds a Python standard-library Harness, but it currently
requires an exact ten-key task set, validates every task before goal selection,
defaults to `SR-MVP-002`, and hard-codes the old task/worker/Luna/high
attestation. It has no routing snapshot, source-manifest CLI, `inspect-proof`,
or `verify-master` read-only interface. Existing fixture coverage retains
atomic-write, lock, traversal, redaction, dirty-worktree, and schema tests, but
does not cover reconciliation pairs, foreign-goal isolation, T0/T1 ownership,
S1-product/C1-control semantics, current routing, historical classification, or
a byte-no-write Sol review.

## 7. Changed files

Exact implementation allowlist from the task contract:

```text
Harness/**
scripts/harness/**
.notdone/proofs/SR-RB-HARNESS-T01/**
```

Expected edits are `Harness/shaperoom-harness`, `scripts/harness/lib.sh`,
`Harness/tests/**`, and `Harness/contracts/active-routing.v1.json`. All proof
output is confined to the selected proof directory.

## 8. New files

Add `Harness/contracts/active-routing.v1.json` and, only where needed beneath
the allowed trees, new focused temporary-fixture data and test helpers. Runtime
creates the versioned proof artifacts named in section 22 only under the
selected proof path. Do not add a config/task/contract or non-Harness helper.

## 9. Files that must not change

Everything outside section 7: `App/**`, `Modules/**`, `Tests/**`,
`Project.swift`, `Workspace.swift`, `Tuist/**`, `Config/**`,
`Documentation/**`, `.codex/**`, all task/goal/request/contract files,
historical plans/proofs, and generated Xcode output. `SR-RB-MODEL-T01` evidence
is input-only. Recording proof must never change an S1 entry.

## 10. Data model

The canonical v1 keys remain exactly:

```text
schema_version, task_id, parent_goal_id, status, dependencies, command,
verification_commands, allowed_paths, required_verifier, proof_path
```

Only four optional reconciliation keys are accepted:
`reconciled_by`, `reconciled_at`, `verified_at`, `verification_result`.
`reconciled_by` is trimmed UTF-8 text of 1...128 scalars and `reconciled_at`
is strict RFC3339 UTC ending in `Z`; they occur as one pair. `verified_at` has
the same timestamp rule and `verification_result` is exactly `PASS`, `FAIL`,
`INCOMPLETE`, or `BLOCKED`; they occur as the other pair. Booleans are not
integers; unknown keys, partial pairs, invalid timestamps, and all existing
canonical type/path violations remain schema errors.

`active-routing.v1.json` v1 stores goal ID, the `HARNESS_WORKER` and
`TEST_AUTOMATION_WORKER` Terra/xhigh mappings, Sol/xhigh/read-only reviewer,
selected config paths and hashes, and `SR-RB-MODEL-T01` evidence identity/hash.
There is no fallback. This task's current attestation binds that snapshot and
its T1. The later master attestation additionally binds S1-product and
C1-control; old attestations are inventory entries only.

## 11. APIs and protocol

Add these stable commands, with explicit safe relative arguments:

```text
Harness/shaperoom-harness source-manifest --scope rebuild-context \
  --goal <goal> --snapshot S0 --output <root-control-path>
Harness/shaperoom-harness source-manifest --scope task --goal <goal> --task <task> \
  --snapshot T0|T1 --output <T0-owned.json|T1-owned.json>
Harness/shaperoom-harness source-manifest --scope product --goal <goal> \
  --snapshot S1-product --output <root-control-path>
Harness/shaperoom-harness source-manifest --scope control --goal <goal> \
  --snapshot C1-control --output <root-control-path>
Harness/shaperoom-harness verify-task-manifest --task-manifest <T1-owned.json> --read-only
Harness/shaperoom-harness verify-product-manifest \
  --product-manifest <S1-product.json> --read-only
Harness/shaperoom-harness verify-control-manifest --control-manifest <C1-control.json> \
  --task <task> --expected-transition READY:PASS --proof-dir <path> --read-only
Harness/shaperoom-harness inspect-proof --goal <goal> --task <task> \
  --task-manifest <T1-owned.json> --read-only
Harness/shaperoom-harness verify-master --goal <goal> --task <task> \
  --product-manifest <S1-product.json> --control-manifest <C1-control.json> --read-only
```

ROOT alone writes rebuild-context/product/control manifests. A task worker writes
only its own T0/T1 manifest under its proof path. `source-manifest` emits
deterministic schema-v1 JSON; `verify-task-manifest` and
`verify-product-manifest` re-hash without writing. `verify-control-manifest` performs normalized-control plus expected
transition semantics without treating mutable status/reconciliation fields as
C1 bytes. `inspect-proof` checks selected task, routing, T1, verification,
redaction, task artifacts, proof records, and source/proof separation without
requiring downstream S1/C1. `verify-master` adds S1-product, C1-control, and
downstream coverage/provenance validation;
neither runs tests nor collects proof.

Goal loading is two phase: minimally parse JSON-object structure only to select
files whose string `parent_goal_id` equals the requested goal, inventory
foreign/unscoped files without full validation, then fully validate selected
files and dependencies. Thus a malformed or extra-key historical foreign task
cannot block `SR-REBUILD-003`; a file claiming the selected parent fails closed.
Current proof commands require `--goal` and never use an old default.

## 12. State flow

```text
ROOT S0 context -> parent selection -> selected-goal schema/routing validation
-> ROOT T0 -> Terra implementation/tests -> ROOT T1
-> task integrity -> Sol inspect-proof (read-only)
-> ROOT stores Sol stdout verbatim -> Harness PASS | FAIL | INCOMPLETE | BLOCKED
-> downstream product/Test Automation -> ROOT S1-product + C1-control
-> final Sol verify-master (read-only)
```

Current Harness proof cannot be satisfied by an indexed historical attestation.
Routing, schema, T1, policy, fixture-contract, or owned-source mutation failure
stops Harness PASS; a disjoint sibling change outside T1 does not. A later live
S1-product/C1 mismatch fails master verification, not this prerequisite task.

## 13. Dependency

Wait directly for `SR-RB-PLAN-GATE-T01`, which gates model and contract
approval, and consume its current evidence without editing it. This task supplies
the manifest and
inspection protocol to `SR-RB-TEST-AUTOMATION-T01`; the final verifier may call
the read-only commands only after downstream S1-product proof exists. No external
service is a dependency.

## 14. Async / concurrency considerations

Preserve single-writer proof locks, worktree ownership, atomic replace, bounded
subprocess output, and no shared temporary proof path. The walker compares
before/after inventory and treats instability as exit 3. T0/T1 never hash a
sibling-owned path. Read-only commands create no repository temporary file, no lock, and no proof; Sol executes no
write-capable subcommand. Concurrent proof collection re-checks after locking.

## 15. Error handling

All new commands use: `0` PASS; `1` routing/hash/proof/policy/assertion failure;
`2` invocation/schema/metadata/unsafe-path failure; `3` unavailable tooling,
live lock, unstable source, or unsafe/atomic write failure. JSON errors are
bounded and redacted. Retry once only for a documented transient lock/filesystem
event in a fresh fixture, recording both attempts. Never retry schema, route,
hash, proof, or behavioral failures.

## 16. Privacy considerations

Manifests contain only safe relative paths, modes, lengths, and hashes—not file
contents, environment values, absolute user paths, credentials, coordinates,
HealthKit/CloudKit/account identifiers, or product payloads. Preserve and
extend redaction tests. Historical inventory has only relative proof path, hash,
goal classification, and attestation-schema class. Inspection never prints raw
artifact content.

## 17. Entitlement considerations

The Harness has no StoreKit, account, iCloud, CloudKit, HealthKit, location, or
network entitlement. It validates declarations locally and must not prompt or
claim a service capability. A simulator/account state cannot change task status.

## 18. Migration considerations

Task schema remains v1; the four keys are a closed additive extension, not an
open metadata bag. Any further metadata requires a new contract/version. Routing
snapshot/S0-rebuild/T0/T1/S1-product/C1-control/proof-record formats are
versioned current artifacts. C1 normalizes mutable task status/reconciliation
only for hashing and separately verifies READY-to-PASS. Do not retrofit or
rewrite historical proof.

## 19. Edge cases

- Valid canonical tasks with neither, either, and both metadata pairs; every
  partial/malformed/unknown key, boolean-as-int, invalid timestamp/result, and
  unsafe path.
- Valid rebuild with malformed/extra-key/old-route foreign task; collision or
  malformed file claiming selected parent.
- Missing/altered routing/evidence/config hash, wrong worker/reasoning, stale
  task/plan/S1, historical attestation presented as current.
- Empty/duplicate/changed/symlink/special/out-of-scope manifest entries,
  proof-only change, altered artifact/proof record, lock, traversal, dirty or
  detached worktree, and Sol review with no write permission.

## 20. Test list

Extend committed temporary fixtures and `Harness/tests/test_shaperoom_harness.sh`:

1. canonical v1, valid reconciliation pairs, and every exit-2 invalid pair;
2. parent-first selection proving foreign corruption cannot poison rebuild but a
   selected candidate corruption fails;
3. common-S0 context, deterministic owned-path T0/T1, no-Git identity,
   symlink/special/instability rejection, sibling-disjoint change acceptance,
   and fixture-based integrated S1-product scope/C1 normalized-control comparison;
4. current Terra/xhigh snapshot/evidence acceptance and each hash/route mismatch
   exit 1; immutable old Luna/Terra inventory never accepted;
5. C1 READY-to-PASS semantics including proof records and final-report
   references/state; read-only `inspect-proof`/`verify-master`
   PASS/FAIL/redaction/bounded-output and byte-no-write checks;
6. retained atomic, lock, ownership, recursion, traversal, dirty-worktree,
   redaction, and proof-integrity regressions.

## 21. Verification commands

Terra, after ROOT freezes this task's T1:

```sh
sh -n Harness/shaperoom-harness scripts/harness/lib.sh
Harness/tests/test_shaperoom_harness.sh
Harness/shaperoom-harness preflight --goal SR-REBUILD-003
Harness/shaperoom-harness reconcile --goal SR-REBUILD-003
Harness/shaperoom-harness source-manifest --scope task --goal SR-REBUILD-003 \
  --task SR-RB-HARNESS-T01 --snapshot T1 --output "$T1_OWNED"
Harness/shaperoom-harness verify-task-manifest --task-manifest "$T1_OWNED" --read-only
Harness/shaperoom-harness verify-task --goal SR-REBUILD-003 --task SR-RB-HARNESS-T01
Harness/shaperoom-harness collect-proof --goal SR-REBUILD-003 --task SR-RB-HARNESS-T01
git diff --check
```

Sol runs only:

```sh
Harness/shaperoom-harness inspect-proof --goal SR-REBUILD-003 \
  --task SR-RB-HARNESS-T01 --task-manifest "$T1_OWNED" --read-only
git diff --check
```

ROOT writes Sol's stdout verbatim; Sol writes nothing.

## 22. Expected proof

The selected proof path contains `T0-owned.json`,
`T1-owned.json`, references to `S0-rebuild.json`, `source-scope.json`,
fixture results for product/control manifest semantics, `routing-snapshot.json`,
`task-schema-audit.json`, `historical-attestation-inventory.json`,
`implementation-attestation.json`, `self-verification.json`,
`command-ledger.json`, `redaction-result.json`, `artifact-manifest.json`,
`proof-record-manifest.json`, `source-proof-integrity.json`, `proof.json`, and
ROOT's unmodified `sol-readonly-review.json`. Each current Harness record binds
plan, task, routing, T0/T1, and artifact hashes. The later master proof binds
S1-product/C1-control and confirms these proof records remain outside S1-product.

## 23. Rollback strategy

Reverse only the allowlisted Harness/scripts/proof work in this task worktree
while retaining T0/T1 and a rollback record. Never reset/force-checkout shared
source, delete historical evidence, alter a task contract to fit a result, or
fall back to Luna-specific validation. A required semantic change is a new
contract request.

## 24. Known uncertainty

The live owned-source bytes and proof-directory state are unknown until ROOT
freezes T1; the integrated S1-product remains intentionally downstream. This plan assumes neither a clean worktree nor
a particular Git head. The absent snapshot/read-only interfaces are real
implementation work, not pre-existing proof.

## 25. Contract deviation

None. `PLAN_MODE_COMPATIBILITY_FALLBACK` labels unavailable native Plan mode,
not a model fallback: Terra/xhigh plans/implements, Sol/xhigh reviews
read-only, and fallback is prohibited. The exact four reconciliation fields are
the frozen extension; all others remain errors.

## 26. Implementation order

1. ROOT records common S0 context; `SR-RB-PLAN-GATE-T01` passes; ROOT records T0.
2. Implement parent-first loading and closed reconciliation schema with fixtures.
3. Add current routing snapshot/attestation checks and historical inventory.
4. Add manifest creation/comparison and source/proof separation.
5. Add read-only inspect/master/control aggregation and no-write tests.
6. Test, freeze T1, self-verify/collect, then obtain Sol task read-only review;
   downstream Test Automation later exercises live S1-product/C1-control.

## 27. Completion criteria

The exact section-7 allowlist is the complete implementation diff; T0/T1 cover
only owned paths while fixture tests prove the later S1-product/C1-control APIs;
selected-goal schema and foreign-goal isolation work; current Terra/xhigh
routing/evidence matches; historical attestations are immutable/non-current;
focused plus retained tests pass; and task integrity plus Sol task review pass.
The delivered Harness exposes the documented source-manifest,
source-verify, control-verify, inspection, and master-read-only commands with
stated exits/retry bounds. Its prerequisite proof is redacted and T1-bound but certifies no
product/MVP completion. It is only a prerequisite for
`SR-RB-TEST-AUTOMATION-T01` and final verification. A failed Harness test or a
Sol write is not Harness PASS; missing/mismatched S1/C1 later fails final master
verification without retroactively creating a prerequisite cycle.

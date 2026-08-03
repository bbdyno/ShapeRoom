# SR-HARNESS-T01 ExecPlan

Plan author: `LUNA_PLAN_AUTHOR` (`gpt-5.6-luna`, `max`)  
Plan mode: `PLAN_MODE_COMPATIBILITY_FALLBACK` (read-only external Codex execution; no model fallback)

## 1. Task ID

`SR-HARNESS-T01`

## 2. Goal

Implement a minimal POSIX harness consisting of `Harness/shaperoom-harness` and `scripts/harness/lib.sh`. It provides `preflight`, `reconcile`, `run-next`, `run-goal`, `verify-task`, `verify-all`, `create-worktrees`, `cleanup-worktrees`, and `collect-proof`, using project-owned `schema_version=1` JSON because the native `notdone` CLI is absent.

## 3. Non-goals

No application/module/manifest/frozen-contract changes, network access, database, UI, second canonical schema, or emulation beyond the local JSON adapter.

## 4. Baseline

Commit `c293bb8433b98370f2742c30a5c6da8665dfbec4`; worktree `/Users/bbdyno/Repository/ShareRoom`. Allowed paths: `Harness/**`, `scripts/harness/**`, `.notdone/proofs/SR-HARNESS-T01/**`.

## 5. Frozen contracts read

`.notdone/requests/SR-MVP-002.md`, `.notdone/contracts/SR-MVP-002.completion.json`, `.notdone/proofs/SR-MODEL-T01/preflight.json`, and `Documentation/Contracts/ProductBaseline.v0.1.md`. They remain read-only. Fail closed on missing, malformed, or incompatible contracts.

## 6. Current implementation state

Harness entrypoint, library, tests, fixtures, and task proof are absent at baseline.

## 7. Changed files

None at baseline. Modify only an existing file if one appears under an allowed Harness path and preserve unrelated work.

## 8. New files

- `Harness/shaperoom-harness`
- `scripts/harness/lib.sh`
- `Harness/tests/test_shaperoom_harness.sh`
- `Harness/tests/fixtures/**`
- `.notdone/proofs/SR-HARNESS-T01/**`

## 9. Forbidden files

App/modules/manifests, `.notdone` request/completion/model-preflight files, ProductBaseline/frozen contracts, and any path outside the allow-list.

## 10. Data model

Read existing schema-v1 goal and completion envelopes. Derive observations containing task ID, command, exit status, worktree, Git revision, timestamps, and bounded redacted output. Proof contains schema version, baseline, command, selected scope, checks, result, artifact references, and model attestation. No persistent database; reconciliation derives from contracts, Git, and proof.

## 11. API and protocol

`Harness/shaperoom-harness <command> [options]`. Commands validate environment/contracts, report reconciliation discrepancies, select eligible tasks, verify one/all tasks, manage deterministic owned worktrees, and atomically collect redacted proof. Exit codes: `0` success, `1` task/verification failure, `2` usage/schema/contract failure, `3` environment/lock/worktree failure.

## 12. State flow

`preflight → reconcile → select → prepare worktree → run → verify → collect-proof`. `run-next` performs one cycle; `run-goal` repeats dependency order until no eligible task remains or one fails. Mismatches are reported, never silently repaired.

## 13. Dependencies

POSIX `sh`, `git`, Python 3 standard-library JSON support, and standard utilities. No `jq`, native `notdone`, or network service dependency.

## 14. Async/concurrency

Atomic `mkdir` lock under harness-owned runtime storage, owner metadata, trap-based release, deterministic/collision-checked worktree names, and atomic proof writes. Concurrent mutation is refused.

## 15. Error handling

Reject duplicate IDs, missing dependencies, cycles, traversal/symlink escapes, bad schema, invalid baselines, missing proof, and unmanaged cleanup. Propagate failures and never claim completion without verification evidence.

## 16. Privacy

Use `umask 077`; never record environment values, credentials, tokens, headers, or unbounded output. Redact common secret patterns, bound logs, and reference/hash large artifacts.

## 17. Entitlement

No external entitlement. Filesystem/Git access is caller-provided. Model attestation is metadata validation, not an authorization bypass.

## 18. Migration

Do not migrate native NotDone data. Reject schema versions other than `1` until a reviewed adapter exists.

## 19. Edge cases

Empty goals, no eligible task, duplicates, unknown dependencies/cycles, malformed JSON, traversal, spaces, detached HEAD, dirty/colliding worktrees, interruptions, repeated collection, stale locks, partial worktrees, missing verification, and attestation mismatch.

## 20. Tests

POSIX syntax/dispatch, valid/invalid schema fixtures, reconciliation, exit mapping, redaction, atomic/idempotent output, lock contention, worktree ownership, dirty cleanup refusal, and allow-list enforcement. Prove native `notdone` is unnecessary and forbidden paths remain untouched.

## 21. Verification commands

```sh
sh -n Harness/shaperoom-harness scripts/harness/lib.sh
Harness/tests/test_shaperoom_harness.sh
Harness/shaperoom-harness preflight
Harness/shaperoom-harness reconcile
Harness/shaperoom-harness verify-task --task SR-HARNESS-T01
Harness/shaperoom-harness verify-all
Harness/shaperoom-harness collect-proof
git diff --check
```

## 22. Expected proof

Under `.notdone/proofs/SR-HARNESS-T01/`: plan/hash/approval, model attestation, baseline, request/contract snapshot references, changed files/diff, commands, stdout/stderr/exit codes, handoff, final verifier report, final status, and redaction result.

## 23. Rollback

Remove only newly created Harness files, task proof, temporary state, and clean worktrees explicitly marked harness-owned. Never reset or checkout the repository destructively.

## 24. Known uncertainty

The local schema is intentionally minimal because no external NotDone CLI/schema is installed. Implementation stops with a contract error rather than guessing unknown fields.

## 25. Contract deviation

Only `NOTDONE_CLI_COMPATIBILITY_ADAPTER` and `PLAN_MODE_COMPATIBILITY_FALLBACK`; no model or product contract deviation.

## 26. Implementation order

Confirm baseline/contracts/allow-list; implement helpers; implement dispatcher/commands; add fixtures/tests; verify/collect proof; inspect permissions, redaction, diff, and forbidden paths.

## 27. Completion criteria

All nine commands work under POSIX shell, schema-v1 validates, tests pass, native NotDone is unnecessary, worktree operations are ownership-safe, proof is complete under its task directory, and no forbidden path changes.

## MODEL_ATTESTATION

```yaml
agent_name: LUNA_PLAN_AUTHOR
task_id: SR-HARNESS-T01-P
requested_model: gpt-5.6-luna
resolved_model: gpt-5.6-luna
requested_reasoning: max
resolved_reasoning: max
plan_mode: PLAN_MODE_COMPATIBILITY_FALLBACK
sandbox_mode: read-only
baseline_commit: c293bb8433b98370f2742c30a5c6da8665dfbec4
worktree: /Users/bbdyno/Repository/ShareRoom
allowed_paths: []
```

---

# Revision Addendum 1

Author: `LUNA_PLAN_AUTHOR` (`gpt-5.6-luna`, `max`)  
Supersedes plan hash: `e1cdd012a2fe7f3e347e79cf81cc370baadd8b7ea07304eb35d0067427ddfb46`  
Disposition: replaces conflicting plan text below and resolves the sole permitted plan revision.

## Frozen task adapter

Task contracts are read from `.notdone/tasks/<TASK_ID>.json` with exactly these schema-v1 fields: `schema_version`, `task_id`, `parent_goal_id`, `status`, `dependencies`, `command`, `verification_commands`, `allowed_paths`, `required_verifier`, and `proof_path`. ROOT creates `SR-HARNESS-T01.json`; workers treat `.notdone/tasks/**` as read-only and never extend the schema.

All commands accept `--goal` and/or `--task` where applicable. Default goal is `SR-MVP-002`. `collect-proof` requires `--task` and has no implicit task default.

## Required command assertions

| Command | Expected exit and meaning |
|---|---|
| `preflight` | `0` |
| `reconcile` | `1` while MVP requirements remain pending |
| `run-next` | `1` when no task is `READY` |
| `run-goal` | `1` when any task is incomplete or failed |
| `verify-task --task SR-HARNESS-T01` | `0` after worker self-tests pass |
| `verify-all` | `1` until all MVP tasks are `PASS` |
| `create-worktrees` | `0` |
| `cleanup-worktrees` | `0` only for owned, clean worktrees |
| `collect-proof --task SR-HARNESS-T01` | `0` |

Expected exit `1` values are assertions in the test suite, not Harness task failure.

## Runtime, ownership, and baseline protocol

`.notdone/runtime` and `.notdone/worktrees` are project-local gitignored state. Managed worktrees require `.shaperoom-harness-owner`; cleanup refuses dirty or unowned worktrees. Wave 0 has an explicit main-worktree implementation exception because the repository was newly bootstrapped; later feature workers use independent managed worktrees.

ROOT creates a gate commit based on `c293bb8433b98370f2742c30a5c6da8665dfbec4` containing the revised approved plan, approval, task contract, and proof metadata. That gate commit is the worker baseline. The worker may not modify those gate inputs. Implementation changes remain limited to `Harness/**`, `scripts/harness/**`, and worker-generated `.notdone/proofs/SR-HARNESS-T01/**`; `.notdone/tasks/**` is read-only input.

Independent verifier: `INTEGRATION_VERIFIER`, `gpt-5.6-sol`, `xhigh`, read-only.

### Revised MODEL_ATTESTATION

```yaml
agent_name: LUNA_PLAN_AUTHOR
task_id: SR-HARNESS-T01-P-R1
requested_model: gpt-5.6-luna
resolved_model: gpt-5.6-luna
requested_reasoning: max
resolved_reasoning: max
plan_mode: PLAN_MODE_COMPATIBILITY_FALLBACK
sandbox_mode: read-only
baseline_commit: c293bb8433b98370f2742c30a5c6da8665dfbec4
worktree: /Users/bbdyno/Repository/ShareRoom
allowed_paths: []
```


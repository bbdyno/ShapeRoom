# SR-HARNESS-T01-FIX1 Micro-plan

Author: `LUNA_PLAN_AUTHOR` (`gpt-5.6-luna`, `max`)  
Plan mode: `PLAN_MODE_COMPATIBILITY_FALLBACK` (read-only; no model fallback)

## Goal

Close the P0 managed-worktree enforcement bypass and P1 post-integration baseline rejection while preserving the approved schema, commands, exit codes, and policy.

## Non-goals

No schema/status/allowed-path change, persistent state, application code, broad refactor, or application of Wave-0 global Harness prefixes to feature-task worktrees.

## Affected files

- `scripts/harness/lib.sh`
- `Harness/tests/test_shaperoom_harness.sh`
- Optional fixture JSON under `Harness/tests/fixtures/`
- Refreshed worker proof under `.notdone/proofs/SR-HARNESS-T01/`

## Algorithm

1. Parameterize Git helpers with an explicit repository/worktree path. ROOT preflight passes `ROOT`; task execution and validation pass the managed worktree.
2. At process start, capture current ROOT `HEAD`. Runtime baseline is an explicit `SHAPEROOM_HARNESS_BASELINE_COMMIT` gate override when present, otherwise that captured HEAD.
3. Preserve ROOT preflight global allow-list behavior.
4. Require the exact managed execution worktree clean before a task. Snapshot that worktree, execute there, snapshot it again, and enforce the task’s `allowed_paths` against that worktree delta. Never substitute ROOT status or ROOT global prefixes.
5. Preserve explicit invalid/mismatched baseline refusal. Frozen worker attestation plus launch-time exact HEAD remains the implementation gate proof; production logic no longer hardcodes the old gate SHA.

## Tests

- READY task writes a forbidden file inside its managed worktree: `run-next` exits `3` and reports the path.
- Allowed-path task succeeds; dirty-before-launch task is refused before execution.
- Task-path policy is isolated from `GLOBAL_ALLOWED_PREFIXES` for both `run-next` and `run-goal`.
- A new fixture commit works with the default derived baseline and no environment override.
- Explicit mismatched baseline override is refused.
- Existing shell syntax, schema, redaction, proof, cleanup, and expected `0/1` command matrix remain green.

## Error/privacy

Fail closed before execution for dirty worktree or rejected override. Errors may contain normalized relative paths and commit identifiers but no file contents, secrets, or environment values.

## Contract deviation

None. Existing approved policy is sufficient; this is a bounded implementation correction.

## Baseline and rollback

Fix baseline is the ROOT orchestration commit containing this plan and the verifier R0 report, layered over gate `4c65acfa3f2d6b52e057945943d8f4c266c87541` while the original Harness implementation remains uncommitted. Rollback only the listed code/test/proof changes.

## Completion

Both verifier blockers have regressions, exact-cwd enforcement is fail-closed, post-integration default runtime works, explicit mismatch refuses, original command matrix passes, and Sol independent re-verification returns PASS.

## MODEL_ATTESTATION

```yaml
agent_name: LUNA_PLAN_AUTHOR
task_id: SR-HARNESS-T01-FIX1-P
requested_model: gpt-5.6-luna
resolved_model: gpt-5.6-luna
requested_reasoning: max
resolved_reasoning: max
plan_mode: PLAN_MODE_COMPATIBILITY_FALLBACK
sandbox_mode: read-only
baseline_commit: 4c65acfa3f2d6b52e057945943d8f4c266c87541
worktree: /Users/bbdyno/Repository/ShareRoom
allowed_paths: []
```


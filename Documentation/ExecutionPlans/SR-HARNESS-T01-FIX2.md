# SR-HARNESS-T01-FIX2-P Micro-plan

Baseline: `a12274f5d4d2e5043a04fe81361eeb1de443d728`. Modify only `Harness/tests/test_shaperoom_harness.sh`, optional fixtures, and `.notdone/proofs/SR-HARNESS-T01/**`. Do not modify `scripts/harness/lib.sh`, contracts, tasks, or commit.

1. Replace the root `run-goal` assertion expecting `1/INCOMPLETE` with `0/PASS`, asserting an empty `attempts` list for the current no-READY root state.
2. Add a helper that creates temporary Git fixture repositories, normalizes inherited task statuses inside the clone, commits that controlled state, and records the clone HEAD as its baseline. Exercise both deterministic cases:
   - All fixture tasks `PASS`: `run-goal` exits `0` and reports `result: PASS` with no attempts.
   - All inherited tasks `PASS` plus `FIXTURE-VALID` explicitly `READY`: `run-goal` exits `1`, reports `result: INCOMPLETE`, and includes `FIXTURE-VALID` in `attempts`/`pending_tasks`.
   Reuse `Harness/tests/fixtures/FIXTURE-VALID.json` unless a dedicated run-goal fixture is needed. Clean the READY fixture worktree afterward; cleanup exits `0`.
3. Preserve existing `run-next` no-ready (`1/NO_READY_TASK`) and all other assertions. Confirm the production library has no diff.

## Verification

```sh
sh -n Harness/shaperoom-harness scripts/harness/lib.sh Harness/tests/test_shaperoom_harness.sh # 0
Harness/tests/test_shaperoom_harness.sh # 0
SHAPEROOM_HARNESS_BASELINE_COMMIT=a12274f5d4d2e5043a04fe81361eeb1de443d728 Harness/shaperoom-harness preflight # 0
SHAPEROOM_HARNESS_BASELINE_COMMIT=a12274f5d4d2e5043a04fe81361eeb1de443d728 Harness/shaperoom-harness verify-task --task SR-HARNESS-T01 # 0
git diff --check # 0
```

At the final gate baseline, regenerate verification/proof and attestation so baseline, revision, checks, and references are coherent. `collect-proof --task SR-HARNESS-T01` exits `0`.

Rollback only the test/fixture patch and refreshed proof. Never reset/checkout destructively or alter `scripts/harness/lib.sh`.

## MODEL_ATTESTATION

```yaml
agent_name: LUNA_PLAN_AUTHOR
task_id: SR-HARNESS-T01-FIX2-P
requested_model: gpt-5.6-luna
resolved_model: gpt-5.6-luna
requested_reasoning: max
resolved_reasoning: max
plan_mode: PLAN_MODE_COMPATIBILITY_FALLBACK
sandbox_mode: read-only
baseline_commit: a12274f5d4d2e5043a04fe81361eeb1de443d728
```


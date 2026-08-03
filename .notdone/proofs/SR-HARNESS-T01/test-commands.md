# SR-HARNESS-T01-FIX2 test commands

All commands ran from `/Users/bbdyno/Repository/ShareRoom`; no network access
was used. Baseline/current committed HEAD: `408507844c8be374912e8b1f6a12918c2f7081b4`.

| Command | Expected exit | Observed exit |
|---|---:|---:|
| `sh -n Harness/shaperoom-harness scripts/harness/lib.sh Harness/tests/test_shaperoom_harness.sh` | 0 | 0 |
| `Harness/tests/test_shaperoom_harness.sh` | 0 | 0 |
| `Harness/shaperoom-harness preflight` | 0 | 0 |
| `Harness/shaperoom-harness verify-task --task SR-HARNESS-T01` | 0 | 0 |
| `Harness/shaperoom-harness create-worktrees` | 0 | 0 |
| `Harness/shaperoom-harness cleanup-worktrees` | 0 | 0 |
| `Harness/shaperoom-harness collect-proof --task SR-HARNESS-T01` | 0 | 0 |
| repeated `collect-proof --task SR-HARNESS-T01` | 0 (idempotent) | 0 |
| `git diff --check` | 0 | 0 |

The root invokes only preflight, verify-task, and safe management commands.
All lifecycle status mappings are fixture-only and all are exercised by the
full suite:

| Case | Expected/observed result and exit |
|---|---:|
| all-PASS committed fixture run-next | `NO_READY_TASK`, 1 |
| all-PASS committed fixture run-goal | `PASS`, empty attempts, 0 |
| READY `FIXTURE-VALID` committed fixture reconcile | `INCOMPLETE`, 1 |
| READY `FIXTURE-VALID` committed fixture run-goal | `INCOMPLETE`, attempt and pending task, 1 |
| READY `FIXTURE-VALID` committed fixture verify-all | `INCOMPLETE`, 1 |
| READY fixture cleanup-worktrees | `PASS`, 0 |

Isolation simulation: a clone with a distinct committed `TEMP-READY` task ran
the complete suite with exit `0`; adding that READY task did not alter the
root task set or the fixture-only status assertions.

Preserved regression matrix:

| Regression | Expected/observed exit |
|---|---:|
| fixture preflight without baseline override | 0 |
| explicit mismatched baseline override | 3 |
| actual-worktree forbidden write via run-next | 3, path reported |
| actual-worktree forbidden write via run-goal | 3, path reported |
| dirty managed worktree before run-next | 3, command not executed |
| dirty managed worktree before run-goal | 3, command not executed |
| allowed managed-worktree write via run-next | 1, write accepted |
| production old gate SHA scan | 0 |

The suite also preserves schema fail-closed checks, detached HEAD refusal,
lock contention, ownership-safe cleanup, bounded secret redaction, proof
collection, no-native-`notdone` behavior, and byte-identical production
`scripts/harness/lib.sh`.

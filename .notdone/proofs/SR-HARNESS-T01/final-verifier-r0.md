# Independent verifier R0

- Verdict: `FAIL`
- Merge authorization: denied
- Verifier: `INTEGRATION_VERIFIER` (`gpt-5.6-sol`, `xhigh`, read-only-effective)
- Baseline: `4c65acfa3f2d6b52e057945943d8f4c266c87541`
- Approved plan SHA-256: `04b4fa2d54e8d50d9ec5c68f9f73df8e3d1a4e0c8ec39ee83914ba5e4b89fc59`

## Findings

1. P0: task commands execute in a managed worktree, but `git_status_paths()` and `task_change_check()` inspect ROOT. Forbidden worktree changes can evade ownership enforcement.
2. P1: production logic hardcodes the pre-implementation gate SHA. The first integration commit advances HEAD and makes every normal Harness command reject the repository unless all callers supply an override.

## Verified command matrix before fix

Syntax/tests/preflight/verify-task/create/cleanup/collect/diff-check exited `0`. Reconcile/run-next/run-goal/verify-all exited the expected `1`. Dirty/unowned cleanup, malformed/extra/traversal schema, proof references, scope, and redaction checks otherwise passed.


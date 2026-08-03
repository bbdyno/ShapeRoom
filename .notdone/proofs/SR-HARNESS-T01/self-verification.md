# Self-verification

Status: `PASS`

- Fix attestation: `SR-HARNESS-T01-FIX2-I`; requested/resolved model
  `gpt-5.6-luna`, reasoning `max`, route `codex-exec`, sandbox
  `workspace-write`.
- Approved FIX2 plan SHA-256:
  `384dfa18b8a4b53c79f330b1b8858f82fd6e6afaea2b80e5f79e9a9923c5ee9e`.
- Baseline and current committed HEAD are both
  `408507844c8be374912e8b1f6a12918c2f7081b4`.
- All lifecycle status mappings are fixture-only; the root never invokes
  `reconcile`, `run-next`, `run-goal`, or `verify-all`.
- The committed all-`PASS` fixture gives `run-next` `1/NO_READY_TASK` and
  `run-goal` `0/PASS` with `attempts: []`.
- The committed fixture with `FIXTURE-VALID=READY` gives `reconcile`
  `1/INCOMPLETE`, `run-goal` `1/INCOMPLETE` with `FIXTURE-VALID` in both
  `attempts` and `pending_tasks`, `verify-all` `1/INCOMPLETE`, followed by
  cleanup exit `0`.
- A clone containing a distinct committed `TEMP-READY` task ran the complete
  suite with exit `0`, proving the suite does not depend on root status.
- POSIX syntax and the full regression suite passed with exit `0`.
- Root-safe command exits were exactly `0,0,0,0,0,0` for preflight,
  verify-task, create-worktrees, cleanup-worktrees, fresh collect-proof, and
  repeated collect-proof; syntax, regression, clone simulation, and
  `git diff --check` were also `0`.
- Preserved FIX1 regressions remain green: forbidden actual-worktree writes
  and dirty pre-execution return `3`, allowed writes remain incomplete `1`,
  default baseline returns `0`, explicit mismatch returns `3`, and the old
  production gate SHA scan returns `0`.
- `scripts/harness/lib.sh` is byte-identical to the gate baseline.
- Schema, redaction, lock, cleanup, detached-HEAD, malformed/extra/traversal,
  proof, and no-native-`notdone` tests remain green.
- ROOT-created/frozen plan inputs were preserved. No commit was created and no
  human verification was used.

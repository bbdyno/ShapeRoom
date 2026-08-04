# Test commands

```sh
scripts/verification/scan_contracts.sh
scripts/verification/run_tuist.sh generate --no-open
scripts/verification/verify_local_mvp.sh --artifacts .notdone/proofs/SR-RECOVERY-T01/artifacts
Harness/tests/test_g0_bootstrap.sh
git diff --check
```

`verify_local_mvp.sh` resolves a bootable simulator, builds once, runs 99 core
unit/integration tests, then runs the deterministic Create/Run/Result and Rooms
UI tests in separate serialized result bundles. This avoids conflating UI-runner
finalization with product behavior while retaining a combined G0 bootstrap pass.

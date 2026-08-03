# SR-TEST-AUTOMATION-T01 Stage 1 verification

- `sh -n` for all four verification scripts — exit 0.
- `sh scripts/verification/scan_contracts.sh` — exit 0.
- Python JSON validation for integration and Demo fixtures — exit 0.
- `git diff --check` — exit 0.

XCTest/XCUITest is intentionally not run in Stage 1: the ROOT-only manifest
request has not yet added the two test targets. This is `READY_FOR_ROOT_MANIFEST`,
not PASS and not a human-verification request.

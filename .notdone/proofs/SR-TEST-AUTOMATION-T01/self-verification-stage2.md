# SR-TEST-AUTOMATION-T01 Stage 2 self-verification

- ROOT applied the bounded manifest request; this worker did not edit Project.swift.
- The UI driver handles a fresh onboarding sequence when present and the already-
  completed-onboarding state otherwise, asserts static `tab.create`, then drives
  the actual deterministic Create→candidate→detail→Demo Run→Result path.
- `run_demo_smoke.sh` uninstalls `io.shaperoom.app` before each UI test and uses
  only a fresh xcresult attachment for PNG proof. It refuses a non-passing
  result summary, missing expected test attachment, non-PNG data, or hash mismatch.
- No human/account/network/location/CloudKit/StoreKit validation occurred.

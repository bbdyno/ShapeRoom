# SR-TEST-AUTOMATION-T01 Stage 2 verification

1. Integration fixture XCTest through `verify_local_mvp.sh` — exit 0.
2. Clean-install `ShapeRoomUITests` — exit 0, one passed test and zero failures.
3. Fresh UI `xcresult` summary required `result == Passed`, `failedTests == 0`, and at least one passed test — exit 0.
4. `xcresulttool export attachments` selected test identifier `ShapeRoomUITests/testDemoCreatesCandidateRunsAndShowsPrivacySafeResult()` and its `demo-result*` attachment — exit 0.
5. PNG signature, attachment provenance, expected result/privacy identifiers, and SHA-256 metadata validation — exit 0.
6. `git diff --check` — exit 0.

The final PNG is an XCTest `demo-result` attachment, not a post-test simulator screenshot.

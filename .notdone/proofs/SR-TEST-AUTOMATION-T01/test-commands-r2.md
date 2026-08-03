# SR-TEST-AUTOMATION-T01 R2 static verification

- `sh -n` for contract scan, artifact reconciler, and scheme-wide verifier — exit 0.
- `scripts/verification/scan_contracts.sh` expanded four-tab/privacy/social/
  quota/trial/Guest Pass/free Follow/paywall/server matrix — exit 0.
- `git diff --check` — exit 0.

R2 intentionally does not run XCTest yet. `ShapeRoomIntegrationTests` now
imports public seams from Domain, RouteCore, PrivacyKit, ShareKit, RoomData, and
CloudData, so ROOT must apply the exact amended target dependency hunk before a
meaningful build/test. This is `READY_FOR_ROOT_MANIFEST_R2`, not PASS.

The fixture loop invokes each required deterministic seam, including
`MockRoomRepository.saveChallenge` for Guest Route Pass,
`MockRoomRepository.submit` for offline/idempotent completion, and
`MockRoomRepository.join` for the 12-member cap.

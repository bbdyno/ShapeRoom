# SR-RECOVERY-T02 - account, map, social, pricing, and visual product recovery

Status: `IMPLEMENTED_AND_VERIFIED`
Parent: `SR-MVP-002`
Effective baseline: `ProductBaseline.v0.4`, `Ownership.v0.3`,
`NavigationAndScreens.v0.2`, `Monetization.v0.2`

## Objective

Replace the demo-shell and stock SwiftUI presentation with a usable account-
gated ShapeRoom vertical slice: map-first route creation, local/free intelligence,
read-only/import-first completion, invitation-only collective logs, explicit
Demo data, and enforceable Free/Pro operations.

## Implemented slices

1. Removed `FeatureOnboarding` and the pre-main walkthrough.
2. Added Sign in with Apple entitlement, local member repository, production
   account gate, opaque social identity, per-account room repositories, and
   logout/deletion cache cleanup.
3. Made Apple MapKit the Create hero with Current/Search/Center/Pin anchors,
   road-route overlays, camera fitting, errors, and explicit offline fixtures.
4. Integrated deterministic/CoreML/Vision, optional Foundation Models and
   optional ML Kit intent adapters without an external LLM requirement.
5. Rebuilt Run around custom completion-method cards, Guide Only map, import
   boundaries, normalized confirmation, and room submission.
6. Rebuilt Rooms as an invitation-only normalized group canvas with missions,
   seeded Demo logs, reactions, reminder actions, and exact-member safety cards.
7. Rebuilt Profile, Result, dock, and Pro as ShapeRoom-owned UI. Added StoreKit
   purchase restore and the full Free/Pro policy.
8. Replaced onboarding-era UI automation with account/permission, map-to-result,
   Rooms, and Free/Pro product tests.

## Verification command set

```sh
scripts/verification/run_tuist.sh generate --no-open
scripts/verification/scan_contracts.sh
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination 'platform=iOS Simulator,id=<resolved>' build-for-testing
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination 'platform=iOS Simulator,id=<resolved>' test-without-building
git diff --check
```

Final local evidence on 2026-08-04:

- `verify_local_mvp.sh`: PASS, including 111/111 module and integration tests
  plus 4/4 focused UI scenarios.
- `Harness/tests/test_g0_bootstrap.sh`: PASS on a separately selected iPhone 17
  Pro simulator, including generation, build-for-testing, the full test action,
  and `git diff --check`.
- Visual attachments inspected: account gate, live Apple map Create hero,
  normalized Demo result, Rooms social canvas, and both Pro hero and plan list.
- Contract scan: PASS. Demo smoke: PASS. No skipped or failed tests.

Live CloudKit accounts/CKShare invitation acceptance, APNs delivery, real Apple
authorization, StoreKit sandbox transactions, live MapKit network responses,
and physical-device HealthKit/location behavior remain human/device evidence.

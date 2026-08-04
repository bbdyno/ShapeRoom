# SR-RECOVERY-T01 - import-first integrated MVP recovery

Status: `SUPERSEDED_BY_SR-RECOVERY-T02`
Parent: `SR-MVP-002`
Effective baseline: `ProductBaseline.v0.3`, `Ownership.v0.2`,
`Monetization.v0.2`

## Request hashes

- Original: `a73e4a8958073276c719a5667c14dac637055a88a35fd186ecf4728b2a029fd5`
- Import-first override: `5b322e4a4beb143ed99b0494ae3e5036a666175b59a6c05d18f36d98a4002fcb`

## Outcome

Recover the repository from a demo-shell implementation into a connected iOS
18 SwiftUI MVP. A member can create a road-aware shape route from current,
searched, map-center, or dropped-pin location; persist it through a repository;
use Guide Only or import a completed route; match locally; approve a sanitized
result; and contribute it to a private room with reactions and recap. Free/Pro
limits are enforced after persistence. Offline seeded data remains usable.

## Implementation slices and ownership

1. Route/AI: `RouteCore`, `ShapeIntelligence`, `CompletionMatchingKit`, and the
   FeatureCreate production adapter.
2. Import/run: `WorkoutImportKit`, `RouteGuidanceKit`,
   `WorkoutFileImportKit`, `PublishedResultKit`, and FeatureRun.
3. Data/social: repository-backed `RoomData`, CloudKit/CKShare `CloudData`,
   FeatureRooms, notification scheduling, and normalized publishing.
4. Monetization: StoreKit-backed PurchaseKit, durable monthly/lifetime quota
   ledger, Paywall, and capability gates.
5. Product UI: DesignSystem consumption, account gate, profile/result, shared
   app composition, Korean/English resources, accessibility and Demo fixtures.
6. Proof: generated project, compiler/build, module/integration/UI tests,
   privacy scans, simulator screenshots, and NotDone reconciliation.

## Frozen boundaries

- Apple MapKit is the global default map provider.
- No HealthKit write, workout session, activity-ring, calorie, heart-rate, or
  full activity-tracking implementation.
- HealthKit permission is read-only and follows a created route plus explicit
  import choice.
- Guide Only location permission follows an explanatory primer.
- Raw workout data is local; only policy-produced normalized results reach
  CloudData.
- No custom server or mandatory external LLM.
- User changes in `Config/Debug.xcconfig` and `Config/Release.xcconfig` are
  preserved.

## Verification

```sh
scripts/verification/run_tuist.sh generate --no-open
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination 'platform=iOS Simulator,id=<resolved>' build-for-testing
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination 'platform=iOS Simulator,id=<resolved>' test-without-building
scripts/verification/scan_contracts.sh
scripts/verification/verify_local_mvp.sh
git diff --check
```

External CloudKit accounts, remote APNs delivery, physical HealthKit routes,
and live MapKit network responses stay in the human-evidence queue. They do not
permit a false runtime claim and do not block verification of the local adapter,
fallback, privacy, and state-machine behavior.

## Historical verification result

This result covered the import-first slice before the account, navigation, and
custom visual recovery. It must not be read as evidence for the current app.

- Completed: `2026-08-04T01:10:33Z`
- Contract scan: PASS
- Core unit/integration tests: 99 passed, 0 failed, 0 skipped
- Offline Create to Run to sanitized Result UI: 1 passed
- Seeded Rooms mission, canvas, log, and action UI: 1 passed
- Combined G0 bootstrap suite: PASS
- Independent contract audit: CLEAN, no remaining P0/P1

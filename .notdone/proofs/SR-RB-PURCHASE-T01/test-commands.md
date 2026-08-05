# Focused verification

Source type check:

```sh
xcrun --sdk iphonesimulator swiftc -target arm64-apple-ios18.0-simulator -typecheck Modules/PurchaseKit/Sources/*.swift
```

Result: `0` (one expected deprecation warning for the temporary `PurchaseState` compatibility adapter).

Test syntax check:

```sh
swiftc -parse Modules/PurchaseKit/Tests/PurchaseKitTests.swift
```

Result: `0`.

Executable deterministic quota smoke:

```sh
task_smoke_dir=$(mktemp -d)
swiftc -D PURCHASEKIT_RUNTIME_SMOKE -parse-as-library Modules/PurchaseKit/Sources/PurchaseKit.swift Modules/PurchaseKit/Sources/EntitlementRepository.swift Modules/PurchaseKit/Sources/UsageQuotaRepository.swift Modules/PurchaseKit/Tests/PurchaseQuotaRuntimeSmoke.swift -o "$task_smoke_dir/purchase-quota-smoke"
"$task_smoke_dir/purchase-quota-smoke"
```

Result: `0`, `PASS purchase-quota-runtime-smoke 4-5-8-pro-unlimited-rollback`.

The executable asserts four accepted Free events, rejection of the fifth, eight reconciled events clamped to zero with a conflict, Pro remaining 52, 128 Guest Pass host events without an invented cap, duplicate Guest Pass idempotence, and trusted-cycle rollback resistance. This is runtime behavioral evidence, not parse-only evidence.

Static policy check: PASS; exact command and result are in `purchase-policy-static-check.txt`.

Not run by this worker: Tuist generation, the shared bootstrap test command, simulator tests, and a global `git diff --check`. ROOT serializes those commands after all workers' owned T1 snapshots are frozen. The standalone Swift compiler cannot import XCTest with the same test-host configuration as the generated Xcode project, so this proof does not claim execution of `PurchaseKitTests`.

Read-only Harness manifest check:

```sh
Harness/shaperoom-harness verify-task-manifest --goal SR-REBUILD-003 --task-manifest .notdone/proofs/SR-RB-PURCHASE-T01/T1-owned.json --read-only
```

Result: `PASS`. The immediately preceding snapshot is preserved as `T1-owned.pre-g0-observer-race.json`; the current Harness-verified aggregate is `d3e502d3be92bd0e3b17e499711ae44c478b71164be3e5174f79c192657969a1` read-only.

Focused observer XCTest (run once before this proof rebind; not rerun):

```sh
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination 'platform=iOS Simulator,id=000BF6A4-9373-468D-B9AC-0F8A312B08C5' -only-testing:PurchaseKitTests/PurchaseKitTests/testObserverUsesSingleOwnerAndProcessesDuplicateAndOutOfOrderUpdatesOnce test
```

Result: `PASS` — one test, zero failures, 0.014 seconds. The concise result is recorded in `focused-observer-xctest.log`.

Generic read-only proof inspection:

```sh
Harness/shaperoom-harness inspect-proof --goal SR-REBUILD-003 --task SR-RB-PURCHASE-T01 --task-manifest .notdone/proofs/SR-RB-PURCHASE-T01/T1-owned.json --read-only
```

Result: `PASS`; the proof outcome, execution evidence, Terra/xhigh attestation, source-integrity hashes, approved plan, and remediated T1 binding were accepted without a write.

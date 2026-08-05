# Focused self-verification

T1 manifest: `eb591351f0cdf1417609b43c721ec6b6344722552fc4d87b18c20c1e35daf3a8`

- Compiled the nine owned source modules with `swiftc -parse-as-library -emit-module -emit-library`, wiring only their declared local dependencies. Result: PASS; MapKit deprecation warnings only.
- Type-checked every owned XCTest source using the same compiled modules and a temporary XCTest-compatible interface, because standalone `swiftc` cannot resolve XCTest outside a generated project. Result: PASS. This is source typechecking, not XCTest execution.
- Compiled and ran a standalone smoke executable. It exercised deterministic shape generation, synthetic candidate validation, atomic RouteProject persistence/reload/idempotency, v2 normalized ShareKit encode/decode, normalized-share exclusion, and privacy masking. Result: `route-core-smoke: PASS`.
- Ran `git diff --check` for all owned module paths. Result: PASS.
- Ran the required no-HealthKit-write symbol scan. Result: no matches.
- Ran the required normalized-share forbidden-field scan against `normalized-share.json`. Result: no matches.

Not run by this worker: Tuist generation, Xcode XCTest bundles, scheme-wide test action, simulator, live MapKit, real Core Location authorization, Foundation Models output quality, and HealthKit data/authorization. ROOT serializes generated-project work.

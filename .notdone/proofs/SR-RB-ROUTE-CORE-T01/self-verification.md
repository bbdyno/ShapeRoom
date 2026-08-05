# SR-RB-ROUTE-CORE-T01 self-verification

Verified against T1 `eb591351f0cdf1417609b43c721ec6b6344722552fc4d87b18c20c1e35daf3a8` (aggregate `6cfc8a07a3b994fd87e009cbc5f8d91c8aed307d2b9819f08d6d88a88243dd31`). No owned source or test file was edited after ROOT froze T1.

Implemented only owned Route/ML modules and tests:

- Domain validates canonical geometry, RouteProject/opaque persistence identities, raw-trace separation, v1 legacy capsule import, and integrity-checked v2 normalized cores.
- RouteCore adds the public search/canvas stack, injected Core Location and MapKit leg seams, explicit cancellation/unavailable outcomes, and atomic profile-scoped `LocalRouteProjectRepository` with reload/idempotency/corruption isolation.
- PrivacyKit and ShareKit use checked decoders and fail-closed masking/envelope integrity. Normalized-only JSON is demonstrably coordinate-free; same-course sharing requires a separately masked planned course.
- Import/file/guidance/matching values keep raw local paths separate from share codecs; the HealthKit write/session API scan has no matches.

Focused source compilation, test-source typechecking, smoke execution, diff check, and required static scans passed as recorded in `exit-codes.json`. Direct XCTest execution, Tuist generation, simulator/device authorization, live MapKit, Foundation Models quality, and HealthKit data access were not performed and are not claimed. ROOT must run generated-project verification serially; independent Sol review remains required.

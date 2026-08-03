# Self verification

PASS for allowed-source implementation: deterministic templates, sketch normalization, transform/anchors, synthetic routing/scoring/validation, exact capability boundaries, unavailable MapKit/Foundation adapter, planned-course mask, v1 envelope, and focused XCTest target builds compiled.

Initial full workspace test exposed a Route/ML runtime trap in direct `UInt8` conversion of shifted FNV hash values. The retry replaces every hash-byte conversion with `UInt8(truncatingIfNeeded:)`, extends the all-template determinism test through `.initial`, and retains the Demo determinism test. The two ShapeIntelligence tests and RouteCore Demo test passed, followed by `Harness/tests/test_g0_bootstrap.sh` PASS. No network, account, location, Apple framework operation, or human verification was used.

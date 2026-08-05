# Handoff to ROOT and Integration Verifier

Owned source/test implementation is frozen at the current T1. Review the seven paths in `T1-owned.json` plus this proof directory only. The preceding snapshot is preserved as `T1-owned.pre-g0-observer-race.json`.

Passing worker-local evidence: iOS source type-check, both test-file parses, focused observer XCTest, executable deterministic quota smoke, purchase-policy static scan, scoped diff check, read-only T1 manifest verification, and generic read-only `inspect-proof`.

The runtime smoke specifically proves the reviewed regression: eight reconciled Free Standard events return zero remaining, never a negative allowance. It also proves 4/5 boundaries, Pro accounting, unbounded/idempotent Guest Pass hosting, and trusted-cycle rollback resistance.

ROOT still owns serialized Tuist generation and the full bootstrap/XCTest suite. External-evidence limits remain in `external-evidence.md`; no live StoreKit or CloudKit claim is made.

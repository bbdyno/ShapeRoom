# Deterministic integration scenarios v1

`scenarios.v1.json` is fixture-only input for `ShapeRoomIntegrationTests`.
It covers Free quota/refinements, Precision trial/entitlement, Guest Route Pass,
free received Follow, normalized privacy, invalid route values, corrupt capsule,
offline/iCloud-unavailable room behavior, and duplicate completion idempotency.
Fixtures use normalized coordinates and opaque UUIDs only; no account, route
trace, raw GPS, capsule bytes, credentials, or network endpoint appears here.

# Deterministic MVP integration scenarios v1

`scenarios.v1.json` is a versioned, offline-only input document for
`ShapeRoomIntegrationTests`. The tests assert state transitions through public
module seams; fixture values declare the product boundary being exercised and
are not application persistence.

Covered behavior is the Free one-candidate/Precision-preview boundary, Pro
three-candidate generation from a map anchor, normalized-only share and capsule
round trip, invitation-only room join → mission → completion → emoji reaction
→ revealed recap, scheduled-mission data boundary, duplicate completion
idempotency, and Cloud-unavailable isolation. The fixture categories remain the
ExecPlan v1 contract; the corresponding public-seam tests also reject invalid
normalized routes and corrupted capsule imports.

The frozen entitlement values (Free 4 Standard projects and one lifetime
Precision preview; Pro 60 Standard and 30 Precision projects) remain fixture
expectations. Their monthly ledger and Pro price presentation require the
application-owned entitlement/pricing seams; this test target does not invent
those production policies.

`import-first.v1.json` adds the approved import-first boundary: a read-only
Health import is never requested at first launch, denied/revoked access falls
back to Guide Only, route selection and matching occur before completion
review, malformed files and duplicates are rejected, and publishing needs an
explicit sanitized-share approval. It contains no route traces, workout data,
coordinates, account data, or Cloud record values.

# ShapeRoom Domain contract v0.2

Status: `FROZEN`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06
Supersedes: `DomainContract.v0.1.md`

This revision retains the normalized ShapeSpec v1 rules and supersedes the v0.1
claim that every Route Capsule is normalized-only. A capsule may carry an
explicitly approved, privacy-masked **planned course** for same-course Follow.
It never carries a runner's recorded workout GPS.

## Value guarantees

Public Domain values are immutable, `Codable`, `Equatable`, `Hashable`, and
`Sendable`. Initializers validate before construction; invalid input is rejected
with a typed reason and is never silently repaired.

- Normalized coordinates are finite values in `0...1`.
- Geographic coordinates are finite latitude `-90...90` and longitude
  `-180...180`.
- A shape contains `1...16` strokes and `2...2048` points per stroke.
- A local or shared planned route contains `2...2048` geographic points.
- Candidate count is `1...5`; distance, duration, and scores are finite and
  nonnegative, with a positive route distance.
- Public identifiers are opaque application identifiers. Authentication
  subjects, CloudKit record names, HealthKit UUIDs, and source-app identifiers
  are never Domain identity.

`ShapeSpec.schemaVersion` remains `1`. It contains normalized geometry and
structured, redacted shape intent only; it contains no geographic coordinates,
source image, raw natural-language prompt, credentials, or external records.

## Three non-interchangeable route representations

1. `ShapeSpec` and `PublishedShapeResult` contain normalized, coordinate-free
   geometry for generation, Remix, Same Shape Different City, Blind Reveal,
   and recap.
2. `SharedPlannedRoute` contains a course created before a workout, with the
   user's start/end privacy mask applied. It enables explicit same-course
   Follow and is route intent, not completion proof.
3. `RecordedWorkoutTrace` contains imported or Guide Only samples and remains
   local. It may be matched locally but never enters a Route Capsule, room,
   recap, CloudKit record, or AFTERPACE payload.

Conversion between these representations is explicit. In particular, planned
geometry cannot be relabeled as an actual completion and recorded geometry
cannot be copied into a planned-route envelope.

## Route Capsule v2

`RouteCapsule.schemaVersion == 2` is the current export format. Importers accept
legacy normalized-only v1 and current v2.

A v2 capsule contains:

- opaque capsule and shape identifiers;
- canonical `ShapeSpec`;
- mode and coarse distance recommendation;
- optional `SharedPlannedRoute` produced by `PrivacyMasking` after an explicit
  `shareActualPlannedCourse` decision;
- mask-policy version and payload-integrity metadata;
- capability flags that distinguish `remix` from `sameCourseFollow`.

A normalized-only capsule remains valid for Remix and Same Shape Different
City. It must not advertise same-course Follow. A capsule with a valid masked
planned route may be followed without Pro.

`SharedPlannedRoute` must remove or coarsen the configured start/end privacy
zones, contain only the minimum course geometry needed for Follow, and be
revalidated after import. An empty route after masking is rejected. The UI must
show what geography will be shared before export.

Capsules never contain recorded samples, completion geometry derived by copying
coordinates, live location, health metrics, HealthKit values, exact workout
timestamps, source application, home address, original media, authentication
subjects, CloudKit identifiers, or secrets.

## Route projects, candidates, and results

- `RouteProject` is created only after at least one candidate passes validation
  and persistence succeeds. Its immutable quota-consumption key makes retries
  idempotent.
- `RouteCandidate` identifies provider, planned geometry, distance, expected
  duration, shape score, route trade-offs, and validation result. A score is
  not a safety guarantee or public ranking.
- `CompletionEvidence` is one of `matchedWorkoutRoute`, `guideOnlyTrace`,
  `importedFile`, `workoutWithoutRoute`, or `manual`. The proof grade is
  retained in local results and reduced to an approved coarse band for sharing.
- `PublishedShapeResult` is created only by `PublishedResultKit` after explicit
  approval. It contains normalized artwork, coarse completion band, allowed
  member mark, and optional filtered one-line message; it contains no absolute
  coordinates or prohibited health metadata.

## Boundary tests

Tests must reject nonfinite/out-of-range points, excessive strokes/points,
unknown required schema versions, invalid integrity metadata, Follow claims
without planned geometry, unmasked shared endpoints, recorded samples in any
share payload, prohibited identifiers/metrics, and payloads over the documented
record/capsule budget. Legacy v1 import must remain normalized-only.

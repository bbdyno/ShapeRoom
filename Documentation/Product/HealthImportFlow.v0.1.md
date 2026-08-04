# ShapeRoom Health Import Flow v0.1

Status: PROPOSED_FOR_SOL_XHIGH_REVIEW
Source authority: rebuild master SHA-256 9a26a15ad9522dea80def6531e305ffd23d6831db247ddb3a6121b02c62bf824
Routing: Terra / Extra High implementation; Sol / Extra High independent review; no fallback.

## Product boundary

ShapeRoom is import-first. It never creates HKWorkoutSession, writes or deletes
HealthKit workouts/routes, updates rings, or presents itself as a workout
recorder. HealthKit is optional and available to Free and Pro. It is requested
only after a user has a saved route and explicitly chooses Health import; no
HealthKit prompt appears on launch or during route creation.

The requested read scope is limited to Workout and Workout Route. The primer
must say that ShapeRoom reads a run the user chooses, keeps raw route data on
the device, does not share source application or raw route samples, and allows
file, Guide Only, or manual alternatives.

## State machine

trackingMethodPicker -> healthPrimer -> authorizationReadiness ->
explicitReadRequest -> discovery -> candidateSelection -> localImport ->
completionMatching -> completionReview -> sanitizedSharePreview ->
localOnly | explicitlyApprovedPublication

- authorizationReadiness can continue to an explicit request, an unavailable
  explanation, or a fallback; it does not infer read permission from an
  unavailable HealthKit privacy status.
- Discovery returns zero, one, or multiple candidates around the planned route.
  One is preselected but still requires confirmation; multiple always show a
  picker.
- Import stores the selected route/proof locally. A duplicate guard uses a
  profile-scoped local fingerprint and prevents a second import without sending
  that fingerprint to CloudKit.
- Matching produces an explainable coarse proof class. The user reviews it and
  separately approves a sanitized result before any room publication.

## Fallback states

| State | Required user path |
| --- | --- |
| HealthKit unavailable, denied, or revoked | Explain the limitation; offer GPX, TCX/FIT boundary, Guide Only, or manual completion. |
| No matching workout | Offer another time window/picker, GPX, Guide Only, or manual completion. |
| Multiple matches | Show candidate picker; do not choose silently. |
| Selected workout has no route | Label route proof unavailable; offer basic/manual proof, file import, or Guide Only. |
| Duplicate import | Show the existing local result and prevent duplicate submission. |
| Malformed GPX/TCX | Reject locally with no CloudKit write. |
| FIT decoder unavailable | State the decoder boundary and offer another local method. |
| Guide Only | Keep a deletable temporary trace and local cues; never create a workout. |
| Manual completion | Label manual/no-route proof in review and published coarse state. |

GPX is local import. TCX is a local parser boundary; FIT is an explicit decoder
availability boundary. Neither imported file nor its original geographic data
is uploaded.

## Privacy and lifecycle

HealthKit UUIDs, source app, exact timestamps, absolute coordinates, route
samples, pace, calories, heart rate, and original GPX/FIT/TCX contents remain
local. Only PublishedResultKit can derive a user-approved normalized artwork
and coarse proof/completion state for room sharing. The share preview must make
the proof class and privacy filtering visible before confirmation.

Profile deletion clears imported-workout fingerprints, locally retained raw
route/file data, temporary Guide traces, matching details, and unapproved share
drafts for that exact profile scope. iCloud account change clears room publish
queues but does not erase permitted local imports.

## Required proof and external evidence

Tests cover the full state machine and each fallback, no-first-launch request,
read-only API static scan, multiple-picker behavior, duplicate guard,
manual/no-route labeling, sanitization approval, and deletion scope. Simulator
tests and mocks are not HealthKit authorization proof. Real-device read access,
workouts from at least two source apps with/without routes, and GPX/FIT/TCX
exports require external human evidence. App Review confirmation is required
before relying on irreversible Health-derived normalized artwork in CloudKit.

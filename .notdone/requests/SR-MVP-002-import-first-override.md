# SR-MVP-002 import-first override

Captured: 2026-08-04 (Asia/Seoul)
Status: authoritative request amendment; implementation authorized

## Provenance

- Original one-touch request attachment: `/Users/denny.k/.codex/attachments/e33c7bac-d6ff-4140-8ddb-1b7c40e56b0c/pasted-text.txt`
- Original SHA-256: `a73e4a8958073276c719a5667c14dac637055a88a35fd186ecf4728b2a029fd5`
- Import-first agreement attachment: `/Users/denny.k/.codex/attachments/7e25f414-e6cc-4d76-b3fd-65fcf71abc88/pasted-text.txt`
- Import-first SHA-256: `5b322e4a4beb143ed99b0494ae3e5036a666175b59a6c05d18f36d98a4002fcb`

The second attachment supersedes every earlier requirement that would make
ShapeRoom a full workout recorder. ShapeRoom creates and shares routes, offers
Guide Only, imports completed workouts read-only, matches them locally, and
publishes a separate sanitized result only after explicit approval.

## Monetization amendment

ShapeRoom is a free download.

Free includes four Standard projects per month, one lifetime Precision
Preview, unlimited Follow of received routes, unlimited room participation,
one active created room, basic missions and recaps, and use of a Guest Route
Pass attached to a Pro-hosted mission.

Pro launch targets are KRW 6,900 monthly, KRW 39,000 annually, and KRW 29,000
for the Founding first year. Pro includes 60 Standard and 30 Precision projects
per month, 3-5 candidates, natural-language/photo/text input, Canvas Finder,
segment editing, Fork, ten active rooms, four Guest Pass missions per month,
scheduled/repeating missions, advanced recap, and AFTERPACE.

Initial launch excludes advertising, lifetime purchase, course packs, a
separate Creator subscription, and a combined subscription with another app.
CloudKit is the server boundary; original GPS and result video stay local;
rooms receive normalized paths; route creation has no mandatory external LLM.

## Required replacement modules

- `WorkoutImportKit`
- `CompletionMatchingKit`
- `RouteGuidanceKit`
- `WorkoutFileImportKit`
- `PublishedResultKit`

`WorkoutTracking` is superseded and must not be shipped as a HealthKit write or
workout-session implementation.

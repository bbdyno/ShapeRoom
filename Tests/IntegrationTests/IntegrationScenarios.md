# Rebuild integration scenarios v1

`scenarios.v1.json` documents the public, cross-module flows exercised by
`ShapeRoomIntegrationTests`: local route persistence before quota consumption;
typed invitation-only Room lifecycle through blind reveal and recap; an explicit
approved normalized result; fail-closed unavailable iCloud; and local GPX or
read-only workout import before matching.

These fixtures are declarative only. They do not carry coordinates, workout
identifiers, account identifiers, CloudKit record values, or application
persistence. The executable tests remain the authority for behavior.

`import-first.v1.json` records the current import boundary: Health access is
read-only and not requested on first launch, files remain local input until
matching, Guide Only does not start a workout, and any future Room result needs
an explicit sanitized-share approval.

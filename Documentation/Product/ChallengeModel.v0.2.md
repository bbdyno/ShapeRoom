# ShapeRoom Challenge Model v0.2

Status: `FROZEN`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06

`RoomMechanics.v0.2.md` is the normative behavioral contract. This document
freezes the product-facing model that repositories and UI must expose.

## Aggregate

| Value | Rule |
| --- | --- |
| `challengeID`, `roomID`, `hostProfileID` | Opaque application identifiers |
| `shapeReference` | Canonical ShapeSpec or approved capsule/share reference |
| `distanceRecommendation` | Preset or entitled custom range; not a guarantee |
| `start`, `end` | `start < end`; displayed locale-aware |
| `blindReveal` | Boolean fixed once active |
| `visibilityPolicy` | Room members only; no public value |
| `hostMessage` | Optional, single-line, bounded, filtered |
| `guestRoutePass` | Host-enabled; acceptance is idempotent and participant-quota-free |
| `recurrence` | Optional Pro structure expanded into separate instances |
| `status` | scheduled, active, completed, revealed, archived |
| `revision` | Monotonic conflict/reveal identity |

Membership and room capacity are checked before every challenge mutation. A
blocked, removed, or non-member profile cannot submit or react.

## State transition table

| From | Trigger | To | Rejected behavior |
| --- | --- | --- | --- |
| scheduled | trusted start reached | active | Manual backward time change |
| active | trusted end reached | completed | New ordinary submission after close |
| completed | reveal transaction commits | revealed | Partial member-by-member blind reveal |
| revealed | host/archive policy | archived | New submission or reaction after archive |

Transitions are monotonic, revision-checked, retry-safe, and observable offline.
For non-blind challenges, sanitized submissions are visible as committed; the
completed-to-revealed transition still finalizes recap membership. For Blind
Reveal, all other-member result geometry, messages, proof bands, and reactions
remain concealed until the revealed revision is synchronized.

## Submission

One logical submission per member/challenge contains an approved
`PublishedShapeResult`, coarse proof band, member mark, optional one-line message,
and revision. Retrying the same idempotency key returns the existing submission.
A permitted pre-close replacement creates a new revision without erasing audit
history.

The repository rejects absolute coordinates, recorded/planned route objects,
HealthKit identifiers, source app, exact workout timestamp, pace, calories,
heart rate, raw messages, original media, and CloudKit/authentication identifiers.

## Presentation

- Scheduled: time window, shape, distance, invite/join state.
- Active: own action, submitted/not-submitted member status, time remaining.
- Completed/concealed: own result and clear reveal-pending state.
- Revealed: member result grid, reactions, proof-band-safe summary.
- Archived: immutable recap and safe share card.

Every state includes loading, offline/cached, iCloud unavailable, conflict,
empty, and recoverable-error behavior where applicable.

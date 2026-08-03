# Room mechanics v0.1

## Room contract

A room is an invitation-only challenge container with at most 12 members. It
uses CloudKit private/shared databases and CKShare when remote sharing is
available. Every capsule carries normalized shape geometry. When the sender
explicitly chooses same-course Follow, a versioned ShareKit envelope may also
carry privacy-masked **planned course geometry** produced before the run. This
is not the runner's recorded GPS track. Recorded GPS stays local by default.

Three representations never collapse into one:

- Normalized shape/completion geometry supports remix, same-shape-different-city,
  blind reveal, and group recap.
- Privacy-masked planned course geometry supports executable same-course
  Follow and is shared only by an explicit route-sharing action.
- Recorded workout GPS samples stay local and never enter room content or a
  Route Capsule.

## Lifecycle

`Create/invite → preview → join → weekly or weekend challenge → Follow or
Guest Route Pass → completion → blind reveal/recap → archive`

| Stage | Required behavior | Privacy boundary |
| --- | --- | --- |
| Invite | An explicit link/import previews validity, expiry, capacity, and host-defined challenge. | No public listing or searchable identity. |
| Join | A recipient joins or declines; a capsule with valid planned-course geometry can be followed without Pro, while a normalized-only capsule offers remix/same-shape generation. | Do not disclose recorded GPS or non-member data. |
| Challenge | Weekly/weekend timing, blind reveal option, member completion state. | No live member dots, live route, or location sharing. |
| Completion | A person may add one line and emoji reactions are allowed. | No chat thread, DMs, or unbounded free-form feed. |
| Recap | Present normalized paths and completion summary; eligible blind reveal occurs once conditions are met. | Do not reuse planned-course geometry as recorded completion evidence. |

## Capacity and recovery

- A room is invalid when invite is expired, membership is full, or sharing is
  unavailable; communicate a retry or local alternative without false success.
- Free may create one active room; Pro may create up to 10 active rooms. Joining
  and participating remain Free.
- Block/report is a member safety action, not a social discovery mechanism.
- Challenge result ordering is not a popularity or public ranking system.

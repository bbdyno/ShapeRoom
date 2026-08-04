# ShapeRoom Room Mechanics v0.2

Status: `FROZEN`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06
Supersedes: `RoomMechanics.v0.1.md`

## Room contract

A Shape Room is an invitation-only CloudKit/CKShare challenge container for at
most 12 members. It is not searchable or public. A person may use ShapeRoom
locally without iCloud, but creating, joining, synchronizing, submitting to, or
reacting in a room requires an available iCloud account.

The host and members expose only an opaque room profile ID, chosen nickname,
avatar, room role, and permitted participation state. There is no email,
authentication subject, public profile, follower graph, feed, leaderboard, DM,
free-form chat, photo post, or live member map.

Free may create one active room; Pro may create up to ten. Joining and base
participation are unlimited for both tiers. Every room enforces a hard maximum
of 12 accepted memberships, including the host.

## Invitation and membership

`create → invite → preview → accept/decline → joined → leave/archive`

- An invite is a CKShare/link/share payload and previews host nickname, room,
  challenge summary, expiry, capacity, and required iCloud capability before
  acceptance.
- Full, expired, revoked, blocked, malformed, already-joined, and iCloud-
  unavailable invitations are distinct outcomes. None reports a successful
  join or consumes quota/pass state.
- Blocked pairs cannot invite, join through one another, or see newly published
  result detail. Existing content is locally hidden where policy requires.
- A room can retain cached read-only summaries while iCloud is unavailable, but
  mutations stay visibly pending or unavailable and never fabricate sync.

## Required social modes

- **Same Shape, Different City:** share normalized ShapeSpec; each member
  generates locally in a chosen region.
- **Follow:** use an explicitly shared, privacy-masked planned course. Received
  Follow is unlimited and Free.
- **Remix:** use normalized shape intent near the recipient without copying
  geographic course data.
- **Challenge:** run and submit against a time-bounded room mission.
- **Blind Reveal:** conceal other members' approved result geometry until the
  reveal transition.
- **Guest Route Pass:** a Pro host marks a mission so a Free participant can use
  its Pro route capability without consuming personal project quota.
- **Basic group recap:** summarize participation and approved results without
  public ranking.

Shape Relay, Room Alphabet, Pet Week, Birthday Canvas, and Multi-Run Canvas are
optional follow-up modes and cannot substitute for a required mode.

## Challenge model and lifecycle

A challenge contains opaque IDs, room/host references, ShapeSpec or route-share
reference, distance recommendation, start/end instants, blind-reveal flag,
result visibility policy, optional filtered one-line host message, Guest Route
Pass flag, and optional Pro recurrence structure.

The persisted state machine is:

`scheduled → active → completed → revealed → archived`

- `scheduled`: created before its start; invite/preview is allowed.
- `active`: the start has arrived and submissions are accepted until end.
- `completed`: end has arrived; no new normal submission is accepted. A late
  import requires an explicit recoverable policy and never rewrites the end.
- `revealed`: the reveal transaction is committed. Blind results become visible
  together from the same challenge revision.
- `archived`: immutable history/recap remains; new social mutations are closed.

Transitions are idempotent and monotonic. Device-clock disagreement cannot move
a challenge backward; CloudKit revision/server time wins when available.
Scheduled and repeating creation controls are Pro. Recurrence expands into
independent challenge instances so one reveal or archive cannot mutate another.

## Submission and Blind Reveal

A submission contains only `PublishedShapeResult` metadata, coarse proof band,
member mark, and optional filtered one-line message. Raw workout GPS, planned
route geometry relabeled as completion, HealthKit/source identifiers, exact
workout timestamp, metrics, and original media are rejected.

- Before submitting, a member sees the sanitized preview and excluded-data
  summary and must explicitly approve it.
- Duplicate submission is idempotent. Replacement, if permitted before end,
  creates a revision and preserves audit metadata.
- In a Blind Reveal challenge, a member may see their own approved result and
  other members' submitted/not-submitted participation status, but not other
  result geometry, message, proof band, or reactions before reveal.
- The reveal becomes eligible when the challenge completes and is applied as
  one bulk visibility transition. Partial reveal is invalid. Offline clients
  retain concealed state until the revealed revision is synchronized.
- In a non-blind challenge, each sanitized result becomes visible after its
  successful submission. The challenge still advances through `revealed` after
  completion so recap finalization uses one lifecycle.

## Reactions, messages, and safety

- Emoji reactions are from an approved bounded set and target a visible result
  or recap. Blind results cannot receive or expose reactions before reveal.
- Messages are single-line and length-bounded. There is no reply thread.
- A profanity-filter adapter returns `allowed`, `flagged`, or `unavailable`.
  Unavailability uses conservative local handling and never claims moderation.
- Report records contain minimum intake metadata only. Reporting immediately
  hides the target content locally, records pending/sent/failed state, and
  offers block. It does not expose the reporter to the reported member.
- Blocking and reporting are safety operations, not discovery or ranking.

## Recap

Basic recap includes challenge metadata, member result grid, participation
count, distance summary, reveal summary, and a shareable coordinate-free card.
It displays participation, never rank. Pro may add advanced theming,
animation-ready payload, and AFTERPACE bridge payload. Recap generation never
uploads video or reconstructs raw location.

## Required tests

Repository and UI tests cover capacity, invite outcomes, iCloud unavailable,
membership/block interactions, every lifecycle transition, duplicate and late
submission, blind concealment and atomic reveal, Guest Route Pass exemption,
reaction visibility, message/filter/report behavior, recurrence isolation,
recap aggregation, and prohibited-payload rejection.

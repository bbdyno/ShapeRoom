# ShapeRoom User Journeys v0.2

Status: `FROZEN`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06

## 1. First local route

`Launch → Onboarding → nickname/avatar/language/privacy → Create → shape →
region/distance → Standard candidates → select/save → Results-ready project`

- No authentication, iCloud, location, HealthKit, notification, or paywall is
  requested on launch.
- Current location explains and requests authorization only when selected;
  search, map center, and pin remain alternatives.
- A failed/no-route generation keeps the draft and consumes no quota.

## 2. Complete with preferred workout app

`Saved route → Tracking Method → HealthKit primer → authorize/read → recent
workout candidates → select/match → Completion Review → Sanitized Share Preview
→ local Result`

Denied/revoked authorization, missing workout route, no match, multiple matches,
duplicate import, malformed GPX, FIT/TCX unavailable, Guide Only trace, and
manual completion each have an explicit proof-grade-aware route. ShapeRoom never
starts or writes a HealthKit workout.

## 3. Follow a received course

`Capsule/link → validate/preview → normalized-only Remix or masked-course Follow
→ local save → tracking/import journey`

Receipt and Follow are Free and never show a paywall. Invalid, expired,
integrity-failed, or fully masked geometry explains why Follow is unavailable
without discarding a valid normalized Remix path.

## 4. Join and reveal in a room

`Rooms → invite preview → iCloud capability → accept → Challenge → local route
and completion → sanitized approval → submitted status → Blind Reveal → reaction
→ recap`

Before reveal, a participant sees their result and limited participation status,
not other results. Reporting hides target content locally immediately. No room
action claims sync when iCloud is unavailable.

## 5. Host a challenge

`Rooms → create within tier limit → invite → choose shape/distance/window →
blind/message/Guest Pass options → publish → monitor statuses → reveal → recap`

The second active room, schedule/recurrence, and advanced recap are explicit Pro
actions. A Free alternative is shown before an optional paywall.

## 6. Upgrade, restore, or decline

`Explicit Pro action/quota boundary → contextual paywall → monthly/yearly offer
→ purchase outcome → capability re-evaluation`

- Cancel returns to the preserved context without error styling.
- Pending grants nothing until verified.
- Restore is available from paywall and Me.
- StoreKit unavailable shows a retry/free path and no fake price.

## 7. Pro expires, refunds, or is revoked

`Verified state update → capability becomes Free → existing data retained →
new/edit action resolves under current tier`

Projects, imports, results, room history, and exports remain readable. The app
never deletes data or silently extends Pro from a stale cache.

## 8. iCloud unavailable

`Local Create/Results/Me continue → Rooms shows unavailable or valid cached
summary → remote mutations disabled/pending → retry after account recovery`

This state is not an application sign-out and never redirects to custom auth or
Sign in with Apple.

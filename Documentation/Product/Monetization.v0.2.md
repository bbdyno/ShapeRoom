# ShapeRoom Monetization v0.2

Status: `APPROVED_FOR_IMPLEMENTATION`
Effective: 2026-08-04
Supersedes: `Monetization.v0.1.md`

ShapeRoom is a free download. Safety, privacy, received-route Follow, room
participation, and the first successful result are never paywalled.

## Storefront pricing

| Product | Customer price | StoreKit product identifier |
| --- | ---: | --- |
| Pro monthly | KRW 6,900/month | `io.shaperoom.pro.monthly` |
| Pro annual | KRW 39,000/year | `io.shaperoom.pro.annual` |
| Founding annual | KRW 29,000 for the first year | `io.shaperoom.pro.founding.annual` |

StoreKit remains the authority for localized price presentation and active
entitlements. The KRW values above are the Korean storefront launch targets,
not strings to substitute for StoreKit verification.

## Free

- 4 Standard personal projects per calendar month.
- One lifetime Precision Preview.
- Unlimited Follow of routes received from another person.
- Unlimited participation in invitation-only rooms.
- One active room created by the member.
- Basic missions and basic recaps.
- A Free member may use a Guest Route Pass attached to a Pro-hosted mission.

## Pro

- 60 Standard and 30 Precision personal projects per calendar month.
- 3–5 route candidates per generation.
- Natural-language, photo, and text shape input.
- Canvas Finder, segment editing, and Fork.
- Up to 10 active rooms created by the member.
- Four Guest Pass missions per calendar month.
- Scheduled and recurring missions.
- Advanced recap.
- AFTERPACE export and connection boundary.

## Paywall rules

- No paywall at download, first launch, onboarding, received-route Follow,
  room participation, or first successful result.
- Show the paywall only after an explicit Pro action or an explained exhausted
  quota. Show remaining Free capacity and the available Free alternative first.
- Dismissal returns to the initiating context. There is no forced countdown,
  fake scarcity, or preselected subscription.
- Founding pricing must reflect an actual configured StoreKit offer. When the
  offer is unavailable, the UI hides it instead of simulating eligibility.

## Quota and subscription operations

- Reserve no quota merely for opening Create, previewing input, or starting a
  generation request. Consume one project only after at least one valid route
  candidate has been generated and the RouteProject is persisted.
- A failed, cancelled, offline, or validation-rejected generation consumes no
  quota. Retrying the same unpersisted request also consumes no quota.
- Refining an existing project does not create another project charge. Any
  separate refinement allowance is recorded on that RouteProject.
- Monthly counters use the App Store subscription/account storefront calendar
  state exposed to the app and retain a local transaction ledger for offline
  reconciliation. A clock change must not mint quota.
- Pro expiration never deletes projects, imported workouts, room history, or
  exported artifacts. Pro-only editing becomes read-only; Free creation limits
  apply to new work.
- A verified StoreKit entitlement in billing grace period or billing retry
  retains Pro access. Unverified local flags never extend entitlement.
- A Guest Pass is consumed only when a Free participant accepts and persists a
  Pro-hosted mission route. Mission invitation, preview, decline, failed route
  generation, or duplicate acceptance consumes no pass.
- A Pro host receives four Guest Pass mission grants per month. One mission
  grant can admit every eligible Free participant in that room; it is not
  charged once per member.

## Health and import entitlement rule

HealthKit connection, recent workout discovery, workout-route reading, basic
plan matching, completion submission, privacy filtering, basic result cards,
Guide Only safety, and GPX import are available to Free and Pro. Pro may sell
deeper segment analysis, Multi-Run Canvas, retry suggestions, advanced recap,
long-term analysis, and AFTERPACE advanced export, but never a “HealthKit
unlock.”

## Excluded from initial launch

- Advertising.
- Lifetime purchase.
- Course packs.
- A separate Creator subscription.
- A combined subscription with another application.

## Privacy and server boundary

- CloudKit Private/Shared Database and CKShare are the remote persistence
  boundary; there is no mandatory custom server.
- Original workout GPS remains local.
- Rooms receive only normalized or explicitly privacy-masked route geometry.
- Recap video is rendered locally.
- Course creation never requires an external LLM.

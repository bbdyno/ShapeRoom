# ShapeRoom Monetization v0.3

Status: `FROZEN`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06
Supersedes: `Monetization.v0.2.md`

ShapeRoom is a free download with Pro monthly and yearly subscriptions. StoreKit
2 is the authority for products, localized prices, transaction validity,
entitlement, and offers. No displayed fallback price may impersonate StoreKit.

The production catalog loads configurable monthly and annual identifiers
(`io.shaperoom.pro.monthly` and `io.shaperoom.pro.annual` by default). Founding
Offer and future win-back eligibility are capabilities attached to configured
StoreKit offers; no fixed Founding price or synthetic eligibility is frozen by
this contract. Restore purchases and Manage Subscription are always reachable
from Me and the paywall.

## Free

- Four successfully persisted Standard personal `RouteProject`s per quota month.
- Up to three basic refinements on each Free Standard project.
- Basic templates, one-line sketch, text/initials, distance presets, Standard
  generation, and one primary candidate.
- One lifetime Precision Preview, consumed only by a successful persisted
  Precision project.
- Unlimited receipt/import of Route Capsules and unlimited Follow of a received
  valid planned course.
- Unlimited room joining and participation; one active room created; room
  capacity is 12.
- Basic missions and basic recaps.
- Use of a Guest Route Pass on a Pro-hosted mission without personal quota use.
- HealthKit connection/import, GPX import, Guide Only, basic completion matching,
  sanitized sharing, privacy, reporting, and safety.

## Pro

- 60 successfully persisted Standard and 30 successfully persisted Precision
  personal projects per quota month.
- Three to five candidates where the provider can produce valid alternatives.
- Natural-language and image input, multiline shapes, custom distance, expanded
  Canvas Finder, anchor lock, segment regeneration, Fork, and Pro Labs.
- Up to ten active rooms created.
- Guest Route Pass missions. No numeric monthly Guest Pass cap is invented by
  this contract; each accepted pass remains auditable and idempotent.
- Scheduled and repeating missions.
- Advanced recap and animation-ready payload.
- AFTERPACE export bridge.

Pro never changes location/health privacy rules or guarantees route feasibility.

## Paywall contract

The paywall is prohibited at first launch, during onboarding, before following
a shared course, before accepting a room invite, for HealthKit connection, for
basic completion, for safety/privacy, or because a first result succeeded.

It is presented only after the person explicitly attempts a gated action and
the initiating context, current allowance, and Free alternative are shown. The
required triggers are:

- attempt to create a fifth Free Standard project in the current cycle;
- select Precision after the lifetime Preview is unavailable;
- select natural-language or image input;
- attempt Fork;
- attempt to create a second active room;
- attempt a scheduled or repeating mission;
- attempt an advanced recap;
- select another clearly labeled Pro-only capability such as custom distance,
  expanded Canvas Finder, segment regeneration, or Pro Labs.

Dismissal restores the initiating state. There is no countdown, fake scarcity,
preselected plan, blocked dismiss, or automatic retry of an irreversible action
after purchase. Founding/win-back UI is hidden when StoreKit does not return an
eligible offer.

## Quota accounting

- Opening Create, selecting input, previewing, pressing Generate, reserving a
  request, or viewing candidates does not consume quota.
- Consumption occurs once, atomically, after at least one candidate validates
  and the new RouteProject persists. The project's immutable consumption ID
  makes retries, duplicate callbacks, and synchronization idempotent.
- Failure, cancellation, offline failure, provider failure, validator failure,
  or persistence failure consumes nothing.
- Refinement updates its owning project; it does not consume another project.
  A Free project permits three successful basic refinements. Failed/cancelled
  refinements consume no refinement allowance.
- Guest Route Pass preview, decline, failure, duplicate acceptance, and use do
  not consume the participant's project quota. The accepted mission/pass pair
  is idempotent.
- Cycle state is stored in the local repository, protected anti-rollback state
  in Keychain, and permitted CloudKit Private Database cache. Reconciliation
  uses the newest trusted StoreKit/server time when available, never moves a
  cycle backward, and records conflicts. Device clock changes cannot mint quota.
- A person without iCloud can use locally held quota. Later CloudKit
  reconciliation cannot silently delete a project; it resolves allowance for
  future creation and exposes conflicts.

## Entitlement lifecycle

Required states are `active`, `gracePeriod`, `billingRetry`, `expired`, `refunded`,
`revoked`, `pending`, and `unavailable`.

- `gracePeriod` is presented to people as “grace.” Verified active,
  grace-period, and billing-retry subscriptions retain Pro capability.
- Pending grants nothing until a verified transaction arrives.
- Expired returns new actions to Free limits. Existing projects, rooms, imports,
  results, and exports are retained; Pro-only editing becomes read-only where
  necessary.
- Refunded and revoked remove Pro capability immediately after verified state
  update without deleting user data.
- Cached local/keychain/CloudKit flags cannot extend entitlement against a
  verified StoreKit state. When verification is unavailable, the last verified
  state is labeled with freshness and conservative capability rules.

## Required tests

Tests cover every tier limit and paywall prohibition/trigger, localized product
loading, purchase/cancel/pending/restore, each entitlement state, cycle rollover
and clock rollback, atomic/idempotent project and Preview consumption, all
failure non-consumption paths, refinement limits, Guest Pass exemption,
CloudKit/local/keychain reconciliation, expiry retention, and unavailable
StoreKit behavior.

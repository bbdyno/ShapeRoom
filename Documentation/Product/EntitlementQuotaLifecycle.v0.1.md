# ShapeRoom Entitlement and Quota Lifecycle v0.1

Status: PROPOSED_FOR_SOL_XHIGH_REVIEW
Source authority: rebuild master SHA-256 9a26a15ad9522dea80def6531e305ffd23d6831db247ddb3a6121b02c62bf824
Routing: Terra / Extra High implementation; Sol / Extra High independent review; no fallback.

## Entitlement states

StoreKit-verified information is authoritative. The repository exposes:

unknown -> refreshing -> free | pending | active | gracePeriod | billingRetry | expired | refunded | revoked | unavailable.

`gracePeriod` is the code/API name for the user-facing product term “grace.”
`active`, `gracePeriod`, and `billingRetry` grant Pro capabilities only when
verified. expired, refunded, and revoked preserve all existing projects,
imports, room history, and exports but remove future Pro-only creation/editing;
affected items remain readable. unavailable may show stale status but never
manufactures or extends Pro from a local Boolean. Product prices/eligibility
come from StoreKit; a Founding Offer is hidden unless StoreKit verifies it.
pending grants no Pro capability until a verified transaction arrives.

Purchase, restore, transaction updates, foreground refresh, and manage
subscription are serialized and idempotent. Transaction identifiers, renewal
information, and entitlement cache never enter shared/public CloudKit.

## Capability and paywall rules

| Action | Free behavior | Pro behavior / paywall trigger |
| --- | --- | --- |
| Standard RouteProject | Four successfully persisted projects per cycle | Fifth Save Project attempt explains the quota then opens paywall; Pro has 60. |
| Precision | One lifetime preview, consumed only after persistence | Later selection explains Pro and opens paywall; Pro has 30 persisted projects/cycle. |
| Candidate count | One primary valid candidate | Three to five valid candidates when available. |
| Received capsule / Follow | Unlimited, never paywalled | Unlimited. |
| Room participation / invitation acceptance | Unlimited, never paywalled | Unlimited. |
| Host-created room | One active room | Second creation is the Free paywall trigger; Pro may host ten active rooms. |
| Natural-language or image shape input | Not available | Gate before interpretation/import. |
| Text/initial input | Available | Available. |
| Fork, Canvas Finder, anchor/segment editing, custom distance, multi-line | Not available | Gate at explicit use. |
| Scheduled/repeating mission, host Guest Pass mission, advanced recap, AFTERPACE export | Not available | Gate at explicit use. |
| HealthKit connection/import/basic match/basic result | Available | Available; never a HealthKit unlock. |

No paywall appears at download, first launch, onboarding, before received-route
Follow, before invitation acceptance/base room participation, Health connection,
basic completion, or the first successful result. Dismissal returns to the
initiating context with a usable Free alternative when one exists.

## Consumption and reconciliation

Opening Create, previewing an input, generating candidates, cancellation,
offline generation, validator failure, failed persistence, and retrying an
unpersisted request consume nothing. A quota event is appended only after
RouteProjectRepository reports successful idempotent persistence. Its event key
derives from the persisted project ID, so repeat saves cannot double-charge.
Refinement of an existing project has its own per-project allowance and is not
a second project charge.

The UsageQuotaRepository reconciles three scoped stores:

1. Keychain holds the installation ID and quota-ledger key material.
2. The local profile store holds idempotent events, pending events, and cache.
3. Private CloudKit holds typed quota-cycle/event records.

On foreground, verified StoreKit update, restore, or recovered connectivity it
verifies the current entitlement cycle, unions local/private events by stable
event ID, recomputes counts, resolves version conflicts with bounded retry, and
writes a cache snapshot. The cycle uses trusted StoreKit/server time when
available, never moves backwards, and cannot be minted by a device-clock change.
A device can work offline. Separate devices may exceed a limit while both are
offline; reconciliation blocks future creation but never silently deletes
projects. Server-authoritative anti-fraud control is explicitly out of scope.

Guest Pass is a host capability with an auditable, idempotent mission/pass key;
this contract invents no numeric monthly cap. A participant's preview, decline,
failed generation, duplicate acceptance, invitation acceptance, and use never
consume that participant's personal project quota.

## Required tests and external evidence

Unit/integration tests cover every state transition, revoked/refunded data
retention, all table gates, no-paywall paths, successful-persist-only charging,
idempotent retry, clock-change resistance, offline/conflict reconciliation,
and Guest Pass boundaries. StoreKit configuration, localized product/offer
availability, sandbox grace/billing-retry/expiry/refund/revocation behavior, and
real subscription-management navigation remain external evidence.

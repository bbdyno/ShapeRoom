# ShapeRoom Product + Design Baseline v0.2

Status: `FROZEN`  
Parent goal: `SR-MVP-002`  
Inputs: Product Baseline v0.1, Wave 1 Product/Research/Design documents  
Human verification: `false`

## Product promise

ShapeRoom is an iPhone-first GPS-art running app. A person creates a shape,
gets a runnable route, follows it alone or through a private invitation, and
shares a privacy-safe result with trusted people. AFTERPACE remains a separate
application; this repository owns only a versioned export boundary.

The stable top-level navigation is Create, Run, Rooms, and Me. The mandatory
automated proof path is deterministic offline Demo Mode:

`Create → candidate → route detail → Demo Run → Result`

Demo Mode requests no account, network, CloudKit, StoreKit, location, or human
evidence and never consumes quota or claims a real workout.

## Frozen entitlement policy

Free:

- 4 Standard personal RouteProjects per month; up to 3 refinements each.
- Basic templates, one-line sketch, one candidate, distance presets, current
  location or map pin.
- One lifetime Precision trial.
- Unlimited Follow of a received executable route, capsule receipt, route and
  result sharing, and room participation.
- One active room created; room capacity remains 12; Pro-mission Guest Route
  Pass and basic recap.

Pro:

- 30 Precision and 60 Standard projects per month; 3–5 candidates.
- Balanced, Precision, Pro Labs, natural-language/image/text/multi-line input,
  custom distance, expanded Canvas Finder, segment regeneration, anchor lock,
  and Fork.
- Up to 10 active rooms, scheduled/recurring missions, advanced recap, and
  AFTERPACE export.

Safety and privacy are identical for Free and Pro. Paywalls are forbidden at
first launch, before mandatory onboarding Demo success and the first result,
before received-route Follow, and before base room participation. A paywall
may follow only an explicit Pro-labeled action or explained quota boundary and
must show the remaining Free alternative.

## Frozen private-room contract

- Invitation-only, maximum 12 members; no public discovery.
- No public search/feed, follower count, popularity ranking, group chat, DMs,
  or live member location.
- Emoji reactions and a single-line completion message only.
- Weekly/weekend challenges, blind reveal, and normalized group recap.
- Joining and base participation are Free. Guest Route Pass lets a Free member
  run a Pro-hosted mission without purchase.
- Block/report is a safety action; result ordering is never a popularity rank.

## Frozen geometry and privacy contract

These data classes are distinct:

1. Canonical normalized shape/completion geometry contains unit coordinates
   and supports templates, remix, same-shape-different-city, reveal, and recap.
2. Privacy-masked planned-course geometry is generated before a run and may be
   shared by an explicit same-course Follow action. It is executable route
   intent, not completion evidence.
3. Recorded workout GPS samples remain local by default and never enter room
   content, recap, Route Capsule, or the AFTERPACE export contract.

The G0 Domain `RouteCapsule` remains a normalized-only v1 seed. The ShareKit
implementation plan must define a versioned `SharedPlannedRoute` envelope for
optional planned-course geometry without adding recorded samples to Domain.
A normalized-only capsule remains valid for remix/same-shape generation but
does not falsely promise same-course Follow.

No unredacted intent, source image, credential, CloudKit record, or secret may
cross the public Domain/share boundary. CloudKit private/shared databases and
CKShare are the only remote persistence plan. There is no custom server or
Firebase dependency.

## Frozen UX and visual contract

- Create leads with template/sketch; Pro inputs are clearly labeled and never
  block the Free path.
- Run distinguishes live and Demo states, exposes privacy status, and keeps a
  denied-location fallback.
- Rooms exposes invitation/challenge/reveal/recap, not social discovery.
- Me owns history, quota, privacy, purchase state, and AFTERPACE export.
- Semantic tokens in `Documentation/Design/DesignTokens.v0.1.md` are the SwiftUI
  implementation source; feature code must not invent parallel raw values.
- Every async surface supports loading, empty, content, recoverable error,
  offline, and unavailable states where relevant; errors never claim success.
- Dynamic Type reflows before truncation, VoiceOver receives semantic
  label/value/hint, contrast and non-color cues are mandatory, and Reduce
  Motion replaces path/camera/counter animation with crossfade or discrete
  state change.
- Korean and English localization keys are required for production feature
  text. Accessibility identifiers cover tabs, Demo flow, result, paywall
  dismissal, privacy preview, and retry.

## Research interpretation

The four-source competitive log is directional evidence only. It supports the
observed gap—shape-first route creation plus trusted private challenges—but it
does not prove feature parity, demand, pricing, safety, or technical
feasibility. Product acceptance is determined by this frozen contract and
automated proof, not competitor behavior.

## Change control

Product, monetization, social/privacy, navigation, representation, or paywall
changes require `CONTRACT_CHANGE_REQUIRED` from the Sol contract reviewer and
a new version. Workers must not silently reinterpret this file.

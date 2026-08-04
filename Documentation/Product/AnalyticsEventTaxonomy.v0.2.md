# ShapeRoom Analytics Event Taxonomy v0.2

Status: `FROZEN`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06

This is a privacy-safe event contract, not a mandate for a third-party analytics
vendor. Events flow through an application adapter that can use local diagnostics
or an approved provider later. Product behavior never depends on delivery.

## Data policy

Allowed common properties are event schema version, app/build version, coarse
OS/capability bucket, locale, tier (`free`/`pro`/`unknown`), entry surface, and a
bounded outcome/reason enum.

Never record nickname, profile/member/room/challenge/project/capsule/CloudKit or
HealthKit identifiers; coordinates or region; route/shape geometry; raw prompt,
text, message, image, or avatar; exact distance/time/timestamp; health metrics or
source app; purchase transaction payload; report content; or stable cross-app
identity. Counts and distances use documented coarse buckets only when needed.
OSLog uses privacy redaction and the same denylist.

## Funnel and quality events

| Event | When emitted | Allowed specific properties |
| --- | --- | --- |
| `onboarding_started` | First local onboarding view | `resume_state` enum |
| `onboarding_completed` | Local profile persists | `avatar_style`, `language_bucket` |
| `shape_input_selected` | Input mode selected | `mode`, `entitlement_decision` |
| `route_generation_started` | Valid request begins | `mode`, `region_source`, `distance_bucket` |
| `route_generation_finished` | Request ends | `outcome`, `candidate_count_bucket`, `reason` |
| `route_project_persisted` | Valid project and quota commit succeed | `mode`, `quota_bucket` |
| `route_refinement_finished` | Refinement ends | `outcome`, `refinement_type` |
| `capsule_opened` | Import validation completes | `schema_version`, `capability`, `outcome` |
| `tracking_method_selected` | Completion source chosen | `method` enum |
| `workout_import_finished` | Import/match attempt ends | `outcome`, `route_presence`, `match_band` |
| `completion_reviewed` | Review decision made | `proof_type`, `outcome` |
| `sanitized_share_decided` | Preview approved/cancelled | `destination`, `decision` |
| `room_invite_finished` | Preview accept/decline/error | `outcome`, `reason` |
| `challenge_created` | Shared challenge persists | `blind`, `guest_pass`, `scheduled`, `outcome` |
| `challenge_submission_finished` | Sanitized submission ends | `outcome`, `proof_band` |
| `challenge_revealed` | Revealed revision observed | `participation_bucket` |
| `reaction_sent` | Bounded emoji mutation ends | `outcome` |
| `recap_viewed` | Basic/advanced recap becomes visible | `recap_tier`, `participation_bucket` |
| `paywall_presented` | Allowed trigger presents paywall | `trigger`, `quota_bucket` |
| `purchase_finished` | StoreKit flow ends | `product_period`, `outcome`, `offer_type` |
| `restore_finished` | Restore flow ends | `outcome` |
| `capability_unavailable` | Framework/service capability blocks action | `capability`, `reason`, `fallback` |
| `privacy_boundary_rejected` | A prohibited payload is rejected | `boundary`, `reason_enum` |

## Outcome enums

Use bounded enums such as `success`, `cancelled`, `denied`, `unavailable`,
`offline`, `invalid`, `noCandidate`, `noMatch`, `multipleMatches`, `duplicate`,
`quota`, `storeKitPending`, `storeKitRevoked`, and `unknown`. Never substitute a
raw localized error or framework payload.

## Verification and retention

- Schema tests reject unknown properties and every denylisted key/value type.
- Tests prove no analytics call is required for navigation, quota, purchase,
  room, or completion correctness.
- Development debug output is bounded and redacted.
- Retention, consent, provider, and upload policy require a separate approved
  privacy decision before external analytics is enabled. Until then, the adapter
  may remain local/no-op while event construction tests remain active.

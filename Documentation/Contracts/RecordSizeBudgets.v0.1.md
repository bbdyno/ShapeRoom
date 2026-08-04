# ShapeRoom Cloud Record Size Budgets v0.1

Status: PROPOSED_FOR_SOL_XHIGH_REVIEW
Source authority: rebuild master SHA-256 9a26a15ad9522dea80def6531e305ffd23d6831db247ddb3a6121b02c62bf824
Routing: Terra / Extra High implementation; Sol / Extra High independent review; no fallback.

## Measurement rule

Budgets apply to the deterministic, allowlisted typed field representation of
each record plus the stated child count. They exclude CloudKit system metadata
and therefore are an application guardrail, not a claim about CloudKit service
limits. CloudRecordBudgeting must calculate these values before enqueue/save;
it may not estimate by serializing an opaque envelope.

| Record unit | Maximum typed bytes | Maximum count per parent |
| --- | ---: | ---: |
| SRRoom root | 1,536 B | 1 per room |
| SRRoomMember | 768 B | 12 |
| SRChallenge | 3,072 B | 1 active/current challenge |
| SRShapeStroke | 512 B | 16 |
| SRShapePoint | 64 B | 256 total per shared ShapeSpec |
| SRRouteShareMetadata | 1,024 B | 1 per challenge |
| SRPublishedResult | 1,536 B | 12 per challenge/member result set |
| SRResultStroke | 512 B | 16 per result |
| SRResultPoint | 64 B | 256 total per published result |
| SRReaction | 512 B | 12 per result |
| SRRecap | 4,096 B | 1 per challenge recap |
| SRQuotaCycle | 1,024 B | 1 per entitlement cycle |
| SRQuotaEvent | 512 B | bounded by retention policy |
| Public metadata / report intake | 1,024 B | one logical item |
| Complete active room-zone application payload | 458,752 B | 1 |

## Geometry rule

Only finite normalized points in 0...1 may be shared. Before creating child
point records, the mapper deterministically resamples the approved share
representation to no more than 256 points total and no more than 16 strokes.
The original ShapeSpec, planned route, and imported route remain local. Absolute
latitude/longitude and raw/masked exercise route samples are never budgetable
CloudKit fields.

## Failure behavior

Over-budget, oversize-count, invalid-point, or unknown-field content fails
before queue insertion and explains that the share artifact cannot be published
as currently approved. It does not truncate secretly, consume project quota,
or delete the local result. A user may explicitly create a fresh, simplified
approved share artifact.

## Required tests

- Exact-at-limit and one-byte/one-item-over tests for every row.
- Parent aggregate test at 458,752 B and one-byte-over.
- Deterministic geometry resampling test, including malformed/non-finite input.
- Mapper test proving every stored key belongs to the typed-schema allowlist.
- Static scan that fails on payload, Data, arbitrary JSON/Base64 envelope,
  generic dictionary, CKAsset geometry, or a public cloud field named for a
  coordinate, HealthKit object, source app, exact workout time, or credential.
- Queue test proving rejection leaves no outbound cloud mutation.

CloudKit Dashboard measurements and service quota behavior must still be
validated externally with the production container; no local unit test may
claim that evidence.

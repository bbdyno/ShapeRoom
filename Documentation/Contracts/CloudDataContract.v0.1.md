# ShapeRoom Cloud Data Contract v0.1

Status: PROPOSED_FOR_SOL_XHIGH_REVIEW
Source authority: ShapeRoom rebuild master prompt, SHA-256 9a26a15ad9522dea80def6531e305ffd23d6831db247ddb3a6121b02c62bf824
Implementation routing: gpt-5.6-terra / xhigh
Independent review routing: gpt-5.6-sol / xhigh
Fallback: forbidden; an unavailable required route is BLOCKED_WITH_EXACT_CAUSE.

## Scope and precedence

This contract is normative for CloudKit persistence, CKShare, and social-room
sync. It supersedes only conflicting CloudData and RoomData clauses in earlier
baselines once it has Sol approval. It does not authorize a custom backend,
CloudKit Dashboard mutation, App Store Connect change, or live-account test.

ShapeRoom has no mandatory app authentication. A durable local profile may use
all personal features without iCloud. iCloud account availability gates only
private-room creation, invitation acceptance/join, room synchronization, and
room publication. A selected local nickname/avatar/language is copied to a
room-member snapshot only after a room action succeeds; it is not a global
CloudKit profile or a searchable identity.

## Database boundary

| Database | Allowed records | Access rule |
| --- | --- | --- |
| Private | profile-settings cache, entitlement snapshot, quota cycle/event, block entry, import-state summary, route-project metadata, outbound queues | Owned by the current iCloud account; never required for local personal features. |
| Shared | invitation-only SRRoom CKShare root and room children | The host owns the root. All participant operations use the accepted share's exact custom zone, never the shared default zone. |
| Minimal Public | template metadata, feature flags, app notices, report-intake metadata | Read-only configuration except narrowly write-only report intake. Roles and permissions require external Dashboard evidence. |

There is no public search, public timeline, direct message, follower graph,
leaderboard, raw-location service, external webhook, or fallback transport.

## Typed record schema

Every CKRecord has schemaVersion, an allowlisted field set, bounded values, and
a documented parent/reference. A record mapper writes individual typed fields
and validates them when reading. The following are prohibited in both public
APIs and stored records: payload, Data, arbitrary JSON, Base64, serialized
envelopes, untyped dictionaries, or a generic blob/asset used to evade the
schema. An internal transient codec is allowed only if it neither persists nor
exposes the resulting bytes.

| Record | Database / parent | Typed fields and writer |
| --- | --- | --- |
| SRRoom | Private custom zone; CKShare root | room ID, title, invitation-only visibility, host member ID, revision, state. Host only. |
| SRRoomMember | Shared child of SRRoom | member ID, role, nickname, built-in avatar style, language, membership state. Host writes host member; accepted participant writes only its own member record. |
| SRChallenge | Shared child of SRRoom | challenge ID, state, reveal state, guest-pass flag, repeat policy, coarse start/end policy, ShapeSpec reference. Host only. |
| SRShapeStroke / SRShapePoint | Shared children of SRChallenge | stroke ordinal; point ordinal and normalized finite x/y. Created from deterministically resampled share geometry only. |
| SRRouteShareMetadata | Shared child of SRChallenge | capsule/version reference, distance band, follow/remix policy, privacy policy version. No geographic geometry. |
| SRPublishedResult | Shared child of SRRoom | result ID, challenge/member IDs, approved proof class, coarse completion state, visibility, message within contract bound. |
| SRResultStroke / SRResultPoint | Shared children of SRPublishedResult | stroke/point ordinals and normalized finite x/y only. |
| SRReaction | Shared child of SRRoom | reaction ID, result ID, member ID, finite allowlisted emoji, revision. A participant writes only its own reaction. |
| SRRecap | Shared child of SRRoom | reveal state, aggregate counts/bands, result references, theme version. Host only. |
| SRQuotaCycle / SRQuotaEvent | Private | cycle key, capability class, event ID/idempotency key, resource ID, count delta, reconciliation version. |
| SRTemplateMetadata, SRFeatureFlag, SRAppNotice | Public | versioned read-only metadata with no account, room, or health data. |
| SRReportIntake | Public | report ID, opaque room/member IDs, fixed reason code, coarse day, app version. Write-only after external permission confirmation. |

The mapper must reject an unknown record type, unknown schema version, illegal
field, missing parent, wrong database, invalid parent graph, non-finite point,
or a shared operation that lacks an accepted-zone reference. It returns a typed
migration/validation error without repairing or silently dropping local content.

## CKShare lifecycle

1. The host passes the iCloud availability gate, writes SRRoom to its private
   custom zone, then atomically creates and saves the CKShare root relation.
2. A share URL is exposed only after the preceding operation succeeds.
3. A recipient accepts CKShare.Metadata, persists an account-scoped accepted
   zone reference, fetches that exact zone, then writes its own SRRoomMember
   child if permitted.
4. Host-owned challenge/recap records propagate through the share graph.
   Participant result/reaction records are child records, not root rewrites.
5. Remote change delivery causes a bounded refresh of stored accepted zones;
   notification/deep-link handling is an app-lifecycle adapter, not a CloudData
   initialization side effect.

iCloud-unavailable, no-account, permission, or share-acceptance failure blocks
the room action with retry/settings guidance. It preserves local personal work
and never creates a production local-only room that appears shareable. Explicit
Demo repositories may model rooms only under their launch fixture boundary.

## Privacy boundary

CloudKit never receives raw CLLocation, raw or masked workout route samples,
HealthKit UUIDs, source application, exact workout timestamps, pace, calories,
heart rate, live presence, home area, authentication subject, email, phone,
original media, credential, or StoreKit transaction identifier. Original route
and file-import data remain local. Only explicitly approved PublishedResultKit
output (normalized artwork plus coarse proof/completion state) can reach the
result mapper.

Room blocking and reporting are safety actions, not discoverability signals.
Block state is private/account-scoped. Reports have no user free text, reporter
profile, health data, or location and are not readable by the general public.

## Versioning, queues, and cleanup

Schema V2 typed records replace the older opaque-envelope implementation. Old
records and pending opaque envelopes are quarantined as incompatible; they are
not decoded, uploaded, transformed, or silently deleted. A later migration
requires a separately approved dual-read and retention plan.

Outbound operations are account-scoped and idempotent. They are queued only
after the local operation succeeds and may retry only transient errors with a
bounded policy. Conflicts retain the local operation and return the current
version; permanent validation, block, quota, or cancellation errors do not
retry.

On iCloud account change or local-profile deletion, cancel sync and remove only
the exact profile's room cache, accepted-zone references, Cloud queues, and
local keys. Do not erase unrelated profiles or remote CloudKit records. Remote
leave/delete is a separate, explicit online action and cannot be promised while
iCloud is unavailable.

## Required automated proof

- Mapper round trips every allowed typed record and rejects blob/payload fields.
- Mock tests cover host create, CKShare acceptance, exact-zone participant write,
  notification refresh, unavailable/no-account, conflict, retry, and replay.
- Static scans reject payload, public/persisted Data, JSON encoding of a cloud
  mutation envelope, CKContainer.default, raw location/HealthKit types,
  credentials, HTTP/Firebase, and shared-default-zone writes.
- Schema/parent/field-budget tests cover every table row and boundary value.
- Tests use injected mock clients only; a passing run is not live CloudKit or
  two-account proof.

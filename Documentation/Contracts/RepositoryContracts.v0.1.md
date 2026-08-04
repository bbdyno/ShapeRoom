# ShapeRoom Repository Contracts v0.1

Status: PROPOSED_FOR_SOL_XHIGH_REVIEW
Source authority: rebuild master SHA-256 9a26a15ad9522dea80def6531e305ffd23d6831db247ddb3a6121b02c62bf824
Routing: Terra / Extra High implementation; Sol / Extra High independent review; no fallback.

## Rules

Feature modules depend on protocols and receive production, mock, or Demo
implementations at composition time. Protocol values, requests, errors, and
results are Sendable; persistence actors serialize mutations. A production
repository is empty/account-scoped until the user performs an action. A Demo
repository is explicit and must not be selected by production defaults.

No repository method may use a custom server, mandatory application account,
raw HealthKit data, raw GPS, a CloudKit payload blob, or an implicit global
singleton. CloudKit adapters must not contact the network during initialization.

## Required contracts

| Contract | Owner | Required behavior |
| --- | --- | --- |
| MemberProfileRepository / LocalProfileRepository | MemberData | Create, restore, update, and delete the local profile without SIWA or iCloud. |
| CloudUserProfileRepository | MemberData protocol / App composition adapter over CloudData `CloudProfileProjectionStore` | Maintains the opaque room-scoped projection of a local profile without a MemberData-to-CloudData target cycle; it has no public discovery or authentication role. |
| AccountScopedDataClearing | MemberData composition | Clears exact profile-scoped local data on deletion and room-sensitive data on iCloud account change. |
| RoomAccessGating | RoomData/CloudData | Answers whether an operation needs iCloud and returns an actionable unavailable/no-account/permission state before a room mutation. |
| RoomRepository | RoomData | Private-room membership, missions, submissions, reactions, recap, block/report, revisions, and local reads. |
| CloudKitRoomRepository | CloudData | Concrete RoomRepository decorator that synchronizes only typed records through injected CloudKit clients. |
| MockRoomRepository | RoomData | Deterministic fixture control for full/blocked/invite/conflict/offline/retry/reveal cases; no network, wall clock, or random timing. |
| UsageQuotaRepository | PurchaseKit | Idempotent quota event append, snapshot, reconciliation, pending state, and cycle reset behavior. |
| EntitlementRepository | PurchaseKit | Verified StoreKit state, product offers, purchase, restore, transaction updates, and subscription-management entry. |
| RouteProjectRepository | Domain / RouteCore boundary | Idempotent RouteProject persistence. It returns the persisted project ID that becomes the quota-event key; FeatureCreate consumes the protocol but does not own it. |
| ResultPublishingRepository | CloudData/PublishedResultKit boundary | Publishes only a user-approved ApprovedPublishedShapeResult; rejected/local results have no remote side effect. |
| HealthAuthorizationProviding | WorkoutImportKit | Reads authorization readiness and performs an explicit read-only request after the primer. |
| WorkoutCandidateDiscovering, WorkoutImporting, WorkoutImportCommitting | WorkoutImportKit | Local candidate discovery, selected import, and duplicate-guard commit. |

## Composition and error boundary

The app creates a local profile first. A room feature receives a room-access
gate and repository after iCloud becomes available; the absence of that
dependency is an actionable room-unavailable state, not an anonymous social
identity. Personal route, import, and purchase repositories never require the
room repository to operate.

Repositories return typed errors with category, stable opaque IDs, and current
revision where appropriate. They never place a CKRecord name, share URL,
provider subject, HealthKit identifier, coordinate, source application, secret,
or full payload in a user-visible error or log. Cancellation preserves the
initiating UI context and is not converted to a successful mutation.

## Account scope and deletion

Every local file/keychain namespace is derived from an opaque local profile
scope and is not named with a nickname, provider subject, or room title. A
profile-deletion coordinator performs these steps in order:

1. stop/cancel in-flight scoped synchronization;
2. clear room cache, accepted-share references, Cloud queues, quota ledger keys,
   import fingerprints, temporary Guide traces, result-preview drafts, blocks,
   and reports belonging to that scope;
3. erase the local profile record and confirm the local result;
4. expose online room-leave/remote-delete as a separate optional action.

An iCloud account mismatch performs only step 2's room-sensitive subset. It
does not erase local profile, projects, or imports, and it never uploads a queue
created for a different account. Locally cached room summaries may remain
read-only only when their scope is still valid; they must not be presented as
current remote truth.

## Mock and verification requirements

Every protocol has a deterministic mock or unavailable implementation. Tests
must demonstrate that a feature cannot call a concrete CloudKit/StoreKit/
HealthKit singleton directly, profile scopes do not cross-read, deletion is
precisely scoped, and unavailable services retain permitted local work. The
production adapter is integration-tested through injected interfaces; live
service validation remains external evidence.

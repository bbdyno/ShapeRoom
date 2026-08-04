# ShapeRoom Feature Matrix v0.2

Status: `FROZEN`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06

This matrix classifies required launch behavior. Tier limits are normative in
`FreeProMatrix.v0.2.md` and `Monetization.v0.3.md`; privacy and representation
are normative in `DomainContract.v0.2.md`.

| Area | Required capability | Availability | Persistence/boundary | Minimum acceptance |
| --- | --- | --- | --- | --- |
| Entry | Local onboarding and profile | Free, no account | Local; Cloud projection only for rooms | Fresh launch reaches Create without auth/permission/paywall |
| Profile | Nickname, avatar, language, visibility, onboarding, quota, entitlement, membership, block/report state | Free | Local + permitted Private DB cache | Edit/relaunch and iCloud-unavailable tests |
| Input | Templates, one-line sketch, text/initials | Free | Local ShapeSpec | Valid/invalid/accessibility alternatives |
| Input | Natural language, image, multiline | Pro; NL only on supported runtime | Local processing; original input not shared | Capability/paywall/deletion/error tests |
| Route | Current/search/map center/pin region | Free | Geography local | Primer only before Current permission request |
| Route | Preset distance / custom distance | Free / Pro | Project local | Entitlement and validation tests |
| Route | Standard / Precision Preview / Precision / Pro Labs | Free / Preview / Pro / Pro | Project + quota ledger | Success-only consumption |
| Route | MapKit candidates, Canvas Finder, validation, scoring, compare | Standard base; advanced Pro | Route local | Valid map overlay and honest no-route state |
| Project | Save, detail, basic refinements | Free/Pro by limits | Local; safe metadata in Private DB | Atomic persistence and idempotent quota |
| Capsule | Export/import, normalized Remix, masked planned-route Follow | Free receive/Follow; create by capability | ShareKit envelope; never recorded GPS | v1/v2 and privacy rejection tests |
| Editing | Remix, Follow, Fork, anchor lock, segment regeneration | Remix/Follow Free; Fork/advanced Pro | Local | Correct capability and data lineage |
| Workout | HealthKit primer, recent discovery, route/no-route, multiple picker | Free | Read-only local | No write/session API plus fallback tests |
| Files | GPX import; FIT/TCX supported-boundary handling | Free | Local | Malformed/unsupported typed failures |
| Guidance | Guide Only cues and deletable trace | Free | Temporary local only | Never claims/writes a workout |
| Completion | Matching, band, overlay, manual proof, review | Free | Local | Duplicate guard and proof-grade tests |
| Publishing | Sanitized preview, result card, room submission | Free | Normalized approved payload only | Excluded-data and explicit-consent tests |
| Rooms | Create/join/invite/summary/members | Free/Pro limits; iCloud required | CloudKit Shared + CKShare, mock for tests | Capacity, sync, cache, unavailable tests |
| Challenge | Create, schedule window, shape/distance, message, Guest Pass, recurrence structure | Basic Free; schedule/recurrence Pro | Shared DB | Full state-machine tests |
| Reveal | Blind concealment, atomic reveal, status visibility | Free | Shared DB + local cache | No pre-reveal leakage |
| Social | Emoji reaction, one-line message, block/report, profanity boundary | Free | Shared/Public minimum metadata | Hide-on-report and blocked-pair tests |
| Recap | Member grid, counts, distance/reveal summary, share card | Basic Free; advanced/bridge Pro | Metadata shared; rendering local | No ranking/raw location/video upload |
| Purchase | Offers, purchase, restore, manage, lifecycle states | All can view; Pro grants capability | StoreKit authority | Transaction and expiry-retention tests |
| Navigation | Create, Rooms, Results, Me; onboarding and contextual flows | All | Local navigation state | Exact destinations and screen reachability |
| Design | Custom tokens, font, icons, components, liquid/fallback | All | Bundled assets/code | Light/dark/accessibility/rendered proof |
| Demo/debug | Deterministic fixtures and tools | Development only | Bundled mock, explicit launch flag | No production seed/network claim |

Every production module has a test target. A fixture may prove deterministic UI
behavior but cannot prove live CloudKit, APNs, StoreKit storefront, HealthKit
authorization, or device location; those claims require appropriately labeled
external evidence.

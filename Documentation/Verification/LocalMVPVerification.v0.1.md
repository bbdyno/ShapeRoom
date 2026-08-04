# Local MVP automated verification v0.1

The verification entrypoint is `scripts/verification/verify_local_mvp.sh`.
It validates versioned fixtures and frozen privacy/paywall/accessibility static
contracts, resolves one simulator deterministically, runs integration and UI
tests, and writes a deterministic Demo Result PNG plus JSON metadata. The UI
path is `account.gate → explicit Demo sign-in → tab.create → create.map → demo.choose → demo.candidate → demo.start → Tracking
Method → Guide Only → Completion Review → Privacy Filter → Room Submit → Blind
Reveal → result.title`, with `privacy.preview` required before screenshot
evidence. A separate signed-out case proves the account gate blocks main content
and launch does not request location. A Rooms case proves seeded missions,
normalized canvas layers, logs, and reactions are rendered from repository data.

The 2026-08-04 recovery run passed 111 module/integration tests and four focused
UI scenarios with zero failures and zero skips. Machine-readable summaries and
the Demo screenshot manifest are stored under
`.notdone/proofs/SR-RECOVERY-T02/artifacts`.

The Import-first fixture covers read-only Health import, Guide Only fallback,
candidate selection/matching, malformed GPX rejection, duplicate import
protection, and explicit sanitized publication. Static policy scans reject
HealthKit write/session APIs and absolute-coordinate or raw HealthKit values at
the CloudKit boundary.

Exit codes: `0` PASS, `1` assertion/test/contract failure, `2` malformed input,
`3` unavailable local tool/runtime, `4` artifact write failure. Only an explicit
local Demo account is used; no real Apple account, network, location, CloudKit,
StoreKit transaction, or human approval is used.

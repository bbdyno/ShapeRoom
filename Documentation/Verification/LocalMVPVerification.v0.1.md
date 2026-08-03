# Local MVP automated verification v0.1

The verification entrypoint is `scripts/verification/verify_local_mvp.sh`.
It validates versioned fixtures and frozen privacy/paywall/accessibility static
contracts, resolves one simulator deterministically, runs integration and UI
tests, and writes a deterministic Demo Result PNG plus JSON metadata. The UI
path is `tab.create → demo.choose → demo.candidate → demo.start → demo.finish
→ result.title`, with `privacy.preview` required before screenshot evidence.

Exit codes: `0` PASS, `1` assertion/test/contract failure, `2` malformed input,
`3` unavailable local tool/runtime, `4` artifact write failure. No account,
network, location, CloudKit, StoreKit, or human approval is used.

# Offline Demo UI smoke scenario v1

The UI test launches the deterministic heart fixture with external services
disabled and drives the actual product vertical slice:

`account.gate → account.demo.signin → tab.create → create.map → Offline sample → demo.choose → demo.candidate → demo.start → Tracking Method → Guide Only → run.guide.map → Completion Review → Privacy Filter → Room Submit → Blind Reveal → result.title`

It asserts the result’s `privacy.preview` state before retaining a single
XCTest screenshot attachment. A clean install starts at the account gate; only
the explicit `-SRDemoAccount` launch flag exposes Demo sign-in. The separate
signed-out test proves that the main app is blocked and no launch-time location
prompt appears. The Demo path requests no network, CloudKit, StoreKit,
location, notification permission, or human evidence. Dotted identifiers are stable
automation contracts, not localized copy. `run.reveal-result` is the final
blind-reveal hand-off; localized button titles are never used by the test.

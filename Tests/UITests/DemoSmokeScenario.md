# Local-first UI smoke scenario v1

The current UI smoke is not an account or Demo fixture. It completes local
onboarding when needed, navigates the four persistent destinations using
`tab.create`, `tab.rooms`, `tab.results`, and `tab.me`, and exercises a local
Create → saved route → contextual Run → manual local Result path.

Rooms stay iCloud-only: its unavailable state offers a return to Create rather
than a local social replacement. The focused compile in this task does not run
XCUITest or create a screenshot; runtime screenshot evidence remains explicitly
pending for the final verifier.

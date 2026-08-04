# ShapeRoom Navigation and Screens v0.3

Status: `FROZEN_FOR_IMPLEMENTATION`  
Supersedes: `NavigationAndScreens.v0.2.md`

## Entry and onboarding

`Launch → local onboarding (first run only) → Create`

Onboarding is a short, resumable local sequence: welcome/value, nickname and
provided avatar style, local-vs-private-room privacy explanation, then optional
sample route. Skip completes onboarding and enters Create; it does not create a
cloud member or request location. The sample may continue through the Demo
route flow, but demo completion is never represented as an outdoor activity.

## Persistent destinations

| Order | Destination | Primary job | Required identifier |
| --- | --- | --- | --- |
| 01 | Create | Make and save a runnable shape route | `tab.create` |
| 02 | Rooms | Invite-only missions and normalized group canvas | `tab.rooms` |
| 03 | Results | Review local results and room recaps | `tab.results` |
| 04 | Me | Local profile, privacy, quota, purchases, settings | `tab.me` |

The dock uses product assets and a ShapeRoom surface adapter. Reselecting a tab
returns that destination to its root without discarding an in-progress route or
an active Run confirmation. Labels remain visible at all Dynamic Type sizes.

## In-flow routes

`Create → candidate list → route detail → tracking method → Run → completion
review → sanitized share choice → Result detail → Results`

Run is modal/full-screen product work, not a tab. A room challenge may launch
the same tracking flow. Ending or cancelling preserves a safe local draft and
returns focus to the prior meaningful screen. A successful Result detail offers
"View results"; it does not silently navigate to Rooms or show a paywall.

## Required screen inventory

| Area | Screens and states |
| --- | --- |
| Onboarding | welcome, local profile, avatar, privacy explanation, optional demo, resume/skip |
| Create | map home, template picker, sketch, text/initials, natural-language Pro input, image Pro input, region/distance preferences, generating, candidates, route detail, no-candidate, quota boundary, save/share |
| Run | tracking method, HealthKit primer, workout picker, Guide Only, import/file fallback, active/off-route/pause, completion review, sanitized-share preview, manual-completion local-only outcome |
| Rooms | empty, iCloud unavailable, invitation preview, create/join, room detail, challenge detail, submission state, blind reveal, recap, report/block confirmation |
| Results | empty, home timeline, Result detail, Recap detail, local-only manual result, normalized privacy explanation |
| Me | local profile, avatar/language/visibility, history link, privacy, quota, purchase, restore/manage subscription, AFTERPACE state, local deletion, onboarding replay, debug/demo tools |
| Shared | paywall, retry/error/offline/restricted, bottom sheet, map overlay, privacy label |

No screen may depend on a system account prompt at launch. Pro is only reached
from an explicit Pro-labelled action or an explained quota boundary; it is
forbidden in onboarding, received-route Follow, base room participation,
safety/privacy, and before the first successful result.

## Navigation tests

UI automation must prove first-launch local entry, no SIWA control, no location
alert, all four dock elements, in-flow Run, result/recap navigation, and the
iCloud-unavailable Rooms branch. Every required screen has a stable,
meaningful accessibility identifier; identifiers are test hooks, not user copy.

# ShapeRoom Navigation and Screens v0.2

Status: `IMPLEMENTATION_BASELINE`
Effective: 2026-08-04
Supersedes: `NavigationAndScreens.v0.1.md`

## Entry and account rule

A signed-out production launch shows the ShapeRoom account gate. It does not
enter Create, request location, seed rooms, or silently create a social member.
Sign in with Apple is the production member boundary. An explicit Demo account
is available only with `-SRDemoAccount`; it is never enabled by a normal build.

There is no mandatory onboarding carousel or pre-main walkthrough. Product
education is contextual: location is explained at the Current source, room
privacy is explained in Rooms, and normalized sharing is confirmed after a run.

## App chrome

After authentication, the root uses a ShapeRoom-owned custom four-destination dock:

| Destination | Product role | Owner |
| --- | --- | --- |
| Create / 01 | Map-first shape route creation | FeatureCreate |
| Run / 02 | Completion source, guidance and import | FeatureRun |
| Rooms / 03 | Invitation-only collective route log | FeatureRooms |
| You / 04 | Account, local history, quota and privacy | FeatureProfile |

The product does not expose stock `TabView`, segmented `Picker`, `List`, or
duplicate navigation-title chrome. Active Run, Result, and Pro are deliberate
full-screen experiences. Safety confirmation is rendered as an inline branded
card so the target member and consequence remain in context.

## Primary flows

### Route creation

`Account → Create map → Current/Search/Center/Pin → Shape input → Standard/Precision → Generate MapKit candidates → Select → Save → Run`

- Apple MapKit is the global/default map and road-routing provider.
- The map is the hero surface and generated routes remain visible as overlays.
- Current location requests When In Use permission only after the primer action.
- Search, map center, and dropped pin work without location authorization.
- CoreML/Vision, optional Foundation Models, and deterministic local adapters
  produce structured shape intent; MapKit owns road geometry.

### Explicit offline Demo

`Account gate → Use Demo account → Offline sample → Candidate → Guide Only → Normalized approval → Room submission → Result`

Demo uses meaningful seeded route and room repositories only when both demo
flags are present. Production accounts start empty. Demo does not request live
location, CloudKit, StoreKit, HealthKit, or external LLM service access.

### Collective log

`Rooms → invitation/create → mission route → completion → normalized layer → reaction → recap`

Rooms are invitation-only and use a stable account-scoped member identity.
Original GPS stays local. The shared canvas contains normalized geometry,
coarse completion state, member mark, and reactions; it has no public feed,
follower graph, live location, ranking, chat, or DM.

## Presentation states

- Create: map loading, current-location primer, search, center, pin, generating,
  candidates, selected, quota boundary, no candidate, offline sample, error.
- Run: no planned route, completion-method selection, permission/import
  fallback, multiple match, guiding, off-route, completion review, normalized
  share confirmation, room submission, result.
- Rooms: signed-in empty, explicit demo content, offline cache, iCloud
  unavailable, sign-in required, report/block confirmation, reminder outcome.
- Pro: Free/Pro comparison, StoreKit offers, purchasing, success, cancelled,
  pending, unavailable, and restore purchases.

## Modal priority

Only one blocking presentation is active. Priority is safety action, explicit
system permission, recoverable error, import/export picker, Pro, then contextual
education. No permission or Pro screen is shown on app launch.

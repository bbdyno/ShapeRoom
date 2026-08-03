# ShapeRoom Navigation and Screens v0.1

## Navigation model

After onboarding, the app uses one `TabView` with four stable destinations in this order:

| Tab | Root | Purpose | Feature owner |
| --- | --- | --- | --- |
| Create | Create home | Begin and refine a personal route project | FeatureCreate |
| Run | Run home | Follow a saved, received, or demo route | FeatureRun |
| Rooms | Rooms list | Join private challenges and review recaps | FeatureRooms |
| Me | Profile | History, quota, privacy, purchase, and export | FeatureProfile |

Each tab owns an independent `NavigationStack` and retains its path when another tab is selected. Reselecting the current tab pops to its root only after the user taps the already-selected tab again. Feature screens never replace the tab bar except during active Run, full-screen shape drawing, onboarding, or result celebration.

Global presentation rules:

- Sheets: bounded selection or explanation that returns to the same screen.
- Full-screen covers: onboarding, sketch canvas, active run, Demo Run, and result.
- Alerts/confirmation dialogs: irreversible or safety-relevant choices only.
- Paywall: sheet from an explicit Pro action; full-screen only after a clearly acknowledged quota boundary. Dismiss returns to the trigger.
- Deep links and capsules resolve to an import preview before any save, share, permission, or purchase action.

## Primary flows

### Onboarding

`Welcome → Draw a sample → Preview sample route → Demo success → Privacy summary → Create tab`

- Demo success is onboarding success. No paywall appears in this flow.
- The location primer is deferred until the first live route/run action that needs location.
- Notification permission is deferred until a user enables a room reminder.

### Personal creation

`Create home → Shape input → Region → Distance/preferences → Generate → Candidates → Route detail → Save → Run or Share`

- Back preserves the canonical shape and completed inputs.
- Standard produces one candidate; Pro-capable modes produce 3–5.
- Failed generation returns to the earliest adjustable cause with prior values retained.

### Core Demo Mode

`Create home → Demo fixture → Candidate → Route detail → Start Demo → Demo Run → Result`

- Runs without account, location, CloudKit, StoreKit, network, or external evidence.
- Uses deterministic fixture data and the same presentation states as live flow.
- `DEMO` remains visible on candidate, run, and result screens.

### Received route

`Capsule/import link → Import preview → Follow route → Run primer → Active run → Result`

- Follow and capsule receipt are unlimited and never gated by paywall.
- Invalid or corrupted capsules fail before save and reveal no payload detail.

### Room challenge

`Invite/import → Room preview → Join → Challenge detail → Follow/Guest Route Pass → Result → Blind reveal/Recap`

- Base participation is free and ungated.
- Before reveal, other members' normalized completions remain concealed.
- Member views contain no live location, public profile, follower, ranking, chat, or DM entry points.

## Screen inventory

The listed states are mandatory presentation variants. Shared definitions appear in `StateAccessibilityMotion.v0.1.md`.

| Area | Screen | Primary action | Required states |
| --- | --- | --- | --- |
| Onboarding | Welcome | Start | default, accessibility copy reflow |
| Onboarding | Sample shape | Draw/choose sample | empty, drawing, valid, invalid |
| Onboarding | Demo preview | Start Demo | ready, loading fixture, error |
| Onboarding | Demo success | Continue | success, Reduce Motion |
| Onboarding | Privacy summary | Continue | default |
| Create | Create home | Choose shape | content, quota summary, offline |
| Create | Template picker | Select template | loading, content, unavailable |
| Create | Sketch canvas | Use shape | empty, drawing, invalid, valid |
| Create | Pro input picker | Continue | locked, available, local-processing notice |
| Create | Region picker | Use this area | permission-primer, map loading, selected, denied, unavailable |
| Create | Distance/preferences | Generate routes | valid, invalid, quota boundary |
| Create | Generation progress | Cancel | loading, slow, cancelled, no-candidate, error |
| Create | Candidate list | Select route | content, one/multiple, no-candidate |
| Create | Route detail | Save route | ready, saving, saved, error, privacy info |
| Run | Run home | Select/continue route | empty, content, active-session recovery, offline |
| Run | Route source picker | Follow route | saved, received, room, Demo fixture |
| Run | Run primer | Start run | location primer, ready, denied, unavailable |
| Run | Active run | Pause | acquiring, active, off-route, paused, low-accuracy, ending |
| Run | Demo Run | Pause Demo | active, off-route fixture, paused, ending |
| Run | End confirmation | End run | confirmation |
| Result | Result summary | Save result | processing, success, partial, error |
| Result | Share result | Share normalized result | privacy preview, ready, sharing, shared, error |
| Rooms | Rooms list | Join/create room | loading, empty, content, offline, iCloud unavailable |
| Rooms | Invite preview | Join room | loading, valid, expired, full, blocked, error |
| Rooms | Room detail | Open challenge | content, offline cache, syncing, error |
| Rooms | Challenge detail | Follow route | upcoming, active, joined, completed, closed |
| Rooms | Blind reveal | Reveal/Wait | concealed, eligible, revealed |
| Rooms | Group recap | React | loading, content, no completions, offline |
| Rooms | Create room | Create | valid, quota boundary, creating, error |
| Rooms | Member actions | Report/Block | default, confirmation, submitted, error |
| Me | Profile | Open setting | signed-out/local, iCloud available/unavailable |
| Me | History | Open result | loading, empty, content, offline |
| Me | Plan and quota | View Pro | Free, Pro, entitlement unavailable |
| Me | Privacy | Review/export/delete local data | content, processing, success, error |
| Me | AFTERPACE export | Export | Pro-locked, ready, unavailable, error |
| Global | Paywall | Start purchase | offering, purchasing, success, cancelled, pending, unavailable, error |
| Global | Capsule import/export | Import/export | preview, processing, success, corrupted, unsupported version |

## Tab behavior and cross-feature routes

- Create `Run` action saves the candidate, switches to Run, and pushes Run primer. It does not duplicate route generation state in FeatureRun.
- A received capsule opens Import preview, then Run after validation.
- A room challenge opens FeatureRun with an opaque local route reference; completion returns to FeatureResult and then the originating room.
- Result sharing uses normalized output. AFTERPACE export is a separate explicit action in Result or Me.
- Global purchase success dismisses paywall and re-evaluates the original capability without auto-starting generation, room creation, or export.

## Back, cancellation, and restoration

- Interactive dismissal is disabled only while a local write or purchase transaction is committing; provide a visible cancel/retry path.
- Cancelling generation retains shape and configuration. Cancelling a run retains the prior saved route.
- An interrupted live run appears as recovery content on Run home. Demo sessions do not restore after process termination.
- Tab paths, draft shape reference, selected candidate reference, and pending import reference may restore. Raw GPS, account tokens, and purchase payloads never become navigation state.

## Modal priority

Only one blocking presentation is shown. Priority is: safety confirmation, system permission, recoverable error, import preview, paywall, educational hint. Lower-priority presentations wait or are discarded if their trigger is no longer relevant.

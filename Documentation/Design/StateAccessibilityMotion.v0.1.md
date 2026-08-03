# ShapeRoom State, Accessibility, and Motion v0.1

## Shared state model

Every async screen resolves to one explicit presentation state:

| State | Presentation | Required action |
| --- | --- | --- |
| `idle` | Existing context, no progress indicator | Contextual primary action |
| `loading` | Preserve layout; show labeled progress after 300 ms | Cancel only when operation is cancellable |
| `content` | Current data and last-sync metadata where relevant | Screen primary action |
| `empty` | Reason plus one constructive action | Create, import, or join |
| `offline` | Cached/local content, offline badge, unavailable actions explained | Retry or continue locally |
| `restricted` | Permission, entitlement, quota, or capability reason | Open Settings, view free option, or explicit Pro action |
| `error` | Plain-language failure, retained-data statement, retry path | Retry or safe fallback |
| `success` | Concise confirmation and resulting object | Continue/share/view |

Rules:

- Do not replace existing content with a full-screen spinner during refresh.
- Loading longer than 8 seconds becomes a `slow` message with cancel/retry guidance; it is not declared failed solely by time.
- Retry is idempotent from the user's perspective. Duplicate room completion and purchase callbacks show the existing result.
- Error copy never contains raw coordinates, capsule bytes, account identifiers, CloudKit record names, or purchase payloads.
- Offline, permission denied, iCloud unavailable, StoreKit unavailable, and invalid data are distinct states.

## Critical state transitions

### Route creation

`draft → valid shape → configured → generating → candidates → selected → saved`

- Invalid shape: explain point/stroke issue without silently repairing the canonical value.
- No candidate: preserve draft; offer change area, distance, or simplify shape.
- Cancelled generation: return to configured state.
- Quota reached: explain remaining free capabilities before presenting an optional paywall.

### Run

`preparing → acquiring location → active ↔ paused → ending → processing → result`

- Location denied/unavailable prevents a live start but retains Demo Mode.
- Low accuracy is a warning, not a hidden pause.
- Off-route provides text, haptic where available, and a visible connector; it does not claim danger or auto-change the planned route.
- Interruption preserves a recoverable local session; the app never suggests that a background recording is active when it is not.

### Room

`invite preview → joined → challenge active → completed → concealed/eligible → revealed → recap`

- Full, expired, blocked, corrupted, and iCloud-unavailable invitations have distinct copy.
- Blind reveal hides other normalized results, not a user's own completion or safety controls.
- Sync conflicts keep the local completion visible as pending and avoid duplicate celebration.

### Purchase

`offering → purchasing → success | cancelled | pending | unavailable | error`

- Cancellation returns silently to the trigger with no error styling.
- Pending explains that access will update when confirmed.
- Success re-evaluates capability; it never auto-submits the original irreversible action.

## Paywall timing contract

A paywall may appear only after the user explicitly selects a Pro-labeled capability or confirms a quota boundary:

- Precision/Balanced/Pro Labs generation, multiple candidates, advanced Canvas Finder/refinement, Fork.
- Room creation beyond the Free active-room limit or Pro scheduling/recurrence.
- AFTERPACE export or advanced recap.

A paywall must not appear:

- at first launch or before onboarding Demo success;
- before following a received route or accepting a valid capsule;
- before joining or participating in a base room challenge;
- before the first successful result;
- for safety, privacy, result sharing, or Guest Route Pass participation.

The trigger screen shows `PRO`, the Free alternative, and current quota before navigation to paywall. No countdown, fake scarcity, preselected annual plan, or disabled dismiss control.

## Privacy interaction contract

- **Permission primer:** why location is needed, whether it is foreground/background, and a `Not now` path before the system prompt.
- **Run status:** recording indicator plus `Original GPS stays on this iPhone`.
- **Share preview:** normalized thumbnail and explicit excluded-data summary before sharing.
- **Room state:** no live map of members; show completion status only.
- **Image/language input:** local-processing capability statement and deletion path; no claim that unsupported adapters are active.
- **Export:** destination, fields, and local-only source disclosed before confirmation.
- Privacy labels are persistent at the moment of consequence and never buried in a generic terms screen.

## Dynamic Type and layout

- Support all content size categories through accessibility sizes without app-defined caps.
- At accessibility sizes: horizontal metric/card/control groups become vertical; leading/trailing actions move below content; tab labels remain system-managed; sheets allow scrolling.
- Primary content is not truncated. Secondary metadata may wrap; only opaque identifiers may use middle truncation.
- Fixed-height components are limited to decorative thumbnails and map regions. Text containers use minimum height.
- Large running metrics remain at least `.title3` semantics after reflow and never overlap the map controls.
- Respect Bold Text, Button Shapes, Increased Contrast, Reduce Transparency, Differentiate Without Color, Smart Invert, and grayscale.

## VoiceOver contract

- Reading order follows visual task order: title, state, core content, primary action, secondary actions.
- Route previews expose a summary such as `Heart route, 4.8 kilometers, shape score 82 out of 100`; individual route vertices are not accessibility elements.
- Run metrics combine label and localized value: `Distance, 2.4 kilometers`. Update announcements at meaningful milestones only, never every GPS sample or second.
- Selected chips and candidates use the selected trait and include their comparison value.
- Buttons name outcomes, not icons: `Center map on my location`, not `Location button`.
- Badges are included in the adjacent object's label. Do not make decorative badges separately focusable.
- Errors receive focus after presentation; retry follows the message in reading order.
- Canvas drawing provides template alternatives and a nonvisual summary of stroke/point validity. Drawing is not the only way to complete onboarding.
- Room avatars expose a member-provided name/initials and completion state, never inferred identity.

## Switch Control, keyboard, and touch

- All interactive targets are at least 44 × 44 pt and have deterministic focus order.
- Do not require multi-touch, drag, precise path drawing, shake, long press, or timed response for any essential flow.
- Drag refinements expose stepper/button alternatives.
- Hardware keyboard supports default activation, cancel, tab traversal, and visible focus where SwiftUI provides it.
- Haptics supplement visible and spoken state; they never carry unique information.

## Motion

| Interaction | Standard motion | Reduce Motion |
| --- | --- | --- |
| Shape completion | Reveal stroke along geometry, 0.65 s | Show complete stroke with 0.15 s fade |
| Candidate selection | Border/ink change, short 0.18 s scale to 1.01 | Border/ink change only |
| Map camera | Ease to route bounds, 0.45 s | Immediate camera update |
| Run progress | Update visited stroke along actual path | Same state without interpolation |
| Off-route | One warning pulse plus haptic | Static warning plus optional haptic |
| Result | One route pulse and score count, max 0.8 s | Static result with 0.15 s fade |
| Sheet/card change | 0.28 s system transition | 0.15 s crossfade |

- No parallax, auto-looping route animation, flashing, or celebratory particles.
- Avoid motion coupled directly to high-frequency location updates.
- Motion never delays interaction or proof of completion.
- Use system transition behavior where it already respects accessibility settings.

## Demo Mode contract

Demo Mode is the deterministic, simulator-safe product proof path.

- Entry: onboarding sample, Create home fixture action, or Run source picker.
- Dependencies: bundled fixture only; no account, CloudKit, StoreKit, location, network, notifications, or signing configuration.
- Required path: `Create → deterministic candidate → route detail → Demo Run → Result`.
- Required visible state: persistent `DEMO` badge and copy that no activity is being recorded.
- Playback controls: start, pause/resume, end, and one deterministic off-route example. Playback can be completed with VoiceOver and Switch Control.
- The fixture produces the same result every run and shares only normalized mock data.
- Demo Mode never consumes quota, persists raw GPS, posts a room completion, triggers a paywall, or claims an outdoor workout.
- Reduce Motion advances the simulated position discretely and omits camera travel and score counting.

## Localization and formatting

- All product strings are localizable for Korean and English; avoid concatenated sentences.
- Layout tolerates at least 40% text expansion and mixed metric/localized units.
- Use locale-aware date, duration, distance, number, and list formatting.
- VoiceOver values expand units and abbreviations. `PRO` and `DEMO` receive localized spoken labels.

## Automated acceptance checklist

- Accessibility identifiers exist for the four tabs, core Demo controls, result, paywall dismiss, privacy preview, and retry actions.
- UI tests can reach the result through Demo Mode without permissions or network.
- Snapshot/layout tests cover default and an accessibility Dynamic Type size in light/dark mode.
- Component tests cover enabled, disabled, loading, error, selected, Increased Contrast, and Reduce Motion variants.
- Static checks find no paywall route in onboarding, received Follow, base room participation, or pre-first-success Demo flow.
- No human verification is required for this design task; later external Apple/account evidence remains outside this contract.

# ShapeRoom UX Principles v0.1

## Product promise

ShapeRoom turns a simple shape into a runnable route and lets a private group enjoy the result without exposing original GPS data. The shortest successful path is:

`Create shape → choose route → Demo Run → Result`

The product is iPhone-first, bilingual-ready (Korean and English), and built for glanceable use outdoors. "ShapeRoom" is a project name, not a final brand.

## Principles

### 1. Draw first, configure second

- The first Create surface leads with templates and one-line sketching.
- Region, distance, and route preference are progressive steps after a shape exists.
- Natural-language, image, multiline, and advanced Canvas Finder inputs are visibly Pro, never disguised as errors.
- A user can backtrack without losing the current canonical shape or selected region.

### 2. Make feasibility honest

- Preview the normalized shape separately from the geographic route.
- Label every route candidate with distance, expected duration, shape score, and a plain-language trade-off.
- If no safe candidate exists, say so and offer region, distance, or shape simplification. Never silently repair input or imply guaranteed safety.
- Standard and Precision are capability labels, not quality promises.

### 3. Keep the run calm and glanceable

- During a run, the map and next action dominate. Show elapsed time, distance, and off-route state with large, high-contrast text.
- One primary control is visible at a time. Destructive controls require confirmation but remain reachable.
- Never use color or motion alone for navigation, off-route, completion, or recording state.
- Demo Mode uses the same UI states as a live run but is unmistakably labeled `Demo` and never requests location permission.

### 4. Privacy is visible at the decision

- Explain location use before the system permission prompt.
- Mark original GPS as `Only on this iPhone` wherever recording, sharing, or room completion is configured.
- Before export or room posting, summarize that the shared artifact is a normalized path, not a geographic trace.
- Never expose raw coordinates, unredacted intent, credentials, live location, or original route imagery in social UI.

### 5. Social stays small and purposeful

- Rooms are invitation-only and capped at 12 members.
- The social hierarchy is `challenge → participation → result → recap`, not feeds or popularity.
- Use emoji reactions and one-line completion messages only. Do not introduce chat, DMs, follower counts, public search, rankings, or live location.
- Blind reveal conceals other completions until the configured reveal condition; it never conceals safety or privacy controls.

### 6. Earn the upgrade moment

- Never show a paywall at first launch, before onboarding success, before a received-route Follow, before base room participation, or before the first successful result.
- A paywall follows an explicit Pro action or a clearly explained quota boundary. The user first sees what remains available for free.
- Dismiss preserves the current work and returns to the triggering context.
- Safety, privacy, received capsules, result sharing, and base participation are never visually presented as Pro-only.

### 7. Every state has a next step

- Loading explains what is happening and preserves context.
- Empty states teach one action; they do not mimic failures.
- Errors state what was retained, what failed, and the next safe action.
- Offline and iCloud-unavailable states keep local creation and Demo Mode usable.
- Success confirmation is brief, reversible when practical, and never blocks the next task.

### 8. Accessible by construction

- Support Dynamic Type without a size ceiling; reflow before truncation.
- Give every control a concise VoiceOver label, value, and hint where the consequence is not obvious.
- Maintain a 44 × 44 pt minimum hit area and non-color status cues.
- Reduce Motion substitutes fades or static state changes for path drawing, map travel, counters, and celebration.

## Information hierarchy

1. **Current task:** create, follow, join, or review.
2. **Primary decision:** the single action that advances that task.
3. **Safety and privacy:** contextual labels immediately before permission, recording, sharing, or export.
4. **Progress and limits:** route feasibility, run state, challenge state, and quota.
5. **Secondary detail:** scores, refinements, member reactions, and advanced settings.

## Copy contract

- Use short verbs for actions: `Create route`, `Start Demo`, `Follow route`, `Join challenge`, `Share result`.
- Use nouns for destinations: `Create`, `Run`, `Rooms`, `Me`.
- Name the consequence in destructive confirmations: `End this run? Your recorded route will stay on this iPhone.`
- Avoid competitive or surveillance language. Say `shape score`, not `rank`; say `members completed`, not `leaderboard`.
- Errors do not blame the user and never include sensitive route, location, account, or purchase payloads.

## Implementation boundary

These principles freeze presentation behavior; they do not change the product, Domain, or ownership contracts. DesignSystem implements tokens and reusable presentation components. Feature modules own their screen composition. Domain owns normalized values, RouteCore owns local planning, and geographic paths remain local.

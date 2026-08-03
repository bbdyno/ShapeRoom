# ShapeRoom PRD v0.1

## Product statement

ShapeRoom is an iPhone-first GPS-art running app. A person selects or draws a
shape, receives deterministic runnable route candidates, follows a route alone
or in a private room, and completes a result without exposing original GPS by
default.

## Target job and success path

**Job:** “Make a run feel creative and shareable with people I already trust,
without turning my location history into public content.”

`Choose/draw → confirm ShapeSpec → review candidate → follow/run or Demo →
complete → normalized recap/share → optional room reaction`

The app launches to Create, Run, Rooms, and Me. Onboarding explains the local
GPS default and leaves location permission until a live route/run action needs
it. Demo Mode uses deterministic fixtures and never requests location.

## MVP requirements

| Area | Required behavior |
| --- | --- |
| Create | Accept template/drawing intent, produce a versioned canonical ShapeSpec, expose Standard candidate/revision limits, and show deterministic fallback. |
| Route | Present feasibility, a normalized capsule plus optional explicitly shared privacy-masked planned-course geometry, one Free candidate or 3–5 eligible Pro candidates, and a Follow action. |
| Run | Support an understandable active/completed/recovery state; original GPS stays local by default. |
| Rooms | Invite/import a private room, join, follow a received capsule, complete a weekly/weekend challenge, and view blind reveal/normalized recap. |
| Result | Show personal result, optional one-line completion message, emoji reactions, and safe result sharing. |
| Me | Show quota, privacy controls, plan state, and Pro AFTERPACE export boundary. |

## Explicit non-requirements

- No public search, feed, follower counts, popularity ranking, chat, DMs,
  live location, or member live map.
- No custom server, Firebase, analytics credential, or direct third-party social
  graph. Remote persistence is CloudKit private/shared databases and CKShare.
- No recorded workout GPS in room content, recap, capsule, or AFTERPACE export
  contract. Planned route geometry is a distinct pre-run value and may be
  shared only through the explicit same-course Follow envelope.

## Acceptance boundaries

- Every shape input becomes a versioned canonical ShapeSpec.
- Same-course Follow requires a valid planned-course payload; normalized-only
  capsules remain valid for remix and same-shape-different-city generation.
- Received-route Follow, base room participation, first successful result,
  safety, and privacy never require Pro or a pre-onboarding paywall.
- Network/CloudKit/permission failure leaves local, cached, or Demo alternatives
  clear and does not fabricate a synchronized result.

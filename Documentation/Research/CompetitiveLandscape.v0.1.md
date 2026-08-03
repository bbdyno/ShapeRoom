# Competitive landscape v0.1

## Category reading

| Reference | Strength observed from source | Deliberate ShapeRoom response |
| --- | --- | --- |
| SetLog | GPS art makes activity traces expressive. | Start with a canonical shape, then make the route runnable, versioned, and shareable without original GPS. |
| ArtTrails | Creative route art is understandable as an activity outcome. | Focus on running completion and a small private room, not broad multi-activity publishing. |
| Strava | Route creation sits near a broad social activity graph. | Keep route review, but reject public discovery, follower metrics, rankings, feed, chat, and live member location. |
| komoot | Sport-aware route planning and review are core planning expectations. | Use deterministic route candidates and a visible feasibility/fallback state for running. |

## SetLog gap and ShapeRoom position

The product opportunity is not "more GPS art." ShapeRoom connects a chosen or
drawn shape to a deterministic runnable route, a compact invitation-only room
challenge, and a normalized recap. The gap is therefore a private completion
loop: intent → runnable route → follow → result → lightweight room response.

ShapeRoom is differentiated by these boundaries:

- The shareable artifact is a versioned normalized `ShapeSpec`/route capsule;
  original GPS remains local by default.
- Rooms are invite-only and limited to 12 members; a room is a challenge space,
  not a public community surface.
- Foundation Models may turn intent into a shape request only. They never make
  raw GPS coordinates, and deterministic fallback remains available.
- Completion is useful without an audience: solo result sharing, received-route
  Follow, and private recap all work without public discovery.

## Product risks to avoid

- Do not imitate public route discovery, heatmaps, follower counts, leaderboards,
  group chat, DMs, or live location.
- Do not promise map safety, exact traffic conditions, or universal route
  feasibility; represent feasibility and recovery states explicitly.
- Do not turn privacy into a paid capability. Both Free and Pro get the same
  safety and privacy posture.

See [SourceLog](SourceLog.md) for the fixed four-source evidence set.

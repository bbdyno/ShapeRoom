# ShapeRoom visual reference audit v0.1

Status: `IMPLEMENTATION_BASELINE`
Effective: 2026-08-04

## Sources inspected

- [AllTrails App Store](https://apps.apple.com/us/app/alltrails-hike-bike-run/id405075943) and [AllTrails brand work](https://redantler.com/work/all-trails): map-first discovery, route geometry as the dominant visual, restrained route metadata, and green as an action/navigation cue.
- [Strava App Store](https://apps.apple.com/us/app/strava-run-bike-walk/id426826309): route artwork paired with concise distance/time metrics and lightweight social reactions.
- [Runna App Store](https://apps.apple.com/us/app/runna-running-plans-coach/id1594204443) and [Runna](https://www.runna.com/): one obvious next action, progressive disclosure, and premium content cards without dashboard clutter.
- [Setlog App Store](https://apps.apple.com/kr/app/setlog/id6587576438): small-group, same-day collective logs, short contributions, invitation-led participation, and reactions rather than a public follower feed.
- [ArtTrails App Store](https://apps.apple.com/us/app/arttrails/id6738837324): user-drawn shapes snapped to real roads and presented directly on the map.
- [Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/): native map and authentication capabilities remain platform-correct while the product chrome, hierarchy, cards, actions, and navigation are ShapeRoom-owned.

## What ShapeRoom adopts

1. The map is the Create surface, not a 220-point preview inside a settings form.
2. The current primary action stays visible and changes with the creation state: generate, choose, save, or retry.
3. Location source, shape, and mode are custom chips/cards. No segmented picker, stock list, or stock tab bar defines the visual identity.
4. A generated route is the hero artwork. Candidate metrics are supporting information.
5. Rooms are invitation-only group canvases: short normalized route logs, member marks, and emoji reactions. They are not a public feed, chat, ranking, or live-location surface.
6. Account entry is a deliberate product gate. The deterministic Demo account exists only behind an explicit launch flag.

## ShapeRoom-owned visual language

- Warm canvas `#F4F0E6` avoids the generic white fitness-dashboard look.
- Deep route ink `#163F31` anchors primary actions and planned routes.
- Electric path lime `#9EE85F` distinguishes candidates and map interaction.
- Social coral `#F06452` marks completed/visited contributions and reactions.
- Dark mode uses near-black forest `#0C1410`, not pure black, with path lime `#A6EF72`.
- Cards use continuous geometry, a quiet one-pixel boundary, and shallow elevation. The design avoids blur-heavy material stacks and arbitrary direct colors.

## Rejected patterns

- duplicate large navigation titles;
- `TabView`/segmented `Picker`/`List` as visible product chrome;
- permission prompts on launch;
- placeholder maps in production;
- seeded rooms in production accounts;
- multiple equally prominent calls to action in one viewport;
- hiding route generation below the first screen.

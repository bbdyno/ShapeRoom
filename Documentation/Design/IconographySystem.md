# ShapeRoom Iconography System

Status: `FROZEN_FOR_IMPLEMENTATION`

## Style

Icons are original, friendly, slightly expressive marks: rounded but not
geometric-only, with deliberate interior details and recognisable silhouettes.
They must read at 16, 20, 24, and 28 pt; touch targets remain 44 pt or larger.
They are neither raw SF Symbols nor one-stroke line approximations.

## Required production manifest

The asset catalogue must contain real light/dark reviewed assets for:

```text
sr_tab_create, sr_tab_rooms, sr_tab_results, sr_tab_me
sr_route_create, sr_route_candidate, sr_route_map, sr_route_pin, sr_route_distance, sr_route_precision
sr_room, sr_invite, sr_member, sr_challenge, sr_reveal, sr_reaction, sr_recap
sr_privacy_local, sr_privacy_masked, sr_share, sr_result, sr_completion
sr_pro, sr_quota, sr_import, sr_export, sr_retry, sr_offline, sr_warning, sr_success
sr_shape_heart, sr_shape_star, sr_shape_dog, sr_shape_cat, sr_shape_fish, sr_shape_initials
```

Each manifest row records asset identifier, use, appearance variants, source
file hash, designer/generator provenance, licence, and VoiceOver ownership. A
missing asset, an empty imageset, or an SF Symbol named as a custom asset fails
the static asset audit.

## Accessibility and implementation

Decorative icons are hidden from accessibility. Meaningful icons inherit a
nearby outcome label; an icon-only control supplies an explicit label, value,
and hint. `SRIconName` is the only primary product icon API. System symbols are
restricted to platform-owned affordances outside ShapeRoom product chrome.

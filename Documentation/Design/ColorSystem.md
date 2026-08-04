# ShapeRoom Color System

Status: `FROZEN_FOR_IMPLEMENTATION`

## Palette roles

- **Warm canvas:** soft paper/sand neutral for app background and empty-state calm.
- **Forest route ink:** primary actions and selected planned geometry.
- **Electric leaf/lime:** route exploration, candidate emphasis, and playful energy.
- **Social coral:** completed/reveal/reaction moments, never a ranking signal.
- **Cool information blue:** neutral assistance and capability information.
- **Privacy green:** protective local/normalized sharing explanation, not success.
- **Semantic success/warning/critical:** reserved for explicit state with icon and copy.

Light mode is bright and warm; dark mode is forest-night with sufficient tonal
separation. Every visual value maps to the semantic tokens in
`DesignTokens.v0.2.md`; neither hex values nor alpha values may appear in
feature code. Challenge, quota, locked, reveal, and completion each have a
text/icon/pattern companion so their meaning survives grayscale and colour
blindness.

## Surface rules

Opaque cards are the legibility baseline. Liquid/glass surfaces are allowed only
through the navigation adapter and only where their sampled background preserves
text and icon contrast. Map controls and privacy copy use deterministic opaque
fallback surfaces whenever Reduce Transparency or contrast conditions require it.

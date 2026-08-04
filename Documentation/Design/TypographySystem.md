# ShapeRoom Typography System

Status: `FROZEN_FOR_IMPLEMENTATION`

## Roles

| Role | Purpose | Behaviour |
| --- | --- | --- |
| Display | onboarding, result, recap statement | expressive font slot with semantic scaling |
| Title | screen/section decisions | readable, strong hierarchy |
| Body | explanation and list content | highest Korean/English legibility |
| Metric | distance, duration, shape score | semantic style with monospaced digits |
| Button | concise action labels | never all-caps by default |
| Badge | short status only | paired with adjacent readable context |

`SRTypographyResolver` chooses a licensed registered face for display/body only
when available; otherwise it uses the documented system fallback while retaining
the same semantic Dynamic Type role. A custom display face may not silently
substitute for body text. Korean and Latin glyph coverage, numerals, punctuation,
Bold Text, and accessibility sizes are release gates.

Typography uses sentence case; only short `PRO`/`DEMO` badges may be uppercase.
Text reflows before truncation. Opaque identifiers may middle-truncate, but
descriptions, privacy consequences, and primary actions never do.

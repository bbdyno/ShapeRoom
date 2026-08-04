# ShapeRoom Font Strategy

Status: `FROZEN_FOR_IMPLEMENTATION`

## Slots before files

ShapeRoom defines a **display** slot and a **body** slot. The body slot must be
highly readable across Korean and Latin scripts; the display slot may add warmth
to onboarding, results, badges, and recap headings. Metrics retain tabular /
monospaced digits. Semantic system fonts are the required fallback.

## Legal integration gate

A font may be bundled only after all of the following are committed together:

1. original font file under `App/Resources/Fonts/`;
2. its complete licence text and source/provenance record;
3. a verified licence allowing iOS app embedding and the intended distribution;
4. exact postscript family/style names and `UIAppFonts` registration;
5. automated registration/fallback test and Korean/English visual proof.

No automatic download, inferred licence, or substituted binary is permitted.
Until this gate is met, `SRTypographyResolver` uses its semantic system fallback
and final reporting must say `LOCAL_MVP_COMPLETE_AWAITING_EXTERNAL_ASSETS`.

## Fallback

Fallback preserves Dynamic Type role, weight intent, numeral behaviour, line
spacing, and layout. It must not produce clipped Korean, unsupported emoji, or
meaning-changing truncation. A missing display font never makes body copy
illegible or changes the product's accessibility contract.

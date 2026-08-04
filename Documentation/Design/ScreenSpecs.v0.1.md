# ShapeRoom Screen Specifications v0.1

Status: `FROZEN_FOR_IMPLEMENTATION`

## Onboarding

Warm route artwork, concise value proposition, local profile setup, and a clear
Skip path. It states that personal routes stay local and private rooms need
iCloud only when chosen. It has no SIWA, purchase, location request, or
permission prompt.

## Create

Map-first canvas with custom Create icon, shape input, location-source chips,
visible local privacy label, candidate comparison, and a single state-dependent
primary action. Search, map centre, and pin remain usable without location.

## Rooms

Invitation-led cards and coordinate-free group canvas. The unavailable state
explains iCloud requirement with Retry and Create/Results continuation; it does
not display an authentication gate. Challenge, reveal, report, and block retain
explicit member/consequence context.

## Results

Results Home shows local chronological result cards and room recaps without a
public ranking. Result Detail highlights route artwork, useful distance/time,
completion state, and normalized-share disclosure. Recap Detail is a
coordinate-free collective composition with reveal state and no live members.

## Me and shared surfaces

Me owns local nickname/avatar/language/visibility, quota, privacy, subscription
management, local history, local deletion, and onboarding replay. Paywall uses
clear comparison and custom assets. Every screen has loading, empty, offline,
restricted, error, and success treatment where applicable, one primary action,
and the shared ShapeRoom chrome.

## Verification matrix

For each screen, test light/dark, default/AX Dynamic Type, VoiceOver label
semantics, 44 pt actions, reduced motion, opaque fallback, Korean/English text,
and the relevant empty/error/retry branch. For screens containing map or route
art, separately assert visual rendering and accessibility summary.

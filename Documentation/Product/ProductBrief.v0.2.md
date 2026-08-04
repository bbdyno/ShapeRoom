# ShapeRoom Product Brief v0.2

Status: `FROZEN`
Parent goal: `SR-REBUILD-003`
Effective: 2026-08-06

## Product

ShapeRoom is an iPhone-first GPS-art running app. A person chooses or describes a
shape, creates a runnable course near a chosen region, records the activity with
their preferred workout app, imports it read-only, and publishes a sanitized
result to a small private room. Room members can run the same shape in different
cities, conceal submissions through Blind Reveal, react, and make a recap.

AFTERPACE is a separate editing app. ShapeRoom owns only a versioned, privacy-
safe export bridge and never modifies AFTERPACE in this repository.

## Primary people and jobs

- **Local creator:** make a playful route without creating an account.
- **Trusted group member:** join a private iCloud room and participate without
  exposing raw location history.
- **Room host:** create time-bounded shape challenges, optionally provide Guest
  Route Pass access, reveal results, and recap participation.
- **Pro creator:** use precision, richer inputs/editing, more rooms, scheduling,
  advanced recap, and AFTERPACE export.

Core job: “Turn a shape into a route I can actually run, then share the art—not
my raw location history—with people I trust.”

## Experience principles

1. Local first: onboarding and personal creation never require authentication.
2. Shape first: choose/draw/type before route configuration.
3. Feasibility is honest: no candidate is a valid, recoverable product state.
4. Import first: ShapeRoom does not replace the user's workout recorder.
5. Privacy at consequence: explain and preview before location, import, room
   submission, capsule sharing, or export.
6. Small social: challenges, participation, reveal, reactions, and recaps—not a
   public network.
7. Earn the upgrade: paywalls follow explicit Pro intent or explained quota.
8. Designed product: custom brand, typography, icons, and navigation are part of
   completion rather than post-MVP polish.

## MVP outcome

A successful local/social/monetization MVP proves these connected paths:

- `Onboarding → Create → candidates → save → tracking method → completion
  review → sanitized result → Results`;
- `Room invite/create → challenge → approved submission → Blind Reveal →
  reaction → recap`;
- `Free boundary → optional paywall → StoreKit result/restore → capability
  re-evaluation`.

MapKit, local intelligence, read-only HealthKit, CloudKit/CKShare, StoreKit 2,
mock repositories, and iCloud-unavailable behavior must be real boundaries—not
screens backed only by hard-coded samples.

## Explicit exclusions

- Custom backend, custom auth, mandatory Sign in with Apple, Firebase, or
  Supabase.
- HealthKit write/session behavior or central raw workout storage.
- Public search/feed/followers/leaderboard, DM, free-form chat, photo posts, or
  live member location.
- Advertising, lifetime purchase, course packs, Creator tier, or combined
  AFTERPACE subscription at launch.
- Guaranteed route safety, feasibility, or AI availability.

## Product success signals

Privacy-safe analytics should measure onboarding completion, valid project
creation, candidate selection, completion-review reach, sanitized publication,
room invite acceptance, challenge participation/reveal, recap viewing, quota
boundaries, purchase/restore outcomes, and recoverable failure rates. No event
contains coordinates, route geometry, raw prompts/images, health values,
CloudKit record names, or personal identifiers.

Normative policy lives in `ProductBaseline.v0.5.md`, `DomainContract.v0.2.md`,
`Ownership.v0.4.md`, `RoomMechanics.v0.2.md`, and `Monetization.v0.3.md`.

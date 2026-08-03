# ShapeRoom Product Baseline v0.1

## Product boundary

ShapeRoom is an iPhone-first GPS-art running app. A user chooses or draws a shape, generates a deterministic runnable route, follows it in a private room challenge, and completes a result. AFTERPACE remains a separate app; this repository only defines an export payload.

## Fixed social rules

- Invitation-only rooms, maximum 12 members.
- No public search, follower counts, popularity rankings, chat, DMs, or live location sharing.
- Emoji reactions and a one-line completion message are allowed.
- Rooms support weekly/weekend challenges, blind reveal, and normalized-path recap.

## Free and Pro

- Free: 4 Standard personal route projects/month, 3 refinements/project, one candidate, one active room created, unlimited received-route Follow, room participation, capsule receipt, and result sharing.
- Pro: 30 Precision and 60 Standard projects/month, 3–5 candidates, expanded Canvas Finder/refinement, Fork, up to 10 active rooms, advanced recap, and AFTERPACE export.
- Safety and privacy are identical across tiers. No paywall before onboarding success, received-route Follow, base room participation, or the first successful result.

## Technical boundary

- iOS 18.0, SwiftUI, Swift Concurrency, MapKit, CoreLocation, StoreKit 2, CloudKit/CKShare, Core ML/Vision adapters, OSLog, and Tuist.
- No custom server. Remote persistence uses CloudKit private/shared databases with the smallest necessary public surface.
- Original GPS stays local by default. Rooms share a normalized path.
- Every shape input becomes a versioned canonical `ShapeSpec`.
- Foundation Models may create intent only and never raw GPS coordinates; deterministic fallback is mandatory.
- A future custom server, if separately approved, belongs in a separate repository behind a versioned adapter.


# SR-DESIGN-SYSTEM-T02 — Rebuild Design System, Owned Assets, and Adaptive Chrome ExecPlan

Status: `READY_AFTER_CONTRACT_AND_RESOURCE_GATE`
Parent goal: `SR-REBUILD-003`
Worker: `DESIGN_SYSTEM_WORKER` (`gpt-5.6-terra`, `xhigh`)
Independent verifier: `INTEGRATION_VERIFIER` (`gpt-5.6-sol`, `xhigh`, read-only)
Human verification: `false`

## 1. Goal

Replace the historical G0 DesignSystem presentation layer with the frozen
rebuild design system: semantic tokens, registered and legally bundleable
Korean/English fonts, real original icon resources, reusable components, and
the four-destination ShapeRoom chrome. The implementation must make every
supported surface deliberate in light/dark, Dynamic Type, VoiceOver, Reduce
Motion, Reduce Transparency, and Increased Contrast without owning feature
state, navigation decisions, CloudKit, routing, or purchases.

## 2. User-visible outcome

The app can present a warm, original ShapeRoom interface whose product-owned
icons and typography are real bundled assets. `Create`, `Rooms`, `Results`,
and `Me` use one accessible custom dock with visible labels and equal targets.
On iOS 26+ it uses restrained Liquid Glass only when transparency and contrast
permit it; iOS 18–25 uses a crafted tonal capsule, while accessibility settings
choose intentional opaque/high-contrast surfaces without changing hierarchy or
tab meaning. Missing/unregistered assets retain safe system-font readability but
make the design completion gate fail rather than falsely claim a custom font.

## 3. Non-goals

- No `App/**` Swift, feature, Domain, route, map, CloudKit, RoomData, StoreKit,
  member, entitlement, localization-catalog, manifest, entitlement, or project
  generation edit. In particular, this task does not change `App/RootView.swift`
  from its historical Create/Run/Rooms/Profile composition; the iOS-app task
  must adopt the new four-destination dock API.
- No stock `TabView`/stock navigation bar as product chrome, no final
  `Image(systemName:)`, `Label(systemImage:)`, SF Symbol alias, or primitive
  shape substitute for ShapeRoom tab/navigation/route/room/result/privacy/Pro
  or primary-action icons. Platform-owned diagnostics are out of scope here.
- No copied trade dress, third-party brand cue, stock athlete/media asset,
  automatic font download, inferred font licence, unrecorded font substitution,
  external image asset, live service call, or custom server.
- No assertion that a simulator proves a physical iOS 26 Liquid Glass rendering
  or a legal conclusion beyond the recorded upstream licence and provenance.

## 4. Common S0 context and task-owned T0/T1 manifest semantics

Start only after `SR-RB-CONTRACT-T01` passes and ROOT records shared context
`S0`, as required by `SR-REBUILD-003`. `S0` is context, not a task-exclusive
commit: it records the observed `HEAD`, complete NUL-delimited porcelain status,
sorted repository source manifest, hashes of observed tracked diffs and
untracked source files, and SHA-256 values for this plan, its task JSON,
`.codex/config.toml`, `terra-plan-author.toml`, `design-system-worker.toml`,
and the approved Sol plan review. It neither reserves the whole worktree nor
requires sibling task edits to stop.

Immediately before this worker changes an owned product/resource path, record
per-task `T0`: a sorted path/size/SHA-256 manifest for only the non-proof roots
in section 7 (`Modules/DesignSystem/**` and `App/Resources/**`), plus the same
task/input/routing hashes. Before self-verification and before proof/review
writing, freeze `T1` by running the identical manifest algorithm over those
same owned non-proof roots. `T1−T0` is the sole implementation comparison for
this task: each added, deleted, renamed, or content-changed product/resource
path must be within section 7. Proof/review writes are separately recorded in a
proof-record manifest and are never relabelled as `T1` product source.

Disjoint sibling edits outside this task's roots are permitted between `S0`,
`T0`, and `T1`; they are neither a DesignSystem failure nor part of this
worker's diff claim. ROOT later creates the integrated, product-only `S1` after
the bounded branches have been integrated. This plan makes no commit/branch
semantic claim: `S0`, `T0`, `T1`, and later integrated `S1` are content
snapshots, not a required clean commit or merge boundary.

ROOT records only the DesignSystem resource-scope gate before `S0`: the selected
worker's dispatch authority covers `App/Resources/**` exactly as the task JSON
does. Font registration is a downstream integration handoff, not an upstream
precondition. This task delivers the immutable font files and
`font-manifest.v1.json` with the three exact intended `UIAppFonts` paths.
After those resources land, `SR-RB-IOS-APP-T01` exclusively owns the
`Project.swift` Info.plist update, generated-app build, and app-process
PostScript registration verification. The DesignSystem worker never edits
`Project.swift`, performs runtime font registration, or blocks `S0` on an
unowned configuration edit. Its proof must mark registration
`PENDING_IOS_APP_HANDOFF` until the iOS task returns a hash-bound verification
reference.

## 5. Frozen inputs

- `.notdone/requests/SR-REBUILD-003.md` and
  `.notdone/contracts/SR-REBUILD-003.completion.json`.
- `Documentation/Contracts/ProductBaseline.v0.5.md` and
  `Documentation/Contracts/Ownership.v0.4.md`.
- `Documentation/Design/DesignBaseline.v0.1.md`, `BrandSystem.md`,
  `ColorSystem.md`, `TypographySystem.md`, `FontStrategy.md`,
  `IconographySystem.md`, `ComponentInventory.md`, `DesignTokens.v0.2.md`,
  `LiquidNavigation.v0.1.md`, `NavigationAndScreens.v0.3.md`,
  `ScreenSpecs.v0.1.md`, `StateAccessibilityMotion.v0.2.md`, and
  `ReferenceAudit.v0.2.md`.
- `Documentation/ExecutionPlans/SR-REBUILD-003.md`, this plan, and
  `.notdone/tasks/SR-RB-DESIGN-SYSTEM-T01.json`.
- The current DesignSystem sources/tests, `App/RootView.swift`, and the module
  DAG/resource declaration in `Project.swift`, inspected read-only only.

Any conflict is resolved by the request, ProductBaseline v0.5, Ownership v0.4,
and the frozen design documents in that order. A needed API, manifest, feature,
or test-target change outside section 7 stops with a precise
`CONTRACT_CHANGE_REQUIRED` request to ROOT.

## 6. Current implementation state and audit reconciliation

The current DesignSystem has useful v0.1 token/model/component scaffolding but
does not meet the rebuild contract: token names differ from v0.2, visual values
and SF Symbols are embedded in components, all product icons are absent,
`SRTabDockItem` accepts an arbitrary `systemImage`, the dock does not model the
four required destinations, and no asset catalogue/font/licence/provenance or
registration evidence exists. `SRProductChrome` has only a tonal capsule; it
does not resolve Liquid/opaque/high-contrast modes. Existing previews are not a
font or accessibility proof.

The app currently passes `Create`, `Run`, `Rooms`, and `Profile` plus SF Symbol
names to that old API. Preserve source compatibility only through deprecated
adapters that map known legacy strings to a custom `SRIconName` or render no
decorative icon; adapters must never render an SF Symbol. The app owner later
replaces the obsolete four-item call with Create/Rooms/Results/Me. Existing
public v0.1 token names remain deprecated aliases to v0.2 semantic tokens until
all feature callers are migrated; aliases may not reintroduce raw visual values.

## 7. Changed and new files

Only the task-contract roots below may change. The worker must not change this
plan or the task JSON while implementing.

```text
Modules/DesignSystem/Sources/DesignSystem.swift
Modules/DesignSystem/Sources/Tokens/**
Modules/DesignSystem/Sources/Typography/**
Modules/DesignSystem/Sources/Assets/**
Modules/DesignSystem/Sources/Components/**
Modules/DesignSystem/Sources/Accessibility/**
Modules/DesignSystem/Sources/Previews/**
Modules/DesignSystem/Tests/**
App/Resources/Assets.xcassets/**
App/Resources/Fonts/**
App/Resources/Licenses/**
App/Resources/DesignAssets/**
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/**
```

`App/Resources/DesignAssets/asset-manifest.v1.json`,
`font-manifest.v1.json`, `imagegen-provenance.v1.json`, and
`sha256sums.txt` are required source resources, not proof substitutes. The
asset catalogue contains real `*.imageset` PNGs and `Contents.json`; it may not
contain an empty, single-alias, SVG placeholder, or SF Symbol-named image set.

## 8. Files that must not change

Everything outside section 7 is forbidden: `Project.swift`, `Workspace.swift`,
all `App/**/*.swift`, every feature/core/data module, `Tests/**`, `Harness/**`,
`scripts/**`, `Config/**`, `.codex/**`, `.notdone/tasks/**`, frozen contracts,
historical/rebuild plans, other task proof, generated Xcode/Tuist output, build
products, and derived data. `SR-RB-TEST-AUTOMATION-T01` later owns end-to-end
UI tests/screenshots; it receives this task's stable identifiers and manifest
schema but is not edited here.

## 9. Data model, asset inventory, and typography boundary

Make v0.2 semantic names the primary public API. `SRColorToken`,
`SRTypographyToken`, `SRSpacingToken`, `SRSizeToken`, `SRRadiusToken`, and
`SRMotionToken` must expose every frozen name from `DesignTokens.v0.2.md`.
`SRTokens` resolves light, dark, opaque, and high-contrast values and offers no
feature-facing raw hex, alpha, radius, shadow, material, or font-size API.
Route styles retain a stroke, dash/pattern, endpoint marker, and supplied text
summary so colour is never their only meaning.

Introduce immutable `Sendable` display-only values:

```swift
public enum SRRootDestination: String, CaseIterable, Sendable {
    case create, rooms, results, me
}
public enum SRIconName: String, CaseIterable, Sendable
public enum SRSurfaceMode: String, CaseIterable, Sendable {
    case liquid, tonalFallback, opaqueFallback, highContrast
}
public struct SRSurfaceConditions: Equatable, Sendable
public enum SRTypographyFace: String, Sendable { case display, body, systemFallback }
public struct SRFontRegistration: Equatable, Sendable
public struct SRAssetManifestRecord: Codable, Equatable, Sendable
public struct SRTabDockItem: Identifiable, Hashable, Sendable
```

`SRIconName` has exactly these production cases and resource identifiers:

```text
sr_tab_create, sr_tab_rooms, sr_tab_results, sr_tab_me
sr_route_create, sr_route_candidate, sr_route_map, sr_route_pin, sr_route_distance, sr_route_precision
sr_room, sr_invite, sr_member, sr_challenge, sr_reveal, sr_reaction, sr_recap
sr_privacy_local, sr_privacy_masked, sr_share, sr_result, sr_completion
sr_pro, sr_quota, sr_import, sr_export, sr_retry, sr_offline, sr_warning, sr_success
sr_shape_heart, sr_shape_star, sr_shape_dog, sr_shape_cat, sr_shape_fish, sr_shape_initials
```

Each asset-manifest record contains identifier, intended use, appearance
(`light`/`dark`), scale, relative source path, file SHA-256, dimensions,
generator, prompt SHA-256, generation timestamp/result reference, no-reference
input declaration, applicable output-use/asset licence record, dark-mode review,
and VoiceOver ownership (`decorative`, `nearby-label`, or `icon-control`). It
contains no user/device identifiers, raw location, account data, or secret.

Bundle these legal source candidates exactly, pending the independent hash and
PostScript extraction gate: Google Fonts commit
`b7b1d76caa907473438546739b2ce3a92631adc3`, display
`ofl/gowunbatang/GowunBatang-Regular.ttf` and
`GowunBatang-Bold.ttf`, and body `ofl/notosanskr/NotoSansKR[wght].ttf`, each
with its upstream `OFL.txt`. Copy complete licence text under
`App/Resources/Licenses/`; record source URL, source commit, source/binary/
licence SHA-256, exact filename, extracted family/style/PostScript names,
coverage sample (`ShapeRoom · 안녕하세요 · 경로 만들기 · 123`), and matching
`UIAppFonts` path in `font-manifest.v1.json`. The app may use a face only after
`SR-RB-IOS-APP-T01`'s app-process verifier finds every recorded PostScript name;
until then `SRTypographyResolver` returns semantic system fallback and this task
records `PENDING_IOS_APP_HANDOFF`, not a registration pass. Display never
substitutes for body; metric uses tabular digits.

## 10. APIs and protocols

Keep DesignSystem a feature-neutral SwiftUI leaf. The primary components are
`SRIcon`, `SRButton`, `SRCard`, `SRChip`, `SRBadge`, `SRTabDock`,
`SRNavigationChrome`, `SRSurfaceChrome`, `SRMapOverlay`, `SRBottomSheet`,
`SRRoutePreview`, `SRRoomAvatar`, `SRStateView`, `SRPrivacyLabel`, and
`SRResultCard`. The existing quota/challenge/score display components remain
only if their content stays non-sensitive and caller supplied.

- `SRIcon` accepts only `SRIconName`, size token, and an explicit accessibility
  mode. Decorative artwork is hidden; an icon-only control must receive a
  caller-owned label, value, and hint. It loads the app asset catalogue and
  fails visibly only in debug/test diagnostics, never by substituting a system
  symbol in production.
- `SRTabDock` takes exactly four `SRRootDestination` items, a selected
  destination, and one action. It rejects duplicate/missing/out-of-order items;
  its stable identifiers are `tab.create`, `tab.rooms`, `tab.results`, and
  `tab.me`. Each destination has a visible localised label, custom tab icon,
  selected trait/value, 44 by 44 pt minimum target, and equal reachable width.
- `SRSurfaceModeResolver.resolve(SRSurfaceConditions)` has fixed precedence:
  increased contrast or failed sampled contrast → `.highContrast`; otherwise
  Reduce Transparency → `.opaqueFallback`; otherwise iOS 26+ → `.liquid`;
  iOS 18–25 → `.tonalFallback`. Its input is injectable for tests and includes
  availability, Reduce Transparency, Increased Contrast, and sampled-contrast
  result. It never changes content hierarchy, spacing, target size, labels, or
  navigation behaviour.
- `SRSurfaceChrome` is the sole material/elevation adapter. Its iOS 26-isolated
  branch applies SwiftUI `glassEffect(.regular, in:)` to the required shape;
  the fallback branch uses semantic opaque/tonal tokens. `SRNavigationChrome`,
  dock, map overlays, and bottom sheets obtain their surface through it only.
- Components accept semantic variants and explicit state/copy/actions, not
  domain objects, localisation lookup, `ObservableObject` business state, raw
  coordinates, records, purchase data, or asynchronous work. Error/success
  focus uses the caller-supplied outcome title/object; retry appears only with
  a supplied idempotent action.

## 11. State flow

```text
verified resource files + manifest + UIAppFonts
  -> app-process PostScript verification
  -> custom display/body resolver | semantic system fallback + failed asset gate

OS / transparency / contrast conditions
  -> highContrast | opaqueFallback | liquid | tonalFallback
  -> unchanged dock/header/map-sheet hierarchy and four destinations

idle -> loading -> content | empty | offline | restricted | error | success
                         ^                                  |
                         +----------- supplied retry --------+
```

Loading preserves the last valid layout and becomes an explicit slow state after
eight seconds when a caller provides one. Selected/pressed states change ink,
border, icon treatment, and text/trait—not colour alone. Reduce Motion replaces
route reveal, spring, counter, and glass morph with a 0.15-second crossfade or
discrete update; it never changes a business/navigation state.

## 12. Dependency DAG

```text
App resources (asset catalogue, fonts, licences, manifests)
        └─ DesignSystem (SwiftUI/Foundation/CoreGraphics/CoreText only)
             └─ FeatureCreate / FeatureRooms / FeatureResult / FeatureProfile
                    └─ App composition and UI-test target (outside this task)
```

Do not add a DesignSystem dependency on Domain, AppCore, feature modules,
MapKit, CloudKit, StoreKit, CoreLocation, HealthKit, UIKit, network code, or an
external SDK. It accesses app-owned resources by declared stable names, not by
resource generation, remote download, or a private resource bundle.

## 13. Concurrency

Token/mode/manifest parsing is deterministic and `Sendable`. SwiftUI rendering,
accessibility focus, and an app-process font availability probe run on the main
actor. The font probe is read-only after launch and cached once per process;
there are no detached tasks, timers, network fetches, mutable global business
state, or asynchronous retry loops inside DesignSystem. Worker-generated asset
bytes are fixed before `T1`; a UI refresh cannot mutate a resource manifest.

## 14. Error handling

Invalid display models, invalid route points, duplicate/missing dock items,
unknown asset names, malformed manifests, missing light/dark scales, a failed
hash, missing licence, an absent later `UIAppFonts` integration result, absent
PostScript face, and unavailable iOS 26 SDK map to typed non-sensitive
design/resource errors. The production resolver falls back to readable semantic
system typography or a non-icon text/control layout where safe; this task
records a pending iOS handoff, while a failed iOS registration verification
fails the integrated completion gate. Never clamp an invalid quota/score,
invent a route summary, silently turn a missing icon into an SF Symbol, or show
a licence/legal-success claim without the matching manifest evidence.

## 15. Privacy

The DesignSystem accepts only display-ready, caller-sanitised values. Public
models and manifests reject/avoid raw coordinates, workout samples, HealthKit
or CloudKit identifiers, account/authentication subjects, route capsule bytes,
purchase transactions, source-media bytes, credentials, exact timestamps, and
personal images. A route preview exposes one supplied aggregate summary; its
vertices are neither focusable nor written to proof. Asset prompts and evidence
use invented generic subject matter and no person, user photo, real route, or
reference-product instruction.

## 16. Entitlements and system boundaries

This task adds no entitlement, signing, privacy usage description, account,
location, photo, HealthKit, CloudKit, StoreKit, notification, or network
capability. `UIAppFonts` is not a runtime entitlement: it is an explicit
post-resource handoff to `SR-RB-IOS-APP-T01`, which alone may update the app
Info.plist configuration in `Project.swift` and prove registration in the app
process. Liquid Glass is guarded by `#available(iOS 26.0, *)`; iOS 18–25 must
compile and use the tonal fallback.
If the selected Xcode SDK cannot compile the iOS 26 API, record exit `3` and
do not claim Liquid Glass verification.

## 17. Migration

Add v0.2 primary semantic APIs while preserving v0.1 public token/component
aliases for one release where unowned callers need them. Deprecated
`systemImage`-labelled initializers may map only known historical identifiers to
custom names and must never instantiate a system image; unknown values omit the
decoration. Feature/App owners migrate to `SRIconName` and
`SRRootDestination` separately. Asset and font manifest schema is versioned;
unknown schema, an unknown mandatory icon, or an altered resource hash fails
closed. No persisted user/data migration is introduced.

## 18. Edge cases

- Every token in light/dark/opaque/high-contrast, normal/large text/control
  contrast, focus-border contrast, grayscale, Smart Invert, Bold Text, Button
  Shapes, Differentiate Without Color, and a failed sampled-contrast input.
- iOS 18, 25, 26, Reduce Transparency, Increased Contrast, both settings, and
  mode changes while a dock item is selected; all retain labels/order/targets.
- Exactly four, duplicate, missing, reordered, long Korean/English, and
  accessibility-size dock labels; reselecting leaves state ownership to caller.
- Each of the 36 assets: light/dark images, 1x/2x/3x metadata, missing/empty/
  corrupt PNG, wrong dimensions, bad hash, wrong identifier, and decorative
  versus meaningful VoiceOver ownership.
- Korean/English/number/punctuation glyph coverage, display/body/metric roles,
  absent font, mismatched filename/PostScript name, absent licence, failed
  `UIAppFonts`, fallback reflow, all accessibility Dynamic Type sizes, and
  no clipped primary/privacy/action copy.
- Enabled/disabled/loading/selected/error/success, one/no retry, route
  planned/candidate/visited/off-route patterns, map/sheet scrollability at AX
  size, 44-point hit targets, Switch Control/keyboard order, and focus after
  error/success. No flashing, loop, parallax, essential drag, or high-frequency
  animation is permitted.

## 19. Tests

`DesignSystemTests` adds deterministic tests for all v0.2 token families,
contrast ratios, non-colour route distinctions, spacing/radius/hit sizes,
mode-resolver precedence, and Reduce Motion substitution. It exercises every
component/variant/state in light/dark, AX Dynamic Type, opaque/high-contrast,
and Reduce Motion environments; it checks text reflow constraints, identifiers,
labels/values/hints/traits, grouped reading order, selected tabs, and explicit
error/success focus requests.

Add static resource tests that parse both versioned manifests and the asset
catalogue, require all 36 identifiers with real light/dark 1x/2x/3x PNGs, match
every SHA-256/dimension/licence/provenance/VoiceOver row, and reject empty sets,
SF Symbol aliases, unlisted files, and forbidden product-symbol calls in
DesignSystem sources. Font tests verify the pinned source/binary/licence hashes,
the complete copied OFL text, expected filenames, extracted PostScript names,
semantic custom/system resolver selection, Korean/English sample layout, and
tabular metric configuration. The app-process registration assertion is exposed
as a deterministic verifier for the later app/UI target; a framework unit test
may not misrepresent its own test bundle as `UIAppFonts` registration proof.

`SR-RB-TEST-AUTOMATION-T01` must consume the handoff matrix with actual app
launches: light/dark captures, AX Dynamic Type, VoiceOver accessibility-query
semantics, Reduce Motion, forced Reduce Transparency/high-contrast fallback,
iOS-26 liquid capture when the runtime exists, and iOS-18–25 tonal fallback.
Those UI tests assert visible labels, images, dimensions, opacity/mode change,
hitability, and Create/Rooms/Results/Me navigation; screenshots alone do not
pass. This task may not write that target but cannot declare it optional.

## 20. Verification commands

Run after `T1` is frozen; record cwd, resolved SDK/simulator, stdout/stderr,
exit code, and the exact manifest hash for every command. The worker runs:

```sh
scripts/verification/run_tuist.sh generate --no-open
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom \
  -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" \
  -only-testing:DesignSystemTests test
Harness/tests/test_g0_bootstrap.sh
jq -e '.schema_version == 1 and (.assets | length == 36)' \
  App/Resources/DesignAssets/asset-manifest.v1.json
jq -e '.schema_version == 1 and (.fonts | length == 3)' \
  App/Resources/DesignAssets/font-manifest.v1.json
shasum -a 256 -c App/Resources/DesignAssets/sha256sums.txt
! rg -n 'Image\(systemName:|Label\([^\n]*systemImage:|systemImage:' \
  Modules/DesignSystem/Sources
git diff --check -- Modules/DesignSystem App/Resources
```

The test target additionally invokes the manifest/font/asset/unit suites
described in section 19. The DesignSystem worker emits
`uiappfonts-handoff.json` containing the three recorded relative paths and the
manifest SHA-256. `SR-RB-IOS-APP-T01` must run
`plutil -extract UIAppFonts raw -o - "$BUILT_SHAPEROOM_INFO_PLIST"` against the
generated ShapeRoom app and prove that its array equals that handoff before
reporting the parent font-registration requirement. The worker verifies a real
asset PNG signature and each `Contents.json` appearance/scale reference before
the hash check.
Exit `0` is PASS; `1` is a product/resource/test/contract failure; `2` is bad
input/schema; `3` is unavailable Tuist/Xcode/SDK/simulator. Only one clean
environment retry is allowed for a transient exit `3`; no assertion, privacy,
asset, licence, routing, or manifest failure is retried.

The scoped diff check and `T0`/`T1` comparison are this worker's ownership
evidence. If a shared-worktree build/test is disrupted by a disjoint sibling
change, record that external interference separately; do not misclassify it as
an out-of-scope DesignSystem modification or rewrite the sibling path.

## 21. Expected proof

```text
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/common-s0-context.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/t0-owned-source-manifest.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/t1-owned-source-manifest.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/owned-source-diff-t0-t1.txt
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/input-hashes.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/changed-files.txt
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/asset-audit.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/font-registration-gate.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/uiappfonts-handoff.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/token-component-accessibility-matrix.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/liquid-fallback-mode-matrix.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/test-commands.md
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/stdout.log
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/stderr.log
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/exit-codes.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/model-attestation.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/self-verification.md
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/handoff.md
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/sol-readonly-review.md
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/proof-record-manifest.json
.notdone/proofs/SR-RB-DESIGN-SYSTEM-T01/final-status.txt
```

`asset-audit.json` references, but does not duplicate, resource-manifest hashes
and contains no private data. `font-registration-gate.json` records licensed-resource readiness and explicitly
marks app registration pending; `uiappfonts-handoff.json` gives the iOS task the
manifest hash, exact relative font paths, expected PostScript names, and the
required app-process verification result. `T1` is this task's sole verified
product/resource snapshot, and its owned-path hash is compared before and after
proof/review writing. ROOT's later integrated product-only `S1` is a separate
cross-task snapshot, not evidence that this worker owned sibling paths. The
later automation task owns runtime screenshots and XCResult attachment
provenance; this handoff names their expected matrix.

## 22. Rollback

Before handoff, reverse only this task's bounded section 7 edits with an
explicit path-scoped patch derived from `T0`/`T1`; do not require or create a
commit. Never reset shared history, delete another task's proof, or remove a
font, licence, or asset outside this task's owned-path diff. The later iOS-owned
`Project.swift` `UIAppFonts` integration has its own task-owned baseline and
rollback.

## 23. Known uncertainty

Automated tests can prove resource bytes, manifest consistency, declared
licence/provenance, token contrast, accessibility metadata, and deterministic
fallback selection. They cannot alone prove that every physical device renders
Liquid Glass identically or replace a release/legal review of upstream terms;
the task records the exact evidence boundary. iOS 26 runtime/SDK availability,
simulator availability, and app-level UI journeys are environmental or owned by
the later automation task. Their absence is `INCOMPLETE`/external evidence,
never evidence that custom assets, fonts, or Liquid Glass passed.

## 24. Contract deviation

None. This plan is `PLAN_MODE_COMPATIBILITY_FALLBACK` only because the native
Plan surface is unavailable to this author; planning remains read-only in
intent, and ROOT is the sole authority persisting the plan artifact. It does not
expand this task to `Project.swift`: `SR-RB-IOS-APP-T01` owns the subsequent
`UIAppFonts` configuration and app-process registration proof. If the Terra
worker is not given the task JSON's `App/Resources/**` scope, this task is
`CONTRACT_CHANGE_REQUIRED`, not a system-font or placeholder PASS.

## 25. Implementation order

1. ROOT confirms the task JSON's resource scope, records `S0`, and obtains
   Sol/xhigh approval of this plan; it does not pre-edit `Project.swift`.
2. Add v0.2 token/type/mode resolver APIs and backward-compatible aliases;
   implement contrast, motion, and state tests before visual component changes.
3. Generate the original icon family with ImageGen in controlled batches: a
   single art direction prompt specifies warm organic ShapeRoom marks, no text,
   no logos/brands/reference products/people/maps, and the required identifier
   list; split the returned raster source into reviewed light/dark 1x/2x/3x PNG
   derivatives without redrawing. Add every imageset and provenance/hash row;
   reject any result that resembles a protected brand or does not read at
   16/20/24/28 pt.
4. Fetch the three pinned font files and OFL texts, verify every hash/licence/
   filename/PostScript name/coverage record, place them and their manifests in
   the allowed resource paths, implement custom-face/system-fallback typography
   resolution, and emit the exact `UIAppFonts` handoff for the iOS owner.
5. Replace product-symbol rendering with `SRIcon`, migrate reusable components,
   and add `SRSurfaceChrome`, navigation, map/sheet, and exact four-item dock
   APIs. Isolate `glassEffect` behind the iOS 26 branch and use semantic opaque
   fallbacks everywhere else.
6. Build previews and deterministic component/resource/accessibility tests;
   publish the stable handoff API/matrix for iOS-app and test-automation owners.
7. Freeze task-owned `T1`, run section 20, write Terra/xhigh self-proof, and
   hand off the untouched task-owned paths plus proof to Sol/xhigh for read-only
   verification. ROOT later makes integrated product-only `S1`; at most two
   focused remediation cycles follow a specific failed assertion.

## 26. Completion criteria

- Shared `S0` context and task-owned `T0`/`T1` manifests prove that this task
  changed only section 7 product/resource paths; input/routing/worker hashes
  and approved Sol plan review match. Disjoint sibling changes are permitted
  and ROOT alone accounts for them in the later integrated product-only `S1`.
- All frozen v0.2 semantic token families and component inventory are available;
  all old visual literals/system-symbol paths in DesignSystem product chrome are
  removed or safely mapped through documented compatibility adapters.
- The real asset catalogue contains each required custom light/dark icon with
  valid PNG/appearance/scale data, SHA-256, ImageGen provenance, licence/use
  record, dark review, and VoiceOver ownership; no placeholder or SF Symbol
  alias passes the audit.
- The exact display/body font files and complete OFL licences are bundled, and
  their immutable `UIAppFonts`/PostScript/hash handoff is complete. The
  `SR-RB-IOS-APP-T01` proof must subsequently register those paths through its
  owned `Project.swift` configuration and verify them in the app process before
  the parent goal can claim custom-font completion; fallback is safe but cannot
  claim that completion.
- `SRTabDock` exposes only accessible Create/Rooms/Results/Me product items,
  with visible labels, custom icons, selected trait, 44-point minimum targets,
  and no hierarchy change among liquid/fallback modes.
- iOS 26 normal conditions use the guarded Liquid Glass adapter; iOS 18–25,
  Reduce Transparency, failed contrast, and Increased Contrast use the frozen
  polished fallback matrix. Light/dark, AX Dynamic Type, VoiceOver, Reduce
  Motion, and static asset/font tests pass; later UI automation receives the
  required runtime matrix rather than an unsupported PASS claim.
- All available section 20 commands pass at `T1`, Terra/xhigh self-proof is
  coherent, and Sol/xhigh read-only review returns `PASS`. Missing assets/fonts
  can lead only to the parent goal's declared awaiting-assets state, never
  `LOCAL_MVP_COMPLETE`.

## 27. Model attestation

The worker records resolved values at dispatch rather than copying placeholders:

```yaml
agent_name: DESIGN_SYSTEM_WORKER
task_id: SR-RB-DESIGN-SYSTEM-T01
parent_goal_id: SR-REBUILD-003
requested_model: gpt-5.6-terra
requested_reasoning: xhigh
resolved_model: <recorded-at-dispatch>
resolved_reasoning: <recorded-at-dispatch>
plan_mode: implementation-after-sol-approved-plan
sandbox_mode: workspace-write
implementation_baseline: S0
task_owned_baseline: T0
verified_task_owned_snapshot: T1
integrated_product_snapshot: S1 (ROOT later)
independent_verifier: gpt-5.6-sol/xhigh/read-only
human_verification: false
fallback_or_deviation: PLAN_MODE_COMPATIBILITY_FALLBACK only
```

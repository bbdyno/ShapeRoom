# SR-DESIGN-SYSTEM-T01 — Semantic SwiftUI Design System ExecPlan

Author: `TERRA_PLAN_AUTHOR` (`gpt-5.6-terra`, `high`)  
Parent goal: `SR-MVP-002`  
Planning baseline: `37346a4`  
Human verification: `false`

## 1. Task ID

`SR-DESIGN-SYSTEM-T01`.

## 2. Goal

Replace the G0 DesignSystem bootstrap marker with the frozen v0.1 semantic
SwiftUI design foundation: tokens plus reusable, accessibility-first components
for the ShapeRoom feature modules. The public API must cover the frozen token
names and component contracts without making product, navigation, data, or
purchase decisions.

## 3. Non-goals

- Feature screens, app navigation, localization catalogs, MapKit rendering,
  live route geometry, room persistence, CloudKit, StoreKit, permission
  prompts, networking, screenshots, and UI-test targets.
- A custom server, Firebase, credentials, raw GPS, CloudKit records, or any
  remote request.
- Changes outside `Modules/DesignSystem/**` and this task's proof directory.
- Human review, manual accessibility testing, or visual sign-off.

## 4. Baseline commit

Plan against immutable commit `37346a4`. The implementation worker must start
from the later `PLAN_APPROVED` gate commit, record that commit in its proof,
and reject a mismatch with this planning baseline's frozen inputs.

## 5. Read frozen contract

- `Documentation/Contracts/ProductBaseline.v0.2.md`
- `Documentation/Contracts/DomainContract.v0.1.md`
- `Documentation/Contracts/Ownership.v0.1.md`
- `Documentation/Design/UXPrinciples.v0.1.md`
- `Documentation/Design/VisualDirection.v0.1.md`
- `Documentation/Design/NavigationAndScreens.v0.1.md`
- `Documentation/Design/StateAccessibilityMotion.v0.1.md`
- `Documentation/Design/DesignTokens.v0.1.md`
- `Documentation/ExecutionPlans/SR-G0-T01.md`
- Master prompt sections 8, 12, 17.1, 19, and 20.

## 6. Current implementation state

`Modules/DesignSystem/Sources/DesignSystem.swift` exports only
`DesignSystemBoundary.isBootstrap`; the sole test asserts that marker. The
Tuist project already declares DesignSystem as an iOS 18 framework with one
unit-test target and no module dependencies. Product/design documents are
frozen and provide the source-stable v0.1 token/component contracts.

## 7. Changed files

Modify only these implementation files, creating subfiles only when they stay
inside the same allowed root:

```text
Modules/DesignSystem/Sources/DesignSystem.swift
Modules/DesignSystem/Sources/Tokens/**
Modules/DesignSystem/Sources/Components/**
Modules/DesignSystem/Sources/Accessibility/**
Modules/DesignSystem/Sources/Previews/**
Modules/DesignSystem/Tests/**
.notdone/proofs/SR-DESIGN-SYSTEM-T01/**
```

The task's exact allowed paths are `Modules/DesignSystem/**` and
`.notdone/proofs/SR-DESIGN-SYSTEM-T01/**`. The worker may choose a smaller
file partition but must not alter the public source contract in this plan.

## 8. New files

Create Swift sources under the paths above for:

- `SRTokens.swift`, `SRColor.swift`, `SRTypography.swift`, `SRSpacing.swift`,
  `SRMetrics.swift`, and `SRMotion.swift`;
- `SRButton.swift`, `SRCard.swift`, `SRBadge.swift`, `SRChip.swift`,
  `SRQuotaMeter.swift`, `SRRoutePreview.swift`, `SRRoomAvatar.swift`,
  `SRChallengeCard.swift`, `SRStateView.swift`, `SRPrivacyLabel.swift`, and
  `SRScoreView.swift`;
- preview fixtures/preview gallery and focused XCTest source files.

Splitting these names differently is permitted only if every declared public
type and automated test remains source-stable and all files remain under the
allowed paths.

## 9. Files that must not change

All paths outside the two allowed roots are forbidden, including `Project.swift`,
`App/**`, `Documentation/**` other than this already-approved plan, every
non-DesignSystem module, configuration/entitlement files, Harness production
code/tests, `.notdone/tasks/**`, frozen contracts, generated projects, and
previous proof. Feature workers consume this framework; they do not delegate
screen composition into it.

## 10. Data model

Expose immutable, `Sendable` value types/enums requiring no Domain, map, cloud,
purchase, or route-model import:

```swift
public enum SRColorToken: String, CaseIterable, Sendable
public enum SRTypographyToken: String, CaseIterable, Sendable
public enum SRSpacingToken: String, CaseIterable, Sendable
public enum SRSizeToken: String, CaseIterable, Sendable
public enum SRRadiusToken: String, CaseIterable, Sendable
public enum SRRouteStyle: String, Sendable
public enum SRBadgeKind: String, Sendable { case demo, pro, privacy, offline, status }
public enum SRButtonStyle: String, Sendable { case primary, secondary, tertiary, destructive }
public enum SRControlSize: String, Sendable { case regular, large }
public enum SRComponentState: String, Sendable { case idle, pressed, disabled, loading, selected }
public enum SRPresentationState: String, Sendable {
  case idle, loading, empty, content, offline, restricted, error, success
}
public enum SRPrivacyKind: String, Sendable {
  case localOnly, normalizedShare, permissionPrimer
}
public struct SRRoutePreviewModel: Equatable, Sendable
public struct SRQuotaMeterModel: Equatable, Sendable
public struct SRChallengeCardModel: Equatable, Sendable
public struct SRScoreModel: Equatable, Sendable
public struct SRStateViewModel: Equatable, Sendable
```

Models contain display-ready, non-sensitive text/values only. `SRRoutePreviewModel`
accepts normalized unit points (or an empty state), never latitude/longitude,
recorded workout samples, an image, a route capsule, or an unredacted intent.
`SRQuotaMeterModel` always exposes numeric remaining/limit text and validates
`0 <= remaining <= limit` when a limit exists. `SRScoreModel` accepts a finite
`0...100` value and required text label, never rank/leaderboard metadata.
`SRChallengeCardModel` exposes title, shape summary, time window, state label,
and primary-action label only; it has no member location or social-feed field.

## 11. APIs and protocol

Use `SwiftUI`, `Foundation`, and `CoreGraphics` only. Export these concrete
public views and helpers, with `@ViewBuilder` content only where stated:

```swift
public enum SRTokens {
  public static func color(_ token: SRColorToken, scheme: ColorScheme) -> Color
  public static func font(_ token: SRTypographyToken) -> Font
  public static func spacing(_ token: SRSpacingToken) -> CGFloat
  public static func size(_ token: SRSizeToken) -> CGFloat
  public static func radius(_ token: SRRadiusToken) -> CGFloat
  public static func animation(_ token: SRMotionToken, reduceMotion: Bool) -> Animation?
}

public struct SRButton: View
public struct SRCard<Content: View>: View
public struct SRBadge: View
public struct SRChip: View
public struct SRQuotaMeter: View
public struct SRRoutePreview: View
public struct SRRoomAvatar: View
public struct SRChallengeCard: View
public struct SRStateView: View
public struct SRPrivacyLabel: View
public struct SRScoreView: View
```

`SRButton` accepts title, optional `systemImage`, `SRButtonStyle`,
`SRControlSize`, loading/disabled state, accessibility hint, and action; it
disables interaction while loading/disabled and guarantees a 44-point minimum
target. `SRCard` accepts standard/selected/privacy/warning visual variants and
tappable/static behavior. `SRChip` accepts selectable/action role, selected,
disabled, title, optional symbol, and action. `SRStateView` receives explicit
`SRPresentationState`, title, message, optional retry title/action, and never
invent product copy. `SRPrivacyLabel` uses only the three frozen privacy kinds.

All public initializer labels must make label/value/hint inputs explicit,
defaulting only decorative data. Feature modules provide localized strings and
bind domain/workflow state; DesignSystem must neither own `ObservableObject`
business state nor declare a route, room, paywall, or permission protocol.

## 12. State flow

Components render explicitly supplied states without owning async work:

```text
idle → pressed → idle
idle → loading → idle | error | success
idle ↔ selected
content → loading → content | offline | restricted | error
```

`SRStateView` maps only the shared presentation states from the frozen design
contract. `SRButton` maps loading to non-duplicating disabled interaction;
errors retain the caller's content and expose its supplied retry. Route previews
render `empty/loading/error` before any normalized preview and distinguish
`normalized/planned/candidate/visited/off-route` with stroke width, dash,
marker, icon/text label, and semantic description—not color alone. Reduce
Motion changes reveal/map/counter requests to crossfade or discrete updates;
it never changes a business state.

## 13. Dependency

DesignSystem remains a leaf framework with no target dependency and no imports
from Domain, AppCore, feature modules, MapKit, CloudKit, StoreKit, CoreLocation,
HealthKit, or UIKit. It is consumed by the seven Feature modules after this
task passes. It depends on `SR-G0-T01` PASS and the frozen Design T01 documents;
it does not depend on Route/ML or CloudKit workstream completion.

## 14. Async / concurrency considerations

Views contain no `Task`, `async`, actor, timer, network call, persistent store,
or callback bridge. Every model is `Sendable`; synchronous token resolution is
pure. Feature code provides main-actor UI state and invokes retry/action
closures. The implementation must not use a timer to animate a metric or
announce VoiceOver changes, avoiding accidental high-frequency updates.

## 15. Error handling

Invalid display model input is represented by the caller selecting
`SRPresentationState.error` or by a failable/validated model initializer with
a non-sensitive `SRDesignSystemError.invalidDisplayValue`. Components never
silently clamp score/quota values into success. Empty previews show a supplied
empty/error state rather than drawing invented geometry. Retry is visible only
when the caller supplies it; a component never claims that retry succeeded.

## 16. Privacy considerations

No public DesignSystem API accepts raw geographic coordinates, recorded samples,
account IDs, CloudKit record IDs, capsule bytes, purchase payloads, credentials,
or source images. `SRPrivacyLabel` makes `Only on this iPhone`, normalized
sharing, and permission-primer context visible near the supplied decision.
Route preview accessibility summaries describe shape/distance/score supplied by
the feature but do not expose vertices. Room avatar is initials/local image
only; blocked is a non-identifying placeholder. Error surfaces must receive
sanitized caller copy only.

## 17. Entitlement considerations

No entitlement, Info.plist, privacy manifest, signing, CloudKit container, or
Apple account is added or changed. This framework does not request location,
notifications, photos, health, network, StoreKit, or iCloud capabilities.

## 18. Migration considerations

This is semantic API v0.1. Additive public tokens/variants may be introduced
later; renaming/removing a frozen token or component requires a new Design
Tokens document and a new approved plan. The replacement must first preserve
deprecated aliases for one release where source compatibility is required.
There is no persisted state/schema migration in this task.

## 19. Edge cases

- Light/dark, Increased Contrast, Differentiate Without Color, Reduce
  Transparency, Smart Invert, grayscale, Bold Text, and Reduce Motion.
- Default through accessibility Dynamic Type: content stacks vertically,
  scrolls where necessary, and does not truncate primary text.
- Empty/one/many normalized points, non-finite/out-of-range points, absent
  route preview, unavailable local avatar image, blocked avatar, zero quota,
  exhausted quota, unavailable quota, invalid score, loading/disabled button,
  long Korean/English strings, and optional symbol absence.
- VoiceOver focus order, semantic label/value/hint, selected trait, button
  outcome language, decorative badge exclusion, and error focus/retry order.
- 44-point hit targets, Button Shapes, Switch Control, keyboard activation,
  no essential drag/long-press/multi-touch, non-color route/status cues, and
  no continuous animation or map travel under Reduce Motion.

## 20. Test list

- Token tests assert every frozen color/type/spacing/size/radius/route/motion
  token exists and maps to the documented numeric or semantic value.
- Color tests assert light/dark alternatives and semantic categories; visual
  contrast remains a static contract test rather than human inspection.
- Component tests cover all button styles/sizes/states; card/chip selected and
  disabled variants; every badge/privacy/state variant; zero/exhausted/
  unavailable quota; valid/invalid score; avatar initial/image/placeholder/
  blocked; challenge states; route preview states/styles.
- Accessibility tests inspect labels, values, hints, traits, 44-point controls,
  non-color descriptors, and accessible Dynamic Type layout selection.
- Motion tests assert Reduce Motion returns crossfade/discrete/no-animation
  behavior for the frozen motion tokens and never a spring/reveal animation.
- API boundary static tests reject forbidden imports/API markers and verify
  no model property names raw geographic/workout/cloud/purchase secrets.
- `#Preview` fixtures compile for light/dark/default/accessibility size and
  Reduce Motion representative states; previews do not fetch data.

## 21. Verification commands

Run only automated commands after implementation, recording stdout/stderr and
exit codes in the task proof:

```text
tuist generate --no-open
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom \
  -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" \
  -only-testing:DesignSystemTests test
! rg -n "import (CloudKit|CoreLocation|HealthKit|MapKit|StoreKit)|https?://|Firebase|API[_-]?KEY|CKContainer" Modules/DesignSystem
git diff --check
```

The worker resolves and records an available iOS simulator UDID before the
test command. The negated scan exits `0` only when it finds no forbidden match;
a match makes the command exit `1`. Expected exit `0`; exit `3` is allowed only for an unavailable
local tool/simulator and is `INCOMPLETE`, never PASS. The final verifier reruns
the unit/static/diff checks independently at the worker handoff SHA.

## 22. Expected proof

```text
.notdone/proofs/SR-DESIGN-SYSTEM-T01/request-snapshot.md
.notdone/proofs/SR-DESIGN-SYSTEM-T01/contract-snapshot.md
.notdone/proofs/SR-DESIGN-SYSTEM-T01/plan-hash.txt
.notdone/proofs/SR-DESIGN-SYSTEM-T01/plan-approval.json
.notdone/proofs/SR-DESIGN-SYSTEM-T01/model-attestation.json
.notdone/proofs/SR-DESIGN-SYSTEM-T01/baseline.txt
.notdone/proofs/SR-DESIGN-SYSTEM-T01/changed-files.txt
.notdone/proofs/SR-DESIGN-SYSTEM-T01/git-diff.patch
.notdone/proofs/SR-DESIGN-SYSTEM-T01/test-commands.md
.notdone/proofs/SR-DESIGN-SYSTEM-T01/stdout.log
.notdone/proofs/SR-DESIGN-SYSTEM-T01/stderr.log
.notdone/proofs/SR-DESIGN-SYSTEM-T01/exit-codes.json
.notdone/proofs/SR-DESIGN-SYSTEM-T01/handoff.md
.notdone/proofs/SR-DESIGN-SYSTEM-T01/final-verifier.md
.notdone/proofs/SR-DESIGN-SYSTEM-T01/final-status.txt
```

## 23. Rollback strategy

Before integration, discard only the DesignSystem task worktree. After a single
integration commit, create a non-destructive revert commit limited to the
DesignSystem implementation/proof. Do not reset, checkout, alter frozen
contracts, or remove generated artifacts outside this task.

## 24. Known uncertainty

XCTest can assert public API and accessibility metadata but cannot prove every
dynamic visual contrast/layout result on every device without a snapshot
renderer. The plan converts those requirements to deterministic token,
metadata, and accessibility-size tests; no human visual approval fills that
gap. Availability of a local simulator is environmental and is reported as
`INCOMPLETE` rather than ignored.

## 25. Contract deviation

None. The user authorized the routing override from Luna/Max to
`gpt-5.6-terra`/`high` for speed. This plan is a documented
`PLAN_MODE_COMPATIBILITY_FALLBACK`: planning is read-only in intent, but the
plan/proof files are persisted by ROOT-approved task authority. It changes no
product, privacy, ownership, server, or entitlement contract.

## 26. Implementation order

1. Replace the bootstrap marker with token enums and pure token resolvers.
2. Add validated display models and non-sensitive errors.
3. Implement primitive components (`SRButton`, card, badge, chip, state,
   privacy label) with Dynamic Type/VoiceOver/Reduce Motion behavior.
4. Implement composite components (quota, preview, avatar, challenge, score).
5. Add compilable preview fixtures without external dependencies.
6. Add focused XCTest/static-boundary coverage and collect automated proof.
7. Obtain independent Sol/xhigh verification before integration.

## 27. Completion criteria

- Only `Modules/DesignSystem/**` and `.notdone/proofs/SR-DESIGN-SYSTEM-T01/**`
  change.
- Every token/component/variant in `DesignTokens.v0.1.md` has a stable,
  compile-tested semantic SwiftUI implementation with no feature decision.
- Public route/room/score/quota models cannot carry raw GPS, recorded samples,
  server/cloud credentials, or social-ranking data.
- Dynamic Type, VoiceOver, 44-point actions, non-color cues, and Reduce Motion
  are covered by automated component/API tests.
- Generated workspace builds and DesignSystem tests pass, forbidden-import
  scan is empty, and `git diff --check` passes.
- Terra/high implementation attestation and complete task proof are coherent.
- Independent `gpt-5.6-sol`/`xhigh` verifier records `PASS`; no human
  verification is required.

### Planning model attestation

```yaml
agent_name: TERRA_PLAN_AUTHOR
task_id: SR-DESIGN-SYSTEM-T01-P
requested_model: gpt-5.6-terra
resolved_model: gpt-5.6-terra
requested_reasoning: high
resolved_reasoning: high
plan_mode: compatibility-fallback-read-only
sandbox_mode: workspace-write-plan-proof-only
baseline_commit: 37346a4
worktree: /Users/bbdyno/Repository/ShareRoom
allowed_paths:
  - Documentation/ExecutionPlans/SR-DESIGN-SYSTEM-T01.md
  - .notdone/proofs/SR-DESIGN-SYSTEM-T01/**
implementation_model: gpt-5.6-terra
implementation_reasoning: high
verifier_model: gpt-5.6-sol
verifier_reasoning: xhigh
human_verification: false
```

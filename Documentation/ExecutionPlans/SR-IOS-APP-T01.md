# SR-IOS-APP-T01 — Wave 2 iOS App ExecPlan

Author: `TERRA_PLAN_AUTHOR` (`gpt-5.6-terra`, `high`)  
Worker: `IOS_APP_WORKER` (`gpt-5.6-terra`, `high`)  
Verifier: `INTEGRATION_VERIFIER` (`gpt-5.6-sol`, `xhigh`)  
Parent: `SR-MVP-002`; planning baseline: `37346a4a844c4c9eb1b8e1e9e77604b2a09f0109`; human verification: `false`.

## 1. Goal

Implement the iOS 18 SwiftUI composition and deterministic product proof: onboarding, stable four tabs, Create-to-Result Demo flow, local presentation state, privacy/paywall/room/profile surfaces, and availability-only system adapters without changing frozen contracts or manifests.

## 2. User-visible outcome

The app launches into required onboarding, completes its offline Demo, and then presents Create, Run, Rooms, and Me in that order. The automated path is `Create → deterministic candidate → route detail → Demo Run → Result`; it visibly says DEMO, records no activity, never asks permission or accesses network/account/CloudKit/StoreKit, and has Korean/English accessible copy.

## 3. Non-goals

No manifest/Domain/RouteCore/ShareKit/RoomData/CloudData/DesignSystem edit; no live GPS/HealthKit/StoreKit/CloudKit/CKShare/network/account/purchase/export, real notification permission, background tracking, server/Firebase, payment, physical-run claim, raw-GPS persistence, analytics, or human test. System frameworks are adapters only where unavailable.

## 4. Baseline commit

Implement only from the later approved-plan gate based on `37346a4a844c4c9eb1b8e1e9e77604b2a09f0109`; record gate and plan SHA in proof. Reconcile stale HEAD before writes.

## 5. Frozen inputs

- `ProductBaseline.v0.2.md`, `DomainContract.v0.1.md`, `Ownership.v0.1.md`
- `PRD.v0.1.md`, `RoomMechanics.v0.1.md`, `Monetization.v0.1.md`
- all five `Documentation/Design/*.v0.1.md`, `SR-G0-T01.md`, master prompt §§15–18
- approved Wave 2 Route/ML plan/SHA and this plan/SHA.

## 6. Current implementation state

App is a static four-label `RootView`. AppCore, seven feature modules, WorkoutTracking, PurchaseKit, and AfterpaceBridge each have only a Foundation marker/test. Fixed DAG: AppCore→Domain/PrivacyKit; WorkoutTracking→Domain/PrivacyKit; PurchaseKit→Domain; AfterpaceBridge→Domain/PrivacyKit; features retain the dependencies declared in `Project.swift`. No owned module may alter target dependencies.

## 7. Changed and new files

```text
App/**
Modules/AppCore/Sources/**
Modules/AppCore/Tests/**
Modules/WorkoutTracking/Sources/**
Modules/WorkoutTracking/Tests/**
Modules/PurchaseKit/Sources/**
Modules/PurchaseKit/Tests/**
Modules/AfterpaceBridge/Sources/**
Modules/AfterpaceBridge/Tests/**
Modules/FeatureOnboarding/Sources/**
Modules/FeatureOnboarding/Tests/**
Modules/FeatureCreate/Sources/**
Modules/FeatureCreate/Tests/**
Modules/FeatureRun/Sources/**
Modules/FeatureRun/Tests/**
Modules/FeatureRooms/Sources/**
Modules/FeatureRooms/Tests/**
Modules/FeatureResult/Sources/**
Modules/FeatureResult/Tests/**
Modules/FeaturePaywall/Sources/**
Modules/FeaturePaywall/Tests/**
Modules/FeatureProfile/Sources/**
Modules/FeatureProfile/Tests/**
.notdone/proofs/SR-IOS-APP-T01/**
```

Expected files are app composition/localization; AppCore state/routes/dependencies; feature screen/view-model files; and adapter boundaries. Existing one test target per module remains exactly one target.

## 8. Files that must not change

`Project.swift`, `Workspace.swift`, `Tuist/**`, `Modules/Domain/**`, `Modules/{DesignSystem,ShapeIntelligence,RouteCore,PrivacyKit,ShareKit,RoomData,CloudData}/**`, all contracts/design/product docs except this plan, Harness/scripts, `.codex/**`, global `.notdone`, generated Xcode artifacts, and paths outside section 7. Any need to change these is plan revision.

## 9. Data model

Public non-Domain presentation values are immutable `Codable`, `Equatable`, `Sendable` where persisted/routed; view models are `@MainActor final` and non-Codable. Raw coordinates, account tokens, purchase payloads, route bytes, source images, and raw input text never enter navigation/restoration values.

```swift
// AppCore
public enum AppTab: String, CaseIterable, Codable, Sendable { case create, run, rooms, profile }
public enum PresentationState<Value: Sendable>: Sendable { case idle, loading, content(Value), empty, offline, restricted(RestrictionReason), error(AppPresentationError), success }
public enum RestrictionReason: String, Codable, Sendable { case locationDenied, locationUnavailable, iCloudUnavailable, entitlementUnavailable, quota, capabilityUnavailable }
public enum AppRoute: Hashable, Sendable { case create, run(RunLaunch), rooms, profile }
public enum RunLaunch: Hashable, Sendable { case demo, saved, received, room }
public struct AppNavigationState: Sendable { let selectedTab: AppTab; let activeRoute: AppRoute? }

// shared feature-safe display values; never raw location
public struct RouteDisplayModel: Identifiable, Equatable, Sendable { let id: UUID; let titleKey: String; let distanceMeters: Double; let shapeScore: Int; let isDemo: Bool }
public struct ResultDisplayModel: Equatable, Sendable { let distanceMeters: Double; let durationSeconds: Int; let normalizedOnly: Bool; let isDemo: Bool }
public struct LocalizedCopy: Sendable { func string(_ key: String) -> String }
```

`AppCore` owns only tab/navigation/modal/state coordination and does not declare or import service-provider protocols. `PresentationState` is not persisted when it contains feature values. All errors are non-sensitive (`invalidInput`, `unavailable`, `offline`, `cancelled`, `operationFailed`). Retained navigation state is tab, draft-shape reference, selected candidate reference, and opaque run/import reference only.

## 10. APIs and protocols

```swift
public protocol RouteExperienceProviding: Sendable {
  func demoCandidate() async throws -> RouteDisplayModel
  func beginDemo() async throws -> DemoSession
}
public protocol RoomExperienceProviding: Sendable { func rooms() async -> [RoomDisplayModel]; func report(_ id: UUID) async throws; func block(_ id: UUID) async throws }
public protocol LocationPermissionPriming: Sendable { func status() async -> LocationAvailability; func requestAfterPrimer() async -> LocationAvailability }
// WorkoutTracking owns this protocol and DemoEvent.
public protocol WorkoutSessionProviding: Sendable { func startLive() async throws; func demoEvents() -> AsyncStream<DemoEvent> }
// PurchaseKit owns this protocol, PurchaseState, and ProAction.
public protocol PurchaseProviding: Sendable { func state() async -> PurchaseState; func beginExplicitProAction(_ action: ProAction) async -> PurchaseState }
// AfterpaceBridge owns this protocol and ExportAvailability.
public protocol AfterpaceExporting: Sendable { func availability() async -> ExportAvailability; func makeNormalizedExport(_ result: ResultDisplayModel) async throws -> Data }
```

The declarations after the comments are physically placed in their named owning modules: `WorkoutTracking` owns `WorkoutSessionProviding`/`DemoEvent`; `PurchaseKit` owns `PurchaseProviding`/purchase values; `AfterpaceBridge` owns `AfterpaceExporting`/export values. `RouteExperienceProviding` and `LocationPermissionPriming` are FeatureCreate/FeatureRun-scoped, and `RoomExperienceProviding` is FeatureRooms-scoped. AppCore declares none of them. Feature-root composition factories create deterministic fixtures and inject owning-module protocols into their own view models; `AppCompositionRoot` composes only those feature roots and app-neutral navigation, never imports low-level adapter modules or uses a service locator/global singleton. `DemoRouteExperience`, `DemoRoomExperience`, `DemoWorkoutSession`, `UnavailablePurchaseProvider`, `UnavailableAfterpaceExporter`, and `UnavailableLocationPermissionPrimer` are deterministic defaults. Live adapters must compile behind protocol boundaries only; no system call is triggered by app launch or Demo.

## 11. State flow

`ShapeRoomApp → AppCompositionRoot → OnboardingGate → RootTabs`. Feature roots receive their owning-module protocols through explicit feature factory parameters; AppCore is passed only navigation/modal/state values. Onboarding is `welcome → sample shape → demo preview → Demo Run → demo success → privacy summary → Create`; its completion is local boolean state and never surfaces a paywall. Root owns `TabView(selection:)`, independent `NavigationPath` per tab, reselect-to-root behavior, and one global modal coordinator with priority safety > system permission > recoverable error > import preview > paywall > hint.

Create starts template/sketch selection and a local standard fixture. Its state is `draft → valid → configured → generating → candidates → selected → saved`; cancellation retains draft. Demo action invokes injected fixture only, shows candidate/detail, then switches Run with `.demo`. Candidate detail has `DEMO`, normalized preview, distance/score summary, local-only privacy label, and start control.

Run keeps live and Demo states distinct. Live `Run primer` first shows explanation/Not now; only an explicit live start calls the permission adapter. Denied/unavailable retains Demo. Demo uses deterministic event sequence `ready → active → offRoute → paused/resumed → ending → result`; start/pause/resume/end are button/VoiceOver reachable and no event uses location, network, quota, room post, StoreKit, or persistence. Full-screen Demo Run and Result retain persistent DEMO label and copy that no activity is recorded.

Result accepts only `ResultDisplayModel`; it presents success/partial/error and a privacy preview explicitly stating normalized sharing/no original GPS. Demo result can share only normalized mock output and cannot export/post completion. Rooms provides local fixture states: empty/content/offline/iCloud unavailable; invitation preview valid/expired/full/blocked; challenge/Guest Route Pass; concealed/eligible/revealed recap; one-line completion and emoji UI only. It contains no discovery, chat, DM, ranking, follower, live-map, or remote write. Report/block are confirmation then local pending/success/error adapters.

Me supplies local history/empty, quota/purchase availability, privacy explanation/delete-local-data confirmation, and AFTERPACE availability. Paywall can open only after explicit `ProAction` or quota-boundary confirmation, has dismiss identifier, returns to trigger, and after success re-evaluates without auto-starting. It is forbidden from onboarding, Demo-before-first-result, received Follow, base room participation, safety/privacy, and result sharing.

## 12. Dependency DAG

Keep Project.swift exactly: AppCore→Domain/PrivacyKit; WorkoutTracking→Domain/PrivacyKit; PurchaseKit→Domain; AfterpaceBridge→Domain/PrivacyKit; FeatureOnboarding→AppCore/DesignSystem/Domain/PrivacyKit; FeatureCreate→AppCore/DesignSystem/Domain/ShapeIntelligence/RouteCore/PurchaseKit/ShareKit; FeatureRun→AppCore/DesignSystem/Domain/RouteCore/WorkoutTracking/PrivacyKit/ShareKit; FeatureRooms→AppCore/DesignSystem/Domain/RoomData/PurchaseKit/ShareKit; FeatureResult→AppCore/DesignSystem/Domain/RoomData/PurchaseKit/ShareKit/AfterpaceBridge; FeaturePaywall→AppCore/DesignSystem/PurchaseKit; FeatureProfile→AppCore/DesignSystem/Domain/PrivacyKit/PurchaseKit/AfterpaceBridge. App imports feature public roots only. No reverse/cyclic imports.

## 13. Concurrency

All UI state mutations occur in `@MainActor` view models. Dependencies are `Sendable`; async calls use structured `Task`, cancel generation on dismissal, check cancellation before state changes, and retain the prior valid state. Demo stream is finite/deterministic and cancelled on end/dismiss; no detached tasks, timer persistence, unstructured background work, or race-prone shared mutable singleton.

## 14. Error handling

Each async surface maps to frozen idle/loading/content/empty/offline/restricted/error/success. Loading after 300ms preserves layout; after 8s says slow with cancel/retry. Errors never expose sensitive payload. Retry is idempotent. Demo never turns unavailable due to live permissions, iCloud, StoreKit, or network. Failed import hides bytes; failed report/block retains user context and allows retry.

## 15. Privacy

Privacy labels appear at live permission, run, share, room, and export consequences. Live run says original GPS remains on iPhone. Share preview uses normalized thumbnail/excluded-data copy; no planned course is sent unless the separately validated ShareKit envelope is explicitly selected outside Demo. Room recap is normalized only, has no live member location. Raw GPS, intent/image, credentials, CloudKit records, tokens, and purchase data are absent from state/restoration/logs/tests. Privacy delete is local-only confirmation and never claims remote deletion.

## 16. Entitlements

No entitlement/settings change. `WorkoutTracking` owns its HealthKit/CoreLocation availability adapter: `Unavailable` by default and no request/start API reaches Apple frameworks in this task. `PurchaseKit` owns its StoreKit availability/state adapter; `AfterpaceBridge` owns its versioned normalized-export boundary and returns unavailable without an external bundle/App Group. AppCore has no system-provider protocol or implementation. No notification request occurs; its feature-scoped adapter explains unavailable/deferred state.

## 17. Migration

No persisted schema beyond a local onboarding/demo-completed flag and safe opaque route references. Version no user payload. Do not restore Demo sessions, raw GPS, account tokens, or purchase payloads. Future persistence, CloudKit, receipt, export, and route sharing need dedicated contract/migration plans.

## 18. Edge cases

First launch/onboarding restart; dynamic tab reselect/path retention; cancel/slow/no-candidate; live permission deferred/denied; Demo interruption; result partial/retry; invalid received capsule; offline/iCloud unavailable; room full/expired/blocked/concealed; report/block confirmation/error; quota/Pro explicit-only and dismissal; purchase cancelled/pending/unavailable; export unavailable; localization fallback; Dynamic Type, VoiceOver, Reduce Motion, contrast, and no raw-data navigation.

## 19. Tests

One XCTest bundle remains for every owned module; add tests inside it. App/UI tests may live under `App/**` only if existing target support allows, otherwise static/smoke XCTest assertions live in feature targets—do not change manifests.

- AppCore: tab order/reselect/modal priority/state mapping/dependency fixture injection.
- Onboarding/Create/Run/Result: full deterministic Demo path, no adapter invocation, cancellation, DEMO labels, result privacy, Reduce Motion event behavior.
- Rooms: invitation/challenge/reveal/Guest Route Pass fixture states, no forbidden discovery/chat/live-location surface, report/block confirmation.
- Paywall/Profile: timing prohibition table, explicit trigger/dismiss/re-evaluate, history/privacy/local delete, StoreKit/AFTERPACE unavailable.
- Workout/Purchase/Afterpace: availability adapters no framework I/O and sensitive-output exclusion.
- App static scan: Korean/English keys, required identifiers (`tab.create`, `tab.run`, `tab.rooms`, `tab.me`, `demo.*`, `result.*`, `paywall.dismiss`, `privacy.preview`, `retry`), no Demo permission/network/CloudKit/StoreKit call, and no forbidden social/paywall paths.

## 20. Verification commands

```text
git diff --check
tuist generate --no-open
xcrun simctl list devices available --json
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" build-for-testing
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" test-without-building
! rg -n 'CKContainer|MKDirections|requestAuthorization|Product\\.purchase|HKHealthStore|CLLocationManager|recorded.*sample' App Modules/{AppCore,FeatureOnboarding,FeatureCreate,FeatureRun,FeatureRooms,FeatureResult,FeaturePaywall,FeatureProfile,WorkoutTracking,PurchaseKit,AfterpaceBridge}/Sources
git diff --name-only <implementation-baseline>...HEAD
```

The leading `!` makes a zero-match scan explicit shell success (`0`) and turns any forbidden match into failure (`1`); record the empty result. Exit 0=pass, 1=code/build/test/contract failure, 3=tool/simulator unavailable. Sol reruns read-only diff/static checks and verifies proof; no manual test.

## 21. Expected proof

```text
.notdone/proofs/SR-IOS-APP-T01/baseline.txt
.notdone/proofs/SR-IOS-APP-T01/changed-files.txt
.notdone/proofs/SR-IOS-APP-T01/exit-codes.json
.notdone/proofs/SR-IOS-APP-T01/model-attestation.json
.notdone/proofs/SR-IOS-APP-T01/self-verification.md
.notdone/proofs/SR-IOS-APP-T01/stdout.log
.notdone/proofs/SR-IOS-APP-T01/stderr.log
.notdone/proofs/SR-IOS-APP-T01/test-commands.md
.notdone/proofs/SR-IOS-APP-T01/demo-static-check.txt
.notdone/proofs/SR-IOS-APP-T01/accessibility-check.txt
.notdone/proofs/SR-IOS-APP-T01/handoff.md
.notdone/proofs/SR-IOS-APP-T01/verification.json
.notdone/proofs/SR-IOS-APP-T01/final-status.txt
```

Plan proof created now is only `plan-hash.txt` and `model-attestation-plan.json`.

## 22. Rollback

Before integration discard only the iOS-app worktree; afterward revert its one commit. No remote/account/schema/server cleanup. Never reset another workstream.

## 23. Known uncertainty

Simulator tests do not validate real location/HealthKit/StoreKit/AFTERPACE/CloudKit/notification accounts or physical running. Those adapters deliberately remain unavailable. Snapshot/UI target availability depends on unchanged manifest; static/component tests are the fallback, not false external proof.

## 24. Contract deviation

None. User-approved Terra High executes and Sol xhigh independently verifies. Four tabs, Demo flow, privacy/monetization/room prohibitions, normalized-only boundaries, CloudKit-only future remote policy, no custom server, and no-human verification remain fixed. Any manifest/Domain/remote/raw-location/paywall-policy change is `CONTRACT_CHANGE_REQUIRED`.

## 25. Implementation order

1. AppCore types/dependencies/modal/tab coordinator and localized copy.
2. Onboarding/Create/Run/Result Demo chain and fixture adapters.
3. Rooms/Paywall/Profile/history/privacy/report/block local states.
4. Workout/Purchase/Afterpace unavailable adapters and app composition.
5. Tests/static scans/proof/no-commit handoff; Sol review; at most two focused retries.

## 26. Completion criteria

Only section-7 paths change; fixed DAG/manifests/Domain remain unchanged; onboarding and four tabs work; deterministic Demo reaches Result without any live adapter invocation; all required local states/flows/accessibility/localization exist; paywall restrictions hold; privacy exclusions hold; StoreKit/HealthKit/AFTERPACE are unavailable adapters only; automated checks/proof pass when environment exists; Sol PASS; human=false.

## 27. Model attestation

```yaml
agent_name: TERRA_PLAN_AUTHOR
task_id: SR-IOS-APP-T01-P
requested_model: gpt-5.6-terra
resolved_model: gpt-5.6-terra
requested_reasoning: high
resolved_reasoning: high
plan_mode: PLAN_MODE_COMPATIBILITY_FALLBACK
sandbox_mode: workspace-write-for-plan-artifact-only
baseline_commit: 37346a4a844c4c9eb1b8e1e9e77604b2a09f0109
worktree: /Users/bbdyno/Repository/ShareRoom
implementation_worker: gpt-5.6-terra/high
independent_verifier: gpt-5.6-sol/xhigh
human_verification: false
```

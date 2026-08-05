# SR-IOS-APP-T02 — Rebuild Local-First iOS App and Feature Composition ExecPlan

Status: PROPOSED_FOR_SOL_XHIGH_REVIEW
Parent goal: SR-REBUILD-003
Implementation task: SR-RB-IOS-APP-T01
Plan author: TERRA_PLAN_AUTHOR (gpt-5.6-terra, xhigh)
Implementation worker: IOS_APP_WORKER (gpt-5.6-terra, xhigh)
Independent verifier: INTEGRATION_VERIFIER (gpt-5.6-sol, xhigh, read-only)
Human verification: false

## 1. Goal

Replace the superseded production account-gated shell with the frozen local-first
ShapeRoom application: resumable local onboarding and profile; exactly Create,
Rooms, Results, and Me as persistent destinations; in-flow full-screen Run;
locally useful results; and an iCloud-only social boundary. Wire the
already-owned route, room, cloud, purchase, result, and design-system interfaces
into feature screens without duplicating business rules or weakening privacy,
entitlement, or repository boundaries.

## 2. User-visible outcome

A fresh production launch shows local onboarding, not an account gate, Sign in
with Apple control, paywall, location prompt, or HealthKit prompt. A person can
choose a nickname and supplied avatar style, skip or resume onboarding, create
and save a local route, complete the import-first Run flow, inspect local
Results, and use Me without any app account.

The persistent dock is exactly Create, Rooms, Results, and Me, in that order.
Run is a contextual full-screen flow from a selected route, received route, or
room challenge. Rooms offers an iCloud-unavailable explanatory state, while
room create, join, synchronization, submit, reaction, report, and block
mutations require the CloudData iCloud capability. Results has a chronological
home timeline plus Result Detail and Recap Detail; it is not a Demo-only
terminal screen.

## 3. Non-goals

- No custom server, email/password flow, production account session, Sign in
  with Apple, authentication subject, signed-in/signed-out app state, or
  AccountGate dependency.
- No change to Domain, route/intelligence/import/completion modules, RoomData,
  CloudData, PublishedResultKit, PurchaseKit, DesignSystem, external Tests,
  scripts, Harness, contracts, Config, or generated Tuist artifacts.
- No HealthKit write/session API, raw workout recorder, raw GPS or HealthKit
  identifier publication, fake social synchronization, public discovery/feed/
  ranking/DM/chat/live member map, or AFTERPACE modification.
- No invented StoreKit price, entitlement, quota, CloudKit, room, challenge,
  result-publication, or route-validation policy.
- No Git commit, merge, reset, checkout, branch operation, destructive cleanup,
  or task/proof rewrite outside this task's proof path.

## 4. Common S0, task-local T0/T1, and integrated S1

Begin only after ROOT records the common SR-REBUILD-003 S0 context: observed
HEAD, full porcelain status, sorted product-source manifest, SHA-256 for every
tracked diff and untracked source file, this plan, task JSON, immutable request,
.codex/config.toml, and selected Terra worker TOML. S0 attributes the shared
dirty worktree; it is not this task's exclusive comparison baseline and is not
a clean-worktree, staging, or commit requirement.

Immediately before this worker's first implementation write, ROOT freezes T0:
a sorted byte manifest and SHA-256 values for the section-7 product paths
(excluding this task's proof directory), plus the plan/task/routing hashes and
the dependency API handoff hashes available at dispatch. Immediately after the
last implementation write and before Terra self-verification, ROOT freezes T1
in the same owned-path form and records the T0-to-T1 changed-file manifest.
Every T0-to-T1 product change must be inside section 7, and every section-7
pre-existing product byte not changed by this task must retain its T0 hash.

Disjoint sibling-task writes outside section 7 are allowed between S0, T0, and
T1. They remain attributable to their sibling manifests and neither fail nor
enter this task's T0-to-T1 delta. Any overlapping write to a section-7 product
path stops this task for ROOT ownership arbitration; the worker never reverts a
sibling. Build/test proof also records the exact dependency-input hashes it
consumed so a disjoint sibling update cannot be silently relabeled as this
task's work.

After all implementation siblings are integrated, ROOT later freezes the
product-only integrated S1 for cross-task automation and final verification.
S1 excludes proof-record changes and is not required to equal T1 outside this
task's owned product paths. This task's writable self-proof and Sol read-only
review bind to T1; the later test-automation/final-verification tasks bind the
integrated product to S1. Proof recording below this task's proof path must not
alter T1 product bytes.

## 5. Frozen inputs

- .notdone/requests/SR-REBUILD-003.md
- .notdone/goals/SR-REBUILD-003.json
- .notdone/contracts/SR-REBUILD-003.completion.json
- .notdone/tasks/SR-RB-IOS-APP-T01.json
- Documentation/ExecutionPlans/SR-REBUILD-003.md
- Documentation/Contracts/ProductBaseline.v0.5.md
- Documentation/Contracts/DomainContract.v0.2.md
- Documentation/Contracts/Ownership.v0.4.md
- Documentation/Product/RoomMechanics.v0.2.md
- Documentation/Product/Monetization.v0.3.md
- Documentation/Design/NavigationAndScreens.v0.3.md
- Documentation/Design/StateAccessibilityMotion.v0.2.md
- Documentation/Design/ScreenSpecs.v0.1.md
- Project.swift and the public APIs delivered by the five dependency tasks.

ProductBaseline v0.5 and the same-goal revisions supersede every conflicting
account-gate, Run-tab, fixed-price, and historical SR-MVP-002 document. An
absent or incompatible dependency API is a CONTRACT_CHANGE_REQUIRED handoff to
ROOT, never a locally recreated parallel repository or policy.

## 6. Current implementation state and audit reconciliation

RootView currently wraps every destination in AccountGateView, AppServices
creates AppleSignInAuthenticator and MemberSessionService, AppRoomMemberSession
derives a room identity from a credential subject, and FeatureProfile embeds
AccountProfileSection. FeatureAccount imports AuthenticationServices and renders
Sign in with Apple. All are superseded production behavior.

AppCore currently has create, run, rooms, profile tabs. RootView selects a Run
tab and uses DemoRunView/DemoResultView as the principal result path.
FeatureResult currently contains only that Demo result surface; it does not
provide Results Home, Result Detail, or Recap Detail. FeatureOnboarding does not
exist in Project.swift or on disk. The required current module is singular
FeatureResult, not FeatureResults.

FeatureCreate, FeatureRun, FeatureRooms, and FeatureProfile have useful seams,
but retain only behavior compatible with the frozen APIs. The current bootstrap
command requires the historical FeatureAccount target. It does not authorize a
production dependency: FeatureAccount may remain only as an unreferenced,
development-isolated compatibility target until a separately authorized
manifest/harness cleanup, and must have no production gate, SIWA UI, or
authentication path.

## 7. Changed and new files

The implementation task may change only these exact paths:

    Project.swift
    App/AppServices.swift
    App/RootView.swift
    App/ShapeRoomApp.swift
    App/ShapeRoomAppDelegate.swift
    Modules/AppCore/**
    Modules/MemberData/**
    Modules/FeatureOnboarding/**
    Modules/FeatureAccount/**
    Modules/FeatureCreate/**
    Modules/FeatureRun/**
    Modules/FeatureRooms/**
    Modules/FeatureResult/**
    Modules/FeaturePaywall/**
    Modules/FeatureProfile/**
    .notdone/proofs/SR-RB-IOS-APP-T01/**

`Project.swift` adds FeatureOnboarding and its tests, makes ShapeRoom depend on
FeatureOnboarding, and removes FeatureAccount from ShapeRoom and FeatureProfile
production dependency lists. FeatureOnboarding depends only on AppCore,
DesignSystem, and MemberData. It adds no CloudData, RoomData, PurchaseKit,
RouteCore, or Apple-framework dependency.

The already-present `ShapeRoomIntegrationTests` and `ShapeRoomUITests` targets,
their source/resource paths, and their scheme test entries are verified
immutable inputs that this task must preserve while editing `Project.swift`.
There is no later ROOT manifest mutation or test-target handoff.

After the approved DesignSystem handoff, Project.swift also copies the exact
font resource paths from `uiappfonts-handoff.json` into the app target's
`UIAppFonts` Info.plist array. The worker must not guess file or PostScript
names. App-process verification must prove every handed-off display/body font
registers and that Korean/English fallback remains readable; missing registration
is an implementation failure, not a system-font completion claim.

FeatureAccount remains a target only if the current bootstrap requires it. It is
not app-reachable and may contain only a development-isolated compatibility
surface. The expected new source is
Modules/FeatureOnboarding/Sources/FeatureOnboarding.swift and its module test
file. Additional owned feature files are permitted only beneath this list.

## 8. Files that must not change

Every path not enumerated in section 7 is immutable, including DesignSystem,
Domain, ShapeIntelligence, RouteCore, PrivacyKit, ShareKit, WorkoutImportKit,
WorkoutFileImportKit, RouteGuidanceKit, CompletionMatchingKit,
PublishedResultKit, RoomData, CloudData, PurchaseKit, AfterpaceBridge, app
resources, Tests, Documentation other than this plan, Config, Tuist,
Workspace.swift, Harness, scripts, .codex, task/goal/request/contract files,
historical proofs, and generated Xcode/workspace/build directories.

The worker consumes the public output of dependency tasks. It does not alter
their implementation, fixtures, source scans, entitlement configuration, or
target dependencies except the exact Project.swift changes in section 7. An API
mismatch is reported to ROOT with its owning task and required public signature;
it is not solved with duplicated repository logic.

## 9. Data model and privacy boundary

AppCore owns presentation-only values:

    AppTab = create | rooms | results | me
    AppNavigationState = selected tab plus independent destination paths
    RunPresentation = opaque route reference plus origin (create, received, room)
    ResultDestination = local result reference | room recap reference
    GlobalModal = safety | systemPermission | recoverableError |
                  importPreview | paywall(context) | hint

Run is intentionally absent from AppTab. Navigation/restoration contains only
opaque local IDs/references and display state, never a coordinate, planned path,
recorded trace, source image, raw input text, HealthKit value, CloudKit record
name, purchase payload, credential, or authentication subject.

MemberData replaces application-facing MemberID, MemberSession,
MemberSignInMethod, MemberSessionService, and MemberProfile with LocalProfileID,
LocalAvatarStyle, PreferredLanguage, ProfileVisibility (localOnly or
roomMembers), LocalUserProfile, LocalProfileRepository, LocalProfileService,
and the `CloudUserProfileRepository` protocol. `AppServices.swift` owns the
`CloudUserProfileRepositoryAdapter` that conforms to this protocol and delegates
only opaque room-profile projection values to CloudData's supplied
`CloudProfileProjectionStore`; CloudData never imports MemberData. LocalUserProfile holds a generated
local ID, validated nickname, supplied avatar style, language, visibility, and
onboarding completion. It is never an Apple subject, email, account state, or
RoomData identity.

FeatureResult owns local redacted timeline values and an internal local timeline
repository/protocol if needed. Entries may retain a result reference,
distance/duration display, proof grade/band, normalized-artwork reference, and
local-only/manual state. Recap entries use only RoomData and
PublishedResultKit-approved display data. Neither contains raw planned geometry,
RecordedWorkoutTrace, HealthKit identifiers, exact workout time, source app,
authentication subject, or media.

## 10. APIs and protocols

Use public dependency APIs; do not move their ownership.

- FeatureCreate consumes canonical ShapeSpec input/interpreter,
  RouteProvider/Search/Validator/Scorer, RouteProjectRepository, and PurchaseKit
  capability/quota decisions. It persists a selected valid RouteProject before
  idempotent successful-project consumption keyed by that project.
- FeatureRun consumes WorkoutImportKit, WorkoutFileImportKit,
  RouteGuidanceKit, CompletionMatchingKit, PublishedResultKit, and
  ResultPublishingRepository only through supplied protocols.
- FeatureRooms consumes RoomRepository, CloudKit iCloud capability state,
  RoomData challenge/recap values, and an opaque room-profile projection. Its
  production default is CloudKit-backed; MockRoomRepository is explicit
  demo/test configuration only.
- FeatureResult consumes local-result timeline and read-only RoomData recap/
  result providers plus the approved AFTERPACE bridge.
- FeaturePaywall consumes PurchaseKit product, entitlement, restore, manage,
  and contextual capability APIs. It receives a PaywallContext and never
  infers a trigger.
- FeatureProfile consumes LocalProfileService, PurchaseKit, local history,
  AFTERPACE availability, local-reset coordination, and room safety state
  through injected protocols. It has no account view model.

AppServices is the explicit composition root. It creates one local profile
repository/service per installation; injects it into onboarding and Me; creates
an opaque room-projection provider only after a local profile exists; and
composes CloudData room capability/repository. A normal build maps unavailable
iCloud to a typed unavailable state, never a seeded LocalRoomRepository or
fabricated social success. RootView is not a service locator and neither it nor
AppServices mutates feature business data directly.

Remove FeatureAccount from production composition. If retaining its source for
the bootstrap target, leave only an inert development compatibility marker and
focused test: no AuthenticationServices import, ASAuthorization type,
SignInWithAppleButton, AccountGateView, account profile UI, default, or call
site.

PaywallContext is closed to these allowed attempts: the attempt to create/save
a fifth Free Standard project in the current quota cycle after four successful
persisted-project quota events already exist; Precision after the one lifetime
Preview; natural-language input; image input; Fork; a second active room;
scheduled or repeating mission; advanced recap; custom distance; expanded
Canvas Finder; segment regeneration; or Pro Labs. Opening Create, choosing an
input, pressing Generate, or viewing candidates is not the fifth-project
trigger. Each context includes the current allowance and a usable Free
alternative. The paywall is forbidden at first launch/onboarding,
received-route Follow, before accepting a room invite, HealthKit connection,
basic completion, safety/privacy actions, base room participation, and because
the first result succeeded. Dismissal returns exactly to the initiating
draft/screen. Purchase success re-evaluates capability but never automatically
starts generation, room creation, schedule, export, or another irreversible
action.

## 11. State flow

    launch
      -> LocalProfileService.load
      -> no completed profile: onboarding welcome -> profile -> privacy
         -> optional sample -> complete/skip -> Create
      -> completed local profile: Create

    Create
      -> template | sketch | text/initials | entitled NL/image/multiline
      -> region (current after primer | search | map centre | dropped pin)
      -> distance/mode -> candidates | no-candidate | restricted/error
      -> select valid candidate -> persist RouteProject -> idempotent quota
      -> route detail -> RunPresentation full-screen

    RunPresentation
      -> tracking method -> explicit import/Guide Only/manual path
      -> matching/completion review -> explicit sanitized-share preview
      -> local result -> Result Detail -> View Results

    Rooms
      -> iCloud capability on entry/action
      -> unavailable: explanation + retry + Create/Results continuation
      -> available: empty | invite preview | create/join | room/challenge |
         submission | blind reveal | recap | report/block confirmation

    Results
      -> empty | home timeline -> Result Detail | Recap Detail
      -> manual result remains local-only; recap remains coordinate-free

Onboarding is resumable. Skip writes a valid default local profile and completed
onboarding, then opens Create. It creates no cloud member, room, quota event,
route, result, or permission request. Profile edits remain local until the
separately owned CloudData projection is required for a room action.

Each asynchronous surface renders idle, loading, content, empty, offline,
restricted, error, or success. Loading retains last valid layout and becomes an
explicit slow state after eight seconds. Modal priority is safety, system
permission, recoverable error, import preview, paywall, then hint. Cancelling
Run returns to the originating safe draft; completion returns Result Detail,
never silently to Rooms or a paywall.

The rendered inventory is complete rather than a happy-path-only composition:
Onboarding has welcome, local profile, avatar, privacy explanation, optional
sample, resume, and Skip. Create has map home, template picker, sketch,
text/initials, Pro natural-language/image/multiline inputs, region/distance
preferences, generating, candidates, route detail, no-candidate, quota
boundary, save, and share. Run has tracking method, Health primer, workout
picker, Guide Only, file/import fallback, active/off-route/pause,
completion-review, sanitized-preview, and manual local-only outcome. Rooms has
empty, iCloud-unavailable, invitation preview, create/join, room detail,
challenge detail, submission, blind reveal, recap, and report/block
confirmation. Results has empty, home timeline, Result Detail, Recap Detail,
local-only manual result, and normalized privacy explanation. Me has local
profile, avatar/language/visibility, history, privacy, quota/purchase,
restore/manage subscription, AFTERPACE state, local deletion, onboarding replay,
and development tools only behind explicit development configuration.

## 12. Dependency DAG

    ShapeRoom
      -> FeatureOnboarding, FeatureCreate, FeatureRun, FeatureRooms,
         FeatureResult, FeaturePaywall, FeatureProfile
      -> AppCore, MemberData, CloudData, RoomData, PublishedResultKit,
         DesignSystem, Domain

    FeatureOnboarding -> AppCore, DesignSystem, MemberData
    FeatureCreate     -> existing declared app/design/domain/route/purchase/share
    FeatureRun        -> existing declared app/design/domain/route/import/
                         completion/guidance/file/result/privacy/share/room
    FeatureRooms      -> existing declared app/design/domain/room/result/
                         purchase/share
    FeatureResult     -> existing declared app/design/domain/room/completion/
                         published-result/purchase/share/afterpace
    FeaturePaywall    -> existing declared app/design/purchase
    FeatureProfile    -> AppCore, DesignSystem, Domain, PrivacyKit,
                         PurchaseKit, AfterpaceBridge, MemberData

FeatureProfile removes FeatureAccount. FeatureAccount is not an app or feature
dependency. Do not add FeatureOnboarding to route, room, cloud, purchase, or
design modules; do not create a cycle.

## 13. Async and concurrency considerations

View models are MainActor. Mutable repositories preserve their owning actor
isolation. Dependency protocols and routed display values are Sendable. Use
structured Tasks, cancel on disappearance/dismissal, check cancellation before
visible state changes, and retain the last safe draft/selection.

Onboarding/profile save has one in-flight submit. Create prevents duplicate
persist/consume transitions and never issues a second quota operation after a
retry. Rooms serializes each mutation against the latest revision. Run cancels
import/guidance/matching on dismissal and never retains raw trace in navigation.
Use no detached task, mutable singleton, indefinite timer, or background
publication after cancellation.

## 14. Error handling

Route denial/unavailability, no candidate, validation failure, persistence
failure, and quota conflict preserve the Create draft. Failure/cancellation
consumes no quota. A persisted project plus recovery-needed quota reconciliation
is surfaced honestly by PurchaseKit; the feature neither deletes it nor silently
decrements again.

Health denied/revoked, absent route, no/multiple match, duplicate import,
malformed GPX, unsupported FIT/TCX, Guide Only interruption, and manual proof
absence remain separate Run states. Failed input bytes leave presentation state.
Manual completion reaches only a local-only result.

iCloud unavailable/offline, invitation malformed/full/expired/revoked/blocked/
already-joined, capacity, revision conflict, challenge lifecycle, blind state,
report/block, and publication errors use CloudData/RoomData outcomes. The UI
never says sign in, never claims remote success, and never substitutes a local
social repository. Errors omit coordinates, record names, credentials,
HealthKit data, files, purchase payloads, and internal exceptions.

## 15. Privacy considerations

Show the correct boundary at onboarding, Create, Run, share preview, Rooms,
Results, Me, and export: local creation/profile/results stay local; private
rooms require iCloud only when chosen; original recorded GPS never leaves the
device. Explicit preview distinguishes normalized artwork, optional
privacy-masked planned course, and excluded recorded data before
ResultPublishingRepository receives anything.

Never put raw coordinates, local paths, imported traces, HealthKit UUID/source,
exact workout time, heart rate, calories, pace, raw input/image, CloudKit record
name, secret, device token, or auth subject in navigation/restoration, timeline
values, analytics/logs, test output, screenshot metadata, rooms, recap,
paywall, or AFTERPACE. Local reset deletes profile-linked sensitive local
caches after confirmation and never promises to delete shared records owned by
other room members.

## 16. Entitlements and permission timing

No entitlement, signing, standalone Info.plist, privacy manifest, CloudKit
container, or capability file change is authorized. The sole plist-setting
exception is the exact `UIAppFonts` array added through the owned
`Project.swift` handoff from DesignSystem; no other plist key may change.

- Launch/onboarding: no location, HealthKit, photo, notification, StoreKit,
  CloudKit-account, or SIWA request.
- Current location: explain first, then request When In Use only after explicit
  selection. Search, map centre, and pin remain available without it.
- Natural-language/image/multiline: show allowed contextual Pro gate before the
  explicit local input/photo picker; never request photo access at launch.
- HealthKit: only after saved route, explicit tracking-method choice, and
  Health import primer; read Workout and Workout Route only.
- File import/export and Guide Only: only after explicit Run action; Guide Only
  remains local/deletable and separate from HealthKit.
- iCloud: evaluate/use only on Rooms entry or room create/join/sync/submit/react;
  unavailable capability never blocks Create, Results, or Me.
- Notifications: AppDelegate may route an inbound notification/accepted CKShare
  metadata but must not register remote notifications, install subscriptions,
  or request authorization at launch. Local reminder follows an explicit room
  reminder action.
- StoreKit: load products/offers only in Me or an allowed contextual paywall.

## 17. Migration considerations

Local profile persistence is schema-versioned and atomically written. Historical
member-session storage is not a valid production identity. Migration may read a
legacy display name only after validation to prefill profile setup; it discards
MemberID, Apple subject, session, sign-in method, and account/deletion state,
generates a fresh LocalProfileID, and marks privacy/onboarding review incomplete.
It does not create a room projection until explicit room action.

Existing route projects, local results, import de-duplication, and
entitlement/cache storage remain under their current owners. On a decode failure,
preserve old bytes only for local diagnostics without logging sensitive content,
start fresh onboarding, and report safe state. Never migrate a historical sign
out into local-profile deletion.

## 18. Edge cases

- Fresh/interrupted/skipped/resumed onboarding, invalid nickname, profile
  edit/reset, legacy migration, language fallback, and local reset cancel/fail.
- Exact dock order/reselect, retained Create draft or Run confirmation, deep
  link/accepted share before profile completion, stale result reference.
- Every Create input/region, all entitled limits, cancellation/no-route/
  unavailable/provider/persistence/quota retries, persist-before-consumption.
- No launch prompt; location primer dismiss/deny/revoke; map alternatives;
  image cancellation; unsupported intelligence.
- Health denied/missing/multiple/duplicate, GPX/FIT/TCX boundaries, Guide Only
  pause/off-route/resume/discard, no match/manual completion/share cancellation.
- iCloud unavailable/cached read-only room, every invite outcome, capacity 12,
  limits, Guest Pass, block, blind concealment/atomic reveal, recap/report/block.
- Results empty/timeline/manual/local privacy/result/recap/AFTERPACE unavailable.
- Light/dark, Korean/English, Dynamic Type/VoiceOver/Switch Control/keyboard,
  44-point targets, Reduce Motion/Transparency, Increased Contrast, focus move.

## 19. Tests

Add deterministic XCTest only within each owned module test target. The later
test-automation task owns external Tests and source scans; this task supplies
stable identifiers and injectable seams.

- AppCoreTests: exact tabs/no Run tab, reselect, paths, modal priority,
  full-screen Run origin/return, result/recap routing, opaque-value exclusion.
- MemberDataTests: local profile validation/default/Skip/resume/edit/reset,
  atomic persistence, legacy sanitizing migration, no account state or subject.
- FeatureOnboardingTests: all local screens, no launch provider invocation,
  durable completion, localized/accessibility semantics.
- FeatureAccountTests: no AccountGate/SIWA/AuthenticationServices/default/auth
  path remains; any inert marker has no side effect.
- FeatureCreateTests: all inputs/regions, primer timing, explicit Demo/live,
  candidates/errors, persist-before-consume, allowed/forbidden Pro triggers.
- FeatureRunTests: import-first order, read-only health primer/picker states,
  files/Guide Only/manual/matching/share, raw-trace exclusion, full-screen return.
- FeatureRoomsTests: iCloud-only mutations, unavailable continuation, no
  production seed, invitation/capacity/lifecycle/reveal/recap/report/block.
- FeatureResultTests: empty/timeline/result/recap/manual/privacy/no-ranking/
  share preview/AFTERPACE availability.
- FeaturePaywallTests: every allowed/prohibited context, free alternative,
  dismissal, cancel/pending/success/restore/manage, no automatic retry/fake price.
- FeatureProfileTests: local profile/language/visibility/privacy/history/quota/
  restore/manage/reset/onboarding replay and no AccountProfileSection.

## 20. Verification commands

Run only after ROOT freezes T1; record the S0 context ID, T0 and T1 manifest
IDs, exact dependency-input hashes, and every exit. The T0-to-T1 owned-path
comparison, not a Git range or a whole-repository delta, is this task's
allowed-path authority. Disjoint sibling writes remain allowed. If a dependency
input changes during one build/test command, record exit 3 and use the single
clean environment retry; do not mutate T1 or call that transient integrated
view S1. ROOT creates product-only S1 later.

    scripts/verification/run_tuist.sh generate --no-open
    Harness/tests/test_g0_bootstrap.sh
    git diff --check
    ! rg -n 'AccountGateView|SignInWithAppleButton|AppleSignInAuthenticator|ASAuthorization|AuthenticationServices|MemberSessionService|MemberSignInMethod|case run' App Modules/AppCore Modules/MemberData Modules/FeatureOnboarding Modules/FeatureAccount Modules/FeatureCreate Modules/FeatureRun Modules/FeatureRooms Modules/FeatureResult Modules/FeaturePaywall Modules/FeatureProfile
    ! rg -n 'tab.run|account.gate|account.apple.signin' App Modules/AppCore Modules/FeatureOnboarding Modules/FeatureCreate Modules/FeatureRun Modules/FeatureRooms Modules/FeatureResult Modules/FeaturePaywall Modules/FeatureProfile
    ! rg -n 'HKWorkoutSession|HKLiveWorkoutBuilder|HKWorkoutBuilder|requestAuthorization\(toShare|Product\.purchase|CKContainer|CLLocationManager' App Modules/FeatureOnboarding Modules/FeatureCreate Modules/FeatureResult Modules/FeatureProfile

The last three scans must be empty and be executed in a shell form where zero
matches is success. FeatureRun may consume existing import/guidance protocols,
but must not add HealthKit write/session calls. Run affected module tests and
the generated shared scheme test action. Exit 0 is PASS, 1 deterministic
source/build/test/policy failure, 2 invalid input/schema, 3 missing tool,
workspace, simulator, unstable T1, or changing dependency input. One clean
retry is allowed only for a toolchain/simulator failure or a dependency input
that changed during the command.

## 21. Expected proof

    .notdone/proofs/SR-RB-IOS-APP-T01/baseline.txt
    .notdone/proofs/SR-RB-IOS-APP-T01/s0-context-reference.sha256
    .notdone/proofs/SR-RB-IOS-APP-T01/t0-owned-source-manifest.sha256
    .notdone/proofs/SR-RB-IOS-APP-T01/t1-owned-source-manifest.sha256
    .notdone/proofs/SR-RB-IOS-APP-T01/t0-to-t1-changed-files.txt
    .notdone/proofs/SR-RB-IOS-APP-T01/dependency-input-manifest.sha256
    .notdone/proofs/SR-RB-IOS-APP-T01/exit-codes.json
    .notdone/proofs/SR-RB-IOS-APP-T01/model-attestation.json
    .notdone/proofs/SR-RB-IOS-APP-T01/self-verification.md
    .notdone/proofs/SR-RB-IOS-APP-T01/stdout.log
    .notdone/proofs/SR-RB-IOS-APP-T01/stderr.log
    .notdone/proofs/SR-RB-IOS-APP-T01/test-commands.md
    .notdone/proofs/SR-RB-IOS-APP-T01/navigation-state-matrix.json
    .notdone/proofs/SR-RB-IOS-APP-T01/permission-timing-matrix.json
    .notdone/proofs/SR-RB-IOS-APP-T01/paywall-context-matrix.json
    .notdone/proofs/SR-RB-IOS-APP-T01/account-removal-static-check.txt
    .notdone/proofs/SR-RB-IOS-APP-T01/privacy-static-check.txt
    .notdone/proofs/SR-RB-IOS-APP-T01/accessibility-component-matrix.json
    .notdone/proofs/SR-RB-IOS-APP-T01/handoff.md
    .notdone/proofs/SR-RB-IOS-APP-T01/verification.json
    .notdone/proofs/SR-RB-IOS-APP-T01/final-status.txt

Proof distinguishes deterministic local/build/simulator results from
unperformed live iCloud, CKShare, notification, MapKit, location, HealthKit,
StoreKit, and AFTERPACE evidence. It includes no raw coordinate, identifier,
record name, token, credential, account ID, exact workout time, or original
image/text. Sol's unmodified read-only review is stored after its turn and
source/proof integrity confirms it changed no T1 product byte. The handoff
states that ROOT still must create and verify the later integrated product-only
S1; this task does not claim that final snapshot.

## 22. Recovery boundary

This task authorizes no commit or destructive recovery. On an allowed-path,
dependency-contract, manifest, policy, build, test, privacy, or verification
failure, stop at the first exact failure and preserve the S0 context, T0, T1,
dependency manifests, logs, and proof-in-progress. Do not delete user data,
clear another workstream's cache, reset the worktree, or revise frozen
contracts. ROOT decides a later focused repair or contract revision.

## 23. Known uncertainty

This task cannot prove a real iCloud account/CKShare acceptance, APNs delivery,
notification authorization, MapKit road result, precise location, HealthKit
visibility, StoreKit transaction/offer/subscription sheet, actual font license,
live AFTERPACE availability, or physical outdoor run. Unit tests prove injected
state mapping, timing, and fail-closed behavior; external evidence gaps remain
honestly labeled under the completion contract.

## 24. Contract deviation

None. This plan implements the local-profile, iCloud-only social capability,
four-destination, contextual Run, exact paywall, import-first, and singular
FeatureResult contract. It does not treat historical account gate/SIWA/Run-tab
code as compliant. Retaining a production account gate, making social work
without iCloud through a production local mock, adding a fifth tab, publishing
raw traces, creating a server, changing a dependency repository, editing an
unlisted path, or inventing monetization policy is CONTRACT_CHANGE_REQUIRED.

## 25. Implementation order

1. Confirm the common S0 context, freeze the owned-path T0, and inventory
   available dependency handoff signatures; report an owner/API mismatch before
   writing its consumer. Disjoint sibling work may continue.
2. Update Project.swift: add FeatureOnboarding, remove FeatureAccount production
   dependencies, and register the exact DesignSystem `UIAppFonts` handoff while
   preserving only required target compatibility.
3. Replace MemberData account/session persistence with local profile,
   sanitizing migration, and opaque cloud-projection contract.
4. Implement FeatureOnboarding and AppCore/RootView local entry plus exact four
   destinations; remove account gate and Run tab.
5. Recompose AppServices/AppDelegate for dependency injection, local-profile
   projection, iCloud-only rooms, accepted-share routing, and no launch
   notification registration/subscription.
6. Complete Create, Run, Rooms, FeatureResult, Paywall, and Profile state
   wiring. Keep Run full-screen and Results persistent.
7. Freeze T1, run task verification against those owned bytes and recorded
   dependency inputs, write bounded proof, then hand off to Sol xhigh for
   read-only review. ROOT creates the integrated product-only S1 later. At most
   two focused remediation cycles are allowed.

## 26. Completion criteria

- T0/T1 proves this task's product changes are in section 7, permits disjoint
  sibling changes outside that scope, and proves proof writing preserved T1
  product source. The handoff is ready for ROOT's later integrated product-only
  S1; it does not prematurely claim S1.
- Normal first launch provides local onboarding/profile and reaches Create with
  no AccountGate, SIWA, account state, paywall, location, or HealthKit prompt.
- Project.swift contains FeatureOnboarding; ShapeRoom and FeatureProfile have
  no FeatureAccount dependency; production source imports/calls no account/SIWA
  surface. The exact handed-off `UIAppFonts` register in the app process.
  FeatureResult remains singular.
- The dock is exactly Create, Rooms, Results, Me with identifiers tab.create,
  tab.rooms, tab.results, tab.me; Run is a full-screen contextual flow.
- Create supports required input/region/candidate/persistence/quota boundaries;
  Run remains import-first; Results Home, Result Detail, Recap Detail, local
  manual result, and coordinate-free recap exist.
- Room mutations are iCloud-only; iCloud-unavailable state keeps local Create,
  Results, Me functional; production never fabricates room synchronization.
- Every paywall has an allowed contextual trigger and every prohibition holds;
  dismissal restores the initiating state.
- Features consume delivered DesignSystem components/tokens, localized
  Korean/English copy, stable accessibility identifiers, 44-point controls, and
  accessibility/motion/opaque states without reimplementing DesignSystem.
- Generated-project validation, module/scheme tests, static account/privacy
  scans, and diff check pass when tooling exists. Terra xhigh self-verification
  is T1-bound with dependency-input hashes and Sol xhigh read-only review is
  PASS; integrated S1 verification remains downstream, human verification is
  false, and external gaps remain labeled.

## 27. Model attestation

Implementation proof records the resolved routing at dispatch:

    agent_name: IOS_APP_WORKER
    task_id: SR-RB-IOS-APP-T01
    requested_model: gpt-5.6-terra
    requested_reasoning: xhigh
    resolved_model: recorded-at-dispatch
    resolved_reasoning: recorded-at-dispatch
    planning_route: TERRA_PLAN_AUTHOR/gpt-5.6-terra/xhigh
    plan_mode: PLAN_MODE_COMPATIBILITY_FALLBACK
    sandbox_mode: workspace-write
    self_verifier: gpt-5.6-terra/xhigh
    independent_verifier: gpt-5.6-sol/xhigh/read-only
    common_context: S0
    task_source_baseline: T0
    task_source_snapshot: T1
    integrated_source_snapshot: ROOT-created-later-S1
    human_verification: false

# SR-G0-T01 — Wave 0 iOS Bootstrap ExecPlan

Author: `TERRA_PLAN_AUTHOR` (`gpt-5.6-terra`, `high`)  
Parent goal: `SR-MVP-002`  
Planning baseline: `5f7e749de0f5521df9aea9bbd7233049fa563261`  
Human verification: `false`

## 1. Goal

Create the deterministic iOS 18/Tuist baseline required by `G0_PASS`: one
ShapeRoom application, the 19 frozen modules and exactly one unit-test target
per module, the Foundation-only Domain contract, ownership contract,
credential-free CloudKit boundary, four-tab SwiftUI shell, and one automated
bootstrap verifier.

## 2. User-visible outcome

The generated app launches to a local shell with Create, Run, Rooms, and Me
tabs. Every module compiles and its placeholder unit test runs without an
Apple account, credentials, network, location, StoreKit, or CloudKit access.

## 3. Non-goals

- Product feature logic, route generation, GPS recording, purchases, sharing,
  live CloudKit/CKShare, permission prompts, real-device validation, and UI
  polish.
- A custom server, Firebase, API keys, production signing, or beta-only APIs.
- Human evidence or manual validation.

## 4. Baseline commit

Plan against `5f7e749de0f5521df9aea9bbd7233049fa563261`. The implementation baseline is
the later plan-approval gate commit and must be recorded before work starts.

## 5. Frozen inputs

- `Documentation/Contracts/ProductBaseline.v0.1.md`
- `.notdone/requests/SR-MVP-002.md`
- `.notdone/contracts/SR-MVP-002.completion.json`
- `.notdone/tasks/SR-MODEL-T02.json` and its Terra High capability proof
- This approved plan and its SHA-256
- Master prompt sections 11–18

## 6. Current implementation state

The repository contains the verified orchestration Harness and project-scoped
agent configuration. It has no Tuist manifest, application target, Swift
modules, or G0 build/test baseline.

## 7. Changed and new files

Only these paths are allowed:

```text
.gitignore
Project.swift
Workspace.swift
Tuist/README.md
Config/Debug.xcconfig
Config/Release.xcconfig
Config/Entitlements/ShapeRoom.entitlements
Config/CloudKit/ShapeRoomCloudKitConfiguration.example.json
Config/PrivacyInfo.xcprivacy
Documentation/Contracts/DomainContract.v0.1.md
Documentation/Contracts/Ownership.v0.1.md
App/ShapeRoomApp.swift
App/RootView.swift
Harness/tests/test_g0_bootstrap.sh
Modules/{Domain,AppCore,DesignSystem,ShapeIntelligence,RouteCore,WorkoutTracking,PrivacyKit,ShareKit,RoomData,CloudData,PurchaseKit,AfterpaceBridge,FeatureOnboarding,FeatureCreate,FeatureRun,FeatureRooms,FeatureResult,FeaturePaywall,FeatureProfile}/Sources/**
Modules/{Domain,AppCore,DesignSystem,ShapeIntelligence,RouteCore,WorkoutTracking,PrivacyKit,ShareKit,RoomData,CloudData,PurchaseKit,AfterpaceBridge,FeatureOnboarding,FeatureCreate,FeatureRun,FeatureRooms,FeatureResult,FeaturePaywall,FeatureProfile}/Tests/**
.notdone/proofs/SR-G0-T01/**
```

Generated `.xcodeproj` and `.xcworkspace` artifacts are ignored and never
committed. This is a frozen, sequential Wave 0 exception authorizing the G0
Terra worker to create the listed ROOT-owned manifests, configs, and contracts.
The exception expires when `SR-G0-T01` is integrated; later workers must use
manifest change requests.

## 8. Files that must not change

Harness production code, existing Harness fixtures/proofs, `.notdone` global
contracts, previous plans, product baseline, completion contract, and all
project agent files are frozen during the implementation task.

## 9. Data model

All declarations below are public. Value types conform to `Codable`,
`Equatable`, `Hashable`, and `Sendable`; `DomainError` conforms to `Error`,
`Equatable`, and `Sendable`.

```swift
struct ShapeID { let rawValue: UUID }
struct RouteID { let rawValue: UUID }
struct RoomID { let rawValue: UUID }
struct CompletionID { let rawValue: UUID }
struct NormalizedPoint { let x: Double; let y: Double }
struct NormalizedStroke { let id: UUID; let points: [NormalizedPoint] }
struct NormalizedPath { let strokes: [NormalizedStroke] }
struct GeographicPoint { let latitude: Double; let longitude: Double }
struct LocalRoutePath { let points: [GeographicPoint] }

enum ShapeTemplate: String {
  case heart, star, dog, cat, lightning, crown, fish, initial, customSketch
}
enum ShapeOrigin: String { case template, sketch, intent }
enum RouteGenerationMode: String { case standard, enhanced }

struct ShapeSpec {
  let id: ShapeID
  let template: ShapeTemplate?
  let origin: ShapeOrigin
  let normalizedPath: NormalizedPath
  let version: Int
}
struct RouteGenerationRequest {
  let shapeSpec: ShapeSpec
  let mode: RouteGenerationMode
  let candidateLimit: Int
}
struct RouteCandidate {
  let id: RouteID
  let normalizedPath: NormalizedPath
  let localPath: LocalRoutePath
  let estimatedDistanceMeters: Double
  let score: Double
}
struct RouteCapsule {
  let version: Int
  let shapeID: ShapeID
  let routeID: RouteID
  let normalizedPath: NormalizedPath
  let estimatedDistanceMeters: Double
}
enum DomainError {
  case unsupportedVersion, nonFiniteCoordinate, coordinateOutOfRange
  case invalidStrokeCount, invalidPointCount, invalidCandidateLimit
  case invalidDistance, invalidScore, invalidCapsule
}
```

Contract invariants: version is exactly 1; normalized coordinates are finite
and within `0...1`; latitude is finite `-90...90`; longitude is finite
`-180...180`; stroke count is `1...16`; each stroke and local route has
`2...2048` points; candidate limit is `1...5`; distance and score are finite
positive values. The contract rejects invalid values and never silently
repairs them. Geographic values are local-only route-planning data. They must
never enter `RouteCapsule`, CloudKit shared records, or normalized room recap.
Images, unredacted intent text, credentials, recorded workout samples, and
CloudKit records cannot appear in a Domain value.

## 10. APIs and protocols

```swift
public protocol ShapeSpecValidating: Sendable {
  func validate(_ spec: ShapeSpec) throws
}
public protocol RouteProviding: Sendable {
  func generate(_ request: RouteGenerationRequest) async throws -> [RouteCandidate]
}
public protocol RouteCapsuleCoding: Sendable {
  func encode(_ capsule: RouteCapsule) throws -> Data
  func decode(_ data: Data) throws -> RouteCapsule
}
```

Domain imports Foundation only. `CloudData` may expose stable CloudKit-shaped
protocols, mocks, and configuration value types, but G0 must not access
`CKContainer` or execute a query, save, fetch, or share.

Every public value has an explicit public initializer. Initializers for
normalized points/paths, geographic points/local paths, `ShapeSpec`, requests,
candidates, and capsules throw `DomainError` on invariant failure. Their custom
`init(from:)` decodes raw fields and delegates to the same validated
initializer, so decoding cannot bypass validation. Encoding remains canonical.

## 11. State flow

`ShapeRoomApp` creates `RootView`. `RootView` owns only local tab selection and
renders stable placeholder roots for Create, Run, Rooms, and Me. It starts no
permissions, network, cloud, health, location, notification, or purchase flow.

## 12. Dependency DAG

```text
Domain: —
DesignSystem: —
PrivacyKit: —
AppCore: Domain, PrivacyKit
ShapeIntelligence: Domain, PrivacyKit
RouteCore: Domain, PrivacyKit, ShapeIntelligence
WorkoutTracking: Domain, PrivacyKit
ShareKit: Domain, PrivacyKit
RoomData: Domain, PrivacyKit, ShareKit
CloudData: Domain, PrivacyKit, ShareKit, RoomData
PurchaseKit: Domain
AfterpaceBridge: Domain, PrivacyKit
FeatureOnboarding: AppCore, DesignSystem, Domain, PrivacyKit
FeatureCreate: AppCore, DesignSystem, Domain, ShapeIntelligence, RouteCore, PurchaseKit, ShareKit
FeatureRun: AppCore, DesignSystem, Domain, RouteCore, WorkoutTracking, PrivacyKit, ShareKit
FeatureRooms: AppCore, DesignSystem, Domain, RoomData, PurchaseKit, ShareKit
FeatureResult: AppCore, DesignSystem, Domain, RoomData, PurchaseKit, ShareKit, AfterpaceBridge
FeaturePaywall: AppCore, DesignSystem, PurchaseKit
FeatureProfile: AppCore, DesignSystem, Domain, PrivacyKit, PurchaseKit, AfterpaceBridge
ShapeRoom: FeatureOnboarding, FeatureCreate, FeatureRun, FeatureRooms, FeatureResult, FeaturePaywall, FeatureProfile, CloudData
```

## 13. Concurrency

Public protocols remain `Sendable`; the skeleton creates no long-lived task,
shared mutable state, actor hop, callback bridge, or unstructured concurrency.

## 14. Error handling

G0 Domain errors are finite and non-sensitive. Build verification fails closed
for contract drift, missing targets, forbidden dependencies, or unavailable
required tools. The app shell does not swallow an operational error because it
performs no operational work.

## 15. Privacy

`PrivacyInfo.xcprivacy` declares tracking disabled and no collected data for
this skeleton. Planned geographic candidate points remain in memory and are
neither recorded nor transmitted. The CloudKit example configuration contains
only a clearly fake container placeholder and database intent, never
credentials.

## 16. Entitlements

The entitlement file is setup-only, uses placeholder iCloud/CloudKit intent,
and is not production evidence. The G0 app target does not set
`CODE_SIGN_ENTITLEMENTS`; Debug and Release set `CODE_SIGNING_ALLOWED=NO` and
`CODE_SIGNING_REQUIRED=NO`. Thus the automated simulator build is explicitly
unsigned and entitlement-free. No Apple-account validation is part of G0.

## 17. Migration

No persisted schema exists. Domain and Route Capsule versions start at 1.
Later changes require a new frozen contract and explicit migration plan.

## 18. Edge cases

- Empty strokes/routes, NaN/infinite/out-of-range normalized or geographic
  coordinates, excessive strokes or points, invalid candidate limits,
  non-positive distance/score, unsupported versions, decoded invariant bypass,
  malformed capsules, accidental geographic fields in a capsule, missing
  toolchain/simulator, target count drift, cycles, forbidden imports, server
  markers, or secret markers.

## 19. Tests

- Exactly one test bundle for every required module.
- Domain tests exercise valid normalized/local values, every invariant
  category, validated decoding, and capsule exclusion of local geography.
- Other module tests assert the target imports and placeholder boundary.
- Static verifier checks one app, 19 modules, 19 tests, iOS 18, exact DAG,
  frozen public Domain names, no forbidden server/Firebase/credential marker,
  no geographic capsule field, and ownership paths.
- An explicit shared `ShapeRoom` scheme includes all 19 XCTest targets in its
  test action so a single test command executes them.

## 20. Verification commands

`Harness/tests/test_g0_bootstrap.sh` runs:

```text
tuist generate --no-open
xcrun simctl list devices available --json
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" build-for-testing
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" test-without-building
git diff --check
```

Exit `0` means PASS; `1` means source/build/test/contract failure; `3` means a
required local tool or simulator is unavailable. The script selects the first
available iOS simulator UDID (preferring an iPhone) and records the resolved
name and UDID. No manual test is permitted.

## 21. Expected proof

```text
.notdone/proofs/SR-G0-T01/baseline.txt
.notdone/proofs/SR-G0-T01/changed-files.txt
.notdone/proofs/SR-G0-T01/exit-codes.json
.notdone/proofs/SR-G0-T01/model-attestation.json
.notdone/proofs/SR-G0-T01/self-verification.md
.notdone/proofs/SR-G0-T01/stdout.log
.notdone/proofs/SR-G0-T01/stderr.log
.notdone/proofs/SR-G0-T01/test-commands.md
.notdone/proofs/SR-G0-T01/handoff.md
.notdone/proofs/SR-G0-T01/verification.json
.notdone/proofs/SR-G0-T01/final-status.txt
```

## 22. Rollback

Before integration, discard only this task's worktree. After integration,
revert the single G0 integration commit; generated ignored project artifacts
can be regenerated and are never authoritative.

## 23. Known uncertainty

An installed iOS Simulator runtime is required. The verifier selects the first
available iPhone, falling back to another available iOS simulator, and records
the resolved destination. Placeholder iCloud entitlements are intentionally
not attached to the unsigned G0 target; the source file and contract remain.

## 24. Contract deviation

The user explicitly replaced Luna/Max execution with Terra/High for speed.
`SR-MODEL-T02` committed and passed that capability/routing override before
this implementation gate. The ROOT-owned file writes are a one-task Wave 0
delegate exception. No product, privacy, server, or module contract deviation
is requested.

## 25. Implementation order

1. Manifest/config/ignore files.
2. Foundation-only Domain contract and tests.
3. Remaining 18 module skeletons and tests in DAG order.
4. Credential-free CloudKit boundary.
5. Four-tab app shell.
6. Static/build/test verifier and proof.

## 26. Completion criteria

- Only allowed paths changed.
- Tuist generates one app, 19 module targets, and 19 module test targets.
- The declared DAG is acyclic and matches this plan.
- The shared scheme contains all 19 test bundles.
- Build-for-testing and test-without-building pass on a local simulator.
- Static contract scan and `git diff --check` pass.
- Terra High attestation and proof are coherent.
- Sol xhigh independent verifier returns PASS.

## 27. Model attestation

```yaml
agent_name: TERRA_PLAN_AUTHOR
task_id: SR-G0-T01-P
requested_model: gpt-5.6-terra
resolved_model: gpt-5.6-terra
requested_reasoning: high
resolved_reasoning: high
plan_mode: compatibility-fallback-read-only
sandbox_mode: read-only
baseline_commit: 5f7e749de0f5521df9aea9bbd7233049fa563261
worktree: /Users/bbdyno/Repository/ShareRoom
human_verification: false
```

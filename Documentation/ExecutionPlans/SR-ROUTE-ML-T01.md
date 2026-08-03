# SR-ROUTE-ML-T01 — Wave 2 Route / ML ExecPlan

Author: `TERRA_PLAN_AUTHOR` (`gpt-5.6-terra`, `high`)  
Worker: `ROUTE_ML_WORKER` (`gpt-5.6-terra`, `high`)  
Verifier: `INTEGRATION_VERIFIER` (`gpt-5.6-sol`, `xhigh`)  
Parent: `SR-MVP-002`; planning baseline: `37346a4a844c4c9eb1b8e1e9e77604b2a09f0109`; human verification: `false`.

## 1. Goal

Implement deterministic offline shape creation, synthetic local route planning, scoring/validation, capability resolution, planned-course privacy masking, a versioned share envelope, and Demo fixtures without changing frozen Domain or the module DAG.

## 2. User-visible outcome

Callers can select Heart, Star, Dog, Cat, Lightning, Crown, Fish, or a local initial; normalize a valid sketch; obtain repeatable local candidates; and share a normalized capsule or an explicit endpoint-masked planned route. A fixed heart Demo is offline and repeatable.

## 3. Non-goals

No Domain/manifest/feature/UI change; real `MKDirections`, map network, GPS recording, safety/directions claim, CloudKit/CKShare, StoreKit, server, raw workout samples, quota persistence, actual Foundation Models/Core ML/Vision integration, beta/guessed API, or human test.

## 4. Baseline commit

Implementation starts only from the later plan-approval gate based on `37346a4a844c4c9eb1b8e1e9e77604b2a09f0109`; record gate SHA and this plan SHA before editing. Reconcile a stale baseline before work.

## 5. Frozen inputs

- `ProductBaseline.v0.2.md`, `DomainContract.v0.1.md`, `Ownership.v0.1.md`
- `PRD.v0.1.md`, `RoomMechanics.v0.1.md`, `Monetization.v0.1.md`
- `UXPrinciples.v0.1.md`, `NavigationAndScreens.v0.1.md`, `StateAccessibilityMotion.v0.1.md`, `DesignTokens.v0.1.md`
- `SR-G0-T01.md`, master prompt §§15–18, and this approved plan/SHA.

## 6. Current implementation state

Domain v1 already owns validated `ShapeSpec`, normalized/local geometry, `RouteCandidate`, `RouteCapsule`, and `RouteProviding`. ShapeIntelligence, RouteCore, PrivacyKit, and ShareKit are Foundation bootstrap markers. Fixed dependencies are `PrivacyKit: —`; `ShapeIntelligence: Domain, PrivacyKit`; `RouteCore: Domain, PrivacyKit, ShapeIntelligence`; `ShareKit: Domain, PrivacyKit`. PrivacyKit therefore remains Domain-free.

## 7. Changed and new files

```text
Modules/ShapeIntelligence/Sources/**
Modules/ShapeIntelligence/Tests/**
Modules/RouteCore/Sources/**
Modules/RouteCore/Tests/**
Modules/PrivacyKit/Sources/**
Modules/PrivacyKit/Tests/**
Modules/ShareKit/Sources/**
Modules/ShareKit/Tests/**
.notdone/proofs/SR-ROUTE-ML-T01/**
```

Expected source split: Shape templates/normalization/transforms/intent adapter; RouteCore synthetic provider/scoring/validation/capabilities/MapKit adapter/Demo fixtures; PrivacyKit mask; ShareKit envelope. Consolidation is allowed only within these directories.

## 8. Files that must not change

`Modules/Domain/**`, `Project.swift`, `Workspace.swift`, all contracts/docs except this plan, all app/features/other modules, Harness/scripts, `.codex/**`, global `.notdone` state, generated Xcode artifacts, and every non-section-7 path. A needed Domain or manifest change is `CONTRACT_CHANGE_REQUIRED`.

## 9. Data model

All public values are immutable `Codable`, `Equatable`, `Sendable` (and `Hashable` where possible); decoders delegate to validated initializers. Errors are typed/non-sensitive.

```swift
// ShapeIntelligence
public struct TemplateShapeRequest: Sendable { let template: ShapeTemplate; let initial: Character? }
public struct RawCanvasPoint: Sendable { let x: Double; let y: Double }
public struct SketchStrokeInput: Sendable { let points: [RawCanvasPoint] }
public struct SketchNormalizationResult: Sendable {
  let normalizedPath: NormalizedPath; let sourcePointCount: Int
  let outputPointCount: Int; let appliedSteps: [SketchNormalizationStep]
}
public enum SketchNormalizationStep: String, Codable, Sendable { case translate, scalePreservingAspect, resample, simplify }
public struct ShapeTransform: Codable, Equatable, Hashable, Sendable { let rotationRadians: Double; let mirrorHorizontally: Bool }
public struct NormalizedShapeAnchor: Codable, Equatable, Hashable, Sendable { let kind: NormalizedShapeAnchorKind; let point: NormalizedPoint }
public enum NormalizedShapeAnchorKind: String, Codable, Sendable { case start, end, corner }
public struct ShapeIntent: Codable, Equatable, Sendable { let suggestedTemplate: ShapeTemplate?; let confidence: Double }

// RouteCore
public struct RoutePlanningContext: Codable, Equatable, Sendable { let anchor: GeographicPoint; let targetDistanceMeters: Double; let headingDegrees: Double }
public struct RouteScore: Codable, Equatable, Sendable { let shapeFidelity: Double; let distanceFit: Double; let complexityPenalty: Double; let total: Double }
public enum RouteFeasibility: Codable, Equatable, Sendable { case feasible(RouteScore), unavailable(RoutePlanningIssue) }
public enum RoutePlanningIssue: Error, Equatable, Sendable { case invalidContext, noCandidate, providerUnavailable, invalidCandidate, unsupportedCapability }
public enum RouteEntitlement: String, Codable, Sendable { case free, pro, precisionTrial }
public struct RouteCapabilityRequest: Codable, Equatable, Sendable { let mode: RouteGenerationMode; let requestedCandidateLimit: Int; let entitlement: RouteEntitlement }
public struct RouteCapability: Codable, Equatable, Sendable { let isAvailable: Bool; let maximumCandidateLimit: Int; let reason: RouteCapabilityReason? }
public enum RouteCapabilityReason: String, Codable, Sendable { case none, requiresProOrTrial, candidateLimitExceeded }
public struct DemoRouteFixture: Sendable { let shapeSpec: ShapeSpec; let request: RouteGenerationRequest; let planningContext: RoutePlanningContext; let candidate: RouteCandidate }

// PrivacyKit (Domain-free)
public struct PlannedCoursePoint: Codable, Equatable, Hashable, Sendable { let latitude: Double; let longitude: Double }
public struct PlannedCoursePolyline: Codable, Equatable, Sendable { let points: [PlannedCoursePoint] }
public struct PrivacyMaskPolicy: Codable, Equatable, Sendable { let endpointTrimMeters: Double; let coordinateDecimalPlaces: Int }
public struct MaskedPlannedCourse: Codable, Equatable, Sendable { let version: Int; let points: [PlannedCoursePoint]; let appliedEndpointTrimMeters: Double; let coordinateDecimalPlaces: Int }
public enum PrivacyMaskError: Error, Equatable, Sendable { case invalidCoordinate, invalidPolicy, routeTooShortToMask, invalidPolyline }

// ShareKit
public enum SharedRouteMode: String, Codable, Sendable { case normalizedOnly, sameCourseFollow }
public struct SharedPlannedRoute: Codable, Equatable, Sendable { let version: Int; let mode: SharedRouteMode; let capsule: RouteCapsule; let plannedCourse: MaskedPlannedCourse? }
public enum SharedPlannedRouteError: Error, Equatable, Sendable { case unsupportedVersion, invalidMode, invalidCourse, invalidEnvelope }
```

`TemplateShapeRequest.initial` is exactly one transient ASCII `A...Z` only for `.initial`; it is not stored/encoded/logged/returned by `ShapeSpec` or ShareKit. v1 mask policy allows trim `50...1_000m` and `4...6` decimals. Geographic points are finite in frozen bounds; all polylines have `2...2048` points. Envelope v1 requires no course for `normalizedOnly`, and a valid mask for `sameCourseFollow`.

## 10. APIs and protocols

```swift
public protocol ShapeTemplateProviding: Sendable { func makeShape(_ request: TemplateShapeRequest) throws -> ShapeSpec }
public protocol SketchNormalizing: Sendable { func normalize(_ strokes: [SketchStrokeInput]) throws -> SketchNormalizationResult }
public protocol ShapeAnchorGenerating: Sendable { func anchors(for path: NormalizedPath) throws -> [NormalizedShapeAnchor] }
public protocol ShapeIntentInterpreting: Sendable { func interpretLocally(text: String) async throws -> ShapeIntent }
public struct SyntheticRouteProvider: RouteProviding { public init(context: RoutePlanningContext); public func generate(_ request: RouteGenerationRequest) async throws -> [RouteCandidate] }
public protocol RouteCandidateScoring: Sendable { func score(candidate: RouteCandidate, request: RouteGenerationRequest, context: RoutePlanningContext) throws -> RouteScore }
public protocol RouteCandidateValidating: Sendable { func validate(candidate: RouteCandidate, request: RouteGenerationRequest, context: RoutePlanningContext) throws -> RouteFeasibility }
public protocol RouteCapabilityResolving: Sendable { func resolve(_ request: RouteCapabilityRequest) -> RouteCapability }
public protocol MapRoutePlanning: Sendable { func generate(_ request: RouteGenerationRequest, context: RoutePlanningContext) async throws -> [RouteCandidate] }
public protocol PlannedCourseMasking: Sendable { func mask(_ source: PlannedCoursePolyline, policy: PrivacyMaskPolicy) throws -> MaskedPlannedCourse }
public protocol SharedPlannedRouteCoding: Sendable { func encode(_ route: SharedPlannedRoute) throws -> Data; func decode(_ data: Data) throws -> SharedPlannedRoute }
public struct RouteCapsuleFactory: Sendable { public func makeCapsule(from candidate: RouteCandidate, shapeID: ShapeID) throws -> RouteCapsule }
```

Concrete defaults are `DefaultShapeTemplateProvider`, `DefaultSketchNormalizer`, `DefaultShapeAnchorGenerator`, `UnavailableShapeIntentInterpreter`, `DefaultRouteCandidateScorer`, `DefaultRouteCandidateValidator`, `DefaultRouteCapabilityResolver`, `MapKitRouteProvider`, `PlannedCoursePrivacyMasker`, and `JSONSharedPlannedRouteCodec`. No protocol accepts recorded samples or CloudKit types.

## 11. State flow

`template/sketch → validated normalized ShapeSpec → optional transform/anchors → pure capability answer → SyntheticRouteProvider → score+validate → capsule → explicit same-course opt-in only → privacy mask → share envelope`.

Template library produces bounded (`0.04...0.96`) stylized deterministic outlines for all seven named shapes and initial glyphs; `.customSketch` is rejected there. Sketch normalizer rejects invalid/zero extent/over-16/under-2 input, translates, aspect-preserving scales with 4% padding, arc-length resamples to `2...128` points/stroke, RDP-simplifies at `0.0075`, preserves endpoints, and reports every applied pre-canonical operation. It never clamps/repaints a canonical path.

Transforms rotate about `(0.5,0.5)` and reject nonfinite/out-of-bounds output. Anchors return start/end plus up to ten highest-curvature interior points, tie-broken stroke then index, never geographic.

Synthetic routing projects the normalized path in a local tangent plane about context anchor. Scale is `targetDistance/normalizedArcLength`; candidate heading is `heading + index×7°`; meters become lat/lon using radius `6_371_000` and `cos(latitude)`. Candidate IDs are stable FNV-1a-derived UUID bytes from canonical request/context/index with RFC4122 bits set—never `UUID()`, time, or randomness. It returns ordered `0..<candidateLimit` exactly.

Score uses haversine length: `fidelity=1`, `distanceFit=max(0,1-abs(actual-target)/target)`, `complexity=min(1,(pointCount-2)/2046)`, `total=max(0.01,min(100,100*(.70*fidelity+.30*distanceFit-.10*complexity)))`. Validator requires exact normalized-path equality, valid local path, finite positive length/score, and ±2% target fit; otherwise no candidate, never safety/runnability claim.

Resolver is pure: Free standard=exactly 1; Pro standard and Pro enhanced=exactly 3...5; enhanced otherwise requires Pro or the one lifetime precision trial, whose fixture policy is exactly 1 candidate. It rejects/marks unavailable, never coerces, purchases, consumes quota, or shows paywall. `MapKitRouteProvider` may conditionally import stable MapKit but always throws `providerUnavailable` here—no `MKDirections`, geocoding, or I/O. `UnavailableShapeIntentInterpreter` throws unavailable without logging/persisting/returning raw text; no Foundation Models import.

Masker trims/interpolates both endpoints by explicit policy using haversine distance, preserves interior planned points, rounds with `pow(10, decimals)`, and fails if fewer than two points survive. It accepts only planned course geometry, discards source, stores/logs nothing. `DemoRouteFixtures.heart()` is Heart/standard/one candidate/fixed `(0,0)` anchor/1000m/0° and its share route is normalized-only.

## 12. Dependency DAG

```text
Domain: — (frozen)
PrivacyKit: —
ShapeIntelligence: Domain, PrivacyKit
RouteCore: Domain, PrivacyKit, ShapeIntelligence
ShareKit: Domain, PrivacyKit
```

RouteCore may locally adapt `LocalRoutePath` to PrivacyKit planned geometry; ShareKit consumes only Domain capsule plus already-masked PrivacyKit value and never imports RouteCore. No cycles or Feature/CloudKit/RoomData/WorkoutTracking/StoreKit/HealthKit imports.

## 13. Concurrency

Values/protocols are `Sendable`; operations are pure/local. Async exists only for future provider/intent boundaries; synthetic returns directly, no detached task/global mutable state/timer/cache. Cancellation propagates without partial output.

## 14. Error handling

Fail closed for invalid input/decode/version/candidate/mask/envelope/provider. Errors contain no coordinates, route IDs, bytes, raw text, or account data. Preserve valid draft shape for caller recovery; corrupt envelope reveals no payload.

## 15. Privacy

Domain `ShapeSpec`/`RouteCapsule` remain normalized only. Optional masked planned course is allowed exclusively inside `SharedPlannedRoute(.sameCourseFollow)` after explicit caller choice; it is not completion evidence. No recorded GPS type/API/field/fixture/codec/persistence exists. Normalized-only JSON must omit `latitude`, `longitude`, `recorded`, `sample`, `intent`, `image`, `credential`, and CloudKit markers.

## 16. Entitlements

No entitlement/privacy-manifest/signing/account/capability modification. Map/Foundation adapters are non-executing availability boundaries; external evidence cannot be claimed.

## 17. Migration

Domain and RouteCapsule stay v1. New mask/envelope decode v1 only and reject other versions. No persisted schema. Future format change requires frozen-contract revision/migration. Normalized capsule remains remix/same-shape data, not Follow promise.

## 18. Edge cases

Templates/initial/customSketch; all sketch invalidity and endpoint preservation; transform bounds/anchor ties; context/arc/score/UUID/order/distance-fit; Free/Pro/trial table; short/duplicate/interpolated/malformed privacy paths; envelope version/mode/corruption; forbidden markers; unavailable adapters; cancellation; deterministic Demo/no I/O.

## 19. Tests

Keep one XCTest bundle per owned module.

- ShapeIntelligence: all templates, metadata/bounds/determinism, initial privacy, sketch rejection/known normalization, transform/anchors, unavailable intent.
- RouteCore: known synthetic Heart, exact repeat equality/order/count/score, validator matrix, capability table with Free standard exactly `1`, Pro standard/enhanced accepting only `3...5` and rejecting `1`, `2`, and `6`, trial enhanced exactly `1`, MapKit unavailable, Demo normalized-only, static no `UUID()`/time/randomness scan.
- PrivacyKit: coordinates/policy, trim/interpolation/rounding, endpoint exclusion, too-short/decode failure/no raw source storage.
- ShareKit: capsule factory, v1 round trip, mode/version/corrupt rejection, same-course requirement, normalized-only forbidden-field scan, no recorded/raw-intent fields.

No device/network/account/human test is allowed.

## 20. Verification commands

```text
git diff --check
tuist generate --no-open
xcrun simctl list devices available --json
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" build-for-testing
xcodebuild -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=$RESOLVED_SIMULATOR_UDID" test-without-building
! rg -n 'FoundationModels|MKDirections|CLLocationManager|CKContainer|recorded.*sample|UUID\\(\\)' Modules/{ShapeIntelligence,RouteCore,PrivacyKit,ShareKit}/Sources
git diff --name-only <implementation-baseline>...HEAD
```

The leading `!` makes a zero-match scan explicit shell success (`0`) and turns any forbidden match into failure (`1`); record the empty result. Exit 0=pass, 1=source/build/test/contract failure, 3=required tool/simulator unavailable. Sol independently reads diffs/proof and reruns static checks.

## 21. Expected proof

```text
.notdone/proofs/SR-ROUTE-ML-T01/baseline.txt
.notdone/proofs/SR-ROUTE-ML-T01/changed-files.txt
.notdone/proofs/SR-ROUTE-ML-T01/exit-codes.json
.notdone/proofs/SR-ROUTE-ML-T01/model-attestation.json
.notdone/proofs/SR-ROUTE-ML-T01/self-verification.md
.notdone/proofs/SR-ROUTE-ML-T01/stdout.log
.notdone/proofs/SR-ROUTE-ML-T01/stderr.log
.notdone/proofs/SR-ROUTE-ML-T01/test-commands.md
.notdone/proofs/SR-ROUTE-ML-T01/privacy-static-check.txt
.notdone/proofs/SR-ROUTE-ML-T01/determinism-results.json
.notdone/proofs/SR-ROUTE-ML-T01/handoff.md
.notdone/proofs/SR-ROUTE-ML-T01/verification.json
.notdone/proofs/SR-ROUTE-ML-T01/final-status.txt
```

Plan proof now contains only `plan-hash.txt` and `model-attestation-plan.json`.

## 22. Rollback

Before integration discard only this worktree; afterward revert its one commit. No schema/generated/remote/account/server cleanup exists. Never reset another workstream.

## 23. Known uncertainty

Simulator availability covers only ordinary workspace tests. Physical GPS, real MapKit results, Foundation Models, Core ML/Vision quality, terrain/road safety, and Apple-account support are unverified and must remain unavailable, not inferred.

## 24. Contract deviation

None. User-approved Terra High replaces Luna; Sol xhigh verifies. Domain, DAG, CloudKit-only remote policy, normalized capsule, explicit planned-course share boundary, Free/Pro rules, and no-human rule remain fixed. Server/raw location/unmasked course/manifest/Domain requests require contract change.

## 25. Implementation order

1. Shape templates/normalizer/transforms/anchors/unavailable intent plus tests.
2. Route context/capabilities/synthetic provider/scorer/validator/MapKit boundary/Demo.
3. Domain-free privacy mask plus tests.
4. Capsule factory/v1 envelope/codec plus tests.
5. Automated checks/proof/no-commit handoff; Sol review; at most two focused retry cycles.

## 26. Completion criteria

Only section-7 paths changed; all named templates/sketchs/determinism work; invalidity fails closed; capability is pure; normalized share has no geo/prohibited fields; same-course uses only masked planned course; no recorded GPS/external I/O/guessed APIs; automated checks pass when environment exists; proof is coherent; Sol returns PASS; human=false.

## 27. Model attestation

```yaml
agent_name: TERRA_PLAN_AUTHOR
task_id: SR-ROUTE-ML-T01-P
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

# ShapeRoom rebuild verification

## Current state

`REBUILD_IMPLEMENTED_RUNTIME_PARTIAL_EXTERNAL_UNVERIFIED`

This document does not claim that ShapeRoom is complete. The source now contains working local
creation, planned-route import, and interactive Room operations, but multiple live MapKit areas and
a two-account CloudKit journey still require runtime evidence.

## Route creation

- Template geometry includes Heart, Star, Dog, Cat, Fish, Lightning, and Crown.
- The default road search is 5 km because arbitrary silhouettes rarely fit a 1 km walking-road
  graph. A bounded recognisable alternative outside the selected distance is labelled with its
  actual distance before save instead of being silently discarded.
- Canvas y is converted correctly to geographic north; open sketches are not forced closed.
- Route fidelity uses arc-length sampling, local metric projection, and rotation-tolerant ordered
  silhouette comparison. Live road paths below 0.75 shape fidelity are rejected instead of being
  labelled as the requested shape; distance fit cannot make an unrecognizable route pass.
- A generated candidate exposes `Generate another route`. Each retry clears stale candidate state
  and rotates the road search, while saving resets Create for the next route without discarding the
  selected shape, distance, or location.
- Text and Korean/English shape names create an actual `ShapeSpec`; A–Z creates an initial.
- Single-stroke drawing is connected for free creation. Multi-stroke drawing is connected to the
  enhanced path and retains up to 16 strokes.
- GPX and TCX can be imported as a planned route in Create and saved without consuming generation
  quota. FIT planned-route import remains unavailable.
- Image-to-shape creation is not connected and is not presented as a working Create option.

## Private Rooms

- A created CloudKit `CKShare` invitation URL is retained and exposed through `ShareLink`.
- Invitation URLs use a complete-file-protection local store. Private and accepted shared zones are
  rediscovered after relaunch, and fetched challenge versions are rebound before the next write.
- Accepted invitation metadata is processed by `CKAcceptSharesOperation`, the accepted zone is
  registered with the composed CloudData transport, and its Room records are refreshed.
- Challenge start, submission close, reveal, and archive controls call the typed repository.
- Eligible local results require an explicit Submit tap and publish normalized artwork only.
- Visible results expose reaction controls. Member rows expose report and block controls.
- No custom server or public social discovery was introduced.

## Debug Pro testing

- Debug builds expose an explicit `Enable Pro test mode` control in Me. It changes the injected
  entitlement provider for Create and Rooms without creating or restoring a StoreKit transaction.
- UI automation can launch with `-ShapeRoomDebugProMode` to force the override on or
  `-ShapeRoomDebugProModeOff` to force it off. Local development can also set
  `SHAPEROOM_DEBUG_PRO=1`.
- The override provider and its profile control are compiled only under `DEBUG`; Release builds
  continue to use `StoreKitPurchaseProvider` directly.

## Verified in this pass

- `tuist generate --no-open`: PASS.
- Debug UI-test build and generic Release iOS Simulator build of the `ShapeRoom` scheme: PASS.
- Focused RouteCore, ShapeIntelligence, FeatureCreate, WorkoutFileImportKit, RoomData, CloudData,
  PublishedResultKit, FeatureRooms, PurchaseKit, and FeatureProfile suites: 70 passed, 4 CloudKit
  integration tests skipped, 0 failed.
- Debug Pro UI automation enabled the override in Me, relaunched with the explicit debug flag, and
  verified that the paid multi-line Create control was unlocked without a StoreKit transaction:
  PASS.
- An earlier Live MapKit diagnostic at Seoul City Hall produced a 5.01 km Heart candidate with
  0.615 silhouette fidelity. The former 0.60 floor admitted it, but the later installed-app visual
  review showed that this quality band is not reliable enough; the current 0.75 gate rejects it.
- Before tightening the fidelity gate, a fresh installed app generated two consecutive Heart
  candidates through the explicit retry control: 6.1 km/67 and 6.7 km/71. Both complete outlines
  stayed inside the measured map bounds and the second route differed from the first, but neither
  was visually identifiable as a heart. They are retained as negative quality evidence, not a
  successful Heart claim.
- With the 0.75 fidelity gate, a fresh installed app kept the generation overlay visible throughout
  the 3.27-second search and rejected those low-quality road paths. The complete two-line failure
  guidance, composer, map, and tab bar remained inside the safe area with no stale route shown.
- Focused FeatureCreate tests pass 8/8, including saved-route reset, rotated retry, and viewport
  containment. RouteCore regression coverage now rejects a coarse polygon that the earlier 0.60
  threshold could mislabel as a heart.
- The monolithic scheme test run compiled and started but Xcode's test runner stalled while
  materializing workers and saving the result record. It was interrupted; a clean monolithic PASS
  is not claimed.

## Still requiring evidence

- A road-valid, visually identifiable Heart/Star/Dog/Cat/Fish output in multiple neighborhoods.
- GPX/TCX import through the system document picker, followed by save and relaunch.
- Two real iCloud accounts: invite, accept, app relaunch, challenge refresh, result reveal,
  reaction, report, and block.
- CloudKit production schema and public report write permission.
- StoreKit sandbox, HealthKit on physical device, outdoor guidance, notifications, and AFTERPACE.

The final state may move to a completion label only after these runtime and external checks pass.

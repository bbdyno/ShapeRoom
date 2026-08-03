# SR-DESIGN-SYSTEM-T01 automated verification

1. `tuist generate --no-open` — exit 0.
2. `xcodebuild -quiet -workspace ShapeRoom.xcworkspace -scheme ShapeRoom -destination "platform=iOS Simulator,id=ACAF054E-A2F6-4925-A418-46A3B27F7CBD" -only-testing:DesignSystemTests test` — exit 0.
3. Negated forbidden-import scan for CloudKit/CoreLocation/HealthKit/MapKit/StoreKit/network/Firebase/key/container markers — exit 0 (no matches).
4. `git diff --check` — exit 0.

No account, network, CloudKit, StoreKit, location permission, or human verification was used.

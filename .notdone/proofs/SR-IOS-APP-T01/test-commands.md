# Automated verification

- Initial `Harness/tests/test_g0_bootstrap.sh` exited 65 because owned bootstrap tests still referenced removed boundary marker declarations.
- Restored compatibility marker declarations in each owned module without changing their new APIs.
- Retry `Harness/tests/test_g0_bootstrap.sh` exited 0: `G0 bootstrap: PASS`.
- `! rg -n 'CKContainer|MKDirections|requestAuthorization|Product\\.purchase|HKHealthStore|CLLocationManager|recorded.*sample' App Modules/{AppCore,FeatureOnboarding,FeatureCreate,FeatureRun,FeatureRooms,FeatureResult,FeaturePaywall,FeatureProfile,WorkoutTracking,PurchaseKit,AfterpaceBridge}/Sources` exited 0 with no matches.
- `git diff --check` exited 0.
- Sol-blocker resolution `Harness/tests/test_g0_bootstrap.sh` exited 0: `G0 bootstrap: PASS`.
- Final localization fix: `xcodebuild -project ShapeRoom.xcodeproj -target FeatureCreate -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO SYMROOT=/tmp/... OBJROOT=/tmp/... -quiet` exited 0; `git diff --check` exited 0.

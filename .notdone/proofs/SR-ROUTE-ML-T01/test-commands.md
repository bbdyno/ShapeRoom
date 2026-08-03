# Automated commands

- `tuist generate --no-open` — exit 0.
- `xcodebuild -project ShapeRoom.xcodeproj -target RouteCore -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO -quiet` — exit 0.
- `xcodebuild -project ShapeRoom.xcodeproj -target ShareKit -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO -quiet` — exit 0.
- `xcodebuild -project ShapeRoom.xcodeproj -target RouteCoreTests -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO -quiet` — exit 0.
- `xcodebuild -project ShapeRoom.xcodeproj -target ShareKitTests -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO -quiet` — exit 0.
- `xcodebuild -project ShapeRoom.xcodeproj -target ShapeIntelligenceTests -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO -quiet` — exit 0.
- `xcodebuild -project ShapeRoom.xcodeproj -target PrivacyKitTests -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO SYMROOT=/tmp/... OBJROOT=/tmp/... -quiet` — exit 0 after the privacy-mask interpolation update.
- `xcodebuild -project ShapeRoom.xcodeproj -target RouteCoreTests -sdk iphonesimulator -configuration Debug build CODE_SIGNING_ALLOWED=NO SYMROOT=/tmp/... OBJROOT=/tmp/... -quiet` — exit 0 after the privacy-mask interpolation update.
- Initial full scheme test exited 65 before Route/ML tests because `Modules/DesignSystem/Sources/Tokens/SRTokens.swift:188` lacked a return. That concurrent workstream subsequently resolved it; Route/ML did not edit that file.
- UUID regression retry: selected `ShapeIntelligenceTests/testAllTemplatesAreDeterministicAndBounded`, `ShapeIntelligenceTests/testSketchAndInitialValidation`, and `RouteCoreTests/testDeterministicDemoFixture` — exit 0.
- `Harness/tests/test_g0_bootstrap.sh` — exit 0 (`G0 bootstrap: PASS`).
- `! rg -n 'FoundationModels|MKDirections|CLLocationManager|CKContainer|recorded.*sample|UUID\\(\\)' Modules/{ShapeIntelligence,RouteCore,PrivacyKit,ShareKit}/Sources` — exit 0, no matches.
- `git diff --check` — exit 0.

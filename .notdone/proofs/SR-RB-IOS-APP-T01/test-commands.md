# T1-bound test/build record

The following focused commands were run before T1 and compiled successfully with `CODE_SIGNING_ALLOWED=NO` against `ShapeRoom.xcodeproj`, Debug, iPhone Simulator SDK:

- Production targets: `AppCore`, `MemberData`, `FeatureOnboarding`, `FeatureAccount`, `FeatureCreate`, `FeatureRun`, `FeatureRooms`, `FeatureResult`, `FeaturePaywall`, `FeatureProfile`.
- XCTest targets compiled: `AppCoreTests`, `MemberDataTests`, `FeatureOnboardingTests`, `FeatureAccountTests`, `FeatureCreateTests`, `FeatureRunTests`, `FeatureRoomsTests`, `FeatureResultTests`, `FeaturePaywallTests`, `FeatureProfileTests`.
- ROOT serialized `scripts/verification/run_tuist.sh generate --no-open` and the final `ShapeRoom` target build; both exited 0.

Runtime XCTest execution, generated shared-scheme test action, simulator interaction, and external CloudKit/StoreKit/HealthKit/AFTERPACE validation are `NOT_RUN`. This packet does not represent them as passing.

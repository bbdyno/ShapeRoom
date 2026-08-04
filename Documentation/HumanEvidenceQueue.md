# Human Evidence Queue

Human verification is explicitly excluded from SR-MVP-002. The following items are recorded but do not block the local MVP contract:

- Apple Developer Team, signing, bundle identifier, and iCloud container.
- CKShare two-account testing.
- App Store Connect subscriptions and StoreKit sandbox purchase.
- Real-device MapKit/CoreLocation Guide Only navigation and background guidance;
  ShapeRoom must not create a HealthKit workout.
- Read-only HealthKit authorization with real workouts from at least two source
  applications, including one workout with a route and one without a route.
- `HEALTHKIT_CLOUD_POLICY_REVIEW_REQUIRED`: confirm App Review treatment of a
  user-approved, irreversible normalized artwork derived locally from a
  HealthKit route. Until confirmed, use the completion-state-only CloudKit
  fallback and include the privacy boundary in App Review Notes.
- GPX/FIT/TCX import validation against files exported by supported workout
  ecosystems.
- Local notification delivery and CloudKit remote-change notification/deep-link
  behavior on signed devices and two iCloud accounts.
- Foundation Models supported-device check.
- AFTERPACE bundle identifier and App Group.

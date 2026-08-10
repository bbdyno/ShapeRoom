# Privacy Checklist

No privacy PASS is claimed without verification. These rows identify the production enforcement points.

| ID | Requirement | Status | Implementation path | Test path | Proof path |
| --- | --- | --- | --- | --- | --- |
| PRIV-001 | Original workout and route data remain local | IMPLEMENTING | `Modules/WorkoutImportKit`, `Modules/FeatureRun` | Not run | Not run |
| PRIV-002 | HealthKit is read-only and requested after primer | IMPLEMENTING | `Modules/WorkoutImportKit`, `Modules/FeatureRun` | Not run | Not run |
| PRIV-003 | Guide Only does not create a workout | IMPLEMENTING | `Modules/RouteGuidanceKit`, `Modules/FeatureRun` | Not run | Not run |
| PRIV-004 | Guide Only temporary trace is discarded | IMPLEMENTING | `Modules/RouteGuidanceKit`, `Modules/FeatureRun` | Not run | Not run |
| PRIV-005 | Duplicate workout import is rejected | IMPLEMENTING | `Modules/WorkoutImportKit`, `Modules/FeatureRun` | Not run | Not run |
| PRIV-006 | Completion matching returns aggregate evidence only | IMPLEMENTING | `Modules/CompletionMatchingKit` | Not run | Not run |
| PRIV-007 | Default share contains normalized artwork only | IMPLEMENTING | `Modules/ShareKit`, `Modules/PublishedResultKit` | Not run | Not run |
| PRIV-008 | Exact planned course sharing requires explicit opt-in and masking | IMPLEMENTING | `Modules/ShareKit`, `Modules/PrivacyKit` | Not run | Not run |
| PRIV-009 | Raw GPS is excluded from CloudKit records | IMPLEMENTING | `Modules/CloudData`, `Modules/RoomData` | Not run | Not run |
| PRIV-010 | HealthKit identifiers are excluded from CloudKit records | IMPLEMENTING | `Modules/CloudData`, `Modules/RoomData` | Not run | Not run |
| PRIV-011 | Exact workout timestamps are excluded from publication | IMPLEMENTING | `Modules/PublishedResultKit` | Not run | Not run |
| PRIV-012 | Deep links and navigation carry opaque identifiers only | IMPLEMENTING | `Modules/AppCore/Sources/MainTabNavigation.swift` | Not run | Not run |
| PRIV-013 | Accepted CKShare notification metadata is not exposed to navigation | IMPLEMENTING | `App/RootView.swift`, `App/AppDelegate.swift` | Not run | Not run |
| PRIV-014 | Reset clears local profile, routes, results, room-sensitive cache, and quota state | IMPLEMENTING | `App/AppServices.swift` | Not run | Not run |
| PRIV-015 | Safety, reporting, and blocking are never paywalled | IMPLEMENTING | `Modules/RoomData`, `Modules/FeatureRooms` | Not run | Not run |

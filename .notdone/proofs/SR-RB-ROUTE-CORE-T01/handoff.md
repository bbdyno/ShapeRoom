# iOS composition handoff

`Domain.RouteProjectRepository` is the new public handoff. Construct `RouteCore.LocalRouteProjectRepository(profileScope:storageDirectory:)` in app composition with the durable opaque local-profile scope and app-owned local storage directory. After a selected `RouteCandidate` has passed RouteCore validation, create `Domain.RouteProject(shapeSpec:selectedCandidate:)` and call `persist(_:)`.

Only after `persist(_:)` succeeds may `SR-RB-IOS-APP-T01` pass `PersistedRouteProject.quotaConsumptionID` to `PurchaseKit.UsageQuotaRepository`. A persistence error returns no handoff. FeatureCreate's current direct JSON actor is intentionally unchanged and must migrate in that later task.

`RouteProject` contains local planned geometry and must remain inside RouteCore's profile-scoped store; it must not be placed in a Route Capsule, CloudKit, RoomData, analytics, AFTERPACE, or logs.

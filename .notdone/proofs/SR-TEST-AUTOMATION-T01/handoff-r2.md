# SR-TEST-AUTOMATION-T01 R2 handoff

Status: `READY_FOR_ROOT_MANIFEST_R2`.

ROOT must amend only `ShapeRoomIntegrationTests` in `Project.swift` using the
exact dependency list in [the R2 manifest request](../../../../Documentation/Integration/ManifestChangeRequests/SR-TEST-AUTOMATION-T01.md): `ShapeRoom`,
`Domain`, `RouteCore`, `PrivacyKit`, `ShareKit`, `RoomData`, and `CloudData`.
Do not add PurchaseKit or modify the UI target/scheme beyond the already applied
request. After Tuist regeneration, return this task for one scheme-wide
build-for-testing/test-without-building result bundle and attachment extraction.

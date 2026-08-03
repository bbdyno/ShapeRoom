# ROOT-only Project.swift request — SR-TEST-AUTOMATION-T01

Status: `READY_FOR_ROOT_MANIFEST_R2`. This request is the only authorization for
ROOT's bounded manifest integration subtask. The Terra worker must not edit
`Project.swift`.

## Exact additions

Add these two targets to the existing `targets:` array after `appTarget`:

```swift
Target.target(
    name: "ShapeRoomIntegrationTests",
    destinations: .iOS,
    product: .unitTests,
    bundleId: "io.shaperoom.integration.tests",
    deploymentTargets: .iOS("18.0"),
    infoPlist: .default,
    sources: ["Tests/IntegrationTests/**"],
    resources: ["Tests/IntegrationTests/Fixtures/**"],
    dependencies: [
        .target(name: "ShapeRoom"), .target(name: "Domain"),
        .target(name: "RouteCore"), .target(name: "PrivacyKit"),
        .target(name: "ShareKit"), .target(name: "RoomData"),
        .target(name: "CloudData")
    ]
),
Target.target(
    name: "ShapeRoomUITests",
    destinations: .iOS,
    product: .uiTests,
    bundleId: "io.shaperoom.ui.tests",
    deploymentTargets: .iOS("18.0"),
    infoPlist: .default,
    sources: ["Tests/UITests/**"],
    resources: ["Tests/UITests/Fixtures/**"],
    dependencies: [.target(name: "ShapeRoom")]
)
```

Replace only the existing scheme `testAction` target expression with this one:

```swift
.targets(modules.map { .testableTarget(target: .target("\($0.name)Tests")) } + [
    .testableTarget(target: .target("ShapeRoomIntegrationTests")),
    .testableTarget(target: .target("ShapeRoomUITests"))
])
```

R2 amends only the IntegrationTests dependency list above so it can import and
execute real public deterministic seams. No purchase target is required. No
other manifest, dependency, scheme, signing, deployment target, or source
path change is authorized. ROOT records the integration baseline and reruns
Tuist generation before handing verification back to this task.

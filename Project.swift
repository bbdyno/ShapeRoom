import ProjectDescription

let modules: [(name: String, dependencies: [TargetDependency])] = [
    ("Domain", []),
    ("DesignSystem", []),
    ("PrivacyKit", []),
    ("AppCore", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("ShapeIntelligence", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("RouteCore", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "ShapeIntelligence")]),
    ("WorkoutTracking", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("ShareKit", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("RoomData", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "ShareKit")]),
    ("CloudData", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "ShareKit"), .target(name: "RoomData")]),
    ("PurchaseKit", [.target(name: "Domain")]),
    ("AfterpaceBridge", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("FeatureOnboarding", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("FeatureCreate", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "ShapeIntelligence"), .target(name: "RouteCore"), .target(name: "PurchaseKit"), .target(name: "ShareKit")]),
    ("FeatureRun", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "RouteCore"), .target(name: "WorkoutTracking"), .target(name: "PrivacyKit"), .target(name: "ShareKit")]),
    ("FeatureRooms", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "RoomData"), .target(name: "PurchaseKit"), .target(name: "ShareKit")]),
    ("FeatureResult", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "RoomData"), .target(name: "PurchaseKit"), .target(name: "ShareKit"), .target(name: "AfterpaceBridge")]),
    ("FeaturePaywall", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "PurchaseKit")]),
    ("FeatureProfile", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "PurchaseKit"), .target(name: "AfterpaceBridge")])
]

let moduleTargets = modules.flatMap { module in
    [
        Target.target(
            name: module.name,
            destinations: .iOS,
            product: .framework,
            bundleId: "io.shaperoom.\(module.name.lowercased())",
            deploymentTargets: .iOS("18.0"),
            infoPlist: .default,
            sources: ["Modules/\(module.name)/Sources/**"],
            dependencies: module.dependencies
        ),
        Target.target(
            name: "\(module.name)Tests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: "io.shaperoom.\(module.name.lowercased()).tests",
            deploymentTargets: .iOS("18.0"),
            infoPlist: .default,
            sources: ["Modules/\(module.name)/Tests/**"],
            dependencies: [.target(name: module.name)]
        )
    ]
}

let appTarget = Target.target(
    name: "ShapeRoom",
    destinations: .iOS,
    product: .app,
    bundleId: "io.shaperoom.app",
    deploymentTargets: .iOS("18.0"),
    infoPlist: .extendingDefault(with: [
        "CFBundleShortVersionString": "$(MARKETING_VERSION)",
        "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
        "UILaunchScreen": [:]
    ]),
    sources: ["App/**"],
    resources: ["Config/PrivacyInfo.xcprivacy"],
    dependencies: [
        .target(name: "FeatureOnboarding"), .target(name: "FeatureCreate"),
        .target(name: "FeatureRun"), .target(name: "FeatureRooms"),
        .target(name: "FeatureResult"), .target(name: "FeaturePaywall"),
        .target(name: "FeatureProfile"), .target(name: "CloudData")
    ],
    settings: .settings(
        base: [
            "MARKETING_VERSION": "0.1.0",
            "CURRENT_PROJECT_VERSION": "1"
        ],
        configurations: [
            .debug(name: "Debug", xcconfig: .relativeToRoot("Config/Debug.xcconfig")),
            .release(name: "Release", xcconfig: .relativeToRoot("Config/Release.xcconfig"))
        ]
    )
)

let automationTargets = [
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
]

let project = Project(
    name: "ShapeRoom",
    organizationName: "ShapeRoom",
    options: .options(automaticSchemesOptions: .disabled),
    targets: moduleTargets + [appTarget] + automationTargets,
    schemes: [
        .scheme(
            name: "ShapeRoom",
            shared: true,
            buildAction: .buildAction(targets: ["ShapeRoom"]),
            testAction: .targets(modules.map { .testableTarget(target: .target("\($0.name)Tests")) } + [
                .testableTarget(target: .target("ShapeRoomIntegrationTests")),
                .testableTarget(target: .target("ShapeRoomUITests"))
            ]),
            runAction: .runAction(configuration: "Debug")
        )
    ]
)

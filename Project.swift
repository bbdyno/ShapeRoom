import ProjectDescription

let modules: [(name: String, dependencies: [TargetDependency])] = [
    ("Domain", []),
    ("DesignSystem", []),
    ("PrivacyKit", []),
    ("AppCore", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("ShapeIntelligence", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("RouteCore", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "ShapeIntelligence")]),
    ("WorkoutImportKit", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "RouteCore")]),
    ("CompletionMatchingKit", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "RouteCore")]),
    ("RouteGuidanceKit", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "RouteCore")]),
    ("WorkoutFileImportKit", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "RouteCore")]),
    ("PublishedResultKit", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("ShareKit", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("RoomData", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "ShareKit")]),
    ("CloudData", [.target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "ShareKit"), .target(name: "RoomData"), .target(name: "PublishedResultKit")]),
    ("PurchaseKit", [.target(name: "Domain")]),
    ("AfterpaceBridge", [.target(name: "Domain"), .target(name: "PrivacyKit")]),
    ("MemberData", []),
    ("FeatureOnboarding", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "MemberData")]),
    ("FeatureAccount", [.target(name: "MemberData"), .target(name: "DesignSystem")]),
    ("FeatureCreate", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "ShapeIntelligence"), .target(name: "RouteCore"), .target(name: "PurchaseKit"), .target(name: "ShareKit"), .target(name: "WorkoutFileImportKit")]),
    ("FeatureRun", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "RouteCore"), .target(name: "WorkoutImportKit"), .target(name: "CompletionMatchingKit"), .target(name: "RouteGuidanceKit"), .target(name: "WorkoutFileImportKit"), .target(name: "PublishedResultKit"), .target(name: "PrivacyKit"), .target(name: "ShareKit"), .target(name: "RoomData")]),
    ("FeatureRooms", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "RoomData"), .target(name: "PublishedResultKit"), .target(name: "PurchaseKit"), .target(name: "ShareKit")]),
    ("FeatureResult", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "RoomData"), .target(name: "CompletionMatchingKit"), .target(name: "PublishedResultKit"), .target(name: "PurchaseKit"), .target(name: "ShareKit"), .target(name: "AfterpaceBridge")]),
    ("FeaturePaywall", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "PurchaseKit")]),
    ("FeatureProfile", [.target(name: "AppCore"), .target(name: "DesignSystem"), .target(name: "Domain"), .target(name: "PrivacyKit"), .target(name: "PurchaseKit"), .target(name: "AfterpaceBridge"), .target(name: "MemberData")])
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
            dependencies: [.target(name: module.name)] + module.dependencies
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
        "UILaunchScreen": [:],
        "NSLocationWhenInUseUsageDescription": "ShapeRoom uses your location to build and follow runnable courses near you.",
        "NSPhotoLibraryUsageDescription": "ShapeRoom uses a selected image to recognize a shape for course creation.",
        "NSHealthShareUsageDescription": "ShapeRoom can read workout data you choose to connect to a run.",
        "CKSharingSupported": true,
        "UIAppFonts": [
            "App/Resources/Fonts/GowunBatang-Regular.ttf",
            "App/Resources/Fonts/GowunBatang-Bold.ttf",
            "App/Resources/Fonts/NotoSansKR-wght.ttf"
        ],
        "UIBackgroundModes": ["remote-notification"],
        "CFBundleURLTypes": [[
            "CFBundleTypeRole": "Editor",
            "CFBundleURLName": "io.shaperoom.app.route",
            "CFBundleURLSchemes": ["shaperoom"]
        ]]
    ]),
    sources: ["App/**"],
    resources: ["Config/PrivacyInfo.xcprivacy", "App/Resources/**"],
    dependencies: [
        .target(name: "FeatureOnboarding"),
        .target(name: "FeatureCreate"),
        .target(name: "FeatureRun"), .target(name: "FeatureRooms"),
        .target(name: "FeatureResult"), .target(name: "FeaturePaywall"),
        .target(name: "FeatureProfile"), .target(name: "CloudData"),
        .target(name: "RoomData"), .target(name: "PublishedResultKit"),
        .target(name: "AppCore"), .target(name: "Domain"),
        .target(name: "DesignSystem"), .target(name: "MemberData"),
        .target(name: "PurchaseKit"), .target(name: "RouteCore")
    ],
    settings: .settings(
        base: [
            "MARKETING_VERSION": "0.1.0",
            "CURRENT_PROJECT_VERSION": "1",
            "CODE_SIGN_ENTITLEMENTS": "Config/Entitlements/ShapeRoom.entitlements"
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
            .target(name: "CloudData"), .target(name: "PurchaseKit"),
            .target(name: "WorkoutImportKit"), .target(name: "CompletionMatchingKit"),
            .target(name: "RouteGuidanceKit"), .target(name: "WorkoutFileImportKit"),
            .target(name: "PublishedResultKit")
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

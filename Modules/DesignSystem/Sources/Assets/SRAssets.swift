import Foundation
import SwiftUI

/// The complete, fixed product-icon inventory. Raw values equal asset-catalogue identifiers.
public enum SRIconName: String, CaseIterable, Sendable {
    case tabCreate = "sr_tab_create"
    case tabRooms = "sr_tab_rooms"
    case tabResults = "sr_tab_results"
    case tabMe = "sr_tab_me"
    case routeCreate = "sr_route_create"
    case routeCandidate = "sr_route_candidate"
    case routeMap = "sr_route_map"
    case routePin = "sr_route_pin"
    case routeDistance = "sr_route_distance"
    case routePrecision = "sr_route_precision"
    case room = "sr_room"
    case invite = "sr_invite"
    case member = "sr_member"
    case challenge = "sr_challenge"
    case reveal = "sr_reveal"
    case reaction = "sr_reaction"
    case recap = "sr_recap"
    case privacyLocal = "sr_privacy_local"
    case privacyMasked = "sr_privacy_masked"
    case share = "sr_share"
    case result = "sr_result"
    case completion = "sr_completion"
    case pro = "sr_pro"
    case quota = "sr_quota"
    case `import` = "sr_import"
    case export = "sr_export"
    case retry = "sr_retry"
    case offline = "sr_offline"
    case warning = "sr_warning"
    case success = "sr_success"
    case shapeHeart = "sr_shape_heart"
    case shapeStar = "sr_shape_star"
    case shapeDog = "sr_shape_dog"
    case shapeCat = "sr_shape_cat"
    case shapeFish = "sr_shape_fish"
    case shapeInitials = "sr_shape_initials"

    public var resourceIdentifier: String { rawValue }

    /// The only legacy conversion path. Unknown historical strings deliberately render no icon.
    public static func legacy(_ identifier: String) -> SRIconName? {
        switch identifier {
        case "scribble.variable", "pencil.tip": return .tabCreate
        case "figure.run", "chart.line.uptrend.xyaxis": return .tabResults
        case "person.3.fill", "person.3": return .tabRooms
        case "person.crop.circle", "person": return .tabMe
        case "arrow.right", "arrow.forward": return .routeCreate
        case "arrow.clockwise": return .retry
        case "trash": return .warning
        case "crown.fill": return .pro
        case "lock", "iphone.lock", "location.shield": return .privacyLocal
        case "wifi.slash": return .offline
        case "exclamationmark.triangle": return .warning
        case "checkmark", "checkmark.circle": return .success
        case "person.fill.questionmark": return .shapeInitials
        case "hand.raised.fill": return .privacyMasked
        case "point.3.connected.trianglepath.dotted": return .routeMap
        case "location.slash.fill": return .privacyMasked
        default: return nil
        }
    }
}

public enum SRIconAccessibility: Equatable, Sendable {
    case decorative
    case nearbyLabel
    case iconControl(label: String, value: String = "", hint: String = "")
}

/// A custom asset-only icon view. It intentionally never substitutes a system symbol.
public struct SRIcon: View {
    private let name: SRIconName
    private let size: SRSizeToken
    private let accessibilityMode: SRIconAccessibility

    public init(_ name: SRIconName, size: SRSizeToken = .iconRegular, accessibility: SRIconAccessibility = .decorative) {
        self.name = name
        self.size = size
        self.accessibilityMode = accessibility
    }

    public var body: some View {
        Image(name.resourceIdentifier, bundle: .main)
            .resizable()
            .scaledToFit()
            .frame(width: SRTokens.size(size), height: SRTokens.size(size))
            .srIconAccessibility(accessibilityMode)
    }
}

private extension View {
    @ViewBuilder
    func srIconAccessibility(_ mode: SRIconAccessibility) -> some View {
        switch mode {
        case .decorative, .nearbyLabel:
            accessibilityHidden(true)
        case let .iconControl(label, value, hint):
            accessibilityLabel(label)
                .accessibilityValue(value)
                .accessibilityHint(hint)
        }
    }
}

public enum SRAssetVoiceOverOwnership: String, Codable, CaseIterable, Sendable {
    case decorative
    case nearbyLabel = "nearby-label"
    case iconControl = "icon-control"
}

public struct SRAssetVariantRecord: Codable, Equatable, Sendable {
    public let appearance: String
    public let scale: Int
    public let relativeSourcePath: String
    public let fileSHA256: String
    public let width: Int
    public let height: Int

    public init(appearance: String, scale: Int, relativeSourcePath: String, fileSHA256: String, width: Int, height: Int) {
        self.appearance = appearance
        self.scale = scale
        self.relativeSourcePath = relativeSourcePath
        self.fileSHA256 = fileSHA256
        self.width = width
        self.height = height
    }

    enum CodingKeys: String, CodingKey {
        case appearance, scale, relativeSourcePath = "relative_source_path", fileSHA256 = "file_sha256", width, height
    }
}

/// The schema-level value used to parse App/Resources/DesignAssets/asset-manifest.v1.json.
public struct SRAssetManifestRecord: Codable, Equatable, Sendable {
    public let identifier: String
    public let intendedUse: String
    public let variants: [SRAssetVariantRecord]
    public let generator: String
    public let promptSHA256: String
    public let generationTimestamp: String
    public let generationResultReference: String
    public let noReferenceInput: Bool
    public let outputUseLicense: String
    public let darkModeReview: String
    public let voiceOverOwnership: SRAssetVoiceOverOwnership

    public init(
        identifier: String,
        intendedUse: String,
        variants: [SRAssetVariantRecord],
        generator: String,
        promptSHA256: String,
        generationTimestamp: String,
        generationResultReference: String,
        noReferenceInput: Bool,
        outputUseLicense: String,
        darkModeReview: String,
        voiceOverOwnership: SRAssetVoiceOverOwnership
    ) {
        self.identifier = identifier
        self.intendedUse = intendedUse
        self.variants = variants
        self.generator = generator
        self.promptSHA256 = promptSHA256
        self.generationTimestamp = generationTimestamp
        self.generationResultReference = generationResultReference
        self.noReferenceInput = noReferenceInput
        self.outputUseLicense = outputUseLicense
        self.darkModeReview = darkModeReview
        self.voiceOverOwnership = voiceOverOwnership
    }

    enum CodingKeys: String, CodingKey {
        case identifier
        case intendedUse = "intended_use"
        case variants
        case generator
        case promptSHA256 = "prompt_sha256"
        case generationTimestamp = "generation_timestamp"
        case generationResultReference = "generation_result_reference"
        case noReferenceInput = "no_reference_input"
        case outputUseLicense = "output_use_license"
        case darkModeReview = "dark_mode_review"
        case voiceOverOwnership = "voiceover_ownership"
    }
}

public struct SRAssetManifest: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let assets: [SRAssetManifestRecord]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case assets
    }
}

public enum SRAssetManifestVerifier {
    public static func decodeAndValidate(_ data: Data) throws -> SRAssetManifest {
        let manifest = try JSONDecoder().decode(SRAssetManifest.self, from: data)
        let required = Set(SRIconName.allCases.map(\.rawValue))
        let actual = Set(manifest.assets.map(\.identifier))
        guard manifest.schemaVersion == 1, manifest.assets.count == SRIconName.allCases.count, actual == required else {
            throw SRDesignSystemError.malformedManifest
        }
        for asset in manifest.assets {
            let pairs = Set(asset.variants.map { "\($0.appearance)-\($0.scale)" })
            guard pairs == ["light-1", "light-2", "light-3", "dark-1", "dark-2", "dark-3"],
                  asset.variants.allSatisfy({ $0.width > 0 && $0.height > 0 && $0.fileSHA256.count == 64 }),
                  asset.noReferenceInput else {
                throw SRDesignSystemError.resourceVerificationFailed
            }
        }
        return manifest
    }
}

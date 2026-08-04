import Foundation
import SwiftUI

public enum SRTypographyFace: String, Codable, Sendable {
    case display
    case body
    case systemFallback
}

/// Immutable result from the iOS-owned app-process registration handoff.
public struct SRFontRegistration: Equatable, Sendable {
    public let face: SRTypographyFace
    public let relativePath: String
    public let postScriptNames: [String]
    public let isRegisteredInAppProcess: Bool

    public init(face: SRTypographyFace, relativePath: String, postScriptNames: [String], isRegisteredInAppProcess: Bool) {
        self.face = face
        self.relativePath = relativePath
        self.postScriptNames = postScriptNames
        self.isRegisteredInAppProcess = isRegisteredInAppProcess
    }
}

/// Resolves custom faces only from an explicit app-process registration result.
/// The default is deliberately readable system typography until the iOS task proves registration.
public struct SRTypographyResolver: Equatable, Sendable {
    public let registrations: [SRFontRegistration]

    public init(registrations: [SRFontRegistration] = []) {
        self.registrations = registrations
    }

    public static let systemFallback = SRTypographyResolver()

    public func face(for token: SRTypographyToken) -> SRTypographyFace {
        switch token {
        case .display:
            return isRegistered(.display) ? .display : .systemFallback
        case .title1, .title2, .title3, .body, .bodyEmphasis, .callout, .caption, .metricPrimary, .metricSecondary, .button, .badge:
            return isRegistered(.body) ? .body : .systemFallback
        }
    }

    public func font(for token: SRTypographyToken) -> Font {
        let textStyle = style(for: token)
        let fallback = systemFont(for: token)
        switch face(for: token) {
        case .display:
            return Font.custom("GowunBatang-Regular", size: pointSize(for: token), relativeTo: textStyle)
        case .body:
            let font = Font.custom("NotoSansKR-Regular", size: pointSize(for: token), relativeTo: textStyle)
            return usesTabularDigits(for: token) ? font.monospacedDigit() : font
        case .systemFallback:
            return fallback
        }
    }

    public func usesTabularDigits(for token: SRTypographyToken) -> Bool {
        token == .metricPrimary || token == .metricSecondary
    }

    private func isRegistered(_ face: SRTypographyFace) -> Bool {
        registrations.contains { $0.face == face && $0.isRegisteredInAppProcess && !$0.postScriptNames.isEmpty }
    }

    private func systemFont(for token: SRTypographyToken) -> Font {
        switch token {
        case .display: return .largeTitle.weight(.bold)
        case .title1: return .title.weight(.bold)
        case .title2: return .title2.weight(.semibold)
        case .title3: return .title3.weight(.semibold)
        case .body: return .body
        case .bodyEmphasis: return .body.weight(.semibold)
        case .callout: return .callout
        case .caption: return .caption
        case .metricPrimary: return .title.weight(.bold).monospacedDigit()
        case .metricSecondary: return .headline.weight(.semibold).monospacedDigit()
        case .button: return .headline.weight(.semibold)
        case .badge: return .caption2.weight(.bold)
        }
    }

    private func style(for token: SRTypographyToken) -> Font.TextStyle {
        switch token {
        case .display: return .largeTitle
        case .title1: return .title
        case .title2: return .title2
        case .title3: return .title3
        case .body, .bodyEmphasis: return .body
        case .callout, .button: return .callout
        case .caption, .badge: return .caption
        case .metricPrimary: return .title
        case .metricSecondary: return .headline
        }
    }

    private func pointSize(for token: SRTypographyToken) -> CGFloat {
        switch token {
        case .display: return 34
        case .title1: return 28
        case .title2: return 22
        case .title3: return 20
        case .body, .bodyEmphasis: return 17
        case .callout, .button: return 16
        case .caption: return 12
        case .metricPrimary: return 28
        case .metricSecondary: return 17
        case .badge: return 11
        }
    }
}

public struct SRFontManifestRecord: Codable, Equatable, Sendable {
    public let face: SRTypographyFace
    public let relativePath: String
    public let sourceURL: String
    public let sourceCommit: String
    public let sourceSHA256: String
    public let binarySHA256: String
    public let licenseRelativePath: String
    public let licenseSHA256: String
    public let familyNames: [String]
    public let styleNames: [String]
    public let postScriptNames: [String]
    public let coverageSample: String
    public let uiAppFontPath: String

    enum CodingKeys: String, CodingKey {
        case face, relativePath = "relative_path", sourceURL = "source_url", sourceCommit = "source_commit", sourceSHA256 = "source_sha256", binarySHA256 = "binary_sha256", licenseRelativePath = "license_relative_path", licenseSHA256 = "license_sha256", familyNames = "family_names", styleNames = "style_names", postScriptNames = "postscript_names", coverageSample = "coverage_sample", uiAppFontPath = "ui_app_font_path"
    }
}

public struct SRFontManifest: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let fonts: [SRFontManifestRecord]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case fonts
    }
}

public enum SRFontManifestVerifier {
    public static func decodeAndValidate(_ data: Data) throws -> SRFontManifest {
        let manifest = try JSONDecoder().decode(SRFontManifest.self, from: data)
        guard manifest.schemaVersion == 1, manifest.fonts.count == 3,
              manifest.fonts.allSatisfy({ $0.binarySHA256.count == 64 && $0.licenseSHA256.count == 64 && !$0.postScriptNames.isEmpty }) else {
            throw SRDesignSystemError.malformedManifest
        }
        return manifest
    }
}

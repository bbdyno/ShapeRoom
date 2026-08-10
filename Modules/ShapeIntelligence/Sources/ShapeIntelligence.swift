import CoreGraphics
import CoreML
import Foundation
import Vision
import Domain

#if canImport(FoundationModels)
import FoundationModels
#endif

public enum ShapeIntelligenceError: Error, Equatable, Sendable {
    case invalidInitial, unsupportedTemplate, invalidSketch, unavailable, modelUnavailable
}

public struct TemplateShapeRequest: Sendable {
    public let template: ShapeTemplate
    public let initial: Character?
    public init(template: ShapeTemplate, initial: Character? = nil) { self.template = template; self.initial = initial }
}

public struct RawCanvasPoint: Sendable {
    public let x: Double
    public let y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

public struct SketchStrokeInput: Sendable {
    public let points: [RawCanvasPoint]
    public init(points: [RawCanvasPoint]) { self.points = points }
}

public enum SketchNormalizationStep: String, Codable, Sendable { case translate, scalePreservingAspect, resample, simplify }

public struct SketchNormalizationResult: Sendable {
    public let normalizedPath: NormalizedPath
    public let sourcePointCount: Int
    public let outputPointCount: Int
    public let appliedSteps: [SketchNormalizationStep]
}

public struct ShapeTransform: Codable, Equatable, Hashable, Sendable {
    public let rotationRadians: Double
    public let mirrorHorizontally: Bool
    public init(rotationRadians: Double = 0, mirrorHorizontally: Bool = false) throws {
        guard rotationRadians.isFinite else { throw ShapeIntelligenceError.invalidSketch }
        self.rotationRadians = rotationRadians; self.mirrorHorizontally = mirrorHorizontally
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(rotationRadians: values.decode(Double.self, forKey: .rotationRadians), mirrorHorizontally: values.decode(Bool.self, forKey: .mirrorHorizontally))
    }

    private enum CodingKeys: String, CodingKey { case rotationRadians, mirrorHorizontally }
}

public enum NormalizedShapeAnchorKind: String, Codable, Sendable { case start, end, corner }

public struct NormalizedShapeAnchor: Codable, Equatable, Hashable, Sendable {
    public let kind: NormalizedShapeAnchorKind
    public let point: Domain.NormalizedPoint
    public init(kind: NormalizedShapeAnchorKind, point: Domain.NormalizedPoint) { self.kind = kind; self.point = point }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(kind: try values.decode(NormalizedShapeAnchorKind.self, forKey: .kind), point: try values.decode(Domain.NormalizedPoint.self, forKey: .point))
    }

    private enum CodingKeys: String, CodingKey { case kind, point }
}

/// Intent is deliberately a template suggestion, never coordinates or an executable route.
public struct ShapeIntent: Codable, Equatable, Sendable {
    public let suggestedTemplate: ShapeTemplate?
    public let confidence: Double
    public init(suggestedTemplate: ShapeTemplate?, confidence: Double) throws {
        guard confidence.isFinite, (0...1).contains(confidence) else { throw ShapeIntelligenceError.invalidSketch }
        self.suggestedTemplate = suggestedTemplate; self.confidence = confidence
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(suggestedTemplate: values.decodeIfPresent(ShapeTemplate.self, forKey: .suggestedTemplate), confidence: values.decode(Double.self, forKey: .confidence))
    }

    private enum CodingKeys: String, CodingKey { case suggestedTemplate, confidence }
}

public enum ShapeIntentProviderKind: String, Codable, Equatable, Sendable { case deterministic, coreMLVision, foundationModels, mlKit }

/// Inputs remain structured and local. Natural-language input never gains a coordinate or route
/// interpretation in this module.
public enum ShapeInput: Sendable {
    case template(TemplateShapeRequest)
    case customSketch([SketchStrokeInput])
    case localIntent(String)
}

public protocol ShapeTemplateProviding: Sendable { func makeShape(_ request: TemplateShapeRequest) throws -> ShapeSpec }
public protocol SketchNormalizing: Sendable { func normalize(_ strokes: [SketchStrokeInput]) throws -> SketchNormalizationResult }
public protocol ShapeAnchorGenerating: Sendable { func anchors(for path: NormalizedPath) throws -> [NormalizedShapeAnchor] }
public protocol ShapeIntentInterpreting: Sendable { func interpretLocally(text: String) async throws -> ShapeIntent }
public protocol VisionImageClassifying: Sendable { func classify(_ image: CGImage) throws -> (identifier: String, confidence: Double) }
public protocol OnDeviceModelAvailabilityChecking: Sendable { func isAvailable() -> Bool }

public struct DefaultShapeTemplateProvider: ShapeTemplateProviding {
    public init() {}

    public func makeShape(_ request: TemplateShapeRequest) throws -> ShapeSpec {
        guard request.template != .customSketch else { throw ShapeIntelligenceError.unsupportedTemplate }
        let initial = try validatedInitial(request)
        let points = try (initial.map(glyphPoints) ?? templatePoints(for: request.template)).map { try NormalizedPoint(x: $0.0, y: $0.1) }
        let identifier = request.template == .initial ? "initial-\(initial!)" : request.template.rawValue
        let stroke = try NormalizedStroke(id: stableUUID("stroke-\(identifier)"), points: points)
        return try ShapeSpec(id: ShapeID(rawValue: stableUUID("shape-\(identifier)")), template: request.template, origin: .template, normalizedPath: NormalizedPath(strokes: [stroke]))
    }

    private func validatedInitial(_ request: TemplateShapeRequest) throws -> Character? {
        guard request.template == .initial else { return nil }
        guard let initial = request.initial, String(initial).unicodeScalars.count == 1,
              let scalar = String(initial).unicodeScalars.first, (65...90).contains(scalar.value) else {
            throw ShapeIntelligenceError.invalidInitial
        }
        return initial
    }

    private func templatePoints(for template: ShapeTemplate) -> [(Double, Double)] {
        switch template {
        case .heart: return [(0.50,0.88),(0.10,0.44),(0.22,0.16),(0.50,0.28),(0.78,0.16),(0.90,0.44),(0.50,0.88)]
        case .star: return [(0.50,0.06),(0.61,0.36),(0.94,0.36),(0.67,0.56),(0.78,0.90),(0.50,0.70),(0.22,0.90),(0.33,0.56),(0.06,0.36),(0.39,0.36),(0.50,0.06)]
        case .dog: return [(0.50,0.92),(0.28,0.84),(0.18,0.68),(0.08,0.62),(0.14,0.24),(0.35,0.40),(0.50,0.30),(0.65,0.40),(0.86,0.24),(0.92,0.62),(0.82,0.68),(0.72,0.84),(0.50,0.92)]
        case .cat: return [(0.50,0.92),(0.24,0.84),(0.12,0.64),(0.16,0.18),(0.37,0.38),(0.50,0.31),(0.63,0.38),(0.84,0.18),(0.88,0.64),(0.76,0.84),(0.50,0.92)]
        case .lightning: return [(0.60,0.06),(0.18,0.55),(0.48,0.55),(0.38,0.94),(0.84,0.40),(0.56,0.40),(0.60,0.06)]
        case .crown: return [(0.10,0.82),(0.10,0.26),(0.33,0.58),(0.50,0.12),(0.67,0.58),(0.90,0.26),(0.90,0.82),(0.10,0.82)]
        case .fish: return [(0.10,0.50),(0.30,0.25),(0.67,0.25),(0.88,0.08),(0.82,0.50),(0.88,0.92),(0.67,0.75),(0.30,0.75),(0.10,0.50)]
        case .initial, .customSketch: return []
        }
    }

    /// A private, deterministic monogram trace. The input character is not retained in `ShapeSpec`.
    private func glyphPoints(for initial: Character) -> [(Double, Double)] {
        let code = Double(String(initial).unicodeScalars.first!.value - 65)
        let inset = 0.16 + (code.truncatingRemainder(dividingBy: 3) * 0.035)
        let peak = 0.10 + (floor(code / 3).truncatingRemainder(dividingBy: 3) * 0.025)
        return [(inset,0.90),(0.50,peak),(1-inset,0.90),(0.70,0.58),(0.30,0.58),(inset,0.90)]
    }
}

public struct DefaultSketchNormalizer: SketchNormalizing {
    public init() {}

    public func normalize(_ strokes: [SketchStrokeInput]) throws -> SketchNormalizationResult {
        guard (1...16).contains(strokes.count), strokes.allSatisfy({ $0.points.count >= 2 }),
              strokes.flatMap(\.points).allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { throw ShapeIntelligenceError.invalidSketch }
        let allPoints = strokes.flatMap(\.points)
        guard let minX = allPoints.map(\.x).min(), let maxX = allPoints.map(\.x).max(),
              let minY = allPoints.map(\.y).min(), let maxY = allPoints.map(\.y).max() else { throw ShapeIntelligenceError.invalidSketch }
        let extent = max(maxX - minX, maxY - minY)
        guard extent > 0 else { throw ShapeIntelligenceError.invalidSketch }

        let normalized = try strokes.enumerated().map { index, stroke -> NormalizedStroke in
            let scaled = stroke.points.map { RawCanvasPoint(x: 0.04 + 0.92 * ($0.x - minX) / extent, y: 0.04 + 0.92 * ($0.y - minY) / extent) }
            let resampled = resampleByArcLength(scaled, count: min(128, max(2, scaled.count)))
            let simplified = ramerDouglasPeucker(resampled, tolerance: 0.0075)
            return try NormalizedStroke(id: stableUUID("sketch-\(index)"), points: simplified.map { try NormalizedPoint(x: $0.x, y: $0.y) })
        }
        let path = try NormalizedPath(strokes: normalized)
        return SketchNormalizationResult(normalizedPath: path, sourcePointCount: allPoints.count, outputPointCount: normalized.reduce(0) { $0 + $1.points.count }, appliedSteps: [.translate, .scalePreservingAspect, .resample, .simplify])
    }

    private func resampleByArcLength(_ points: [RawCanvasPoint], count: Int) -> [RawCanvasPoint] {
        guard points.count > 2, count < points.count else { return points }
        let segmentLengths = zip(points, points.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }
        let total = segmentLengths.reduce(0, +)
        guard total > 0 else { return [points.first!, points.last!] }
        return (0..<count).map { sampleIndex in
            let target = total * Double(sampleIndex) / Double(count - 1)
            var accumulated = 0.0
            for (index, length) in segmentLengths.enumerated() {
                if accumulated + length >= target || index == segmentLengths.indices.last {
                    let ratio = length > 0 ? (target - accumulated) / length : 0
                    return RawCanvasPoint(x: points[index].x + (points[index + 1].x - points[index].x) * ratio, y: points[index].y + (points[index + 1].y - points[index].y) * ratio)
                }
                accumulated += length
            }
            return points.last!
        }
    }

    private func ramerDouglasPeucker(_ points: [RawCanvasPoint], tolerance: Double) -> [RawCanvasPoint] {
        guard points.count > 2 else { return points }
        let first = points[0], last = points[points.count - 1]
        let baseline = hypot(last.x - first.x, last.y - first.y)
        let farthest = points.dropFirst().dropLast().enumerated().map { offset, point -> (Int, Double) in
            let distance: Double
            if baseline == 0 { distance = hypot(point.x - first.x, point.y - first.y) }
            else { distance = abs((last.y - first.y) * point.x - (last.x - first.x) * point.y + last.x * first.y - last.y * first.x) / baseline }
            return (offset + 1, distance)
        }.max { $0.1 < $1.1 }
        guard let farthest, farthest.1 > tolerance else { return [first, last] }
        return Array(ramerDouglasPeucker(Array(points[...farthest.0]), tolerance: tolerance).dropLast()) + ramerDouglasPeucker(Array(points[farthest.0...]), tolerance: tolerance)
    }
}

public struct DefaultShapeAnchorGenerator: ShapeAnchorGenerating {
    public init() {}
    public func anchors(for path: NormalizedPath) throws -> [NormalizedShapeAnchor] {
        guard let first = path.strokes.first?.points.first, let last = path.strokes.last?.points.last else { throw ShapeIntelligenceError.invalidSketch }
        var candidates: [CurvatureCandidate] = []
        for (strokeIndex, stroke) in path.strokes.enumerated() {
            for pointIndex in stroke.points.indices.dropFirst().dropLast() {
                let previous = stroke.points[pointIndex - 1], current = stroke.points[pointIndex], next = stroke.points[pointIndex + 1]
                let a = atan2(previous.y - current.y, previous.x - current.x)
                let b = atan2(next.y - current.y, next.x - current.x)
                let difference = abs(atan2(sin(b - a), cos(b - a)))
                candidates.append(CurvatureCandidate(strokeIndex: strokeIndex, pointIndex: pointIndex, point: current, curvature: difference))
            }
        }
        candidates.sort { lhs, rhs in
            lhs.curvature == rhs.curvature ? (lhs.strokeIndex == rhs.strokeIndex ? lhs.pointIndex < rhs.pointIndex : lhs.strokeIndex < rhs.strokeIndex) : lhs.curvature > rhs.curvature
        }
        return [NormalizedShapeAnchor(kind: .start, point: first), NormalizedShapeAnchor(kind: .end, point: last)]
            + candidates.prefix(10).map { NormalizedShapeAnchor(kind: .corner, point: $0.point) }
    }
}

private struct CurvatureCandidate {
    let strokeIndex: Int
    let pointIndex: Int
    let point: Domain.NormalizedPoint
    let curvature: Double
}

public struct DefaultShapeTransformer: Sendable {
    public init() {}
    public func apply(_ transform: ShapeTransform, to path: NormalizedPath) throws -> NormalizedPath {
        let cosine = cos(transform.rotationRadians), sine = sin(transform.rotationRadians)
        return try NormalizedPath(strokes: path.strokes.map { stroke in
            try NormalizedStroke(id: stroke.id, points: stroke.points.map { point in
                let dx = transform.mirrorHorizontally ? 0.5 - point.x : point.x - 0.5
                let dy = point.y - 0.5
                return try NormalizedPoint(x: dx * cosine - dy * sine + 0.5, y: dx * sine + dy * cosine + 0.5)
            })
        })
    }
}

/// The deterministic default for all local intent input. It deliberately produces a template
/// suggestion only and has no latitude/longitude parsing path.
public struct DeterministicShapeIntentInterpreter: ShapeIntentInterpreting {
    public init() {}
    public func interpretLocally(text: String) async throws -> ShapeIntent { try intent(from: text) }
    fileprivate func intent(from text: String) throws -> ShapeIntent {
        let normalized = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        if normalized.trimmingCharacters(in: .whitespacesAndNewlines) == "개" {
            return try ShapeIntent(suggestedTemplate: .dog, confidence: 1)
        }
        let templates: [(ShapeTemplate, [String])] = [
            (.heart, ["heart", "love", "하트", "사랑"]),
            (.star, ["star", "별"]),
            (.dog, ["dog", "puppy", "강아지"]),
            (.cat, ["cat", "kitten", "고양이"]),
            (.lightning, ["lightning", "bolt", "번개"]),
            (.crown, ["crown", "왕관"]),
            (.fish, ["fish", "물고기"]),
        ]
        if let match = templates.first(where: { template in template.1.contains(where: normalized.localizedCaseInsensitiveContains) }) {
            return try ShapeIntent(suggestedTemplate: match.0, confidence: 1)
        }
        return try ShapeIntent(suggestedTemplate: nil, confidence: 0)
    }
}

public struct SystemVisionImageClassifier: VisionImageClassifying {
    public init() {}
    public func classify(_ image: CGImage) throws -> (identifier: String, confidence: Double) {
        let request = VNClassifyImageRequest()
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        guard let result = request.results?.first else { return ("", 0) }
        return (result.identifier, Double(result.confidence))
    }
}

/// Adapter for an optional bundled Core ML/Vision capability. The concrete system classifier is
/// injectable for deterministic tests, but a missing model/runtime never becomes a guessed route
/// or implicit deterministic fallback; callers choose that fallback explicitly.
public struct CoreMLVisionShapeIntentInterpreter: ShapeIntentInterpreting, Sendable {
    public let modelURL: URL?
    public let classifier: any VisionImageClassifying
    private let deterministic = DeterministicShapeIntentInterpreter()

    public init(modelURL: URL? = nil, classifier: any VisionImageClassifying = SystemVisionImageClassifier()) {
        self.modelURL = modelURL
        self.classifier = classifier
    }

    public func interpretLocally(text _: String) async throws -> ShapeIntent {
        guard modelURL != nil else { throw ShapeIntelligenceError.modelUnavailable }
        // Text is not silently reinterpreted by this image/model adapter.
        throw ShapeIntelligenceError.unavailable
    }

    public func loadBundledModel() throws -> MLModel {
        guard let modelURL else { throw ShapeIntelligenceError.modelUnavailable }
        do { return try MLModel(contentsOf: modelURL, configuration: MLModelConfiguration()) }
        catch { throw ShapeIntelligenceError.modelUnavailable }
    }

    public func classify(image: CGImage) throws -> ShapeIntent {
        guard modelURL != nil else { throw ShapeIntelligenceError.modelUnavailable }
        let result = try classifier.classify(image)
        return try deterministic.intent(from: result.identifier).withConfidence(result.confidence)
    }
}

public struct StaticOnDeviceModelAvailability: OnDeviceModelAvailabilityChecking {
    public let available: Bool
    public init(available: Bool) { self.available = available }
    public func isAvailable() -> Bool { available }
}

#if canImport(FoundationModels)
/// Uses Apple's on-device system model only on supported OS versions and converts its output
/// back through the deterministic allow-list before returning it.
@available(iOS 26.0, *)
public struct FoundationModelsShapeIntentInterpreter: ShapeIntentInterpreting {
    private let availability: any OnDeviceModelAvailabilityChecking
    public init(availability: any OnDeviceModelAvailabilityChecking = RuntimeFoundationModelsAvailability()) { self.availability = availability }
    public func interpretLocally(text: String) async throws -> ShapeIntent {
        guard availability.isAvailable(), SystemLanguageModel.default.isAvailable else { throw ShapeIntelligenceError.modelUnavailable }
        let session = LanguageModelSession(instructions: "Return only one of heart, star, dog, cat, lightning, crown, fish, or unknown. Never return coordinates.")
        let response = try await session.respond(to: text, options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 4))
        return try DeterministicShapeIntentInterpreter().intent(from: response.content)
    }
}
#endif

public struct RuntimeFoundationModelsAvailability: OnDeviceModelAvailabilityChecking {
    public init() {}
    public func isAvailable() -> Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return SystemLanguageModel.default.isAvailable }
        #endif
        return false
    }
}

/// Optional ML Kit boundary. No ML Kit dependency is added by this module; a host that links one
/// can replace this interpreter with its concrete adapter without changing the public contract.
public struct MLKitShapeIntentInterpreter: ShapeIntentInterpreting {
    public static let isDependencyLinked: Bool = {
        #if canImport(MLKitVision)
        true
        #else
        false
        #endif
    }()
    public init() {}
    public func interpretLocally(text: String) async throws -> ShapeIntent { throw ShapeIntelligenceError.modelUnavailable }
}

public struct UnavailableShapeIntentInterpreter: ShapeIntentInterpreting {
    public init() {}
    public func interpretLocally(text: String) async throws -> ShapeIntent { throw ShapeIntelligenceError.unavailable }
}

private extension ShapeIntent {
    func withConfidence(_ confidence: Double) throws -> ShapeIntent {
        try ShapeIntent(suggestedTemplate: suggestedTemplate, confidence: suggestedTemplate == nil ? 0 : min(1, max(0, confidence)))
    }
}

private func stableUUID(_ text: String) -> UUID {
    var hash: UInt64 = 1_469_598_103_934_665_603
    for byte in text.utf8 { hash ^= UInt64(byte); hash &*= 1_099_511_628_211 }
    let secondary = hash ^ 0x9e37_79b9_7f4a_7c15
    func byte(_ value: UInt64) -> UInt8 { UInt8(truncatingIfNeeded: value) }
    return UUID(uuid: (byte(hash >> 56), byte(hash >> 48), byte(hash >> 40), byte(hash >> 32), byte(hash >> 24), byte(hash >> 16), 0x50, byte(hash), 0x80, byte(secondary >> 48), byte(secondary >> 40), byte(secondary >> 32), byte(secondary >> 24), byte(secondary >> 16), byte(secondary >> 8), byte(secondary)))
}

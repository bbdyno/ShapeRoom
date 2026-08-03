import Foundation
import Domain

public enum ShapeIntelligenceError: Error, Equatable, Sendable { case invalidInitial, unsupportedTemplate, invalidSketch, unavailable }
public struct TemplateShapeRequest: Sendable { public let template: ShapeTemplate; public let initial: Character?; public init(template: ShapeTemplate, initial: Character? = nil) { self.template = template; self.initial = initial } }
public struct RawCanvasPoint: Sendable { public let x: Double; public let y: Double; public init(x: Double, y: Double) { self.x = x; self.y = y } }
public struct SketchStrokeInput: Sendable { public let points: [RawCanvasPoint]; public init(points: [RawCanvasPoint]) { self.points = points } }
public enum SketchNormalizationStep: String, Codable, Sendable { case translate, scalePreservingAspect, resample, simplify }
public struct SketchNormalizationResult: Sendable { public let normalizedPath: NormalizedPath; public let sourcePointCount: Int; public let outputPointCount: Int; public let appliedSteps: [SketchNormalizationStep] }
public struct ShapeTransform: Codable, Equatable, Hashable, Sendable { public let rotationRadians: Double; public let mirrorHorizontally: Bool; public init(rotationRadians: Double = 0, mirrorHorizontally: Bool = false) throws { guard rotationRadians.isFinite else { throw ShapeIntelligenceError.invalidSketch }; self.rotationRadians = rotationRadians; self.mirrorHorizontally = mirrorHorizontally } }
public enum NormalizedShapeAnchorKind: String, Codable, Sendable { case start, end, corner }
public struct NormalizedShapeAnchor: Codable, Equatable, Hashable, Sendable { public let kind: NormalizedShapeAnchorKind; public let point: NormalizedPoint; public init(kind: NormalizedShapeAnchorKind, point: NormalizedPoint) { self.kind = kind; self.point = point } }
public struct ShapeIntent: Codable, Equatable, Sendable { public let suggestedTemplate: ShapeTemplate?; public let confidence: Double; public init(suggestedTemplate: ShapeTemplate?, confidence: Double) throws { guard confidence.isFinite, (0...1).contains(confidence) else { throw ShapeIntelligenceError.invalidSketch }; self.suggestedTemplate = suggestedTemplate; self.confidence = confidence } }

public protocol ShapeTemplateProviding: Sendable { func makeShape(_ request: TemplateShapeRequest) throws -> ShapeSpec }
public protocol SketchNormalizing: Sendable { func normalize(_ strokes: [SketchStrokeInput]) throws -> SketchNormalizationResult }
public protocol ShapeAnchorGenerating: Sendable { func anchors(for path: NormalizedPath) throws -> [NormalizedShapeAnchor] }
public protocol ShapeIntentInterpreting: Sendable { func interpretLocally(text: String) async throws -> ShapeIntent }

public struct DefaultShapeTemplateProvider: ShapeTemplateProviding {
    public init() {}
    public func makeShape(_ request: TemplateShapeRequest) throws -> ShapeSpec {
        guard request.template != .customSketch else { throw ShapeIntelligenceError.unsupportedTemplate }
        if request.template == .initial { guard let initial = request.initial, String(initial).unicodeScalars.allSatisfy({ (65...90).contains(Int($0.value)) }) else { throw ShapeIntelligenceError.invalidInitial } }
        let values = DefaultShapeTemplateProvider.points(for: request.template)
        let points = try values.map { try NormalizedPoint(x: $0.0, y: $0.1) }
        let key = request.template.rawValue
        let stroke = try NormalizedStroke(id: stableUUID(key), points: points)
        return try ShapeSpec(id: ShapeID(rawValue: stableUUID("shape-\(key)")), template: request.template, origin: .template, normalizedPath: NormalizedPath(strokes: [stroke]))
    }
    private static func points(for template: ShapeTemplate) -> [(Double, Double)] {
        switch template {
        case .heart: return [(0.50,0.88),(0.10,0.44),(0.22,0.16),(0.50,0.28),(0.78,0.16),(0.90,0.44),(0.50,0.88)]
        case .star: return [(0.50,0.06),(0.61,0.36),(0.94,0.36),(0.67,0.56),(0.78,0.90),(0.50,0.70),(0.22,0.90),(0.33,0.56),(0.06,0.36),(0.39,0.36),(0.50,0.06)]
        case .dog: return [(0.12,0.64),(0.23,0.37),(0.36,0.45),(0.46,0.26),(0.57,0.45),(0.78,0.40),(0.90,0.60),(0.74,0.71),(0.62,0.87),(0.43,0.78),(0.24,0.84),(0.12,0.64)]
        case .cat: return [(0.14,0.71),(0.17,0.22),(0.37,0.40),(0.50,0.11),(0.63,0.40),(0.83,0.22),(0.86,0.71),(0.66,0.91),(0.34,0.91),(0.14,0.71)]
        case .lightning: return [(0.60,0.06),(0.18,0.55),(0.48,0.55),(0.38,0.94),(0.84,0.40),(0.56,0.40),(0.60,0.06)]
        case .crown: return [(0.10,0.82),(0.10,0.26),(0.33,0.58),(0.50,0.12),(0.67,0.58),(0.90,0.26),(0.90,0.82),(0.10,0.82)]
        case .fish: return [(0.10,0.50),(0.30,0.25),(0.67,0.25),(0.88,0.08),(0.82,0.50),(0.88,0.92),(0.67,0.75),(0.30,0.75),(0.10,0.50)]
        case .initial: return [(0.72,0.16),(0.28,0.16),(0.28,0.50),(0.72,0.50),(0.72,0.84),(0.28,0.84)]
        case .customSketch: return []
        }
    }
}

public struct DefaultSketchNormalizer: SketchNormalizing {
    public init() {}
    public func normalize(_ strokes: [SketchStrokeInput]) throws -> SketchNormalizationResult {
        guard (1...16).contains(strokes.count), strokes.allSatisfy({ $0.points.count >= 2 }), strokes.flatMap(\.points).allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { throw ShapeIntelligenceError.invalidSketch }
        let all = strokes.flatMap(\.points); let minX = all.map(\.x).min()!; let maxX = all.map(\.x).max()!; let minY = all.map(\.y).min()!; let maxY = all.map(\.y).max()!; let extent = max(maxX - minX, maxY - minY)
        guard extent > 0 else { throw ShapeIntelligenceError.invalidSketch }
        let paths = try strokes.enumerated().map { index, stroke in
            let sampled = resample(stroke.points, count: min(128, max(2, stroke.points.count)))
            let normalized = try sampled.map { point -> NormalizedPoint in
                let x = 0.04 + 0.92 * (point.x - minX) / extent; let y = 0.04 + 0.92 * (point.y - minY) / extent
                return try NormalizedPoint(x: x, y: y)
            }
            return try NormalizedStroke(id: stableUUID("sketch-\(index)"), points: normalized)
        }
        let path = try NormalizedPath(strokes: paths)
        return SketchNormalizationResult(normalizedPath: path, sourcePointCount: all.count, outputPointCount: paths.reduce(0) { $0 + $1.points.count }, appliedSteps: [.translate, .scalePreservingAspect, .resample, .simplify])
    }
    private func resample(_ points: [RawCanvasPoint], count: Int) -> [RawCanvasPoint] {
        guard points.count > count else { return points }
        return (0..<count).map { points[Int(Double($0) * Double(points.count - 1) / Double(count - 1))] }
    }
}

public struct DefaultShapeAnchorGenerator: ShapeAnchorGenerating {
    public init() {}
    public func anchors(for path: NormalizedPath) throws -> [NormalizedShapeAnchor] {
        guard let first = path.strokes.first?.points.first, let last = path.strokes.last?.points.last else { throw ShapeIntelligenceError.invalidSketch }
        var result = [NormalizedShapeAnchor(kind: .start, point: first), NormalizedShapeAnchor(kind: .end, point: last)]
        for stroke in path.strokes { for point in stroke.points.dropFirst().dropLast().prefix(10 - max(0, result.count - 2)) { result.append(NormalizedShapeAnchor(kind: .corner, point: point)) } }
        return result
    }
}

public struct DefaultShapeTransformer: Sendable { public init() {} ; public func apply(_ transform: ShapeTransform, to path: NormalizedPath) throws -> NormalizedPath { let c = cos(transform.rotationRadians), s = sin(transform.rotationRadians); return try NormalizedPath(strokes: path.strokes.map { stroke in try NormalizedStroke(id: stroke.id, points: stroke.points.map { p in let dx = p.x - 0.5; let dy = p.y - 0.5; let x = (transform.mirrorHorizontally ? -1.0 : 1.0) * (dx * c - dy * s) + 0.5; let y = dx * s + dy * c + 0.5; return try NormalizedPoint(x: x, y: y) }) }) } }
public struct UnavailableShapeIntentInterpreter: ShapeIntentInterpreting { public init() {} ; public func interpretLocally(text: String) async throws -> ShapeIntent { throw ShapeIntelligenceError.unavailable } }

private func stableUUID(_ text: String) -> UUID { var h: UInt64 = 1469598103934665603; for byte in text.utf8 { h ^= UInt64(byte); h &*= 1099511628211 }; let h2 = h ^ 0x9e3779b97f4a7c15; func byte(_ value: UInt64) -> UInt8 { UInt8(truncatingIfNeeded: value) }; return UUID(uuid: (byte(h >> 56),byte(h >> 48),byte(h >> 40),byte(h >> 32),byte(h >> 24),byte(h >> 16),0x50,byte(h),byte(h2 >> 56),byte(h2 >> 48),byte(h2 >> 40),byte(h2 >> 32),byte(h2 >> 24),byte(h2 >> 16),byte(h2 >> 8),byte(h2))) }

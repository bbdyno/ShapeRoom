import XCTest
@testable import ShapeIntelligence
import Domain

final class ShapeIntelligenceTests: XCTestCase {
    func testAllTemplatesAreDeterministicAndBounded() throws {
        let provider = DefaultShapeTemplateProvider()
        for template in [ShapeTemplate.heart, .star, .dog, .cat, .lightning, .crown, .fish, .initial] {
            let request = TemplateShapeRequest(template: template, initial: template == .initial ? "S" : nil)
            let first = try provider.makeShape(request)
            let second = try provider.makeShape(request)
            XCTAssertEqual(first, second)
            XCTAssertTrue(first.normalizedPath.strokes.flatMap(\.points).allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
        }
        XCTAssertNotEqual(try provider.makeShape(TemplateShapeRequest(template: .initial, initial: "A")), try provider.makeShape(TemplateShapeRequest(template: .initial, initial: "Z")))
    }

    func testSketchNormalizationPreservesEndpointsAndRejectsInvalidInput() throws {
        XCTAssertThrowsError(try DefaultShapeTemplateProvider().makeShape(TemplateShapeRequest(template: .initial)))
        XCTAssertThrowsError(try DefaultSketchNormalizer().normalize([SketchStrokeInput(points: [RawCanvasPoint(x: 0, y: 0)])]))
        let input = [RawCanvasPoint(x: 0, y: 0), RawCanvasPoint(x: 1, y: 0), RawCanvasPoint(x: 2, y: 1), RawCanvasPoint(x: 3, y: 1)]
        let result = try DefaultSketchNormalizer().normalize([SketchStrokeInput(points: input)])
        let points = result.normalizedPath.strokes[0].points
        XCTAssertEqual(try XCTUnwrap(points.first).x, 0.04, accuracy: 0.000_001)
        XCTAssertEqual(try XCTUnwrap(points.first).y, 0.04, accuracy: 0.000_001)
        XCTAssertEqual(try XCTUnwrap(points.last).x, 0.96, accuracy: 0.000_001)
        XCTAssertEqual(try XCTUnwrap(points.last).y, 0.3466666666666667, accuracy: 0.000_001)
        XCTAssertEqual(result.appliedSteps, [.translate, .scalePreservingAspect, .resample, .simplify])
    }

    func testTransformAnchorsAndDeterministicIntent() async throws {
        let path = try NormalizedPath(strokes: [try NormalizedStroke(points: [
            try NormalizedPoint(x: 0.2, y: 0.2), try NormalizedPoint(x: 0.5, y: 0.8), try NormalizedPoint(x: 0.8, y: 0.2)
        ])])
        let anchors = try DefaultShapeAnchorGenerator().anchors(for: path)
        XCTAssertEqual(anchors.map(\.kind), [.start, .end, .corner])
        XCTAssertEqual(try DefaultShapeTransformer().apply(ShapeTransform(), to: path), path)
        let rotated = try DefaultShapeTransformer().apply(ShapeTransform(rotationRadians: .pi / 4), to: path)
        XCTAssertTrue(rotated.strokes.flatMap(\.points).allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
        XCTAssertNotEqual(rotated, path)
        let intent = try await DeterministicShapeIntentInterpreter().interpretLocally(text: "make a heart route")
        XCTAssertEqual(intent.suggestedTemplate, .heart)
        XCTAssertEqual(intent.confidence, 1)
        let unknown = try await DeterministicShapeIntentInterpreter().interpretLocally(text: "37.5665, 126.9780")
        XCTAssertNil(unknown.suggestedTemplate)
        let korean = try await DeterministicShapeIntentInterpreter().interpretLocally(text: "고양이 모양으로 만들어줘")
        XCTAssertEqual(korean.suggestedTemplate, .cat)
    }

    func testOptionalAdaptersFailClosedWhenNoModelIsConfigured() async throws {
        XCTAssertThrowsError(try CoreMLVisionShapeIntentInterpreter().loadBundledModel())
        do {
            _ = try await CoreMLVisionShapeIntentInterpreter().interpretLocally(text: "heart")
            XCTFail("missing Core ML model must be explicit")
        } catch let error as ShapeIntelligenceError {
            XCTAssertEqual(error, .modelUnavailable)
        }
        do {
            _ = try await MLKitShapeIntentInterpreter().interpretLocally(text: "heart")
            XCTFail("ML Kit boundary must fail without a linked adapter")
        } catch {}
        do {
            _ = try await UnavailableShapeIntentInterpreter().interpretLocally(text: "heart")
            XCTFail("unavailable adapter must fail")
        } catch {}
        XCTAssertFalse(StaticOnDeviceModelAvailability(available: false).isAvailable())
    }

    func testValidatedDecodedIntentAndTransformRejectMalformedValues() throws {
        XCTAssertThrowsError(try JSONDecoder().decode(ShapeIntent.self, from: Data(#"{"suggestedTemplate":"heart","confidence":1.1}"#.utf8)))
        XCTAssertThrowsError(try JSONDecoder().decode(ShapeTransform.self, from: Data(#"{"rotationRadians":"NaN","mirrorHorizontally":false}"#.utf8)))
        XCTAssertThrowsError(try DefaultShapeTransformer().apply(ShapeTransform(rotationRadians: .pi / 4), to: try NormalizedPath(strokes: [try NormalizedStroke(points: [try NormalizedPoint(x: 0, y: 0), try NormalizedPoint(x: 1, y: 0)])])))
    }
}

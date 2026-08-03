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
    }
    func testSketchAndInitialValidation() throws {
        XCTAssertThrowsError(try DefaultShapeTemplateProvider().makeShape(TemplateShapeRequest(template: .initial)))
        XCTAssertThrowsError(try DefaultSketchNormalizer().normalize([SketchStrokeInput(points: [RawCanvasPoint(x: 0, y: 0)])]))
        let result = try DefaultSketchNormalizer().normalize([SketchStrokeInput(points: [RawCanvasPoint(x: 0, y: 0), RawCanvasPoint(x: 10, y: 10)])])
        XCTAssertEqual(result.normalizedPath.strokes.count, 1)
    }
}

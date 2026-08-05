import XCTest
@testable import FeatureRun

final class FeatureRunTests: XCTestCase {
    @MainActor
    func testImportFirstAndManualLocalStatesRemainSeparate() {
        let model = RunViewModel()
        model.selectedChoice = .healthImport
        model.continueFromMethod()
        XCTAssertEqual(model.phase, .importPrimer)
        model.continueAfterPrimer()
        XCTAssertEqual(model.phase, .importing)
        model.selectedChoice = .manualLocal
        model.returnToMethod()
        model.continueFromMethod()
        XCTAssertEqual(model.phase, .review)
    }
}

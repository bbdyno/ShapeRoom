import XCTest
@testable import FeatureProfile

@MainActor final class FeatureProfileTests: XCTestCase {
    func testDeleteIsLocalRequest() { let model = ProfileViewModel(); XCTAssertFalse(model.deletionRequested); model.deleteLocalData(); XCTAssertTrue(model.deletionRequested) }
    func testFreeQuotaContract() { let quota = ProfileQuota(); XCTAssertEqual(quota.standardLimit, 4); XCTAssertEqual(quota.precisionLimit, 1) }
}

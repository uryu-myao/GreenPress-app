import XCTest
@testable import LightKit

final class LightTierTests: XCTestCase {
    func testTierBoundaries() {
        XCTAssertEqual(LightTier(dli: 0.5), .veryDark)
        XCTAssertEqual(LightTier(dli: 0.6), .low)
        XCTAssertEqual(LightTier(dli: 1.6), .low)
        XCTAssertEqual(LightTier(dli: 3.1), .medium)
        XCTAssertEqual(LightTier(dli: 7.0), .brightIndirect)
        XCTAssertEqual(LightTier(dli: 8.6), .sunny)
        XCTAssertEqual(LightTier(dli: 30), .sunny)
    }

    func testTierBounds() {
        XCTAssertNil(LightTier.veryDark.lowerBound)
        XCTAssertEqual(LightTier.medium.lowerBound, 1.7)
        XCTAssertEqual(LightTier.medium.upperBound, 4.3)
        XCTAssertNil(LightTier.sunny.upperBound)
    }

    func testRangeInsideOneTierIsNotNearBoundary() {
        let range = DLIRange.around(3.1, relativeUncertainty: 0.25) // 2.3 ... 3.9
        XCTAssertEqual(range.tier, .medium)
        XCTAssertFalse(range.isNearBoundary)
    }

    func testRangeAcrossTiersIsNearBoundary() {
        let range = DLIRange.around(4.0, relativeUncertainty: 0.3) // 2.8 ... 5.2
        XCTAssertTrue(range.isNearBoundary)
    }

    func testMonsteraFit() {
        // Monstera deliciosa in plants_seed_v0.1: min 0.2, ideal 1.7–8.6
        let monstera = PlantLightNeed(minimum: 0.2, idealLow: 1.7, idealHigh: 8.6)
        XCTAssertEqual(monstera.fit(dli: 3.1), .comfortable)
        XCTAssertEqual(monstera.fit(dli: 9.0), .tooBright)
        XCTAssertEqual(monstera.fit(dli: 1.0), .dim)
    }

    func testRubberPlantFit() {
        // Ficus elastica: min 0.6, ideal 4.3 and up
        let rubber = PlantLightNeed(minimum: 0.6, idealLow: 4.3, idealHigh: nil)
        XCTAssertEqual(rubber.fit(dli: 7.0), .comfortable)
        XCTAssertEqual(rubber.fit(dli: 3.1), .dim)
        XCTAssertEqual(rubber.fit(dli: 1.6), .veryDim)
        XCTAssertEqual(rubber.fit(dli: 0.5), .tooDark)
        XCTAssertEqual(rubber.fit(dli: 40), .comfortable)
    }

    func testEstimateModeTiers() {
        XCTAssertEqual(LightEstimator.tier(distance: .sill, obstruction: .none), .brightIndirect)
        XCTAssertEqual(LightEstimator.tier(distance: .withinOneMeter, obstruction: .building), .low)
        XCTAssertEqual(LightEstimator.tier(distance: .deepInRoom, obstruction: .trees), .veryDark)
    }
}

import XCTest
@testable import LightKit

final class LightUnitsTests: XCTestCase {
    func testDaylightConversionMatchesMSU() throws {
        let ppfd = try XCTUnwrap(LightUnits.ppfd(lux: 54, source: .daylight))
        XCTAssertEqual(ppfd, 1.0, accuracy: 1e-9)
    }

    func testGrowLightCannotBeConvertedFromLux() {
        XCTAssertNil(LightUnits.ppfd(lux: 1000, source: .redBlueGrowLight))
        XCTAssertNil(LightUnits.ppfd(lux: 1000, source: .unknown))
    }

    func testDLIFromConstantPPFD() {
        XCTAssertEqual(LightUnits.dli(ppfd: 100, hours: 12), 4.32, accuracy: 1e-9)
    }

    func testFootCandleRuleUsedByPlantLibrary() {
        // UGA medium-tier minimum, 75 ft-c over 12 h
        XCTAssertEqual(LightUnits.dli(footCandles: 75), 0.648, accuracy: 1e-9)
        XCTAssertEqual(LightUnits.dli(footCandles: 1000), 8.64, accuracy: 1e-9)
    }
}

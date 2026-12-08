import XCTest
@testable import LightKit

final class ExposureMeterTests: XCTestCase {
    func testIncidentMeterEquation() {
        // k × N² / (t × S) = 250 × 4 / (0.01 × 100)
        XCTAssertEqual(ExposureMeter.lux(aperture: 2, exposureSeconds: 0.01, iso: 100), 1000, accuracy: 1e-9)
    }

    func testBrighterPictureMeansMoreLight() {
        let atTarget = ExposureMeter.lux(aperture: 2, exposureSeconds: 0.01, iso: 100, meanLuma: ExposureMeter.targetLuma)
        let brighter = ExposureMeter.lux(aperture: 2, exposureSeconds: 0.01, iso: 100, meanLuma: ExposureMeter.targetLuma * 2)
        XCTAssertEqual(atTarget, 1000, accuracy: 1e-9)
        XCTAssertEqual(brighter, 2000, accuracy: 1e-9)
    }

    func testInvalidExposureGivesZero() {
        XCTAssertEqual(ExposureMeter.lux(aperture: 2, exposureSeconds: 0, iso: 100), 0)
    }

    func testImpliedKRoundTrip() throws {
        let k = try XCTUnwrap(ExposureMeter.impliedK(referenceLux: 1000, aperture: 2, exposureSeconds: 0.01, iso: 100, meanLuma: 0.46))
        XCTAssertEqual(k, 250, accuracy: 1e-9)
        XCTAssertNil(ExposureMeter.impliedK(referenceLux: 0, aperture: 2, exposureSeconds: 0.01, iso: 100))
    }

    func testDiffuserUncertaintyOrder() {
        XCTAssertLessThan(DiffuserKind.dedicated.relativeUncertainty, DiffuserKind.copyPaper.relativeUncertainty)
        XCTAssertLessThan(DiffuserKind.copyPaper.relativeUncertainty, DiffuserKind.none.relativeUncertainty)
    }
}

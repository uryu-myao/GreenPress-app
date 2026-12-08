import XCTest
@testable import LightKit

final class SolarPositionTests: XCTestCase {
    private let tokyo = (latitude: 35.68, longitude: 139.77)

    private func utc(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func sun(_ date: Date) -> SolarPosition {
        SolarPosition.at(date, latitude: tokyo.latitude, longitude: tokyo.longitude)
    }

    func testSummerSolsticeSolarNoon() {
        // Solar noon in Tokyo ≈ 11:43 JST; expected elevation 90 − (35.68 − 23.44) ≈ 77.8°
        let position = sun(utc(2026, 6, 21, 2, 43))
        XCTAssertEqual(position.elevation, 77.8, accuracy: 0.5)
        XCTAssertEqual(position.azimuth, 180, accuracy: 3)
    }

    func testEquinoxAndWinterNoon() {
        XCTAssertEqual(sun(utc(2026, 3, 20, 2, 47)).elevation, 53.7, accuracy: 0.5)
        XCTAssertEqual(sun(utc(2026, 12, 21, 2, 38)).elevation, 30.9, accuracy: 0.5)
    }

    func testNightIsBelowHorizon() {
        XCTAssertLessThan(sun(utc(2026, 6, 21, 15, 0)).elevation, 0) // midnight JST
    }

    func testMorningSunIsEastAndEveningSunIsWest() {
        let morning = sun(utc(2026, 6, 20, 21, 30)) // 06:30 JST
        let evening = sun(utc(2026, 6, 21, 8, 0))   // 17:00 JST
        XCTAssertEqual(morning.azimuth, 76.7, accuracy: 1)
        XCTAssertEqual(evening.azimuth, 284.0, accuracy: 1)
    }
}

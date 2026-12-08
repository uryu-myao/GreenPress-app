import XCTest
@testable import LightKit

final class DayCurveTests: XCTestCase {
    private var tokyoCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return calendar
    }

    private func tokyoTime(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        tokyoCalendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    private let eastWindow = DayCurveModel(latitude: 35.68, longitude: 139.77, windowAzimuth: 90)

    func testSingleMorningReadingInEastWindow() throws {
        // 1,820 lux of daylight ≈ 33.7 µmol/m²/s, measured at 10:20 on 16 Nov
        let measuredAt = tokyoTime(11, 16, 10, 20)
        let estimate = try XCTUnwrap(eastWindow.estimateDay(measuredPPFD: 33.7, at: measuredAt, calendar: tokyoCalendar))

        XCTAssertEqual(estimate.points.count, 144)
        XCTAssertEqual(estimate.dli, 0.78, accuracy: 0.02)

        let atMeasurement = try XCTUnwrap(estimate.points.first { $0.date == measuredAt })
        XCTAssertEqual(atMeasurement.ppfd, 33.7, accuracy: 1e-6)
    }

    func testEastWindowGetsMoreLightInTheMorning() throws {
        let estimate = try XCTUnwrap(eastWindow.estimateDay(measuredPPFD: 33.7, at: tokyoTime(11, 16, 10, 20), calendar: tokyoCalendar))
        let noon = tokyoTime(11, 16, 12, 0)
        let morning = estimate.points.filter { $0.date < noon }.reduce(0) { $0 + $1.ppfd }
        let afternoon = estimate.points.filter { $0.date >= noon }.reduce(0) { $0 + $1.ppfd }
        XCTAssertGreaterThan(morning, afternoon)
    }

    func testNightReadingCannotBeScaled() {
        XCTAssertNil(eastWindow.estimateDay(measuredPPFD: 5, at: tokyoTime(11, 16, 22, 0), calendar: tokyoCalendar))
    }

    func testSeveralReadingsAreAveraged() throws {
        let one = try XCTUnwrap(eastWindow.estimateDay(measuredPPFD: 33.7, at: tokyoTime(11, 16, 10, 20), calendar: tokyoCalendar))
        let readings = [
            DayCurveModel.Reading(date: tokyoTime(11, 16, 10, 20), ppfd: 33.7),
            DayCurveModel.Reading(date: tokyoTime(11, 16, 22, 0), ppfd: 5) // ignored: night
        ]
        let combined = try XCTUnwrap(eastWindow.estimateDay(readings: readings, calendar: tokyoCalendar))
        XCTAssertEqual(combined.dli, one.dli, accuracy: 1e-9)
    }
}

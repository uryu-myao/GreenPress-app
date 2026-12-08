import Foundation

/// Estimates a whole day of light at one spot from one or more readings (model v0).
///
/// Relative light = sin(sun elevation) × (0.5 + 0.5 × max(0, cos(sun azimuth − window azimuth))),
/// scaled so the curve passes through the measured values. Placeholder until it is calibrated
/// against repeated real measurements (docs/decisions.md #5). It ignores buildings, trees and
/// weather changes during the day.
public struct DayCurveModel: Sendable {
    public var latitude: Double
    public var longitude: Double
    /// Direction the window faces, degrees clockwise from north. nil = unknown.
    public var windowAzimuth: Double?

    public static let stepMinutes = 10.0
    /// Below this relative light a reading is too close to dawn or dusk to scale from.
    public static let minimumUsableRelativeLight = 0.02

    public init(latitude: Double, longitude: Double, windowAzimuth: Double?) {
        self.latitude = latitude
        self.longitude = longitude
        self.windowAzimuth = windowAzimuth
    }

    public struct Point: Equatable, Sendable {
        public let date: Date
        public let ppfd: Double
    }

    public struct Reading: Equatable, Sendable {
        public let date: Date
        public let ppfd: Double
        public init(date: Date, ppfd: Double) {
            self.date = date
            self.ppfd = ppfd
        }
    }

    public struct DayEstimate: Equatable, Sendable {
        public let points: [Point]
        /// mol·m⁻²·d⁻¹
        public let dli: Double
    }

    /// Unitless relative light at the plant position.
    public func relativeLight(at date: Date) -> Double {
        let sun = SolarPosition.at(date, latitude: latitude, longitude: longitude)
        guard sun.elevation > 0 else { return 0 }
        let sky = sin(sun.elevation * Double.pi / 180)
        var facing = 0.5
        if let window = windowAzimuth {
            let difference = (sun.azimuth - window) * Double.pi / 180
            facing = 0.5 + 0.5 * max(0, cos(difference))
        }
        return sky * facing
    }

    /// Full-day curve for the calendar day of the readings. Returns nil when no reading was
    /// taken in usable daylight. Several readings are combined by averaging their scale factors.
    public func estimateDay(readings: [Reading], calendar: Calendar = .current) -> DayEstimate? {
        let scales = readings.compactMap { reading -> Double? in
            let relative = relativeLight(at: reading.date)
            return relative >= Self.minimumUsableRelativeLight ? reading.ppfd / relative : nil
        }
        guard let first = readings.first, !scales.isEmpty else { return nil }
        let scale = scales.reduce(0, +) / Double(scales.count)

        let start = calendar.startOfDay(for: first.date)
        let stepSeconds = Self.stepMinutes * 60
        let steps = Int(24 * 60 / Self.stepMinutes)
        var points: [Point] = []
        points.reserveCapacity(steps)
        var total = 0.0
        for index in 0..<steps {
            let date = start.addingTimeInterval(Double(index) * stepSeconds)
            let ppfd = scale * relativeLight(at: date)
            points.append(Point(date: date, ppfd: ppfd))
            total += ppfd * stepSeconds
        }
        return DayEstimate(points: points, dli: total / 1_000_000)
    }

    public func estimateDay(measuredPPFD: Double, at date: Date, calendar: Calendar = .current) -> DayEstimate? {
        estimateDay(readings: [Reading(date: date, ppfd: measuredPPFD)], calendar: calendar)
    }
}

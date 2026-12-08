import Foundation

/// Sun position from the NOAA general solar position equations
/// (https://gml.noaa.gov/grad/solcalc/solareqns.PDF). Accurate to well under a degree,
/// which is far more than the light model needs.
public struct SolarPosition: Equatable, Sendable {
    /// Degrees above the horizon (negative at night).
    public let elevation: Double
    /// Degrees clockwise from true north.
    public let azimuth: Double

    public init(elevation: Double, azimuth: Double) {
        self.elevation = elevation
        self.azimuth = azimuth
    }

    public static func at(_ date: Date, latitude: Double, longitude: Double) -> SolarPosition {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let parts = calendar.dateComponents([.year, .hour, .minute, .second], from: date)
        let dayOfYear = Double(calendar.ordinality(of: .day, in: .year, for: date) ?? 1)
        let year = parts.year ?? 2000
        let isLeapYear = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
        let daysInYear = isLeapYear ? 366.0 : 365.0
        let hour = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600

        let gamma = 2 * Double.pi / daysInYear * (dayOfYear - 1 + (hour - 12) / 24)
        let equationOfTime = 229.18 * (0.000075
            + 0.001868 * cos(gamma) - 0.032077 * sin(gamma)
            - 0.014615 * cos(2 * gamma) - 0.040849 * sin(2 * gamma))
        let declination = 0.006918
            - 0.399912 * cos(gamma) + 0.070257 * sin(gamma)
            - 0.006758 * cos(2 * gamma) + 0.000907 * sin(2 * gamma)
            - 0.002697 * cos(3 * gamma) + 0.00148 * sin(3 * gamma)

        var trueSolarMinutes = (hour * 60 + equationOfTime + 4 * longitude).truncatingRemainder(dividingBy: 1440)
        if trueSolarMinutes < 0 { trueSolarMinutes += 1440 }
        let hourAngle = (trueSolarMinutes / 4 - 180) * Double.pi / 180

        let lat = latitude * Double.pi / 180
        let cosZenith = min(1, max(-1, sin(lat) * sin(declination) + cos(lat) * cos(declination) * cos(hourAngle)))
        let zenith = acos(cosZenith)
        let elevation = 90 - zenith * 180 / Double.pi

        let denominator = cos(lat) * sin(zenith)
        var azimuth = 180.0
        if abs(denominator) > 1e-9 {
            let cosTheta = min(1, max(-1, (sin(lat) * cos(zenith) - sin(declination)) / denominator))
            let theta = acos(cosTheta) * 180 / Double.pi
            azimuth = hourAngle > 0
                ? (theta + 180).truncatingRemainder(dividingBy: 360)
                : (540 - theta).truncatingRemainder(dividingBy: 360)
        }
        return SolarPosition(elevation: elevation, azimuth: azimuth)
    }
}

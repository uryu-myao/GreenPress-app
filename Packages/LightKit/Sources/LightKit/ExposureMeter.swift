import Foundation

/// Turns camera exposure settings into illuminance.
///
/// With a diffuser over the lens the camera sees an even grey field, so the exposure the
/// auto-exposure picks reflects how much light arrives. Incident-light meter equation:
/// E = k × N² / (t × S), corrected by how far the picture's brightness is from the
/// auto-exposure target. k depends on the phone model and the diffuser; the default is the
/// ISO 2720 flat-receptor constant and must be replaced by calibrated values.
public enum ExposureMeter {
    public static let defaultCalibrationK = 250.0
    /// Mean luma (0...1) auto exposure aims for, roughly 18% grey after gamma.
    public static let targetLuma = 0.46

    public static func lux(
        aperture: Double,
        exposureSeconds: Double,
        iso: Double,
        meanLuma: Double? = nil,
        k: Double = defaultCalibrationK
    ) -> Double {
        guard aperture > 0, exposureSeconds > 0, iso > 0 else { return 0 }
        var lux = k * aperture * aperture / (exposureSeconds * iso)
        if let luma = meanLuma, luma > 0 {
            lux *= luma / targetLuma
        }
        return lux
    }

    /// The calibration constant that would make the camera agree with a reference meter.
    public static func impliedK(
        referenceLux: Double,
        aperture: Double,
        exposureSeconds: Double,
        iso: Double,
        meanLuma: Double? = nil
    ) -> Double? {
        let uncalibrated = lux(aperture: aperture, exposureSeconds: exposureSeconds, iso: iso, meanLuma: meanLuma, k: 1)
        guard uncalibrated > 0, referenceLux > 0 else { return nil }
        return referenceLux / uncalibrated
    }
}

/// What covers the front camera during a reading.
public enum DiffuserKind: String, CaseIterable, Codable, Sendable {
    case copyPaper
    case tissue
    case stickyNote
    case dedicated
    case none

    /// ±fraction used to turn one reading into a range. Placeholders until the
    /// calibration experiment (docs/decisions.md #3).
    public var relativeUncertainty: Double {
        switch self {
        case .copyPaper: return 0.30
        case .tissue: return 0.40
        case .stickyNote: return 0.35
        case .dedicated: return 0.10
        case .none: return 0.60
        }
    }
}

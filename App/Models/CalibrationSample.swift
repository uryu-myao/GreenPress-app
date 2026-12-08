import Foundation
import SwiftData
import LightKit

/// One reading from the measurement demo, optionally paired with a lux meter reading.
/// Exported as CSV to work out the calibration constant per phone and diffuser.
@Model
final class CalibrationSample {
    var id: UUID = UUID()
    var takenAt: Date = Date()
    var deviceModel: String = ""
    var diffuserRaw: String = DiffuserKind.copyPaper.rawValue
    var iso: Double = 0
    var exposureSeconds: Double = 0
    var aperture: Double = 0
    var meanLuma: Double = 0
    var lumaCV: Double = 0
    var tiltDegrees: Double?
    var sampleCount: Int = 0
    /// Camera estimate with the default k = 250.
    var uncalibratedLux: Double = 0
    var referenceLux: Double?
    var note: String = ""

    init(
        takenAt: Date,
        deviceModel: String,
        diffuser: DiffuserKind,
        iso: Double,
        exposureSeconds: Double,
        aperture: Double,
        meanLuma: Double,
        lumaCV: Double,
        tiltDegrees: Double?,
        sampleCount: Int,
        uncalibratedLux: Double,
        referenceLux: Double?
    ) {
        self.takenAt = takenAt
        self.deviceModel = deviceModel
        self.diffuserRaw = diffuser.rawValue
        self.iso = iso
        self.exposureSeconds = exposureSeconds
        self.aperture = aperture
        self.meanLuma = meanLuma
        self.lumaCV = lumaCV
        self.tiltDegrees = tiltDegrees
        self.sampleCount = sampleCount
        self.uncalibratedLux = uncalibratedLux
        self.referenceLux = referenceLux
    }

    var impliedK: Double? {
        guard let reference = referenceLux else { return nil }
        return ExposureMeter.impliedK(
            referenceLux: reference,
            aperture: aperture,
            exposureSeconds: exposureSeconds,
            iso: iso,
            meanLuma: meanLuma
        )
    }
}

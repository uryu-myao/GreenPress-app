import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// CSV export of calibration samples, shared through ShareLink.
struct CalibrationCSV: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { csv in
            Data(csv.text.utf8)
        }
        .suggestedFileName("greenpress-calibration.csv")
    }

    static let header = [
        "taken_at", "device", "diffuser", "iso", "exposure_s", "aperture",
        "mean_luma", "luma_cv", "tilt_deg", "samples",
        "uncalibrated_lux_k250", "reference_lux", "implied_k"
    ].joined(separator: ",")

    init(samples: [CalibrationSample]) {
        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.timeZone = .current
        func number(_ value: Double?, _ digits: Int = 4) -> String {
            guard let value else { return "" }
            return String(format: "%.\(digits)f", value)
        }
        let rows = samples.map { sample in
            [
                dateFormatter.string(from: sample.takenAt),
                sample.deviceModel,
                sample.diffuserRaw,
                number(sample.iso, 1),
                number(sample.exposureSeconds, 6),
                number(sample.aperture, 2),
                number(sample.meanLuma),
                number(sample.lumaCV),
                number(sample.tiltDegrees, 1),
                String(sample.sampleCount),
                number(sample.uncalibratedLux, 1),
                number(sample.referenceLux, 1),
                number(sample.impliedK, 1)
            ].joined(separator: ",")
        }
        text = ([Self.header] + rows).joined(separator: "\n") + "\n"
    }
}

enum DeviceInfo {
    /// Hardware identifier such as "iPhone16,1".
    static var modelIdentifier: String {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}

import Foundation
import SwiftData
import LightKit

// SwiftData models. Kept CloudKit-compatible so iCloud sync can be switched on later:
// every property has a default or is optional, relationships are optional, no unique attributes.

/// A place in the home where plants can stand (a shelf, a windowsill).
@Model
final class Spot {
    var id: UUID = UUID()
    var name: String = ""
    var roomName: String = ""
    /// Direction the nearest window faces, degrees clockwise from north.
    var windowAzimuth: Double?
    var latitude: Double?
    var longitude: Double?
    var note: String = ""
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \LightMeasurement.spot)
    var measurements: [LightMeasurement]? = []

    @Relationship(deleteRule: .nullify, inverse: \UserPlant.spot)
    var plants: [UserPlant]? = []

    init(name: String, roomName: String = "", windowAzimuth: Double? = nil) {
        self.name = name
        self.roomName = roomName
        self.windowAzimuth = windowAzimuth
    }

    var latestMeasurement: LightMeasurement? {
        (measurements ?? []).max { $0.takenAt < $1.takenAt }
    }
}

enum MeasurementMethod: String, CaseIterable, Codable {
    /// No diffuser: tier from window distance and obstruction only.
    case estimate
    /// Front camera covered with paper or tissue.
    case paper
    /// Dedicated diffuser or a calibrated device.
    case precise

    var label: String {
        switch self {
        case .estimate: return "估算"
        case .paper: return "白纸测光"
        case .precise: return "精确测光"
        }
    }
}

@Model
final class LightMeasurement {
    var id: UUID = UUID()
    var takenAt: Date = Date()
    var methodRaw: String = MeasurementMethod.paper.rawValue
    var diffuserRaw: String = DiffuserKind.copyPaper.rawValue
    var lightSourceRaw: String = LightSource.daylight.rawValue
    var lux: Double?
    var ppfd: Double?
    /// Estimated full-day DLI range (mol·m⁻²·d⁻¹). nil in estimate mode.
    var dliLow: Double?
    var dliMid: Double?
    var dliHigh: Double?
    /// Tier from estimate mode, or derived from dliMid.
    var tierRaw: Int?
    var tiltDegrees: Double?
    var lumaCV: Double?
    var spot: Spot?

    init(takenAt: Date = Date(), method: MeasurementMethod, diffuser: DiffuserKind) {
        self.takenAt = takenAt
        self.methodRaw = method.rawValue
        self.diffuserRaw = diffuser.rawValue
    }

    var method: MeasurementMethod {
        get { MeasurementMethod(rawValue: methodRaw) ?? .paper }
        set { methodRaw = newValue.rawValue }
    }

    var diffuser: DiffuserKind {
        get { DiffuserKind(rawValue: diffuserRaw) ?? .copyPaper }
        set { diffuserRaw = newValue.rawValue }
    }

    var dliRange: DLIRange? {
        guard let low = dliLow, let mid = dliMid, let high = dliHigh else { return nil }
        return DLIRange(low: low, mid: mid, high: high)
    }

    var tier: LightTier? {
        if let raw = tierRaw { return LightTier(rawValue: raw) }
        return dliMid.map(LightTier.init(dli:))
    }
}

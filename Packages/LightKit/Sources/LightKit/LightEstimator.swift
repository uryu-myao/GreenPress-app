import Foundation

/// Estimate mode for people with nothing to cover the camera: gives a tier only, never a number.
/// The rules are placeholders (v0) to be checked against camera readings.
public enum WindowDistance: String, CaseIterable, Codable, Sendable {
    case sill
    case withinOneMeter
    case twoToThreeMeters
    case deepInRoom

    var baseTier: LightTier {
        switch self {
        case .sill: return .brightIndirect
        case .withinOneMeter: return .medium
        case .twoToThreeMeters: return .low
        case .deepInRoom: return .veryDark
        }
    }
}

public enum WindowObstruction: String, CaseIterable, Codable, Sendable {
    case none
    case building
    case trees

    var tierDrop: Int { self == .none ? 0 : 1 }
}

public enum LightEstimator {
    public static func tier(distance: WindowDistance, obstruction: WindowObstruction) -> LightTier {
        LightTier(rawValue: max(0, distance.baseTier.rawValue - obstruction.tierDrop)) ?? .veryDark
    }
}

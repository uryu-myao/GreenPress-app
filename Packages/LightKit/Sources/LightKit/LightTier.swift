import Foundation

/// Light tiers used across the app (colours, labels, plant matching).
/// Boundaries come from UGA B1318 preferred ranges converted at 12 h/day (tier_rule_v1).
public enum LightTier: Int, CaseIterable, Comparable, Codable, Sendable {
    case veryDark = 0
    case low
    case medium
    case brightIndirect
    case sunny

    /// Lower bound (mol·m⁻²·d⁻¹) of `.low`, `.medium`, `.brightIndirect` and `.sunny`.
    public static let boundaries: [Double] = [0.6, 1.7, 4.3, 8.6]

    public init(dli: Double) {
        var tier = LightTier.veryDark
        for (index, bound) in Self.boundaries.enumerated() where dli >= bound {
            tier = LightTier(rawValue: index + 1) ?? .sunny
        }
        self = tier
    }

    public var lowerBound: Double? {
        rawValue == 0 ? nil : Self.boundaries[rawValue - 1]
    }

    public var upperBound: Double? {
        rawValue < Self.boundaries.count ? Self.boundaries[rawValue] : nil
    }

    public static func < (lhs: LightTier, rhs: LightTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// A DLI estimate with its uncertainty. The app always shows a range, never a single number.
public struct DLIRange: Equatable, Codable, Sendable {
    public var low: Double
    public var mid: Double
    public var high: Double

    public init(low: Double, mid: Double, high: Double) {
        self.low = low
        self.mid = mid
        self.high = high
    }

    /// `relativeUncertainty` of 0.3 means ±30%.
    public static func around(_ mid: Double, relativeUncertainty: Double) -> DLIRange {
        DLIRange(low: mid * (1 - relativeUncertainty), mid: mid, high: mid * (1 + relativeUncertainty))
    }

    public var tier: LightTier { LightTier(dli: mid) }

    /// True when the range crosses a tier boundary, so the tier conclusion is not certain.
    public var isNearBoundary: Bool { LightTier(dli: low) != LightTier(dli: high) }
}

/// What a species needs, from the plant library (`light.dli_*`).
public struct PlantLightNeed: Equatable, Codable, Sendable {
    public var minimum: Double
    public var idealLow: Double
    public var idealHigh: Double?

    public init(minimum: Double, idealLow: Double, idealHigh: Double?) {
        self.minimum = minimum
        self.idealLow = idealLow
        self.idealHigh = idealHigh
    }

    public func fit(dli: Double) -> PlantFit {
        if let high = idealHigh, dli > high { return .tooBright }
        if dli >= idealLow { return .comfortable }
        if dli >= minimum && dli >= idealLow * 0.5 { return .dim }
        if dli >= minimum { return .veryDim }
        return .tooDark
    }
}

public enum PlantFit: String, Codable, Sendable {
    /// Above the ideal range: watch for scorched or faded leaves.
    case tooBright
    case comfortable
    /// Survives but grows slowly.
    case dim
    /// Below half of the ideal minimum but still above survival.
    case veryDim
    /// Below the survival minimum.
    case tooDark
}

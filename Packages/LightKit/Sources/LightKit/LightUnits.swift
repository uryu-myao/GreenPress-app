import Foundation

/// The kind of light hitting the plant. Lux is weighted for the human eye, so converting it
/// to photosynthetic photons (PPFD) needs a factor that depends on the spectrum.
public enum LightSource: String, CaseIterable, Codable, Sendable {
    case daylight
    case whiteLED
    case fluorescent
    case highPressureSodium
    case redBlueGrowLight
    case unknown

    /// µmol·m⁻²·s⁻¹ per lux, or nil when lux cannot be converted reliably.
    ///
    /// Daylight: 1 µmol/m²/s = 54 lux (Runkle, MSU 2012). The other values are approximations
    /// (see docs/decisions.md #4). Red/blue grow lights look dim to the eye but are strong for
    /// plants, so lux badly underestimates them.
    public var ppfdPerLux: Double? {
        switch self {
        case .daylight: return 1.0 / 54.0
        case .whiteLED: return 0.015
        case .fluorescent: return 0.0135
        case .highPressureSodium: return 0.012
        case .redBlueGrowLight, .unknown: return nil
        }
    }
}

public enum LightUnits {
    public static let luxPerFootCandle = 10.7639

    /// Photosynthetic photon flux density (µmol·m⁻²·s⁻¹) from illuminance.
    public static func ppfd(lux: Double, source: LightSource = .daylight) -> Double? {
        source.ppfdPerLux.map { lux * $0 }
    }

    /// Daily light integral (mol·m⁻²·d⁻¹) for a constant PPFD held for `hours`.
    public static func dli(ppfd: Double, hours: Double) -> Double {
        ppfd * hours * 3600 / 1_000_000
    }

    /// DLI for a constant foot-candle level, using sunlight (5 ft-c per µmol·m⁻²·s⁻¹).
    /// With the default 12 h this is the rule used for the plant library: 1 ft-c ≈ 0.00864 mol/m²/d.
    public static func dli(footCandles: Double, hours: Double = 12) -> Double {
        dli(ppfd: footCandles / 5.0, hours: hours)
    }
}

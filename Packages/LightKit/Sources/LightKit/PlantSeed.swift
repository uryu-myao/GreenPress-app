import Foundation

/// The bundled plant library (`data/plants_seed_v0.1.json`). Only the fields the app uses are decoded.
public struct PlantSeedFile: Decodable, Sendable {
    public let schemaVersion: String
    public let plants: [PlantSeed]

    public static func decode(from data: Data) throws -> PlantSeedFile {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(PlantSeedFile.self, from: data)
    }
}

public struct PlantSeed: Decodable, Identifiable, Sendable {
    public let id: String
    public let scientificName: String
    public let rank: String
    public let names: Names
    public let category: String
    public let markets: [String]
    public let light: Light?
    public let care: Care?
    public let status: Status

    public struct Names: Decodable, Sendable {
        public let zh: String
        public let ja: String
        public let en: String
    }

    public struct Light: Decodable, Sendable {
        public let tiers: [String]
        public let dliMin: Double
        public let dliIdealLow: Double
        public let dliIdealHigh: Double?
        public let directSunOk: Bool
    }

    public struct Care: Decodable, Sendable {
        public let waterCode: String?
        public let waterIntervalDaysBase: Int?
        public let humidity: String?
        public let temperatureClass: String?
        public let tempMinC: Double?
        public let fertilizeDays: Int?
        public let growthForm: String?
        public let turnPotReminder: Bool?
    }

    public enum Status: String, Decodable, Sendable {
        case ready
        case partial
        case needsSource = "needs_source"
    }

    public var lightNeed: PlantLightNeed? {
        light.map { PlantLightNeed(minimum: $0.dliMin, idealLow: $0.dliIdealLow, idealHigh: $0.dliIdealHigh) }
    }

    /// Case-insensitive match on any of the three names or the scientific name.
    public func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return true }
        return [names.zh, names.ja, names.en, scientificName].contains { $0.lowercased().contains(needle) }
    }
}

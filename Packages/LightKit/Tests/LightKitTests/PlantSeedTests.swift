import XCTest
@testable import LightKit

final class PlantSeedTests: XCTestCase {
    private let sample = """
    {
      "schema_version": "0.1",
      "generated": "2026-11-16",
      "plants": [
        {
          "id": "monstera-deliciosa", "scientific_name": "Monstera deliciosa", "rank": "species",
          "names": {"zh": "龟背竹", "ja": "モンステラ", "en": "Monstera"},
          "category": "foliage", "markets": ["CN", "JP", "US", "EU"],
          "light": {"tiers": ["high", "medium", "low"], "tier_source": "uga_b1318",
                    "dli_min": 0.2, "dli_min_source": "tier_rule_v1",
                    "dli_ideal_low": 1.7, "dli_ideal_high": 8.6, "dli_ideal_source": "tier_rule_v1",
                    "direct_sun_ok": false},
          "care": {"water_code": "surface_dry", "water_interval_days_base": 7, "humidity": "average",
                   "temperature_class": "average", "temp_min_c": 18, "fertilize_days": 14,
                   "growth_form": "climbing", "turn_pot_reminder": false},
          "status": "ready"
        },
        {
          "id": "ficus-elastica", "scientific_name": "Ficus elastica", "rank": "species",
          "names": {"zh": "橡皮树", "ja": "フィカス・エラスティカ", "en": "Rubber plant"},
          "category": "foliage", "markets": ["CN"],
          "light": {"tiers": ["sunny", "high", "medium"], "dli_min": 0.6, "dli_ideal_low": 4.3,
                    "dli_ideal_high": null, "direct_sun_ok": true},
          "care": null,
          "status": "partial"
        },
        {
          "id": "ficus-umbellata", "scientific_name": "Ficus umbellata", "rank": "species",
          "names": {"zh": "伞叶榕", "ja": "フィカス・ウンベラータ", "en": "Umbrella fig"},
          "category": "foliage", "markets": ["JP"], "light": null, "care": null,
          "status": "needs_source"
        }
      ]
    }
    """

    func testDecodesLibrary() throws {
        let file = try PlantSeedFile.decode(from: Data(sample.utf8))
        XCTAssertEqual(file.schemaVersion, "0.1")
        XCTAssertEqual(file.plants.count, 3)

        let monstera = file.plants[0]
        XCTAssertEqual(monstera.names.ja, "モンステラ")
        XCTAssertEqual(monstera.lightNeed, PlantLightNeed(minimum: 0.2, idealLow: 1.7, idealHigh: 8.6))
        XCTAssertEqual(monstera.care?.waterIntervalDaysBase, 7)
        XCTAssertEqual(monstera.care?.tempMinC, 18)

        XCTAssertNil(file.plants[1].lightNeed?.idealHigh)
        XCTAssertEqual(file.plants[1].status, .partial)

        XCTAssertEqual(file.plants[2].status, .needsSource)
        XCTAssertNil(file.plants[2].lightNeed)
    }

    func testSearchMatchesAllNames() throws {
        let monstera = try PlantSeedFile.decode(from: Data(sample.utf8)).plants[0]
        XCTAssertTrue(monstera.matches("龟背"))
        XCTAssertTrue(monstera.matches("モンス"))
        XCTAssertTrue(monstera.matches("monstera"))
        XCTAssertTrue(monstera.matches("DELICIOSA"))
        XCTAssertFalse(monstera.matches("橡皮"))
    }
}

import Foundation
import Observation
import LightKit

/// The bundled, read-only plant library. Species without a light source (`needs_source`) are hidden.
@Observable
final class PlantLibrary {
    static let shared = PlantLibrary()

    private(set) var plants: [PlantSeed] = []
    private(set) var loadError: String?

    init(bundle: Bundle = .main) {
        guard let url = bundle.url(forResource: "plants_seed_v0.1", withExtension: "json") else {
            loadError = "找不到植物库文件"
            return
        }
        do {
            let file = try PlantSeedFile.decode(from: Data(contentsOf: url))
            plants = file.plants
                .filter { $0.status != .needsSource }
                .sorted { $0.names.zh.localizedStandardCompare($1.names.zh) == .orderedAscending }
        } catch {
            loadError = "植物库读取失败：\(error.localizedDescription)"
        }
    }

    func plant(id: String) -> PlantSeed? {
        plants.first { $0.id == id }
    }
}

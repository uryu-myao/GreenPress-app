import SwiftUI
import SwiftData
import LightKit

/// Browse and search the bundled plant library.
struct PlantLibraryView: View {
    @State private var library = PlantLibrary.shared
    @State private var query = ""

    private var results: [PlantSeed] {
        library.plants.filter { $0.matches(query) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let error = library.loadError {
                    ContentUnavailableView("植物库没有加载", systemImage: "exclamationmark.triangle", description: Text(error))
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    List(results) { plant in
                        NavigationLink(value: plant.id) {
                            PlantRow(plant: plant)
                        }
                    }
                }
            }
            .navigationTitle("植物库")
            .searchable(text: $query, prompt: "中文、日文、英文或学名")
            .navigationDestination(for: String.self) { id in
                if let plant = library.plant(id: id) {
                    PlantSeedDetailView(plant: plant)
                }
            }
        }
    }
}

private struct PlantRow: View {
    let plant: PlantSeed

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(plant.names.zh).font(.body.weight(.medium))
            Text("\(plant.names.ja) · \(plant.scientificName)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if let tiers = plant.light?.tiers {
                HStack(spacing: 4) {
                    ForEach(tiers.compactMap(LightTier.init(libraryKey:)).sorted(), id: \.self) { tier in
                        TierBadge(tier: tier)
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct PlantSeedDetailView: View {
    let plant: PlantSeed
    @Query(sort: \Spot.createdAt, order: .reverse) private var spots: [Spot]

    var body: some View {
        List {
            Section {
                LabeledContent("中文", value: plant.names.zh)
                LabeledContent("日本語", value: plant.names.ja)
                LabeledContent("English", value: plant.names.en)
                LabeledContent("学名") { Text(plant.scientificName).italic() }
            }

            if let light = plant.light {
                Section("光照需求（DLI，mol/m²/天）") {
                    LabeledContent("最低", value: LightFormat.dli(light.dliMin))
                    LabeledContent("理想") {
                        if let high = light.dliIdealHigh {
                            Text("\(LightFormat.dli(light.dliIdealLow))–\(LightFormat.dli(high))")
                        } else {
                            Text("\(LightFormat.dli(light.dliIdealLow)) 以上")
                        }
                    }
                    LabeledContent("能晒直射光", value: light.directSunOk ? "可以" : "避免")
                }
            }

            if let need = plant.lightNeed, !measuredSpots.isEmpty {
                Section("放在我的光点") {
                    ForEach(measuredSpots) { item in
                        let fit = need.fit(dli: item.dli)
                        HStack {
                            Text(item.spot.name)
                            Spacer()
                            Text(fit.label)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(fit.color)
                        }
                    }
                }
            }

            if let care = plant.care {
                Section("养护") {
                    if let days = care.waterIntervalDaysBase {
                        LabeledContent("浇水间隔（参考）", value: "约 \(days) 天")
                    }
                    if let minimum = care.tempMinC {
                        LabeledContent("最低温度", value: String(format: "%.0f ℃", minimum))
                    }
                    if let days = care.fertilizeDays {
                        LabeledContent("生长期施肥", value: "约每 \(days) 天")
                    }
                }
            }

            if plant.status == .partial {
                Section {
                    Text("这种植物的部分养护数据还没有可靠来源，浇水提醒暂不可用。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(plant.names.zh)
        .navigationBarTitleDisplayMode(.inline)
    }

    private struct MeasuredSpot: Identifiable {
        let spot: Spot
        let dli: Double
        var id: UUID { spot.id }
    }

    private var measuredSpots: [MeasuredSpot] {
        spots.compactMap { spot in
            guard let dli = spot.latestMeasurement?.dliMid else { return nil }
            return MeasuredSpot(spot: spot, dli: dli)
        }
    }
}

import SwiftUI
import SwiftData
import LightKit

/// Home tab: the user's light spots, newest first.
struct SpotsHomeView: View {
    @Binding var selectedTab: AppTab
    @Environment(\.modelContext) private var context
    @Query(sort: \Spot.createdAt, order: .reverse) private var spots: [Spot]

    var body: some View {
        NavigationStack {
            Group {
                if spots.isEmpty {
                    ContentUnavailableView {
                        Label("还没有光点", systemImage: "sun.max")
                    } description: {
                        Text("把手机平放在植物的位置测一次光，这里就会出现第一个光点。")
                    } actions: {
                        Button("去测光") { selectedTab = .measure }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach(spots) { spot in
                            SpotRow(spot: spot)
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle("我的光点")
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            context.delete(spots[index])
        }
    }
}

private struct SpotRow: View {
    let spot: Spot

    var body: some View {
        let measurement = spot.latestMeasurement
        HStack(spacing: 14) {
            Circle()
                .fill((measurement?.tier ?? .veryDark).color.gradient)
                .frame(width: 40, height: 40)
                .overlay {
                    Image(systemName: "sun.max.fill")
                        .foregroundStyle(.white.opacity(0.9))
                        .font(.footnote)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(spot.name.isEmpty ? "未命名光点" : spot.name)
                    .font(.headline)
                if let measurement {
                    HStack(spacing: 6) {
                        Text(measurement.method.label)
                        Text("·")
                        Text(measurement.takenAt, format: .dateTime.month().day().hour().minute())
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                } else {
                    Text("还没有测量").font(.caption).foregroundStyle(.secondary)
                }
            }

            Spacer()

            if let measurement {
                VStack(alignment: .trailing, spacing: 4) {
                    if let tier = measurement.tier {
                        TierBadge(tier: tier)
                    }
                    if let range = measurement.dliRange {
                        Text("DLI \(LightFormat.range(range))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

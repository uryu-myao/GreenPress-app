import SwiftUI
import LightKit

extension LightTier {
    var label: String {
        switch self {
        case .veryDark: return "极暗"
        case .low: return "低光"
        case .medium: return "中光"
        case .brightIndirect: return "明亮散射"
        case .sunny: return "日照"
        }
    }

    var color: Color {
        switch self {
        case .veryDark: return Color(red: 0.36, green: 0.38, blue: 0.45)
        case .low: return Color(red: 0.42, green: 0.55, blue: 0.62)
        case .medium: return Color(red: 0.45, green: 0.66, blue: 0.45)
        case .brightIndirect: return Color(red: 0.93, green: 0.74, blue: 0.30)
        case .sunny: return Color(red: 0.95, green: 0.52, blue: 0.24)
        }
    }

    /// Library tier keys used in plants_seed (`light.tiers`).
    init?(libraryKey: String) {
        switch libraryKey {
        case "low": self = .low
        case "medium": self = .medium
        case "high": self = .brightIndirect
        case "sunny": self = .sunny
        default: return nil
        }
    }
}

extension PlantFit {
    var label: String {
        switch self {
        case .tooBright: return "偏亮"
        case .comfortable: return "舒适"
        case .dim: return "偏暗"
        case .veryDim: return "很暗"
        case .tooDark: return "太暗"
        }
    }

    var color: Color {
        switch self {
        case .tooBright: return .orange
        case .comfortable: return .green
        case .dim: return .yellow
        case .veryDim, .tooDark: return .gray
        }
    }
}

extension DiffuserKind {
    var label: String {
        switch self {
        case .copyPaper: return "复印纸（对折）"
        case .tissue: return "纸巾"
        case .stickyNote: return "便签纸"
        case .dedicated: return "专用漫射片"
        case .none: return "什么都没盖"
        }
    }
}

enum LightFormat {
    static func dli(_ value: Double) -> String {
        value < 10 ? String(format: "%.1f", value) : String(format: "%.0f", value)
    }

    static func range(_ range: DLIRange) -> String {
        "\(dli(range.low))–\(dli(range.high))"
    }
}

struct TierBadge: View {
    let tier: LightTier

    var body: some View {
        Text(tier.label)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tier.color.opacity(0.18), in: Capsule())
            .foregroundStyle(tier.color)
    }
}

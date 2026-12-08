import Foundation
import SwiftData

/// A plant the user owns. `seedID` points into the bundled plant library.
@Model
final class UserPlant {
    var id: UUID = UUID()
    var seedID: String = ""
    var nickname: String = ""
    var addedAt: Date = Date()
    /// Cut-out photo shown on the collection card.
    @Attribute(.externalStorage) var cutoutImage: Data?
    /// User override; nil means use the library's base interval.
    var waterIntervalDays: Int?
    var isArchived: Bool = false
    var spot: Spot?

    @Relationship(deleteRule: .cascade, inverse: \CareEvent.plant)
    var careEvents: [CareEvent]? = []

    @Relationship(deleteRule: .cascade, inverse: \MoveRecord.plant)
    var moves: [MoveRecord]? = []

    @Relationship(deleteRule: .cascade, inverse: \GrowthPhoto.plant)
    var photos: [GrowthPhoto]? = []

    init(seedID: String, nickname: String = "", spot: Spot? = nil) {
        self.seedID = seedID
        self.nickname = nickname
        self.spot = spot
    }
}

enum CareKind: String, CaseIterable, Codable {
    case water
    case fertilize
    case turnPot
    case repot
    case prune

    var label: String {
        switch self {
        case .water: return "浇水"
        case .fertilize: return "施肥"
        case .turnPot: return "转盆"
        case .repot: return "换盆"
        case .prune: return "修剪"
        }
    }
}

@Model
final class CareEvent {
    var id: UUID = UUID()
    var kindRaw: String = CareKind.water.rawValue
    var date: Date = Date()
    var note: String = ""
    var plant: UserPlant?

    init(kind: CareKind, date: Date = Date(), note: String = "") {
        self.kindRaw = kind.rawValue
        self.date = date
        self.note = note
    }

    var kind: CareKind {
        get { CareKind(rawValue: kindRaw) ?? .water }
        set { kindRaw = newValue.rawValue }
    }
}

/// Moving history. Spot names are copied so the record survives the spot being deleted.
@Model
final class MoveRecord {
    var id: UUID = UUID()
    var date: Date = Date()
    var fromSpotID: UUID?
    var fromSpotName: String = ""
    var toSpotID: UUID?
    var toSpotName: String = ""
    var reason: String = ""
    var plant: UserPlant?

    init(from: Spot?, to: Spot?, reason: String = "", date: Date = Date()) {
        self.fromSpotID = from?.id
        self.fromSpotName = from?.name ?? ""
        self.toSpotID = to?.id
        self.toSpotName = to?.name ?? ""
        self.reason = reason
        self.date = date
    }
}

@Model
final class GrowthPhoto {
    var id: UUID = UUID()
    var takenAt: Date = Date()
    @Attribute(.externalStorage) var imageData: Data?
    var note: String = ""
    var plant: UserPlant?

    init(imageData: Data?, takenAt: Date = Date(), note: String = "") {
        self.imageData = imageData
        self.takenAt = takenAt
        self.note = note
    }
}

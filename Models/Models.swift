import Foundation
import SwiftData

@Model
final class Trip {
    @Attribute(.unique) var id: UUID
    /// User-written title, e.g. "Tokyo Trip".
    var title: String
    /// User-written place line, e.g. "Tokyo, Japan".
    var destinationName: String
    /// ISO 3166-1 alpha-2, optional. Drives globe grouping and country counts.
    var countryCode: String?
    var countryOrRegion: String? = nil
    var locationID: String? = nil
    var regionRaw: String
    /// Optional curated artwork id, e.g. "lugglyph_card_tyo". Nil falls back to the region artwork.
    var artworkID: String?
    var themeRaw: String
    var startDate: Date
    var endDate: Date
    var latitude: Double?
    var longitude: Double?
    var isCompleted: Bool
    var createdAt: Date
    var checkInCityCode: String? = nil
    var checkedInAt: Date? = nil

    @Relationship(deleteRule: .cascade, inverse: \TripDay.trip) var days: [TripDay] = []
    @Relationship(deleteRule: .cascade, inverse: \TripNote.trip) var notes: [TripNote] = []
    @Relationship(deleteRule: .cascade, inverse: \TripPhoto.trip) var photos: [TripPhoto] = []
    @Relationship(deleteRule: .cascade, inverse: \TravelTag.trip) var tag: TravelTag?

    init(title: String, destinationName: String, countryCode: String? = nil,
         region: TripRegion, artworkID: String? = nil, theme: CardTheme,
         startDate: Date, endDate: Date, countryOrRegion: String? = nil,
         locationID: String? = nil, latitude: Double? = nil, longitude: Double? = nil) {
        self.id = UUID()
        self.title = title
        self.destinationName = destinationName
        self.countryCode = countryCode
        self.countryOrRegion = countryOrRegion
        self.locationID = locationID
        self.regionRaw = region.rawValue
        self.artworkID = artworkID
        self.themeRaw = theme.rawValue
        self.startDate = startDate
        self.endDate = endDate
        self.latitude = latitude
        self.longitude = longitude
        self.isCompleted = false
        self.createdAt = .now
    }

    var region: TripRegion {
        get { TripRegion.resolve(regionRaw) }
        set { regionRaw = newValue.rawValue }
    }

    var albumBaseAssetName: String? {
        TripRegion.recognized(regionRaw)?.albumBaseAssetName
    }

    var theme: CardTheme {
        get { CardTheme(rawValue: themeRaw) ?? .skyBlue }
        set { themeRaw = newValue.rawValue }
    }

    /// Status is derived, so a card can never disagree with its dates.
    /// A trip past its end date stays "ongoing" until the user confirms completion,
    /// whether or not an official travel tag is available.
    func status(on date: Date = .now, calendar: Calendar = .current) -> TripStatus {
        TripRules.status(startDate: startDate, isCompleted: isCompleted, on: date, calendar: calendar)
    }

    var officialArtworkOptions: [TagArtwork] {
        TagArtwork.options(forDestination: destinationName, countryCode: countryCode)
    }

    var availableTag: TravelTag? {
        guard let tag, tag.availableArtwork != nil else { return nil }
        return tag
    }

    var visitedTagCity: TagCity? {
        if let city = TagCity.all.first(where: { $0.code == checkInCityCode }) { return city }
        return availableTag?.availableArtwork?.city
    }

    var visitDate: Date? {
        guard visitedTagCity != nil else { return nil }
        return checkedInAt ?? availableTag?.earnedAt
    }

    static func visits(to city: TagCity, in trips: [Trip]) -> [Trip] {
        trips.filter { $0.visitedTagCity?.code == city.code }.sorted {
            let lhs = $0.visitDate ?? $0.startDate
            let rhs = $1.visitDate ?? $1.startDate
            return lhs == rhs ? $0.id.uuidString < $1.id.uuidString : lhs < rhs
        }
    }

    func dayCount(calendar: Calendar = .current) -> Int {
        TripRules.dayCount(from: startDate, to: endDate, calendar: calendar)
    }
}

@Model
final class TripDay {
    @Attribute(.unique) var id: UUID
    var index: Int
    var date: Date
    var title: String
    var paperColorRaw: String? = nil
    var trip: Trip?
    @Relationship(deleteRule: .cascade, inverse: \TripActivity.day) var activities: [TripActivity] = []

    init(index: Int, date: Date, title: String = "") {
        self.id = UUID()
        self.index = index
        self.date = date
        self.title = title
    }

    var paperColor: DayPaperColor {
        DayPaperColor.resolve(paperColorRaw, dayIndex: index)
    }
}

@Model
final class TripActivity {
    @Attribute(.unique) var id: UUID
    var title: String
    var placeName: String
    var kindRaw: String
    var iconRaw: String? = nil
    var iconColorRaw: String? = nil
    var startTime: Date?
    var sortIndex: Int
    var note: String
    var isDone: Bool
    var day: TripDay?

    init(title: String, placeName: String = "", kind: ActivityKind = .sightseeing,
         startTime: Date? = nil, sortIndex: Int = 0, note: String = "") {
        self.id = UUID()
        self.title = title
        self.placeName = placeName
        self.kindRaw = kind.rawValue
        self.startTime = startTime
        self.sortIndex = sortIndex
        self.note = note
        self.isDone = false
    }

    var kind: ActivityKind {
        get { ActivityKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var appearance: ActivityAppearance {
        get {
            ActivityAppearance(icon: iconRaw.flatMap(ActivityIcon.init(rawValue:)),
                               color: iconColorRaw.flatMap(ActivityIconColor.init(rawValue:)))
        }
        set {
            iconRaw = newValue.icon?.rawValue
            iconColorRaw = newValue.color?.rawValue
        }
    }

    var displayIcon: ActivityIcon {
        appearance.resolvedIcon(title: title, location: placeName, kind: kind)
    }
}

@Model
final class TripNote {
    @Attribute(.unique) var id: UUID
    var title: String? = nil
    var text: String
    var createdAt: Date
    var trip: Trip?

    init(text: String) {
        self.id = UUID()
        self.title = nil
        self.text = text
        self.createdAt = .now
    }

    init(title: String, text: String) {
        self.id = UUID()
        self.title = title
        self.text = text
        self.createdAt = .now
    }
}

@Model
final class TripPhoto {
    @Attribute(.unique) var id: UUID
    /// File name inside Application Support/Photos. Image bytes never go into the store.
    var fileName: String
    var caption: String
    var createdAt: Date
    var trip: Trip?

    init(fileName: String, caption: String = "") {
        self.id = UUID()
        self.fileName = fileName
        self.caption = caption
        self.createdAt = .now
    }
}

/// Official luggage tag earned on a trip.
@Model
final class TravelTag {
    @Attribute(.unique) var id: UUID
    /// Three-letter code printed on the tag, e.g. "TYO".
    var code: String
    var themeRaw: String
    var artworkRaw: String? = nil
    var earnedAt: Date
    var trip: Trip?

    init(code: String, theme: CardTheme, artwork: TagArtwork? = nil) {
        self.id = UUID()
        self.code = code
        self.themeRaw = theme.rawValue
        self.artworkRaw = artwork?.rawValue
        self.earnedAt = .now
    }

    var artwork: TagArtwork? {
        get { artworkRaw.flatMap(TagArtwork.init(rawValue:)) }
        set { artworkRaw = newValue?.rawValue }
    }

    var availableArtwork: TagArtwork? {
        if let artwork, TagArtwork.checkInCity(code: code, artwork: artworkRaw) != nil, trip != nil {
            return artwork
        }
        guard let trip, trip.isCompleted else { return nil }
        return TagArtwork.availableArtwork(stored: artworkRaw, options: trip.officialArtworkOptions)
    }

    var officialArtworkOptions: [TagArtwork] {
        availableArtwork?.city.artworkOptions ?? []
    }

    static func collected(in tags: [TravelTag]) -> [TravelTag] {
        var seen = Set<String>()
        return tags.sorted {
            if $0.earnedAt != $1.earnedAt { return $0.earnedAt < $1.earnedAt }
            return $0.id.uuidString < $1.id.uuidString
        }.filter { tag in
            guard let city = tag.availableArtwork?.city else { return false }
            return seen.insert(city.code).inserted
        }.reversed()
    }
}

enum LugglyphSchema {
    static let models: [any PersistentModel.Type] = [
        Trip.self, TripDay.self, TripActivity.self, TripNote.self, TripPhoto.self, TravelTag.self,
    ]
}

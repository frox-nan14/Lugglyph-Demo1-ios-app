import Foundation

enum TripStatus: String, Codable, CaseIterable, Identifiable {
    case planned, ongoing, completed
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// Card colour themes. Raw values are stored, so never rename a case.
enum CardTheme: String, Codable, CaseIterable, Identifiable {
    case skyBlue, softPink, travelGreen, warmCoffee, butterYellow
    var id: String { rawValue }
    var isPro: Bool {
        switch self {
        case .skyBlue: false
        case .softPink, .travelGreen, .warmCoffee, .butterYellow: true
        }
    }
}

enum DayPaperColor: String, CaseIterable, Identifiable {
    case softPink, skyBlue, travelGreen, butterYellow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .softPink: "Soft Pink"
        case .skyBlue: "Sky Blue"
        case .travelGreen: "Travel Green"
        case .butterYellow: "Butter Yellow"
        }
    }

    static func resolve(_ raw: String?, dayIndex: Int) -> Self {
        raw.flatMap(Self.init(rawValue:)) ?? allCases[max(0, dayIndex) % allCases.count]
    }
}

/// Album bases: seven continents and five oceans. The region decides the card's
/// painted base plate; the destination name is always written by the user.
enum TripRegion: String, Codable, CaseIterable, Identifiable {
    case asia, europe, africa, northAmerica, southAmerica, oceania, antarctica
    case pacificOcean, atlanticOcean, indianOcean, arcticOcean, southernOcean

    var id: String { rawValue }

    var title: String {
        switch self {
        case .asia: "Asia"
        case .europe: "Europe"
        case .africa: "Africa"
        case .northAmerica: "North America"
        case .southAmerica: "South America"
        case .oceania: "Oceania"
        case .antarctica: "Antarctica"
        case .pacificOcean: "Pacific Ocean"
        case .atlanticOcean: "Atlantic Ocean"
        case .indianOcean: "Indian Ocean"
        case .arcticOcean: "Arctic Ocean"
        case .southernOcean: "Southern Ocean"
        }
    }

    var isOcean: Bool {
        switch self {
        case .pacificOcean, .atlanticOcean, .indianOcean, .arcticOcean, .southernOcean: true
        default: false
        }
    }

    /// Asset catalog name of the painted base plate (1200 x 1360, transparent corners).
    var albumBaseAssetName: String { "AlbumBase/\(rawValue)" }

    /// Reads stored values, including the two names used before the ocean set existed.
    static func resolve(_ raw: String) -> TripRegion {
        recognized(raw) ?? .asia
    }

    static func recognized(_ raw: String) -> TripRegion? {
        switch raw {
        case "polar": .antarctica
        case "islandsAndOceans": .pacificOcean
        default: TripRegion(rawValue: raw)
        }
    }
}

enum ActivityKind: String, Codable, CaseIterable, Identifiable {
    case sightseeing, food, transport, stay, shopping, other
    case flight, nature, culture, view, transit, walk, general
    var id: String { rawValue }
}

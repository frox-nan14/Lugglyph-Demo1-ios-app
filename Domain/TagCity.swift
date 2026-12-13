import Foundation

struct TagCity {
    let code: String
    let name: String
    let country: String
    let zone: String
    let latitude: Double
    let longitude: Double
    let artwork: TagArtwork
    let introduction: String
    let landmarks: String
    let food: String
    let season: String

    static let all: [Self] = [
        .init(code: "TYO", name: "Tokyo", country: "Japan", zone: "Asia/Tokyo", latitude: 35.6762, longitude: 139.6503, artwork: .tokyo,
              introduction: "Japan’s capital pairs Edo-era temples with lively modern neighborhoods.",
              landmarks: "Sensō-ji, Tokyo Tower, Meiji Jingū", food: "Edomae sushi", season: "Spring for cherry blossoms; autumn for mild walks."),
        .init(code: "PAR", name: "Paris", country: "France", zone: "Europe/Paris", latitude: 48.8566, longitude: 2.3522, artwork: .paris,
              introduction: "The Seine connects Paris’s museums, landmarks and café-lined streets.",
              landmarks: "Eiffel Tower, Louvre, Notre-Dame", food: "Butter croissants", season: "Spring or early autumn for mild weather."),
        .init(code: "NYC", name: "New York", country: "United States", zone: "America/New_York", latitude: 40.7128, longitude: -74.0060, artwork: .newYork,
              introduction: "Five boroughs meet at a harbor known for its skyline and cultural mix.",
              landmarks: "Statue of Liberty, Central Park, Brooklyn Bridge", food: "New York–style pizza", season: "Spring or autumn for comfortable walking weather."),
        .init(code: "ROM", name: "Rome", country: "Italy", zone: "Europe/Rome", latitude: 41.9028, longitude: 12.4964, artwork: .rome,
              introduction: "Ancient ruins and Renaissance piazzas sit side by side in Italy’s capital.",
              landmarks: "Colosseum, Pantheon, Roman Forum", food: "Pasta alla carbonara", season: "Spring or early autumn to avoid peak summer heat."),
        .init(code: "DPS", name: "Bali", country: "Indonesia", zone: "Asia/Makassar", latitude: -8.6500, longitude: 115.2167, artwork: .bali,
              introduction: "Bali is an Indonesian island of Hindu temples, rice terraces and volcanic landscapes.",
              landmarks: "Tanah Lot, Uluwatu Temple, Ubud", food: "Babi guling (Balinese roast pork)", season: "May to October for the dry season."),
        .init(code: "LON", name: "London", country: "United Kingdom", zone: "Europe/London", latitude: 51.5074, longitude: -0.1278, artwork: .london,
              introduction: "Historic landmarks, markets and museums line both sides of the Thames.",
              landmarks: "Tower of London, British Museum, Palace of Westminster", food: "Fish and chips", season: "Spring for flowering parks and longer days."),
        .init(code: "BKK", name: "Bangkok", country: "Thailand", zone: "Asia/Bangkok", latitude: 13.7563, longitude: 100.5018, artwork: .bangkok,
              introduction: "Thailand’s capital blends ornate temples, river life and street food.",
              landmarks: "Grand Palace, Wat Arun, Wat Pho", food: "Pad Thai", season: "November to February for cooler, drier weather."),
        .init(code: "HKG", name: "Hong Kong", country: "China", zone: "Asia/Hong_Kong", latitude: 22.3193, longitude: 114.1694, artwork: .hongKong,
              introduction: "A dense harbor skyline gives way to steep hills, hiking trails and outlying islands.",
              landmarks: "Victoria Peak, Star Ferry, Tian Tan Buddha", food: "Cantonese dim sum", season: "Autumn for milder weather and clearer harbor views."),
        .init(code: "PEK", name: "Beijing", country: "China", zone: "Asia/Shanghai", latitude: 39.9042, longitude: 116.4074, artwork: .beijing,
              introduction: "China’s capital preserves imperial palaces, temple grounds and historic hutong lanes.",
              landmarks: "Forbidden City, Temple of Heaven, Summer Palace", food: "Peking duck", season: "Autumn for cooler days and fall color.")
    ]

    static let checkInRadiusKM = 50.0
    static let earthRadiusKM = 6371.0088

    var artworkOptions: [TagArtwork] {
        artwork == .tokyo ? [.tokyo, .tokyoBlue, .tokyoCream, .tokyoGold] : [artwork]
    }

    func awardedArtwork(preferred: TagArtwork?, isProMember: Bool) -> TagArtwork {
        guard let preferred, artworkOptions.contains(preferred),
              !preferred.isLocked(isProMember: isProMember) else { return artwork }
        return preferred
    }

    var continent: TripRegion {
        switch artwork {
        case .paris, .rome, .london: .europe
        case .newYork: .northAmerica
        default: .asia
        }
    }

    static func nearest(latitude: Double, longitude: Double) -> Self? {
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        return all.map { ($0, $0.distance(toLatitude: latitude, longitude: longitude)) }
            .filter { $0.1 <= checkInRadiusKM + 1e-9 }
            .min { $0.1 < $1.1 }?.0
    }

    func distance(toLatitude otherLatitude: Double, longitude otherLongitude: Double) -> Double {
        let radians = Double.pi / 180
        let a = sin((otherLatitude - latitude) * radians / 2)
        let b = sin((otherLongitude - longitude) * radians / 2)
        let h = a * a + cos(latitude * radians) * cos(otherLatitude * radians) * b * b
        return 2 * Self.earthRadiusKM * asin(sqrt(min(1, max(0, h))))
    }
}

extension TagArtwork {
    var city: TagCity {
        TagCity.all.first { $0.artworkOptions.contains(self) }!
    }

    static func checkInCity(code: String?, artwork: String?) -> TagCity? {
        guard let artwork, let official = Self(rawValue: artwork), code == official.city.code else { return nil }
        return official.city
    }
}

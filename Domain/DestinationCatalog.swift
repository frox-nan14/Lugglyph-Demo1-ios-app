import Foundation

struct DestinationLocation: Decodable, Identifiable, Equatable {
    let id: String
    let name: String
    let region: String
    let country: String
    let countryCode: String
    let latitude: Double
    let longitude: Double
    let iataCode: String?
    let aliases: [String]?
}

struct DestinationCatalog {
    static let shared = DestinationCatalog()

    private let locations: [DestinationLocation]

    init(locations: [DestinationLocation]? = nil) {
        self.locations = locations ?? Self.loadBundled()
    }

    func location(forID id: String?) -> DestinationLocation? {
        guard let id else { return nil }
        return locations.first { $0.id == id }
    }

    func search(_ query: String, limit: Int = 5) -> [DestinationLocation] {
        let normalizedQuery = Self.normalize(query)
        guard !normalizedQuery.isEmpty else { return [] }

        return locations.compactMap { location -> (DestinationLocation, Int)? in
            let names = [location.name] + (location.aliases ?? []) + [location.iataCode ?? ""]
            let score = names.map(Self.normalize).reduce(0) { current, name in
                guard !name.isEmpty else { return current }
                if name == normalizedQuery { return max(current, 3) }
                if name.hasPrefix(normalizedQuery) { return max(current, 2) }
                if name.contains(normalizedQuery) { return max(current, 1) }
                return current
            }
            return score > 0 ? (location, score) : nil
        }
        .sorted {
            if $0.1 != $1.1 { return $0.1 > $1.1 }
            return $0.0.name.localizedCaseInsensitiveCompare($1.0.name) == .orderedAscending
        }
        .prefix(max(0, limit))
        .map { $0.0 }
    }

    func exactDestination(_ name: String) -> DestinationLocation? {
        let query = Self.normalize(name)
        return locations.first { location in
            Self.normalize(location.name) == query
                || (location.aliases ?? []).contains { Self.normalize($0) == query }
        }
    }

    private static func normalize(_ value: String) -> String {
        value.lowercased()
            .replacingOccurrences(of: #"[.,]"#, with: "", options: .regularExpression)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func loadBundled() -> [DestinationLocation] {
        guard let url = Bundle.main.url(forResource: "destinations", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let locations = try? JSONDecoder().decode([DestinationLocation].self, from: data) else {
            return []
        }
        return locations
    }
}

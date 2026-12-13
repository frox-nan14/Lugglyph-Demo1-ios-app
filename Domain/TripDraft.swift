import Foundation

/// Values collected by the Create Trip and Edit Trip sheets.
struct TripDraft: Equatable {
    var title = ""
    var destinationName = ""
    var countryOrRegion = ""
    var countryCode: String?
    var locationID: String?
    var latitude: Double?
    var longitude: Double?
    var region: TripRegion = .northAmerica
    var artworkID: String?
    var theme: CardTheme = .skyBlue
    var startDate = Date.now
    var endDate = Date.now

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedDestination: String { destinationName.trimmingCharacters(in: .whitespacesAndNewlines) }
    var destinationTitle: String {
        trimmedDestination.components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces) ?? ""
    }
    var displayTitle: String { trimmedTitle.isEmpty ? destinationTitle : trimmedTitle }

    func validate(calendar: Calendar = .current, preservingTitle: String? = nil) -> [TripRules.ValidationError] {
        TripRules.validate(title: trimmedTitle == preservingTitle ? "" : title, destinationName: destinationName, countryOrRegion: countryOrRegion,
                           startDate: startDate, endDate: endDate, calendar: calendar)
    }
}

enum TripError: Error, Equatable {
    case invalid([TripRules.ValidationError])
    /// The free plan allows `TripRules.freeTripLimit` trips. Show the Lugglyph Pro paywall.
    case freeLimitReached
    /// Completion is offered from the last day of the trip onwards.
    case cannotCompleteYet
}

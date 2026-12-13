import Foundation

/// Pure product rules. Foundation only: no SwiftUI, SwiftData or StoreKit,
/// so this file compiles and is tested on any platform.
enum TripRules {

    static let freeTripLimit = 3   // master spec, Part 13
    static let maxTitleLength = 24
    static let maxTripDays = 60
    static let maxActivityTitleLength = 60

    enum ValidationError: Error, Equatable {
        case titleTooLong
        case emptyDestination
        case emptyRegion
        case endBeforeStart
        case tripTooLong
    }

    enum ActivityValidationError: Error, Equatable {
        case emptyTitle
        case titleTooLong
        case missingTime
        case missingDay
    }

    static func validate(title: String, destinationName: String, countryOrRegion: String = "",
                         startDate: Date, endDate: Date,
                         calendar: Calendar = .current) -> [ValidationError] {
        var errors: [ValidationError] = []
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedTitle.count > maxTitleLength { errors.append(.titleTooLong) }
        if destinationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errors.append(.emptyDestination)
        }
        if countryOrRegion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errors.append(.emptyRegion)
        }
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)
        if end < start {
            errors.append(.endBeforeStart)
        } else if dayCount(from: startDate, to: endDate, calendar: calendar) > maxTripDays {
            errors.append(.tripTooLong)
        }
        return errors
    }

    /// Inclusive day count: Dec 3 to Dec 8 is 6 days.
    static func dayCount(from startDate: Date, to endDate: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)
        return max((calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1, 1)
    }

    static func dayCountLabel(_ n: Int, titleCase: Bool = false) -> String {
        let unit = n == 1 ? "day" : "days"
        return "\(n) \(titleCase ? unit.capitalized : unit)"
    }

    static func cardDateRange(from startDate: Date, to endDate: Date,
                              calendar: Calendar = .current, locale: Locale = .current) -> String {
        let monthDay = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day()
        let fullDate = monthDay.year()
        if calendar.isDate(startDate, inSameDayAs: endDate) {
            return endDate.formatted(fullDate)
        }
        let startStyle = calendar.isDate(startDate, equalTo: endDate, toGranularity: .year) ? monthDay : fullDate
        return "\(startDate.formatted(startStyle)) – \(endDate.formatted(fullDate))"
    }

    static func cardPlace(destination: String, countryOrRegion: String?) -> String {
        guard let region = countryOrRegion?.trimmingCharacters(in: .whitespacesAndNewlines), !region.isEmpty,
              !destination.split(separator: ",").contains(where: {
                  $0.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(region) == .orderedSame
              }) else { return destination }
        return "\(destination), \(region)"
    }

    /// One date per trip day, at start of day.
    static func dayDates(from startDate: Date, to endDate: Date, calendar: Calendar = .current) -> [Date] {
        let start = calendar.startOfDay(for: startDate)
        return (0..<dayCount(from: startDate, to: endDate, calendar: calendar)).compactMap {
            calendar.date(byAdding: .day, value: $0, to: start)
        }
    }

    /// A trip past its end date stays "ongoing" until the user confirms completion.
    static func status(startDate: Date, isCompleted: Bool, on date: Date = .now,
                       calendar: Calendar = .current) -> TripStatus {
        if isCompleted { return .completed }
        return calendar.startOfDay(for: date) < calendar.startOfDay(for: startDate) ? .planned : .ongoing
    }

    /// Completion is offered from the last day of the trip onwards.
    static func canComplete(endDate: Date, isCompleted: Bool, on date: Date = .now,
                            calendar: Calendar = .current) -> Bool {
        !isCompleted
    }

    /// Free users may create up to three trips. Existing trips above the limit
    /// (after a subscription expires) stay readable and editable.
    static func canCreateTrip(existingCount: Int, isPro: Bool) -> Bool {
        isPro || existingCount < freeTripLimit
    }

    static func validateActivity(title: String, time: Date?, dayID: UUID?) -> [ActivityValidationError] {
        var errors: [ActivityValidationError] = []
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedTitle.isEmpty { errors.append(.emptyTitle) }
        if trimmedTitle.count > maxActivityTitleLength { errors.append(.titleTooLong) }
        if time == nil { errors.append(.missingTime) }
        if dayID == nil { errors.append(.missingDay) }
        return errors
    }

    static func activityKind(title: String, location: String = "") -> ActivityKind {
        let value = "\(title) \(location)"
        if matches(#"airport|flight|fly|depart|land at|arrive at [a-z]{3}\b|\bjfk\b|\blax\b|\bsfo\b|o'hare"#, in: value) {
            return .flight
        }
        if matches(#"hotel|check[- ]?in|check in|lodge|stay"#, in: value) { return .stay }
        if matches(#"dinner|lunch|breakfast|brunch|pizza|tacos|burrito|food|café|cafe|coffee|market"#, in: value) {
            return .food
        }
        if matches(#"hike|trail|park|beach|woods|canyon|zoo|garden|lake|sunrise|sunset"#, in: value) {
            return .nature
        }
        if matches(#"museum|met\b|art|gallery|show|broadway|theater|theatre|observatory|getty"#, in: value) {
            return .culture
        }
        if matches(#"view|skydeck|top of|tower|bridge"#, in: value) { return .view }
        if matches(#"ferry|cruise|cable car|train|drive|car|bus|boat"#, in: value) { return .transit }
        if matches(#"walk|stroll|run|tour"#, in: value) { return .walk }
        return .general
    }

    private static func matches(_ pattern: String, in value: String) -> Bool {
        value.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Text printed large on the luggage tag. A three-letter code is used only when
    /// the user supplies one; codes are never invented for places without one.
    static func tagCode(userCode: String?, destinationName: String) -> String {
        if let code = userCode?.trimmingCharacters(in: .whitespaces).uppercased(),
           code.count == 3, code.allSatisfy({ $0.isLetter && $0.isASCII }) {
            return code
        }
        let city = destinationName.split(separator: ",").first.map(String.init) ?? destinationName
        return city.trimmingCharacters(in: .whitespaces)
    }

    /// "New York, USA" and " new york " count as the same city.
    static func cityKey(_ destinationName: String) -> String {
        let city = destinationName.split(separator: ",").first.map(String.init) ?? destinationName
        return city.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// How existing days map onto a new date range when a trip is edited.
    /// Days keep their index, so activities stay on "Day 2" when dates shift.
    /// `removed` lists indices that fall outside the new range.
    static func reconcileDays(existingIndices: [Int], newDayCount: Int) -> (kept: [Int], added: [Int], removed: [Int]) {
        let existing = Set(existingIndices)
        let wanted = Set(0..<newDayCount)
        return (existing.intersection(wanted).sorted(),
                wanted.subtracting(existing).sorted(),
                existing.subtracting(wanted).sorted())
    }
}

/// Collection and globe figures, computed from trips so they can never disagree with them.
struct TravelStats: Equatable {
    var tripCount = 0
    var completedCount = 0
    var plannedCount = 0
    var countriesVisited = 0
    var citiesVisited = 0
    var daysTravelled = 0

    struct Entry {
        var countryCode: String?
        var destinationName = ""
        var isCompleted: Bool
        var startDate: Date
        var endDate: Date
    }

    init(_ entries: [Entry], on date: Date = .now, calendar: Calendar = .current) {
        tripCount = entries.count
        let completed = entries.filter(\.isCompleted)
        completedCount = completed.count
        plannedCount = entries.filter {
            TripRules.status(startDate: $0.startDate, isCompleted: $0.isCompleted, on: date, calendar: calendar) == .planned
        }.count
        countriesVisited = Set(completed.compactMap { $0.countryCode?.uppercased() }).count
        citiesVisited = Set(completed.map { TripRules.cityKey($0.destinationName) }.filter { !$0.isEmpty }).count
        daysTravelled = completed.reduce(0) {
            $0 + TripRules.dayCount(from: $1.startDate, to: $1.endDate, calendar: calendar)
        }
    }
}

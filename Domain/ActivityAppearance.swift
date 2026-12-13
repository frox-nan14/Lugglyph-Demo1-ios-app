import Foundation

enum ActivityIcon: String, CaseIterable, Identifiable {
    case dining, airplane, train, car, bus, ship, bike, walk
    case lodging, sightseeing, landmark, nature, shopping, nightlife, museum, photo, pin

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dining: "Dining"
        case .airplane: "Flight"
        case .ship: "Boat"
        case .bike: "Bicycle"
        case .walk: "Walking"
        case .pin: "Place"
        default: rawValue.capitalized
        }
    }

    var systemImage: String {
        switch self {
        case .dining: "fork.knife"
        case .airplane: "airplane"
        case .train: "tram"
        case .car: "car"
        case .bus: "bus"
        case .ship: "ferry"
        case .bike: "bicycle"
        case .walk: "figure.walk"
        case .lodging: "bed.double"
        case .sightseeing: "binoculars"
        case .landmark: "building.2"
        case .nature: "tree"
        case .shopping: "bag"
        case .nightlife: "moon.stars"
        case .museum: "building.columns"
        case .photo: "camera"
        case .pin: "mappin"
        }
    }

    static func suggested(title: String, location: String = "", kind: ActivityKind) -> Self {
        if let icon = match(title) ?? match(location) { return icon }
        return switch kind {
        case .food: .dining
        case .flight: .airplane
        case .transport, .transit: .train
        case .walk: .walk
        case .stay: .lodging
        case .sightseeing: .sightseeing
        case .view: .landmark
        case .nature: .nature
        case .shopping: .shopping
        case .culture: .museum
        case .general, .other: .pin
        }
    }

    private static let keywords: [(ActivityIcon, String)] = [
        (.dining, #"\b(restaurant|dinner|lunch|breakfast|brunch|eat|dining|pizza|café|cafe|coffee|tacos)\b|餐|吃饭|吃飯|咖啡"#),
        (.airplane, #"\b(flight|flights|fly|flying|airport|airplane)\b|航班|飞机|飛機|机场|機場"#),
        (.train, #"\b(train|trains|railway|rail|tram|subway|metro|shinkansen)\b|高[铁鐵]|火[车車]|地[铁鐵]"#),
        (.car, #"\b(car|drive|driving|taxi|uber|road trip)\b|自[驾駕]|[开開][车車]|打[车車]"#),
        (.bus, #"\b(bus|coach|shuttle)\b|公交|巴士|公[车車]"#),
        (.ship, #"\b(ferry|ship|boat|cruise|sail)\b|[轮輪]渡|游[轮輪]|郵輪|坐船"#),
        (.bike, #"\b(bike|biking|bicycle|cycling)\b|[骑騎]行|自行[车車]"#),
        (.lodging, #"\b(hotel|hostel|lodging|check[- ]?in)\b|酒店|旅馆|旅館|住宿|入住"#),
        (.museum, #"\b(museum|gallery|exhibition)\b|博物[馆館]|美[术術][馆館]"#),
        (.shopping, #"\b(shopping|shop|mall|souvenirs?)\b|[购購]物|商[场場]"#),
        (.nightlife, #"\b(nightlife|nightclub|cocktails?|bar|pub)\b|夜店|酒吧"#),
        (.photo, #"\b(photo|photos|photography|photo shoot)\b|拍照|[摄攝]影"#),
        (.nature, #"\b(hike|hiking|trail|park|beach|woods|canyon|zoo|garden|lake)\b|公[园園]|自然|徒步"#),
        (.landmark, #"\b(landmark|tower|bridge|monument|cathedral|temple)\b|地[标標]|[桥橋]|寺庙|寺廟"#),
        (.walk, #"\b(walk|walking|stroll)\b|散步|步行"#),
        (.sightseeing, #"\b(sightseeing|tour)\b|[观觀]光"#),
    ]

    private static func match(_ value: String) -> Self? {
        keywords.compactMap { icon, pattern in
            value.range(of: pattern, options: [.regularExpression, .caseInsensitive])
                .map { (icon, $0.lowerBound) }
        }
        .min { $0.1 < $1.1 }?.0
    }
}

enum ActivityIconColor: String, CaseIterable, Identifiable {
    case skyBlue, softPink, travelGreen, butterYellow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .skyBlue: "Sky Blue"
        case .softPink: "Soft Pink"
        case .travelGreen: "Travel Green"
        case .butterYellow: "Butter Yellow"
        }
    }
}

struct ActivityAppearance: Equatable {
    var icon: ActivityIcon?
    var color: ActivityIconColor?

    func resolvedIcon(title: String, location: String, kind: ActivityKind) -> ActivityIcon {
        icon ?? .suggested(title: title, location: location, kind: kind)
    }
}

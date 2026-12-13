import Foundation

enum DestinationRegion {
    private static let countries: [String: TripRegion] = {
        let groups: [(TripRegion, String)] = [
            (.africa, "DZ AO BJ BW BF BI CM CV CF TD KM CG CD DJ EG GQ ER SZ ET GA GM GH GN GW CI KE LS LR LY MG MW ML MR MU YT MA MZ NA NE NG RE RW SH ST SN SC SL SO ZA SS SD TZ TG TN UG EH ZM ZW"),
            (.asia, "AF AM AZ BH BD BT BN KH CN CY GE HK IN ID IR IQ IL JP JO KZ KW KG LA LB MO MY MV MN MM NP KP OM PK PS PH QA SA SG KR LK SY TW TJ TH TL TR TM AE UZ VN YE"),
            (.europe, "AL AD AT BY BE BA BG HR CZ DK EE FO FI FR DE GI GR GG HU IS IE IM IT JE XK LV LI LT LU MT MD MC ME NL MK NO PL PT RO RU SM RS SK SI ES SJ SE CH UA GB VA AX"),
            (.northAmerica, "AI AG AW BS BB BZ BM BQ CA KY CR CU CW DM DO SV GL GD GP GT HT HN JM MQ MX MS NI PA PR BL KN LC MF PM VC SX TT TC US VG VI"),
            (.southAmerica, "AR BO BR CL CO EC FK GF GY PY PE SR UY VE"),
            (.oceania, "AS AU CX CC CK FJ PF GU HM KI MH FM NR NC NZ NU NF MP PW PG PN WS SB TK TO TV UM VU WF"),
            (.antarctica, "AQ BV TF GS")
        ]
        return Dictionary(uniqueKeysWithValues: groups.flatMap { region, codes in codes.split(separator: " ").map { (String($0), region) } })
    }()

    static func match(countryCode: String?, waterName: String? = nil) -> TripRegion? {
        if let code = countryCode?.uppercased(), let region = countries[code] { return region }
        guard let name = waterName?.lowercased() else { return nil }
        return TripRegion.allCases.first { $0.isOcean && $0.title.lowercased() == name }
    }
}

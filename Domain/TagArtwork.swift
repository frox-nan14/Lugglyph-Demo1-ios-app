import Foundation

enum TagArtwork: String, Codable, CaseIterable, Identifiable {
    case tokyo, tokyoBlue, tokyoCream, tokyoGold, paris, newYork, rome, bali, london, bangkok, hongKong, beijing

    var id: String { rawValue }
    var assetName: String { "TravelTag/\(rawValue)" }
    var isPro: Bool { self != city.artwork }

    func isLocked(isProMember: Bool) -> Bool { isPro && !isProMember }

    static func library(personal: Bool, collected: [Self]) -> [Self] {
        personal ? collected : TagCity.all.flatMap(\.artworkOptions)
    }

    var silhouette: TagArtwork {
        switch self {
        case .tokyoBlue, .tokyoCream, .tokyoGold: self
        default: .tokyoCream
        }
    }

    var facePaperRGB: UInt32 {
        switch self {
        case .tokyo: 0xF2AFB6
        case .tokyoBlue: 0x76B8F0
        case .tokyoCream: 0xF5E4CE
        case .tokyoGold: 0xFBC943
        case .paris: 0xF8D58A
        case .newYork: 0xF9D992
        case .rome: 0xC0DCBA
        case .bali: 0xABCEEA
        case .london: 0xAFCDEA
        case .bangkok: 0xF2A9AD
        case .hongKong: 0xBCDABC
        case .beijing: 0xF8D893
        }
    }

    var usesLightBackInk: Bool {
        func linear(_ shift: UInt32) -> Double {
            let channel = Double((facePaperRGB >> shift) & 255) / 255
            return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0) < 0.179
    }

    var themeTitle: String {
        switch self {
        case .tokyo: "Blush"
        case .tokyoBlue: "Blue"
        case .tokyoCream: "Cream"
        case .tokyoGold: "Gold"
        default: "Original"
        }
    }

    static func options(forDestination destination: String, countryCode: String? = nil) -> [TagArtwork] {
        let components = destination.components(separatedBy: ",").map(normalizedName)
        let groups: [([String], [String], [String], [TagArtwork])] = [
            (["tokyo"], ["jp"], ["japan"], [.tokyo, .tokyoBlue, .tokyoCream, .tokyoGold]),
            (["paris"], ["fr"], ["france"], [.paris]),
            (["new york", "new york city", "nyc", "manhattan"], ["us"], ["united states", "usa", "new york", "ny"], [.newYork]),
            (["rome", "roma"], ["it"], ["italy", "italia"], [.rome]),
            (["bali", "denpasar", "ubud"], ["id"], ["indonesia", "bali"], [.bali]),
            (["london"], ["gb"], ["united kingdom", "uk", "england"], [.london]),
            (["bangkok"], ["th"], ["thailand"], [.bangkok]),
            (["hong kong", "hongkong"], ["hk", "cn"], ["china", "hong kong"], [.hongKong]),
            (["beijing", "peking"], ["cn"], ["china"], [.beijing])
        ]

        return groups.first { aliases, codes, qualifiers, _ in
            guard let city = components.first, aliases.contains(city) else { return false }
            return (countryCode.map { codes.contains(normalizedName($0)) } ?? true)
                && components.dropFirst().allSatisfy { qualifiers.contains($0) || codes.contains($0) }
        }?.3 ?? []
    }

    static func availableArtwork(stored: String?, options: [TagArtwork]) -> TagArtwork? {
        guard let stored else { return options.first }
        return options.first { $0.rawValue == stored }
    }

    private static func normalizedName(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .split { !$0.isLetter && !$0.isNumber }
            .joined(separator: " ")
    }
}

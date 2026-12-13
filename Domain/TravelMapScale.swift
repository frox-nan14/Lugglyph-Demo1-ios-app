import Foundation

enum TravelMapScale {
    static let handoffZoom = 2.65
    static let regionalZoom = 1.55
    static let tagRevealStart = 1.43
    static let clusterZoom = 2.05

    static func tagReveal(at zoom: Double, reduceMotion: Bool = false) -> Double {
        if reduceMotion { return zoom >= regionalZoom ? 1 : 0 }
        let progress = min(1, max(0, (zoom - tagRevealStart) / (regionalZoom - tagRevealStart)))
        return progress * progress * (3 - 2 * progress)
    }

    static func tagScale(at zoom: Double, reveal: Double) -> Double {
        (0.90 + 0.10 * reveal) / zoom
    }

    static func tagClusterZoom(from zoom: Double) -> Double? {
        guard zoom < clusterZoom else { return nil }
        return min(clusterZoom, max(regionalZoom, zoom * 1.25))
    }

    static func samePlace(latitude: Double, longitude: Double, otherLatitude: Double, otherLongitude: Double) -> Bool {
        let radians = Double.pi / 180
        let lat = sin((latitude - otherLatitude) * radians / 2)
        let lon = sin((longitude - otherLongitude) * radians / 2)
        let distance = lat * lat + cos(latitude * radians) * cos(otherLatitude * radians) * lon * lon
        let limit = sin(1 / (2 * TagCity.earthRadiusKM))
        return distance <= limit * limit
    }

    static func tagGroups(for points: [SIMD2<Float>], width: Float, height: Float) -> [[Int]] {
        var groups: [[Int]] = []
        for (index, point) in points.enumerated() {
            let overlaps = groups.indices.filter { group in
                groups[group].contains {
                    abs(points[$0].x - point.x) < width && abs(points[$0].y - point.y) < height
                }
            }
            var members = [index]
            for group in overlaps.reversed() {
                members += groups.remove(at: group)
            }
            groups.insert(members.sorted(), at: overlaps.first ?? groups.count)
        }
        return groups
    }

    static func globeZoom(start: Double, magnification: Double) -> Double {
        min(handoffZoom, max(1, start * magnification))
    }

    static func forwardOpacity(at zoom: Double) -> Double {
        let progress = min(1, max(0, (zoom - clusterZoom) / (handoffZoom - clusterZoom)))
        return progress * progress * (3 - 2 * progress)
    }

    static func clusters(_ points: [(latitude: Double, longitude: Double)], zoom: Double) -> [[Int]] {
        let radius = 15 / pow(zoom, 1.7)
        let limit = cos(radius * .pi / 180)
        let vectors = points.map { point -> SIMD3<Double> in
            let lat = point.latitude * .pi / 180, lon = point.longitude * .pi / 180
            return SIMD3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
        }
        var groups: [[Int]] = []
        for (index, vector) in vectors.enumerated() {
            if let group = groups.firstIndex(where: { indices in
                let p = vectors[indices[0]] * vector
                return p.x + p.y + p.z >= limit
            }) {
                groups[group].append(index)
            } else {
                groups.append([index])
            }
        }
        return groups
    }

    static func opensStreetMap(magnification: Double) -> Bool { magnification >= 1.25 }
    static func exitsAppleMap(latitudeSpan: Double) -> Bool { latitudeSpan > 1.6 }
    static func exitsGaodeMap(zoomLevel: Double) -> Bool { zoomLevel < 8 }

    static func wrappedLongitude(_ longitude: Double) -> Double {
        let remainder = longitude.truncatingRemainder(dividingBy: 360)
        if remainder > 180 { return remainder - 360 }
        if remainder < -180 { return remainder + 360 }
        return remainder
    }
}

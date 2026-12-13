import SwiftUI
import SwiftData
import SceneKit
import UIKit
import CoreImage
import CoreLocation

/// Drag to turn the illustrated globe, then zoom in to open the native street map.
struct GlobeView: View {
    let selectTripID: UUID?

    @Environment(AppRouter.self) private var router
    @Environment(\.lugglyphReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query private var trips: [Trip]
    @Query(sort: \TravelTag.earnedAt, order: .reverse) private var savedTags: [TravelTag]
    private var tags: [TravelTag] { TravelTag.collected(in: savedTags) }
    @State private var model = GlobeModel()
    @State private var selectedID: UUID?
    @State private var filter: GlobeFilter = .all
    @State private var mapCenter: GlobeMapCenter?
    @State private var latestMapCenter: GlobeMapCenter?
    @State private var globeZoom = 1.0
    @State private var pinchStart: Double?
    @State private var mapActive = false
    @State private var tagPage: Int? = 0
    @State private var clusteredDestinations: [UUID] = []
    @State private var location: CLLocationCoordinate2D?

    init(selectTripID: UUID? = nil) {
        self.selectTripID = selectTripID
    }

    private var allMarkers: [StatsService.Marker] { StatsService.markers(for: trips) }
    private var markers: [StatsService.Marker] {
        allMarkers.filter {
            switch filter {
            case .visited: $0.status == .completed
            case .uncollected: $0.artwork != nil && !$0.hasCollectedTag
            case .all: true
            }
        }
    }
    private var selectedPlace: StatsService.Marker? { allMarkers.first { $0.id == selectedID } }
    private var stats: TravelStats { StatsService.stats(for: trips) }
    private var emptyMapMessage: String {
        let matchingTrips = trips.filter { trip in
            switch filter {
            case .visited: trip.isCompleted || trip.visitedTagCity != nil
            case .uncollected: false
            case .all: true
            }
        }
        if !matchingTrips.isEmpty {
            return "Trips without coordinates still count toward your statistics. Edit a trip and choose a destination suggestion to add a map pin."
        }
        return switch filter {
        case .visited: "Check in or complete a trip with a known location to mark it as visited."
        case .uncollected: "You’ve collected every official luggage tag."
        case .all: "Create a trip and choose a destination suggestion to add a map pin."
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: Lugglyph.Spacing.xs) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Travel Globe")
                            .font(Lugglyph.Typeface.display)
                            .accessibilityAddTraits(.isHeader)
                        Text("Explore your travel footprint around the world.")
                            .font(Lugglyph.Typeface.supporting)
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                        let progress = StatsService.collectionProgress(for: allMarkers)
                        Text("Collected \(progress.collected)/\(progress.total)")
                            .font(Lugglyph.Typeface.label)
                            .monospacedDigit()
                            .foregroundStyle(Lugglyph.Palette.butterYellow)
                            .accessibilityLabel("Collected \(progress.collected) of \(progress.total) official tags")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Lugglyph.Spacing.md)

                    mapViewport
                        .id("globe-viewport")

                    globeStats
                    nextStops { marker in
                        if filter == .visited { filter = .all }
                        withAnimation(destinationAnimation) { scroll.scrollTo("globe-viewport", anchor: .top) }
                        if globeZoom < TravelMapScale.regionalZoom {
                            updateZoom(TravelMapScale.regionalZoom, animated: true)
                        }
                        select(marker)
                    }
                    continentProgress
                    if !tags.isEmpty { visitedTags }

                    Picker("Show destinations", selection: Binding(get: { filter }, set: {
                        filter = $0
                        selectedID = nil
                    })) {
                        ForEach(GlobeFilter.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, Lugglyph.Spacing.md)

                    if !markers.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Lugglyph.Spacing.xs) {
                                ForEach(markers) { marker in
                                    let isSelected = selectedID == marker.id
                                    Button { selectBadge([marker.id]) } label: {
                                        Label(marker.title, systemImage: "mappin")
                                            .font(Lugglyph.Typeface.supporting)
                                            .foregroundStyle(isSelected ? Lugglyph.Palette.nightInk : Lugglyph.Palette.paperCream)
                                            .padding(.horizontal, Lugglyph.Spacing.md)
                                            .frame(minHeight: Lugglyph.Size.minTouch)
                                            .background(isSelected ? marker.theme.color : Lugglyph.Palette.surfaceRaised, in: Capsule())
                                    }
                                    .buttonStyle(PressScale())
                                    .accessibilityLabel(markerLabel(marker))
                                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                                }
                            }
                            .padding(.horizontal, Lugglyph.Spacing.md)
                        }
                    }

                    if markers.isEmpty {
                        Text(emptyMapMessage)
                            .font(Lugglyph.Typeface.supporting)
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(Lugglyph.Spacing.md)
                    } else {
                        HStack(spacing: Lugglyph.Spacing.md) {
                            legend("Collected", color: Lugglyph.Palette.butterYellow)
                            legend("Uncollected", color: Lugglyph.Palette.paperCream)
                            legend("Arrived", color: Lugglyph.Palette.softPink)
                        }
                        .font(Lugglyph.Typeface.label)
                        .foregroundStyle(Lugglyph.Palette.textSecondary)
                    }

                }
                .padding(.top, Lugglyph.Spacing.xxs)
                .padding(.bottom, selectedPlace == nil ? Lugglyph.Spacing.xl : 250)
            }
            .scrollDisabled(mapActive || pinchStart != nil)
            .allowsHitTesting(!mapActive)
            .accessibilityHidden(mapActive)
            }

            if let mapCenter {
                TravelStreetMap(center: mapCenter, markers: markers, selectedID: selectedID,
                                onSelect: selectMapMarker, onMove: { latestMapCenter = $0 },
                                onZoomOut: returnToGlobe)
                    .opacity(TravelMapScale.forwardOpacity(at: globeZoom))
                    .allowsHitTesting(mapActive)
                    .accessibilityHidden(!mapActive)
                    .transition(.opacity)
            }

            VStack(spacing: Lugglyph.Spacing.xs) {
                if mapActive {
                    HStack {
                        CircleIconButton(systemImage: "globe.americas", label: "Return to globe", action: returnToGlobe)
                        Spacer()
                        CircleIconButton(systemImage: "location.north.line", label: "Recenter on destination",
                                         action: recenterStreetMap)
                    }
                }
                if let selectedPlace {
                    locationCard(selectedPlace)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.horizontal, Lugglyph.Spacing.md)
            .padding(.bottom, Lugglyph.Spacing.sm)
        }
        .lugglyphScreen()
        .confirmationDialog("Choose a destination", isPresented: Binding(
            get: { !clusteredDestinations.isEmpty },
            set: { if !$0 { clusteredDestinations = [] } }
        ), titleVisibility: .visible) {
            ForEach(markers.filter { clusteredDestinations.contains($0.id) }) { marker in
                Button(marker.title) { select(marker) }
                    .accessibilityLabel(markerLabel(marker))
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                WordmarkView(size: 21)
            }
            ToolbarItem(placement: .topBarTrailing) {
                CircleIconButton(systemImage: "crown", label: "Lugglyph Pro") {
                    router.sheet = .paywall
                }
            }
        }
        .onAppear {
            model.setMarkers(markers, allLocations: allMarkers.map(\.locationID))
            model.setZoom(globeZoom, reduceMotion: reduceMotion)
            model.setIdleEnabled(!reduceMotion)
            if let selectTripID, let marker = allMarkers.first(where: { $0.tripIDs.contains(selectTripID) }) {
                filter = .all
                select(marker)
            }
        }
        .task {
            location = try? await TravelTagLocation().locate(requestAuthorization: false)
        }
        .onChange(of: allMarkers) { _, value in model.setMarkers(markers, allLocations: value.map(\.locationID)) }
        .onChange(of: filter) { _, _ in model.setMarkers(markers, allLocations: allMarkers.map(\.locationID)) }
        .onChange(of: selectedID) { _, value in model.highlight(value) }
        .onChange(of: reduceMotion) { _, value in
            model.setIdleEnabled(!value && !mapActive)
            model.setZoom(globeZoom, reduceMotion: value)
        }
        .onDisappear { model.setIdleEnabled(false); model.stopRotation() }
    }

    private func locationCard(_ place: StatsService.Marker) -> some View {
        let ids = Set(place.tripIDs)
        let group = trips.filter { ids.contains($0.id) }.sorted {
            $0.startDate == $1.startDate ? $0.id.uuidString < $1.id.uuidString : $0.startDate > $1.startDate
        }
        return GlobeLocationCardView(title: place.title, trips: group, tagArtwork: place.artwork,
                                     hasCollectedTag: place.hasCollectedTag, onClose: {
                                         withAnimation(destinationAnimation) { selectedID = nil }
                                     },
                                     onView: { router.push(.tripDetail($0)) })
    }

    private var mapViewport: some View {
        Color.clear
            .aspectRatio(1.25, contentMode: .fit)
            .overlay {
                GeometryReader { geometry in
                    ZStack {
                        GlobeSceneView(model: model, onSelect: selectBadge)
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .contentShape(.interaction, Rectangle())
                            .gesture(dragGesture)
                            .simultaneousGesture(zoomGesture)
                            .accessibilityLabel("Travel globe with \(markers.count) places")
                            .accessibilityHint("Choose a destination or zoom in to see the street map.")
                            .accessibilityChildren {
                                ForEach(markers) { marker in
                                    Button(markerLabel(marker)) { selectBadge([marker.id]) }
                                }
                            }
                        GlobeDoodles()
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .opacity(1 - min(1, (globeZoom - 1) * 1.5))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .onChange(of: geometry.size, initial: true) { _, size in model.setViewport(size) }
                }
            }
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                VStack(spacing: 4) {
                    CircleIconButton(systemImage: "plus", label: "Zoom in") { stepZoom(by: 1.55) }
                    if globeZoom > 1.01 {
                        CircleIconButton(systemImage: "minus", label: "Zoom out") { stepZoom(by: 1 / 1.55) }
                    }
                    CircleIconButton(systemImage: "location.north.line", label: "Recenter globe") {
                        selectedID = nil
                        updateZoom(1, animated: true)
                        model.reset(animated: !reduceMotion)
                    }
                }
                .padding(.trailing, 8)
                .padding(.bottom, 8)
                .opacity(mapActive ? 0 : 1)
                .allowsHitTesting(!mapActive)
            }
            .padding(.horizontal, Lugglyph.Spacing.md)
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { if pinchStart == nil { model.drag(to: $0.translation) } }
            .onEnded { model.endDrag(velocity: $0.velocity, inertia: !reduceMotion && pinchStart == nil) }
    }

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if pinchStart == nil {
                    pinchStart = globeZoom
                    model.stopRotation()
                    model.setIdleEnabled(false)
                }
                updateZoom(TravelMapScale.globeZoom(start: pinchStart ?? globeZoom,
                                                    magnification: Double(value.magnification)))
            }
            .onEnded { _ in
                pinchStart = nil
                if globeZoom >= TravelMapScale.handoffZoom { mapActive = true }
                else {
                    if TravelMapScale.forwardOpacity(at: globeZoom) > 0 { updateZoom(TravelMapScale.clusterZoom, animated: true) }
                    model.setIdleEnabled(!reduceMotion)
                }
            }
    }

    private func stepZoom(by factor: Double) {
        let target = TravelMapScale.globeZoom(start: globeZoom, magnification: factor)
        updateZoom(target, animated: true)
        if target >= TravelMapScale.handoffZoom {
            model.stopRotation()
            model.setIdleEnabled(false)
            mapActive = true
        }
    }

    private func updateZoom(_ zoom: Double, animated: Bool = false) {
        if (zoom > 1.7 && mapCenter == nil)
            || (TravelMapScale.forwardOpacity(at: globeZoom) == 0 && TravelMapScale.forwardOpacity(at: zoom) > 0) {
            mapCenter = model.mapCenter
            latestMapCenter = nil
        }
        if zoom <= 1.7 { mapCenter = nil; latestMapCenter = nil }
        withAnimation(animated && !reduceMotion ? .easeInOut(duration: 0.34) : nil) { globeZoom = zoom }
        model.setZoom(zoom, animated: animated && !reduceMotion, reduceMotion: reduceMotion)
    }

    private func returnToGlobe() {
        if let center = latestMapCenter ?? mapCenter {
            model.fly(toLatitude: center.latitude, longitude: center.longitude, animated: false)
        }
        mapActive = false
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.34)) {
            globeZoom = 1
            mapCenter = nil
            latestMapCenter = nil
        }
        model.setZoom(1, reduceMotion: reduceMotion)
        model.setIdleEnabled(!reduceMotion)
    }

    private func recenterStreetMap() {
        var center = model.mapCenter
        if let marker = allMarkers.first(where: { $0.id == selectedID }) {
            center = GlobeMapCenter(latitude: marker.latitude, longitude: marker.longitude)
        }
        center.recenterRequest = UUID()
        mapCenter = center
    }

    private var destinationAnimation: Animation? { reduceMotion ? nil : .easeOut(duration: 0.22) }

    private func select(_ marker: StatsService.Marker, recenterMap: Bool = true) {
        withAnimation(destinationAnimation) { selectedID = marker.id }
        model.fly(toLatitude: marker.latitude, longitude: marker.longitude, animated: !reduceMotion)
        if recenterMap && mapActive {
            mapCenter = GlobeMapCenter(latitude: marker.latitude, longitude: marker.longitude)
        }
    }

    private func selectMapMarker(_ id: UUID) {
        guard let marker = allMarkers.first(where: { $0.id == id }) else { return }
        select(marker, recenterMap: false)
    }

    private func selectBadge(_ ids: [UUID]) {
        guard let marker = markers.first(where: { $0.id == ids.first }) else { return }
        if marker.artwork != nil {
            if ids.count > 1 {
                if let target = TravelMapScale.tagClusterZoom(from: globeZoom) {
                    withAnimation(destinationAnimation) { selectedID = nil }
                    model.fly(toLatitude: marker.latitude, longitude: marker.longitude, animated: !reduceMotion)
                    updateZoom(target, animated: true)
                } else {
                    clusteredDestinations = ids
                }
            } else {
                if globeZoom < TravelMapScale.regionalZoom { updateZoom(TravelMapScale.regionalZoom, animated: true) }
                select(marker)
            }
        } else if ids.count > 1 && globeZoom < 2 {
            model.fly(toLatitude: marker.latitude, longitude: marker.longitude, animated: !reduceMotion)
            updateZoom(min(2, globeZoom * 1.45), animated: true)
        } else {
            select(marker)
        }
    }

    private func markerLabel(_ marker: StatsService.Marker) -> String {
        guard marker.artwork != nil else { return "\(marker.title), arrived" }
        return marker.hasCollectedTag ? "\(marker.title), collected" : "\(marker.title), not collected"
    }

    @ViewBuilder
    private func nextStops(onSelect: @escaping (StatsService.Marker) -> Void) -> some View {
        let stops = allMarkers.filter { $0.artwork != nil && !$0.hasCollectedTag }
        if !stops.isEmpty {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
                Text(locale.language.languageCode?.identifier == "zh" ? "下一站可领取" : "Next stops")
                    .font(Lugglyph.Typeface.section)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, Lugglyph.Spacing.md)
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: Lugglyph.Spacing.xs) {
                        ForEach(stops) { marker in
                            if let artwork = marker.artwork {
                                let city = artwork.city
                                Button { onSelect(marker) } label: {
                                    VStack(spacing: Lugglyph.Spacing.xs) {
                                        TravelTagCutout(artwork: artwork)
                                            .frame(width: typeSize.isAccessibilitySize ? 96 : 76)
                                            .shadow(color: .black.opacity(0.25), radius: 4, y: 3)
                                            .accessibilityHidden(true)
                                        VStack(spacing: Lugglyph.Spacing.xxs) {
                                            Text(city.name).font(Lugglyph.Typeface.bodyStrong)
                                            Text(city.country).font(Lugglyph.Typeface.supporting)
                                                .foregroundStyle(Lugglyph.Palette.textSecondary)
                                        }
                                        if let location {
                                            let km = city.distance(toLatitude: location.latitude, longitude: location.longitude)
                                            Text(Measurement(value: km, unit: UnitLength.kilometers),
                                                 format: .measurement(width: .abbreviated, usage: .road))
                                                .font(Lugglyph.Typeface.label)
                                                .monospacedDigit()
                                                .foregroundStyle(Lugglyph.Palette.textSecondary)
                                        }
                                    }
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(Lugglyph.Spacing.sm)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                                    .containerRelativeFrame(.horizontal) { width, _ in
                                        typeSize.isAccessibilitySize ? min(330, width * 0.78) : min(168, width * 0.43)
                                    }
                                    .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: Lugglyph.Radius.md))
                                }
                                .buttonStyle(PressScale())
                                .accessibilityHint("Focus the globe on this destination")
                            }
                        }
                    }
                    .padding(.horizontal, Lugglyph.Spacing.md)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private var continentProgress: some View {
        let catalog = Dictionary(grouping: TagCity.all, by: \.continent)
        let collected = Set(tags.compactMap { $0.availableArtwork?.city.code })
        return VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
            Text("Collection by continent")
                .font(Lugglyph.Typeface.section)
                .accessibilityAddTraits(.isHeader)
            ForEach(TripRegion.allCases.filter { catalog[$0] != nil }) { continent in
                let cities = catalog[continent] ?? []
                let count = cities.filter { collected.contains($0.code) }.count
                ProgressView(value: Double(count), total: Double(cities.count)) {
                    HStack {
                        Text(continent.title)
                        Spacer()
                        Text("\(count)/\(cities.count)").monospacedDigit()
                    }
                    .font(Lugglyph.Typeface.supporting)
                }
                .accessibilityLabel(continent.title)
                .accessibilityValue("\(count) of \(cities.count) collected")
                .tint(Lugglyph.Palette.butterYellow)
            }
        }
        .padding(Lugglyph.Spacing.md)
    }

    private var visitedTags: some View {
        let visited = tags
        let pages = stride(from: 0, to: visited.count, by: 4).map {
            Array(visited[$0..<min($0 + 4, visited.count)])
        }
        return VStack(spacing: 8) {
            HStack {
                Text("Visited Places").font(Lugglyph.Typeface.section)
                Spacer()
                Button {
                    router.tab = .collection
                    router.showsMyTags = true
                    router.collectionPath = []
                } label: {
                    Label("See All", systemImage: "arrow.right").font(Lugglyph.Typeface.supporting)
                }
                .foregroundStyle(Lugglyph.Palette.butterYellow)
            }
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(pages.indices, id: \.self) { index in
                        HStack(alignment: .top, spacing: 8) {
                            ForEach(pages[index]) { tag in
                                if let artwork = tag.availableArtwork {
                                    Button {
                                        router.push(.tagDetail(tag.id))
                                    } label: {
                                        TravelTagView(artwork: artwork, destination: artwork.city.name)
                                            .containerRelativeFrame(.horizontal, count: 4, spacing: 8)
                                    }
                                    .buttonStyle(PressScale())
                                    .accessibilityLabel("Open \(artwork.city.name) travel tag")
                                }
                            }
                        }
                        .containerRelativeFrame(.horizontal)
                        .id(index)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $tagPage)
            if pages.count > 1 {
                HStack(spacing: 7) {
                    ForEach(pages.indices, id: \.self) { index in
                        Button {
                            withAnimation(reduceMotion ? nil : Lugglyph.Motion.standard) { tagPage = index }
                        } label: {
                            Circle()
                                .fill(index == tagPage ? Lugglyph.Palette.butterYellow : Lugglyph.Palette.textSecondary)
                                .frame(width: 6, height: 6)
                                .frame(minWidth: 18, minHeight: 26)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Visited places page \(index + 1) of \(pages.count)")
                    }
                }
            }
        }
        .padding(.horizontal, Lugglyph.Spacing.md)
    }

    private var globeStats: some View {
        let paper = DeckledPaper()
        return HStack(spacing: 0) {
            globeStat(stats.countriesVisited, "Countries", "flag.fill", Color(red: 0.77, green: 0.35, blue: 0.15))
            Rectangle().fill(.brown.opacity(0.22)).frame(width: 1, height: 39)
            globeStat(stats.citiesVisited, "Cities", "mappin.circle.fill", Color(red: 0.71, green: 0.47, blue: 0.05))
            Rectangle().fill(.brown.opacity(0.22)).frame(width: 1, height: 39)
            globeStat(stats.completedCount, "Trips", "calendar.circle.fill", Color(red: 0.20, green: 0.47, blue: 0.30))
        }
        .padding(.vertical, Lugglyph.Spacing.xs)
        .background {
            paper.fill(Color(red: 1, green: 0.92, blue: 0.77))
                .paperGrain(0.42)
                .clipShape(paper)
                .shadow(color: .black.opacity(0.35), radius: 5, y: 3)
        }
        .padding(.horizontal, Lugglyph.Spacing.md)
    }

    private func globeStat(_ value: Int, _ title: String, _ icon: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(color)
            Text("\(value)").font(Lugglyph.Typeface.section).monospacedDigit().foregroundStyle(Lugglyph.Palette.inkOnCard)
            Text(title).font(Lugglyph.Typeface.label).foregroundStyle(Lugglyph.Palette.inkOnCard)
        }
        .frame(maxWidth: .infinity)
    }

    private func legend(_ title: String, color: Color) -> some View {
        Label {
            Text(title)
        } icon: {
            Circle().fill(color).frame(width: 10, height: 10)
        }
    }
}

private struct DeckledPaper: Shape {
    func path(in rect: CGRect) -> Path {
        let inset = rect.insetBy(dx: 1.5, dy: 1.5)
        let corner: CGFloat = 9
        let sides: [(CGPoint, CGPoint, CGVector)] = [
            (.init(x: inset.minX + corner, y: inset.minY), .init(x: inset.maxX - corner, y: inset.minY), .init(dx: 0, dy: 1)),
            (.init(x: inset.maxX, y: inset.minY + corner), .init(x: inset.maxX, y: inset.maxY - corner), .init(dx: -1, dy: 0)),
            (.init(x: inset.maxX - corner, y: inset.maxY), .init(x: inset.minX + corner, y: inset.maxY), .init(dx: 0, dy: -1)),
            (.init(x: inset.minX, y: inset.maxY - corner), .init(x: inset.minX, y: inset.minY + corner), .init(dx: 1, dy: 0))
        ]
        return Path { path in
            path.move(to: sides[0].0)
            for (index, side) in sides.enumerated() {
                let (start, end, normal) = side
                let count = max(2, Int(hypot(end.x - start.x, end.y - start.y) / 5))
                for step in 1..<count {
                    let fraction = CGFloat(step) / CGFloat(count)
                    let tooth = CGFloat(sin(Double(step) * 7.71 + Double(index)) * 1.38 + cos(Double(step) * 3.1) * 0.61)
                    path.addLine(to: CGPoint(x: start.x + (end.x - start.x) * fraction + normal.dx * tooth,
                                             y: start.y + (end.y - start.y) * fraction + normal.dy * tooth))
                }
                path.addLine(to: end)
                let next = sides[(index + 1) % sides.count].0
                let control = normal.dx == 0 ? CGPoint(x: next.x, y: end.y) : CGPoint(x: end.x, y: next.y)
                path.addQuadCurve(to: next, control: control)
            }
            path.closeSubpath()
        }
    }
}

private struct GlobeDoodles: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let chalk = Lugglyph.Palette.paperCream
            for (x, y, scale) in [(0.016, 0.23, 1.0), (0.79, 0.23, 0.94), (0.02, 0.72, 0.84), (0.81, 0.60, 0.88)] {
                let origin = CGPoint(x: x * w, y: y * h), s = scale * w * 0.172
                let cloud = Path { path in
                    path.move(to: CGPoint(x: origin.x, y: origin.y))
                    path.addQuadCurve(to: CGPoint(x: origin.x + 0.21 * s, y: origin.y - 0.11 * s),
                                      control: CGPoint(x: origin.x - 0.02 * s, y: origin.y - 0.19 * s))
                    path.addQuadCurve(to: CGPoint(x: origin.x + 0.58 * s, y: origin.y - 0.20 * s),
                                      control: CGPoint(x: origin.x + 0.35 * s, y: origin.y - 0.46 * s))
                    path.addQuadCurve(to: CGPoint(x: origin.x + 0.82 * s, y: origin.y - 0.12 * s),
                                      control: CGPoint(x: origin.x + 0.78 * s, y: origin.y - 0.33 * s))
                    path.addQuadCurve(to: CGPoint(x: origin.x + 0.99 * s, y: origin.y + 0.016 * s),
                                      control: CGPoint(x: origin.x + 1.02 * s, y: origin.y - 0.16 * s))
                    path.addQuadCurve(to: origin, control: CGPoint(x: origin.x + 0.50 * s, y: origin.y + 0.10 * s))
                }
                context.stroke(cloud, with: .color(chalk.opacity(0.42)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                context.stroke(cloud.offsetBy(dx: 0.7, dy: -0.5), with: .color(chalk),
                               style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [8, 0.9, 4, 0.8]))
            }
            let trail = Path { path in
                path.move(to: CGPoint(x: w * 0.58, y: h * 0.17))
                path.addCurve(to: CGPoint(x: w * 0.89, y: h * 0.05),
                              control1: CGPoint(x: w * 0.66, y: h * 0.04),
                              control2: CGPoint(x: w * 0.78, y: h * 0.085))
            }
            context.stroke(trail, with: .color(chalk), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [6, 5]))
            context.translateBy(x: w * 0.91, y: h * 0.041)
            context.rotate(by: .degrees(-19))
            context.draw(Text(Image(systemName: "airplane")).font(.system(size: 23)).foregroundStyle(chalk), at: .zero)
        }
    }
}

struct GlobeSceneView: UIViewRepresentable {
    let model: GlobeModel
    let onSelect: ([UUID]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model, onSelect: onSelect)
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = model.scene
        view.pointOfView = model.cameraNode
        view.backgroundColor = .clear
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.didTap(_:)))
        tap.delegate = context.coordinator
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        view.scene = model.scene
        view.pointOfView = model.cameraNode
        context.coordinator.onSelect = onSelect
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        let model: GlobeModel
        var onSelect: ([UUID]) -> Void
        init(model: GlobeModel, onSelect: @escaping ([UUID]) -> Void) {
            self.model = model
            self.onSelect = onSelect
        }

        @objc func didTap(_ recognizer: UITapGestureRecognizer) {
            guard let view = recognizer.view as? SCNView,
                  let pointOfView = view.pointOfView else { return }
            let tap = recognizer.location(in: view)
            let camera = pointOfView.presentation.worldPosition
            let hits = view.hitTest(tap, options: [
                .searchMode: SCNHitTestSearchMode.all.rawValue, .categoryBitMask: 2, .ignoreHiddenNodes: true
            ]).filter { hit in
                let point = hit.node.presentation.worldPosition
                return point.x * camera.x + point.y * camera.y + point.z * camera.z > 0
            }
            func distance(_ node: SCNNode) -> CGFloat {
                let center = view.projectPoint(node.presentation.worldPosition)
                return hypot(CGFloat(center.x) - tap.x, CGFloat(center.y) - tap.y)
            }
            let direct = hits.map(\.node).min(by: { distance($0) < distance($1) })
            let nearby = model.officialHitTargets.filter {
                let center = view.projectPoint($0.presentation.worldPosition)
                return view.bounds.contains(CGPoint(x: CGFloat(center.x), y: CGFloat(center.y)))
            }.min(by: { distance($0) < distance($1) })
                .flatMap { distance($0) <= 22 ? $0 : nil }
            guard let name = (direct ?? nearby)?.name, let ids = model.members(of: name) else { return }
            onSelect(ids)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }
    }
}

private enum GlobeFilter: String, CaseIterable, Identifiable {
    case visited, uncollected, all
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

private struct GlobeLocationCardView: View {
    let title: String
    let trips: [Trip]
    let tagArtwork: TagArtwork?
    let hasCollectedTag: Bool
    let onClose: () -> Void
    let onView: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
            HStack(alignment: .top, spacing: Lugglyph.Spacing.sm) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: Lugglyph.Spacing.xs) {
                        Text(tagArtwork?.city.code ?? TripRules.tagCode(userCode: nil, destinationName: title))
                            .font(.custom("BebasNeue-Regular", size: 25))
                        Image(systemName: "airplane")
                            .font(.system(size: 13))
                            .rotationEffect(.degrees(-10))
                    }
                    Text(title)
                        .font(Lugglyph.Typeface.bodyStrong)
                        .lineLimit(1)
                    if let country = tagArtwork?.city.country ?? trips.first?.countryOrRegion, !country.isEmpty {
                        Text(country).font(Lugglyph.Typeface.label).opacity(0.75)
                    }
                }
                Spacer()
                if let tagArtwork {
                    TravelTagCutout(artwork: tagArtwork)
                        .frame(width: 48, height: 68)
                } else if let artwork = trips.first?.albumBaseAssetName {
                    Image(artwork)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 72, height: 58)
                        .accessibilityHidden(true)
                }
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .frame(width: 34, height: 34)
                        .background(Lugglyph.Palette.inkOnCard.opacity(0.1), in: Circle())
                }
                .accessibilityLabel("Close destination card")
            }
            let visitCount = trips.filter { $0.isCompleted || $0.visitedTagCity != nil }.count
            Label(visitCount == 1 ? "1 visit" : "\(visitCount) visits", systemImage: "checkmark.circle")
                .font(Lugglyph.Typeface.label)
            if tagArtwork != nil && !hasCollectedTag {
                Label("Check in when you arrive to collect this tag.", systemImage: "location")
                    .font(Lugglyph.Typeface.supporting)
            }
            if !trips.isEmpty {
                ViewThatFits(in: .vertical) {
                    tripRows.fixedSize(horizontal: false, vertical: true)
                    ScrollView { tripRows }
                }
                .frame(maxHeight: 172)
            }
        }
        .foregroundStyle(Lugglyph.Palette.paperCream)
        .padding(Lugglyph.Spacing.md)
        .lugglyphGlass(in: RoundedRectangle(cornerRadius: 25, style: .continuous), tint: Lugglyph.Palette.nightInk.opacity(0.55))
        .shadow(color: .black.opacity(0.35), radius: 15, y: 10)
        .accessibilityElement(children: .contain)
    }

    private var tripRows: some View {
        VStack(spacing: Lugglyph.Spacing.xs) {
            ForEach(trips) { trip in
                Button { onView(trip.id) } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(trip.title).font(Lugglyph.Typeface.bodyStrong)
                            Text(trip.startDate.formatted(date: .abbreviated, time: .omitted))
                                .font(Lugglyph.Typeface.label)
                        }
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .foregroundStyle(Lugglyph.Palette.paperCream)
                    .padding(.horizontal, Lugglyph.Spacing.md)
                    .padding(.vertical, Lugglyph.Spacing.xs)
                    .frame(minHeight: 44)
                    .background(Lugglyph.Palette.inkOnCard, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(PressScale())
            }
        }
    }
}

/// Owns the SceneKit graph. Rotation is kept as latitude/longitude in degrees so
/// gestures, inertia and "fly to marker" all drive the same two numbers.
@MainActor
final class GlobeModel {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let globe = SCNNode(geometry: SCNSphere(radius: 1))
    private let pins = SCNNode()
    private let officialTags = SCNNode()
    private static let tagWidth: Float = 0.145
    private static let tagHeight = tagWidth / Float(TravelTagView.aspectRatio)
    private static let tagImageContext = CIContext()

    private static let initialLatitude = 30.0
    private static let initialLongitude = 100.0
    private var latitude = initialLatitude, longitude = initialLongitude
    private var dragStart: (lat: Double, lon: Double)?
    private var inertia: Timer?
    private var idle: Timer?
    private var idleAfter = Date.distantPast
    private var markers: [StatsService.Marker] = []
    private var pinColors: [String: UIColor] = [:]
    private var groups: [[Int]] = []
    private var zoom = 1.0
    private var reduceMotion = false
    private var viewportAspect: Float = 1.25
    private var highlightedID: UUID?
    private var badgeMembers: [String: [UUID]] = [:]
    private var officialClusterMembers: [String: [UUID]] = [:]
    private var clusterImages: [Int: UIImage] = [:]
    private var officialIDs: [UUID] = []
    private(set) var officialHitTargets: [SCNNode] = []

    func members(of name: String) -> [UUID]? { officialClusterMembers[name] ?? badgeMembers[name] }

    var mapCenter: GlobeMapCenter {
        GlobeMapCenter(latitude: latitude, longitude: TravelMapScale.wrappedLongitude(-longitude))
    }

    init() {
        scene.background.contents = UIColor.clear
        let sphere = globe.geometry as? SCNSphere
        sphere?.segmentCount = 96
        let material = SCNMaterial()
        material.diffuse.contents = UIImage(named: "GlobeWorldMap") ?? UIColor(red: 0.4, green: 0.62, blue: 0.84, alpha: 1)
        material.diffuse.mipFilter = .linear
        material.normal.contents = UIImage(named: "GlobePaperRelief")
        material.normal.intensity = 0.65
        material.normal.mipFilter = .linear
        material.lightingModel = .lambert
        material.shaderModifiers = [.fragment: """
            float facing = saturate(dot(normalize(_surface.normal), normalize(_surface.view)));
            _output.color.rgb *= mix(0.76, 1.0, smoothstep(0.0, 0.64, facing));
            """]
        sphere?.materials = [material]
        globe.addChildNode(pins)
        globe.addChildNode(officialTags)
        scene.rootNode.addChildNode(globe)

        cameraNode.camera = SCNCamera()
        cameraNode.camera?.usesOrthographicProjection = true
        cameraNode.camera?.orthographicScale = 1.08
        scene.rootNode.addChildNode(cameraNode)

        let key = SCNNode(); key.light = SCNLight(); key.light?.type = .directional; key.light?.intensity = 780
        key.eulerAngles = SCNVector3(-0.38, -0.52, 0)
        let fill = SCNNode(); fill.light = SCNLight(); fill.light?.type = .ambient; fill.light?.intensity = 510
        scene.rootNode.addChildNode(key)
        scene.rootNode.addChildNode(fill)
        apply()
    }

    func setMarkers(_ markers: [StatsService.Marker], allLocations: [String]) {
        let palette: [UInt32] = [0xF0BB3E, 0xEB7F96, 0x63B887, 0x5DA8DC]
        pinColors = Dictionary(uniqueKeysWithValues: Set(allLocations).sorted().enumerated().map { index, id in
            let rgb = palette[index % palette.count]
            return (id, UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                               blue: CGFloat(rgb & 255) / 255, alpha: 1))
        })
        self.markers = markers.sorted { $0.id.uuidString < $1.id.uuidString }
        rebuildOfficialTags()
        rebuildBadges(force: true)
        updateVisibility()
    }

    func setZoom(_ value: Double, animated: Bool = false, reduceMotion: Bool) {
        zoom = value
        self.reduceMotion = reduceMotion
        rebuildBadges(force: false)
        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 0.34 : 0
        cameraNode.camera?.orthographicScale = 1.08 / value
        updateVisibility()
        SCNTransaction.commit()
    }

    func setViewport(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        viewportAspect = Float(size.width / size.height)
        updateVisibility()
    }

    func highlight(_ id: UUID?) {
        highlightedID = id
        updateVisibility()
    }

    private func rebuildBadges(force: Bool) {
        let ordinary = markers.filter { $0.artwork == nil }
        let next = TravelMapScale.clusters(ordinary.map { ($0.latitude, $0.longitude) }, zoom: zoom)
        guard force || next != groups else { return }
        groups = next
        badgeMembers = Dictionary(uniqueKeysWithValues: markers.filter { $0.artwork != nil }.flatMap {
            [("tag:\($0.id)", [$0.id]), ("dot:\($0.id)", [$0.id])]
        })
        pins.childNodes.forEach { $0.removeFromParentNode() }
        let spark = Self.spark()
        for indices in groups {
            let members = indices.map { ordinary[$0] }
            guard let marker = members.first else { continue }
            let name = "marker:\(marker.id)"
            badgeMembers[name] = members.map(\.id)
            let plane = SCNPlane(width: 0.205, height: 0.205)
            let material = SCNMaterial()
            let color = members.count == 1 ? UIColor(red: 0.92, green: 0.50, blue: 0.59, alpha: 1) : pinColors[marker.locationID] ?? .systemBlue
            material.diffuse.contents = Self.badge(color: color, count: members.count)
            material.lightingModel = .constant
            material.readsFromDepthBuffer = false
            material.writesToDepthBuffer = false
            plane.materials = [material]
            let node = SCNNode(geometry: plane)
            node.name = name
            node.categoryBitMask = 2
            node.renderingOrder = 1
            node.position = Self.position(latitude: marker.latitude, longitude: marker.longitude, radius: 1.025)
            node.constraints = [SCNBillboardConstraint()]
            let flash = SCNNode(geometry: spark)
            flash.position = SCNVector3(0.113, 0.083, 0.003)
            flash.renderingOrder = 2
            node.addChildNode(flash)
            pins.addChildNode(node)
        }
    }

    private func rebuildOfficialTags() {
        officialTags.childNodes.forEach { $0.removeFromParentNode() }
        officialIDs.removeAll(keepingCapacity: true)
        for marker in markers {
            guard let artwork = marker.artwork, let image = Self.tagImage(artwork, collected: marker.hasCollectedTag) else { continue }
            let anchor = SCNNode()
            anchor.position = Self.position(latitude: marker.latitude, longitude: marker.longitude, radius: 1.025)
            anchor.constraints = [SCNBillboardConstraint()]

            let dot = SCNNode(geometry: SCNPlane(width: 0.22, height: 0.22))
            dot.geometry?.firstMaterial = Self.flatMaterial(Self.officialDot(collected: marker.hasCollectedTag))
            dot.name = "dot:\(marker.id)"
            dot.renderingOrder = 4
            anchor.addChildNode(dot)

            let tag = SCNNode()
            let plane = SCNPlane(width: CGFloat(Self.tagWidth), height: CGFloat(Self.tagHeight))
            let material = Self.flatMaterial(image)
            material.transparencyMode = .dualLayer
            plane.materials = [material]
            let face = SCNNode(geometry: plane)
            face.name = "tag:\(marker.id)"
            face.categoryBitMask = 2
            face.renderingOrder = 4
            face.opacity = marker.hasCollectedTag ? 1 : 0.67
            tag.addChildNode(face)

            let cord = SCNPlane(width: 0.007, height: 0.02)
            cord.firstMaterial?.diffuse.contents = UIColor(white: 0.96, alpha: 0.72)
            cord.firstMaterial?.lightingModel = .constant
            cord.firstMaterial?.readsFromDepthBuffer = false
            cord.firstMaterial?.writesToDepthBuffer = false
            let line = SCNNode(geometry: cord)
            line.position = SCNVector3(0, -0.01, 0.02)
            line.renderingOrder = 3
            tag.addChildNode(line)
            face.position = SCNVector3(0, -Self.tagHeight * 0.49, 0.03)
            anchor.addChildNode(tag)

            let cluster = SCNNode(geometry: SCNPlane(width: 0.15, height: 0.15))
            cluster.name = "cluster:\(marker.id)"
            cluster.renderingOrder = 4
            anchor.addChildNode(cluster)
            officialTags.addChildNode(anchor)
            officialIDs.append(marker.id)
        }
    }

    private static func flatMaterial(_ image: UIImage) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = image
        material.blendMode = .alpha
        material.lightingModel = .constant
        material.readsFromDepthBuffer = false
        material.writesToDepthBuffer = false
        return material
    }

    private static func officialDot(collected: Bool) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64), format: format).image { renderer in
            let core = UIBezierPath(ovalIn: CGRect(x: 19, y: 19, width: 26, height: 26))
            if collected {
                let gold = UIColor(red: 1, green: 0.79, blue: 0.29, alpha: 1)
                renderer.cgContext.setShadow(offset: .zero, blur: 12, color: gold.cgColor)
                gold.setFill()
                core.fill()
            } else {
                UIColor(white: 0.10, alpha: 0.60).setStroke()
                core.lineWidth = 9
                core.stroke()
                UIColor(red: 1, green: 0.94, blue: 0.80, alpha: 1).setStroke()
                core.lineWidth = 5
                core.stroke()
            }
        }
    }

    private static func tagImage(_ artwork: TagArtwork, collected: Bool) -> UIImage? {
        guard let source = UIImage(named: artwork.assetName),
              let silhouette = UIImage(named: artwork.silhouette.assetName) else { return nil }
        let rect = CGRect(x: 0, y: 0, width: 106, height: 150)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: rect.size, format: format).image { _ in
            if artwork.silhouette == artwork {
                source.draw(in: rect)
            } else {
                silhouette.draw(in: rect)
                source.draw(in: rect, blendMode: .sourceIn, alpha: 1)
            }
        }
        guard !collected, let input = CIImage(image: image) else { return image }
        let muted = input.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.20])
        return tagImageContext.createCGImage(muted, from: input.extent).map { UIImage(cgImage: $0) } ?? image
    }

    private static func badge(color: UIColor, count: Int) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: format).image { _ in
            let ring: UIBezierPath
            if count == 1 {
                ring = UIBezierPath()
                ring.move(to: CGPoint(x: 64, y: 117))
                ring.addCurve(to: CGPoint(x: 21, y: 54), controlPoint1: CGPoint(x: 52, y: 101), controlPoint2: CGPoint(x: 21, y: 79))
                ring.addCurve(to: CGPoint(x: 64, y: 11), controlPoint1: CGPoint(x: 21, y: 30), controlPoint2: CGPoint(x: 38, y: 11))
                ring.addCurve(to: CGPoint(x: 107, y: 54), controlPoint1: CGPoint(x: 88, y: 11), controlPoint2: CGPoint(x: 107, y: 30))
                ring.addCurve(to: CGPoint(x: 64, y: 117), controlPoint1: CGPoint(x: 107, y: 77), controlPoint2: CGPoint(x: 77, y: 102))
                ring.close()
            } else {
                ring = UIBezierPath(ovalIn: CGRect(x: 12, y: 12, width: 104, height: 104))
            }
            color.setFill()
            ring.fill()
            UIColor.white.setStroke()
            ring.lineWidth = 8
            ring.lineJoinStyle = .round
            ring.stroke()
            if count == 1 {
                UIColor.white.setFill()
                UIBezierPath(ovalIn: CGRect(x: 49, y: 39, width: 30, height: 30)).fill()
                return
            }
            let text = String(count)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: text.count > 2 ? 33 : 53, weight: .heavy),
                .foregroundColor: UIColor(white: 0.1, alpha: 1)
            ]
            let size = text.size(withAttributes: attributes)
            text.draw(at: CGPoint(x: (128 - size.width) / 2, y: (128 - size.height) / 2), withAttributes: attributes)
        }
    }

    private static func spark() -> SCNPlane {
        let geometry = SCNPlane(width: 0.14, height: 0.14)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64), format: format).image { _ in
            UIColor(red: 1, green: 0.79, blue: 0.33, alpha: 1).setStroke()
            let rays = UIBezierPath()
            rays.lineWidth = 5
            rays.lineCapStyle = .round
            for (a, b) in [(CGPoint(x: 17, y: 32), CGPoint(x: 25, y: 16)),
                           (CGPoint(x: 25, y: 39), CGPoint(x: 45, y: 27)),
                           (CGPoint(x: 29, y: 48), CGPoint(x: 51, y: 49))] {
                rays.move(to: a)
                rays.addLine(to: b)
            }
            rays.stroke()
        }
        let material = SCNMaterial()
        material.diffuse.contents = image
        material.lightingModel = .constant
        material.readsFromDepthBuffer = false
        material.writesToDepthBuffer = false
        geometry.materials = [material]
        return geometry
    }

    func setIdleEnabled(_ enabled: Bool) {
        idle?.invalidate()
        idle = nil
        guard enabled else { return }
        idleAfter = Date().addingTimeInterval(2.5)
        idle = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { timer.invalidate(); return }
                guard self.dragStart == nil, Date() >= self.idleAfter else { return }
                self.longitude += 0.08
                self.apply()
            }
        }
    }

    func drag(to translation: CGSize) {
        inertia?.invalidate()
        idleAfter = Date().addingTimeInterval(3)
        if dragStart == nil { dragStart = (latitude, longitude) }
        guard let start = dragStart else { return }
        let degreesPerPoint = 57.3 / (150 * zoom)
        longitude = start.lon + translation.width * degreesPerPoint
        latitude = max(-75, min(75, start.lat + translation.height * degreesPerPoint))
        apply()
    }

    func endDrag(velocity: CGSize, inertia allowed: Bool) {
        dragStart = nil
        guard allowed else { return }
        var speed = velocity.width * 57.3 / (150 * zoom) / 60
        inertia = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, abs(speed) > 0.02 else { timer.invalidate(); return }
                self.longitude += speed
                speed *= 0.92
                self.apply()
            }
        }
    }

    func stopRotation() { inertia?.invalidate(); dragStart = nil }

    func reset(animated: Bool) {
        stopRotation()
        idleAfter = Date().addingTimeInterval(3)
        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 0.35 : 0
        latitude = Self.initialLatitude
        longitude = Self.initialLongitude
        apply()
        SCNTransaction.commit()
    }

    func fly(toLatitude lat: Double, longitude lon: Double, animated: Bool) {
        stopRotation()
        idleAfter = Date().addingTimeInterval(3)
        let targetLat = max(-75, min(75, lat))
        let targetLon = TravelMapScale.wrappedLongitude(-lon - longitude) + longitude
        guard animated else {
            latitude = targetLat
            longitude = targetLon
            apply()
            return
        }
        let start = ProcessInfo.processInfo.systemUptime
        let fromLat = latitude, fromLon = longitude
        inertia = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { timer.invalidate(); return }
                let time = min(1, (ProcessInfo.processInfo.systemUptime - start) / 0.34)
                let progress = time * time * (3 - 2 * time)
                self.latitude = fromLat + (targetLat - fromLat) * progress
                self.longitude = fromLon + (targetLon - fromLon) * progress
                self.apply()
                if time == 1 { timer.invalidate() }
            }
        }
    }

    private func apply() {
        let yaw = simd_quatf(angle: Float(longitude * .pi / 180), axis: SIMD3(0, 1, 0))
        let pitch = simd_quatf(angle: Float(latitude * .pi / 180), axis: SIMD3(1, 0, 0))
        globe.simdOrientation = pitch * yaw
        cameraNode.position = SCNVector3(0, 0, 7)
        updateVisibility()
    }

    private func updateVisibility() {
        let rotation = globe.simdOrientation
        let halfHeight = Float(1.08 / zoom)
        let halfWidth = halfHeight * viewportAspect
        let reveal = TravelMapScale.tagReveal(at: zoom, reduceMotion: reduceMotion)
        let scale = Float(TravelMapScale.tagScale(at: zoom, reveal: reveal))
        let anchors = officialTags.childNodes
        officialClusterMembers.removeAll(keepingCapacity: true)
        officialHitTargets.removeAll(keepingCapacity: true)
        let visibleTags = anchors.enumerated().compactMap { index, node -> (Int, SIMD2<Float>)? in
            let point = rotation.act(node.simdPosition)
            node.isHidden = point.z <= 0.12
            let dot = node.childNodes[0]
            let tag = node.childNodes[1]
            let cluster = node.childNodes[2]
            dot.opacity = 1 - reveal
            dot.simdScale = SIMD3(repeating: Float(1 / zoom))
            dot.categoryBitMask = reveal < 0.5 ? 2 : 1
            tag.opacity = reveal
            tag.simdScale = SIMD3(repeating: scale)
            tag.isHidden = true
            cluster.opacity = reveal
            cluster.simdScale = SIMD3(repeating: scale)
            cluster.isHidden = true
            guard !node.isHidden, abs(point.x) <= halfWidth, abs(point.y) <= halfHeight else { return nil }
            if reveal < 0.5 { officialHitTargets.append(dot) }
            return (index, SIMD2(point.x, point.y))
        }
        let regionalScale = Float(1 / zoom)
        let tagGroups = TravelMapScale.tagGroups(for: visibleTags.map(\.1),
                                                width: 0.17 * regionalScale, height: 0.29 * regionalScale)
        for group in tagGroups {
            guard let first = group.first else { continue }
            let anchor = anchors[visibleTags[first].0]
            if group.count == 1 {
                let tag = anchor.childNodes[1]
                tag.isHidden = false
                let face = tag.childNodes[0]
                face.categoryBitMask = reveal >= 0.5 ? 2 : 1
                if reveal >= 0.5 { officialHitTargets.append(face) }
            } else {
                let cluster = anchor.childNodes[2]
                if clusterImages[group.count] == nil {
                    clusterImages[group.count] = Self.badge(color: UIColor(red: 1, green: 0.79, blue: 0.29, alpha: 1),
                                                            count: group.count)
                }
                if let image = clusterImages[group.count],
                   cluster.geometry?.firstMaterial?.diffuse.contents as? UIImage !== image {
                    cluster.geometry?.firstMaterial = Self.flatMaterial(image)
                }
                cluster.isHidden = false
                cluster.categoryBitMask = reveal >= 0.5 ? 2 : 1
                if let name = cluster.name {
                    officialClusterMembers[name] = group.map { officialIDs[visibleTags[$0].0] }
                }
                if reveal >= 0.5 { officialHitTargets.append(cluster) }
            }
        }
        var focus: SCNNode?
        var closestDepth: Float = 0.12
        for node in pins.childNodes {
            let depth = rotation.act(node.simdPosition).z
            node.isHidden = depth <= 0.12
            node.childNodes.first?.isHidden = true
            guard !node.isHidden else { continue }
            if let highlightedID {
                if let name = node.name, badgeMembers[name]?.contains(highlightedID) == true { focus = node }
            } else if depth > closestDepth {
                closestDepth = depth
                focus = node
            }
        }
        focus?.childNodes.first?.isHidden = false
    }

    /// SceneKit maps the texture's centre (longitude 0) to +Z on an unrotated sphere.
    static func position(latitude: Double, longitude: Double, radius: Double) -> SCNVector3 {
        let lat = latitude * .pi / 180, lon = longitude * .pi / 180
        return SCNVector3(Float(radius * cos(lat) * sin(lon)), Float(radius * sin(lat)), Float(radius * cos(lat) * cos(lon)))
    }
}

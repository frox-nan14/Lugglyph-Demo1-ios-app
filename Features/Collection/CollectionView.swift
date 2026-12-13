import SwiftUI
import SwiftData
import UIKit

struct TravelTagView: View {
    static let aspectRatio = 1058.0 / 1499.0
    let artwork: TagArtwork
    let destination: String

    var body: some View {
        Image(artwork.assetName)
            .resizable()
            .aspectRatio(Self.aspectRatio, contentMode: .fit)
            .accessibilityLabel("Travel tag, \(destination)")
    }
}

struct TravelTagCutout: View {
    let artwork: TagArtwork
    var solidFill: Color? = nil

    var body: some View {
        if let solidFill {
            solidFill.mask { stencil }
        } else if artwork.silhouette == artwork {
            face
        } else {
            face.mask { stencil }
        }
    }

    private var face: TravelTagView {
        TravelTagView(artwork: artwork, destination: artwork.city.name)
    }

    private var stencil: TravelTagView {
        TravelTagView(artwork: artwork.silhouette, destination: artwork.city.name)
    }
}

private struct TagProBadge: View {
    var body: some View {
        Text("Pro")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Lugglyph.Palette.nightInk)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Lugglyph.Palette.butterYellow, in: Capsule())
    }
}

private extension View {
    func tagProBadge(for artwork: TagArtwork) -> some View {
        overlay(alignment: .topTrailing) {
            if artwork.isPro { TagProBadge().accessibilityHidden(true).allowsHitTesting(false) }
        }
    }
}

private struct TagUnavailableView: View {
    var body: some View {
        ContentUnavailableView("Travel Tag Unavailable", systemImage: "ticket",
                               description: Text("No official artwork is available for this tag."))
    }
}

struct CollectionView: View {
    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @Environment(\.locale) private var locale
    @Query(sort: \TravelTag.earnedAt, order: .reverse) private var savedTags: [TravelTag]
    @Query private var trips: [Trip]
    @Environment(\.dynamicTypeSize) private var size
    @State private var selectedYear = "all"

    private var tags: [TravelTag] { TravelTag.collected(in: savedTags) }
    private var yearsByCity: [String: Set<String>] {
        var result: [String: Set<String>] = [:]
        for trip in trips {
            guard let city = trip.visitedTagCity else { continue }
            result[city.code, default: []].insert(String(Calendar.current.component(.year, from: trip.endDate)))
        }
        return result
    }
    private var years: [String] {
        let byCity = yearsByCity
        return Set(tags.compactMap { $0.availableArtwork?.city.code }.flatMap { byCity[$0] ?? [] }).sorted(by: >)
    }
    private var tagsByCity: [String: TravelTag] {
        Dictionary(uniqueKeysWithValues: tags.compactMap { tag in
            tag.availableArtwork.map { ($0.city.code, tag) }
        })
    }

    private var shownArtwork: [TagArtwork] {
        let artwork = TagArtwork.library(personal: router.showsMyTags, collected: tags.compactMap(\.availableArtwork))
        guard router.showsMyTags, years.contains(selectedYear) else { return artwork }
        let byCity = yearsByCity
        return artwork.filter { byCity[$0.city.code]?.contains(selectedYear) == true }
    }

    @ViewBuilder
    private var collectedCount: some View {
        if !tags.isEmpty {
            Text("\(tags.count) \(tags.count == 1 ? "Tag" : "Tags")")
                .font(Lugglyph.Typeface.supporting)
                .foregroundStyle(Lugglyph.Palette.nightInk)
                .padding(.horizontal, Lugglyph.Spacing.sm)
                .padding(.vertical, Lugglyph.Spacing.xs)
                .background(Lugglyph.Palette.paperCream, in: Capsule())
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.lg) {
                RootHeader(title: "Collection", subtitle: "Discover official tags and collect them as you travel.") {
                    if !size.isAccessibilitySize { collectedCount }
                }
                if size.isAccessibilitySize { collectedCount }
                @Bindable var router = router
                let chinese = locale.language.languageCode?.identifier == "zh"
                if size.isAccessibilitySize {
                    libraryPicker(chinese, selection: $router.showsMyTags).pickerStyle(.menu)
                } else {
                    libraryPicker(chinese, selection: $router.showsMyTags).pickerStyle(.segmented)
                }
                if tags.isEmpty {
                    EmptyStateView(artwork: "lugglyph_suitcase", title: "No travel tags yet",
                                   message: "After you arrive, check in from your trip to collect a luggage tag where official artwork is available.",
                                   actionTitle: "Go to Trips",
                                   action: {
                        router.tab = .trips
                        router.tripsPath = []
                    })
                    .padding(.top, Lugglyph.Spacing.sm)
                }
                if router.showsMyTags && years.count > 1 {
                    Picker("Filter tags by year", selection: $selectedYear) {
                        Text("All").tag("all")
                        ForEach(years, id: \.self) { year in Text(year).tag(year) }
                    }
                    .pickerStyle(.menu)
                    .tint(Lugglyph.Palette.butterYellow)
                }
                if !router.showsMyTags || !tags.isEmpty {
                    Text(router.showsMyTags ? "Collected Tags" : "Official Tags")
                        .font(Lugglyph.Typeface.section).accessibilityAddTraits(.isHeader)
                    tagGrid
                }
            }
            .padding(.horizontal, Lugglyph.Spacing.xl)
            .padding(.top, Lugglyph.Spacing.md)
            .padding(.bottom, Lugglyph.Spacing.xl)
        }
        .lugglyphScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private var tagGrid: some View {
        let owned = tagsByCity
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 13), count: size.isAccessibilitySize ? 1 : 2),
                         spacing: Lugglyph.Spacing.md) {
            ForEach(shownArtwork) { artwork in
                let tag = owned[artwork.city.code]
                let locked = artwork.isLocked(isProMember: pro.isPro)
                let collected = tag?.availableArtwork == artwork
                Button {
                    if locked { router.sheet = .paywall }
                    else { router.push(.catalogTag(artwork, tag?.id)) }
                } label: {
                    VStack(spacing: 4) {
                        TravelTagCutout(artwork: artwork)
                            .saturation(!collected || locked ? 0 : 1)
                            .opacity(!collected || locked ? 0.62 : 1)
                            .tagProBadge(for: artwork)
                        Text(artwork.city.name)
                            .font(Lugglyph.Typeface.supporting)
                        if artwork.city.artworkOptions.count > 1 {
                            Text(artwork.themeTitle)
                                .font(Lugglyph.Typeface.label)
                                .foregroundStyle(Lugglyph.Palette.textSecondary)
                        }
                    }
                    .frame(maxWidth: 186)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("\(artwork.city.name), \(artwork.themeTitle)\(artwork.isPro ? ", Pro" : ""), \(locked ? "locked" : collected ? "collected" : "not collected")")
            }
        }
    }

    private func libraryPicker(_ chinese: Bool, selection: Binding<Bool>) -> some View {
        Picker("Tag library", selection: selection) {
            Text(chinese ? "全部行李牌" : "All Tags").tag(false)
            Text(chinese ? "我的行李牌" : "My Tags").tag(true)
        }
    }

}

struct StatsStrip: View {
    let stats: TravelStats

    var body: some View {
        HStack(spacing: 0) {
            cell(stats.countriesVisited, "Countries")
            cell(stats.citiesVisited, "Cities")
            cell(stats.completedCount, "Trips")
            cell(stats.daysTravelled, "Days")
        }
        .paperCard(padding: Lugglyph.Spacing.md)
    }

    private func cell(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)").font(Lugglyph.Typeface.section).monospacedDigit()
            Text(label).font(Lugglyph.Typeface.label).opacity(0.65)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: Tag detail

struct TagDetailView: View {
    let tagID: UUID?

    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @Environment(\.lugglyphReduceMotion) private var reduceMotion
    @Query private var tags: [TravelTag]
    @Query private var trips: [Trip]
    @State private var showsBack = false
    @State private var showsVisitHistory = false
    @State private var preview: TagArtwork?

    init(tagID: UUID?, preview: TagArtwork? = nil) {
        self.tagID = tagID
        _preview = State(initialValue: preview)
        let lookupID = tagID ?? UUID()
        _tags = Query(filter: #Predicate<TravelTag> { $0.id == lookupID })
    }

    var body: some View {
        ScrollView {
            let tag = tags.first
            if let artwork = preview ?? tag?.availableArtwork {
                let locked = artwork.isLocked(isProMember: pro.isPro)
                VStack(spacing: Lugglyph.Spacing.xl) {
                    tagFaces(artwork)
                        .saturation(locked || (tag == nil && !showsBack) ? 0 : 1)
                        .tagProBadge(for: artwork)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(artwork.isPro ? "Pro artwork" : "")
                        .padding(.top, Lugglyph.Spacing.xl)
                    if locked {
                        Button("Unlock with Pro") { router.sheet = .paywall }
                            .buttonStyle(LugglyphButtonStyle())
                    } else if tag == nil {
                        Text("Check in when you arrive to collect this tag.")
                            .font(Lugglyph.Typeface.body)
                            .multilineTextAlignment(.center)
                    }
                    Button(showsBack ? "Show Official Artwork" : "Show City Details",
                           systemImage: "arrow.triangle.2.circlepath", action: flip)
                        .buttonStyle(LugglyphButtonStyle(kind: .quiet))

                    if let tag {
                        let count = Trip.visits(to: artwork.city, in: trips).count
                        Button(count == 1 ? "1 visit" : "\(count) visits", systemImage: "calendar") {
                            showsVisitHistory = true
                        }
                        .buttonStyle(LugglyphButtonStyle(kind: .quiet))
                        .accessibilityHint("Open visit history")
                        if !locked, artwork == tag.availableArtwork {
                            Button { router.sheet = .exportTag(tag.id) } label: {
                                Label("Share", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(LugglyphButtonStyle())
                            Button { router.sheet = .exportTag(tag.id) } label: {
                                Label("Export Image", systemImage: "square.and.arrow.down")
                            }
                            .buttonStyle(LugglyphButtonStyle(kind: .quiet))
                        }
                        if tag.officialArtworkOptions.count > 1 {
                            Button { router.sheet = .selectTagArtwork(tag.id) } label: {
                                Label("Choose Official Artwork", systemImage: "photo.on.rectangle")
                            }
                            .buttonStyle(LugglyphButtonStyle(kind: .quiet))
                        }
                    }
                }
                .padding(.horizontal, Lugglyph.Spacing.xl)
            } else {
                TagUnavailableView()
            }
        }
        .lugglyphScreen()
        .navigationTitle("Travel Tag")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onChange(of: tags.first?.artworkRaw) { _, _ in preview = nil }
        .sheet(isPresented: $showsVisitHistory) {
            if let city = tags.first?.availableArtwork?.city {
                NavigationStack {
                    visitHistory(for: city)
                        .navigationTitle("Visit History")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Done") { showsVisitHistory = false }
                            }
                        }
                }
            }
        }
    }

    private func visitHistory(for city: TagCity) -> some View {
        let visits = Trip.visits(to: city, in: trips)
        return ScrollView {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
                Text(city.name).font(Lugglyph.Typeface.section).accessibilityAddTraits(.isHeader)
                Text(visits.count == 1 ? "1 visit" : "\(visits.count) visits")
                    .font(Lugglyph.Typeface.supporting)
                ForEach(visits.reversed()) { trip in
                    Button {
                        showsVisitHistory = false
                        router.push(.tripDetail(trip.id))
                    } label: {
                        VStack(alignment: .leading) {
                            Text(trip.title).font(Lugglyph.Typeface.bodyStrong)
                            Text((trip.visitDate ?? trip.startDate).formatted(date: .abbreviated, time: .omitted))
                                .font(Lugglyph.Typeface.supporting)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(LugglyphButtonStyle(kind: .quiet))
                }
            }
            .padding(Lugglyph.Spacing.xl)
        }
        .lugglyphScreen()
    }

    private func flip() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.5)) {
            showsBack.toggle()
        }
    }

    private func tagFaces(_ artwork: TagArtwork) -> some View {
        let city = artwork.city
        let angle = showsBack ? 180.0 : 0.0
        return GeometryReader { geometry in
            ZStack {
                TravelTagCutout(artwork: artwork)
                    .modifier(TagFaceRotation(angle: reduceMotion ? 0 : angle))
                    .opacity(reduceMotion && showsBack ? 0 : 1)
                    .accessibilityHidden(showsBack)
                    .allowsHitTesting(!showsBack)
                    .onTapGesture(perform: flip)
                ZStack {
                    TravelTagCutout(artwork: artwork, solidFill: Color(hex: artwork.facePaperRGB))
                        .accessibilityHidden(true)
                    ViewThatFits(in: .vertical) {
                        cityGuide(city)
                            .fixedSize(horizontal: false, vertical: true)
                        scrollableCityGuide(city)
                    }
                    .foregroundStyle(artwork.usesLightBackInk ? Color.white : Color.black)
                    .padding(.horizontal, geometry.size.width * 0.105)
                    .padding(.top, geometry.size.height * 0.18)
                    .padding(.bottom, geometry.size.height * 0.065)
                }
                .modifier(TagFaceRotation(angle: reduceMotion ? 0 : angle - 180))
                .opacity(reduceMotion && !showsBack ? 0 : 1)
                .accessibilityHidden(!showsBack)
                .allowsHitTesting(showsBack)
            }
        }
        .aspectRatio(TravelTagView.aspectRatio, contentMode: .fit)
        .frame(maxWidth: 290)
        .shadow(color: .black.opacity(0.4), radius: 18, y: 14)
    }

    private enum GuideSection: CaseIterable {
        case header, introduction, landmarks, food, season, country, timeZone, seal
    }

    @ViewBuilder
    private func scrollableCityGuide(_ city: TagCity) -> some View {
        let guide = ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(GuideSection.allCases, id: \.self) { section in
                    guideContent(city, section: section)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        if #available(iOS 18, *) {
            TagGuidePager(guide: guide)
        } else {
            VStack(spacing: 0) {
                guide
                TagGuideScrollLabel(atEnd: false)
            }
        }
    }

    private func cityGuide(_ city: TagCity) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            guideContent(city, section: .header)
            dashedRule
            guideContent(city, section: .introduction)
            guideContent(city, section: .landmarks)
            HStack(alignment: .top, spacing: 10) {
                guideContent(city, section: .food)
                guideContent(city, section: .country)
            }
            HStack(alignment: .top, spacing: 10) {
                guideContent(city, section: .season)
                guideContent(city, section: .timeZone)
            }
            dashedRule
            guideContent(city, section: .seal)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func guideContent(_ city: TagCity, section: GuideSection) -> some View {
        switch section {
        case .header:
            VStack(alignment: .leading, spacing: 0) {
                Text(city.name).font(Lugglyph.Typeface.script(23)).accessibilityAddTraits(.isHeader)
                Text("\(city.code) / FIELD NOTES")
                    .font(.system(.caption2, design: .monospaced, weight: .bold))
                    .tracking(1)
            }
        case .introduction:
            Text(city.introduction).font(.caption)
        case .landmarks:
            fact("Landmarks", city.landmarks, symbol: "building.columns")
        case .food:
            fact("Local food", city.food, symbol: "fork.knife")
        case .season:
            fact("When to go", city.season, symbol: "sun.max")
        case .country:
            fact("Country", city.country, symbol: "mappin")
        case .timeZone:
            fact("Time zone", TimeZone(identifier: city.zone)?.localizedName(for: .generic, locale: .current) ?? city.zone, symbol: "clock")
        case .seal:
            Label {
                Text("Lugglyph · \(city.latitude.formatted(.number.precision(.fractionLength(2))))°, \(city.longitude.formatted(.number.precision(.fractionLength(2))))°")
            } icon: {
                Image(systemName: "seal")
            }
            .font(.system(.caption2, design: .monospaced, weight: .semibold))
        }
    }

    private var dashedRule: some View {
        Line()
            .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .opacity(0.45)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            }
        }
    }

    private func fact(_ title: String, _ value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: symbol).font(.caption2.weight(.semibold))
            Text(value).font(.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct TagGuideScrollLabel: View {
    let atEnd: Bool

    var body: some View {
        Label(atEnd ? "Back to top" : "Scroll for more", systemImage: atEnd ? "arrow.up" : "arrow.down")
            .font(.caption2.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
    }
}

@available(iOS 18, *)
private struct TagGuidePager<Guide: View>: View {
    let guide: Guide
    @State private var position = ScrollPosition()
    @State private var viewport = CGRect.zero
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        let end = max(0, contentHeight - viewport.height)
        let atEnd = viewport.minY >= end - 1
        VStack(spacing: 0) {
            guide
                .scrollPosition($position)
                .onScrollGeometryChange(for: CGRect.self) { geometry in
                    geometry.visibleRect
                } action: { _, value in
                    viewport = value
                }
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    geometry.contentSize.height
                } action: { _, value in
                    contentHeight = value
                }
            Button {
                position.scrollTo(y: atEnd ? 0 : min(end, max(0, viewport.minY) + viewport.height * 0.78))
            } label: {
                TagGuideScrollLabel(atEnd: atEnd)
            }
            .buttonStyle(.plain)
        }
    }
}

private struct TagFaceRotation: AnimatableModifier {
    var angle: Double
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0))
            .opacity(abs(angle) < 90 ? 1 : 0)
    }
}

struct TagArtworkSheet: View {
    let tagID: UUID

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toasts
    @Environment(ProStore.self) private var pro
    @Query private var tags: [TravelTag]
    @State private var selectedArtwork: TagArtwork?
    @State private var showsPaywall = false

    init(tagID: UUID) {
        self.tagID = tagID
        _tags = Query(filter: #Predicate<TravelTag> { $0.id == tagID })
    }

    var body: some View {
        ScrollView {
        VStack(spacing: Lugglyph.Spacing.xl) {
            Text("Choose Official Artwork")
                .font(Lugglyph.Typeface.section)
                .foregroundStyle(Lugglyph.Palette.paperCream)
            if let tag = tags.first, let current = tag.availableArtwork {
                let options = tag.officialArtworkOptions
                let selection = selectedArtwork.flatMap { options.contains($0) ? $0 : nil } ?? current
                TravelTagView(artwork: selection, destination: selection.city.name)
                    .saturation(selection.isLocked(isProMember: pro.isPro) ? 0 : 1)
                    .frame(maxWidth: 150)
                    .tagProBadge(for: selection)
                if options.count > 1 {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 62), spacing: Lugglyph.Spacing.xs)], spacing: Lugglyph.Spacing.xs) {
                        ForEach(options) { artwork in
                            let isOn = selection == artwork
                            let locked = artwork.isLocked(isProMember: pro.isPro)
                            Button {
                                if locked { showsPaywall = true }
                                else { withAnimation(Lugglyph.Motion.snappy) { selectedArtwork = artwork } }
                            } label: {
                                VStack(spacing: 5) {
                                    Image(artwork.assetName)
                                        .resizable()
                                        .aspectRatio(1058.0 / 1499.0, contentMode: .fit)
                                        .frame(width: 48)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .saturation(locked ? 0 : 1)
                                        .tagProBadge(for: artwork)
                                    Text(artwork.themeTitle)
                                        .font(Lugglyph.Typeface.label)
                                        .foregroundStyle(Lugglyph.Palette.paperCream)
                                }
                                .padding(5)
                                .frame(maxWidth: .infinity)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Lugglyph.Palette.paperCream, lineWidth: isOn ? 2 : 0)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(locked ? "\(artwork.themeTitle), Pro, locked" : artwork.isPro ? "\(artwork.themeTitle), Pro" : artwork.themeTitle)
                            .accessibilityAddTraits(isOn ? [.isSelected] : [])
                        }
                    }
                    Button("Apply Artwork") {
                        guard !selection.isLocked(isProMember: pro.isPro) else {
                            showsPaywall = true
                            return
                        }
                        let previous = tag.artworkRaw
                        tag.artwork = selection
                        do {
                            try context.save()
                            dismiss()
                        } catch {
                            tag.artworkRaw = previous
                            toasts.show("Couldn’t save the artwork", systemImage: "exclamationmark.triangle.fill")
                        }
                    }
                    .buttonStyle(LugglyphButtonStyle())
                }
            } else {
                TagUnavailableView()
            }
            Button("Done") { dismiss() }.buttonStyle(LugglyphButtonStyle())
        }
        .padding(Lugglyph.Spacing.xl)
        .frame(maxWidth: .infinity)
        }
        .background(Lugglyph.Palette.nightInk)
        .presentationDetents([.medium, .large])
        .sheet(isPresented: $showsPaywall) { ProView() }
    }
}

private enum TagExportTemplate: String, CaseIterable, Identifiable {
    case tag, story
    var id: String { rawValue }
    var title: String { self == .tag ? "Tag" : "Story" }
}

struct TagExportSheet: View {
    let tagID: UUID

    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @Query private var tags: [TravelTag]
    @State private var template: TagExportTemplate = .tag
    @State private var exportURL: URL?
    @State private var failed = false

    init(tagID: UUID) {
        self.tagID = tagID
        _tags = Query(filter: #Predicate<TravelTag> { $0.id == tagID })
    }

    private var tag: TravelTag? { tags.first }
    private var trip: Trip? { tag?.trip }
    private var filename: String {
        let label = (tag?.availableArtwork?.city.name ?? "travel").lowercased()
            .replacingOccurrences(of: #"[^a-z0-9]+"#, with: "_", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        return "lugglyph_\(template.rawValue)_\(label).png"
    }

    var body: some View {
        VStack(spacing: Lugglyph.Spacing.md) {
            Text("Export Image").font(Lugglyph.Typeface.section).foregroundStyle(Lugglyph.Palette.paperCream)
            if let artwork = tag?.availableArtwork, !artwork.isLocked(isProMember: pro.isPro), let trip {
                exportControls(artwork: artwork, trip: trip)
            } else {
                TagUnavailableView()
            }
            Button("Done") { router.sheet = nil }
                .buttonStyle(LugglyphButtonStyle(kind: .quiet))
        }
        .padding(Lugglyph.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Lugglyph.Palette.nightInk)
        .presentationDetents([.large])
        .task(id: tag?.availableArtwork) { renderPNG() }
        .onChange(of: pro.isPro) { _, _ in renderPNG() }
    }

    @ViewBuilder
    private func exportControls(artwork: TagArtwork, trip: Trip) -> some View {
        HStack(spacing: Lugglyph.Spacing.xs) {
            ForEach(TagExportTemplate.allCases) { option in
                let locked = option == .story && !pro.isPro
                Button {
                    if locked { router.sheet = .paywall }
                    else { template = option; renderPNG() }
                } label: {
                    HStack(spacing: 5) {
                        Text(option.title)
                        if locked { Image(systemName: "crown.fill").font(.system(size: 10)) }
                    }
                    .font(Lugglyph.Typeface.supporting)
                    .foregroundStyle(template == option ? Lugglyph.Palette.nightInk : Lugglyph.Palette.paperCream)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(template == option ? Lugglyph.Palette.paperCream : Lugglyph.Palette.surfaceRaised, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        Group {
            if template == .tag {
                TravelTagView(artwork: artwork, destination: artwork.city.name).frame(width: 150)
            } else {
                VStack(spacing: 10) {
                    WordmarkView()
                    TravelTagView(artwork: artwork, destination: artwork.city.name).frame(width: 108)
                    Text(trip.title).font(Lugglyph.Typeface.bodyStrong)
                    Text("\(trip.startDate.formatted(.dateTime.month(.abbreviated).day())) – \(trip.endDate.formatted(.dateTime.month(.abbreviated).day()))")
                        .font(Lugglyph.Typeface.label)
                    Text("Every trip leaves a tag.").font(Lugglyph.Typeface.script(20))
                }
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .frame(width: 162, height: 288)
                .background(Lugglyph.Palette.nightInk)
            }
        }
        .padding(Lugglyph.Spacing.lg)
        .frame(maxWidth: .infinity)
        .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: 24))

        Text("PNG · \(pro.isPro ? "High resolution (4×)" : "Standard resolution (2×)") · \(template == .tag ? "transparent background" : "9:16 story")")
            .font(Lugglyph.Typeface.label)
            .foregroundStyle(Lugglyph.Palette.textSecondary)
            .multilineTextAlignment(.center)
        if !pro.isPro {
            Text("Lugglyph Pro adds high-resolution exports and the Story template.")
                .font(Lugglyph.Typeface.label)
                .foregroundStyle(Lugglyph.Palette.butterYellow)
                .multilineTextAlignment(.center)
        }
        if let exportURL {
            ShareLink(item: exportURL, preview: SharePreview(filename)) {
                Label("Save or Share Image", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(LugglyphButtonStyle())
        } else {
            Button("Prepare Image", action: renderPNG).buttonStyle(LugglyphButtonStyle())
        }
        if failed {
            Text("Couldn’t create the image. Try again.")
                .font(Lugglyph.Typeface.supporting)
                .foregroundStyle(Color(hex: 0xFF8A73))
        }
    }

    @MainActor
    private func renderPNG() {
        exportURL = nil
        failed = false
        guard let artwork = tag?.availableArtwork, !artwork.isLocked(isProMember: pro.isPro), let trip else { return }
        let view: AnyView
        let size: CGSize
        if template == .tag {
            view = AnyView(TravelTagView(artwork: artwork, destination: artwork.city.name).frame(width: 200))
            size = CGSize(width: 200, height: 284)
        } else {
            view = AnyView(
                VStack(spacing: 14) {
                    WordmarkView()
                    TravelTagView(artwork: artwork, destination: artwork.city.name).frame(width: 168)
                    Text(trip.title).font(Lugglyph.Typeface.bodyStrong)
                    Text("\(trip.startDate.formatted(.dateTime.month(.abbreviated).day())) – \(trip.endDate.formatted(.dateTime.month(.abbreviated).day()))")
                        .font(Lugglyph.Typeface.label)
                    Text("Every trip leaves a tag.").font(Lugglyph.Typeface.script(22))
                }
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .frame(width: 270, height: 480)
                .background(Lugglyph.Palette.nightInk)
            )
            size = CGSize(width: 270, height: 480)
        }
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = pro.isPro ? 4 : 2
        guard let data = renderer.uiImage?.pngData() else { failed = true; exportURL = nil; return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)_\(filename)")
        do {
            try data.write(to: url, options: .atomic)
            exportURL = url
            failed = false
        } catch {
            failed = true
            exportURL = nil
        }
    }
}

/// Full-screen celebration after completing a trip: the tag drops in and swings once.
struct TagCreatedView: View {
    let tag: TravelTag

    @Environment(\.dismiss) private var dismiss
    @Environment(\.lugglyphReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: Lugglyph.Spacing.xl) {
                    Spacer(minLength: 0)
                    if let artwork = tag.availableArtwork {
                        TravelTagView(artwork: artwork, destination: artwork.city.name)
                            .frame(maxWidth: 230)
                            .rotationEffect(.degrees(landed || reduceMotion ? 0 : -14), anchor: .top)
                            .offset(y: landed || reduceMotion ? 0 : -420)
                            .opacity(landed ? 1 : 0)
                            .shadow(color: .black.opacity(0.4), radius: 18, y: 14)
                        Text("Travel Tag Collected")
                            .font(Lugglyph.Typeface.handwritten)
                            .foregroundStyle(Lugglyph.Palette.paperCream)
                        Text("A new travel tag is in your collection.")
                            .font(Lugglyph.Typeface.body)
                            .foregroundStyle(Lugglyph.Palette.textSecondary)
                    } else {
                        TagUnavailableView()
                    }
                    Spacer(minLength: 0)
                    Button("Done") { dismiss() }.buttonStyle(LugglyphButtonStyle(kind: .accent))
                }
                .multilineTextAlignment(.center)
                .padding(Lugglyph.Spacing.xl)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
        .background(Lugglyph.Palette.nightInk.ignoresSafeArea())
        .onAppear { withAnimation(reduceMotion ? .easeOut(duration: 0.2) : Lugglyph.Motion.playful) { landed = true } }
        .sensoryFeedback(.success, trigger: landed)
    }
}

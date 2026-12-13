#if DEBUG
import SwiftUI

struct RegionConcept: View {
    enum Style: String {
        case a, b, c

        var name: String {
            switch self {
            case .a: "Continent chapters"
            case .b: "Quick filters"
            case .c: "Passport pages"
            }
        }
    }

    static var launchSelection: (style: Style, tab: LugglyphTab)? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flag = arguments.firstIndex(of: "--region-concept"),
              arguments.indices.contains(flag + 2),
              let style = Style(rawValue: arguments[flag + 1]),
              let tab = LugglyphTab(rawValue: arguments[flag + 2]),
              tab == .collection || tab == .globe else { return nil }
        return (style, tab)
    }

    let concept: Style
    @State private var tab: LugglyphTab
    @State private var region: TripRegion = .asia
    @State private var model = GlobeModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let regions: [TripRegion] = [.asia, .europe, .northAmerica]
    private let owned = Set([TagArtwork.tokyo.city.code])
    private typealias Palette = Lugglyph.Palette
    private typealias Face = Lugglyph.Typeface

    init(concept: Style, initialTab: LugglyphTab) {
        self.concept = concept
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if tab == .globe { globe }
                else { collection }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Picker("Concept screen", selection: $tab) {
                Label("Collection", systemImage: "ticket").tag(LugglyphTab.collection)
                Label("Globe", systemImage: "globe.americas").tag(LugglyphTab.globe)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Palette.nightInk)
        }
        .background(Palette.nightInk.ignoresSafeArea())
        .foregroundStyle(Palette.paperCream)
        .preferredColorScheme(.dark)
        .tint(Palette.butterYellow)
        .onChange(of: region, initial: true) { _, _ in focusRegion() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("CONCEPT \(concept.rawValue.uppercased())  /  \(concept.name.uppercased())")
                .font(Face.label)
                .tracking(1.8)
                .foregroundStyle(Palette.butterYellow)
            Text(tab == .globe ? "Travel Globe" : "Collection")
                .font(Face.display)
                .accessibilityAddTraits(.isHeader)
            Text(tab == .globe ? "Find your next place to check in." : "Nine destinations. One tag at a time.")
                .font(Face.supporting)
                .foregroundStyle(Palette.textSecondary)
        }
    }

    @ViewBuilder
    private var collection: some View {
        switch concept {
        case .a:
            ForEach(regions) { item in
                VStack(alignment: .leading, spacing: 8) {
                    progress(item)
                    tagStrip(cities(in: item), width: 45)
                }
                .padding(10)
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
            }
        case .b:
            regionPicker
            progress(region)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 12)], spacing: 12) {
                ForEach(cities(in: region), id: \.code) { city in
                    tag(city, width: 78)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        case .c:
            passport
            pageControls
        }
    }

    private var globe: some View {
        VStack(alignment: .leading, spacing: 12) {
            if concept == .b { regionPicker }
            GlobeSceneView(model: model) { _ in }
                .frame(height: concept == .c ? 190 : 230)
                .accessibilityLabel("Illustrated globe centered on \(region.title)")
            switch concept {
            case .a:
                Text("Chapters at a glance").font(Face.section).accessibilityAddTraits(.isHeader)
                ForEach(regions) { item in
                    Button { region = item } label: { progress(item) }
                        .buttonStyle(.plain)
                        .frame(minHeight: 44)
                }
            case .b:
                Text("Next stops · \(region.title)").font(Face.section).accessibilityAddTraits(.isHeader)
                tagStrip(cities(in: region).filter { !owned.contains($0.code) })
            case .c:
                passport
                pageControls
            }
        }
    }

    private var regionPicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(regions) { item in
                    Button { region = item } label: {
                        Text(item.title)
                            .font(Face.label)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .foregroundStyle(region == item ? Palette.ink : Palette.paperCream)
                            .background(region == item ? Palette.butterYellow : Palette.surfaceRaised, in: Capsule())
                    }
                    .buttonStyle(PressScale())
                    .accessibilityAddTraits(region == item ? [.isSelected] : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var passport: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("LUGGLYPH PASSPORT", systemImage: "book.closed")
                Spacer()
                Text("PAGE \(page + 1) / \(regions.count)").monospacedDigit()
            }
            .font(Face.label)
            .tracking(1)
            .foregroundStyle(Palette.warmBrown)
            Divider()
            Text(region.title).font(Face.handwritten)
            Text("\(count(region)) of \(cities(in: region).count) tags collected")
                .font(Face.supporting)
            tagStrip(cities(in: region), width: tab == .globe ? 44 : 49)
        }
        .padding(14)
        .foregroundStyle(Palette.ink)
        .background(Palette.cream2, in: RoundedRectangle(cornerRadius: 18))
    }

    private var page: Int { regions.firstIndex(of: region) ?? 0 }

    private var pageControls: some View {
        HStack {
            Button { region = regions[page - 1] } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .disabled(page == 0)
            .accessibilityLabel("Previous passport page")
            Spacer()
            Text("\(page + 1) / \(regions.count)").font(Face.supporting).monospacedDigit()
            Spacer()
            Button { region = regions[page + 1] } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .disabled(page == regions.count - 1)
            .accessibilityLabel("Next passport page")
        }
    }

    private func progress(_ item: TripRegion) -> some View {
        ProgressView(value: Double(count(item)), total: Double(cities(in: item).count)) {
            HStack {
                Text(item.title).font(Face.bodyStrong)
                Spacer()
                Text("\(count(item))/\(cities(in: item).count)").font(Face.label).monospacedDigit()
            }
        }
        .accessibilityValue("\(count(item)) of \(cities(in: item).count) collected")
    }

    private func cities(in item: TripRegion) -> [TagCity] { TagCity.all.filter { $0.continent == item } }
    private func count(_ item: TripRegion) -> Int { cities(in: item).filter { owned.contains($0.code) }.count }

    private func tagStrip(_ cities: [TagCity], width: CGFloat = 49) -> some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(cities, id: \.code) { tag($0, width: width) }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func tag(_ city: TagCity, width: CGFloat) -> some View {
        let collected = owned.contains(city.code)
        return VStack(spacing: 3) {
            TravelTagCutout(artwork: city.artwork)
                .saturation(collected ? 1 : 0)
                .frame(width: width)
                .accessibilityHidden(true)
            Text(city.code).font(Face.label).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(city.name), \(collected ? "collected" : "not collected")")
    }

    private func focusRegion() {
        guard let city = cities(in: region).first else { return }
        model.fly(toLatitude: city.latitude, longitude: city.longitude, animated: !reduceMotion)
    }
}
#endif

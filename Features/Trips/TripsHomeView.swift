import SwiftUI
import SwiftData

struct TripsHomeView: View {
    let transitionNamespace: Namespace.ID
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @AppStorage("tripsLayout") private var tripsLayout = "stack"
    @Query(sort: [
        SortDescriptor(\Trip.startDate, order: .reverse),
        SortDescriptor(\Trip.createdAt, order: .reverse)
    ]) private var trips: [Trip]
    @State private var filter: TripStatus?
    @State private var index = 0

    private var visibleTrips: [Trip] {
        guard let filter else { return trips }
        return trips.filter { $0.status() == filter }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x1B1B20), Lugglyph.Palette.nightInk],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .lugglyphPaper(0.32)
                .ignoresSafeArea()
            Group {
                if typeSize.isAccessibilitySize, tripsLayout != "grid" || trips.isEmpty {
                    ScrollView { homeContent }
                } else {
                    homeContent
                }
            }
            .padding(.horizontal, Lugglyph.Spacing.md)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: filter) { _, _ in index = 0 }
        .onChange(of: visibleTrips.count) { _, count in index = min(index, max(count - 1, 0)) }
    }

    private var homeContent: some View {
        VStack(spacing: 0) {
            header
                .padding(.bottom, Lugglyph.Spacing.sm)
            filters
                .padding(.bottom, Lugglyph.Spacing.xs)
            if trips.isEmpty {
                EmptyTrips(onCreate: openCreateTrip)
                    .frame(maxHeight: .infinity)
            } else {
                if visibleTrips.isEmpty {
                    FilteredTripsEmpty(filter: filter)
                        .frame(maxHeight: .infinity)
                } else if tripsLayout == "grid" {
                    grid
                } else {
                    stack
                }
            }
        }
    }

    @ViewBuilder private var filters: some View {
        if typeSize.isAccessibilitySize {
            Picker("Filter trips", selection: $filter) {
                Text("All").tag(nil as TripStatus?)
                ForEach(TripStatus.allCases) { Text($0.title).tag(Optional($0)) }
            }
            .pickerStyle(.menu)
            .tint(Lugglyph.Palette.paperCream)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            StatusFilter(selection: $filter).frame(height: 44)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.xxs) {
            HStack(spacing: Lugglyph.Spacing.xs) {
                WordmarkView(size: 30).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                Spacer(minLength: 0)
                if !trips.isEmpty {
                    Button {
                        tripsLayout = tripsLayout == "stack" ? "grid" : "stack"
                    } label: {
                        Image(systemName: tripsLayout == "stack" ? "square.grid.2x2" : "rectangle.stack")
                            .font(.system(size: 19, weight: .medium))
                            .foregroundStyle(Lugglyph.Palette.paperCream)
                            .frame(width: 44, height: 44)
                            .lugglyphGlass(in: Circle(), interactive: true)
                    }
                    .accessibilityLabel(tripsLayout == "stack" ? "Show trips as a grid" : "Show trips as a card stack")
                }
                Button { router.sheet = .paywall } label: {
                    Image(systemName: "crown")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(Lugglyph.Palette.paperCream)
                        .frame(width: 44, height: 44)
                        .lugglyphGlass(in: Circle(), interactive: true)
                }
                .accessibilityLabel("Lugglyph Pro")
            }
            let titles = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Lugglyph.Spacing.sm))
            titles {
                Text("Trips")
                    .font(Lugglyph.Typeface.section)
                    .foregroundStyle(Lugglyph.Palette.paperCream)
                    .accessibilityAddTraits(.isHeader)
                Text("Every trip leaves a tag.")
                    .font(Lugglyph.Typeface.supporting)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
            }
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var stack: some View {
        VStack(spacing: 0) {
            TripCardStack(trips: visibleTrips, index: $index, transitionNamespace: transitionNamespace) { trip in
                router.tripsPath.append(.tripDetail(trip.id))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            PageDots(count: visibleTrips.count, index: index) { index = $0 }
                .frame(height: 32)

            createTripAction
                .frame(height: 60)
        }
    }

    private var grid: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
                    Text("\(visibleTrips.count) \(visibleTrips.count == 1 ? "trip" : "trips")")
                        .font(Lugglyph.Typeface.label)
                        .tracking(1.2)
                        .foregroundStyle(Lugglyph.Palette.textSecondary)
                        .textCase(.uppercase)
                        .padding(.horizontal, 2)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: Lugglyph.Spacing.sm),
                                        GridItem(.flexible(), spacing: Lugglyph.Spacing.sm)],
                              spacing: Lugglyph.Spacing.sm) {
                        ForEach(visibleTrips) { trip in
                            Button {
                                router.tripsPath.append(.tripDetail(trip.id))
                            } label: {
                                CompactTripCard(trip: trip)
                            }
                            .buttonStyle(PressScale())
                            .accessibilityLabel("Open \(trip.title), \(trip.destinationName)")
                        }
                    }
                }
                .padding(.top, Lugglyph.Spacing.md)
                .padding(.bottom, Lugglyph.Spacing.md)
            }
            .scrollIndicators(.hidden)

            createTripAction
                .frame(height: 60)
        }
    }

    private var createTripAction: some View {
        Button(action: openCreateTrip) {
            Image(systemName: "plus")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .frame(width: 48, height: 48)
                .lugglyphGlass(in: Circle(), tint: Lugglyph.Palette.paperCream.opacity(0.22), interactive: true)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 60)
        .buttonStyle(.plain)
        .accessibilityLabel("Create trip")
    }

    private func openCreateTrip() {
        router.sheet = pro.canCreateTrip(existingCount: trips.count) ? .createTrip : .tripLimit
    }
}

/// Segmented filter. The same component serves Collection (Tags / Globe) and the globe filters.
struct StatusFilter: View {
    @Binding var selection: TripStatus?
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            segment("All", value: nil)
            ForEach(TripStatus.allCases) { segment($0.title, value: $0) }
        }
        .padding(4)
        .lugglyphGlass(in: Capsule())
    }

    private func segment(_ title: String, value: TripStatus?) -> some View {
        let isOn = selection == value
        return Button {
            withAnimation(Lugglyph.Motion.snappy) { selection = value }
        } label: {
            Text(title)
                .font(Lugglyph.Typeface.supporting)
                .fontWeight(isOn ? .semibold : .medium)
                .foregroundStyle(isOn ? Lugglyph.Palette.nightInk : Lugglyph.Palette.paperCream.opacity(0.8))
                .frame(maxWidth: .infinity, minHeight: 36)
                .background {
                    if isOn {
                        Capsule().fill(Lugglyph.Palette.paperCream)
                            .matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }
}

struct PageDots: View {
    let count: Int
    let index: Int
    var onSelect: (Int) -> Void
    @Environment(\.lugglyphReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                Button {
                    withAnimation(reduceMotion ? nil : Lugglyph.Motion.snappy) { onSelect(i) }
                } label: {
                    Circle()
                        .fill(i == index ? Lugglyph.Palette.paperCream : Lugglyph.Palette.textSecondary)
                        .frame(width: 6, height: 6)
                        .frame(width: 14, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show trip \(i + 1) of \(count)")
                .accessibilityAddTraits(i == index ? [.isSelected] : [])
            }
        }
    }
}

struct EmptyTrips: View {
    let onCreate: () -> Void

    var body: some View {
        VStack(spacing: Lugglyph.Spacing.md) {
            Image("lugglyph_polaroid")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 240, maxHeight: 220)
                .accessibilityHidden(true)
            Text("No trips yet")
                .font(Lugglyph.Typeface.section)
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .multilineTextAlignment(.center)
            Text("Plan a trip, save the moments, and check in after you arrive to collect official travel tags.")
                .font(Lugglyph.Typeface.body)
                .foregroundStyle(Lugglyph.Palette.textSecondary)
                .multilineTextAlignment(.center)
            Button(action: onCreate) { Label("Create Trip", systemImage: "plus") }
                .buttonStyle(LugglyphButtonStyle())
                .padding(.top, Lugglyph.Spacing.xs)
        }
        .frame(maxWidth: 360)
        .padding(.horizontal, Lugglyph.Spacing.sm)
    }
}

private struct FilteredTripsEmpty: View {
    let filter: TripStatus?

    private var copy: (title: String, message: String) {
        switch filter {
        case .planned:
            ("Nothing planned yet", "Trips that haven’t started appear here. Create one to start planning.")
        case .ongoing:
            ("No trips in progress", "While you’re traveling, the trip shows up here with today’s plans.")
        case .completed:
            ("No completed trips yet", "Mark a trip as completed to see it here.")
        case nil:
            ("No trips yet", "Plan a trip to start your collection.")
        }
    }

    var body: some View {
        VStack(spacing: Lugglyph.Spacing.md) {
            Image("lugglyph_polaroid")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 160, maxHeight: 160)
                .opacity(0.9)
                .accessibilityHidden(true)
            Text(copy.title)
                .font(Lugglyph.Typeface.section)
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .multilineTextAlignment(.center)
            Text(copy.message)
                .font(Lugglyph.Typeface.body)
                .foregroundStyle(Lugglyph.Palette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 290)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, Lugglyph.Spacing.xl)
    }
}

private struct CompactTripCard: View {
    let trip: Trip

    var body: some View {
        VStack(alignment: .leading, spacing: Lugglyph.Spacing.xs) {
            if let artwork = trip.albumBaseAssetName {
                Image(artwork)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
            }
            Text(trip.title)
                .font(Lugglyph.Typeface.bodyStrong)
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(trip.destinationName)
                .font(Lugglyph.Typeface.supporting)
                .foregroundStyle(Lugglyph.Palette.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Lugglyph.Spacing.sm)
        .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: Lugglyph.Radius.md, style: .continuous))
    }
}

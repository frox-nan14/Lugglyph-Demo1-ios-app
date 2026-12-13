import SwiftUI

extension CardTheme {
    var color: Color {
        switch self {
        case .skyBlue:      Lugglyph.Palette.skyBlue
        case .softPink:     Lugglyph.Palette.softPink
        case .travelGreen:  Lugglyph.Palette.travelGreen
        case .warmCoffee:   Lugglyph.Palette.warmCoffee
        case .butterYellow: Lugglyph.Palette.butterYellow
        }
    }
}

extension TripRegion {
    /// Paper colour of the painted base plate, used for the peeking rear cards
    /// and as the placeholder while the plate image decodes.
    var paperColor: Color {
        switch self {
        case .asia:          Color(red: 0.529, green: 0.710, blue: 0.847)
        case .europe:        Color(red: 0.925, green: 0.792, blue: 0.529)
        case .africa:        Color(red: 0.902, green: 0.690, blue: 0.467)
        case .northAmerica:  Color(red: 0.639, green: 0.753, blue: 0.639)
        case .southAmerica:  Color(red: 0.890, green: 0.647, blue: 0.647)
        case .oceania:       Color(red: 0.580, green: 0.773, blue: 0.753)
        case .antarctica:    Color(red: 0.702, green: 0.820, blue: 0.886)
        case .pacificOcean:  Color(red: 0.514, green: 0.698, blue: 0.851)
        case .atlanticOcean: Color(red: 0.580, green: 0.667, blue: 0.804)
        case .indianOcean:   Color(red: 0.576, green: 0.800, blue: 0.773)
        case .arcticOcean:   Color(red: 0.741, green: 0.835, blue: 0.851)
        case .southernOcean: Color(red: 0.557, green: 0.706, blue: 0.745)
        }
    }
}

/// Trip card built on a painted album base (continent or ocean).
///
/// The base plate is a raster painting that already carries the paper, the scene
/// and the region label. Everything the user writes stays live text on top:
/// status, trip title, dates, duration and destination.
struct TripCard: View {
    let trip: Trip
    /// 0 = front card. Rear cards are dimmed 14 % per level and show no text.
    var depth: Int = 0
    var showsArrow = true
    var onArrow: (() -> Void)?
    var arrowHint = false

    /// Plate artboard is 1200 x 1360 with a 24 px transparent margin.
    static let plateAspect: CGFloat = 1152.0 / 1312.0
    private static let plateBleed: CGFloat = 1200.0 / 1152.0

    private var dates: String { TripRules.cardDateRange(from: trip.startDate, to: trip.endDate) }
    private var duration: String { TripRules.dayCountLabel(trip.dayCount(), titleCase: true) }
    private var place: String { TripRules.cardPlace(destination: trip.destinationName, countryOrRegion: trip.countryOrRegion) }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let unit = w / 345          // design width of the approved card
            let radius = 27 * unit
            ZStack(alignment: .topLeading) {
                trip.region.paperColor
                if let artwork = trip.albumBaseAssetName {
                    Image(artwork)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: w * Self.plateBleed, height: proxy.size.height * Self.plateBleed)
                        .frame(width: w, height: proxy.size.height)
                        .accessibilityHidden(true)
                }

                if depth == 0 {
                    content(unit: unit)
                } else {
                    Color.black.opacity(0.14 * Double(depth))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
        .aspectRatio(Self.plateAspect, contentMode: .fit)
        .accessibilityElement(children: onArrow == nil ? .ignore : .contain)
        .accessibilityLabel("\(trip.title), \(dates), \(duration), \(place), \(trip.status().title)")
        .accessibilityAddTraits(showsArrow ? .isButton : [])
    }

    private func content(unit: CGFloat) -> some View {
        let ink = Lugglyph.Palette.inkOnCard
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                StatusBadge(status: trip.status())
            }
            .padding(.top, 23 * unit)

            Text(trip.title)
                .font(.custom("Poppins-SemiBold", size: 30 * unit, relativeTo: .title))
                .tracking(-0.4)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .padding(.top, 14 * unit)

            Text(dates)
                .font(.custom("Poppins-Medium", size: 13 * unit, relativeTo: .footnote))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.top, 3 * unit)

            Spacer(minLength: 0)

            HStack(spacing: 9 * unit) {
                metadata("calendar", duration, unit: unit)
                    .fixedSize(horizontal: true, vertical: false)

                Rectangle()
                    .fill(ink.opacity(0.25))
                    .frame(width: 1, height: 17 * unit)

                metadata("mappin.and.ellipse", place, unit: unit)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if showsArrow {
                    if let onArrow {
                        TripCardArrow(unit: unit, hint: arrowHint, action: onArrow)
                    } else {
                        TripCardArrow.face(unit: unit, offset: 0)
                            .background(Lugglyph.Palette.paperCream, in: Circle())
                    }
                }
            }
            .frame(minHeight: 40 * unit)
            .padding(.bottom, 10 * unit)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 23 * unit)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func metadata(_ icon: String, _ title: String, unit: CGFloat) -> some View {
        HStack(spacing: 5 * unit) {
            Image(systemName: icon)
                .font(.system(size: 14 * unit, weight: .medium))
                .fixedSize()
            Text(title)
                .font(.custom("Poppins-Medium", size: 13 * unit, relativeTo: .footnote))
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
}

private struct TripCardArrow: View {
    let unit: CGFloat
    let hint: Bool
    let action: () -> Void
    @Environment(\.lugglyphReduceMotion) private var reduceMotion
    @State private var offset: CGFloat = 0
    @State private var activating = false

    var body: some View {
        Button {
            guard !activating else { return }
            guard !reduceMotion else { action(); return }
            activating = true
            Task { @MainActor in
                withAnimation(.easeIn(duration: 0.1)) { offset = 36 * unit }
                try? await Task.sleep(for: .milliseconds(100))
                offset = -36 * unit
                withAnimation(.spring(response: 0.35, dampingFraction: 0.76)) { offset = 0 }
                action()
                activating = false
            }
        } label: {
            Self.face(unit: unit, offset: offset + (hint ? 4 * unit : 0))
        }
        .buttonStyle(ArrowPressStyle())
        .accessibilityLabel("Open trip")
    }

    static func face(unit: CGFloat, offset: CGFloat) -> some View {
        Image(systemName: "arrow.right")
            .font(.system(size: 15 * unit, weight: .semibold))
            .offset(x: offset)
            .frame(width: 40 * unit, height: 40 * unit)
            .clipped()
    }
}

private struct ArrowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ArrowPressBody(configuration: configuration)
    }

    private struct ArrowPressBody: View {
        let configuration: Configuration
        @Environment(\.lugglyphReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .foregroundStyle(Lugglyph.Palette.inkOnCard)
                .background {
                    Circle().fill(configuration.isPressed
                                  ? Lugglyph.Palette.paperCream.opacity(0.78) : Lugglyph.Palette.paperCream)
                        .paperGrain(0.45)
                        .clipShape(Circle())
                }
                .shadow(color: .black.opacity(configuration.isPressed ? 0.23 : 0.12),
                        radius: configuration.isPressed ? 2 : 4, y: configuration.isPressed ? 1 : 3)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.88 : 1)
                .animation(reduceMotion ? nil : Lugglyph.Motion.quick, value: configuration.isPressed)
                .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in pressed }
        }
    }
}

struct StatusBadge: View {
    let status: TripStatus

    var body: some View {
        Text(status.title)
            .font(.custom("Poppins-Medium", size: 12, relativeTo: .caption))
            .foregroundStyle(Lugglyph.Palette.inkOnCard)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Lugglyph.Palette.paperCream, in: Capsule())
    }
}

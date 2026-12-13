import SwiftUI

enum LugglyphTab: String, CaseIterable, Identifiable {
    case trips, globe, collection, settings
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var accent: Color {
        switch self {
        case .trips: Lugglyph.Palette.skyBlue
        case .globe: Color(hex: 0xC9B5F2)
        case .collection: Lugglyph.Palette.softPink
        case .settings: Lugglyph.Palette.travelGreen
        }
    }

    /// Asset names: lugglyph_icon_tab_<name> and lugglyph_icon_tab_<name>_selected (template SVGs).
    func icon(selected: Bool) -> String {
        "lugglyph_icon_tab_\(rawValue)" + (selected ? "_selected" : "")
    }

    func glyph(selected: Bool) -> Image {
        self == .globe ? Image(systemName: "globe.americas.fill") : Image(icon(selected: selected))
    }
}

struct LugglyphTabBar: View {
    @Binding var selection: LugglyphTab
    var onReselect: ((LugglyphTab) -> Void)?

    @Environment(\.lugglyphReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @GestureState private var fingerX: CGFloat?
    @State private var preview: LugglyphTab?

    private let tabs = LugglyphTab.allCases
    private let inset: CGFloat = 6

    var body: some View {
        bar
            .padding(.horizontal, Lugglyph.Spacing.md)
            .sensoryFeedback(.selection, trigger: preview ?? selection)
    }

    private var bar: some View {
        GeometryReader { geometry in
            let width = max(1, (geometry.size.width - 2 * inset) / CGFloat(tabs.count))
            let first = inset + width / 2
            let last = first + CGFloat(tabs.count - 1) * width
            let center = first + CGFloat(visualIndex(of: selection)) * width
            ZStack {
                Capsule()
                    .fill(.clear)
                    .lugglyphGlass(in: Capsule(), tint: Lugglyph.Palette.paperCream.opacity(0.16))
                    .frame(width: width, height: geometry.size.height - 2 * inset)
                    .position(x: fingerX.map { min(last, max(first, $0)) } ?? center, y: geometry.size.height / 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                HStack(spacing: 0) {
                    ForEach(tabs) { item($0) }
                }
                .padding(inset)
            }
            .contentShape(Capsule())
            .simultaneousGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("tab-scrub"))
                    .updating($fingerX) { value, state, _ in
                        if isHorizontalDrag(value) { state = value.location.x }
                    }
                    .onChanged { value in
                        if isHorizontalDrag(value) { preview = tab(at: value.location.x, width: width) }
                    }
                    .onEnded { value in
                        if isHorizontalDrag(value) {
                            choose(tab(at: value.location.x, width: width), reselect: false)
                        } else {
                            preview = nil
                        }
                    }
            )
            .onChange(of: fingerX == nil) { _, ended in
                if ended { preview = nil }
            }
            .animation(reduceMotion || fingerX != nil ? nil : Lugglyph.Motion.snappy, value: fingerX == nil)
            .coordinateSpace(name: "tab-scrub")
        }
        .frame(height: Lugglyph.Size.tabBarHeight)
        .lugglyphGlass(in: Capsule())
        .accessibilityElement(children: .contain)
    }

    private func item(_ tab: LugglyphTab) -> some View {
        let isOn = tab == (preview ?? selection)
        return Button {
            guard fingerX == nil, preview == nil else { return }
            choose(tab, reselect: true)
        } label: {
            VStack(spacing: 2) {
                tab.glyph(selected: isOn)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                    .foregroundStyle(isOn ? Lugglyph.Palette.butterYellow : tab.accent)
                Text(tab.title)
                    .font(.custom(isOn ? "Poppins-SemiBold" : "Poppins-Medium", size: 11, relativeTo: .caption2))
                    .lineLimit(1)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(isOn ? Lugglyph.Palette.butterYellow : Lugglyph.Palette.paperCream)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Capsule())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(tab.title)
        .accessibilityShowsLargeContentViewer { Label { Text(tab.title) } icon: { tab.glyph(selected: isOn) } }
        .accessibilityAddTraits(tab == selection ? [.isSelected] : [])
    }

    private func isHorizontalDrag(_ value: DragGesture.Value) -> Bool {
        abs(value.translation.width) >= 5 && abs(value.translation.width) > abs(value.translation.height)
    }

    private func visualIndex(of tab: LugglyphTab) -> Int {
        let index = tabs.firstIndex(of: tab) ?? 0
        return layoutDirection == .rightToLeft ? tabs.count - 1 - index : index
    }

    private func tab(at x: CGFloat, width: CGFloat) -> LugglyphTab {
        let visual = min(tabs.count - 1, max(0, Int((x - inset) / width)))
        return tabs[layoutDirection == .rightToLeft ? tabs.count - 1 - visual : visual]
    }

    private func choose(_ tab: LugglyphTab, reselect: Bool) {
        withAnimation(reduceMotion ? nil : Lugglyph.Motion.snappy) {
            preview = nil
            if tab != selection {
                selection = tab
            } else if reselect {
                onReselect?(tab)
            }
        }
    }
}

struct PressScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(Lugglyph.Motion.quick, value: configuration.isPressed)
    }
}

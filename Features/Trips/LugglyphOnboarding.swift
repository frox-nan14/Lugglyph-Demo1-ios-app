import SwiftUI

struct LugglyphOnboarding: View {
    let onFinish: () -> Void

    @Environment(\.lugglyphReduceMotion) private var reduceMotion
    @State private var index = 0

    private let pages = [
        ("Welcome to Lugglyph", "Every trip leaves a tag.", "lugglyph_suitcase"),
        ("Plan, Record, Collect", "Plan your days, save the memories, and check in to collect a tag where available.", "lugglyph_polaroid"),
        ("Your Travel Journal", "See your journeys on the Travel Globe and revisit the places in your collection.", "lugglyph_globe_asia")
    ]

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: Lugglyph.Spacing.lg) {
                    if index == 0 {
                        WordmarkView(size: 50).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    } else {
                        artwork
                    }
                    Text(pages[index].0)
                        .font(Lugglyph.Typeface.display)
                        .accessibilityAddTraits(.isHeader)
                    Text(pages[index].1)
                        .font(Lugglyph.Typeface.body)
                        .foregroundStyle(Lugglyph.Palette.textSecondary)
                        .frame(maxWidth: 420)
                    if index == 0 { artwork }
                    PageDots(count: pages.count, index: index, onSelect: navigate)
                    Button(index == pages.count - 1 ? "Start Lugglyph" : "Continue") {
                        if index == pages.count - 1 { onFinish() }
                        else { navigate(index + 1) }
                    }
                    .buttonStyle(LugglyphButtonStyle())
                    .frame(maxWidth: 360)
                    if index > 0 {
                        Button("Back") { navigate(index - 1) }
                            .buttonStyle(LugglyphButtonStyle(kind: .quiet, fullWidth: false))
                    }
                }
                .multilineTextAlignment(.center)
                .padding(Lugglyph.Spacing.xl)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
        .lugglyphScreen()
    }

    private var artwork: some View {
        Image(pages[index].2)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: 230, maxHeight: 190)
            .accessibilityHidden(true)
    }

    private func navigate(_ page: Int) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { index = page }
    }
}

import SwiftUI

// MARK: Buttons

/// Full-width pill button. `.cream` is the default action, `.accent` the celebratory one,
/// `.quiet` the secondary one on dark surfaces.
struct LugglyphButtonStyle: ButtonStyle {
    enum Kind { case cream, accent, quiet, destructive }
    var kind: Kind = .cream
    var fullWidth = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Lugglyph.Typeface.bodyStrong)
            .foregroundStyle(foreground)
            .padding(.horizontal, Lugglyph.Spacing.lg)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 52)
            .background(background, in: Capsule())
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(Lugglyph.Motion.quick, value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .cream, .accent: Lugglyph.Palette.nightInk
        case .quiet: Lugglyph.Palette.paperCream
        case .destructive: Color(hex: 0xFF8A80)
        }
    }

    private var background: Color {
        switch kind {
        case .cream: Lugglyph.Palette.paperCream
        case .accent: Lugglyph.Palette.butterYellow
        case .quiet, .destructive: Lugglyph.Palette.surfaceRaised
        }
    }
}

/// 44 pt round button used in headers and navigation bars.
struct CircleIconButton: View {
    let systemImage: String
    let label: String
    var tint: Color = Lugglyph.Palette.paperCream
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: Lugglyph.Size.minTouch, height: Lugglyph.Size.minTouch)
                .lugglyphGlass(in: Circle(), interactive: true)
                .contentShape(.interaction, Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(label)
    }
}

// MARK: Surfaces

extension View {
    @ViewBuilder
    func lugglyphGlass<S: Shape>(in shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            background(.regularMaterial, in: shape)
                .background(tint ?? .clear, in: shape)
        }
    }

    /// Cream paper card with grain: overview, notes, photos, stats.
    func paperCard(padding: CGFloat = Lugglyph.Spacing.lg, radius: CGFloat = Lugglyph.Radius.xl) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Lugglyph.Palette.inkOnCard)
            .background(Lugglyph.Palette.paperCream)
            .paperGrain(0.6)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Raised dark group used by Settings and form sections.
    func raisedGroup(radius: CGFloat = Lugglyph.Radius.lg) -> some View {
        self.frame(maxWidth: .infinity, alignment: .leading)
            .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Night Ink screen background behind scrolling content.
    func lugglyphScreen() -> some View {
        self.background(Lugglyph.Palette.nightInk.ignoresSafeArea())
            .toolbarBackground(Lugglyph.Palette.nightInk, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

// MARK: Header and wordmark

struct WordmarkView: View {
    var size: CGFloat = 44
    @ScaledMetric(relativeTo: .largeTitle) private var wordmarkScale: CGFloat = 1

    var body: some View {
        Image("lugglyph_wordmark")
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .frame(width: size * wordmarkScale * 3.7)
            .accessibilityLabel("Lugglyph")
            .accessibilityAddTraits(.isHeader)
    }
}

private struct WordmarkStroke: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        return Path { path in
            path.move(to: CGPoint(x: 0, y: h * 0.79))
            path.addQuadCurve(to: CGPoint(x: w * 0.09, y: h * 0.52), control: CGPoint(x: w * 0.025, y: h * 0.59))
            path.addCurve(to: CGPoint(x: w * 0.81, y: h * 0.10),
                          control1: CGPoint(x: w * 0.30, y: h * 0.21),
                          control2: CGPoint(x: w * 0.61, y: h * 0.05))
            path.addQuadCurve(to: CGPoint(x: w, y: h * 0.27), control: CGPoint(x: w * 0.94, y: h * 0.08))
            path.addQuadCurve(to: CGPoint(x: w * 0.85, y: h * 0.53), control: CGPoint(x: w * 0.95, y: h * 0.43))
            path.addCurve(to: CGPoint(x: w * 0.12, y: h * 0.99),
                          control1: CGPoint(x: w * 0.65, y: h * 0.62),
                          control2: CGPoint(x: w * 0.34, y: h))
            path.addQuadCurve(to: CGPoint(x: 0, y: h * 0.79), control: CGPoint(x: w * 0.03, y: h * 0.98))
            path.closeSubpath()
        }
    }
}

/// Root-tab header: title on the left, optional trailing controls.
struct RootHeader<Trailing: View>: View {
    var title: String?
    var subtitle: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                if let title {
                    Text(title)
                        .font(Lugglyph.Typeface.pageTitle)
                        .foregroundStyle(Lugglyph.Palette.paperCream)
                        .accessibilityAddTraits(.isHeader)
                } else {
                    WordmarkView()
                }
                Text(subtitle)
                    .font(Lugglyph.Typeface.supporting)
                    .foregroundStyle(Lugglyph.Palette.textSecondary)
            }
            Spacer()
            HStack(spacing: Lugglyph.Spacing.xs) { trailing }
        }
    }
}

// MARK: Form field

struct LugglyphField: View {
    let label: String
    let prompt: String
    @Binding var text: String
    var error: String?
    var limit: Int?
    var onFocus: (() -> Void)?
    var onBlur: (() -> Void)?
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(Lugglyph.Typeface.label)
                .tracking(1)
                .foregroundStyle(Lugglyph.Palette.textSecondary)
            TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Lugglyph.Palette.textSecondary.opacity(0.6)))
                .font(Lugglyph.Typeface.body)
                .foregroundStyle(Lugglyph.Palette.paperCream)
                .focused($isFocused)
                .padding(.horizontal, Lugglyph.Spacing.md)
                .frame(minHeight: 52)
                .background(Lugglyph.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: Lugglyph.Radius.md, style: .continuous))
                .overlay {
                    if error != nil {
                        RoundedRectangle(cornerRadius: Lugglyph.Radius.md, style: .continuous)
                            .stroke(Color(hex: 0xFF8A80), lineWidth: 1.5)
                    }
                }
                .onChange(of: text) { _, value in
                    if let limit, value.count > limit { text = String(value.prefix(limit)) }
                }
                .onChange(of: isFocused) { _, focused in
                    if focused { onFocus?() } else { onBlur?() }
                }
            if let error {
                Text(error)
                    .font(Lugglyph.Typeface.label)
                    .foregroundStyle(Color(hex: 0xFF8A80))
            }
        }
    }
}

// MARK: Empty state

struct EmptyStateView: View {
    let artwork: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: Lugglyph.Spacing.md) {
            Image(artwork)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 220, maxHeight: 220)
                .accessibilityHidden(true)
            Text(title)
                .font(Lugglyph.Typeface.section)
                .foregroundStyle(Lugglyph.Palette.paperCream)
            Text(message)
                .font(Lugglyph.Typeface.body)
                .foregroundStyle(Lugglyph.Palette.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(LugglyphButtonStyle(fullWidth: false))
                    .padding(.top, Lugglyph.Spacing.xs)
            }
        }
        .padding(.horizontal, Lugglyph.Spacing.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: Toast

/// One confirmation at a time, shown above the tab bar for 2.6 s.
@MainActor
@Observable
final class ToastCenter {
    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var message: String
        var systemImage = "checkmark.circle.fill"
    }

    private(set) var current: Toast?
    private var dismissal: Task<Void, Never>?

    func show(_ message: String, systemImage: String = "checkmark.circle.fill") {
        dismissal?.cancel()
        current = Toast(message: message, systemImage: systemImage)
        dismissal = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            self?.current = nil
        }
    }
}

struct ToastHost: ViewModifier {
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.lugglyphReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let toast = toasts.current {
                    Label(toast.message, systemImage: toast.systemImage)
                        .font(Lugglyph.Typeface.supporting)
                        .foregroundStyle(Lugglyph.Palette.inkOnCard)
                        .padding(.horizontal, Lugglyph.Spacing.md)
                        .frame(minHeight: 44)
                        .background(Lugglyph.Palette.paperCream, in: Capsule())
                        .shadow(color: .black.opacity(0.35), radius: 12, y: 8)
                        .padding(.bottom, 108)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                        .id(toast.id)
                        .accessibilityAddTraits(.isStaticText)
                }
            }
            .animation(Lugglyph.Motion.standard, value: toasts.current)
            .sensoryFeedback(.success, trigger: toasts.current?.id)
    }
}

extension View {
    func toastHost() -> some View { modifier(ToastHost()) }
}

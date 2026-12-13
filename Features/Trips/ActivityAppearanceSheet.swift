import SwiftUI

struct ActivityAppearanceSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var appearance: ActivityAppearance
    let suggestedIcon: ActivityIcon

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Lugglyph.Spacing.lg) {
                    preview
                    VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
                        Text("Icon").font(Lugglyph.Typeface.bodyStrong)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 140 : 54), spacing: 8)], spacing: 8) {
                            iconButton(nil)
                            ForEach(ActivityIcon.allCases) { iconButton($0) }
                        }
                    }
                    VStack(alignment: .leading, spacing: Lugglyph.Spacing.sm) {
                        Text("Color").font(Lugglyph.Typeface.bodyStrong)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
                            colorButton(nil)
                            ForEach(ActivityIconColor.allCases) { colorButton($0) }
                        }
                    }
                }
                .padding(Lugglyph.Spacing.xl)
            }
            .lugglyphScreen()
            .navigationTitle("Icon & Color")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.large])
    }

    private var preview: some View {
        HStack(spacing: Lugglyph.Spacing.md) {
            let icon = appearance.icon ?? suggestedIcon
            VStack(alignment: .leading, spacing: 2) {
                Text(icon.title).font(Lugglyph.Typeface.bodyStrong)
                Text(appearance.icon == nil ? "Suggested from the activity" : (appearance.color?.title ?? "Automatic color"))
                    .font(Lugglyph.Typeface.label)
            }
            Spacer()
            Image(systemName: icon.systemImage)
                .font(.system(size: 24))
                .foregroundStyle(appearance.color?.paperInk ?? Lugglyph.Palette.inkOnCard)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Lugglyph.Palette.inkOnCard)
        .padding(Lugglyph.Spacing.md)
        .background(Lugglyph.Palette.paperCream)
        .paperGrain()
        .clipShape(RoundedRectangle(cornerRadius: Lugglyph.Radius.md))
    }

    private func iconButton(_ icon: ActivityIcon?) -> some View {
        let selected = appearance.icon == icon
        return Button {
            appearance.icon = icon
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon?.systemImage ?? "sparkles")
                    .font(.system(size: 19))
                Text(icon?.title ?? "Auto")
                    .font(.caption2)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(Lugglyph.Palette.paperCream)
            .raisedGroup(radius: Lugglyph.Radius.sm)
            .overlay {
                RoundedRectangle(cornerRadius: Lugglyph.Radius.sm)
                    .strokeBorder(selected ? Lugglyph.Palette.butterYellow : .clear, lineWidth: 2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon?.title ?? "Automatic icon")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func colorButton(_ color: ActivityIconColor?) -> some View {
        let selected = appearance.color == color
        return Button {
            appearance.color = color
        } label: {
            ZStack {
                Circle().fill(color?.swatch ?? Lugglyph.Palette.paperCream)
                if selected || color == nil {
                    Image(systemName: selected ? "checkmark" : "sparkles")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Lugglyph.Palette.inkOnCard)
                }
            }
            .frame(width: 30, height: 30)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(color?.title ?? "Automatic color")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension ActivityIconColor {
    var swatch: Color {
        switch self {
        case .skyBlue: Lugglyph.Palette.skyBlue
        case .softPink: Lugglyph.Palette.softPink
        case .travelGreen: Lugglyph.Palette.travelGreen
        case .butterYellow: Lugglyph.Palette.butterYellow
        }
    }

    var paperInk: Color {
        switch self {
        case .skyBlue: Color(hex: 0x173E64)
        case .softPink: Color(hex: 0x672743)
        case .travelGreen: Color(hex: 0x154837)
        case .butterYellow: Color(hex: 0x523B06)
        }
    }
}

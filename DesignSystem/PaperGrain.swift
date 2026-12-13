import SwiftUI

/// Tiled paper grain from `lugglyph_texture_paper_grain` (256 pt seamless tile, neutral grey).
/// One texture serves every card colour: the colour is a plain fill and the grain
/// is blended on top, so themes stay editable and the asset stays small.
struct PaperGrain: ViewModifier {
    var intensity: Double = 1
    @AppStorage("paperTexture") private var paperTexture = "standard"

    func body(content: Content) -> some View {
        Group {
            if paperTexture == "off" {
                content
            } else {
                content
            .overlay {
                Image("lugglyph_texture_paper_grain")
                    .resizable(resizingMode: .tile)
                    .blendMode(.multiply)
                    .opacity(0.5 * intensity * (paperTexture == "subtle" ? 0.4 : 1))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay {
                Image("lugglyph_texture_paper_grain")
                    .resizable(resizingMode: .tile)
                    .blendMode(.softLight)
                    .opacity(0.55 * intensity * (paperTexture == "subtle" ? 0.4 : 1))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
}

extension View {
    func paperGrain(_ intensity: Double = 1) -> some View {
        modifier(PaperGrain(intensity: intensity))
    }

    func lugglyphPaper(_ intensity: Double) -> some View {
        modifier(LugglyphPaper(intensity: intensity))
    }
}

private struct LugglyphPaper: ViewModifier {
    let intensity: Double
    @AppStorage("paperTexture") private var texture = "standard"

    func body(content: Content) -> some View {
        content.overlay {
            if texture != "off" {
                Image("lugglyph_paper_texture")
                    .resizable(resizingMode: .tile)
                    .blendMode(.softLight)
                    .opacity(texture == "subtle" ? intensity * 0.4 : intensity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

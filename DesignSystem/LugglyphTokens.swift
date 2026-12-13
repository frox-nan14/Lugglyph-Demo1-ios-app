import SwiftUI

extension EnvironmentValues {
    @Entry var lugglyphRequestsReducedMotion = false

    var lugglyphReduceMotion: Bool { lugglyphRequestsReducedMotion || accessibilityReduceMotion }
}

/// Lugglyph 2.0 design tokens. Values come from the approved master spec.
/// Do not add colours or radii here without updating the Figma variables.
enum Lugglyph {

    enum Palette {
        static let nightInk     = Color(hex: 0x101014)
        static let paperCream   = Color(hex: 0xF7F3EB)
        static let skyBlue      = Color(hex: 0x659ED5)
        static let softPink     = Color(hex: 0xD993B3)
        static let travelGreen  = Color(hex: 0x4BAA8B)
        static let warmCoffee   = Color(hex: 0x9A705B)
        static let butterYellow = Color(hex: 0xF2D958)

        static let night2      = Color(hex: 0x17171C)
        static let surface     = Color(hex: 0x1D1D22)
        static let surface2    = Color(hex: 0x26262C)
        static let surface3    = Color(hex: 0x303037)
        static let cream2      = Color(hex: 0xEFE7D6)
        static let cream3      = Color(hex: 0xE4D9C3)
        static let mist        = Color(hex: 0xBDB7AC)
        static let fog         = Color(hex: 0x8C877E)
        static let ink         = Color(hex: 0x16181F)
        static let ink2        = Color(hex: 0x4A4B52)
        static let coral       = Color(hex: 0xE06A4E)
        static let danger      = Color(hex: 0xFF8A73)
        static let success     = Color(hex: 0x8FD3AE)
        static let deepGreen   = Color(hex: 0x2F6F5B)
        static let warmBrown   = Color(hex: 0x7A5442)
        static let tabBarSurface = Color(hex: 0x1C1C21)

        /// Raised surface on Night Ink (segmented control, opaque tab bar fallback).
        static let surfaceRaised = Color(hex: 0x26262B)
        /// Text on coloured cards.
        static let inkOnCard     = Color(hex: 0x16161B)
        static let textSecondary = Color(hex: 0xB9B6AE)
    }

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs:  CGFloat = 8
        static let sm:  CGFloat = 12
        static let md:  CGFloat = 16
        static let lg:  CGFloat = 20
        static let xl:  CGFloat = 24
        static let xxl: CGFloat = 32
    }

    enum Radius {
        static let sm:   CGFloat = 12
        static let md:   CGFloat = 16
        static let lg:   CGFloat = 20
        static let xl:   CGFloat = 24
        static let card: CGFloat = 32
    }

    enum Size {
        static let minTouch: CGFloat = 44
        static let screenMargin: CGFloat = 16
        static let navBarHeight: CGFloat = 52
        static let referenceWidth: CGFloat = 393
        static let referenceHeight: CGFloat = 852
        // Home follows the user's specified 64 pt bar and 48 pt plus button.
        static let tabBarHeight: CGFloat = 64
        static let fab: CGFloat = 48
    }

    /// Poppins is bundled (OFL). Register the four weights in Info.plist `UIAppFonts`.
    /// `relativeTo:` keeps every style scaling with Dynamic Type.
    enum Typeface {
        static let display     = script(34, relativeTo: .largeTitle)
        static let pageTitle   = script(28)
        static let section     = Font.custom("Poppins-SemiBold", size: 21, relativeTo: .title2)
        static let cardTitle   = Font.custom("Poppins-Bold", size: 20, relativeTo: .title3)
        static let headline    = Font.custom("Poppins-SemiBold", size: 17, relativeTo: .headline)
        static let body        = Font.custom("Poppins-Regular",  size: 16, relativeTo: .body)
        static let bodyStrong  = Font.custom("Poppins-Medium",   size: 16, relativeTo: .body)
        static let supporting  = Font.custom("Poppins-Medium",   size: 14, relativeTo: .callout)
        static let label       = Font.custom("Poppins-SemiBold", size: 12, relativeTo: .caption)
        static let tagCode     = Font.custom("BebasNeue-Regular", size: 56)
        static let handwritten = script(30)
        static let kicker      = Font.custom("Poppins-Medium",   size: 14, relativeTo: .callout)

        static func script(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
            .custom("PlaypenSans-Bold", size: size, relativeTo: style)
        }
    }

    /// Spring tokens shared with the interaction prototype (duration + bounce).
    enum Motion {
        /// Push/pop, sheets, accordions, tab lens.
        static let standard = Animation.spring(duration: 0.42, bounce: 0.14)
        /// Card stack switching.
        static let card     = Animation.spring(duration: 0.50, bounce: 0.22)
        /// Segmented control, chevrons, dialogs.
        static let snappy   = Animation.spring(duration: 0.28, bounce: 0.10)
        /// Press feedback.
        static let quick    = Animation.spring(duration: 0.22, bounce: 0.0)
        /// Globe camera moves and celebratory reveals.
        static let gentle   = Animation.spring(duration: 0.70, bounce: 0.18)
        static let playful  = gentle
        static let fade     = Animation.timingCurve(0.22, 0.9, 0.25, 1, duration: 0.2)
    }

    enum Shadow {
        static func card<V: View>(_ view: V) -> some View {
            view.shadow(color: .black.opacity(0.55), radius: 20, x: 0, y: 14)
        }
        static func floating<V: View>(_ view: V) -> some View {
            view.shadow(color: .black.opacity(0.6), radius: 15, x: 0, y: 10)
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue:  Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

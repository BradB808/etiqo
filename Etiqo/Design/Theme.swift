import SwiftUI

// MARK: - Hex colors

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r, g, b, a: Double
        if s.count == 8 {
            r = Double((v >> 24) & 0xFF) / 255; g = Double((v >> 16) & 0xFF) / 255
            b = Double((v >> 8) & 0xFF) / 255;  a = Double(v & 0xFF) / 255
        } else {
            r = Double((v >> 16) & 0xFF) / 255; g = Double((v >> 8) & 0xFF) / 255
            b = Double(v & 0xFF) / 255;         a = 1
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    static func adaptive(light: String, dark: String) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
    }
}

// MARK: - Design tokens
//
// Palette "Passport". Violet-indigo is effectively absent from national flags, so the brand
// can be loud without ever colliding with the 200 flags the app puts on screen.
// Note the surface inversion: in light mode the canvas is tinted and cards are white;
// in dark mode the canvas is darkest and elevation climbs the ramp rather than using shadow.

enum CU {

    enum C {
        // ---- Surfaces -------------------------------------------------------
        // Warm neutrals, tuned to sit under a burnt-orange brand without going muddy.
        static let surface0 = Color.adaptive(light: "#FBF9F7", dark: "#0D0B0A")   // app canvas
        static let surface1 = Color.adaptive(light: "#FFFFFF", dark: "#191614")   // card, row
        static let surface2 = Color.adaptive(light: "#F3F0EC", dark: "#221E1B")   // inset, track
        static let surface3 = Color.adaptive(light: "#E9E4DE", dark: "#2C2724")   // pressed, sheet
        static let surface4 = Color.adaptive(light: "#D9D3CB", dark: "#3A3430")   // disabled, menu

        // Legacy-friendly aliases
        static var bg: Color { surface0 }
        static var surface: Color { surface1 }
        static var well: Color { surface2 }

        // ---- Strokes --------------------------------------------------------
        static let hairline = Color.adaptive(light: "#2B1D14", dark: "#FFFFFF").opacity(0.10)
        static let hairlineStrong = Color.adaptive(light: "#2B1D14", dark: "#FFFFFF").opacity(0.18)
        static var stroke: Color { hairline }
        static var strokeStrong: Color { hairlineStrong }

        // ---- Text -----------------------------------------------------------
        static let text      = Color.adaptive(light: "#1A1512", dark: "#F8F5F2")
        static let textSoft  = Color.adaptive(light: "#5A5049", dark: "#C2B8B0")
        static let textFaint = Color.adaptive(light: "#8A7F76", dark: "#8C837C")
        static let onBrand   = Color.adaptive(light: "#FFFFFF", dark: "#0D0B0A")

        // ---- Brand ----------------------------------------------------------
        // Burnt off-orange. #BC521F clears 4.8:1 on white, so it can carry text as
        // well as fills rather than being confined to buttons.
        static let brand      = Color.adaptive(light: "#BC521F", dark: "#FF9E62")
        static let brandTint  = Color.adaptive(light: "#FDF0E7", dark: "#33190C")
        static let brandMid   = Color(hex: "#E5763A")
        static let brandDeep  = Color(hex: "#40190A")
        static var brandSoft: Color { brandTint }

        /// Jade. Used for progress, success and "you've got this" states.
        static let jade      = Color.adaptive(light: "#0E9C89", dark: "#35D6BE")
        static let jadeTint  = Color.adaptive(light: "#E3F7F3", dark: "#0C2E2A")

        /// Coral is reserved for streak / weekly ring / trip countdown. Nothing else.
        /// Pushed toward magenta so it stays clearly distinct from the orange brand.
        static let coral     = Color.adaptive(light: "#D0206A", dark: "#FF6EA5")
        static let coralTint = Color.adaptive(light: "#FDE7F0", dark: "#33101F")

        /// Gold is reserved for Sealed countries and Traveller Rank. Nothing else.
        static let gold      = Color.adaptive(light: "#8C6A12", dark: "#E9C766")
        static let goldTint  = Color.adaptive(light: "#FBF2DA", dark: "#2B2109")

        static let success     = Color.adaptive(light: "#0E9F5C", dark: "#3ADE8F")
        static let successTint = Color.adaptive(light: "#E4F8EE", dark: "#0C2A1C")
        /// Yellower than the brand on purpose, so "important" never reads as a call to action.
        static let warning     = Color.adaptive(light: "#94690A", dark: "#FFD24D")
        static let warningFill = Color.adaptive(light: "#E2A31A", dark: "#FFD24D")
        static let warningTint = Color.adaptive(light: "#FCF4DC", dark: "#2C2408")
        static let danger      = Color.adaptive(light: "#B42318", dark: "#FF8A7E")
        static let dangerTint  = Color.adaptive(light: "#FDECEA", dark: "#2E1210")

        // Aliases used around the app
        static var mint: Color { success }
        static var mintSoft: Color { successTint }
        static var amber: Color { warningFill }
        static var amberSoft: Color { warningTint }
        static var coralSoft: Color { coralTint }
        static var sky: Color { brand }

        // ---- Severity (always icon + word + colour, never colour alone) ------
        static func severity(_ s: Severity) -> Color {
            switch s {
            case .essential:  return danger
            case .important:  return warning
            case .goodToKnow: return brand
            }
        }
        static func severityTint(_ s: Severity) -> Color {
            switch s {
            case .essential:  return dangerTint
            case .important:  return warningTint
            case .goodToKnow: return brandTint
            }
        }
        static func severitySoft(_ s: Severity) -> Color { severityTint(s) }
    }

    // ---- Spacing -------------------------------------------------------------
    enum S {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 20
        static let xl: CGFloat = 28
        static let xxl: CGFloat = 40
        static let gutter: CGFloat = 20
    }

    // ---- Radii ---------------------------------------------------------------
    enum R {
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 18
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let pill: CGFloat = 999
    }

    // ---- Motion --------------------------------------------------------------
    enum A {
        static let smooth = Animation.smooth(duration: 0.32)
        static let snappy = Animation.snappy(duration: 0.26, extraBounce: 0.02)
        static let bouncy = Animation.bouncy(duration: 0.5, extraBounce: 0.18)
        static let hero = Animation.spring(response: 0.55, dampingFraction: 0.78)
        static let quick = Animation.easeOut(duration: 0.18)
    }
}

// MARK: - Severity presentation

extension Severity {
    /// Spec symbols — distinct from the quiz feedback set on purpose.
    var displaySymbol: String {
        switch self {
        case .essential:  return "exclamationmark.triangle.fill"
        case .important:  return "exclamationmark.circle.fill"
        case .goodToKnow: return "lightbulb.fill"
        }
    }
}

// MARK: - Typography

extension Font {
    static func cuDisplay(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
    static var cuHero: Font { .system(size: 34, weight: .heavy, design: .rounded) }
    static var cuTitle: Font { .system(size: 26, weight: .bold, design: .rounded) }
    static var cuHeading: Font { .system(size: 20, weight: .bold, design: .rounded) }
    static var cuSubhead: Font { .system(size: 17, weight: .semibold, design: .rounded) }
    static var cuBody: Font { .system(size: 16, weight: .regular) }
    static var cuBodyMedium: Font { .system(size: 16, weight: .medium) }
    static var cuCallout: Font { .system(size: 15, weight: .regular) }
    static var cuLabel: Font { .system(size: 14, weight: .semibold, design: .rounded) }
    static var cuCaption: Font { .system(size: 12.5, weight: .medium, design: .rounded) }
    static var cuMicro: Font { .system(size: 11, weight: .bold, design: .rounded) }
    static func cuStat(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy, design: .rounded).monospacedDigit()
    }
}

// MARK: - Per-country palette

struct CountryPalette {
    let primary: Color
    let secondary: Color
    let accent: Color
    let deep: Color
    let onPrimary: Color

    init(_ t: CountryTheme) {
        primary = Color(hex: t.primary)
        secondary = Color(hex: t.secondary)
        accent = Color(hex: t.accent)
        deep = Color(hex: t.deep)
        onPrimary = Color(hex: t.onPrimary)
    }

    static let neutral = CountryPalette(CountryTheme(primary: "#5540DC", secondary: "#241B60", accent: "#8B7BFF", deep: "#14112A", onPrimary: "#FFFFFF"))

    var hero: LinearGradient {
        LinearGradient(colors: [primary, secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var heroRich: LinearGradient {
        LinearGradient(colors: [primary, accent.opacity(0.85), secondary],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var wash: LinearGradient {
        LinearGradient(colors: [primary.opacity(0.16), secondary.opacity(0.08)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var glow: RadialGradient {
        RadialGradient(colors: [primary.opacity(0.5), .clear], center: .center, startRadius: 2, endRadius: 130)
    }
}

extension Country {
    var palette: CountryPalette { CountryPalette(theme) }
}

// MARK: - Card treatment
//
// In dark mode elevation is expressed by climbing the surface ramp, not by shadow —
// shadows on a near-black canvas read as smudges.

struct CardBackground: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var radius: CGFloat = CU.R.lg
    var fill: Color = CU.C.surface1
    var strokeColor: Color = CU.C.hairline

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(strokeColor, lineWidth: 1)
            )
            .shadow(color: scheme == .dark ? .clear : .black.opacity(0.07), radius: 16, x: 0, y: 6)
    }
}

extension View {
    func cuCard(radius: CGFloat = CU.R.lg, fill: Color = CU.C.surface1, stroke: Color = CU.C.hairline) -> some View {
        modifier(CardBackground(radius: radius, fill: fill, strokeColor: stroke))
    }
    func cuGutter() -> some View { padding(.horizontal, CU.S.gutter) }
    func cuPressable() -> some View { buttonStyle(PressableStyle()) }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(CU.A.snappy, value: configuration.isPressed)
    }
}

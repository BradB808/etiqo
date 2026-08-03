import SwiftUI

// MARK: - A flag colour, made usable
//
// The route runs up to 58 stops. Painting every node, band and glow in the one brand colour made a
// course read as an undifferentiated list, so each leg is inked from a real flag instead. Flags are
// not designed to carry text: the 200 shipped palettes run from #F5F10A to #0723B0, and white on
// that first one measures 1.1:1. So no colour reaches a view from here untreated. Nothing in this
// file chooses a colour, it only makes a given colour safe on the app's surfaces and under its ink.

extension Color {

    /// Hue, saturation, brightness. A flag's white or black stripe arrives with saturation 0,
    /// which is how the plan below recognises a colour that says nothing about the country.
    var cuHSB: (h: Double, s: Double, b: Double) {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return (Double(h), Double(s), Double(b))
    }

    /// Walks brightness until relative luminance sits inside the band asked for.
    ///
    /// Brightness rather than opacity: a flag colour laid over a surface at 30% is that surface's
    /// colour with a hint of flag in it, and eight legs of that is the flatness this replaces.
    /// Saturation moves slightly against brightness because a hue held at full saturation while
    /// brightness drops goes muddy, and one lifted into a tint goes chalky.
    ///
    /// The loop is bounded because a hue can simply be out of reach: a pure yellow cannot be dark
    /// and still be yellow, and an unbounded solve on one would never settle.
    func cuToned(ceiling: Double? = nil, floor: Double? = nil) -> Color {
        let hsb = cuHSB
        var b = hsb.b
        var s = hsb.s
        var out = self
        for _ in 0..<48 {
            out = Color(hue: hsb.h, saturation: s, brightness: b)
            let l = out.cuLuminance
            if let ceiling, l > ceiling {
                b = max(0.05, b - 0.025)
                s = min(1, s + 0.015)
            } else if let floor, l < floor {
                b = min(1, b + 0.03)
                s = max(0, s - 0.02)
            } else {
                break
            }
        }
        return out
    }

    /// The same colour further round the wheel. Used only where a course has fewer distinct flag
    /// colours than it has legs, which is the normal case rather than the exception.
    func cuHueShifted(_ turns: Double) -> Color {
        let hsb = cuHSB
        guard hsb.s > 0.05 else { return self }
        let h = (hsb.h + turns + 1).truncatingRemainder(dividingBy: 1)
        return Color(hue: h, saturation: hsb.s, brightness: hsb.b)
    }

    /// Two resolved colours behind one token. `Color.adaptive` takes hex strings and these are
    /// computed, so they cannot go through it.
    static func cuDual(light: Color, dark: Color) -> Color {
        let l = UIColor(light)
        let d = UIColor(dark)
        return Color(UIColor { $0.userInterfaceStyle == .dark ? d : l })
    }
}

// MARK: - One leg's colour

/// Everything the route draws for a leg comes from here, so a leg is a single decision rather than
/// five call sites each reaching for `palette.primary`.
struct LegInk: Equatable {
    /// Whose flag it came from. The milestone stamp shows that flag, so the colour is never an
    /// unexplained choice.
    let countryId: String
    /// The flag colour exactly as the bundle ships it. Every tone below is measured against this
    /// and never against another derivation, so the tones cannot drift apart.
    let source: Color

    /// The trail, the node ring, the cursor halo. Adaptive because a navy that reads on paper
    /// white disappears on the near black canvas, and a flag colour is one hex in both.
    let line: Color
    /// The leg band, and the fill of a finished node.
    let band: Color
    let bandEdge: Color
    /// Fixed white or fixed near black. Chosen against `band`, and both ends of the band are
    /// toned to clear 4.5:1 against whichever one it is.
    let bandInk: Color

    /// Deep is an ink stamp, pale is the paper it lands on. Both are the flag's own hue, and
    /// alternating them is how a course with two usable flag colours still gets eight legs that
    /// look different without any of them lying about the flag.
    enum Tone { case deep, pale }

    /// `tone` nil lets the flag colour keep its own lightness, which is the honest default.
    init(source: Color, countryId: String, tone: Tone? = nil) {
        self.source = source
        self.countryId = countryId
        // The trap the brief names by name: white on a near yellow flag colour fails. A pale
        // colour takes dark ink, a deep one takes white, and both ends of the band are toned to
        // clear 4.5:1 against whichever it is.
        let pale = (tone ?? (source.cuLuminance > 0.42 ? .pale : .deep)) == .pale
        band = pale ? source.cuToned(ceiling: 0.78, floor: 0.46) : source.cuToned(ceiling: 0.165)
        bandEdge = pale ? source.cuToned(ceiling: 0.60, floor: 0.30) : source.cuToned(ceiling: 0.07)
        bandInk = pale ? CU.C.onColorDark : CU.C.onColorLight
        // The trail never follows the band into a tint: a pale band with a pale trail would leave
        // the route invisible on the light canvas, so the line is toned against the surfaces only.
        line = .cuDual(light: source.cuToned(ceiling: 0.26),
                       dark: source.cuToned(floor: 0.30))
    }

    /// Used for the first frame only, before the plan has been read, and for a course whose
    /// countries somehow failed to resolve.
    static let neutral = LegInk(source: CU.C.brandMid, countryId: "")

    var gradient: LinearGradient {
        LinearGradient(colors: [band, bandEdge], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    /// The trail still ahead of you. Faint, but not a hairline.
    var ahead: Color { line.opacity(0.42) }
    /// The bed the inked trail is drawn on, and the ink of the quiet marginalia.
    var haze: Color { line.opacity(0.14) }
}

// MARK: - Which flag colours a course walks through

@MainActor
enum RouteInks {

    /// Memoised per course. The tone solve above runs a luminance search per colour, and the
    /// route re-evaluates its body on every scroll frame of a 58 row list.
    private static var cache: [String: [String: LegInk]] = [:]

    /// Leg id to ink. Deterministic: same course, same content, same colours, every launch.
    static func plan(for course: Course, content: ContentStore) -> [String: LegInk] {
        if let hit = cache[course.code] { return hit }
        let built = build(course, content)
        cache[course.code] = built
        return built
    }

    private static func build(_ course: Course, _ content: ContentStore) -> [String: LegInk] {
        let countries = course.countryIds.compactMap { content.country($0) }
        guard !countries.isEmpty else {
            return Dictionary(uniqueKeysWithValues: course.legs.map { ($0.id, LegInk.neutral) })
        }

        // Country major inside each round, so a language spoken in 22 countries changes flag every
        // leg. 97 of the 123 languages in the bundle are spoken in exactly one country, so the
        // other case is the normal one: those courses walk their single flag's own colours.
        var pool: [(Color, String)] = []
        for role in 0..<3 {
            for c in countries {
                let hex: String
                switch role {
                case 0:  hex = c.theme.primary
                case 1:  hex = c.theme.secondary
                default: hex = c.theme.accent
                }
                pool.append((Color(hex: hex), c.id))
            }
        }

        // A flag's white or black stripe is derived into a grey, and a grey leg says nothing about
        // anywhere. Dropped while two coloured candidates survive.
        let vivid = pool.filter { $0.0.cuHSB.s >= 0.2 }
        let usable = vivid.count >= 2 ? vivid : pool

        // Japan is one country with two usable flag colours and nine legs, so the pool has to be
        // walked more than once. What changes on the second lap is the tone, not the hue: a leg
        // stamped in deep crimson and one printed on rose paper are plainly different legs and
        // both are still Japan. Hue only starts moving on the third lap and only eleven degrees at
        // a time, because a red walked far enough to look new is no longer the flag's red.
        func candidate(_ i: Int) -> (Color, String, LegInk.Tone) {
            let base = usable[i % usable.count]
            let lap = i / usable.count
            let natural: LegInk.Tone = base.0.cuLuminance > 0.42 ? .pale : .deep
            guard lap > 0 else { return (base.0, base.1, natural) }
            let flipped: LegInk.Tone = natural == .pale ? .deep : .pale
            let shift = Double(lap / 2) * 0.03
            let colour = base.0.cuHueShifted(lap.isMultiple(of: 4) ? -shift : shift)
            return (colour, base.1, lap.isMultiple(of: 2) ? natural : flipped)
        }

        var out: [String: LegInk] = [:]
        var previous: (Color, LegInk.Tone)?
        var cursor = 0
        for leg in course.legs {
            var probe = cursor
            var pick = candidate(probe)
            var tries = 0
            // Two legs running that share a hue and a tone rebuild the sameness this exists to
            // break. Arabic is 25 countries and a great many of them are red.
            while let previous, tries < 3, pick.2 == previous.1, tooClose(previous.0, pick.0) {
                probe += 1
                tries += 1
                pick = candidate(probe)
            }
            cursor = probe + 1
            previous = (pick.0, pick.2)
            out[leg.id] = LegInk(source: pick.0, countryId: pick.1, tone: pick.2)
        }
        return out
    }

    private static func tooClose(_ a: Color, _ b: Color) -> Bool {
        let x = a.cuHSB, y = b.cuHSB
        if x.s < 0.2 && y.s < 0.2 { return true }
        let gap = abs(x.h - y.h)
        return min(gap, 1 - gap) < 0.055 && abs(x.s - y.s) < 0.3
    }
}

// MARK: - Marginalia

/// The faint drawing in the column the path does not use. Not a mascot: a mascot would fight the
/// passport and read as borrowed. These are the things this app already owns.
enum RouteMark: Int, CaseIterable {
    case contour, flag, stamp, glyph
}

/// Contour lines, the way a map draws high ground. Deliberately not concentric: perfect rings read
/// as a target, offset ones read as terrain.
struct ContourLines: Shape {
    let seed: Int

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let drift = CGFloat(seed % 5) - 2
        let lean = CGFloat(seed % 3) - 1
        for i in 0..<4 {
            let rx = rect.width * (0.13 + Double(i) * 0.115)
            let ry = rect.height * (0.11 + Double(i) * 0.105)
            let dx = drift * CGFloat(i) * 1.6
            let dy = lean * CGFloat(i) * 1.9
            p.addEllipse(in: CGRect(x: rect.midX - rx + dx,
                                    y: rect.midY - ry + dy,
                                    width: rx * 2,
                                    height: ry * 2))
        }
        return p
    }
}

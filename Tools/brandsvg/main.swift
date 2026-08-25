// Emits the Etiqo brand marks as SVG, with the wordmark converted to OUTLINES.
//
//   swiftc -O Tools/brandsvg/main.swift -o /tmp/brandsvg && /tmp/brandsvg <outdir>
//
// The wordmark is set in SF Pro Rounded, which is the app's own face. An SVG that merely names the
// font renders correctly only on a machine that has it — on anyone else's it silently falls back
// and the logo is wrong. So every glyph is converted to path data here and the font is not
// referenced at all in the output. The files are then portable, editable in any vector tool, and
// scale to a billboard.

import AppKit
import CoreGraphics
import CoreText
import Foundation

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

let TERRACOTTA = "#C0512B"
let CREAM = "#FFF3EA"
let INK = "#17120F"

func num(_ v: CGFloat) -> String {
    let r = (v * 100).rounded() / 100
    return r == r.rounded() ? String(Int(r)) : String(format: "%g", r)
}

/// CGPath -> SVG `d`. The Y axis is flipped on the way out, because glyph outlines are y-up and
/// SVG is y-down.
func svgPath(_ path: CGPath, dx: CGFloat, dy: CGFloat) -> String {
    var d = ""
    path.applyWithBlock { el in
        let p = el.pointee.points
        switch el.pointee.type {
        case .moveToPoint:
            d += "M\(num(p[0].x + dx)) \(num(dy - p[0].y))"
        case .addLineToPoint:
            d += "L\(num(p[0].x + dx)) \(num(dy - p[0].y))"
        case .addQuadCurveToPoint:
            d += "Q\(num(p[0].x + dx)) \(num(dy - p[0].y)) \(num(p[1].x + dx)) \(num(dy - p[1].y))"
        case .addCurveToPoint:
            d += "C\(num(p[0].x + dx)) \(num(dy - p[0].y)) \(num(p[1].x + dx)) \(num(dy - p[1].y)) "
               + "\(num(p[2].x + dx)) \(num(dy - p[2].y))"
        case .closeSubpath:
            d += "Z"
        @unknown default: break
        }
    }
    return d
}

/// The wordmark as one outlined path, plus the width it occupies.
func wordmark(_ text: String, size: CGFloat, tracking: CGFloat) -> (d: String, w: CGFloat, h: CGFloat) {
    let base = NSFont.systemFont(ofSize: size, weight: .heavy)
    let font: CTFont = base.fontDescriptor.withDesign(.rounded)
        .map { CTFontCreateWithFontDescriptor($0 as CTFontDescriptor, size, nil) } ?? base as CTFont

    var chars = Array(text.utf16)
    var glyphs = [CGGlyph](repeating: 0, count: chars.count)
    CTFontGetGlyphsForCharacters(font, &chars, &glyphs, chars.count)
    var advances = [CGSize](repeating: .zero, count: glyphs.count)
    CTFontGetAdvancesForGlyphs(font, .horizontal, &glyphs, &advances, glyphs.count)

    let ascent = CTFontGetAscent(font), descent = CTFontGetDescent(font)
    var d = "", x: CGFloat = 0
    for (i, g) in glyphs.enumerated() {
        if let gp = CTFontCreatePathForGlyph(font, g, nil) {
            d += svgPath(gp, dx: x, dy: ascent)
        }
        x += advances[i].width + (i == glyphs.count - 1 ? 0 : tracking)
    }
    return (d, x, ascent + descent)
}

/// The mark: the app icon's globe, meridian grid and pin, kept as real SVG shapes rather than
/// flattened outlines, so it stays editable and the strokes can be restyled.
func mark(cx: CGFloat, cy: CGFloat, r: CGFloat, mono: String?) -> String {
    let line = mono ?? TERRACOTTA
    let fill = mono == nil ? CREAM : "none"
    // In a single colour the pin cannot be a filled blob — it merges into the globe behind it and
    // reads as a bump. Outlined, it stays a recognisable pin.
    let pinFill = mono ?? "#2FBFA8"
    let pinEdge = mono ?? "#6E2909"
    let sw = r * 0.091
    // Pin geometry from the app icon, scaled: a teardrop with a hole, sitting upper-right.
    let px = cx + r * 0.68, py = cy - r * 0.60, ps = r * 0.30
    return """
      <g>
        <circle cx="\(num(cx))" cy="\(num(cy))" r="\(num(r))" fill="\(fill)"\
    \(mono == nil ? "" : " stroke=\"\(line)\" stroke-width=\"\(num(sw))\"")/>
        <g fill="none" stroke="\(line)" stroke-width="\(num(sw))" stroke-linecap="round">
          <ellipse cx="\(num(cx))" cy="\(num(cy))" rx="\(num(r * 0.42))" ry="\(num(r))"/>
          <line x1="\(num(cx - r))" y1="\(num(cy - r * 0.29))" x2="\(num(cx + r))" y2="\(num(cy - r * 0.29))"/>
          <line x1="\(num(cx - r))" y1="\(num(cy + r * 0.29))" x2="\(num(cx + r))" y2="\(num(cy + r * 0.29))"/>
          <line x1="\(num(cx))" y1="\(num(cy - r))" x2="\(num(cx))" y2="\(num(cy + r))"/>
        </g>
        <path d="M\(num(px)) \(num(py - ps * 1.05)) \
    C\(num(px + ps * 0.72)) \(num(py - ps * 1.05)) \(num(px + ps * 1.05)) \(num(py - ps * 0.45)) \
    \(num(px + ps * 1.05)) \(num(py + ps * 0.05)) \
    C\(num(px + ps * 1.05)) \(num(py + ps * 0.72)) \(num(px + ps * 0.2)) \(num(py + ps * 1.4)) \
    \(num(px)) \(num(py + ps * 1.4)) \
    C\(num(px - ps * 0.2)) \(num(py + ps * 1.4)) \(num(px - ps * 1.05)) \(num(py + ps * 0.72)) \
    \(num(px - ps * 1.05)) \(num(py + ps * 0.05)) \
    C\(num(px - ps * 1.05)) \(num(py - ps * 0.45)) \(num(px - ps * 0.72)) \(num(py - ps * 1.05)) \
    \(num(px)) \(num(py - ps * 1.05)) Z"
              fill="\(mono == nil ? pinFill : "none")" stroke="\(pinEdge)" \
    stroke-width="\(num(sw * (mono == nil ? 0.85 : 1.0)))" stroke-linejoin="round"/>
        <circle cx="\(num(px))" cy="\(num(py + ps * 0.06))" r="\(num(ps * 0.34))" fill="\(pinEdge)"/>
      </g>
    """
}

func write(_ name: String, _ body: String) {
    let url = out.appendingPathComponent(name)
    try? body.data(using: .utf8)?.write(to: url)
    print("wrote \(name)")
}

func doc(_ w: CGFloat, _ h: CGFloat, _ inner: String, title: String) -> String {
    """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \(num(w)) \(num(h))" width="\(num(w))" \
    height="\(num(h))" role="img" aria-label="\(title)">
      <title>\(title)</title>
    \(inner)
    </svg>

    """
}

// ---- wordmark ----------------------------------------------------------------------------
let SIZE: CGFloat = 200
let TRACK: CGFloat = SIZE * 0.02
let wm = wordmark("Etiqo", size: SIZE, tracking: TRACK)
let pad = SIZE * 0.06

for (name, colour, label) in [("etiqo-wordmark.svg", TERRACOTTA, "Etiqo"),
                              ("etiqo-wordmark-white.svg", "#FFFFFF", "Etiqo"),
                              ("etiqo-wordmark-black.svg", INK, "Etiqo")] {
    let body = "  <path d=\"\(wm.d)\" fill=\"\(colour)\" transform=\"translate(\(num(pad)) \(num(pad)))\"/>"
    write(name, doc(wm.w + pad * 2, wm.h + pad * 2, body, title: label))
}

// ---- mark on its own ---------------------------------------------------------------------
let R: CGFloat = 120
let mSize = R * 2 + R * 0.9
write("etiqo-mark.svg", doc(mSize, mSize,
    mark(cx: mSize / 2, cy: mSize / 2 + R * 0.1, r: R, mono: nil), title: "Etiqo mark"))
write("etiqo-mark-white.svg", doc(mSize, mSize,
    mark(cx: mSize / 2, cy: mSize / 2 + R * 0.1, r: R, mono: "#FFFFFF"), title: "Etiqo mark"))
write("etiqo-mark-black.svg", doc(mSize, mSize,
    mark(cx: mSize / 2, cy: mSize / 2 + R * 0.1, r: R, mono: INK), title: "Etiqo mark"))

// ---- horizontal lockup -------------------------------------------------------------------
func lockup(_ colour: String, _ mono: String?, _ name: String) {
    let r = wm.h * 0.44
    let gap = r * 0.62
    let markW = r * 2 + r * 0.7
    let w = markW + gap + wm.w + pad * 2
    let h = max(r * 2.4, wm.h) + pad * 2
    let cy = h / 2
    let body = """
      <g transform="translate(\(num(pad)) 0)">
    \(mark(cx: markW / 2, cy: cy, r: r, mono: mono))
        <path d="\(wm.d)" fill="\(colour)" transform="translate(\(num(markW + gap)) \(num(cy - wm.h / 2)))"/>
      </g>
    """
    write(name, doc(w, h, body, title: "Etiqo"))
}
lockup(TERRACOTTA, nil, "etiqo-lockup.svg")
lockup("#FFFFFF", "#FFFFFF", "etiqo-lockup-white.svg")
lockup(INK, INK, "etiqo-lockup-black.svg")

// ---- stacked lockup ----------------------------------------------------------------------
func stacked(_ colour: String, _ mono: String?, _ name: String) {
    let r = wm.h * 0.62
    let gap = r * 0.42
    let w = max(r * 2.4, wm.w) + pad * 2
    let h = r * 2.3 + gap + wm.h + pad * 2
    let body = """
      <g>
    \(mark(cx: w / 2, cy: pad + r * 1.15, r: r, mono: mono))
        <path d="\(wm.d)" fill="\(colour)" \
    transform="translate(\(num((w - wm.w) / 2)) \(num(pad + r * 2.3 + gap)))"/>
      </g>
    """
    write(name, doc(w, h, body, title: "Etiqo"))
}
stacked(TERRACOTTA, nil, "etiqo-lockup-stacked.svg")
stacked("#FFFFFF", "#FFFFFF", "etiqo-lockup-stacked-white.svg")

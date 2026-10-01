// makeposts2: twenty square Instagram posts, ten layouts.
//
//   swiftc -O Tools/scenes.swift Tools/artkit.swift Tools/ollie.swift Tools/flags.swift \
//          Tools/posts2/main.swift -o posts2
//   posts2 Tools/.posts2.json "<outdir>"
//
// Drawn inside a 1080-tall band of the usual 1080x1920 canvas and cropped on output. Every shared
// helper flips y against the global CH, so rendering into a genuinely square context would put
// everything 840px out of place; working in a band keeps the whole primitive library usable
// unchanged, and the crop costs nothing.

import AppKit
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

let QT: CGFloat = 420                 // top of the square inside the tall canvas
let QS: CGFloat = 1080                // the square's side
func qy(_ v: CGFloat) -> CGFloat { QT + v }

typealias P2 = [String: Any]
func g2(_ r: P2, _ k: String) -> String { r[k] as? String ?? "" }
func c2(_ r: P2, _ k: String, _ fb: String) -> CGColor {
    let v = g2(r, k); return oRGB(v.isEmpty ? fb : v)
}

func fit2(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
          to: CGFloat, gapRatio: CGFloat = 0) -> CTFont {
    var size = from
    while size > to {
        let f = sFont(size, w)
        if hgt2(s, f, width: width, gap: size * gapRatio) <= maxH { return f }
        size -= 2
    }
    return sFont(to, w)
}
func hgt2(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0) -> CGFloat {
    let ps = NSMutableParagraphStyle(); ps.alignment = .center
    ps.lineSpacing = gap; ps.lineBreakMode = .byWordWrapping
    let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps])
    let set = CTFramesetterCreateWithAttributedString(a)
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 50_000), transform: nil)
    let fr = CTFramesetterCreateFrame(set, CFRangeMake(0, 0), path, nil)
    guard let lines = CTFrameGetLines(fr) as? [CTLine], !lines.isEmpty else { return 0 }
    var o = [CGPoint](repeating: .zero, count: lines.count)
    CTFrameGetLineOrigins(fr, CFRangeMake(0, 0), &o)
    var asc: CGFloat = 0, desc: CGFloat = 0
    CTLineGetTypographicBounds(lines[0], &asc, nil, nil)
    CTLineGetTypographicBounds(lines[lines.count - 1], nil, &desc, nil)
    return ceil((o[0].y + asc) - (o[lines.count - 1].y - desc)) + 2
}
func wid2(_ s: String, _ f: CTFont, track: CGFloat = 0) -> CGFloat {
    let a = NSAttributedString(string: s, attributes: [.font: f, .kern: track])
    return ceil(CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(a), []).width)
}

// MARK: - Shared furniture

/// The country tag, matching the reels: soft translucent pill, emoji flag, cream bold caps.
func tag2(_ c: CGContext, _ flag: String, _ country: String, top: CGFloat) {
    let label = country.uppercased()
    var size: CGFloat = 30
    var font = sFont(size, .bold)
    while wid2(label, font, track: 3) > 600 && size > 20 { size -= 2; font = sFont(size, .bold) }
    let tw = wid2(label, font, track: 3)
    let fw: CGFloat = 52, gap: CGFloat = 18, padL: CGFloat = 26, padR: CGFloat = 30
    let bw = padL + fw + gap + tw + padR, bh: CGFloat = 72
    let box = CGRect(x: CW / 2 - bw / 2, y: top, width: bw, height: bh)
    sRect(c, box, bh / 2, oRGB("#000000", 0.42))
    sGlyph(c, flag, at: CGPoint(x: box.minX + padL + fw / 2, y: box.midY - 2), size: 44)
    sText(c, label, font, oRGB("#FFF6EC"), cx: box.minX + padL + fw + gap + tw / 2,
          top: box.midY - CTFontGetAscent(font) * 0.62, width: tw + 40, track: 3)
}

/// Body copy. Always on its own plate or on a clean field — never over a pattern.
@discardableResult
func body2(_ c: CGContext, _ s: String, top: CGFloat, width: CGFloat = 860,
           col: CGColor = oRGB("#FFF6EC", 0.90)) -> CGFloat {
    let f = fit2(s, .medium, width: width, maxH: 230, from: 36, to: 25, gapRatio: 0.26)
    let gap = CTFontGetSize(f) * 0.26
    let h = hgt2(s, f, width: width, gap: gap)
    sText(c, s, f, col, cx: CW / 2, top: top, width: width, gap: gap)
    return top + h
}

func mark2(_ c: CGContext, _ col: CGColor = oRGB("#FFF6EC", 0.42)) {
    sText(c, "ETIQO", sFont(24, .heavy), col, cx: CW / 2, top: qy(1000), width: 400, track: 8)
}

// MARK: - Layouts

func lSlab(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, deep)
    aPattern(c, CGRect(x: 0, y: QT, width: CW, height: QS), .chevron, ink: oRGB("#FFFFFF", 0.05), scale: 1.2)
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(62))
    let head = g2(r, "headline")
    let hf = fit2(head, .heavy, width: 880, maxH: 300, from: 88, to: 50, gapRatio: 0.03)
    let hh = hgt2(head, hf, width: 880, gap: CTFontGetSize(hf) * 0.03)
    // A hard slab behind the type: the whole point of this layout is weight.
    sRect(c, CGRect(x: 74, y: qy(238), width: CW - 148, height: hh + 96), 26, accent)
    sRect(c, CGRect(x: 74, y: qy(238), width: 16, height: hh + 96), 8, aShade(accent, 0.6))
    sText(c, head, hf, oRGB("#17120F"), cx: CW / 2, top: qy(286), width: 860,
          gap: CTFontGetSize(hf) * 0.03)
    body2(c, g2(r, "line1"), top: qy(238) + hh + 158)
    mark2(c)
}

func lDiagonal(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), mid = c2(r, "mid", "#5A3A2A"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, deep)
    sPoly(c, [CGPoint(x: 0, y: qy(760)), CGPoint(x: CW, y: qy(430)),
              CGPoint(x: CW, y: qy(QS)), CGPoint(x: 0, y: qy(QS))], mid)
    sLine(c, CGPoint(x: 0, y: qy(760)), CGPoint(x: CW, y: qy(430)), 10, accent)
    aHalftone(c, CGRect(x: 0, y: qy(640), width: CW, height: 440),
              colour: accent.copy(alpha: 0.4)!, pitch: 26, angle: 0, from: 0.05, to: 1.0)
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(62))
    let head = g2(r, "headline")
    let hf = fit2(head, .heavy, width: 880, maxH: 290, from: 86, to: 48, gapRatio: 0.03)
    sText(c, head, hf, oRGB("#FFF6EC"), cx: CW / 2, top: qy(250), width: 880,
          gap: CTFontGetSize(hf) * 0.03)
    body2(c, g2(r, "line1"), top: qy(800))
    mark2(c)
}

func lMedallion(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, deep)
    aRays(c, at: CGPoint(x: CW / 2, y: qy(330)), count: 26, radius: 820,
          colour: oRGB("#FFFFFF", 0.055))
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(58))
    // The medallion: a die-cut disc with the flag struck into it.
    let ctr = CGPoint(x: CW / 2, y: qy(340))
    aSticker(c, CGPath(ellipseIn: CGRect(x: ctr.x - 150, y: CH - ctr.y - 150, width: 300,
                                         height: 300), transform: nil),
             fill: accent, rim: oRGB("#FFF6EC"), width: 12, drop: 12)
    aStampRing(c, at: ctr, radius: 118, colour: oRGB("#17120F", 0.35), width: 5)
    // The vector table only covers countries that needed a LARGE flag; Andorra and Liberia fell
    // through to theme bands and read as invented flags. At 132px the emoji is well under the
    // 160px bitmap strike, so it is sharp here and always correct.
    sGlyph(c, g2(r, "flag"), at: CGPoint(x: ctr.x, y: ctr.y), size: 132)
    let head = g2(r, "headline")
    let hf = fit2(head, .heavy, width: 880, maxH: 250, from: 80, to: 46, gapRatio: 0.03)
    let hh = hgt2(head, hf, width: 880, gap: CTFontGetSize(hf) * 0.03)
    sText(c, head, hf, oRGB("#FFF6EC"), cx: CW / 2, top: qy(548), width: 880,
          gap: CTFontGetSize(hf) * 0.03)
    body2(c, g2(r, "line1"), top: qy(548) + hh + 42)
    mark2(c)
}

func lScript(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, deep)
    aPattern(c, CGRect(x: 0, y: QT, width: CW, height: QS), .waves, ink: oRGB("#FFFFFF", 0.05), scale: 1.5)
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(58))
    // The phrase is the hero. Native script if the record has one, otherwise the romanisation.
    let native = g2(r, "native"), roman = g2(r, "phrase")
    let hero = native.isEmpty ? roman : native
    var y = qy(210)
    if !hero.isEmpty {
        let f = fit2(hero, .heavy, width: 900, maxH: 220, from: 122, to: 54)
        let h = hgt2(hero, f, width: 900)
        sRect(c, CGRect(x: 90, y: y - 26, width: CW - 180, height: h + 52), 26, oRGB("#000000", 0.26))
        sText(c, hero, f, oRGB("#FFF6EC"), cx: CW / 2, top: y, width: 900)
        y += h + 34
        // Only when the romanisation actually says something the hero did not.
        if !native.isEmpty, !roman.isEmpty, roman != native,
           !g2(r, "headline").lowercased().contains(roman.lowercased()) {
            sText(c, roman, sFont(40, .semibold), accent, cx: CW / 2, top: y, width: 880)
            y += 62
        }
    }
    // Where the phrase IS the headline's first line, that line is dropped: the hero above already
    // said it, and printing it twice reads as a mistake rather than as emphasis.
    var head = g2(r, "headline")
    if !hero.isEmpty {
        let norm = { (t: String) in
            t.lowercased().trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        }
        let lines = head.components(separatedBy: "\n")
        if lines.count > 1, norm(lines[0]) == norm(hero) {
            head = lines.dropFirst().joined(separator: "\n")
        }
    }
    let hf = fit2(head, .heavy, width: 880, maxH: 220, from: 70, to: 42, gapRatio: 0.03)
    let hh = hgt2(head, hf, width: 880, gap: CTFontGetSize(hf) * 0.03)
    sText(c, head, hf, oRGB("#FFF6EC"), cx: CW / 2, top: y + 24, width: 880,
          gap: CTFontGetSize(hf) * 0.03)
    body2(c, g2(r, "line1"), top: y + hh + 66)
    mark2(c)
}

func lNumeral(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, deep)
    aHalftone(c, CGRect(x: 0, y: qy(520), width: CW, height: 560),
              colour: accent.copy(alpha: 0.45)!, pitch: 30, angle: 0, from: 0.05, to: 1.0)
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(58))
    // The first line of the hook, set enormous. Type IS the picture in this one.
    let head = g2(r, "headline")
    let parts = head.components(separatedBy: "\n")
    let big = parts.first ?? head
    let rest = parts.count > 1 ? parts.dropFirst().joined(separator: " ") : ""
    // Both lines at ONE size, the first in accent. Setting only line one huge orphaned phrases
    // like "There is a" as the hero, which is not a hook.
    let both = rest.isEmpty ? big : big + "\n" + rest
    let bf = fit2(both, .heavy, width: 900, maxH: 400, from: 104, to: 52, gapRatio: 0.03)
    let gap = CTFontGetSize(bf) * 0.03
    let bh1 = hgt2(big, bf, width: 900, gap: gap)
    sText(c, big, bf, accent, cx: CW / 2, top: qy(232), width: 900, gap: gap, track: -2)
    var y = qy(232) + bh1 + gap + 6
    if !rest.isEmpty {
        let rh = hgt2(rest, bf, width: 900, gap: gap)
        sText(c, rest, bf, oRGB("#FFF6EC"), cx: CW / 2, top: y, width: 900, gap: gap, track: -2)
        y += rh + 46
    }
    body2(c, g2(r, "line1"), top: max(y, qy(690)))
    mark2(c)
}

func lFrame(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, deep)
    aPattern(c, CGRect(x: 0, y: QT, width: CW, height: QS), .grid, ink: oRGB("#FFFFFF", 0.05))
    // Double keyline, the way a certificate is framed.
    for (inset, w) in [(CGFloat(56), CGFloat(6)), (CGFloat(76), CGFloat(2))] {
        c.setStrokeColor(accent.copy(alpha: inset == 56 ? 0.95 : 0.5)!); c.setLineWidth(w)
        c.stroke(CGRect(x: inset, y: CH - (QT + QS - inset), width: CW - inset * 2,
                        height: QS - inset * 2))
    }
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(112))
    let head = g2(r, "headline")
    let hf = fit2(head, .heavy, width: 800, maxH: 300, from: 82, to: 46, gapRatio: 0.04)
    let hh = hgt2(head, hf, width: 800, gap: CTFontGetSize(hf) * 0.04)
    sText(c, head, hf, oRGB("#FFF6EC"), cx: CW / 2, top: qy(302), width: 800,
          gap: CTFontGetSize(hf) * 0.04)
    sLine(c, CGPoint(x: CW / 2 - 60, y: qy(302) + hh + 44),
          CGPoint(x: CW / 2 + 60, y: qy(302) + hh + 44), 5, accent)
    body2(c, g2(r, "line1"), top: qy(302) + hh + 84, width: 780)
    mark2(c)
}

func lRibbon(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, deep)
    aRays(c, at: CGPoint(x: CW / 2, y: qy(430)), count: 22, radius: 900,
          colour: oRGB("#FFFFFF", 0.05))
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(58))
    let head = g2(r, "headline")
    let hf = fit2(head, .heavy, width: 820, maxH: 250, from: 78, to: 46, gapRatio: 0.03)
    let hh = hgt2(head, hf, width: 820, gap: CTFontGetSize(hf) * 0.03)
    aRibbon(c, CGRect(x: 40, y: qy(268), width: CW - 80, height: hh + 92), colour: accent, notch: 42)
    sText(c, head, hf, oRGB("#17120F"), cx: CW / 2, top: qy(314), width: 820,
          gap: CTFontGetSize(hf) * 0.03)
    body2(c, g2(r, "line1"), top: qy(268) + hh + 152)
    mark2(c)
}

func lHalftone(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), mid = c2(r, "mid", "#5A3A2A"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, mid)
    aHalftone(c, CGRect(x: 0, y: QT, width: CW, height: QS), colour: deep,
              pitch: 34, angle: 0, from: 0.0, to: 1.25)
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(62))
    let head = g2(r, "headline")
    let hf = fit2(head, .heavy, width: 880, maxH: 320, from: 90, to: 50, gapRatio: 0.03)
    let hh = hgt2(head, hf, width: 880, gap: CTFontGetSize(hf) * 0.03)
    sText(c, head, hf, oRGB("#FFF6EC"), cx: CW / 2, top: qy(250), width: 880,
          gap: CTFontGetSize(hf) * 0.03)
    // Body sits on a plate: the halftone field behind it would eat the small type otherwise.
    let f = fit2(g2(r, "line1"), .medium, width: 800, maxH: 220, from: 34, to: 25, gapRatio: 0.26)
    let gap = CTFontGetSize(f) * 0.26
    let bh = hgt2(g2(r, "line1"), f, width: 800, gap: gap)
    sRect(c, CGRect(x: 80, y: qy(250) + hh + 56, width: CW - 160, height: bh + 66), 26,
          oRGB("#14100E", 0.86))
    sText(c, g2(r, "line1"), f, oRGB("#FFF6EC"), cx: CW / 2, top: qy(250) + hh + 88, width: 800,
          gap: gap)
    sRect(c, CGRect(x: 80, y: qy(250) + hh + 56, width: CW - 160, height: 8), 4, accent)
    mark2(c)
}

func lStack(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), mid = c2(r, "mid", "#5A3A2A"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, deep)
    aPattern(c, CGRect(x: 0, y: QT, width: CW, height: QS), .dots, ink: oRGB("#FFFFFF", 0.05))
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(58))
    let head = g2(r, "headline")
    let hf = fit2(head, .heavy, width: 720, maxH: 220, from: 72, to: 42, gapRatio: 0.03)
    let hh = hgt2(head, hf, width: 720, gap: CTFontGetSize(hf) * 0.03)
    let bfo = fit2(g2(r, "line1"), .medium, width: 680, maxH: 200, from: 30, to: 22, gapRatio: 0.26)
    let bgap = CTFontGetSize(bfo) * 0.26
    let bhh = hgt2(g2(r, "line1"), bfo, width: 680, gap: bgap)
    // The card is sized to its contents. A fixed 470px height clipped the longer captions.
    let cardH = hh + bhh + 190
    for (i, off) in [CGFloat(34), CGFloat(17), CGFloat(0)].enumerated() {
        let col = i == 2 ? oRGB("#FFFDF4") : (i == 1 ? aShade(mid, 1.15) : mid)
        sRect(c, CGRect(x: 96 + off, y: qy(238) + off, width: CW - 192 - off * 2,
                        height: cardH - off), 30, col)
    }
    sRect(c, CGRect(x: 130, y: qy(292), width: 90, height: 10), 5, accent)
    sText(c, head, hf, oRGB("#221913"), cx: CW / 2, top: qy(340), width: 720,
          gap: CTFontGetSize(hf) * 0.03)
    sText(c, g2(r, "line1"), bfo, oRGB("#3A2A1A", 0.92), cx: CW / 2, top: qy(340) + hh + 40,
          width: 680, gap: bgap)
    mark2(c)
}

func lKeyline(_ c: CGContext, _ r: P2) {
    let deep = c2(r, "deep", "#2A1B14"), accent = c2(r, "accent", "#E8622F")
    sRect(c, CGRect(x: 0, y: QT, width: CW, height: QS), 0, deep)
    aPattern(c, CGRect(x: 0, y: QT, width: CW, height: QS), .arcs, ink: oRGB("#FFFFFF", 0.045))
    tag2(c, g2(r, "flag"), g2(r, "country"), top: qy(62))
    let box = CGRect(x: 88, y: qy(214), width: CW - 176, height: 560)
    c.setStrokeColor(oRGB("#FFF6EC", 0.55)); c.setLineWidth(3)
    c.stroke(CGRect(x: box.minX, y: CH - box.maxY, width: box.width, height: box.height))
    // Corner ticks, so the keyline reads as a mark rather than a border.
    for (dx, dy) in [(CGFloat(0), CGFloat(0)), (box.width, 0), (0, box.height), (box.width, box.height)] {
        let p = CGPoint(x: box.minX + dx, y: box.minY + dy)
        sLine(c, CGPoint(x: p.x - 26, y: p.y), CGPoint(x: p.x + 26, y: p.y), 7, accent)
        sLine(c, CGPoint(x: p.x, y: p.y - 26), CGPoint(x: p.x, y: p.y + 26), 7, accent)
    }
    let head = g2(r, "headline")
    let hf = fit2(head, .heavy, width: 780, maxH: 300, from: 82, to: 46, gapRatio: 0.04)
    let hh = hgt2(head, hf, width: 780, gap: CTFontGetSize(hf) * 0.04)
    sText(c, head, hf, oRGB("#FFF6EC"), cx: CW / 2, top: box.minY + 74, width: 780,
          gap: CTFontGetSize(hf) * 0.04)
    body2(c, g2(r, "line1"), top: box.minY + 74 + hh + 54, width: 760)
    mark2(c)
}

// MARK: - Driver

let LAYOUTS: [String: (CGContext, P2) -> Void] = [
    "slab": lSlab, "diagonal": lDiagonal, "medallion": lMedallion, "script": lScript,
    "numeral": lNumeral, "frame": lFrame, "ribbon": lRibbon, "halftone": lHalftone,
    "stack": lStack, "keyline": lKeyline,
]

let a2 = CommandLine.arguments
guard a2.count > 2 else {
    FileHandle.standardError.write("usage: <spec.json> <outdir>\n".data(using: .utf8)!); exit(2)
}
let out2 = URL(fileURLWithPath: a2[2])
try? FileManager.default.createDirectory(at: out2, withIntermediateDirectories: true)
guard let raw2 = try? Data(contentsOf: URL(fileURLWithPath: a2[1])),
      let spec2 = try? JSONSerialization.jsonObject(with: raw2) as? [String: Any],
      let posts = spec2["posts"] as? [P2] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!); exit(1)
}
let sp2 = CGColorSpace(name: CGColorSpace.sRGB)!
var n2 = 0
for p in posts {
    guard let draw = LAYOUTS[g2(p, "layout")] else {
        FileHandle.standardError.write("no layout \(g2(p, "layout"))\n".data(using: .utf8)!); continue
    }
    guard let ctx = CGContext(data: nil, width: Int(CW), height: Int(CH), bitsPerComponent: 8,
                              bytesPerRow: 0, space: sp2,
                              bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                          CGBitmapInfo.byteOrder32Big.rawValue) else { continue }
    ctx.setShouldAntialias(true)
    draw(ctx, p)
    guard let full = ctx.makeImage(),
          // The band is at page y 420..1500, which in the y-UP image is 1920-1500 = 420 from the top.
          let sq = full.cropping(to: CGRect(x: 0, y: CH - QT - QS, width: CW, height: QS)) else { continue }
    let url = out2.appendingPathComponent("\(g2(p, "id"))-\(g2(p, "layout")).png")
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL,
              UTType.png.identifier as CFString, 1, nil) else { continue }
    CGImageDestinationAddImage(dest, sq, nil)
    if CGImageDestinationFinalize(dest) { n2 += 1 }
}
print("rendered \(n2) square posts to \(out2.path)")

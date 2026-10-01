// makestory: a seven-part Instagram story, 1080x1920 stills.
//
//   swiftc -O Tools/scenes.swift Tools/artkit.swift Tools/ollie.swift Tools/flags.swift \
//          Tools/device.swift Tools/story/main.swift -o story
//   story <outdir>
//
// A story is watched in order, a few seconds a frame, with a thumb hovering over "next". So it is
// written as one argument in seven beats — hook, problem, cost, two real examples, the shift, the
// ask — rather than seven interchangeable cards. Each frame has ONE idea and reads in about two
// seconds.
//
// Instagram's own chrome sits over the top ~140px (progress bars, avatar) and the bottom ~250px
// (the reply bar). Nothing meaningful goes there.

import AppKit
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

let S_TOP: CGFloat = 300         // first safe line for content
let S_BOT: CGFloat = 1620        // last safe line

func sFit(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
          to: CGFloat, gapRatio: CGFloat = 0) -> CTFont {
    var size = from
    while size > to {
        let f = sFont(size, w)
        if sHgt(s, f, width: width, gap: size * gapRatio) <= maxH { return f }
        size -= 2
    }
    return sFont(to, w)
}
func sHgt(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0) -> CGFloat {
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

/// The progress pips. Seven frames is a lot to ask of someone, so the story shows how far in they
/// are — the same reason a form shows step 3 of 7.
func pips(_ c: CGContext, _ n: Int, of total: Int) {
    let w: CGFloat = 62, gap: CGFloat = 12
    let full = w * CGFloat(total) + gap * CGFloat(total - 1)
    for i in 0..<total {
        let x = CW / 2 - full / 2 + CGFloat(i) * (w + gap)
        sRect(c, CGRect(x: x, y: 196, width: w, height: 7), 4,
              oRGB("#FFF6EC", i <= n ? 0.95 : 0.28))
    }
}

func mark(_ c: CGContext, _ alpha: CGFloat = 0.5) {
    sText(c, "ETIQO", sFont(26, .heavy), oRGB("#FFF6EC", alpha), cx: CW / 2, top: 1690,
          width: 400, track: 9)
}

@discardableResult
func big(_ c: CGContext, _ s: String, top: CGFloat, width: CGFloat = 900, maxH: CGFloat = 560,
         from: CGFloat = 118, to: CGFloat = 54, col: CGColor = oRGB("#FFF6EC")) -> CGFloat {
    let f = sFit(s, .heavy, width: width, maxH: maxH, from: from, to: to, gapRatio: 0.04)
    let gap = CTFontGetSize(f) * 0.04
    let h = sHgt(s, f, width: width, gap: gap)
    sText(c, s, f, col, cx: CW / 2, top: top, width: width, gap: gap, track: -2)
    return top + h
}

@discardableResult
func small(_ c: CGContext, _ s: String, top: CGFloat, width: CGFloat = 840,
           col: CGColor = oRGB("#FFF6EC", 0.88)) -> CGFloat {
    let f = sFit(s, .medium, width: width, maxH: 300, from: 42, to: 28, gapRatio: 0.26)
    let gap = CTFontGetSize(f) * 0.26
    let h = sHgt(s, f, width: width, gap: gap)
    sText(c, s, f, col, cx: CW / 2, top: top, width: width, gap: gap)
    return top + h
}

func ground(_ c: CGContext, _ a: String, _ b: String, rays: Bool = true) {
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp, colors: [oRGB(a), oRGB(b)] as CFArray,
                          locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: CH), end: CGPoint(x: 0, y: 0), options: [])
    }
    if rays {
        aRays(c, at: CGPoint(x: CW / 2, y: 860), count: 24, radius: 1500,
              colour: oRGB("#FFFFFF", 0.045))
    }
    aHalftone(c, CGRect(x: 0, y: 1300, width: CW, height: 620), colour: oRGB(b).copy(alpha: 0.8)!,
              pitch: 30, angle: 0, from: 0.05, to: 1.0)
}

/// A rule card, used for the two example beats. The country is named on it — a rule with no country
/// attached is useless to whoever is reading it.
func ruleCard(_ c: CGContext, flag: String, country: String, rule: String, why: String,
              top: CGFloat, accent: CGColor) {
    let rf = sFit(rule, .heavy, width: 700, maxH: 260, from: 68, to: 40, gapRatio: 0.04)
    let rgap = CTFontGetSize(rf) * 0.04
    let rh = sHgt(rule, rf, width: 700, gap: rgap)
    let wf = sFit(why, .medium, width: 700, maxH: 240, from: 34, to: 25, gapRatio: 0.26)
    let wgap = CTFontGetSize(wf) * 0.26
    let wh = sHgt(why, wf, width: 700, gap: wgap)
    let boxH = 132 + rh + 30 + wh + 56
    let box = CGRect(x: 90, y: top, width: CW - 180, height: boxH)
    aSticker(c, CGPath(roundedRect: CGRect(x: box.minX, y: CH - box.maxY, width: box.width,
                                           height: box.height), cornerWidth: 40, cornerHeight: 40,
                       transform: nil),
             fill: oRGB("#FFFDF4"), rim: oRGB("#FFFDF4"), width: 2, drop: 16)
    sRect(c, CGRect(x: box.minX, y: box.minY, width: box.width, height: 12), 6, accent)
    sGlyph(c, flag, at: CGPoint(x: box.minX + 74, y: box.minY + 78), size: 54)
    sText(c, country.uppercased(), sFont(28, .heavy), oRGB("#8E8270"), cx: box.minX + 306,
          top: box.minY + 62, width: 340, align: .left, track: 3)
    sText(c, rule, rf, oRGB("#221913"), cx: CW / 2, top: box.minY + 132, width: 700, gap: rgap)
    sText(c, why, wf, oRGB("#3A2A1A", 0.9), cx: CW / 2, top: box.minY + 132 + rh + 30,
          width: 700, gap: wgap)
}

// MARK: - The seven beats

func beat1(_ c: CGContext, _ badge: CGImage?) {
    ground(c, "#C0512B", "#3A150A")
    big(c, "You are going\nsomewhere you\nhave never been", top: 380)
    ollie(c, feet: CGPoint(x: CW / 2, y: 1400), scale: 1.25, expr: .happy, pose: .wave,
          rim: oRGB("#FFF6EC"), canvasHeight: CH)
    small(c, "Everything about it is decided before you land.", top: 1470)
}

func beat2(_ c: CGContext, _ badge: CGImage?) {
    ground(c, "#1F5F4F", "#0B241D")
    big(c, "Everywhere has rules\nnobody says out loud", top: 380, maxH: 340)
    // A doorway: the most literal picture of arriving somewhere and not knowing the form.
    let arch = CGRect(x: 340, y: 820, width: 400, height: 500)
    aSticker(c, aArchPath(arch), fill: oRGB("#123A30"), rim: oRGB("#F0E2C8"), width: 20, drop: 12)
    sRect(c, CGRect(x: arch.midX - 8, y: 1080, width: 16, height: 110), 8, oRGB("#E8C36A"))
    small(c, "Locals never explain them, because they have never had to.", top: 1420)
}

func beat3(_ c: CGContext, _ badge: CGImage?) {
    ground(c, "#2F4A6B", "#0D1725")
    big(c, "Getting it wrong\nis quiet", top: 380)
    // Nobody corrects you: a row of figures, all facing away.
    for i in 0..<5 {
        let x = 180 + CGFloat(i) * 180
        sEllipse(c, CGPoint(x: x, y: 1000), 52, 56, oRGB("#44618C"))
        sRect(c, CGRect(x: x - 58, y: 1064, width: 116, height: 190), 54, oRGB("#3A5479"))
    }
    small(c, "Nobody corrects you. They simply adjust, and remember.", top: 1360)
}

func beat4(_ c: CGContext, _ badge: CGImage?) {
    ground(c, "#7A3350", "#2A0F1B")
    big(c, "Like this", top: 360, maxH: 200, from: 96, to: 60)
    ruleCard(c, flag: "🇵🇱", country: "Poland",
             rule: "Say thank you here\nand you just tipped",
             why: "'Dziękuję' as you hand over money means keep the change. If you want change "
                  + "back, state the total you are paying instead.",
             top: 620, accent: oRGB("#DC143C"))
    small(c, "One word. Nobody warns you.", top: 1400)
}

func beat5(_ c: CGContext, _ badge: CGImage?) {
    ground(c, "#B06010", "#331903")
    big(c, "Or this", top: 360, maxH: 200, from: 96, to: 60)
    ruleCard(c, flag: "🇯🇵", country: "Japan",
             rule: "Stand left in Tokyo\nStand right in Osaka",
             why: "The standing side on escalators flips between the two cities. Copy whichever "
                  + "side people are on, and keep the other one clear.",
             top: 620, accent: oRGB("#BC002D"))
    small(c, "Same country. Opposite rule.", top: 1400)
}

func beat6(_ c: CGContext, _ badge: CGImage?) {
    ground(c, "#166B62", "#07211E")
    big(c, "Learn them\nbefore you land", top: 380)
    ollie(c, feet: CGPoint(x: CW / 2, y: 1330), scale: 1.3, expr: .delighted, pose: .armsUp,
          rim: oRGB("#FFF6EC"), canvasHeight: CH)
    small(c, "And you stop being the person the room is working around.", top: 1400)
}

func beat7(_ c: CGContext, _ badge: CGImage?) {
    ground(c, "#C0512B", "#2A1108")
    let wf = sFont(150, .heavy)
    sText(c, "Etiqo", wf, oRGB("#FFF6EC"), cx: CW / 2, top: 400, width: 900, track: -4)
    small(c, "Travel etiquette and language for two hundred countries.", top: 620)
    ollie(c, feet: CGPoint(x: CW / 2, y: 1220), scale: 1.15, expr: .cheeky, pose: .point,
          rim: oRGB("#FFF6EC"), canvasHeight: CH)
    if let badge {
        let bh: CGFloat = 128
        let bw = bh * CGFloat(badge.width) / CGFloat(badge.height)
        c.draw(badge, in: CGRect(x: CW / 2 - bw / 2, y: CH - 1440 - bh / 2, width: bw, height: bh))
    }
    sText(c, "SWIPE UP OR SEARCH ETIQO", sFont(30, .bold), oRGB("#FFD9A8"), cx: CW / 2,
          top: 1560, width: 900, track: 4)
}

// MARK: - Driver

let BEATS: [(CGContext, CGImage?) -> Void] = [beat1, beat2, beat3, beat4, beat5, beat6, beat7]

let sa = CommandLine.arguments
guard sa.count > 1 else {
    FileHandle.standardError.write("usage: <outdir> [badge.svg]\n".data(using: .utf8)!); exit(2)
}
let sout = URL(fileURLWithPath: sa[1])
try? FileManager.default.createDirectory(at: sout, withIntermediateDirectories: true)
let badge = sa.count > 2 ? loadImg(sa[2]) : nil
let ssp = CGColorSpace(name: CGColorSpace.sRGB)!
var made = 0
for (i, draw) in BEATS.enumerated() {
    guard let ctx = CGContext(data: nil, width: Int(CW), height: Int(CH), bitsPerComponent: 8,
                              bytesPerRow: 0, space: ssp,
                              bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                          CGBitmapInfo.byteOrder32Big.rawValue) else { continue }
    ctx.setShouldAntialias(true)
    draw(ctx, badge)
    pips(ctx, i, of: BEATS.count)
    mark(ctx)
    guard let img = ctx.makeImage() else { continue }
    // Named by position only. These are posted in sequence and the filename is the only thing
    // carrying that order, so it stays as short and unambiguous as possible.
    let url = sout.appendingPathComponent("\(i + 1).png")
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL,
              UTType.png.identifier as CFString, 1, nil) else { continue }
    CGImageDestinationAddImage(dest, img, nil)
    if CGImageDestinationFinalize(dest) { made += 1 }
}
print("wrote \(made) story frames to \(sout.path)")

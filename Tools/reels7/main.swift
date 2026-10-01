// makereels7: five techniques the first two hundred reels never used.
//
//   swiftc -O Tools/ollie.swift Tools/scenes.swift Tools/reels7/main.swift -o /tmp/reels7
//
// The earlier sets all animate the same way underneath: something eases in, holds, and a caption
// follows it. Five sets of that is a house style; six is a rut. So each template here changes the
// MECHANIC rather than the furniture — type cut to a beat with the frame kicking on the accent,
// a parallax landscape moving past a character, animation stepped onto threes so it reads as
// hand-made, a hard diagonal wipe, and a slot reel that decelerates into its answer.

import AVFoundation
import AppKit
import CoreGraphics
import CoreText

// The mascot's limbs are #8E3417. On a ground anywhere near that they vanish and the character
// reads as a ball with a face, which is exactly what happened on the Switzerland cut. Every call
// site in this file therefore passes a rim: cream on saturated grounds, dark on paper.
let RIM_LIGHT = oRGB("#FFF6EC")
let RIM_DARK = oRGB("#2A1B14")

let FPS: Int32 = 30
let FRAMES = 198

typealias R7 = [String: Any]
func s7(_ r: R7, _ k: String) -> String { r[k] as? String ?? "" }
func q7(_ f: Int, _ from: Int, _ len: Int) -> CGFloat { min(1, max(0, CGFloat(f - from) / CGFloat(max(1, len)))) }
func back7(_ t: CGFloat, _ o: CGFloat = 2.2) -> CGFloat { let p = min(1, max(0, t)) - 1; return p * p * ((o + 1) * p + o) + 1 }
func ease7(_ t: CGFloat) -> CGFloat { let p = 1 - min(1, max(0, t)); return 1 - p * p * p }
func wob7(_ t: CGFloat, _ a: CGFloat, _ c: CGFloat = 4) -> CGFloat {
    let x = min(1, max(0, t)); return sin(x * .pi * 2 * c) * a * (1 - x)
}
func blink7(_ f: Int) -> CGFloat { let m = f % 98; return m < 5 ? sin(CGFloat(m) / 5 * .pi) : 0 }

func fit7(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
          to: CGFloat, gapRatio: CGFloat = 0) -> CTFont {
    var size = from
    while size > to {
        let f = sFont(size, w)
        let ps = NSMutableParagraphStyle(); ps.alignment = .center
        ps.lineSpacing = size * gapRatio; ps.lineBreakMode = .byWordWrapping
        let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps])
        let set = CTFramesetterCreateWithAttributedString(a)
        if ceil(CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
            CGSize(width: width, height: 5000), nil).height) <= maxH { return f }
        size -= 2
    }
    return sFont(to, w)
}
func hgt7(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0) -> CGFloat {
    let ps = NSMutableParagraphStyle(); ps.alignment = .center
    ps.lineSpacing = gap; ps.lineBreakMode = .byWordWrapping
    let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps])
    let set = CTFramesetterCreateWithAttributedString(a)
    return ceil(CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
        CGSize(width: width, height: 5000), nil).height) + 2
}
func wid7(_ s: String, _ f: CTFont, track: CGFloat = 0) -> CGFloat {
    let a = NSAttributedString(string: s, attributes: [.font: f, .kern: track])
    return ceil(CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(a), []).width)
}

func burst7(_ c: CGContext, progress: CGFloat, at o: CGPoint, n: Int = 60) {
    guard progress > 0, progress < 1.6 else { return }
    let cols = [oRGB("#F5883F"), oRGB("#FFD166"), oRGB("#2FBF6B"), oRGB("#FFF6EC"),
                oRGB("#E8622F"), oRGB("#7FC3E8")]
    let t = progress * 1.5
    for i in 0..<n {
        let ang = -CGFloat.pi / 2 + (sRnd(i * 3) - 0.5) * 2.6
        let sp = 440 + sRnd(i * 7) * 880
        let x = o.x + cos(ang) * sp * t
        let y = o.y + sin(ang) * sp * t + 1700 * t * t
        guard y < CH + 120 else { continue }
        let w = 14 + sRnd(i * 11) * 19
        c.saveGState(); c.setAlpha(min(1, (1.5 - progress) * 1.6))
        c.setFillColor(cols[i % cols.count])
        c.translateBy(x: x, y: CH - y); c.rotate(by: sRnd(i * 5) * 6 + t * 7)
        c.scaleBy(x: 1, y: max(0.15, abs(cos(t * 6 + sRnd(i * 17) * 6))))
        c.fill(CGRect(x: -w / 2, y: -w / 4, width: w, height: w / 2)); c.restoreGState()
    }
}

/// Body copy on a die-cut plate, bottom-anchored inside the caption-safe area.
///
/// Every template used to drop cream type straight onto its own coloured ground. On a halftone or a
/// sunburst that is illegible on a phone at arm's length, whatever the size — the field competes
/// with the letterforms directly. The plate removes the competition, and it costs one rounded rect.
@discardableResult
func caption7(_ c: CGContext, _ text: String, f: Int, at: Int, bottom: CGFloat = 1650,
              width: CGFloat = 940, rim: CGColor = oRGB("#F0E2C8")) -> CGFloat {
    guard !text.isEmpty, f >= at else { return bottom }
    let p = ease7(q7(f, at, 24))
    let bf = fit7(text, .semibold, width: width - 96, maxH: 240, from: 42, to: 30, gapRatio: 0.24)
    let gap = CTFontGetSize(bf) * 0.24
    let bh = hgt7(text, bf, width: width - 96, gap: gap)
    let box = CGRect(x: CW / 2 - width / 2, y: bottom - bh - 56, width: width, height: bh + 56)
    c.saveGState(); c.setAlpha(p)
    aSticker(c, CGPath(roundedRect: CGRect(x: box.minX, y: CH - box.maxY, width: box.width,
                                           height: box.height), cornerWidth: 30, cornerHeight: 30,
                       transform: nil),
             fill: oRGB("#14100E", 0.92), rim: rim, width: 7, drop: 10)
    sText(c, text, bf, oRGB("#FFF6EC"), cx: CW / 2, top: bottom - bh - 26, width: width - 96, gap: gap)
    c.restoreGState()
    return box.minY
}

func chip7(_ c: CGContext, _ s: String, f: Int, ink: CGColor) {
    guard !s.isEmpty else { return }
    let p = back7(q7(f, 2, 16))
    let fo = sFont(34, .bold)
    let w = wid7(s, fo, track: 3) + 70
    let box = CGRect(x: CW / 2 - w / 2, y: 150, width: w, height: 72)
    c.saveGState()
    c.translateBy(x: CW / 2, y: CH - box.midY); c.scaleBy(x: p, y: p)
    c.translateBy(x: -CW / 2, y: -(CH - box.midY))
    sRect(c, box, 36, oRGB("#000000", 0.42))
    sText(c, s, fo, ink, cx: CW / 2, top: box.minY + 16, width: w, track: 3)
    c.restoreGState()
}

// MARK: - 1. Kinetic type
//
// Words land one at a time on a beat, each with its own treatment, and the whole frame kicks on the
// hard ones. Nothing else is on screen until the punchline, which is the point: the motion of the
// type IS the content, and it reads with the sound off.

func tKinetic(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    let words = (r["words"] as? [String]) ?? []
    let beat = (r["beat"] as? NSNumber)?.intValue ?? 15
    let start = 12
    guard !words.isEmpty else { return }

    // Ground cuts colour on the beat rather than fading. A cut has attack; a crossfade has none,
    // and attack is the only thing holding this template together.
    let pal = (r["pal"] as? [String]) ?? ["#C0512B", "#1F5F4F", "#2F4A6B", "#7A3350"]
    let idx = max(0, min(words.count - 1, (f - start) / beat))
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB(pal[idx % pal.count]))

    // Printed ground rather than a flat fill: a halftone gradient, a rotating sunburst and one
    // huge low-contrast flag, so the frame is never an empty colour field at thumbnail size.
    aRays(c, at: CGPoint(x: CW / 2, y: 830), count: 22, radius: 1500,
          colour: oRGB("#FFFFFF", 0.032), spin: CGFloat(f) * 0.006)
    aHalftone(c, CGRect(x: 0, y: 1080, width: CW, height: 840), colour: oRGB("#000000", 0.20),
              pitch: 30, angle: 0, from: 0.05, to: 1.0)
    let fin1 = start + (words.count - 1) * beat
    if let flag = r["flag"] as? String, f < fin1 + 20 {
        // Only while single words are on screen. Once the mascot arrives it stands exactly here,
        // and a 640px flag behind him reads as a red smear rather than as a flag.
        c.saveGState(); c.setAlpha(0.13)
        sGlyph(c, flag, at: CGPoint(x: CW / 2, y: 1310), size: 640)
        c.restoreGState()
    }

    // After the last word, the whole line assembles. One word at a time is the hook; nobody can
    // read a message they only ever saw a fifth of, so the sentence has to exist as a sentence.
    let fin0 = start + (words.count - 1) * beat
    let assemble = fin0 + 20
    if f >= assemble {
        if let flag = r["flag"] as? String {
            c.saveGState(); c.setAlpha(min(1, back7(q7(f, assemble, 16))))
            sGlyph(c, flag, at: CGPoint(x: CW / 2, y: 340), size: 150)
            c.restoreGState()
        }
        // The last single word fades out underneath the phrase rather than being cut. Without this
        // the frame is empty for the few frames the assembled type spends scaling up from nothing.
        let outA = 1 - min(1, CGFloat(f - assemble) / 12)
        if outA > 0.01, let last = words.last {
            let lf = fit7(last, .heavy, width: 960, maxH: 420, from: 190, to: 76)
            let lh = hgt7(last, lf, width: 960)
            c.saveGState(); c.setAlpha(outA)
            sText(c, last, lf, ink, cx: CW / 2, top: 830 - lh / 2, width: 1000, track: -4)
            c.restoreGState()
        }
        let all = words.joined(separator: " ")
        let af = fit7(all, .heavy, width: 940, maxH: 460, from: 132, to: 62, gapRatio: 0.04)
        let ah = hgt7(all, af, width: 940, gap: CTFontGetSize(af) * 0.04)
        let p = 0.55 + 0.45 * back7(q7(f, assemble, 16))
        c.saveGState()
        c.setAlpha(ease7(q7(f, assemble, 10)))
        c.translateBy(x: CW / 2, y: CH - 700); c.scaleBy(x: p, y: p)
        c.translateBy(x: -CW / 2, y: -(CH - 700))
        sText(c, all, af, ink, cx: CW / 2, top: 700 - ah / 2, width: 940,
              gap: CTFontGetSize(af) * 0.04, track: -3)
        c.restoreGState()
        ollie(c, feet: CGPoint(x: CW / 2, y: 1360), scale: 1.2 * back7(q7(f, assemble + 4, 20)),
              expr: .cheeky, pose: .point, blink: blink7(f), rim: RIM_LIGHT, canvasHeight: CH)
        burst7(c, progress: q7(f, assemble, 46) * 1.5, at: CGPoint(x: CW / 2, y: 900))
        caption7(c, s7(r, "line1"), f: f, at: assemble + 16, bottom: 1660, rim: accent)
        aGrain(c, f, alpha: 0.45)
        return
    }

    // Frame kick on every word landing.
    let land = start + idx * beat
    let k = q7(f, land, 8)
    c.saveGState()
    c.translateBy(x: wob7(k, 20, 2.5) * (sRnd(idx * 5) - 0.5) * 2,
                  y: wob7(k, 17, 2.5) * (sRnd(idx * 9) - 0.5) * 2)

    // One word at a time, dead centre. The outgoing word blows past the camera rather than fading,
    // which is what keeps the cut feeling like a hit instead of a dissolve.
    for i in max(0, idx - 1)...idx where f >= start + i * beat {
        let at = start + i * beat
        let age = CGFloat(f - at) / CGFloat(beat)
        let w = words[i]
        let isLast = i == words.count - 1
        let fo = fit7(w, .heavy, width: 960, maxH: 420, from: 190, to: 76)
        let hh = hgt7(w, fo, width: 960)
        let cy: CGFloat = 830
        var scale = back7(q7(f, at, 11), 2.6)
        var alpha: CGFloat = 1
        if !isLast, age > 1 {                       // being replaced: rush toward the lens
            scale = 1 + (age - 1) * 3.4
            alpha = max(0, 1 - (age - 1) * 4.5)
        }
        guard alpha > 0.01 else { continue }
        c.saveGState()
        c.setAlpha(alpha)
        c.translateBy(x: CW / 2, y: CH - cy); c.scaleBy(x: scale, y: scale)
        if i % 3 == 2 { c.rotate(by: (1 - ease7(q7(f, at, 11))) * -0.34) }
        c.translateBy(x: -CW / 2, y: -(CH - cy))
        // Every third word gets a slab behind it, so the rhythm is visual as well as temporal.
        if i % 3 == 1 {
            let ww = wid7(w, fo, track: -4)
            // Die-cut slab, so the accent word reads as a physical object on the poster.
            aSticker(c, CGPath(roundedRect: CGRect(x: CW / 2 - ww / 2 - 40,
                                                   y: CH - (cy + hh / 2 - 6),
                                                   width: ww + 80, height: hh - 12),
                               cornerWidth: 20, cornerHeight: 20, transform: nil),
                     fill: accent, rim: oRGB("#FFFDF7"), width: 14, drop: 12)
            sText(c, w, fo, oRGB("#17120F"), cx: CW / 2, top: cy - hh / 2, width: 1000, track: -4)
        } else {
            sText(c, w, fo, ink, cx: CW / 2, top: cy - hh / 2, width: 1000, track: -4)
        }
        c.restoreGState()
    }
    c.restoreGState()

    aGrain(c, f, alpha: 0.45)
}

// MARK: - 2. Parallax journey
//
// Three layers at three speeds behind a character who stays put. The reason this reads as motion
// and a scrolling background does not is the speed RATIO — the near layer has to move several times
// faster than the far one or the eye reads it as one flat sheet sliding.

func tJourney(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    let t = CGFloat(f)
    let sky = oRGB(s7(r, "sky").isEmpty ? "#2A4A6B" : s7(r, "sky"))
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp, colors: [sky, oRGB("#12222B")] as CFArray,
                          locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: CH), end: CGPoint(x: 0, y: 0), options: [])
    }
    // Sun and its halftone glow sit behind everything, unmoving — the anchor the layers slide past.
    aRays(c, at: CGPoint(x: 780, y: 620), count: 26, radius: 900, colour: oRGB("#FFD9A0", 0.10),
          spin: t * 0.004)
    sEllipse(c, CGPoint(x: 780, y: 600), 132, 132, oRGB("#FFE6BC", 0.92))
    aHalftone(c, CGRect(x: 0, y: 700, width: CW, height: 620), colour: oRGB("#0B1A22", 0.5),
              pitch: 26, angle: 0, from: 0.1, to: 1.0)
    // Far hills.
    for i in 0..<10 {
        let x = (CGFloat(i) * 340 - t * 0.5).truncatingRemainder(dividingBy: 3400)
        let xx = x < -340 ? x + 3400 : x
        sEllipse(c, CGPoint(x: xx, y: 1180), 300, 190, oRGB("#1D3A44"))
    }
    // Mid buildings.
    for i in 0..<14 {
        let x = (CGFloat(i) * 250 - t * 1.9).truncatingRemainder(dividingBy: 3500)
        let xx = x < -250 ? x + 3500 : x
        let h = 260 + sRnd(i * 3) * 330
        sRect(c, CGRect(x: xx, y: 1260 - h, width: 165, height: h), 10, oRGB("#26343E"))
        for k in 0..<3 {
            sRect(c, CGRect(x: xx + 24 + CGFloat(k) * 48, y: 1300 - h, width: 30, height: 40), 6,
                  oRGB("#E8C36A", 0.55))
        }
    }
    // Ground, torn like cut paper rather than ruled, and near foreground running fast.
    aTornEdge(c, y: 1264, colour: oRGB("#6B4B31"), seed: 4, above: false, amp: 20)
    sRect(c, CGRect(x: 0, y: 1260, width: CW, height: 12), 0, oRGB("#835C3C"))
    // A road, dashed and scrolling, plus scrub on the verge. The first cut left four hundred pixels
    // of flat brown under the character, which is where the eye goes when there is nothing to see.
    sRect(c, CGRect(x: 0, y: 1330, width: CW, height: 92), 0, oRGB("#5A4028"))
    for i in 0..<14 {
        let x = (CGFloat(i) * 240 - t * 6.2).truncatingRemainder(dividingBy: 3360)
        let xx = x < -240 ? x + 3360 : x
        sRect(c, CGRect(x: xx, y: 1370, width: 120, height: 12), 6, oRGB("#C6B394", 0.5))
    }
    for i in 0..<12 {
        let x = (CGFloat(i) * 300 - t * 6.2).truncatingRemainder(dividingBy: 3600)
        let xx = x < -300 ? x + 3600 : x
        sEllipse(c, CGPoint(x: xx, y: 1470), 90, 34, oRGB("#4E3722"))
        for k in 0..<3 {
            let bx = xx - 40 + CGFloat(k) * 40
            sEllipse(c, CGPoint(x: bx, y: 1452), 26, 30, oRGB("#3E5C33"))
        }
    }
    // Flags planted along the way, on the near layer so they sweep past.
    let flags = (r["flags"] as? [String]) ?? []
    for (i, fl) in flags.enumerated() {
        let x = (CGFloat(i) * 620 + 400 - t * 6.2).truncatingRemainder(dividingBy: CGFloat(max(1, flags.count)) * 620)
        let xx = x < -160 ? x + CGFloat(flags.count) * 620 : x
        guard xx > -160, xx < CW + 160 else { continue }
        sLine(c, CGPoint(x: xx, y: 1300), CGPoint(x: xx, y: 1060), 11, oRGB("#C6B394"))
        sGlyph(c, fl, at: CGPoint(x: xx + 66, y: 1058), size: 132)
    }

    // Ollie rolls on the spot: the spin, the bob and the squash at the bottom of each bounce all
    // run off one phase, so the roll and the landing agree.
    let phase = t * 0.16
    let bounce = abs(sin(phase)) * 46
    ollie(c, feet: CGPoint(x: 330, y: 1292 - bounce), scale: 1.34 * back7(q7(f, 4, 22)),
          expr: .delighted, pose: .idle, lean: sin(phase) * 0.1, blink: blink7(f),
          spin: t * 0.09, squash: bounce < 6 ? 0.1 : -bounce / 900, rim: RIM_LIGHT, canvasHeight: CH)

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 900, maxH: 240, from: 84, to: 46, gapRatio: 0.02)
    let hp = back7(q7(f, 20, 22))
    c.saveGState(); c.setAlpha(min(1, hp))
    let hh = sText(c, head, hf, ink, cx: CW / 2, top: 300, width: 900,
                   gap: CTFontGetSize(hf) * 0.02)
    c.restoreGState()
    _ = hh
    caption7(c, s7(r, "line1"), f: f, at: 96, bottom: 1660)
    aGrain(c, f, alpha: 0.4)
}

// MARK: - 3. Stop motion
//
// Every value is quantised onto threes and given a small per-hold offset. That offset is the whole
// trick: real stop motion boils slightly because a hand replaced the puppet each frame, and without
// it stepped animation just looks like a dropped frame rate.

func tStopMotion(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    let step = 3
    let sf = (f / step) * step
    let seed = sf / step
    let jx = (sRnd(seed * 7) - 0.5) * 5
    let jy = (sRnd(seed * 13) - 0.5) * 5

    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB(s7(r, "paper").isEmpty ? "#EFE4D0" : s7(r, "paper")))
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .terrazzo,
             ink: oRGB("#C2AE8E", 0.45), scale: 1.1)
    // Two torn bands, re-torn on every hold so the edges crawl the way real cut paper does.
    aTornEdge(c, y: 268, colour: oRGB(s7(r, "band").isEmpty ? "#C0512B" : s7(r, "band")),
              seed: seed, above: true, amp: 30)
    aTornEdge(c, y: 1440, colour: aShade(oRGB(s7(r, "band").isEmpty ? "#C0512B" : s7(r, "band")), 0.62),
              seed: seed &+ 77, above: false, amp: 26)

    c.saveGState()
    c.translateBy(x: jx, y: jy)

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 880, maxH: 300, from: 92, to: 48, gapRatio: 0.02)
    let hh = hgt7(head, hf, width: 880, gap: CTFontGetSize(hf) * 0.02)
    // Type arrives a word-block at a time, on the step grid.
    if sf > 12 {
        c.saveGState()
        let p = back7(q7(sf, 12, 12))
        c.translateBy(x: CW / 2, y: CH - (420 + hh / 2)); c.scaleBy(x: p, y: p)
        c.translateBy(x: -CW / 2, y: -(CH - (420 + hh / 2)))
        sText(c, head, hf, oRGB("#2A1B14"), cx: CW / 2, top: 420, width: 880,
              gap: CTFontGetSize(hf) * 0.02)
        c.restoreGState()
    }

    // The prop card flips in with a stepped rotation.
    if sf > 42, let flag = r["flag"] as? String {
        let p = back7(q7(sf, 42, 15))
        let ang = (1 - ease7(q7(sf, 42, 15))) * 1.1
        c.saveGState()
        c.translateBy(x: 810, y: CH - 940); c.rotate(by: ang - 0.06); c.scaleBy(x: p, y: p)
        c.translateBy(x: -810, y: -(CH - 940))
        aSticker(c, CGPath(roundedRect: CGRect(x: 640, y: CH - 1090, width: 340,
                                               height: 300), cornerWidth: 22, cornerHeight: 22,
                           transform: nil),
                 fill: oRGB("#FFFDF7"), rim: oRGB("#2A1B14"), width: 10, drop: 14)
        sRect(c, CGRect(x: 640, y: 790, width: 340, height: 16), 8, accent)
        sGlyph(c, flag, at: CGPoint(x: 810, y: 950), size: 168)
        c.restoreGState()
    }

    ollie(c, feet: CGPoint(x: 380, y: 1380), scale: 1.24 * back7(q7(sf, 24, 15)),
          expr: sf > 90 ? .delighted : .thinking, pose: sf > 90 ? .armsUp : .idle,
          lean: (sRnd(seed * 17) - 0.5) * 0.05, blink: blink7(sf), rim: RIM_DARK, canvasHeight: CH)
    c.restoreGState()

    let body = s7(r, "line1")
    if !body.isEmpty, sf > 108 {
        let bf = fit7(body, .medium, width: 880, maxH: 190, from: 40, to: 27, gapRatio: 0.24)
        let bh = hgt7(body, bf, width: 880, gap: CTFontGetSize(bf) * 0.24)
        sText(c, body, bf, oRGB("#FFF6EC", 0.95), cx: CW / 2 + jx, top: 1560 + (200 - bh) / 2,
              width: 880,
              gap: CTFontGetSize(bf) * 0.24)
    }
    // Heavier grain than anywhere else: this is the one template pretending to be photographed.
    aGrain(c, f, alpha: 0.75)
}

// MARK: - 4. Diagonal wipe
//
// The wrong answer fills the frame, then a hard diagonal edge sweeps it away. Drawn as two full
// compositions with the second clipped to the advancing wedge, so the edge is a real cut rather
// than a cross-fade — the whole point is that it has a hard boundary.

func tWipe(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    let at = 74
    let sweep = ease7(q7(f, at, 26))

    // Ground and content are separated deliberately. The first cut drew both compositions in place
    // and clipped one, so mid-wipe the two labels sat on top of each other and read as garbage.
    // The wedge now carries only the GROUND; the content pushes across with it.
    func ground(_ good: Bool) {
        sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0,
              good ? oRGB("#14513A") : oRGB("#5E1414"))
        aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), good ? .arcs : .stripes,
                 ink: oRGB("#FFFFFF", good ? 0.07 : 0.05), scale: 1.2)
        aHalftone(c, CGRect(x: 0, y: 1000, width: CW, height: 920),
                  colour: oRGB("#000000", 0.22), pitch: 28, angle: 0, from: 0.05, to: 1.0)
    }

    func content(_ good: Bool, dx: CGFloat) {
        guard abs(dx) < CW * 1.2 else { return }
        c.saveGState()
        c.translateBy(x: dx, y: 0)
        let label = good ? s7(r, "right") : s7(r, "wrong")
        let lf = fit7(label, .heavy, width: 900, maxH: 300, from: 96, to: 50, gapRatio: 0.02)
        let lh = hgt7(label, lf, width: 900, gap: CTFontGetSize(lf) * 0.02)
        sText(c, label, lf, oRGB("#FFF6EC"), cx: CW / 2, top: 600, width: 900,
              gap: CTFontGetSize(lf) * 0.02)
        let badge = CGPoint(x: CW / 2, y: 600 + lh + 130)
        let rr: CGFloat = 96
        aSticker(c, CGPath(ellipseIn: CGRect(x: badge.x - rr, y: CH - badge.y - rr,
                                             width: rr * 2, height: rr * 2), transform: nil),
                 fill: good ? oRGB("#2FBF6B") : oRGB("#E23B3B"), rim: oRGB("#FFFDF7"),
                 width: 16, drop: 12)
        c.setStrokeColor(oRGB("#FFFFFF")); c.setLineWidth(rr * 0.2)
        c.setLineCap(.round); c.setLineJoin(.round)
        let y = CH - badge.y
        if good {
            c.move(to: CGPoint(x: badge.x - rr * 0.42, y: y + rr * 0.04))
            c.addLine(to: CGPoint(x: badge.x - rr * 0.10, y: y - rr * 0.30))
            c.addLine(to: CGPoint(x: badge.x + rr * 0.44, y: y + rr * 0.32))
        } else {
            c.move(to: CGPoint(x: badge.x - rr * 0.34, y: y - rr * 0.34))
            c.addLine(to: CGPoint(x: badge.x + rr * 0.34, y: y + rr * 0.34))
            c.move(to: CGPoint(x: badge.x + rr * 0.34, y: y - rr * 0.34))
            c.addLine(to: CGPoint(x: badge.x - rr * 0.34, y: y + rr * 0.34))
        }
        c.strokePath()
        ollie(c, feet: CGPoint(x: CW / 2, y: 1610), scale: 1.32,
              expr: good ? .delighted : .shocked, pose: good ? .armsUp : .shrug,
              lean: good ? 0 : wob7(q7(f, 40, 26), 0.08), blink: blink7(f), rim: RIM_LIGHT, canvasHeight: CH)
        c.restoreGState()
    }

    ground(false)
    if sweep > 0.001 {
        c.saveGState()
        // A wedge with a slanted leading edge, extended past the frame so no corner is missed.
        let x = -600 + sweep * (CW + 1200)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -700, y: -200))
        p.addLine(to: CGPoint(x: x, y: -200))
        p.addLine(to: CGPoint(x: x + 420, y: CH + 200))
        p.addLine(to: CGPoint(x: -700, y: CH + 200))
        p.closeSubpath()
        c.addPath(p); c.clip()
        ground(true)
        c.restoreGState()
        c.setStrokeColor(oRGB("#FFD166")); c.setLineWidth(16)
        c.move(to: CGPoint(x: x, y: CH + 200)); c.addLine(to: CGPoint(x: x + 420, y: -200))
        c.strokePath()
    }
    content(false, dx: -sweep * CW * 1.15)
    content(true, dx: (1 - sweep) * CW * 1.15)
    caption7(c, s7(r, "line1"), f: f, at: at + 34, bottom: 1660, rim: oRGB("#FFD166"))
    if sweep > 0.98 { burst7(c, progress: q7(f, at + 26, 46) * 1.5, at: CGPoint(x: CW / 2, y: 900)) }

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 900, maxH: 210, from: 74, to: 42, gapRatio: 0.02)
    c.saveGState(); c.setAlpha(ease7(q7(f, 4, 18)))
    sText(c, head, hf, oRGB("#FFF6EC"), cx: CW / 2, top: 230, width: 900,
          gap: CTFontGetSize(hf) * 0.02)
    c.restoreGState()
    aGrain(c, f, alpha: 0.38)
}

// MARK: - 5. Slot reel
//
// Flags rattle past in a window and decelerate onto the answer. The deceleration is the whole
// effect: a reel that stops abruptly reads as a cut, and one that eases in linearly reads as a
// carousel. It has to overshoot slightly and settle.

func tSlot(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    let flags = (r["flags"] as? [String]) ?? []
    guard !flags.isEmpty else { return }
    let cell: CGFloat = 350
    let win = CGRect(x: CW / 2 - 262, y: 540, width: 524, height: cell)

    // Cabinet, not a card: a patterned ground, a sunburst behind the window and a die-cut bezel.
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0,
          oRGB(s7(r, "deep").isEmpty ? "#062041" : s7(r, "deep")))
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .grid, ink: oRGB("#FFFFFF", 0.05), scale: 1)
    aRays(c, at: CGPoint(x: CW / 2, y: 670), count: 24, radius: 1300, colour: oRGB("#FFFFFF", 0.07),
          spin: CGFloat(f) * 0.008)
    aHalftone(c, CGRect(x: 0, y: 1150, width: CW, height: 770), colour: accent.copy(alpha: 0.45)!,
              pitch: 30, angle: 0, from: 0.1, to: 1.0)
    aSticker(c, CGPath(roundedRect: CGRect(x: win.minX - 26, y: CH - win.maxY - 26,
                                           width: win.width + 52, height: win.height + 52),
                       cornerWidth: 46, cornerHeight: 46, transform: nil),
             fill: oRGB("#0E0B09"), rim: oRGB("#F0E2C8"), width: 14, drop: 14)
    sRect(c, win, 32, oRGB("#17120F"))

    // Position eases from fast to stopped, with a small settle at the end.
    let spin = ease7(q7(f, 6, 84))
    let total = CGFloat(flags.count) * cell * 3
    var pos = spin * total + wob7(q7(f, 90, 26), 16, 2)
    pos = pos.truncatingRemainder(dividingBy: CGFloat(flags.count) * cell)

    c.saveGState()
    c.addPath(CGPath(roundedRect: CGRect(x: win.minX, y: CH - win.maxY, width: win.width,
                                         height: win.height), cornerWidth: 32, cornerHeight: 32,
                     transform: nil))
    c.clip()
    for k in -2...2 {
        for (i, fl) in flags.enumerated() {
            let y = win.midY - pos + CGFloat(i) * cell + CGFloat(k) * CGFloat(flags.count) * cell
            guard y > win.minY - cell, y < win.maxY + cell else { continue }
            sGlyph(c, fl, at: CGPoint(x: win.midX, y: y), size: 236)
        }
    }
    c.restoreGState()

    // Window furniture: a bright frame and a centre line, so the eye knows where the answer lands.
    c.setStrokeColor(accent); c.setLineWidth(10)
    c.addPath(CGPath(roundedRect: CGRect(x: win.minX, y: CH - win.maxY, width: win.width,
                                         height: win.height), cornerWidth: 32, cornerHeight: 32,
                     transform: nil))
    c.strokePath()
    for s in [CGFloat(-1), CGFloat(1)] {
        sPoly(c, [CGPoint(x: win.midX + s * (win.width / 2 + 34), y: win.midY),
                  CGPoint(x: win.midX + s * (win.width / 2 + 76), y: win.midY - 30),
                  CGPoint(x: win.midX + s * (win.width / 2 + 76), y: win.midY + 30)], accent)
    }

    if f > 96 {
        burst7(c, progress: q7(f, 96, 48) * 1.5, at: CGPoint(x: CW / 2, y: win.midY))
    }

    ollie(c, feet: CGPoint(x: CW / 2, y: 1400), scale: 1.18 * back7(q7(f, 2, 22)),
          expr: f > 96 ? .delighted : .thinking, pose: f > 96 ? .armsUp : .chin,
          blink: blink7(f), rim: RIM_LIGHT, canvasHeight: CH)

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 900, maxH: 210, from: 78, to: 44, gapRatio: 0.02)
    c.saveGState(); c.setAlpha(ease7(q7(f, 2, 18)))
    sText(c, head, hf, ink, cx: CW / 2, top: 250, width: 900, gap: CTFontGetSize(hf) * 0.02)
    c.restoreGState()

    caption7(c, s7(r, "line1"), f: f, at: 104, bottom: 1660, rim: accent)
    aGrain(c, f, alpha: 0.36)
}


// MARK: - 6. Isometric diorama
//
// Blocks stack into a terraced plateau and the whole thing orbits. Depth is the point: five sets of
// reels have put the mascot in FRONT of a flat ground, and none has put it ON something.

func tIso(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    // A near-neutral ground on purpose: terraces in the country's own colour vanish against a
    // field of the same hue, which is exactly what the first cut of this template did.
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#171316"))
    aHalftone(c, CGRect(x: 0, y: 1100, width: CW, height: 820),
              colour: oRGB(s7(r, "deep").isEmpty ? "#3E1109" : s7(r, "deep")).copy(alpha: 0.9)!,
              pitch: 30, angle: 0, from: 0.1, to: 1.0)
    aRays(c, at: CGPoint(x: CW / 2, y: 1000), count: 20, radius: 1500,
          colour: oRGB("#FFFFFF", 0.045), spin: CGFloat(f) * 0.0022)
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .dots, ink: oRGB("#FFFFFF", 0.05),
             scale: 1.3)

    // Orbit: shearing x by a slow sine reads as a turntable without a camera model.
    let orbit = sin(CGFloat(f) * 0.021) * 74
    c.saveGState()
    c.translateBy(x: orbit, y: 0)

    // Terraces rise in sequence, each easing past its resting height and settling.
    let tiers: [(CGFloat, CGFloat, CGFloat)] = [(0, 620, 140), (1, 460, 124), (2, 330, 112)]
    for (i, t) in tiers.enumerated() {
        let p = back7(q7(f, 8 + i * 9, 22), 1.9)
        guard p > 0.001 else { continue }
        let w = t.1, h = t.2
        let topY = 1080 - CGFloat(i) * 118
        c.saveGState()
        c.translateBy(x: 0, y: (1 - p) * -540)
        aIsoBlock(c, top: CGPoint(x: CW / 2, y: topY), w: w, h: h,
                  colour: aTint(oRGB(s7(r, "accent").isEmpty ? "#F5883F" : s7(r, "accent")),
                                CGFloat(2 - i) * 0.22))
        c.restoreGState()
    }

    // Little blocks scattered on the top tier, so the plateau reads as a place.
    if let flags = r["flags"] as? [String] {
        for (i, fl) in flags.prefix(4).enumerated() {
            let p = back7(q7(f, 46 + i * 7, 20))
            guard p > 0.001 else { continue }
            let ax = CW / 2 + [-238, 238, -140, 148][i]
            let ay: CGFloat = [1140, 1140, 1080, 1080][i]
            c.saveGState(); c.setAlpha(min(1, p))
            sLine(c, CGPoint(x: ax, y: ay), CGPoint(x: ax, y: ay - 110 * p), 8, oRGB("#FFFFFF", 0.7))
            sGlyph(c, fl, at: CGPoint(x: ax + 40, y: ay - 100 * p), size: 76 * p)
            c.restoreGState()
        }
    }

    // Ollie stands on the top face, bobbing gently.
    let bob = sin(CGFloat(f) * 0.07) * 12
    ollie(c, feet: CGPoint(x: CW / 2, y: 928 - bob), scale: 1.05 * back7(q7(f, 40, 24)),
          expr: .delighted, pose: .armsUp, blink: blink7(f), rim: RIM_LIGHT, canvasHeight: CH)
    c.restoreGState()

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 920, maxH: 300, from: 90, to: 48, gapRatio: 0.02)
    c.saveGState(); c.setAlpha(ease7(q7(f, 6, 20)))
    sText(c, head, hf, ink, cx: CW / 2, top: 300, width: 920, gap: CTFontGetSize(hf) * 0.02)
    c.restoreGState()

    caption7(c, s7(r, "line1"), f: f, at: 92, bottom: 1660, rim: accent)
    aGrain(c, f, alpha: 0.35)
}

// MARK: - 7. Passport seal
//
// A page, then a rubber stamp slams onto it and rocks. The single most recognisable travel graphic
// there is, and no earlier set had the circular type to draw it.

func tSeal(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    let inked0 = oRGB(s7(r, "accent").isEmpty ? "#C0512B" : s7(r, "accent"))
    let paper = oRGB("#F0E6D2")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, paper)
    // Guilloche: the fine wave pattern on every security document.
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .waves, ink: oRGB("#B9A583", 0.5), scale: 1.5)
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .grid, ink: oRGB("#B9A583", 0.28), scale: 1.1)
    sRect(c, CGRect(x: 54, y: 54, width: CW - 108, height: CH - 108), 0, oRGB("#00000000", 0))
    c.setStrokeColor(oRGB("#8E7A5E", 0.6)); c.setLineWidth(5)
    c.stroke(CGRect(x: 54, y: 54, width: CW - 108, height: CH - 108))

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 880, maxH: 260, from: 84, to: 46, gapRatio: 0.02)
    c.saveGState(); c.setAlpha(ease7(q7(f, 4, 18)))
    sText(c, head, hf, oRGB("#3A2A1A"), cx: CW / 2, top: 250, width: 880,
          gap: CTFontGetSize(hf) * 0.02)
    c.restoreGState()

    // The stamp: falls from above the frame, overshoots, rocks twice, settles askew.
    let land = 52
    let drop = q7(f, land - 12, 14)
    if f > land - 12 {
        let inked = oRGB(s7(r, "accent").isEmpty ? "#C0512B" : s7(r, "accent"))
        let settle = q7(f, land, 30)
        let y = 880 - (1 - ease7(drop)) * 1500
        let scale = 1 + (1 - ease7(drop)) * 0.5
        let tilt: CGFloat = -0.16 + wob7(settle, 0.10, 2)
        c.saveGState()
        c.translateBy(x: CW / 2, y: CH - y); c.rotate(by: tilt); c.scaleBy(x: scale, y: scale)
        c.translateBy(x: -CW / 2, y: -(CH - y))
        let ctr = CGPoint(x: CW / 2, y: y)
        aStampRing(c, at: ctr, radius: 292, colour: inked, width: 13)
        // Top arc reads left-to-right from twelve o'clock; the bottom arc needs a negative spread
        // to run the same way round, which is the whole reason the first cut came out mirrored.
        aRingText(c, s7(r, "country").uppercased(), centre: ctr, radius: 232,
                  font: sFont(52, .heavy), colour: inked, start: 0, spread: 2.0)
        aRingText(c, "ETIQO — \(s7(r, "sealfoot").uppercased())", centre: ctr, radius: 230,
                  font: sFont(31, .bold), colour: inked, start: .pi, spread: -2.5, flip: true)
        sGlyph(c, s7(r, "flag"), at: CGPoint(x: ctr.x, y: ctr.y - 44), size: 168)
        sText(c, s7(r, "phrase"), sFont(56, .heavy), inked, cx: ctr.x, top: ctr.y + 52, width: 420)
        // Ink bleed: halftone inside the ring, heavier at the rim.
        c.saveGState()
        c.addPath(CGPath(ellipseIn: CGRect(x: ctr.x - 292, y: CH - ctr.y - 292, width: 584,
                                           height: 584), transform: nil))
        c.clip()
        aHalftone(c, CGRect(x: ctr.x - 292, y: ctr.y - 292, width: 584, height: 584),
                  colour: inked.copy(alpha: 0.16)!, pitch: 17, angle: 0.5, from: 1.0, to: 0.2)
        c.restoreGState()
        c.restoreGState()
        if f >= land, f < land + 8 {
            // Dust kicked out by the impact.
            burst7(c, progress: q7(f, land, 30) * 0.7, at: CGPoint(x: CW / 2, y: 880), n: 26)
        }
    }

    ollie(c, feet: CGPoint(x: 866, y: 1436), scale: 0.92 * back7(q7(f, 20, 22)),
          expr: f > land ? .delighted : .thinking, pose: f > land ? .armsUp : .idle,
          lean: f >= land && f < land + 10 ? wob7(q7(f, land, 12), 0.14) : 0,
          blink: blink7(f), rim: RIM_DARK, canvasHeight: CH)

    // The one template that keeps ink on paper: a dark plate on a passport page would read as a
    // sticker slapped over the document, which is the opposite of what the design is doing.
    let body = s7(r, "line1")
    if !body.isEmpty {
        let p = ease7(q7(f, 102, 26))
        let bf = fit7(body, .semibold, width: 880, maxH: 240, from: 44, to: 30, gapRatio: 0.24)
        let gap = CTFontGetSize(bf) * 0.24
        let bh = hgt7(body, bf, width: 880, gap: gap)
        c.saveGState(); c.setAlpha(p)
        let card = CGRect(x: 90, y: 1640 - bh - 44, width: CW - 180, height: bh + 48)
        sRect(c, card, 24, oRGB("#FFFDF4", 0.96))
        sRect(c, CGRect(x: card.minX, y: card.minY, width: card.width, height: 9), 5, inked0)
        sText(c, body, bf, oRGB("#2A1B14"), cx: CW / 2, top: 1640 - bh - 20, width: 880, gap: gap)
        c.restoreGState()
    }
    aGrain(c, f, alpha: 0.42)
}

// MARK: - 8. Postcard
//
// A card flies in from depth and lands askew, with real postal furniture on it. The perforated
// stamp and the postmark are what sell it — a plain rounded rect is just a card.

func tPostcard(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    let deep = oRGB(s7(r, "deep").isEmpty ? "#061D41" : s7(r, "deep"))
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, deep)
    aRays(c, at: CGPoint(x: CW / 2, y: 900), count: 24, radius: 1400,
          colour: oRGB("#FFFFFF", 0.055), spin: CGFloat(f) * 0.004)
    aHalftone(c, CGRect(x: 0, y: 1100, width: CW, height: 820),
              colour: oRGB(s7(r, "accent").isEmpty ? "#0748B0" : s7(r, "accent"), 0.5),
              pitch: 30, angle: 0, from: 0.1, to: 1.0)

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 900, maxH: 200, from: 76, to: 44, gapRatio: 0.02)
    c.saveGState(); c.setAlpha(ease7(q7(f, 4, 16)))
    sText(c, head, hf, ink, cx: CW / 2, top: 210, width: 900, gap: CTFontGetSize(hf) * 0.02)
    c.restoreGState()

    // Flight: from small and rotated to large and slightly askew.
    // Ollie goes behind the card, so the card lands in front of him and he reads as holding it up.
    ollie(c, feet: CGPoint(x: 856, y: 800), scale: 1.02 * back7(q7(f, 8, 22)),
          expr: .happy, pose: .armsUp, blink: blink7(f), rim: RIM_LIGHT, canvasHeight: CH)

    let fly = back7(q7(f, 16, 30), 1.6)
    guard fly > 0.001 else { return }
    let cw: CGFloat = 900, ch: CGFloat = 660
    let cx = CW / 2, cy: CGFloat = 940
    c.saveGState()
    c.translateBy(x: cx, y: CH - cy)
    c.rotate(by: -0.05 + (1 - ease7(q7(f, 16, 30))) * 0.9)
    c.scaleBy(x: fly, y: fly)
    c.translateBy(x: -cx, y: -(CH - cy))

    let card = CGRect(x: cx - cw / 2, y: cy - ch / 2, width: cw, height: ch)
    aSticker(c, CGPath(roundedRect: CGRect(x: card.minX, y: CH - card.maxY, width: cw, height: ch),
                       cornerWidth: 18, cornerHeight: 18, transform: nil),
             fill: oRGB("#FFFDF4"), rim: oRGB("#FFFDF4"), width: 2, drop: 22)
    // Divider and address rules: the back of a real postcard.
    sLine(c, CGPoint(x: cx + 30, y: card.minY + 40), CGPoint(x: cx + 30, y: card.maxY - 40), 4,
          oRGB("#C6BBA4"))
    for i in 0..<4 {
        let y = card.minY + 330 + CGFloat(i) * 62
        sLine(c, CGPoint(x: cx + 90, y: y), CGPoint(x: card.maxX - 60, y: y), 4, oRGB("#C6BBA4"))
    }
    // Postage stamp, perforated, carrying the flag.
    let st = CGRect(x: card.maxX - 236, y: card.minY + 54, width: 176, height: 210)
    aStamp(c, st, paper: oRGB(s7(r, "accent").isEmpty ? "#0748B0" : s7(r, "accent")),
           ground: oRGB("#FFFDF4"), teeth: 22)
    sGlyph(c, s7(r, "flag"), at: CGPoint(x: st.midX, y: st.midY - 14), size: 104)
    sText(c, s7(r, "country").uppercased(), sFont(20, .heavy), oRGB("#FFFFFF"), cx: st.midX,
          top: st.maxY - 48, width: st.width, track: 1)
    // Postmark, overlapping the stamp the way a real cancellation does.
    let pmP = back7(q7(f, 62, 18))
    if pmP > 0.001 {
        c.saveGState(); c.setAlpha(min(1, pmP) * 0.72)
        let pm = CGPoint(x: st.minX - 30, y: st.midY + 46)
        c.saveGState()
        c.translateBy(x: pm.x, y: CH - pm.y); c.rotate(by: -0.22); c.scaleBy(x: pmP, y: pmP)
        c.translateBy(x: -pm.x, y: -(CH - pm.y))
        aStampRing(c, at: pm, radius: 104, colour: oRGB("#2A2A2A"), width: 6)
        aRingText(c, "ETIQO · TRAVEL WELL ·", centre: pm, radius: 78, font: sFont(21, .bold),
                  colour: oRGB("#2A2A2A"), spread: 4.0)
        sText(c, s7(r, "sealfoot"), sFont(24, .heavy), oRGB("#2A2A2A"), cx: pm.x, top: pm.y - 14,
              width: 180)
        c.restoreGState(); c.restoreGState()
    }
    // The handwritten side.
    let note = s7(r, "note")
    if !note.isEmpty {
        let nw = cw / 2 - 64
        let nf = fit7(note, .medium, width: nw, maxH: 450, from: 40, to: 23, gapRatio: 0.26)
        c.saveGState(); c.setAlpha(ease7(q7(f, 54, 24)))
        sText(c, note, nf, oRGB("#3A2A1A"), cx: cx - cw / 4 - 8, top: card.minY + 76,
              width: nw, gap: CTFontGetSize(nf) * 0.26)
        c.restoreGState()
    }
    c.restoreGState()

    caption7(c, s7(r, "line1"), f: f, at: 106, bottom: 1660, rim: accent)
    aGrain(c, f, alpha: 0.3)
}

// MARK: - 9. Arch reveal
//
// An architectural frame with shutters that draw back. The doorway is the oldest "you have arrived"
// image there is, and it gives a phrase somewhere to be revealed rather than merely faded up.

func tArch(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    let deep = oRGB(s7(r, "deep").isEmpty ? "#381015" : s7(r, "deep"))
    let acc = oRGB(s7(r, "accent").isEmpty ? "#B1293C" : s7(r, "accent"))
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, deep)
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .chevron, ink: oRGB("#FFFFFF", 0.06),
             scale: 1.2, phase: 0)
    aHalftone(c, CGRect(x: 0, y: 1200, width: CW, height: 720), colour: acc.copy(alpha: 0.55)!,
              pitch: 28, angle: 0, from: 0.15, to: 1.0)

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 900, maxH: 190, from: 74, to: 42, gapRatio: 0.02)
    c.saveGState(); c.setAlpha(ease7(q7(f, 4, 16)))
    sText(c, head, hf, ink, cx: CW / 2, top: 190, width: 900, gap: CTFontGetSize(hf) * 0.02)
    c.restoreGState()

    let arch = CGRect(x: 210, y: 470, width: 660, height: 900)
    let path = aArchPath(arch)

    // What is behind the doors.
    c.saveGState()
    c.addPath(path); c.clip()
    // Parchment behind the doors, not another shade of the country colour. Cream type on a tinted
    // red interior was the least readable thing in the set.
    sRect(c, arch, 0, oRGB("#E6D3AC"))
    aRays(c, at: CGPoint(x: arch.midX, y: arch.maxY), count: 18, radius: 1200,
          colour: aShade(acc, 0.9).copy(alpha: 0.08)!, spin: CGFloat(f) * 0.005)
    sGlyph(c, s7(r, "flag"), at: CGPoint(x: arch.midX, y: arch.minY + 250), size: 230)
    // A two-word phrase is one line and a phrase like "Obrigadu / Obrigada" is two, so the gloss
    // is placed from the MEASURED height rather than from a constant that only suited one of them.
    let ph = s7(r, "phrase")
    var subTop = arch.minY + 560
    if !ph.isEmpty {
        let pf = fit7(ph, .heavy, width: arch.width - 70, maxH: 210, from: 92, to: 40)
        let phH = hgt7(ph, pf, width: arch.width - 70)
        c.saveGState(); c.setAlpha(ease7(q7(f, 74, 22)))
        sText(c, ph, pf, aShade(acc, 0.52), cx: arch.midX, top: arch.minY + 410,
              width: arch.width - 70)
        c.restoreGState()
        subTop = arch.minY + 410 + phH + 26
    }
    let sub = s7(r, "phrasesub")
    if !sub.isEmpty {
        let sf = fit7(sub, .semibold, width: arch.width - 240, maxH: 110, from: 33, to: 23,
                      gapRatio: 0.2)
        c.saveGState(); c.setAlpha(ease7(q7(f, 86, 22)))
        sText(c, sub, sf, oRGB("#5A4636"), cx: arch.midX, top: subTop, width: arch.width - 240,
              gap: CTFontGetSize(sf) * 0.2)
        c.restoreGState()
    }
    // Shutters draw back, each with a panelled face.
    let open = ease7(q7(f, 40, 34))
    for side in [CGFloat(-1), CGFloat(1)] {
        c.saveGState()
        c.translateBy(x: side * open * (arch.width / 2 + 30), y: 0)
        let leaf = CGRect(x: side < 0 ? arch.minX : arch.midX, y: arch.minY,
                          width: arch.width / 2, height: arch.height)
        sRect(c, leaf, 0, aShade(acc, 0.78))
        sRect(c, leaf.insetBy(dx: 34, dy: 60), 12, aShade(acc, 0.60))
        sLine(c, CGPoint(x: leaf.midX, y: arch.minY + 60),
              CGPoint(x: leaf.midX, y: arch.maxY - 60), 5, aShade(acc, 0.45))
        // A vertical handle. Two ring pulls at head height read as a pair of eyes, which is not
        // what a door should look like.
        let hx = side < 0 ? arch.midX - 40 : arch.midX + 40
        sRect(c, CGRect(x: hx - 8, y: 900, width: 16, height: 120), 8, oRGB("#E8C36A"))
        c.restoreGState()
    }
    c.restoreGState()

    // The frame itself, drawn as a die-cut so it sits proud of the ground.
    aSticker(c, path, fill: oRGB("#00000000", 0), rim: oRGB("#F0E2C8"), width: 26, drop: 12)
    // Keystone.
    sRect(c, CGRect(x: arch.midX - 44, y: arch.minY - 34, width: 88, height: 74), 10,
          oRGB("#F0E2C8"))

    if open > 0.96 { burst7(c, progress: q7(f, 74, 46) * 1.4, at: CGPoint(x: arch.midX, y: 900), n: 44) }

    // Beside the doorway rather than in it: standing in the opening covers the phrase the whole
    // template exists to reveal.
    ollie(c, feet: CGPoint(x: 942, y: 1400), scale: 0.82 * back7(q7(f, 96, 22)),
          expr: .delighted, pose: .wave, blink: blink7(f), rim: RIM_LIGHT, canvasHeight: CH)

    caption7(c, s7(r, "line1"), f: f, at: 108, bottom: 1680, rim: oRGB("#F0E2C8"))
    aGrain(c, f, alpha: 0.3)
}

// MARK: - Driver

let a7 = CommandLine.arguments
guard a7.count > 2 else { FileHandle.standardError.write("usage: <spec> <outdir>\n".data(using: .utf8)!); exit(2) }
let od7 = URL(fileURLWithPath: a7[2])
try? FileManager.default.createDirectory(at: od7, withIntermediateDirectories: true)
guard let raw = try? Data(contentsOf: URL(fileURLWithPath: a7[1])),
      let spec = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
      let reels = spec["reels"] as? [R7] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!); exit(1)
}
let csp7 = CGColorSpace(name: CGColorSpace.sRGB)!
let only7: Set<String>? = ProcessInfo.processInfo.environment["ONLY"]
    .map { Set($0.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }) }

var n7 = 0
for r in reels {
    let id = s7(r, "id"), tpl = s7(r, "tpl")
    if let only7, !only7.contains(id) { continue }
    let url = od7.appendingPathComponent("\(id)-\(tpl).mp4")
    try? FileManager.default.removeItem(at: url)
    guard let w = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { continue }
    let inp = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(CW), AVVideoHeightKey: Int(CH),
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000,
                                          AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
    inp.expectsMediaDataInRealTime = false
    let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: inp,
        sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                                      kCVPixelBufferWidthKey as String: Int(CW),
                                      kCVPixelBufferHeightKey as String: Int(CH)])
    w.add(inp); w.startWriting(); w.startSession(atSourceTime: .zero)
    let ink = oRGB(s7(r, "ink").isEmpty ? "#FFF6EC" : s7(r, "ink"))
    let accent = oRGB(s7(r, "accent").isEmpty ? "#F5883F" : s7(r, "accent"))
    var frame = 0
    while frame < FRAMES {
        guard inp.isReadyForMoreMediaData else { usleep(1200); continue }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
        guard let buf = pb else { break }
        CVPixelBufferLockBaseAddress(buf, [])
        guard let c = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(CW), height: Int(CH),
                                bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buf),
                                space: csp7, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                                         CGBitmapInfo.byteOrder32Big.rawValue) else { break }
        c.setShouldAntialias(true)
        switch tpl {
        case "kinetic":    tKinetic(c, r, f: frame, ink: ink, accent: accent)
        case "journey":    tJourney(c, r, f: frame, ink: ink, accent: accent)
        case "stopmotion": tStopMotion(c, r, f: frame, ink: ink, accent: accent)
        case "wipe":       tWipe(c, r, f: frame, ink: ink, accent: accent)
        case "slot":       tSlot(c, r, f: frame, ink: ink, accent: accent)
        case "iso":        tIso(c, r, f: frame, ink: ink, accent: accent)
        case "seal":       tSeal(c, r, f: frame, ink: ink, accent: accent)
        case "postcard":   tPostcard(c, r, f: frame, ink: ink, accent: accent)
        case "arch":       tArch(c, r, f: frame, ink: ink, accent: accent)
        case "splitflap":  tSplitFlap(c, r, f: frame, ink: ink, accent: accent)
        case "ticket":     tTicket(c, r, f: frame, ink: ink, accent: accent)
        default: break
        }
        // Country attribution is composited on afterwards for every reel, not just three of the
        // eleven templates, so the per-template chip is gone.
        CVPixelBufferUnlockBaseAddress(buf, [])
        ad.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: FPS))
        frame += 1
    }
    inp.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    w.finishWriting { sem.signal() }; sem.wait()
    if w.status == .completed { n7 += 1 }
    else { FileHandle.standardError.write("FAILED \(id): \(String(describing: w.error))\n".data(using: .utf8)!) }
}
print("rendered \(n7) reels to \(od7.path)")

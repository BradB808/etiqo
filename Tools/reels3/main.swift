// makereels3 renders the Ollie reel set described by reels3.json.
//
//   swiftc -O Tools/ollie.swift Tools/reels3/main.swift -o /tmp/reels3
//   /tmp/reels3 "<dir>/reels3.json" "<dir>"
//
// Set two used emoji as its cast, which was a low bar. This set has a drawn mascot instead, and
// every template is built so that OLLIE does the acting: it recoils at the wrong answer, points at
// the list, spins to land on a country, holds the card up. The text is the payload, the character
// is the reason anyone watches to the end.
//
// Deliberately no shared templates with set two. Same content library, different countries,
// different beats, so the two sets can run side by side without reading as reruns.

import AVFoundation
import AppKit
import CoreGraphics
import CoreText

let W: CGFloat = 1080
let H: CGFloat = 1920
let FPS: Int32 = 30
let FRAMES = 192
let SAFE_TOP: CGFloat = 290
let SAFE_BOT: CGFloat = 1560

// MARK: - Type

func fnt(_ size: CGFloat, _ w: NSFont.Weight) -> CTFont {
    let base = NSFont.systemFont(ofSize: size, weight: w)
    if let d = base.fontDescriptor.withDesign(.rounded) {
        return CTFontCreateWithFontDescriptor(d as CTFontDescriptor, size, nil)
    }
    return base as CTFont
}

func paraStyle(_ a: NSTextAlignment, _ gap: CGFloat) -> NSMutableParagraphStyle {
    let p = NSMutableParagraphStyle()
    p.alignment = a; p.lineSpacing = gap; p.lineBreakMode = .byWordWrapping
    return p
}

func measure(_ s: String, _ f: CTFont, width: CGFloat, align: NSTextAlignment = .center,
             gap: CGFloat = 0, track: CGFloat = 0) -> CGSize {
    let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: paraStyle(align, gap),
                                                       .kern: track])
    let set = CTFramesetterCreateWithAttributedString(a)
    let z = CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
                                                         CGSize(width: width, height: 6000), nil)
    return CGSize(width: ceil(z.width), height: ceil(z.height) + 2)
}

@discardableResult
func label(_ c: CGContext, _ s: String, _ f: CTFont, _ col: CGColor, cx: CGFloat, top: CGFloat,
           width: CGFloat, align: NSTextAlignment = .center, gap: CGFloat = 0,
           track: CGFloat = 0) -> CGFloat {
    let a = NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: col,
                                                       .paragraphStyle: paraStyle(align, gap),
                                                       .kern: track])
    let set = CTFramesetterCreateWithAttributedString(a)
    let z = CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
                                                         CGSize(width: width, height: 6000), nil)
    let h = ceil(z.height) + 2
    let r = CGRect(x: cx - width / 2, y: H - top - h, width: width, height: h)
    CTFrameDraw(CTFramesetterCreateFrame(set, CFRangeMake(0, 0), CGPath(rect: r, transform: nil), nil), c)
    return h
}

/// Shrinks until it fits. `oneLine` measures the UNWRAPPED width, for single tokens that must not
/// break — a lesson from set two, where a Russian greeting wrapped mid-word.
func fitted(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
            to: CGFloat, gapRatio: CGFloat = 0, track: CGFloat = 0, oneLine: Bool = false) -> CTFont {
    var size = from
    while size > to {
        let f = fnt(size, w)
        if oneLine {
            if measure(s, f, width: 100_000, track: track).width <= width { return f }
        } else if measure(s, f, width: width, gap: size * gapRatio, track: track).height <= maxH {
            return f
        }
        size -= 2
    }
    return fnt(to, w)
}

// MARK: - Easing

func clamp01(_ t: CGFloat) -> CGFloat { min(1, max(0, t)) }
func cue(_ f: Int, _ from: Int, _ len: Int) -> CGFloat { clamp01(CGFloat(f - from) / CGFloat(max(1, len))) }
func outBack(_ t: CGFloat, _ o: CGFloat = 1.9) -> CGFloat {
    let p = clamp01(t) - 1; return p * p * ((o + 1) * p + o) + 1
}
func outCubic(_ t: CGFloat) -> CGFloat { let p = 1 - clamp01(t); return 1 - p * p * p }
func wobble(_ t: CGFloat, _ amp: CGFloat, _ cycles: CGFloat = 4) -> CGFloat {
    let x = clamp01(t); return sin(x * .pi * 2 * cycles) * amp * (1 - x)
}
func rnd(_ n: Int) -> CGFloat { let x = sin(Double(n) * 12.9898) * 43758.5453; return CGFloat(x - x.rounded(.down)) }

// MARK: - Furniture

func card(_ c: CGContext, _ r: CGRect, _ rad: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(roundedRect: CGRect(x: r.minX, y: H - r.maxY, width: r.width, height: r.height),
                     cornerWidth: rad, cornerHeight: rad, transform: nil))
    c.fillPath()
}

func glyph(_ c: CGContext, _ s: String, at p: CGPoint, size: CGFloat, alpha: CGFloat = 1,
           rot: CGFloat = 0) {
    guard alpha > 0.01, size > 1 else { return }
    let a = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size)])
    let line = CTLineCreateWithAttributedString(a)
    let b = CTLineGetBoundsWithOptions(line, [])
    c.saveGState(); c.setAlpha(alpha)
    c.translateBy(x: p.x, y: H - p.y); c.rotate(by: rot)
    c.textPosition = CGPoint(x: -b.width / 2, y: -b.height / 2 - b.minY)
    CTLineDraw(line, c); c.restoreGState()
}

func tickCross(_ c: CGContext, at p: CGPoint, r rr: CGFloat, good: Bool, scale: CGFloat) {
    guard scale > 0.02 else { return }
    let r = rr * scale
    c.setFillColor(good ? oRGB("#2FBF6B") : oRGB("#E23B3B"))
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - r, y: H - p.y - r, width: r * 2, height: r * 2), transform: nil))
    c.fillPath()
    c.setStrokeColor(oRGB("#FFFFFF")); c.setLineWidth(r * 0.19)
    c.setLineCap(.round); c.setLineJoin(.round)
    let y = H - p.y
    if good {
        c.move(to: CGPoint(x: p.x - r * 0.42, y: y + r * 0.04))
        c.addLine(to: CGPoint(x: p.x - r * 0.10, y: y - r * 0.30))
        c.addLine(to: CGPoint(x: p.x + r * 0.44, y: y + r * 0.32))
    } else {
        c.move(to: CGPoint(x: p.x - r * 0.34, y: y - r * 0.34)); c.addLine(to: CGPoint(x: p.x + r * 0.34, y: y + r * 0.34))
        c.move(to: CGPoint(x: p.x + r * 0.34, y: y - r * 0.34)); c.addLine(to: CGPoint(x: p.x - r * 0.34, y: y + r * 0.34))
    }
    c.strokePath()
}

func sparkle(_ c: CGContext, progress: CGFloat, at o: CGPoint, accent: CGColor, n: Int = 24) {
    guard progress > 0 else { return }
    let cols = [accent, oRGB("#FFD166"), oRGB("#2FBF6B"), oRGB("#FFFFFF")]
    for i in 0..<n {
        let ang = rnd(i * 3) * .pi * 2
        let d = (120 + rnd(i * 7) * 380) * outCubic(progress)
        let x = o.x + cos(ang) * d
        let y = o.y + sin(ang) * d * 0.75 + progress * progress * 220
        let s = 11 + rnd(i * 11) * 15
        c.saveGState(); c.setAlpha(clamp01(1.25 - progress)); c.setFillColor(cols[i % cols.count])
        c.translateBy(x: x, y: H - y); c.rotate(by: ang + progress * 7)
        c.fill(CGRect(x: -s / 2, y: -s / 4, width: s, height: s / 2)); c.restoreGState()
    }
}

func backdrop(_ c: CGContext, _ top: CGColor, _ bot: CGColor, frame: Int) {
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp, colors: [top, bot] as CFArray, locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: 0), options: [])
    }
    let t = CGFloat(frame) / CGFloat(FRAMES)
    let cx = W * 0.5 + sin(t * .pi * 2) * 130, cy = H * 0.34 + cos(t * .pi * 2) * 100
    if let g = CGGradient(colorsSpace: sp, colors: [top.copy(alpha: 0.5)!, top.copy(alpha: 0)!] as CFArray,
                          locations: [0, 1]) {
        c.drawRadialGradient(g, startCenter: CGPoint(x: cx, y: H - cy), startRadius: 0,
                             endCenter: CGPoint(x: cx, y: H - cy), endRadius: 600, options: [])
    }
}

func chip(_ c: CGContext, _ s: String, _ ink: CGColor, frame: Int) {
    guard !s.isEmpty else { return }
    let p = outBack(cue(frame, 2, 16))
    let f = fnt(36, .bold)
    let w = measure(s, f, width: 900, track: 3).width + 72
    let box = CGRect(x: W / 2 - w / 2, y: SAFE_TOP - 112, width: w, height: 78)
    c.saveGState()
    c.translateBy(x: W / 2, y: H - box.midY); c.scaleBy(x: p, y: p)
    c.translateBy(x: -W / 2, y: -(H - box.midY))
    card(c, box, 39, ink.copy(alpha: 0.16)!)
    label(c, s, f, ink.copy(alpha: 0.95)!, cx: W / 2, top: box.minY + 19, width: w, track: 3)
    c.restoreGState()
}

func mark(_ c: CGContext, _ ink: CGColor, frame: Int) {
    label(c, "ETIQO", fnt(32, .heavy), ink.copy(alpha: outCubic(cue(frame, 10, 22)) * 0.8)!,
          cx: W / 2, top: SAFE_BOT + 96, width: 600, track: 7)
}

/// Ollie's ambient life: a slow breath, and a blink roughly every three seconds.
func breath(_ frame: Int) -> CGFloat { sin(CGFloat(frame) * 0.062) * 9 }
func blinkAt(_ frame: Int) -> CGFloat {
    let m = frame % 96
    return m < 5 ? sin(CGFloat(m) / 5 * .pi) : 0
}

typealias Reel = [String: Any]
func S(_ r: Reel, _ k: String) -> String { r[k] as? String ?? "" }

// MARK: - Templates

/// Ollie holds a card with the rule on it.
func tSign(_ c: CGContext, _ r: Reel, f: Int, ink: CGColor, accent: CGColor) {
    let head = S(r, "headline")
    let hf = fitted(head, .heavy, width: 780, maxH: 330, from: 82, to: 44, gapRatio: 0.02, track: -1.2)
    let hs = measure(head, hf, width: 780, gap: 82 * 0.02, track: -1.2)
    let cardH = hs.height + 150
    let pop = outBack(cue(f, 22, 22))
    // The card is positioned FROM Ollie's raised hands rather than from the top of the frame, so
    // it actually reads as held. Placing both against the frame edge left a card floating in
    // space with a character standing unrelatedly beneath it.
    let feetY = SAFE_BOT - 250
    let ollieScale: CGFloat = 1.0
    let handY = feetY - (150 + 46 + 128) * ollieScale
    let cardTop = max(SAFE_TOP + 40, handY - cardH + 26)

    if pop > 0.02 {
        c.saveGState()
        let mid = cardTop + cardH / 2
        c.translateBy(x: W / 2, y: H - mid); c.scaleBy(x: pop, y: pop)
        c.translateBy(x: -W / 2, y: -(H - mid))
        card(c, CGRect(x: 110, y: cardTop, width: W - 220, height: cardH), 46, oRGB("#FFF6EC"))
        card(c, CGRect(x: 110, y: cardTop, width: W - 220, height: 14), 7, accent)
        label(c, head, hf, oRGB("#22140C"), cx: W / 2, top: cardTop + 84, width: 780,
              gap: CTFontGetSize(hf) * 0.02, track: -1.2)
        c.restoreGState()
    }

    let inP = outBack(cue(f, 4, 24))
    let react = cue(f, 92, 26)
    ollie(c, feet: CGPoint(x: W / 2, y: feetY + breath(f)), scale: ollieScale * inP,
          expr: f > 92 ? .cheeky : .happy, pose: .armsUp, lean: wobble(react, 0.05),
          blink: blinkAt(f), canvasHeight: H)

    let body = S(r, "line1")
    if !body.isEmpty {
        let p = outCubic(cue(f, 104, 26))
        let bf = fitted(body, .medium, width: 900, maxH: 200, from: 42, to: 28, gapRatio: 0.24)
        let bh = measure(body, bf, width: 900, gap: CTFontGetSize(bf) * 0.24).height
        c.saveGState(); c.setAlpha(p)
        label(c, body, bf, ink.copy(alpha: 0.88)!, cx: W / 2,
              top: SAFE_BOT - bh - 8 + (1 - p) * 20, width: 900, gap: CTFontGetSize(bf) * 0.24)
        c.restoreGState()
    }
}

/// Something wrong appears, Ollie recoils, then it flips right and Ollie celebrates.
func tReact(_ c: CGContext, _ r: Reel, f: Int, ink: CGColor, accent: CGColor) {
    let head = S(r, "headline")
    let hf = fitted(head, .heavy, width: 900, maxH: 230, from: 80, to: 46, gapRatio: 0.02, track: -1.2)
    let hp = outCubic(cue(f, 2, 18))
    c.saveGState(); c.setAlpha(hp)
    let hh = label(c, head, hf, ink, cx: W / 2, top: SAFE_TOP + 6, width: 900,
                   gap: CTFontGetSize(hf) * 0.02, track: -1.2)
    c.restoreGState()

    let flipAt = 96
    let good = f >= flipAt
    let boxTop = SAFE_TOP + 20 + hh + 44
    let inP = outBack(cue(f, 26, 22))
    if inP > 0.02 {
        let shakeX = good ? 0 : wobble(cue(f, 52, 28), 22)
        let flip = outBack(cue(f, flipAt, 20))
        let sc = good ? (0.9 + 0.1 * flip) : 1
        let txt = good ? S(r, "right") : S(r, "wrong")
        let tf = fitted(txt, good ? .bold : .semibold, width: 720, maxH: 300, from: 50, to: 30,
                        gapRatio: 0.22)
        let ts = measure(txt, tf, width: 720, gap: CTFontGetSize(tf) * 0.22)
        let boxH = ts.height + 150
        let box = CGRect(x: 110 + shakeX, y: boxTop, width: W - 220, height: boxH)
        c.saveGState()
        c.setAlpha(min(1, inP))
        let mid = boxTop + boxH / 2
        c.translateBy(x: W / 2, y: H - mid); c.scaleBy(x: sc, y: sc); c.translateBy(x: -W / 2, y: -(H - mid))
        card(c, box, 44, good ? oRGB("#2FBF6B", 0.24) : oRGB("#E23B3B", 0.24))
        label(c, txt, tf, ink, cx: W / 2, top: boxTop + 66, width: 720, gap: CTFontGetSize(tf) * 0.22)
        c.restoreGState()
        tickCross(c, at: CGPoint(x: box.maxX - 20, y: boxTop + 6), r: 54, good: good,
                  scale: outBack(cue(f, good ? flipAt + 8 : 48, 18)))
        if good { sparkle(c, progress: cue(f, flipAt + 8, 44),
                          at: CGPoint(x: box.maxX - 20, y: boxTop + 6), accent: accent) }
    }

    let expr: OllieExpr = f < 46 ? .neutral : (good ? .delighted : .shocked)
    ollie(c, feet: CGPoint(x: W / 2, y: SAFE_BOT + 30 + breath(f)), scale: 1.0 * outBack(cue(f, 6, 24)),
          expr: expr, pose: good ? .armsUp : .idle,
          lean: good ? 0 : wobble(cue(f, 52, 28), 0.09), blink: blinkAt(f), canvasHeight: H)
}

/// The globe does the one thing only a globe can: spins, slows, and lands on a fact.
func tSpin(_ c: CGContext, _ r: Reel, f: Int, ink: CGColor, accent: CGColor) {
    // Fast at first, easing to a stop — a constant spin reads as a loading spinner.
    let t = outCubic(cue(f, 4, 74))
    let spin = t * .pi * 8
    let stopped = f > 80
    ollie(c, feet: CGPoint(x: W / 2, y: SAFE_TOP + 640), scale: 1.35,
          expr: stopped ? .delighted : .neutral, pose: stopped ? .armsUp : .idle,
          blink: blinkAt(f), spin: spin,
          squash: stopped ? wobble(cue(f, 80, 26), 0.09, 2) : 0, canvasHeight: H)
    if stopped { sparkle(c, progress: cue(f, 82, 46), at: CGPoint(x: W / 2, y: SAFE_TOP + 340),
                         accent: accent) }

    let head = S(r, "headline")
    let hf = fitted(head, .heavy, width: 920, maxH: 330, from: 92, to: 48, gapRatio: 0.02, track: -1.4)
    let hp = outBack(cue(f, 84, 22))
    c.saveGState(); c.setAlpha(min(1, hp))
    let hh = label(c, head, hf, ink, cx: W / 2, top: SAFE_TOP + 700, width: 920,
                   gap: CTFontGetSize(hf) * 0.02, track: -1.4)
    c.restoreGState()

    let body = S(r, "line1")
    if !body.isEmpty {
        let p = outCubic(cue(f, 112, 26))
        let bf = fitted(body, .medium, width: 880, maxH: 240, from: 42, to: 28, gapRatio: 0.24)
        c.saveGState(); c.setAlpha(p)
        label(c, body, bf, ink.copy(alpha: 0.85)!, cx: W / 2, top: SAFE_TOP + 700 + hh + 44,
              width: 880, gap: CTFontGetSize(bf) * 0.24)
        c.restoreGState()
    }
}

/// Ollie points, and items land one at a time beside the pointing hand.
func tTeach(_ c: CGContext, _ r: Reel, f: Int, ink: CGColor, accent: CGColor) {
    let head = S(r, "headline")
    let hf = fitted(head, .heavy, width: 900, maxH: 250, from: 80, to: 44, gapRatio: 0.02, track: -1.2)
    let hp = outCubic(cue(f, 2, 18))
    c.saveGState(); c.setAlpha(hp)
    let hh = label(c, head, hf, ink, cx: W / 2, top: SAFE_TOP + 6, width: 900,
                   gap: CTFontGetSize(hf) * 0.02, track: -1.2)
    c.restoreGState()

    let items = r["items"] as? [String] ?? []
    var y = SAFE_TOP + 26 + hh + 46
    for (i, it) in items.enumerated() {
        let at = 34 + i * 22
        let p = outBack(cue(f, at, 22))
        guard p > 0.02 else { y += 150; continue }
        let itf = fitted(it, .semibold, width: 560, maxH: 160, from: 40, to: 26, gapRatio: 0.2)
        let its = measure(it, itf, width: 560, gap: CTFontGetSize(itf) * 0.2)
        let boxH = its.height + 62
        let dx = (1 - outCubic(cue(f, at, 22))) * 420
        let box = CGRect(x: 250 + dx, y: y, width: W - 330, height: boxH)
        c.saveGState(); c.setAlpha(min(1, p))
        card(c, box, 26, ink.copy(alpha: 0.13)!)
        c.setFillColor(accent)
        c.addPath(CGPath(ellipseIn: CGRect(x: box.minX + 26, y: H - box.midY - 20, width: 40, height: 40),
                         transform: nil))
        c.fillPath()
        label(c, "\(i + 1)", fnt(24, .heavy), oRGB("#1A1210"), cx: box.minX + 46, top: box.midY - 16,
              width: 40)
        label(c, it, itf, ink.copy(alpha: 0.94)!, cx: box.minX + 86 + 280, top: box.midY - its.height / 2,
              width: 560, align: .left, gap: CTFontGetSize(itf) * 0.2)
        c.restoreGState()
        y += boxH + 18
    }

    ollie(c, feet: CGPoint(x: 190, y: SAFE_BOT + 70 + breath(f)), scale: 0.66 * outBack(cue(f, 6, 22)),
          expr: .happy, pose: .point, blink: blinkAt(f), canvasHeight: H)
}

/// Flags burst out around Ollie, then the rule they all share.
func tFlagPop(_ c: CGContext, _ r: Reel, f: Int, ink: CGColor, accent: CGColor) {
    let flags = r["flags"] as? [String] ?? []
    let centre = CGPoint(x: W / 2, y: SAFE_TOP + 330)
    ollie(c, feet: CGPoint(x: W / 2, y: SAFE_TOP + 560 + breath(f)), scale: 1.0 * outBack(cue(f, 2, 20)),
          expr: f > 70 ? .delighted : .happy, pose: .idle, blink: blinkAt(f),
          spin: CGFloat(f) * 0.012, canvasHeight: H)

    for (i, fl) in flags.enumerated() {
        let at = 20 + i * 9
        let p = outBack(cue(f, at, 24))
        guard p > 0.02 else { continue }
        let ang = -.pi / 2 + (CGFloat(i) - CGFloat(flags.count - 1) / 2) * 0.52
        let dist = 300 * outCubic(cue(f, at, 24))
        let x = centre.x + cos(ang) * dist * 1.35
        let y = centre.y + sin(ang) * dist * 0.9
        glyph(c, fl, at: CGPoint(x: x, y: y), size: 104 * p,
              rot: sin(CGFloat(f) * 0.06 + CGFloat(i)) * 0.07)
    }

    let head = S(r, "headline")
    let hf = fitted(head, .heavy, width: 920, maxH: 300, from: 88, to: 46, gapRatio: 0.02, track: -1.3)
    let hp = outBack(cue(f, 78, 22))
    c.saveGState(); c.setAlpha(min(1, hp))
    let hh = label(c, head, hf, ink, cx: W / 2, top: SAFE_TOP + 660, width: 920,
                   gap: CTFontGetSize(hf) * 0.02, track: -1.3)
    c.restoreGState()

    let body = S(r, "line1")
    if !body.isEmpty {
        let p = outCubic(cue(f, 108, 26))
        let bf = fitted(body, .medium, width: 880, maxH: 240, from: 42, to: 28, gapRatio: 0.24)
        c.saveGState(); c.setAlpha(p)
        label(c, body, bf, ink.copy(alpha: 0.85)!, cx: W / 2, top: SAFE_TOP + 660 + hh + 42,
              width: 880, gap: CTFontGetSize(bf) * 0.24)
        c.restoreGState()
    }
}

/// Ollie speaks: the script scales out of a bubble, and the mouth is busy while it does.
func tSpeak(_ c: CGContext, _ r: Reel, f: Int, ink: CGColor, accent: CGColor) {
    let native = S(r, "native")
    let nf = fitted(native, .heavy, width: 820, maxH: 300, from: 190, to: 54, track: -2, oneLine: true)
    let ns = measure(native, nf, width: 900, track: -2)
    let bubbleTop = SAFE_TOP + 60
    let bubbleH = ns.height + 250
    let pop = outBack(cue(f, 16, 22))
    if pop > 0.02 {
        c.saveGState()
        let mid = bubbleTop + bubbleH / 2
        c.translateBy(x: W / 2, y: H - mid); c.scaleBy(x: pop, y: pop)
        c.translateBy(x: -W / 2, y: -(H - mid))
        card(c, CGRect(x: 90, y: bubbleTop, width: W - 180, height: bubbleH), 56, oRGB("#FFF6EC"))
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: W / 2 - 46, y: H - bubbleTop - bubbleH + 6))
        tail.addLine(to: CGPoint(x: W / 2 + 40, y: H - bubbleTop - bubbleH + 6))
        tail.addLine(to: CGPoint(x: W / 2 - 10, y: H - bubbleTop - bubbleH - 56))
        tail.closeSubpath()
        c.setFillColor(oRGB("#FFF6EC")); c.addPath(tail); c.fillPath()
        label(c, native, nf, oRGB("#22140C"), cx: W / 2, top: bubbleTop + 60, width: 900, track: -2)
        let rp = outCubic(cue(f, 44, 22))
        c.saveGState(); c.setAlpha(rp)
        label(c, S(r, "headline"), fnt(56, .bold), oRGB("#22140C", 0.72), cx: W / 2,
              top: bubbleTop + 60 + ns.height + 34, width: 900)
        c.restoreGState()
        c.restoreGState()
    }

    // The mouth cycles while the bubble is up, so it reads as speech rather than a caption.
    let talking = f > 20 && f < 120
    let mouthCycle = Int(CGFloat(f) * 0.32) % 2 == 0
    ollie(c, feet: CGPoint(x: W / 2, y: SAFE_BOT - 200 + breath(f)),
          scale: 1.05 * outBack(cue(f, 4, 22)),
          expr: talking ? (mouthCycle ? .delighted : .happy) : .happy,
          pose: .presentRight, blink: blinkAt(f), canvasHeight: H)

    let body = S(r, "line1")
    if !body.isEmpty {
        let p = outCubic(cue(f, 116, 26))
        let bf = fitted(body, .medium, width: 900, maxH: 170, from: 40, to: 27, gapRatio: 0.24)
        let bh = measure(body, bf, width: 900, gap: CTFontGetSize(bf) * 0.24).height
        c.saveGState(); c.setAlpha(p)
        label(c, body, bf, ink.copy(alpha: 0.82)!, cx: W / 2, top: SAFE_BOT - bh - 8,
              width: 900, gap: CTFontGetSize(bf) * 0.24)
        c.restoreGState()
    }
}

/// A number counts while Ollie bounces along with it.
func tCount(_ c: CGContext, _ r: Reel, f: Int, ink: CGColor, accent: CGColor) {
    let target = (r["number"] as? NSNumber)?.doubleValue ?? 0
    let p = outCubic(cue(f, 16, 58))
    let n = Int((target * Double(p)).rounded())
    let nf0 = NumberFormatter(); nf0.numberStyle = .decimal
    let txt = (nf0.string(from: NSNumber(value: n)) ?? "\(n)") + S(r, "suffix")
    let f2 = fitted(txt, .heavy, width: 960, maxH: 300, from: 240, to: 96, track: -6, oneLine: true)
    let sz = measure(txt, f2, width: 1000, track: -6)
    let top = SAFE_TOP + 40
    let settle = 1 + wobble(cue(f, 74, 22), 0.05, 2)
    let pop = outBack(cue(f, 12, 18))
    c.saveGState()
    c.translateBy(x: W / 2, y: H - (top + sz.height / 2)); c.scaleBy(x: pop * settle, y: pop * settle)
    c.translateBy(x: -W / 2, y: -(H - (top + sz.height / 2)))
    label(c, txt, f2, ink, cx: W / 2, top: top, width: 1000, track: -6)
    c.restoreGState()
    if p > 0.98 { sparkle(c, progress: cue(f, 76, 44), at: CGPoint(x: W / 2, y: top + sz.height / 2),
                          accent: accent) }

    let head = S(r, "headline")
    let hf = fitted(head, .heavy, width: 900, maxH: 220, from: 74, to: 42, gapRatio: 0.02, track: -1.2)
    let hp = outBack(cue(f, 78, 20))
    c.saveGState(); c.setAlpha(min(1, hp))
    let hh = label(c, head, hf, ink, cx: W / 2, top: top + sz.height + 40, width: 900,
                   gap: CTFontGetSize(hf) * 0.02, track: -1.2)
    c.restoreGState()

    let bounce = abs(sin(CGFloat(f) * 0.14)) * (p < 0.99 ? 26 : 0)
    ollie(c, feet: CGPoint(x: W / 2, y: SAFE_BOT + 60 - bounce), scale: 0.95 * outBack(cue(f, 4, 22)),
          expr: p > 0.98 ? .delighted : .happy, pose: p > 0.98 ? .armsUp : .idle,
          blink: blinkAt(f), squash: p < 0.99 ? -bounce / 300 : 0, canvasHeight: H)

    let body = S(r, "line1")
    if !body.isEmpty {
        let bp = outCubic(cue(f, 104, 26))
        let bf = fitted(body, .medium, width: 880, maxH: 200, from: 40, to: 27, gapRatio: 0.24)
        c.saveGState(); c.setAlpha(bp)
        label(c, body, bf, ink.copy(alpha: 0.84)!, cx: W / 2, top: top + sz.height + 40 + hh + 34,
              width: 880, gap: CTFontGetSize(bf) * 0.24)
        c.restoreGState()
    }
}

/// Ollie asks. Options land, a bar drains, nobody is told the answer.
func tQuiz(_ c: CGContext, _ r: Reel, f: Int, ink: CGColor, accent: CGColor) {
    let head = S(r, "headline")
    let hf = fitted(head, .heavy, width: 900, maxH: 260, from: 78, to: 44, gapRatio: 0.02, track: -1.2)
    let hp = outCubic(cue(f, 2, 18))
    c.saveGState(); c.setAlpha(hp)
    let hh = label(c, head, hf, ink, cx: W / 2, top: SAFE_TOP + 4, width: 900,
                   gap: CTFontGetSize(hf) * 0.02, track: -1.2)
    c.restoreGState()

    let options = r["options"] as? [String] ?? []
    let letters = ["A", "B", "C", "D"]
    var y = SAFE_TOP + 24 + hh + 46
    for (i, o) in options.enumerated() {
        let at = 28 + i * 13
        let p = outBack(cue(f, at, 20))
        guard p > 0.02 else { y += 132; continue }
        let boxH: CGFloat = 118
        let dx = (1 - outCubic(cue(f, at, 20))) * 440
        let box = CGRect(x: W / 2 - 430 + dx, y: y, width: 860, height: boxH)
        c.saveGState(); c.setAlpha(min(1, p))
        card(c, box, 28, ink.copy(alpha: 0.13)!)
        c.setFillColor(accent)
        c.addPath(CGPath(ellipseIn: CGRect(x: box.minX + 30, y: H - box.midY - 28, width: 56, height: 56),
                         transform: nil))
        c.fillPath()
        label(c, letters[min(i, 3)], fnt(32, .heavy), oRGB("#1A1210"), cx: box.minX + 58,
              top: box.midY - 22, width: 56)
        let of = fitted(o, .semibold, width: 640, maxH: 100, from: 40, to: 26, gapRatio: 0.18)
        let os = measure(o, of, width: 640, gap: CTFontGetSize(of) * 0.18)
        label(c, o, of, ink.copy(alpha: 0.94)!, cx: box.minX + 118 + 320, top: box.midY - os.height / 2,
              width: 640, align: .left, gap: CTFontGetSize(of) * 0.18)
        c.restoreGState()
        y += boxH + 18
    }

    let drain = clamp01(CGFloat(f - 84) / 68)
    if f > 84 {
        card(c, CGRect(x: 120, y: y + 22, width: W - 240, height: 14), 7, ink.copy(alpha: 0.16)!)
        card(c, CGRect(x: 120, y: y + 22, width: (W - 240) * (1 - drain), height: 14), 7, accent)
    }

    ollie(c, feet: CGPoint(x: W - 200, y: SAFE_BOT + 96 + breath(f)),
          scale: 0.62 * outBack(cue(f, 6, 22)),
          expr: f > 150 ? .cheeky : .thinking, pose: f > 150 ? .point : .chin,
          blink: blinkAt(f), canvasHeight: H)
    let p = outBack(cue(f, 152, 20))
    if p > 0.02 {
        c.saveGState(); c.setAlpha(min(1, p))
        label(c, "Answer in the comments 👇", fnt(42, .bold), ink, cx: 470, top: y + 62, width: 720)
        c.restoreGState()
    }
}

/// Ollie presents the app.
func tPromo(_ c: CGContext, _ r: Reel, f: Int, ink: CGColor, accent: CGColor, _ badge: CGImage?) {
    let head = S(r, "headline")
    let hf = fitted(head, .heavy, width: 900, maxH: 240, from: 82, to: 46, gapRatio: 0.02, track: -1.3)
    let hp = outCubic(cue(f, 2, 18))
    c.saveGState(); c.setAlpha(hp)
    let hh = label(c, head, hf, ink, cx: W / 2, top: SAFE_TOP - 46, width: 900,
                   gap: CTFontGetSize(hf) * 0.02, track: -1.3)
    c.restoreGState()

    var y = SAFE_TOP - 46 + hh + 26
    if !S(r, "line1").isEmpty {
        let p = outCubic(cue(f, 14, 20))
        c.saveGState(); c.setAlpha(p)
        y += label(c, S(r, "line1"), fnt(38, .medium), ink.copy(alpha: 0.78)!, cx: W / 2, top: y,
                   width: 900) + 40
        c.restoreGState()
    }

    if let path = r["image"] as? String, let shot = loadShot(path) {
        let rise = outCubic(cue(f, 24, 32))
        let devW: CGFloat = 400, bez: CGFloat = 12
        let sw = devW - bez * 2
        let sh = sw * CGFloat(shot.height) / CGFloat(shot.width)
        let dh = sh + bez * 2
        let yy = y + (1 - rise) * 360 + sin(CGFloat(f) * 0.05) * 9
        let x = W / 2 - devW / 2 - 90
        c.saveGState(); c.setAlpha(rise)
        c.setShadow(offset: CGSize(width: 0, height: -20), blur: 48,
                    color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.5))
        c.setFillColor(oRGB("#3A322C"))
        c.addPath(CGPath(roundedRect: CGRect(x: x, y: H - yy - dh, width: devW, height: dh),
                         cornerWidth: 50, cornerHeight: 50, transform: nil))
        c.fillPath(); c.restoreGState()
        c.saveGState(); c.setAlpha(rise)
        c.addPath(CGPath(roundedRect: CGRect(x: x + bez, y: H - yy - dh + bez, width: sw, height: sh),
                         cornerWidth: 40, cornerHeight: 40, transform: nil))
        c.clip()
        c.draw(shot, in: CGRect(x: x + bez, y: H - yy - dh + bez, width: sw, height: sh))
        c.restoreGState()
    }

    ollie(c, feet: CGPoint(x: W - 210, y: SAFE_BOT - 30 + breath(f)),
          scale: 0.8 * outBack(cue(f, 10, 24)), expr: .delighted, pose: .presentLeft,
          blink: blinkAt(f), canvasHeight: H)

    if let badge {
        let sc = outBack(cue(f, 120, 22))
        if sc > 0.02 {
            let hgt: CGFloat = 80 * sc
            let wid = hgt * CGFloat(badge.width) / CGFloat(badge.height)
            c.draw(badge, in: CGRect(x: W / 2 - wid / 2 - 60, y: H - (SAFE_BOT + 46) - hgt / 2,
                                     width: wid, height: hgt))
        }
    }
}

func loadShot(_ p: String) -> CGImage? {
    let u = URL(fileURLWithPath: p)
    if p.lowercased().hasSuffix(".svg") {
        guard let ns = NSImage(contentsOf: u) else { return nil }
        var r = CGRect(x: 0, y: 0, width: ns.size.width * 10, height: ns.size.height * 10)
        return ns.cgImage(forProposedRect: &r, context: nil, hints: nil)
    }
    guard let s = CGImageSourceCreateWithURL(u as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(s, 0, nil)
}

// MARK: - Drive

let args = CommandLine.arguments
guard args.count > 2 else { FileHandle.standardError.write("usage: <spec.json> <outdir>\n".data(using: .utf8)!); exit(2) }
let outDir = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
guard let raw = try? Data(contentsOf: URL(fileURLWithPath: args[1])),
      let spec = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
      let reels = spec["reels"] as? [Reel] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!); exit(1)
}
let badgeImg = (spec["badgeWht"] as? String).flatMap(loadShot)
let sp = CGColorSpace(name: CGColorSpace.sRGB)!
let only: Set<String>? = ProcessInfo.processInfo.environment["ONLY"]
    .map { Set($0.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }) }

var made = 0
for r in reels {
    let id = S(r, "id"), tpl = S(r, "tpl")
    if let only, !only.contains(id) { continue }
    let url = outDir.appendingPathComponent("\(id)-\(tpl).mp4")
    try? FileManager.default.removeItem(at: url)
    guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { continue }
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(W), AVVideoHeightKey: Int(H),
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000,
                                          AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
    input.expectsMediaDataInRealTime = false
    let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input,
        sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                                      kCVPixelBufferWidthKey as String: Int(W),
                                      kCVPixelBufferHeightKey as String: Int(H)])
    writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)

    let bg = r["bg"] as? [String] ?? ["#222222", "#111111"]
    let ink = oRGB(S(r, "ink").isEmpty ? "#FFF6EC" : S(r, "ink"))
    let accent = oRGB(S(r, "accent").isEmpty ? "#F5883F" : S(r, "accent"))

    var frame = 0
    while frame < FRAMES {
        guard input.isReadyForMoreMediaData else { usleep(1200); continue }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
        guard let buf = pb else { break }
        CVPixelBufferLockBaseAddress(buf, [])
        guard let c = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(W), height: Int(H),
                                bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buf),
                                space: sp, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                                       CGBitmapInfo.byteOrder32Big.rawValue) else { break }
        c.setShouldAntialias(true)
        backdrop(c, oRGB(bg[0]), oRGB(bg.count > 1 ? bg[1] : bg[0]), frame: frame)
        // Country attribution is composited on afterwards by Tools/addcountrytags.py so
        // every set carries the same chip in the same place.
        switch tpl {
        case "sign":    tSign(c, r, f: frame, ink: ink, accent: accent)
        case "react":   tReact(c, r, f: frame, ink: ink, accent: accent)
        case "spin":    tSpin(c, r, f: frame, ink: ink, accent: accent)
        case "teach":   tTeach(c, r, f: frame, ink: ink, accent: accent)
        case "flagpop": tFlagPop(c, r, f: frame, ink: ink, accent: accent)
        case "speak":   tSpeak(c, r, f: frame, ink: ink, accent: accent)
        case "count":   tCount(c, r, f: frame, ink: ink, accent: accent)
        case "quiz":    tQuiz(c, r, f: frame, ink: ink, accent: accent)
        case "promo":   tPromo(c, r, f: frame, ink: ink, accent: accent, badgeImg)
        default: break
        }
        if tpl != "promo" { mark(c, ink, frame: frame) }
        CVPixelBufferUnlockBaseAddress(buf, [])
        ad.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: FPS))
        frame += 1
    }
    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }; sem.wait()
    if writer.status == .completed { made += 1 }
    else { FileHandle.standardError.write("FAILED \(id): \(String(describing: writer.error))\n".data(using: .utf8)!) }
}
print("rendered \(made) reels to \(outDir.path)")

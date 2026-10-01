// makesocialreels.swift renders the Instagram Reel set described by reels.json.
//
// Usage: swift Tools/makesocialreels.swift <reels.json> <outdir>
//
// The first fifty posts were type on a colour field, which is a poster, not content. A reel has to
// have something HAPPEN in it. So every template here is built around motion with a reason: a
// wrong thing that shakes and goes red, a right thing that pops and goes green, a number that
// counts, a scene that plays out. Nothing fades in for the sake of fading in.
//
// The cast is emoji. That is a deliberate licensing decision as much as an art one: Apple Color
// Emoji is a large, high quality, consistent illustration set already on the machine, and unlike
// anything scraped off the web it carries no rights question for commercial marketing. Around it,
// everything is drawn as vectors — tables, bowls, bubbles, phones — so nothing can 404 or turn out
// to belong to somebody.
//
// 1080x1920, 30fps. Instagram's own chrome covers roughly the bottom fifth and the right edge, so
// the layout keeps everything that matters inside SAFE_TOP...SAFE_BOT.

import AVFoundation
import AppKit
import CoreGraphics
import CoreText

let W: CGFloat = 1080
let H: CGFloat = 1920
let FPS: Int32 = 30
let FRAMES = 186          // 6.2 seconds; short reels finish, and a finished reel is what gets shown
let SAFE_TOP: CGFloat = 300
let SAFE_BOT: CGFloat = 1560
let MID = CGPoint(x: W / 2, y: (SAFE_TOP + SAFE_BOT) / 2)

// MARK: - Colour and type

func rgb(_ hex: String, _ a: CGFloat = 1) -> CGColor {
    var s = hex
    if s.hasPrefix("#") { s.removeFirst() }
    let v = UInt32(s, radix: 16) ?? 0
    return CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                   blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

func font(_ size: CGFloat, _ weight: NSFont.Weight) -> CTFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let d = base.fontDescriptor.withDesign(.rounded) {
        return CTFontCreateWithFontDescriptor(d as CTFontDescriptor, size, nil)
    }
    return base as CTFont
}

func para(_ align: NSTextAlignment, _ lineGap: CGFloat) -> NSMutableParagraphStyle {
    let p = NSMutableParagraphStyle()
    p.alignment = align; p.lineSpacing = lineGap; p.lineBreakMode = .byWordWrapping
    return p
}

func textSize(_ s: String, _ f: CTFont, width: CGFloat, align: NSTextAlignment = .center,
              lineGap: CGFloat = 0, tracking: CGFloat = 0) -> CGSize {
    let a = NSAttributedString(string: s, attributes: [
        .font: f, .paragraphStyle: para(align, lineGap), .kern: tracking])
    let setter = CTFramesetterCreateWithAttributedString(a)
    let sz = CTFramesetterSuggestFrameSizeWithConstraints(
        setter, CFRangeMake(0, 0), nil, CGSize(width: width, height: 6000), nil)
    return CGSize(width: ceil(sz.width), height: ceil(sz.height) + 2)
}

/// Draws text with its TOP edge at `top`, in y-down page coordinates.
@discardableResult
func text(_ ctx: CGContext, _ s: String, _ f: CTFont, _ colour: CGColor, centreX: CGFloat,
          top: CGFloat, width: CGFloat, align: NSTextAlignment = .center,
          lineGap: CGFloat = 0, tracking: CGFloat = 0) -> CGFloat {
    let a = NSAttributedString(string: s, attributes: [
        .font: f, .foregroundColor: colour, .paragraphStyle: para(align, lineGap), .kern: tracking])
    let setter = CTFramesetterCreateWithAttributedString(a)
    let sz = CTFramesetterSuggestFrameSizeWithConstraints(
        setter, CFRangeMake(0, 0), nil, CGSize(width: width, height: 6000), nil)
    let h = ceil(sz.height) + 2
    let rect = CGRect(x: centreX - width / 2, y: H - top - h, width: width, height: h)
    CTFrameDraw(CTFramesetterCreateFrame(setter, CFRangeMake(0, 0),
                                         CGPath(rect: rect, transform: nil), nil), ctx)
    return h
}

/// Largest size whose wrapped height fits, so a long headline shrinks instead of overflowing.
func fitFont(_ s: String, _ weight: NSFont.Weight, width: CGFloat, maxHeight: CGFloat,
             maxSize: CGFloat, minSize: CGFloat, lineGapRatio: CGFloat = 0,
             tracking: CGFloat = 0, singleLine: Bool = false) -> CTFont {
    var size = maxSize
    while size > minSize {
        let f = font(size, weight)
        if singleLine {
            // Height alone is not enough for a one-word string. "Здравствуйте" wrapped mid-word at
            // 150pt because two stacked lines still fitted the height budget, which looks like a
            // bug rather than a design. Measure the UNWRAPPED width and require it to fit.
            let natural = textSize(s, f, width: 100_000, tracking: tracking).width
            if natural <= width { return f }
        } else if textSize(s, f, width: width, lineGap: size * lineGapRatio,
                           tracking: tracking).height <= maxHeight {
            return f
        }
        size -= 2
    }
    return font(minSize, weight)
}

/// Emoji drawn centred on a point, with scale and rotation. The cast of every scene.
func emoji(_ ctx: CGContext, _ glyph: String, at c: CGPoint, size: CGFloat,
           rotation: CGFloat = 0, alpha: CGFloat = 1) {
    guard alpha > 0.01, size > 1 else { return }
    let f = NSFont.systemFont(ofSize: size)
    let a = NSAttributedString(string: glyph, attributes: [.font: f])
    let line = CTLineCreateWithAttributedString(a)
    let b = CTLineGetBoundsWithOptions(line, [])
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.translateBy(x: c.x, y: H - c.y)
    ctx.rotate(by: rotation)
    ctx.textPosition = CGPoint(x: -b.width / 2, y: -b.height / 2 - b.minY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

// MARK: - Easing
//
// easeOutBack is the whole personality of this set. A thing that arrives, overshoots slightly and
// settles reads as alive; the same thing arriving linearly reads as a slideshow.

func clamp01(_ t: CGFloat) -> CGFloat { min(1, max(0, t)) }

/// Normalised progress of a cue that starts at frame `from` and lasts `len` frames.
func cue(_ frame: Int, from: Int, len: Int) -> CGFloat {
    clamp01(CGFloat(frame - from) / CGFloat(max(1, len)))
}

func easeOutBack(_ t: CGFloat, _ overshoot: CGFloat = 1.9) -> CGFloat {
    let p = clamp01(t) - 1
    return p * p * ((overshoot + 1) * p + overshoot) + 1
}

func easeOutCubic(_ t: CGFloat) -> CGFloat { let p = 1 - clamp01(t); return 1 - p * p * p }
func easeInOut(_ t: CGFloat) -> CGFloat {
    let x = clamp01(t)
    return x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2
}
/// Decaying oscillation, for the "that's wrong" shake.
func shake(_ t: CGFloat, amplitude: CGFloat, cycles: CGFloat = 4) -> CGFloat {
    let x = clamp01(t)
    return sin(x * .pi * 2 * cycles) * amplitude * (1 - x)
}

// MARK: - Vector furniture

func roundRect(_ ctx: CGContext, _ r: CGRect, _ radius: CGFloat, _ colour: CGColor) {
    ctx.setFillColor(colour)
    ctx.addPath(CGPath(roundedRect: CGRect(x: r.minX, y: H - r.maxY, width: r.width, height: r.height),
                       cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.fillPath()
}

/// A speech bubble with a tail, given in y-down coordinates.
func bubble(_ ctx: CGContext, _ r: CGRect, _ colour: CGColor, tailX: CGFloat, scale: CGFloat = 1) {
    guard scale > 0.02 else { return }
    ctx.saveGState()
    let cx = r.midX, cy = H - r.midY
    ctx.translateBy(x: cx, y: cy); ctx.scaleBy(x: scale, y: scale); ctx.translateBy(x: -cx, y: -cy)
    let box = CGRect(x: r.minX, y: H - r.maxY, width: r.width, height: r.height)
    ctx.setFillColor(colour)
    ctx.addPath(CGPath(roundedRect: box, cornerWidth: 44, cornerHeight: 44, transform: nil))
    ctx.fillPath()
    let p = CGMutablePath()
    p.move(to: CGPoint(x: tailX - 30, y: box.minY + 4))
    p.addLine(to: CGPoint(x: tailX + 30, y: box.minY + 4))
    p.addLine(to: CGPoint(x: tailX - 6, y: box.minY - 48))
    p.closeSubpath()
    ctx.addPath(p); ctx.fillPath()
    ctx.restoreGState()
}

/// Green tick or red cross in a filled disc.
func verdict(_ ctx: CGContext, at c: CGPoint, radius: CGFloat, good: Bool, scale: CGFloat) {
    guard scale > 0.02 else { return }
    let r = radius * scale
    ctx.setFillColor(good ? rgb("#2FBF6B") : rgb("#E23B3B"))
    ctx.addPath(CGPath(ellipseIn: CGRect(x: c.x - r, y: H - c.y - r, width: r * 2, height: r * 2),
                       transform: nil))
    ctx.fillPath()
    ctx.setStrokeColor(rgb("#FFFFFF"))
    ctx.setLineWidth(r * 0.19); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let y = H - c.y
    if good {
        ctx.move(to: CGPoint(x: c.x - r * 0.42, y: y + r * 0.04))
        ctx.addLine(to: CGPoint(x: c.x - r * 0.10, y: y - r * 0.30))
        ctx.addLine(to: CGPoint(x: c.x + r * 0.44, y: y + r * 0.32))
    } else {
        ctx.move(to: CGPoint(x: c.x - r * 0.34, y: y - r * 0.34))
        ctx.addLine(to: CGPoint(x: c.x + r * 0.34, y: y + r * 0.34))
        ctx.move(to: CGPoint(x: c.x + r * 0.34, y: y - r * 0.34))
        ctx.addLine(to: CGPoint(x: c.x - r * 0.34, y: y + r * 0.34))
    }
    ctx.strokePath()
}

/// Deterministic pseudo-random, so a rerun produces byte-identical video.
func rnd(_ seed: Int) -> CGFloat {
    let x = sin(Double(seed) * 12.9898) * 43758.5453
    return CGFloat(x - x.rounded(.down))
}

func confetti(_ ctx: CGContext, progress: CGFloat, origin: CGPoint, accent: CGColor, count: Int = 26) {
    guard progress > 0 else { return }
    let colours = [accent, rgb("#FFD166"), rgb("#2FBF6B"), rgb("#FFFFFF"), rgb("#FF8A5B")]
    for i in 0..<count {
        let angle = rnd(i * 3) * .pi * 2
        let dist = (140 + rnd(i * 7) * 420) * easeOutCubic(progress)
        let x = origin.x + cos(angle) * dist
        let y = origin.y + sin(angle) * dist * 0.75 + progress * progress * 240
        let s = 12 + rnd(i * 11) * 16
        ctx.saveGState()
        ctx.setAlpha(clamp01(1.25 - progress))
        ctx.setFillColor(colours[i % colours.count])
        ctx.translateBy(x: x, y: H - y)
        ctx.rotate(by: angle + progress * 7)
        ctx.fill(CGRect(x: -s / 2, y: -s / 4, width: s, height: s / 2))
        ctx.restoreGState()
    }
}

func soundWave(_ ctx: CGContext, centre: CGPoint, frame: Int, colour: CGColor, bars: Int = 9) {
    for i in 0..<bars {
        let phase = CGFloat(frame) * 0.22 + CGFloat(i) * 0.7
        let h = 26 + abs(sin(phase)) * 74
        let x = centre.x - CGFloat(bars) * 15 + CGFloat(i) * 30
        ctx.setFillColor(colour.copy(alpha: 0.85)!)
        ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: H - centre.y - h / 2, width: 14, height: h),
                           cornerWidth: 7, cornerHeight: 7, transform: nil))
        ctx.fillPath()
    }
}

func loadImage(_ path: String) -> CGImage? {
    let url = URL(fileURLWithPath: path)
    if path.lowercased().hasSuffix(".svg") {
        guard let ns = NSImage(contentsOf: url) else { return nil }
        var r = CGRect(x: 0, y: 0, width: ns.size.width * 10, height: ns.size.height * 10)
        return ns.cgImage(forProposedRect: &r, context: nil, hints: nil)
    }
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

// MARK: - Shared chrome

func background(_ ctx: CGContext, _ top: CGColor, _ bottom: CGColor, frame: Int) {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: 0), options: [])
    }
    // A slow drifting glow, so a six second hold never looks like a frozen JPEG.
    let t = CGFloat(frame) / CGFloat(FRAMES)
    let cx = W * 0.5 + sin(t * .pi * 2) * 150
    let cy = H * 0.36 + cos(t * .pi * 2) * 110
    if let g = CGGradient(colorsSpace: space,
                          colors: [top.copy(alpha: 0.55)!, top.copy(alpha: 0)!] as CFArray,
                          locations: [0, 1]) {
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: cx, y: H - cy), startRadius: 0,
                               endCenter: CGPoint(x: cx, y: H - cy), endRadius: 620, options: [])
    }
}

func eyebrowChip(_ ctx: CGContext, _ s: String, _ ink: CGColor, frame: Int) {
    guard !s.isEmpty else { return }
    let p = easeOutBack(cue(frame, from: 2, len: 16))
    let f = font(38, .bold)
    let w = textSize(s, f, width: 900, tracking: 3).width + 76
    let box = CGRect(x: W / 2 - w / 2, y: SAFE_TOP - 118, width: w, height: 82)
    ctx.saveGState()
    ctx.translateBy(x: W / 2, y: H - box.midY)
    ctx.scaleBy(x: p, y: p)
    ctx.translateBy(x: -W / 2, y: -(H - box.midY))
    roundRect(ctx, box, 41, ink.copy(alpha: 0.16)!)
    text(ctx, s, f, ink.copy(alpha: 0.95)!, centreX: W / 2, top: box.minY + 20, width: w, tracking: 3)
    ctx.restoreGState()
}

func wordmark(_ ctx: CGContext, _ ink: CGColor, frame: Int) {
    let a = easeOutCubic(cue(frame, from: 8, len: 20)) * 0.85
    text(ctx, "ETIQO", font(34, .heavy), ink.copy(alpha: a)!,
         centreX: W / 2, top: SAFE_BOT + 46, width: 600, tracking: 7)
}

func badgeAt(_ ctx: CGContext, _ img: CGImage?, centreY: CGFloat, height: CGFloat, scale: CGFloat) {
    guard let img, scale > 0.02 else { return }
    let h = height * scale
    let w = h * CGFloat(img.width) / CGFloat(img.height)
    ctx.draw(img, in: CGRect(x: W / 2 - w / 2, y: H - centreY - h / 2, width: w, height: h))
}

// MARK: - Templates

typealias Reel = [String: Any]

func str(_ r: Reel, _ k: String) -> String { r[k] as? String ?? "" }

/// An emoji actor, a bubble that pops, and the line that lands after it.
func tplBubble(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor) {
    let headline = str(r, "headline")
    let hf = fitFont(headline, .heavy, width: 860, maxHeight: 330, maxSize: 92, minSize: 52,
                     lineGapRatio: 0.02, tracking: -1.4)
    let hs = textSize(headline, hf, width: 860, lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.4)

    let bubbleH = hs.height + 118
    let bubbleY = SAFE_TOP + 120
    let pop = easeOutBack(cue(frame, from: 16, len: 20))
    bubble(ctx, CGRect(x: 90, y: bubbleY, width: W - 180, height: bubbleH),
           ink.copy(alpha: 0.97)!, tailX: W / 2 - 120, scale: pop)

    if pop > 0.5 {
        let reveal = easeOutCubic(cue(frame, from: 24, len: 22))
        ctx.saveGState(); ctx.setAlpha(reveal)
        text(ctx, headline, hf, rgb("#17120F"), centreX: W / 2, top: bubbleY + 56, width: 860,
             lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.4)
        ctx.restoreGState()
    }

    // The actor breathes, then reacts on the beat the body copy lands.
    let inP = easeOutBack(cue(frame, from: 4, len: 22))
    let breathe = sin(CGFloat(frame) * 0.09) * 12
    let reactP = cue(frame, from: 78, len: 26)
    let actorY = bubbleY + bubbleH + 210 + breathe - easeOutBack(reactP) * 26
    emoji(ctx, str(r, "actor"), at: CGPoint(x: W / 2 - 130, y: actorY), size: 260 * inP,
          rotation: shake(reactP, amplitude: 0.13))
    if let prop = r["prop"] as? String, !prop.isEmpty {
        let pP = easeOutBack(cue(frame, from: 34, len: 22))
        emoji(ctx, prop, at: CGPoint(x: W / 2 + 190, y: actorY + 44), size: 190 * pP,
              rotation: -0.25 + shake(reactP, amplitude: 0.2))
    }

    let bodyP = easeOutCubic(cue(frame, from: 86, len: 24))
    let body = str(r, "line1")
    if bodyP > 0.01 {
        let bf = fitFont(body, .medium, width: 880, maxHeight: 260, maxSize: 44, minSize: 30,
                         lineGapRatio: 0.24)
        ctx.saveGState(); ctx.setAlpha(bodyP)
        text(ctx, body, bf, ink.copy(alpha: 0.92)!, centreX: W / 2,
             top: SAFE_BOT - 250 + (1 - bodyP) * 30, width: 880,
             lineGap: CTFontGetSize(bf) * 0.24)
        ctx.restoreGState()
    }
}

/// The mistake shakes and goes red; the fix pops and goes green. The workhorse for gestures.
func tplXCheck(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor) {
    let headline = str(r, "headline")
    let hf = fitFont(headline, .heavy, width: 900, maxHeight: 260, maxSize: 84, minSize: 48,
                     lineGapRatio: 0.02, tracking: -1.3)
    let hp = easeOutCubic(cue(frame, from: 4, len: 20))
    ctx.saveGState(); ctx.setAlpha(hp)
    let hh = text(ctx, headline, hf, ink, centreX: W / 2, top: SAFE_TOP + 30 + (1 - hp) * 26,
                  width: 900, lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.3)
    ctx.restoreGState()

    let plateW: CGFloat = 880
    let plateH: CGFloat = 330
    let topY = SAFE_TOP + 60 + hh + 40

    // Wrong
    let wIn = easeOutBack(cue(frame, from: 26, len: 20))
    let wShake = shake(cue(frame, from: 48, len: 30), amplitude: 26)
    if wIn > 0.02 {
        let box = CGRect(x: W / 2 - plateW / 2 + wShake, y: topY, width: plateW, height: plateH)
        ctx.saveGState(); ctx.setAlpha(min(1, wIn))
        roundRect(ctx, box, 40, rgb("#E23B3B", 0.20))
        emoji(ctx, str(r, "wrongEmoji"), at: CGPoint(x: box.minX + 150, y: box.midY),
              size: 150, rotation: shake(cue(frame, from: 48, len: 30), amplitude: 0.16))
        let f = fitFont(str(r, "wrong"), .semibold, width: plateW - 320, maxHeight: 220,
                        maxSize: 42, minSize: 28, lineGapRatio: 0.22)
        let s = textSize(str(r, "wrong"), f, width: plateW - 320, lineGap: CTFontGetSize(f) * 0.22)
        text(ctx, str(r, "wrong"), f, ink.copy(alpha: 0.9)!, centreX: box.minX + 150 + 100 + (plateW - 320) / 2,
             top: box.midY - s.height / 2, width: plateW - 320, align: .left,
             lineGap: CTFontGetSize(f) * 0.22)
        verdict(ctx, at: CGPoint(x: box.maxX - 6, y: box.minY + 6), radius: 52, good: false,
                scale: easeOutBack(cue(frame, from: 44, len: 18)))
        ctx.restoreGState()
    }

    // Right
    let gIn = easeOutBack(cue(frame, from: 86, len: 22))
    if gIn > 0.02 {
        let box = CGRect(x: W / 2 - plateW / 2, y: topY + plateH + 46, width: plateW, height: plateH)
        ctx.saveGState(); ctx.setAlpha(min(1, gIn))
        let bounce = 1 + (1 - easeOutBack(cue(frame, from: 86, len: 22))) * 0.06
        ctx.translateBy(x: W / 2, y: H - box.midY); ctx.scaleBy(x: bounce, y: bounce)
        ctx.translateBy(x: -W / 2, y: -(H - box.midY))
        roundRect(ctx, box, 40, rgb("#2FBF6B", 0.24))
        emoji(ctx, str(r, "rightEmoji"), at: CGPoint(x: box.minX + 150, y: box.midY), size: 150)
        let f = fitFont(str(r, "right"), .bold, width: plateW - 320, maxHeight: 220,
                        maxSize: 42, minSize: 28, lineGapRatio: 0.22)
        let s = textSize(str(r, "right"), f, width: plateW - 320, lineGap: CTFontGetSize(f) * 0.22)
        text(ctx, str(r, "right"), f, ink, centreX: box.minX + 150 + 100 + (plateW - 320) / 2,
             top: box.midY - s.height / 2, width: plateW - 320, align: .left,
             lineGap: CTFontGetSize(f) * 0.22)
        verdict(ctx, at: CGPoint(x: box.maxX - 6, y: box.minY + 6), radius: 52, good: true,
                scale: easeOutBack(cue(frame, from: 104, len: 18)))
        ctx.restoreGState()
        confetti(ctx, progress: cue(frame, from: 104, len: 44),
                 origin: CGPoint(x: box.maxX - 6, y: box.minY + 6), accent: accent)
    }

    let note = str(r, "line1")
    if !note.isEmpty {
        let p = easeOutCubic(cue(frame, from: 128, len: 22))
        ctx.saveGState(); ctx.setAlpha(p)
        text(ctx, note, font(38, .medium), ink.copy(alpha: 0.8)!, centreX: W / 2,
             top: SAFE_BOT - 130 + (1 - p) * 24, width: 900, lineGap: 8)
        ctx.restoreGState()
    }
}

/// A number that counts. Used where the fact IS the number.
func tplCount(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor) {
    let target = (r["number"] as? NSNumber)?.doubleValue ?? 0
    let p = easeOutCubic(cue(frame, from: 14, len: 58))
    let shown = Int((target * Double(p)).rounded())
    let fmt = NumberFormatter(); fmt.numberStyle = .decimal
    let numStr = (fmt.string(from: NSNumber(value: shown)) ?? "\(shown)") + str(r, "suffix")

    let pop = easeOutBack(cue(frame, from: 10, len: 18))
    let settle = 1 + shake(cue(frame, from: 70, len: 22), amplitude: 0.05, cycles: 2)
    let nf = fitFont(numStr, .heavy, width: 980, maxHeight: 320, maxSize: 260, minSize: 110,
                     tracking: -6)
    let ns = textSize(numStr, nf, width: 980, tracking: -6)
    let numTop = MID.y - 280
    ctx.saveGState()
    ctx.translateBy(x: W / 2, y: H - (numTop + ns.height / 2))
    ctx.scaleBy(x: pop * settle, y: pop * settle)
    ctx.translateBy(x: -W / 2, y: -(H - (numTop + ns.height / 2)))
    text(ctx, numStr, nf, ink, centreX: W / 2, top: numTop, width: 980, tracking: -6)
    ctx.restoreGState()

    if p > 0.98 {
        confetti(ctx, progress: cue(frame, from: 72, len: 46),
                 origin: CGPoint(x: W / 2, y: numTop + ns.height / 2), accent: accent)
    }

    let hp = easeOutBack(cue(frame, from: 74, len: 20))
    let headline = str(r, "headline")
    let hf = fitFont(headline, .heavy, width: 900, maxHeight: 300, maxSize: 84, minSize: 46,
                     lineGapRatio: 0.02, tracking: -1.3)
    ctx.saveGState(); ctx.setAlpha(min(1, hp))
    let hh = text(ctx, headline, hf, ink, centreX: W / 2, top: numTop + ns.height + 56,
                  width: 900, lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.3)
    ctx.restoreGState()

    if let prop = r["prop"] as? String, !prop.isEmpty {
        emoji(ctx, prop, at: CGPoint(x: W / 2, y: numTop - 150),
              size: 190 * easeOutBack(cue(frame, from: 2, len: 20)),
              rotation: sin(CGFloat(frame) * 0.06) * 0.1)
    }

    let bodyP = easeOutCubic(cue(frame, from: 100, len: 24))
    let body = str(r, "line1")
    if !body.isEmpty {
        let bf = fitFont(body, .medium, width: 880, maxHeight: 240, maxSize: 42, minSize: 28,
                         lineGapRatio: 0.24)
        ctx.saveGState(); ctx.setAlpha(bodyP)
        text(ctx, body, bf, ink.copy(alpha: 0.85)!, centreX: W / 2,
             top: numTop + ns.height + 56 + hh + 44, width: 880,
             lineGap: CTFontGetSize(bf) * 0.24)
        ctx.restoreGState()
    }
}

/// Two halves slide in from opposite edges. Same thing, different country, different meaning.
func tplVersus(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor) {
    let headline = str(r, "headline")
    let hf = fitFont(headline, .heavy, width: 900, maxHeight: 250, maxSize: 82, minSize: 46,
                     lineGapRatio: 0.02, tracking: -1.3)
    let hp = easeOutCubic(cue(frame, from: 2, len: 18))
    ctx.saveGState(); ctx.setAlpha(hp)
    let hh = text(ctx, headline, hf, ink, centreX: W / 2, top: SAFE_TOP + 24, width: 900,
                  lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.3)
    ctx.restoreGState()

    let sides = r["sides"] as? [[String: Any]] ?? []
    let plateH: CGFloat = 250
    let startY = SAFE_TOP + 40 + hh + 50
    for (i, side) in sides.prefix(3).enumerated() {
        let at = 30 + i * 30
        let p = easeOutBack(cue(frame, from: at, len: 22))
        guard p > 0.02 else { continue }
        let fromLeft = i % 2 == 0
        let dx = (1 - easeOutCubic(cue(frame, from: at, len: 22))) * (fromLeft ? -560 : 560)
        let box = CGRect(x: W / 2 - 440 + dx, y: startY + CGFloat(i) * (plateH + 28),
                         width: 880, height: plateH)
        ctx.saveGState(); ctx.setAlpha(min(1, p))
        let bad = (side["bad"] as? Bool) ?? false
        roundRect(ctx, box, 38, bad ? rgb("#E23B3B", 0.20) : ink.copy(alpha: 0.11)!)
        emoji(ctx, side["flag"] as? String ?? "", at: CGPoint(x: box.minX + 118, y: box.midY - 34),
              size: 104)
        emoji(ctx, side["emoji"] as? String ?? "", at: CGPoint(x: box.minX + 118, y: box.midY + 62),
              size: 74)
        let label = side["label"] as? String ?? ""
        let lf = fitFont(label, .bold, width: 560, maxHeight: 190, maxSize: 50, minSize: 30,
                         lineGapRatio: 0.2)
        let ls = textSize(label, lf, width: 560, lineGap: CTFontGetSize(lf) * 0.2)
        text(ctx, label, lf, ink, centreX: box.minX + 236 + 280, top: box.midY - ls.height / 2,
             width: 560, align: .left, lineGap: CTFontGetSize(lf) * 0.2)
        ctx.restoreGState()
    }

    let note = str(r, "line1")
    if !note.isEmpty {
        let p = easeOutCubic(cue(frame, from: 126, len: 22))
        ctx.saveGState(); ctx.setAlpha(p)
        // The payoff was drawn in `accent`, which is the country's own flag colour — crimson on a
        // dark crimson ground for Japan, about 3:1. Every other template puts this line in ink at
        // reduced alpha, which reads on any of the two hundred grounds.
        text(ctx, note, font(40, .semibold), ink.copy(alpha: 0.82)!, centreX: W / 2,
             top: SAFE_BOT - 120 + (1 - p) * 22, width: 900)
        ctx.restoreGState()
    }
}

/// The rice bowl. The single most recognisable thing Etiqo teaches, played out rather than stated.
func tplRiceBowl(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor) {
    let tableY = MID.y + 150
    roundRect(ctx, CGRect(x: 0, y: tableY, width: W, height: H - tableY), 0, rgb("#8A5A38"))
    roundRect(ctx, CGRect(x: 0, y: tableY, width: W, height: 14), 0, rgb("#A97148"))

    let bowlC = CGPoint(x: W / 2, y: tableY - 20)

    // Rice first, bowl in front of it. The bowl is blue ceramic on purpose: a cream bowl and white
    // rice render as one indistinguishable blob, which is exactly what the first pass looked like.
    ctx.setFillColor(rgb("#FFFFFF"))
    ctx.addPath(CGPath(ellipseIn: CGRect(x: bowlC.x - 126, y: H - bowlC.y - 56,
                                         width: 252, height: 112), transform: nil))
    ctx.fillPath()

    // The chopsticks land INSIDE the rice, not hovering above it.
    let drop = easeOutCubic(cue(frame, from: 20, len: 34))
    let restY = bowlC.y + 4
    let stickY = restY - (1 - drop) * 640
    let jolt = shake(cue(frame, from: 56, len: 26), amplitude: 8)
    for dx in [CGFloat(-24), CGFloat(19)] {
        ctx.saveGState()
        ctx.translateBy(x: bowlC.x + dx + jolt, y: H - stickY)
        ctx.rotate(by: dx < 0 ? 0.05 : -0.035)
        ctx.setFillColor(rgb("#D8AE3A"))
        ctx.addPath(CGPath(roundedRect: CGRect(x: -11, y: -20, width: 22, height: 340),
                           cornerWidth: 11, cornerHeight: 11, transform: nil))
        ctx.fillPath()
        ctx.restoreGState()
    }

    let bowlBody = CGMutablePath()
    bowlBody.move(to: CGPoint(x: bowlC.x - 172, y: H - bowlC.y))
    bowlBody.addCurve(to: CGPoint(x: bowlC.x + 172, y: H - bowlC.y),
                      control1: CGPoint(x: bowlC.x - 146, y: H - bowlC.y - 210),
                      control2: CGPoint(x: bowlC.x + 146, y: H - bowlC.y - 210))
    bowlBody.closeSubpath()
    ctx.setFillColor(rgb("#34537F")); ctx.addPath(bowlBody); ctx.fillPath()
    ctx.setFillColor(rgb("#22374F"))
    ctx.addPath(CGPath(roundedRect: CGRect(x: bowlC.x - 178, y: H - bowlC.y - 13,
                                           width: 356, height: 26),
                       cornerWidth: 13, cornerHeight: 13, transform: nil))
    ctx.fillPath()

    if drop > 0.98 {
        let react = cue(frame, from: 58, len: 26)
        for (i, face) in ["😨", "😳", "😬"].enumerated() {
            let a = CGFloat(i)
            emoji(ctx, face, at: CGPoint(x: 190 + a * 350, y: tableY + 128 - easeOutBack(react) * 30),
                  size: 128 * easeOutBack(cue(frame, from: 58 + i * 6, len: 20)),
                  rotation: shake(react, amplitude: 0.12))
        }
        verdict(ctx, at: CGPoint(x: bowlC.x + 262, y: bowlC.y - 232), radius: 64, good: false,
                scale: easeOutBack(cue(frame, from: 60, len: 18)))
    }

    let headline = str(r, "headline")
    let hf = fitFont(headline, .heavy, width: 900, maxHeight: 300, maxSize: 92, minSize: 52,
                     lineGapRatio: 0.02, tracking: -1.4)
    let hp = easeOutCubic(cue(frame, from: 4, len: 18))
    ctx.saveGState(); ctx.setAlpha(hp)
    text(ctx, headline, hf, ink, centreX: W / 2, top: SAFE_TOP + 10, width: 900,
         lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.4)
    ctx.restoreGState()

    let bodyP = easeOutCubic(cue(frame, from: 100, len: 26))
    let body = str(r, "line1")
    if bodyP > 0.01 {
        let bf = fitFont(body, .medium, width: 800, maxHeight: 190, maxSize: 40, minSize: 27,
                         lineGapRatio: 0.24)
        let bs = textSize(body, bf, width: 800, lineGap: CTFontGetSize(bf) * 0.24)
        let plateH = bs.height + 84
        ctx.saveGState(); ctx.setAlpha(bodyP)
        roundRect(ctx, CGRect(x: 80, y: SAFE_BOT - plateH + 10, width: W - 160, height: plateH), 34,
                  rgb("#000000", 0.42))
        text(ctx, body, bf, ink, centreX: W / 2, top: SAFE_BOT - plateH + 52, width: 800,
             lineGap: CTFontGetSize(bf) * 0.24)
        ctx.restoreGState()
    }
}

/// Native script scales in, sound bars pulse, the meaning lands underneath.
func tplPhrase(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor) {
    let native = str(r, "native")
    let nf = fitFont(native, .heavy, width: 940, maxHeight: 360, maxSize: 230, minSize: 56,
                     tracking: -2, singleLine: true)
    let ns = textSize(native, nf, width: 940, tracking: -2)
    let pop = easeOutBack(cue(frame, from: 8, len: 26))
    let top = MID.y - 300
    ctx.saveGState()
    ctx.translateBy(x: W / 2, y: H - (top + ns.height / 2))
    ctx.scaleBy(x: pop, y: pop)
    ctx.translateBy(x: -W / 2, y: -(H - (top + ns.height / 2)))
    text(ctx, native, nf, ink, centreX: W / 2, top: top, width: 940, tracking: -2)
    ctx.restoreGState()

    if frame > 38 {
        soundWave(ctx, centre: CGPoint(x: W / 2, y: top + ns.height + 100), frame: frame, colour: accent)
    }

    let rp = easeOutBack(cue(frame, from: 52, len: 22))
    ctx.saveGState(); ctx.setAlpha(min(1, rp))
    let rh = text(ctx, str(r, "headline"), font(64, .bold), ink.copy(alpha: 0.95)!, centreX: W / 2,
                  top: top + ns.height + 190, width: 940, tracking: -0.5)
    ctx.restoreGState()

    let mp = easeOutCubic(cue(frame, from: 74, len: 24))
    ctx.saveGState(); ctx.setAlpha(mp)
    text(ctx, str(r, "line1"), font(44, .medium), ink.copy(alpha: 0.72)!, centreX: W / 2,
         top: top + ns.height + 190 + rh + 26, width: 900)
    ctx.restoreGState()

    let np = easeOutCubic(cue(frame, from: 108, len: 24))
    if !str(r, "line2").isEmpty {
        ctx.saveGState(); ctx.setAlpha(np)
        text(ctx, str(r, "line2"), font(38, .medium), ink.copy(alpha: 0.66)!, centreX: W / 2,
             top: SAFE_BOT - 150, width: 880, lineGap: 8)
        ctx.restoreGState()
    }
}

/// The app itself, sliding up with the badge landing after it.
func tplPhone(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor,
              _ badge: CGImage?) {
    let headline = str(r, "headline")
    let hf = fitFont(headline, .heavy, width: 900, maxHeight: 250, maxSize: 84, minSize: 48,
                     lineGapRatio: 0.02, tracking: -1.3)
    let hp = easeOutCubic(cue(frame, from: 2, len: 18))
    ctx.saveGState(); ctx.setAlpha(hp)
    let hh = text(ctx, headline, hf, ink, centreX: W / 2, top: SAFE_TOP - 40 + (1 - hp) * 24,
                  width: 900, lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.3)
    ctx.restoreGState()

    let sp = easeOutCubic(cue(frame, from: 14, len: 20))
    ctx.saveGState(); ctx.setAlpha(sp)
    let sh = text(ctx, str(r, "line1"), font(40, .medium), ink.copy(alpha: 0.78)!, centreX: W / 2,
                  top: SAFE_TOP - 40 + hh + 18, width: 900)
    ctx.restoreGState()

    let deviceTop = SAFE_TOP - 40 + hh + 18 + sh + 60
    if let path = r["image"] as? String, let shot = loadImage(path) {
        let rise = easeOutCubic(cue(frame, from: 22, len: 34))
        let float = sin(CGFloat(frame) * 0.05) * 10
        let deviceW: CGFloat = 470
        let bezel: CGFloat = 13
        let screenW = deviceW - bezel * 2
        let screenH = screenW * CGFloat(shot.height) / CGFloat(shot.width)
        let deviceH = screenH + bezel * 2
        let y = deviceTop + (1 - rise) * 420 + float
        let x = W / 2 - deviceW / 2

        ctx.saveGState()
        ctx.setAlpha(rise)
        ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 56,
                      color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.5))
        ctx.setFillColor(rgb("#3A322C"))
        ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: H - y - deviceH, width: deviceW, height: deviceH),
                           cornerWidth: 58, cornerHeight: 58, transform: nil))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setAlpha(rise)
        ctx.addPath(CGPath(roundedRect: CGRect(x: x + bezel, y: H - y - deviceH + bezel,
                                               width: screenW, height: screenH),
                           cornerWidth: 46, cornerHeight: 46, transform: nil))
        ctx.clip()
        ctx.draw(shot, in: CGRect(x: x + bezel, y: H - y - deviceH + bezel,
                                  width: screenW, height: screenH))
        ctx.restoreGState()
    }

    badgeAt(ctx, badge, centreY: SAFE_BOT - 30, height: 84,
            scale: easeOutBack(cue(frame, from: 108, len: 22)))
}

/// Options land one at a time, a bar drains, and the card asks rather than tells.
func tplQuiz(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor) {
    let headline = str(r, "headline")
    let hf = fitFont(headline, .heavy, width: 900, maxHeight: 300, maxSize: 84, minSize: 46,
                     lineGapRatio: 0.02, tracking: -1.3)
    let hp = easeOutCubic(cue(frame, from: 2, len: 18))
    ctx.saveGState(); ctx.setAlpha(hp)
    let hh = text(ctx, headline, hf, ink, centreX: W / 2, top: SAFE_TOP + 10 + (1 - hp) * 22,
                  width: 900, lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.3)
    ctx.restoreGState()

    let options = r["options"] as? [String] ?? []
    let letters = ["A", "B", "C", "D"]
    var y = SAFE_TOP + 30 + hh + 60
    for (i, opt) in options.enumerated() {
        let at = 26 + i * 14
        let p = easeOutBack(cue(frame, from: at, len: 20))
        guard p > 0.02 else { y += 150; continue }
        let boxH: CGFloat = 132
        let dx = (1 - easeOutCubic(cue(frame, from: at, len: 20))) * 460
        let box = CGRect(x: W / 2 - 440 + dx, y: y, width: 880, height: boxH)
        ctx.saveGState(); ctx.setAlpha(min(1, p))
        roundRect(ctx, box, 30, ink.copy(alpha: 0.12)!)
        ctx.setFillColor(accent)
        ctx.addPath(CGPath(ellipseIn: CGRect(x: box.minX + 34, y: H - box.midY - 31,
                                             width: 62, height: 62), transform: nil))
        ctx.fillPath()
        text(ctx, letters[min(i, 3)], font(36, .heavy), rgb("#1A1210"),
             centreX: box.minX + 65, top: box.midY - 24, width: 62)
        let of = fitFont(opt, .semibold, width: 660, maxHeight: 110, maxSize: 44, minSize: 28,
                         lineGapRatio: 0.18)
        let os = textSize(opt, of, width: 660, lineGap: CTFontGetSize(of) * 0.18)
        text(ctx, opt, of, ink.copy(alpha: 0.94)!, centreX: box.minX + 130 + 330,
             top: box.midY - os.height / 2, width: 660, align: .left,
             lineGap: CTFontGetSize(of) * 0.18)
        ctx.restoreGState()
        y += boxH + 22
    }

    // A bar that drains, because a countdown is the cheapest reason to keep watching.
    let drain = clamp01(CGFloat(frame - 76) / 74)
    if frame > 74 {
        roundRect(ctx, CGRect(x: 100, y: y + 26, width: W - 200, height: 16), 8, ink.copy(alpha: 0.16)!)
        roundRect(ctx, CGRect(x: 100, y: y + 26, width: (W - 200) * (1 - drain), height: 16), 8, accent)
    }
    let p = easeOutBack(cue(frame, from: 150, len: 20))
    if p > 0.02 {
        ctx.saveGState(); ctx.setAlpha(min(1, p))
        text(ctx, "Answer in the comments 👇", font(44, .bold), ink, centreX: W / 2,
             top: y + 70, width: 900)
        ctx.restoreGState()
    }
}

/// Flags cascade in, then the single rule they all share.
func tplFlagRush(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor) {
    let flags = r["flags"] as? [String] ?? []
    let cols = 4
    let cell: CGFloat = 190
    let rows = (flags.count + cols - 1) / cols
    let gridW = CGFloat(cols) * cell
    let startY = SAFE_TOP + 60
    for (i, fl) in flags.enumerated() {
        let at = 4 + i * 5
        let p = easeOutBack(cue(frame, from: at, len: 20))
        guard p > 0.02 else { continue }
        let c = i % cols, rw = i / cols
        let x = W / 2 - gridW / 2 + cell / 2 + CGFloat(c) * cell
        let y = startY + CGFloat(rw) * cell + cell / 2
        let wob = sin(CGFloat(frame) * 0.07 + CGFloat(i)) * 0.05
        emoji(ctx, fl, at: CGPoint(x: x, y: y), size: 128 * p, rotation: wob)
    }

    let gridBottom = startY + CGFloat(rows) * cell + 40
    let hp = easeOutBack(cue(frame, from: 56, len: 24))
    let headline = str(r, "headline")
    let hf = fitFont(headline, .heavy, width: 920, maxHeight: 340, maxSize: 92, minSize: 48,
                     lineGapRatio: 0.02, tracking: -1.4)
    ctx.saveGState(); ctx.setAlpha(min(1, hp))
    let hh = text(ctx, headline, hf, ink, centreX: W / 2, top: gridBottom, width: 920,
                  lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.4)
    ctx.restoreGState()

    let bp = easeOutCubic(cue(frame, from: 92, len: 26))
    let body = str(r, "line1")
    if !body.isEmpty {
        let bf = fitFont(body, .medium, width: 880, maxHeight: 260, maxSize: 42, minSize: 28,
                         lineGapRatio: 0.24)
        ctx.saveGState(); ctx.setAlpha(bp)
        text(ctx, body, bf, ink.copy(alpha: 0.85)!, centreX: W / 2, top: gridBottom + hh + 46,
             width: 880, lineGap: CTFontGetSize(bf) * 0.24)
        ctx.restoreGState()
    }
}

/// A prop, a statement, and confetti. For the facts that are simply a delight.
func tplPop(_ ctx: CGContext, _ r: Reel, frame: Int, ink: CGColor, accent: CGColor,
            _ badge: CGImage?) {
    let prop = str(r, "prop")
    let pp = easeOutBack(cue(frame, from: 4, len: 24))
    let bob = sin(CGFloat(frame) * 0.07) * 16
    emoji(ctx, prop, at: CGPoint(x: W / 2, y: MID.y - 330 + bob), size: 300 * pp,
          rotation: shake(cue(frame, from: 60, len: 30), amplitude: 0.12))
    confetti(ctx, progress: cue(frame, from: 20, len: 50),
             origin: CGPoint(x: W / 2, y: MID.y - 330), accent: accent)

    let headline = str(r, "headline")
    let hf = fitFont(headline, .heavy, width: 920, maxHeight: 400, maxSize: 100, minSize: 50,
                     lineGapRatio: 0.02, tracking: -1.5)
    let hp = easeOutBack(cue(frame, from: 26, len: 24))
    ctx.saveGState(); ctx.setAlpha(min(1, hp))
    let hh = text(ctx, headline, hf, ink, centreX: W / 2, top: MID.y - 130, width: 920,
                  lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.5)
    ctx.restoreGState()

    let bp = easeOutCubic(cue(frame, from: 72, len: 26))
    let body = str(r, "line1")
    if !body.isEmpty {
        let bf = fitFont(body, .medium, width: 880, maxHeight: 280, maxSize: 42, minSize: 28,
                         lineGapRatio: 0.24)
        ctx.saveGState(); ctx.setAlpha(bp)
        text(ctx, body, bf, ink.copy(alpha: 0.85)!, centreX: W / 2, top: MID.y - 130 + hh + 46,
             width: 880, lineGap: CTFontGetSize(bf) * 0.24)
        ctx.restoreGState()
    }
    if r["badge"] != nil {
        badgeAt(ctx, badge, centreY: SAFE_BOT - 20, height: 84,
                scale: easeOutBack(cue(frame, from: 120, len: 22)))
    }
}

// MARK: - Drive

let args = CommandLine.arguments
guard args.count > 2 else {
    FileHandle.standardError.write("usage: swift Tools/makesocialreels.swift <reels.json> <outdir>\n"
        .data(using: .utf8)!)
    exit(2)
}
let outDir = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
guard let raw = try? Data(contentsOf: URL(fileURLWithPath: args[1])),
      let spec = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
      let reels = spec["reels"] as? [Reel] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!); exit(1)
}
let badge = (spec["badgeWht"] as? String).flatMap(loadImage)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let onlyIDs: Set<String>? = ProcessInfo.processInfo.environment["ONLY"]
    .map { Set($0.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }) }

var made = 0
for r in reels {
    let id = str(r, "id")
    if let onlyIDs, !onlyIDs.contains(id) { continue }
    let tpl = str(r, "tpl")
    let url = outDir.appendingPathComponent("\(id)-\(tpl).mp4")
    try? FileManager.default.removeItem(at: url)

    guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { continue }
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: Int(W), AVVideoHeightKey: Int(H),
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 12_000_000,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
        ],
    ])
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: input,
        sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: Int(W), kCVPixelBufferHeightKey as String: Int(H)])
    writer.add(input)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    let bg = r["bg"] as? [String] ?? ["#222222", "#111111"]
    let ink = rgb(str(r, "ink").isEmpty ? "#FDF7F2" : str(r, "ink"))
    let accent = rgb(str(r, "accent").isEmpty ? "#C0512B" : str(r, "accent"))

    var frame = 0
    while frame < FRAMES {
        guard input.isReadyForMoreMediaData else { usleep(1500); continue }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
        guard let buf = pb else { break }
        CVPixelBufferLockBaseAddress(buf, [])
        guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(W),
                                  height: Int(H), bitsPerComponent: 8,
                                  bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: space,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                              CGBitmapInfo.byteOrder32Big.rawValue) else { break }
        ctx.setShouldAntialias(true)
        background(ctx, rgb(bg[0]), rgb(bg.count > 1 ? bg[1] : bg[0]), frame: frame)
        // Country attribution is composited on afterwards by Tools/addcountrytags.py so
        // every set carries the same chip in the same place.

        switch tpl {
        case "bubble":   tplBubble(ctx, r, frame: frame, ink: ink, accent: accent)
        case "xcheck":   tplXCheck(ctx, r, frame: frame, ink: ink, accent: accent)
        case "count":    tplCount(ctx, r, frame: frame, ink: ink, accent: accent)
        case "versus":   tplVersus(ctx, r, frame: frame, ink: ink, accent: accent)
        case "ricebowl": tplRiceBowl(ctx, r, frame: frame, ink: ink, accent: accent)
        case "phrase":   tplPhrase(ctx, r, frame: frame, ink: ink, accent: accent)
        case "phone":    tplPhone(ctx, r, frame: frame, ink: ink, accent: accent, badge)
        case "quiz":     tplQuiz(ctx, r, frame: frame, ink: ink, accent: accent)
        case "flagrush": tplFlagRush(ctx, r, frame: frame, ink: ink, accent: accent)
        case "pop":      tplPop(ctx, r, frame: frame, ink: ink, accent: accent, badge)
        default: break
        }
        if tpl != "phone" { wordmark(ctx, ink, frame: frame) }

        CVPixelBufferUnlockBaseAddress(buf, [])
        adaptor.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: FPS))
        frame += 1
    }
    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()
    if writer.status == .completed { made += 1 } else {
        FileHandle.standardError.write("FAILED \(id): \(String(describing: writer.error))\n"
            .data(using: .utf8)!)
    }
}
print("rendered \(made) reels to \(outDir.path)")

// Shared furniture for set 8. Every reel in this set is a one-off scene, so this file holds only
// what is genuinely common to all of them: timing curves, type fitting, the headline, the caption
// plate and the safe areas. There is deliberately no template here.

import AppKit
import CoreGraphics
import CoreText

public let FPS8: Int32 = 30
public let FRAMES8 = 198

// Safe areas, measured against Instagram's own chrome rather than guessed.
public let SAFE_TOP: CGFloat = 200
public let SAFE_BOTTOM: CGFloat = 1670

public typealias R8 = [String: Any]
public func s8(_ r: R8, _ k: String) -> String { r[k] as? String ?? "" }
public func c8(_ r: R8, _ k: String, _ fallback: String) -> CGColor {
    let v = s8(r, k); return oRGB(v.isEmpty ? fallback : v)
}

public func q(_ f: Int, _ from: Int, _ len: Int) -> CGFloat {
    min(1, max(0, CGFloat(f - from) / CGFloat(max(1, len))))
}
public func back(_ t: CGFloat, _ o: CGFloat = 2.2) -> CGFloat {
    let p = min(1, max(0, t)) - 1; return p * p * ((o + 1) * p + o) + 1
}
public func ease(_ t: CGFloat) -> CGFloat { let p = 1 - min(1, max(0, t)); return 1 - p * p * p }
public func easeIO(_ t: CGFloat) -> CGFloat {
    let x = min(1, max(0, t))
    return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
}
public func wob(_ t: CGFloat, _ a: CGFloat, _ cyc: CGFloat = 4) -> CGFloat {
    let x = min(1, max(0, t)); return sin(x * .pi * 2 * cyc) * a * (1 - x)
}
public func blinkOf(_ f: Int) -> CGFloat { let m = f % 98; return m < 5 ? sin(CGFloat(m) / 5 * .pi) : 0 }
/// Smooth 0→1→0 pulse, for anything that swells and settles.
public func pulse(_ t: CGFloat) -> CGFloat { sin(min(1, max(0, t)) * .pi) }

public func fit(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
                to: CGFloat, gapRatio: CGFloat = 0) -> CTFont {
    var size = from
    while size > to {
        let f = sFont(size, w)
        let ps = NSMutableParagraphStyle(); ps.alignment = .center
        ps.lineSpacing = size * gapRatio; ps.lineBreakMode = .byWordWrapping
        if hgt(s, f, width: width, gap: size * gapRatio) <= maxH { return f }
        size -= 2
    }
    return sFont(to, w)
}
/// Height of `s` as CoreText will ACTUALLY lay it out.
///
/// `CTFramesetterSuggestFrameSizeWithConstraints` under-reports for a string that contains a hard
/// break AND then wraps: it returns a two-line height for text `CTFrameDraw` puts on three lines.
/// Every headline here is two hard-broken lines, either of which may wrap, so the suggestion API is
/// exactly wrong for this use. Measuring the laid-out lines is the only reliable answer.
public func hgt(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0) -> CGFloat {
    let ps = NSMutableParagraphStyle(); ps.alignment = .center
    ps.lineSpacing = gap; ps.lineBreakMode = .byWordWrapping
    let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps])
    let set = CTFramesetterCreateWithAttributedString(a)
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 100_000), transform: nil)
    let frame = CTFramesetterCreateFrame(set, CFRangeMake(0, 0), path, nil)
    guard let lines = CTFrameGetLines(frame) as? [CTLine], !lines.isEmpty else { return 0 }
    var origins = [CGPoint](repeating: .zero, count: lines.count)
    CTFrameGetLineOrigins(frame, CFRangeMake(0, 0), &origins)
    var asc: CGFloat = 0, desc: CGFloat = 0
    CTLineGetTypographicBounds(lines[0], &asc, nil, nil)
    CTLineGetTypographicBounds(lines[lines.count - 1], nil, &desc, nil)
    return ceil((origins[0].y + asc) - (origins[lines.count - 1].y - desc)) + 2
}
public func wid(_ s: String, _ f: CTFont, track: CGFloat = 0) -> CGFloat {
    let a = NSAttributedString(string: s, attributes: [.font: f, .kern: track])
    return ceil(CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(a), []).width)
}

/// The hook. Returns the y where it ends, so a scene can lay itself out underneath.
@discardableResult
public func headline(_ c: CGContext, _ text: String, f: Int, at: Int = 4, top: CGFloat = 230,
                     maxH: CGFloat = 230, ink: CGColor = oRGB("#FFF6EC"),
                     width: CGFloat = 920) -> CGFloat {
    guard !text.isEmpty else { return top }
    let hf = fit(text, .heavy, width: width, maxH: maxH, from: 86, to: 44, gapRatio: 0.02)
    let gap = CTFontGetSize(hf) * 0.02
    let h = hgt(text, hf, width: width, gap: gap)
    c.saveGState(); c.setAlpha(ease(q(f, at, 18)))
    sText(c, text, hf, ink, cx: CW / 2, top: top, width: width, gap: gap)
    c.restoreGState()
    return top + h
}

/// Body copy on a die-cut plate. White type straight onto a coloured field is unreadable on a phone
/// however large it is, which is why this is a plate and not just text.
@discardableResult
public func caption(_ c: CGContext, _ text: String, f: Int, at: Int, bottom: CGFloat = SAFE_BOTTOM,
                    width: CGFloat = 940, rim: CGColor = oRGB("#F0E2C8")) -> CGFloat {
    guard !text.isEmpty, f >= at else { return bottom }
    let p = ease(q(f, at, 24))
    let bf = fit(text, .semibold, width: width - 96, maxH: 240, from: 42, to: 30, gapRatio: 0.24)
    let gap = CTFontGetSize(bf) * 0.24
    let bh = hgt(text, bf, width: width - 96, gap: gap)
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

public func chip(_ c: CGContext, _ s: String, f: Int, ink: CGColor = oRGB("#FFF6EC"),
                 y: CGFloat = 150) {
    guard !s.isEmpty else { return }
    let p = back(q(f, 2, 16))
    let fo = sFont(34, .bold)
    let w = wid(s, fo, track: 3) + 70
    let box = CGRect(x: CW / 2 - w / 2, y: y, width: w, height: 72)
    c.saveGState()
    c.translateBy(x: CW / 2, y: CH - box.midY); c.scaleBy(x: p, y: p)
    c.translateBy(x: -CW / 2, y: -(CH - box.midY))
    sRect(c, box, 36, oRGB("#000000", 0.42))
    sText(c, s, fo, ink, cx: CW / 2, top: box.minY + 16, width: w, track: 3)
    c.restoreGState()
}

public func confetti(_ c: CGContext, progress: CGFloat, at o: CGPoint, n: Int = 60,
                     cols: [CGColor] = [oRGB("#F5883F"), oRGB("#FFD166"), oRGB("#2FBF6B"),
                                        oRGB("#FFF6EC"), oRGB("#E8622F"), oRGB("#7FC3E8")]) {
    guard progress > 0, progress < 1.6 else { return }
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

/// The ground every scene starts from: a deep field, a soft sunburst and a halftone floor. Scenes
/// override or skip it, but having one call means no scene ever ships on flat, empty colour.
public func ground(_ c: CGContext, deep: CGColor, accent: CGColor, f: Int, pattern: APat? = nil,
                   rays: Bool = true, halftone: Bool = true) {
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, deep)
    if let pattern {
        aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), pattern,
                 ink: oRGB("#FFFFFF", 0.05), scale: 1.2)
    }
    if rays {
        aRays(c, at: CGPoint(x: CW / 2, y: 900), count: 22, radius: 1500,
              colour: oRGB("#FFFFFF", 0.045), spin: CGFloat(f) * 0.003)
    }
    if halftone {
        aHalftone(c, CGRect(x: 0, y: 1180, width: CW, height: 740),
                  colour: accent.copy(alpha: 0.42)!, pitch: 30, angle: 0, from: 0.08, to: 1.0)
    }
}

public let INK = oRGB("#FFF6EC")
public let RIM_L = oRGB("#FFF6EC")
public let RIM_D = oRGB("#2A1B14")

// Shared furniture for the advert set.
//
// Unlike the editorial reels, these ten are a CAMPAIGN: the headline, the call to action and the
// badge sit in the same place in all ten so they read as one advertiser. Only the middle third —
// the hero — differs. That consistency is what makes a paid set look bought rather than assembled.

import AppKit
import CoreGraphics
import CoreText

public let AD_FPS: Int32 = 30
public let AD_FRAMES = 198

// The hero band. Headline sits above it, the call to action below it.
public let AD_HERO_TOP: CGFloat = 470
public let AD_HERO_BOTTOM: CGFloat = 1330

public typealias AD = [String: Any]
public func a8(_ r: AD, _ k: String) -> String { r[k] as? String ?? "" }
public func aCol(_ r: AD, _ k: String, _ fallback: String) -> CGColor {
    let v = a8(r, k); return oRGB(v.isEmpty ? fallback : v)
}

public func aq(_ f: Int, _ from: Int, _ len: Int) -> CGFloat {
    min(1, max(0, CGFloat(f - from) / CGFloat(max(1, len))))
}
public func aEase(_ t: CGFloat) -> CGFloat { let p = 1 - min(1, max(0, t)); return 1 - p * p * p }
public func aBack(_ t: CGFloat, _ o: CGFloat = 2.2) -> CGFloat {
    let p = min(1, max(0, t)) - 1; return p * p * ((o + 1) * p + o) + 1
}
public func aIO(_ t: CGFloat) -> CGFloat {
    let x = min(1, max(0, t)); return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
}
public func aWob(_ t: CGFloat, _ amp: CGFloat, _ cyc: CGFloat = 4) -> CGFloat {
    let x = min(1, max(0, t)); return sin(x * .pi * 2 * cyc) * amp * (1 - x)
}
public func aPulse(_ t: CGFloat) -> CGFloat { sin(min(1, max(0, t)) * .pi) }
public func aBlink(_ f: Int) -> CGFloat { let m = f % 98; return m < 5 ? sin(CGFloat(m) / 5 * .pi) : 0 }

public func aFit(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
                 to: CGFloat, gapRatio: CGFloat = 0) -> CTFont {
    var size = from
    while size > to {
        let f = sFont(size, w)
        if aHgt(s, f, width: width, gap: size * gapRatio) <= maxH { return f }
        size -= 2
    }
    return sFont(to, w)
}

/// Height as CoreText actually lays it out. The suggestion API under-reports for a string that
/// hard-breaks on \n and then wraps, which every headline here does.
public func aHgt(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0) -> CGFloat {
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
public func aWid(_ s: String, _ f: CTFont, track: CGFloat = 0) -> CGFloat {
    let a = NSAttributedString(string: s, attributes: [.font: f, .kern: track])
    return ceil(CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(a), []).width)
}

/// The campaign ground: a vertical gradient, a slow sunburst and a halftone floor.
public func adGround(_ c: CGContext, top: CGColor, deep: CGColor, f: Int) {
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp, colors: [top, deep] as CFArray, locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: CH), end: CGPoint(x: 0, y: 0), options: [])
    }
    aRays(c, at: CGPoint(x: CW / 2, y: 820), count: 24, radius: 1500,
          colour: oRGB("#FFFFFF", 0.040), spin: CGFloat(f) * 0.0026)
    aHalftone(c, CGRect(x: 0, y: 1240, width: CW, height: 680),
              colour: deep.copy(alpha: 0.55)!, pitch: 30, angle: 0, from: 0.06, to: 1.0)
}

/// The hook. Every advert opens on it, and it must be readable by ~1.2s.
@discardableResult
public func adHeadline(_ c: CGContext, _ text: String, f: Int, at: Int = 2, top: CGFloat = 210,
                       maxH: CGFloat = 230, ink: CGColor = oRGB("#FFF6EC")) -> CGFloat {
    guard !text.isEmpty else { return top }
    let hf = aFit(text, .heavy, width: 930, maxH: maxH, from: 92, to: 46, gapRatio: 0.02)
    let gap = CTFontGetSize(hf) * 0.02
    let h = aHgt(text, hf, width: 930, gap: gap)
    let p = aEase(aq(f, at, 14))
    c.saveGState(); c.setAlpha(p)
    c.translateBy(x: 0, y: (1 - p) * -26)
    sText(c, text, hf, ink, cx: CW / 2, top: top, width: 930, gap: gap)
    c.restoreGState()
    return top + h
}

/// The call to action: one line of value, then Apple's badge. Held to the end of the reel rather
/// than flashed, because a viewer who decides at 5.8s still needs somewhere to look.
public func adCTA(_ c: CGContext, sub: String, cta: String, badge: CGImage?, f: Int, at: Int = 118) {
    guard f >= at else { return }
    let p = aEase(aq(f, at, 20))
    c.saveGState(); c.setAlpha(p)
    c.translateBy(x: 0, y: (1 - p) * -22)

    if !sub.isEmpty {
        let sf = aFit(sub, .semibold, width: 900, maxH: 110, from: 38, to: 27, gapRatio: 0.2)
        let sh = aHgt(sub, sf, width: 900, gap: CTFontGetSize(sf) * 0.2)
        sText(c, sub, sf, oRGB("#FFF6EC", 0.94), cx: CW / 2, top: 1392 - sh / 2, width: 900,
              gap: CTFontGetSize(sf) * 0.2)
    }
    if !cta.isEmpty {
        let cf = sFont(31, .bold)
        sText(c, cta.uppercased(), cf, oRGB("#FFD9A8"), cx: CW / 2, top: 1462, width: 900, track: 4)
    }
    // Apple's own artwork, unaltered, scaled proportionally. Nothing else is permitted.
    if let badge {
        let bh: CGFloat = 112 * aBack(aq(f, at + 8, 18), 1.5)
        let bw = bh * CGFloat(badge.width) / CGFloat(badge.height)
        c.draw(badge, in: CGRect(x: CW / 2 - bw / 2, y: CH - 1600 - bh / 2, width: bw, height: bh))
    }
    c.restoreGState()
}

public let AD_INK = oRGB("#FFF6EC")
public let AD_RIM_L = oRGB("#FFF6EC")
public let AD_RIM_D = oRGB("#2A1B14")

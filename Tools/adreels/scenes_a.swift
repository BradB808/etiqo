import AppKit
import CoreGraphics
import CoreText

// Adverts 01-05 of the campaign.
//
// Every one of these is a paid, skippable impression, so the shape is always the same: something is
// already moving on frame zero, the product is on screen and unobstructed for well over a second,
// and Apple's badge is held to the last frame by `adCTA`. Only the middle third differs.
//
// Everything below is flat vector built from rounded rects, ellipses, polygons and lines, matching
// scenes.swift. Helpers are private and suffixed `A` so the second batch cannot collide with them.

// MARK: - Local plumbing

/// Transform around a page-coordinate pivot. Every helper here draws in y-DOWN page coordinates and
/// flips on the way in, so a transform composed in context space still lines up.
private func pXformA(_ c: CGContext, pivot: CGPoint, rot: CGFloat = 0, dx: CGFloat = 0,
                     dy: CGFloat = 0, scale: CGFloat = 1, _ body: () -> Void) {
    c.saveGState()
    c.translateBy(x: dx, y: -dy)
    c.translateBy(x: pivot.x, y: CH - pivot.y)
    c.rotate(by: rot)
    c.scaleBy(x: scale, y: scale)
    c.translateBy(x: -pivot.x, y: -(CH - pivot.y))
    body()
    c.restoreGState()
}

private func pLerpA(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let u = min(1, max(0, t))
    let x = a.components ?? [0, 0, 0, 1], y = b.components ?? [0, 0, 0, 1]
    guard x.count >= 3, y.count >= 3 else { return b }
    return CGColor(srgbRed: x[0] + (y[0] - x[0]) * u, green: x[1] + (y[1] - x[1]) * u,
                   blue: x[2] + (y[2] - x[2]) * u, alpha: a.alpha + (b.alpha - a.alpha) * u)
}

/// A stroked circle in page coordinates.
private func pRingA(_ c: CGContext, at p: CGPoint, _ rad: CGFloat, _ w: CGFloat, _ col: CGColor) {
    guard rad > 1 else { return }
    c.setStrokeColor(col); c.setLineWidth(w)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rad, y: CH - p.y - rad, width: rad * 2,
                                       height: rad * 2), transform: nil))
    c.strokePath()
}

/// Clip everything in `body` to a rounded rect given in page coordinates.
private func pClipA(_ c: CGContext, _ r: CGRect, _ rad: CGFloat, _ body: () -> Void) {
    c.saveGState()
    c.addPath(CGPath(roundedRect: CGRect(x: r.minX, y: CH - r.maxY, width: r.width,
                                         height: r.height),
                     cornerWidth: rad, cornerHeight: rad, transform: nil))
    c.clip()
    body()
    c.restoreGState()
}

/// A soft radial wash, page coordinates.
private func pGlowA(_ c: CGContext, at p: CGPoint, _ rad: CGFloat, _ col: CGColor, _ a: CGFloat) {
    guard a > 0.005, rad > 1 else { return }
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let g = CGGradient(colorsSpace: sp,
                             colors: [col.copy(alpha: a)!, col.copy(alpha: 0)!] as CFArray,
                             locations: [0, 1]) else { return }
    c.saveGState()
    c.drawRadialGradient(g, startCenter: CGPoint(x: p.x, y: CH - p.y), startRadius: rad * 0.06,
                         endCenter: CGPoint(x: p.x, y: CH - p.y), endRadius: rad, options: [])
    c.restoreGState()
}

/// A vertical gradient inside a page rect.
private func pVGradA(_ c: CGContext, _ r: CGRect, _ top: CGColor, _ bot: CGColor) {
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let g = CGGradient(colorsSpace: sp, colors: [top, bot] as CFArray,
                             locations: [0, 1]) else { return }
    c.saveGState()
    c.clip(to: CGRect(x: r.minX, y: CH - r.maxY, width: r.width, height: r.height))
    c.drawLinearGradient(g, start: CGPoint(x: 0, y: CH - r.minY), end: CGPoint(x: 0, y: CH - r.maxY),
                         options: [])
    c.restoreGState()
}

/// The screen rectangle `device` will paint, in page coordinates. Needed by any scene that lights
/// the glass up or pours something into it.
private func pScreenA(centre: CGPoint, width: CGFloat, cropTop: CGFloat = 0) -> CGRect {
    let bez = width * 0.031
    let sw = width - bez * 2
    let sh = sw * 1347 / 620 * (1 - cropTop)
    let dh = sh + bez * 2
    return CGRect(x: centre.x - sw / 2, y: centre.y - dh / 2 + bez, width: sw, height: sh)
}

private func pCommaA(_ n: Int) -> String {
    var out = "", k = 0
    for ch in String(max(0, n)).reversed() {
        if k > 0 && k % 3 == 0 { out.append(",") }
        out.append(ch); k += 1
    }
    return String(out.reversed())
}

private func pConfettiA(_ c: CGContext, at o: CGPoint, t: CGFloat, n: Int, seed: Int) {
    guard t > 0.001, t < 1 else { return }
    let cols = [oRGB("#FFD9A8"), oRGB("#F5883F"), oRGB("#FFF6EC"), oRGB("#7ED0B4"), oRGB("#FF6B57")]
    for i in 0..<n {
        let ang = sRnd(i &+ seed) * .pi * 2
        let sp = 200 + sRnd(i &+ seed &+ 77) * 460
        let x = o.x + cos(ang) * sp * t
        let y = o.y + sin(ang) * sp * t + 700 * t * t
        let al = max(0, 1 - t * 1.2)
        guard al > 0.02, y < 1400 else { continue }
        let w = 13 + sRnd(i &+ seed &+ 31) * 13
        c.saveGState(); c.setAlpha(al)
        pXformA(c, pivot: CGPoint(x: x, y: y), rot: t * 8 * (sRnd(i &+ 5) - 0.5)) {
            sRect(c, CGRect(x: x - w / 2, y: y - w * 0.36, width: w, height: w * 0.72), 3,
                  cols[i % cols.count])
        }
        c.restoreGState()
    }
}

// MARK: - Props: 01 mistake-montage

/// A rice bowl with two chopsticks driven upright into it — the funeral offering, and the single
/// most reliably offensive thing a visitor can do at a Japanese table without noticing.
private func pRiceBowlA(_ c: CGContext, at p: CGPoint, s: CGFloat) {
    let bw = 148 * s, bh = 96 * s
    sEllipse(c, CGPoint(x: p.x, y: p.y + bh * 1.9), bw * 0.86, 24 * s, oRGB("#000000", 0.28))

    let body = CGMutablePath()
    body.move(to: CGPoint(x: p.x - bw, y: CH - p.y))
    body.addCurve(to: CGPoint(x: p.x + bw, y: CH - p.y),
                  control1: CGPoint(x: p.x - bw * 0.88, y: CH - p.y - bh * 1.78),
                  control2: CGPoint(x: p.x + bw * 0.88, y: CH - p.y - bh * 1.78))
    body.closeSubpath()
    c.setFillColor(oRGB("#2E4E7A")); c.addPath(body); c.fillPath()

    let inner = CGMutablePath()
    inner.move(to: CGPoint(x: p.x - bw * 0.62, y: CH - p.y - bh * 0.18))
    inner.addCurve(to: CGPoint(x: p.x + bw * 0.62, y: CH - p.y - bh * 0.18),
                   control1: CGPoint(x: p.x - bw * 0.5, y: CH - p.y - bh * 1.5),
                   control2: CGPoint(x: p.x + bw * 0.5, y: CH - p.y - bh * 1.5))
    inner.closeSubpath()
    c.setFillColor(oRGB("#FFFFFF", 0.10)); c.addPath(inner); c.fillPath()

    sRect(c, CGRect(x: p.x - bw * 0.34, y: p.y + bh * 1.62, width: bw * 0.68, height: 22 * s),
          11 * s, oRGB("#22395A"))
    sRect(c, CGRect(x: p.x - bw - 12 * s, y: p.y - 15 * s, width: bw * 2 + 24 * s, height: 30 * s),
          15 * s, oRGB("#22395A"))
    sRect(c, CGRect(x: p.x - bw * 0.9, y: p.y + bh * 0.5, width: bw * 1.8, height: 10 * s),
          5 * s, oRGB("#FFFFFF", 0.30))

    // Rice.
    sEllipse(c, CGPoint(x: p.x, y: p.y - 18 * s), bw * 0.82, 42 * s, oRGB("#FFF8EE"))
    sEllipse(c, CGPoint(x: p.x - bw * 0.24, y: p.y - 30 * s), bw * 0.3, 15 * s, oRGB("#FFFFFF"))
    for i in 0..<5 {
        let gx = p.x + (sRnd(i * 9) - 0.5) * bw * 1.2
        sRect(c, CGRect(x: gx, y: p.y - 8 * s + sRnd(i * 4) * 14 * s, width: 15 * s, height: 8 * s),
              4 * s, oRGB("#EFE3D2"))
    }

    // The mistake itself: standing upright, not laid on the rest.
    for (k, dx) in [CGFloat(-27), CGFloat(19)].enumerated() {
        pXformA(c, pivot: CGPoint(x: p.x + dx * s, y: p.y), rot: k == 0 ? 0.055 : -0.038) {
            sRect(c, CGRect(x: p.x + dx * s - 10 * s, y: p.y - 254 * s, width: 20 * s,
                            height: 282 * s), 10 * s, oRGB("#E3B44C"))
            sRect(c, CGRect(x: p.x + dx * s - 10 * s, y: p.y - 254 * s, width: 8 * s,
                            height: 282 * s), 4 * s, oRGB("#FFD989"))
            sRect(c, CGRect(x: p.x + dx * s - 11 * s, y: p.y - 254 * s, width: 22 * s,
                            height: 34 * s), 10 * s, oRGB("#8E3417"))
        }
    }
}

/// A shoe left on, standing on a doormat. Side profile, no foot in it.
private func pShoeA(_ c: CGContext, at p: CGPoint, s: CGFloat) {
    // Mat.
    sRect(c, CGRect(x: p.x - 168 * s, y: p.y + 4 * s, width: 336 * s, height: 74 * s), 14 * s,
          oRGB("#000000", 0.24))
    sRect(c, CGRect(x: p.x - 166 * s, y: p.y, width: 332 * s, height: 70 * s), 14 * s,
          oRGB("#6B5A4A"))
    sRect(c, CGRect(x: p.x - 152 * s, y: p.y + 9 * s, width: 304 * s, height: 52 * s), 9 * s,
          oRGB("#816E5A"))
    for i in 0..<13 {
        let x = p.x - 142 * s + CGFloat(i) * 23 * s
        sLine(c, CGPoint(x: x, y: p.y + 15 * s), CGPoint(x: x, y: p.y + 55 * s), 5 * s,
              oRGB("#5C4C3E", 0.75))
    }

    let b = p.y - 2 * s   // sole line
    // Sole.
    sPoly(c, [CGPoint(x: p.x - 108 * s, y: b),
              CGPoint(x: p.x + 120 * s, y: b),
              CGPoint(x: p.x + 126 * s, y: b - 22 * s),
              CGPoint(x: p.x - 104 * s, y: b - 24 * s)], oRGB("#2E2620"))
    sRect(c, CGRect(x: p.x - 110 * s, y: b - 32 * s, width: 238 * s, height: 13 * s), 6 * s,
          oRGB("#F0E2C8"))
    sRect(c, CGRect(x: p.x - 110 * s, y: b - 46 * s, width: 34 * s, height: 26 * s), 6 * s,
          oRGB("#2E2620"))

    // Upper.
    sPoly(c, [CGPoint(x: p.x - 104 * s, y: b - 30 * s),
              CGPoint(x: p.x - 110 * s, y: b - 96 * s),
              CGPoint(x: p.x - 74 * s, y: b - 116 * s),
              CGPoint(x: p.x - 34 * s, y: b - 108 * s),
              CGPoint(x: p.x - 16 * s, y: b - 68 * s),
              CGPoint(x: p.x + 62 * s, y: b - 54 * s),
              CGPoint(x: p.x + 108 * s, y: b - 36 * s),
              CGPoint(x: p.x + 124 * s, y: b - 24 * s)], oRGB("#B0552C"))
    // Heel counter and toe cap, so it reads as a shoe rather than a wedge.
    sPoly(c, [CGPoint(x: p.x - 104 * s, y: b - 30 * s),
              CGPoint(x: p.x - 110 * s, y: b - 96 * s),
              CGPoint(x: p.x - 74 * s, y: b - 116 * s),
              CGPoint(x: p.x - 62 * s, y: b - 30 * s)], oRGB("#8E4322"))
    sPoly(c, [CGPoint(x: p.x + 62 * s, y: b - 52 * s),
              CGPoint(x: p.x + 108 * s, y: b - 36 * s),
              CGPoint(x: p.x + 124 * s, y: b - 24 * s),
              CGPoint(x: p.x + 66 * s, y: b - 26 * s)], oRGB("#C9673A"))
    // Collar and tongue.
    sRect(c, CGRect(x: p.x - 78 * s, y: b - 122 * s, width: 50 * s, height: 18 * s), 9 * s,
          oRGB("#5E2C15"))
    sPoly(c, [CGPoint(x: p.x - 34 * s, y: b - 108 * s),
              CGPoint(x: p.x - 8 * s, y: b - 96 * s),
              CGPoint(x: p.x - 14 * s, y: b - 66 * s),
              CGPoint(x: p.x - 30 * s, y: b - 74 * s)], oRGB("#E4C79A"))
    for i in 0..<3 {
        let y = b - 92 * s + CGFloat(i) * 15 * s
        sLine(c, CGPoint(x: p.x - 24 * s + CGFloat(i) * 5 * s, y: y),
              CGPoint(x: p.x + 22 * s + CGFloat(i) * 10 * s, y: y - 6 * s), 6 * s, oRGB("#FFF0DA"))
    }
}

/// Twelve stems, wrapped. The count is the whole point, so the wrap carries a "12" tag.
private func pBouquetA(_ c: CGContext, at p: CGPoint, s: CGFloat) {
    let wrapTop = p.y - 150 * s
    let heads: [CGColor] = [oRGB("#FF6B57"), oRGB("#FFD05C"), oRGB("#F0A6C0"), oRGB("#FFF0DA")]
    for i in 0..<12 {
        let u = CGFloat(i) / 11 - 0.5
        let ang = u * 1.15
        let len = (172 + sRnd(i * 7) * 54) * s
        let tip = CGPoint(x: p.x + sin(ang) * len, y: wrapTop - cos(ang) * len)
        sLine(c, CGPoint(x: p.x + sin(ang) * 22 * s, y: wrapTop - 6 * s), tip, 9 * s,
              oRGB("#3E7A4E"))
        // A leaf on every third stem, so the fan is not just lines.
        if i % 3 == 1 {
            let m = CGPoint(x: (p.x + tip.x) / 2, y: (wrapTop + tip.y) / 2)
            sEllipse(c, CGPoint(x: m.x + 16 * s, y: m.y), 20 * s, 9 * s, oRGB("#4F9160"))
        }
        let hc = heads[i % heads.count]
        for k in 0..<5 {
            let a = CGFloat(k) / 5 * .pi * 2
            sEllipse(c, CGPoint(x: tip.x + cos(a) * 17 * s, y: tip.y + sin(a) * 17 * s),
                     15 * s, 15 * s, hc)
        }
        sEllipse(c, tip, 12 * s, 12 * s, oRGB("#FFE9B0"))
    }
    // Kraft wrap.
    sPoly(c, [CGPoint(x: p.x - 78 * s, y: wrapTop),
              CGPoint(x: p.x + 78 * s, y: wrapTop),
              CGPoint(x: p.x + 28 * s, y: p.y),
              CGPoint(x: p.x - 28 * s, y: p.y)], oRGB("#D8B98A"))
    sPoly(c, [CGPoint(x: p.x - 78 * s, y: wrapTop),
              CGPoint(x: p.x - 6 * s, y: wrapTop),
              CGPoint(x: p.x - 4 * s, y: p.y),
              CGPoint(x: p.x - 28 * s, y: p.y)], oRGB("#EBD2AB"))
    sRect(c, CGRect(x: p.x - 62 * s, y: wrapTop + 44 * s, width: 124 * s, height: 26 * s), 13 * s,
          oRGB("#8E3417"))
    sEllipse(c, CGPoint(x: p.x, y: wrapTop + 57 * s), 17 * s, 17 * s, oRGB("#B0472A"))
    // The count, called out.
    sRect(c, CGRect(x: p.x + 74 * s, y: wrapTop + 22 * s, width: 78 * s, height: 62 * s), 20 * s,
          oRGB("#FFF6EC"))
    sText(c, "12", sFont(42 * s, .heavy), oRGB("#8E3417"), cx: p.x + 113 * s,
          top: wrapTop + 30 * s, width: 120 * s)
}

private func pFlagChipA(_ c: CGContext, _ flag: String, at p: CGPoint, alpha: CGFloat = 1) {
    guard alpha > 0.02 else { return }
    sRect(c, CGRect(x: p.x - 72, y: p.y - 44, width: 144, height: 88), 34,
          oRGB("#FFF6EC", 0.16 * alpha))
    pRingA(c, at: p, 43, 3, oRGB("#FFF6EC", 0.34 * alpha))
    sGlyph(c, flag, at: p, size: 68, alpha: alpha)
}

private func pTickA(_ c: CGContext, at p: CGPoint, _ rad: CGFloat, _ t: CGFloat) {
    guard t > 0.01 else { return }
    let g = aBack(min(1, t * 1.4), 2.4)
    let rr = rad * g
    sEllipse(c, CGPoint(x: p.x, y: p.y + 5), rr, rr, oRGB("#000000", 0.24))
    sEllipse(c, p, rr, rr, oRGB("#3FA37A"))
    sEllipse(c, CGPoint(x: p.x, y: p.y - rr * 0.22), rr * 0.86, rr * 0.6, oRGB("#4EB98C"))
    let d = min(1, max(0, (t - 0.25) / 0.45))
    guard d > 0.01 else { return }
    let a = CGPoint(x: p.x - rr * 0.42, y: p.y + rr * 0.02)
    let m = CGPoint(x: p.x - rr * 0.10, y: p.y + rr * 0.34)
    let e = CGPoint(x: p.x + rr * 0.46, y: p.y - rr * 0.34)
    let d1 = min(1, d / 0.4), d2 = min(1, max(0, (d - 0.4) / 0.6))
    sLine(c, a, CGPoint(x: a.x + (m.x - a.x) * d1, y: a.y + (m.y - a.y) * d1), rr * 0.2,
          oRGB("#FFF6EC"))
    if d2 > 0 {
        sLine(c, m, CGPoint(x: m.x + (e.x - m.x) * d2, y: m.y + (e.y - m.y) * d2), rr * 0.2,
              oRGB("#FFF6EC"))
    }
}

private func pPulseRingA(_ c: CGContext, at p: CGPoint, _ t: CGFloat) {
    guard t > 0.001, t < 1 else { return }
    for k in 0..<2 {
        let u = min(1, max(0, t - CGFloat(k) * 0.22)) / (1 - CGFloat(k) * 0.22)
        guard u > 0.001 else { continue }
        let rad = 88 + aEase(u) * 250
        pRingA(c, at: p, rad, 16 * (1 - u) + 4, oRGB("#E8402E", 0.85 * (1 - u)))
    }
}

private func pStrikeA(_ c: CGContext, at p: CGPoint, _ len: CGFloat, _ ang: CGFloat, _ t: CGFloat) {
    guard t > 0.001 else { return }
    let u = aEase(min(1, t * 1.25))
    let a = CGPoint(x: p.x - cos(ang) * len / 2, y: p.y - sin(ang) * len / 2)
    let b = CGPoint(x: a.x + cos(ang) * len * u, y: a.y + sin(ang) * len * u)
    sLine(c, a, b, 30, oRGB("#000000", 0.30))
    sLine(c, a, b, 22, oRGB("#E8402E"))
    sLine(c, CGPoint(x: a.x, y: a.y - 5), CGPoint(x: b.x, y: b.y - 5), 7, oRGB("#FF8A78", 0.8))
}

// MARK: - 01

func adMistakeMontage(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    let warm = aIO(aq(f, 92, 38))
    adGround(c, top: pLerpA(oRGB("#3E4857"), aCol(r, "top", "#2A211C"), warm),
             deep: pLerpA(oRGB("#161C25"), aCol(r, "deep", "#140F0C"), warm), f: f)
    aGrain(c, f, alpha: 0.26)
    pGlowA(c, at: CGPoint(x: CW / 2, y: 920), 700, oRGB("#F5883F"), 0.34 * warm)
    adHeadline(c, a8(r, "headline"), f: f)

    let flags = (r["flags"] as? [String]) ?? ["🇯🇵", "🇮🇳", "🇬🇷"]
    let starts = [0, 30, 66]
    for i in 0..<3 {
        let s = starts[i]
        if f < s { continue }
        let sweep = aIO(aq(f, s + 23, 13))
        if sweep >= 1 { continue }
        let drop = aBack(aq(f, s, 13), 2.0)
        let al = min(1, (1 - sweep) * 2.4)
        c.saveGState(); c.setAlpha(al)
        // The pre-drop lift is per prop, not shared. The bouquet stands ~630px above its anchor,
        // so a 300px lift put its flowers through the headline for the whole drop-in; the bowl and
        // the shoe are short enough that they never came close.
        let lift: CGFloat = [300, 300, 120][i]
        pXformA(c, pivot: CGPoint(x: CW / 2, y: 900), rot: -sweep * 0.6, dx: -sweep * 1560,
                dy: -(1 - drop) * lift, scale: min(1.05, 0.80 + 0.20 * drop)) {
            switch i {
            case 0: pRiceBowlA(c, at: CGPoint(x: CW / 2, y: 880), s: 1.5)
            case 1: pShoeA(c, at: CGPoint(x: CW / 2, y: 1050), s: 2.1)
            default: pBouquetA(c, at: CGPoint(x: CW / 2, y: 1215), s: 1.48)
            }
            pPulseRingA(c, at: CGPoint(x: CW / 2, y: 900), aq(f, s + 11, 18))
            pStrikeA(c, at: CGPoint(x: CW / 2, y: 900), 500, -0.44, aq(f, s + 13, 10))
        }
        c.restoreGState()
        // The country sits still while the prop drops and leaves, so it never rides the headline.
        if i < flags.count {
            pFlagChipA(c, flags[i], at: CGPoint(x: 236, y: 566),
                       alpha: aEase(aq(f, s + 5, 10)) * (1 - aEase(aq(f, s + 24, 10))))
        }
    }

    // Which of the three we are on, so the lower band is never dead.
    let rail = 1 - aEase(aq(f, 90, 14))
    if rail > 0.02 {
        var ws: [CGFloat] = []
        for i in 0..<3 {
            let on = aEase(aq(f, starts[i], 8)) - (i < 2 ? aEase(aq(f, starts[i + 1], 8)) : 0)
            ws.append(30 + 52 * on)
        }
        let total = ws.reduce(0, +) + 36
        var x = CW / 2 - total / 2
        for i in 0..<3 {
            sRect(c, CGRect(x: x, y: 1284, width: ws[i], height: 16), 8,
                  oRGB("#FFF6EC", (0.26 + 0.58 * ((ws[i] - 30) / 52)) * rail))
            x += ws[i] + 18
        }
    }

    // The answer, rising out of the warm ground.
    // It starts up before the last mistake has finished leaving, so there is never a bare frame.
    let rise = aBack(aq(f, 90, 36), 1.5)
    if f >= 90 {
        let float = f > 130 ? sin(CGFloat(f) * 0.07) * 5 : 0
        let cy = 900 + (1 - rise) * 640 + float
        pGlowA(c, at: CGPoint(x: CW / 2, y: cy), 430, oRGB("#FFD9A8"), 0.30 * aEase(aq(f, 102, 22)))
        device(c, assets.shot, centre: CGPoint(x: CW / 2, y: cy), width: 436,
               alpha: max(0.22, aEase(aq(f, 90, 12))), cropTop: 0.07)
    }
    // Three mistakes, three answers.
    let ys: [CGFloat] = [706, 900, 1094]
    for i in 0..<3 {
        let t = aq(f, 138 + i * 11, 20)
        guard t > 0.001 else { continue }
        if i < flags.count {
            pFlagChipA(c, flags[i], at: CGPoint(x: 175 + (i == 1 ? -22 : 0), y: ys[i]),
                       alpha: aEase(t))
        }
        pTickA(c, at: CGPoint(x: 905 + (i == 1 ? 22 : 0), y: ys[i]), 40, t)
    }

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

// MARK: - Props: 02 before-you-land

private func pCloudBandA(_ c: CGContext, at p: CGPoint, _ w: CGFloat, _ h: CGFloat, _ a: CGFloat) {
    guard a > 0.01 else { return }
    let col = oRGB("#FFFFFF", a)
    sEllipse(c, p, w, h, col)
    sEllipse(c, CGPoint(x: p.x - w * 0.52, y: p.y + h * 0.4), w * 0.5, h * 0.72, col)
    sEllipse(c, CGPoint(x: p.x + w * 0.55, y: p.y + h * 0.34), w * 0.44, h * 0.66, col)
    sEllipse(c, CGPoint(x: p.x + w * 0.16, y: p.y - h * 0.52), w * 0.36, h * 0.8, col)
}

/// A city seen from height: blocks on a grid, resolving out of blur as `sharp` climbs.
private func pCityGridA(_ c: CGContext, _ rect: CGRect, _ up: CGFloat, _ sharp: CGFloat) {
    guard up > 0.01 else { return }
    let baseline = rect.maxY
    // Ground plane and two roads, drawn first so the blocks sit on something.
    pVGradA(c, CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 150),
            oRGB("#2A4A68", 0), oRGB("#2A4A68", 0.92 * up))
    sRect(c, CGRect(x: rect.minX, y: rect.minY + 150, width: rect.width, height: rect.height - 150),
          0, oRGB("#2A4A68", 0.92 * up))
    for i in 0..<4 {
        let y = rect.minY + rect.height * (0.22 + CGFloat(i) * 0.22)
        sLine(c, CGPoint(x: rect.minX, y: y), CGPoint(x: rect.maxX, y: y), 6,
              oRGB("#7FA0C0", 0.30 * up * (0.4 + sharp * 0.6)))
    }
    for i in 0..<30 {
        let bx = rect.minX + sRnd(i * 3) * rect.width
        let bw = 34 + sRnd(i * 5) * 66
        let bh = 46 + sRnd(i * 7) * 210
        let depth = 0.35 + sRnd(i * 11) * 0.65
        let y = baseline - bh - sRnd(i * 13) * rect.height * 0.42
        let col = pLerpA(oRGB("#3D6285"), oRGB("#C6DBEC"), depth * (0.45 + sharp * 0.55))
        // Blur is faked by a halo of oversized, low-alpha copies that shrink away as it sharpens.
        let soft = 1 - sharp
        if soft > 0.02 {
            for k in 1...3 {
                let g = CGFloat(k) * 9 * soft
                sRect(c, CGRect(x: bx - g, y: y - g, width: bw + g * 2, height: bh + g * 2), 6,
                      col.copy(alpha: 0.10 * up * soft)!)
            }
        }
        sRect(c, CGRect(x: bx, y: y, width: bw, height: bh), 5, col.copy(alpha: up)!)
        sRect(c, CGRect(x: bx, y: y, width: bw, height: 7), 3,
              oRGB("#FFFFFF", 0.35 * up * sharp))
        if sharp > 0.22 {
            let lit = 0.75 * up * (sharp - 0.22) / 0.78
            for k in 0..<Int(bh / 26) {
                sRect(c, CGRect(x: bx + bw * 0.20, y: y + 18 + CGFloat(k) * 24,
                                width: bw * 0.60, height: 9), 4, oRGB("#FFE7B4", lit))
            }
        }
    }
}

private func pCountdownChipA(_ c: CGContext, at p: CGPoint, _ w: CGFloat, _ mins: Int,
                             _ pop: CGFloat, _ alpha: CGFloat) {
    guard alpha > 0.02 else { return }
    let h = w * 0.50
    let sc = 1 + pop * 0.06
    pXformA(c, pivot: p, scale: sc) {
        sRect(c, CGRect(x: p.x - w / 2, y: p.y - h / 2 + 8, width: w, height: h), h / 2,
              oRGB("#000000", 0.30 * alpha))
        sRect(c, CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), h / 2,
              oRGB("#FFF6EC", 0.96 * alpha))
        sRect(c, CGRect(x: p.x - w / 2 + 6, y: p.y - h / 2 + 6, width: w - 12, height: h * 0.34),
              h / 2, oRGB("#FFFFFF", 0.55 * alpha))
        let nf = sFont(h * 0.50, .heavy)
        sText(c, "\(mins)", nf, oRGB("#1A2B41", alpha), cx: p.x - w * 0.13,
              top: p.y - h * 0.29, width: w * 0.62)
        let lf = sFont(h * 0.20, .bold)
        sText(c, "MIN", lf, oRGB("#4C6C8B", alpha), cx: p.x + w * 0.28, top: p.y - h * 0.16,
              width: w * 0.42, track: 2)
    }
}

private func pWindowShadeA(_ c: CGContext, _ win: CGRect, _ rad: CGFloat, _ t: CGFloat) {
    let lip: CGFloat = 46
    let e = aEase(t)
    let drop = win.height * (1 - e) + lip * e
    guard drop > 1 else { return }
    let r = CGRect(x: win.minX, y: win.minY, width: win.width, height: drop)
    pClipA(c, win, rad) {
        sRect(c, r, 0, oRGB("#D9DFE6"))
        sRect(c, CGRect(x: r.minX, y: r.maxY - 26, width: r.width, height: 26), 0, oRGB("#B9C2CC"))
        sRect(c, CGRect(x: r.midX - 52, y: r.maxY - 20, width: 104, height: 13), 6,
              oRGB("#8E99A5"))
        for i in 0..<6 {
            sLine(c, CGPoint(x: r.minX, y: r.minY + CGFloat(i) * 26 + 14),
                  CGPoint(x: r.maxX, y: r.minY + CGFloat(i) * 26 + 14), 3, oRGB("#FFFFFF", 0.4))
        }
    }
}

// MARK: - 02

func adBeforeYouLand(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#2F4A6B"), deep: aCol(r, "deep", "#1A2B41"), f: f)
    aGrain(c, f, alpha: 0.26)
    adHeadline(c, a8(r, "headline"), f: f)

    let win = CGRect(x: 200, y: 484, width: 680, height: 826)
    let rad: CGFloat = 250

    // Fuselage wall.
    sRect(c, win.insetBy(dx: -58, dy: -58), rad + 52, oRGB("#C2CBD6"))
    sRect(c, win.insetBy(dx: -38, dy: -38), rad + 34, oRGB("#E7ECF2"))
    sRect(c, CGRect(x: win.minX - 58, y: win.minY - 58, width: win.width + 116, height: 26),
          14, oRGB("#FFFFFF", 0.55))

    pClipA(c, win, rad) {
        pVGradA(c, win, oRGB("#6FA8D4"), oRGB("#BBD9EC"))
        // Clouds scroll past, then part vertically to open the view.
        let part = aIO(aq(f, 66, 42))
        for i in 0..<10 {
            let sp = 2.4 + sRnd(i * 3) * 2.6
            let span = win.width + 900
            var x = win.maxX + 320 - CGFloat(f) * sp * 2.2
            x = (x - (win.minX - 460)).truncatingRemainder(dividingBy: span)
            if x < 0 { x += span }
            x += win.minX - 460
            let base = win.minY + 90 + sRnd(i * 5) * (win.height - 300)
            let dir: CGFloat = base < win.midY ? -1 : 1
            let y = base + dir * part * 430
            let w = 108 + sRnd(i * 7) * 104
            pCloudBandA(c, at: CGPoint(x: x, y: y), w, w * 0.42, 0.92 * (1 - part * 0.72))
        }
        // The city, resolving.
        pCityGridA(c, CGRect(x: win.minX - 20, y: win.maxY - 420, width: win.width + 40,
                             height: 420),
                   aEase(aq(f, 66, 44)), aIO(aq(f, 112, 62)))
        // Horizon haze.
        pVGradA(c, CGRect(x: win.minX, y: win.maxY - 400, width: win.width, height: 150),
                oRGB("#BBD9EC", 0), oRGB("#DCEAF5", 0.55 * aEase(aq(f, 66, 44))))
        // Glass.
        pVGradA(c, win, oRGB("#FFFFFF", 0.20), oRGB("#FFFFFF", 0))
    }
    pWindowShadeA(c, win, rad, aq(f, -9, 34))
    c.setStrokeColor(oRGB("#9AA6B3"))
    c.setLineWidth(16)
    c.addPath(CGPath(roundedRect: CGRect(x: win.minX, y: CH - win.maxY, width: win.width,
                                         height: win.height),
                     cornerWidth: rad, cornerHeight: rad, transform: nil))
    c.strokePath()

    // The product, rising into the window light.
    let rise = aBack(aq(f, 106, 30), 1.4)
    if rise > 0.001 {
        let float = f > 138 ? sin(CGFloat(f) * 0.07) * 5 : 0
        let cy = 900 + (1 - rise) * 660 + float
        pGlowA(c, at: CGPoint(x: CW / 2, y: cy), 420, oRGB("#FFF6EC"), 0.26 * aEase(aq(f, 112, 22)))
        device(c, assets.shot, centre: CGPoint(x: CW / 2, y: cy), width: 400, alpha: aEase(aq(f, 106, 9)),
               cropTop: 0.06)
    }

    // The countdown, which starts on the glass and steps aside for the phone.
    let ct = aIO(aq(f, 30, 156))
    let mins = 40 - Int((28 * ct).rounded())
    let move = aIO(aq(f, 90, 26))
    let cp = CGPoint(x: 540 + (250 - 540) * move, y: 592 + (1206 - 592) * move)
    let cw: CGFloat = 236 + (188 - 236) * move
    let tick = aq(f, 30, 156) * 156
    pCountdownChipA(c, at: cp, cw, mins, aPulse(tick - floor(tick)), aEase(aq(f, 22, 14)))

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

// MARK: - Props: 03 flag-rush

/// One streaming row of flags, with a motion trail whose length follows the row's actual speed.
private func pFlagRowA(_ c: CGContext, y: CGFloat, flags: [String], dir: CGFloat, dist: CGFloat,
                       trail: CGFloat, size: CGFloat, alpha: CGFloat, seed: Int) {
    guard alpha > 0.02, !flags.isEmpty else { return }
    let pitch = size * 1.98
    let n = Int(ceil((CW + 460) / pitch)) + 1
    let span = pitch * CGFloat(n)
    for k in 0..<n {
        var x = -230 + CGFloat(k) * pitch + dir * dist + CGFloat(seed) * 41
        x = (x + 230).truncatingRemainder(dividingBy: span)
        if x < 0 { x += span }
        x -= 230
        if x < -260 || x > CW + 260 { continue }
        let idx = (k &+ seed &* 5) % flags.count
        if trail > 6 {
            for t in 0..<3 {
                let ly = y - size * 0.24 + CGFloat(t) * size * 0.24
                sLine(c, CGPoint(x: x - dir * trail * (2.6 - CGFloat(t) * 0.7), y: ly),
                      CGPoint(x: x - dir * size * 0.4, y: ly), size * 0.11,
                      oRGB("#FFE7BC", 0.30 * alpha))
            }
            sGlyph(c, flags[idx], at: CGPoint(x: x - dir * trail * 0.62, y: y), size: size,
                   alpha: 0.24 * alpha)
        }
        sRect(c, CGRect(x: x - size * 0.82, y: y - size * 0.46, width: size * 1.64,
                        height: size * 0.92), size * 0.18, oRGB("#FFF6EC", 0.13 * alpha))
        sGlyph(c, flags[idx], at: CGPoint(x: x, y: y), size: size, alpha: alpha)
    }
}

private func pFocusRingA(_ c: CGContext, at p: CGPoint, _ rad: CGFloat, _ spin: CGFloat,
                         _ alpha: CGFloat) {
    guard alpha > 0.02 else { return }
    pRingA(c, at: p, rad, 8, oRGB("#FFF6EC", 0.30 * alpha))
    pRingA(c, at: p, rad + 22, 4, oRGB("#FFD9A8", 0.55 * alpha))
    // Four corner ticks, slowly turning.
    for k in 0..<4 {
        let a = spin + CGFloat(k) * .pi / 2
        let r0 = rad + 34, r1 = rad + 62
        sLine(c, CGPoint(x: p.x + cos(a) * r0, y: p.y + sin(a) * r0),
              CGPoint(x: p.x + cos(a) * r1, y: p.y + sin(a) * r1), 11,
              oRGB("#FFD9A8", 0.85 * alpha))
    }
}

// MARK: - 03

func adFlagRush(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#C0512B"), deep: aCol(r, "deep", "#8E3417"), f: f)
    aGrain(c, f, alpha: 0.24)
    adHeadline(c, a8(r, "headline"), f: f)

    let flags = (r["flags"] as? [String]) ?? ["🇯🇵", "🇮🇹", "🇬🇭", "🇧🇷", "🇳🇴", "🇹🇭"]
    let land = a8(r, "land").isEmpty ? (flags.first ?? "🇯🇵") : a8(r, "land")

    // Distance is an eased integral, so the rows genuinely decelerate rather than cut speed.
    func dist(_ n: Int) -> CGFloat {
        let u = min(1, max(0, CGFloat(n) / 108))
        return 2500 * (1 - pow(1 - u, 3)) + max(0, CGFloat(n) - 108) * 0.55
    }
    let d = dist(f), speed = max(0, d - dist(f - 1))
    let dim = 1 - 0.72 * aIO(aq(f, 90, 34))

    let rows: [(CGFloat, CGFloat)] = [(602, -1), (900, 1), (1198, -1)]
    for (i, row) in rows.enumerated() {
        pFlagRowA(c, y: row.0, flags: flags, dir: row.1, dist: d * (0.82 + CGFloat(i) * 0.16),
                  trail: min(150, speed * 1.05), size: 108, alpha: dim, seed: i * 3 + 1)
    }
    // A vignette so the rows read as passing through a frame rather than filling it.
    pVGradA(c, CGRect(x: 0, y: 470, width: CW, height: 120), oRGB("#8E3417", 0.75),
            oRGB("#8E3417", 0))
    pVGradA(c, CGRect(x: 0, y: 1210, width: CW, height: 120), oRGB("#8E3417", 0),
            oRGB("#8E3417", 0.75))

    // One of them snaps to centre, then steps aside for the phone.
    let snap = aBack(aq(f, 90, 20), 2.0)
    if snap > 0.001 {
        let move = aIO(aq(f, 108, 26))
        let p = CGPoint(x: 540 + (250 - 540) * move, y: 900 + (612 - 900) * move)
        let size = (130 + (92 - 130) * move) * min(1.35, snap)
        let pw = size * 1.56, ph = size * 1.18
        pGlowA(c, at: p, size * 2.8, oRGB("#FFD9A8"), 0.38 * aEase(aq(f, 92, 16)))
        sRect(c, CGRect(x: p.x - pw / 2, y: p.y - ph / 2 + 12, width: pw, height: ph), 30,
              oRGB("#000000", 0.32))
        sRect(c, CGRect(x: p.x - pw / 2, y: p.y - ph / 2, width: pw, height: ph), 30,
              oRGB("#FFF6EC"))
        sRect(c, CGRect(x: p.x - pw / 2 + 10, y: p.y - ph / 2 + 10, width: pw - 20,
                        height: ph * 0.24), 22, oRGB("#FFFFFF", 0.7))
        sGlyph(c, land, at: p, size: min(148, size * 1.02))
        pFocusRingA(c, at: p, max(pw, ph) * 0.64, CGFloat(f) * 0.012 + 0.4, aEase(aq(f, 92, 14)))
    }

    let rise = aBack(aq(f, 110, 30), 1.5)
    if rise > 0.001 {
        let float = f > 142 ? sin(CGFloat(f) * 0.07) * 5 : 0
        let cy = 900 + (1 - rise) * 660 + float
        pGlowA(c, at: CGPoint(x: 600, y: cy), 430, oRGB("#FFD9A8"), 0.24 * aEase(aq(f, 116, 22)))
        device(c, assets.shot, centre: CGPoint(x: 600, y: cy), width: 400, alpha: aEase(aq(f, 110, 9)),
               cropTop: 0.06)
    }

    pConfettiA(c, at: CGPoint(x: 250, y: 612), t: aq(f, 128, 52), n: 34, seed: 11)
    pConfettiA(c, at: CGPoint(x: 306, y: 690), t: aq(f, 146, 54), n: 26, seed: 91)
    pConfettiA(c, at: CGPoint(x: 902, y: 690), t: aq(f, 150, 54), n: 26, seed: 137)

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

// MARK: - Props: 04 two-doors

private func pDoorA(_ c: CGContext, _ rect: CGRect, open: CGFloat, hingeLeft: Bool,
                    frameCol: CGColor, panelCol: CGColor, warm: CGFloat) {
    // Frame and lintel.
    sRect(c, CGRect(x: rect.minX - 14, y: rect.minY - 26, width: rect.width + 28, height: 30), 8,
          aShade(frameCol, 0.82))
    sRect(c, rect, 10, frameCol)
    let op = CGRect(x: rect.minX + 26, y: rect.minY + 26, width: rect.width - 52,
                    height: rect.height - 26)
    sRect(c, op, 6, oRGB("#0A1512"))
    if warm > 0.01 {
        pClipA(c, op, 6) {
            pVGradA(c, op, oRGB("#7A5A26", 0.9 * warm), oRGB("#FFD79A", 0.95 * warm))
            sEllipse(c, CGPoint(x: op.midX, y: op.maxY), op.width * 0.7, op.height * 0.42,
                     oRGB("#FFE7BC", 0.55 * warm))
        }
    }
    // The leaf, hinged on its outer edge and foreshortened as it swings.
    let hinge = hingeLeft ? op.minX : op.maxX
    let dir: CGFloat = hingeLeft ? 1 : -1
    // cos() is flat near zero, so a nearly shut leaf would cover the opening completely. Hold
    // back a fixed sliver so "shut to a sliver" actually reads.
    let span = open > 0.02 ? min(op.width - 20, op.width * cos(min(1.32, open * 1.32)))
                           : op.width
    let free = hinge + dir * span
    let e = open * 26
    sPoly(c, [CGPoint(x: hinge, y: op.minY),
              CGPoint(x: free, y: op.minY - e),
              CGPoint(x: free, y: op.maxY + e),
              CGPoint(x: hinge, y: op.maxY)], panelCol)
    let lo = min(hinge, free), w = abs(free - hinge)
    if w > 62 {
        for k in 0..<2 {
            sRect(c, CGRect(x: lo + w * 0.16, y: op.minY + 40 + CGFloat(k) * (op.height * 0.46),
                            width: w * 0.68, height: op.height * 0.34), 8,
                  aShade(panelCol, 0.88))
            sRect(c, CGRect(x: lo + w * 0.16, y: op.minY + 40 + CGFloat(k) * (op.height * 0.46),
                            width: w * 0.68, height: 7), 4, aTint(panelCol, 0.18))
        }
        sEllipse(c, CGPoint(x: hinge + dir * w * 0.88, y: op.midY + 30), 11, 11,
                 oRGB("#E8C179"))
    }
    sLine(c, CGPoint(x: free, y: op.minY - e), CGPoint(x: free, y: op.maxY + e), 7,
          aTint(panelCol, 0.30))
}

private func pLightWedgeA(_ c: CGContext, op: CGRect, floorY: CGFloat, _ t: CGFloat) {
    guard t > 0.01 else { return }
    let reach = 400 * aEase(t)
    sPoly(c, [CGPoint(x: op.minX, y: floorY - 6),
              CGPoint(x: op.maxX, y: floorY - 6),
              CGPoint(x: op.maxX + 70, y: 1330),
              CGPoint(x: op.minX - reach, y: 1330)], oRGB("#FFC46B", 0.42 * t))
    sPoly(c, [CGPoint(x: op.minX + 18, y: floorY - 6),
              CGPoint(x: op.maxX - 8, y: floorY - 6),
              CGPoint(x: op.maxX + 14, y: 1330),
              CGPoint(x: op.minX - reach * 0.52, y: 1330)], oRGB("#FFE7BC", 0.34 * t))
}

private func pDottedPathA(_ c: CGContext, from a: CGPoint, to b: CGPoint, ctrl: CGPoint,
                          _ t: CGFloat, _ col: CGColor) {
    guard t > 0.001 else { return }
    let n = 11
    for i in 0..<n {
        let u = CGFloat(i) / CGFloat(n - 1)
        let g = min(1, max(0, (t - u * 0.72) / 0.28))
        guard g > 0.001 else { continue }
        let iv = 1 - u
        let x = iv * iv * a.x + 2 * iv * u * ctrl.x + u * u * b.x
        let y = iv * iv * a.y + 2 * iv * u * ctrl.y + u * u * b.y
        let rr = (10 + u * 7) * aBack(g, 2.6)
        sEllipse(c, CGPoint(x: x, y: y + 3), rr, rr * 0.6, oRGB("#000000", 0.22))
        sEllipse(c, CGPoint(x: x, y: y), rr, rr, col)
    }
}

// MARK: - 04

func adTwoDoors(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#1F5F4F"), deep: aCol(r, "deep", "#123A30"), f: f)
    aGrain(c, f, alpha: 0.26)
    adHeadline(c, a8(r, "headline"), f: f)

    let floorY: CGFloat = 1190
    let left = CGRect(x: 56, y: 620, width: 280, height: 570)
    let right = CGRect(x: 744, y: 620, width: 280, height: 570)
    let rightOp = CGRect(x: right.minX + 26, y: right.minY + 26, width: right.width - 52,
                         height: right.height - 26)

    // Back wall and floor. The wall fades in at the top so it does not read as a pasted panel.
    pVGradA(c, CGRect(x: 0, y: 470, width: CW, height: 120), oRGB("#FFFFFF", 0),
            oRGB("#FFFFFF", 0.05))
    sRect(c, CGRect(x: 0, y: 590, width: CW, height: floorY - 590), 0, oRGB("#FFFFFF", 0.05))
    sRect(c, CGRect(x: 0, y: floorY, width: CW, height: 1330 - floorY), 0, oRGB("#000000", 0.13))
    sLine(c, CGPoint(x: 0, y: floorY), CGPoint(x: CW, y: floorY), 6, oRGB("#FFF6EC", 0.26))
    for i in 0..<9 {
        let x = 60 + CGFloat(i) * 122
        sLine(c, CGPoint(x: x, y: floorY), CGPoint(x: x - 34, y: 1330), 3, oRGB("#FFF6EC", 0.15))
    }

    let intro = aBack(aq(f, -5, 21), 1.5)
    let shut = aIO(aq(f, 30, 44))
    let wide = aIO(aq(f, 72, 44))
    pLightWedgeA(c, op: rightOp, floorY: floorY, aq(f, 78, 40))

    pDoorA(c, left, open: max(0, 0.55 * intro - 0.47 * shut), hingeLeft: true,
           frameCol: oRGB("#33484E"), panelCol: oRGB("#4A6169"), warm: 0)
    pDoorA(c, right, open: min(1, 0.55 * intro + 0.45 * wide), hingeLeft: false,
           frameCol: oRGB("#7A5333"), panelCol: oRGB("#9A6B41"), warm: wide)

    // The two halves take on their temperature, feathered at the top so the seam does not show.
    for (x0, col, k) in [(CGFloat(0), oRGB("#5E7A8C"), 0.19 * shut),
                         (CGFloat(0), oRGB("#0B1418"), 0.13 * shut),
                         (CGFloat(540), oRGB("#FFC46B"), 0.14 * wide)] {
        guard k > 0.004 else { continue }
        pVGradA(c, CGRect(x: x0, y: 470, width: 540, height: 120), col.copy(alpha: 0)!,
                col.copy(alpha: k)!)
        sRect(c, CGRect(x: x0, y: 590, width: 540, height: 740), 0, col.copy(alpha: k)!)
    }

    // The split rule, drawn down the middle, then quietly resolved by the phone.
    let sp = aEase(aq(f, 2, 28))
    let fade = 1 - 0.7 * aIO(aq(f, 114, 26))
    var y: CGFloat = 470
    while y < 470 + 860 * sp {
        sLine(c, CGPoint(x: 540, y: y), CGPoint(x: 540, y: min(y + 22, 470 + 860 * sp)), 5,
              oRGB("#FFF6EC", 0.34 * fade))
        y += 40
    }

    let rise = aBack(aq(f, 112, 30), 1.5)
    if rise > 0.001 {
        let float = f > 144 ? sin(CGFloat(f) * 0.07) * 5 : 0
        let cy = 905 + (1 - rise) * 660 + float
        sEllipse(c, CGPoint(x: CW / 2, y: 1292), 190 * rise, 26 * rise, oRGB("#000000", 0.30))
        pGlowA(c, at: CGPoint(x: CW / 2, y: cy), 420, oRGB("#FFE7BC"), 0.24 * aEase(aq(f, 118, 22)))
        device(c, assets.shot, centre: CGPoint(x: CW / 2, y: cy), width: 400, alpha: aEase(aq(f, 112, 9)),
               cropTop: 0.10)
    }

    pDottedPathA(c, from: CGPoint(x: 628, y: 1292), to: CGPoint(x: 902, y: 1214),
                 ctrl: CGPoint(x: 776, y: 1326), aq(f, 142, 46), oRGB("#FFF0D6"))

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

// MARK: - Props: 05 rule-stack

private func pRuleCardA(_ c: CGContext, at p: CGPoint, _ w: CGFloat, _ h: CGFloat, seed: Int,
                        alpha: CGFloat, scale: CGFloat) {
    guard alpha > 0.02, scale > 0.02 else { return }
    let ww = w * scale, hh = h * scale
    let tabs: [CGColor] = [oRGB("#F5883F"), oRGB("#7ED0B4"), oRGB("#FFD05C"), oRGB("#FF6B57"),
                           oRGB("#9BB9D4")]
    let rr = CGRect(x: p.x - ww / 2, y: p.y - hh / 2, width: ww, height: hh)
    sRect(c, rr.offsetBy(dx: 0, dy: 6 * scale), 12 * scale, oRGB("#000000", 0.26 * alpha))
    sRect(c, rr, 12 * scale, oRGB("#FFF6EC", alpha))
    sRect(c, CGRect(x: rr.minX + 12 * scale, y: rr.minY + 10 * scale, width: 9 * scale,
                    height: hh - 20 * scale), 5 * scale,
          tabs[seed % tabs.count].copy(alpha: alpha)!)
    // Two rules on every card, because that is what a card in the app actually holds.
    sRect(c, CGRect(x: rr.minX + 34 * scale, y: rr.minY + 14 * scale,
                    width: (128 + sRnd(seed * 3) * 116) * scale, height: 10 * scale), 5 * scale,
          oRGB("#4E1E33", 0.72 * alpha))
    sRect(c, CGRect(x: rr.minX + 34 * scale, y: rr.minY + 34 * scale,
                    width: (86 + sRnd(seed * 7) * 138) * scale, height: 10 * scale), 5 * scale,
          oRGB("#4E1E33", 0.42 * alpha))
}

private func pCounterPillA(_ c: CGContext, at p: CGPoint, _ w: CGFloat, _ value: Int,
                           _ label: String, _ alpha: CGFloat, _ pop: CGFloat) {
    guard alpha > 0.02 else { return }
    let h = w * 0.56
    pXformA(c, pivot: p, scale: 1 + pop * 0.05) {
        sRect(c, CGRect(x: p.x - w / 2, y: p.y - h / 2 + 8, width: w, height: h), 26,
              oRGB("#000000", 0.30 * alpha))
        sRect(c, CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), 26,
              oRGB("#FFF6EC", 0.97 * alpha))
        let nf = aFit(pCommaA(value), .heavy, width: w - 30, maxH: h * 0.5, from: h * 0.44,
                      to: h * 0.22)
        sText(c, pCommaA(value), nf, oRGB("#4E1E33", alpha), cx: p.x,
              top: p.y - h * 0.34, width: w - 20)
        sText(c, label, sFont(h * 0.16, .bold), oRGB("#7A3350", 0.9 * alpha), cx: p.x,
              top: p.y + h * 0.14, width: w - 20, track: 3)
    }
}

// MARK: - 05

func adRuleStack(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#7A3350"), deep: aCol(r, "deep", "#4E1E33"), f: f)
    aGrain(c, f, alpha: 0.26)
    adHeadline(c, a8(r, "headline"), f: f)

    let base: CGFloat = 1298
    let pitch: CGFloat = 33
    let n = 22
    let cardW: CGFloat = 330, cardH: CGFloat = 58

    let squash = aIO(aq(f, 96, 32))
    let phoneCy: CGFloat = 900
    let screen = pScreenA(centre: CGPoint(x: CW / 2, y: phoneCy), width: 420, cropTop: 0.10)

    // Base plate, so the tower stands on something.
    sEllipse(c, CGPoint(x: CW / 2 + 30, y: base + 20), 220, 26, oRGB("#000000", 0.30))

    for i in 0..<n {
        let inAt = -8 + i * 2
        let lay = aBack(aq(f, inAt, 16), 1.9)
        guard lay > 0.001 else { continue }
        let pour = aq(f, 126 + Int(CGFloat(n - 1 - i) * 0.4), 20)
        // The lean is what makes it a tower rather than a block, and it sways while it stands.
        let sway = sin(CGFloat(f) * 0.052 + CGFloat(i) * 0.10) * CGFloat(i) * 0.42 * (1 - squash)
        let stood = CW / 2 + 56 - CGFloat(i) * 6.2 * (1 - squash * 0.55) + sway
                    + aWob(aq(f, inAt + 8, 22), 7, 3)
        // Compressing also walks the stack out of the phone's footprint, so the pour is visible
        // travel rather than something happening behind the glass.
        let rest = CGPoint(x: stood + (250 - stood) * squash,
                           y: base - CGFloat(i) * pitch * (1 - 0.72 * squash))
        // Fly in from alternating sides, land, then pour into the glass.
        let fromX = i % 2 == 0 ? -520 : CW + 520
        let fromY = rest.y - 220 + sRnd(i * 5) * 440
        let x = fromX + (rest.x - fromX) * lay
        let y = fromY + (rest.y - fromY) * lay
        let px = x + (screen.midX - x) * aIO(pour)
        let py = y + (screen.midY - y) * aIO(pour)
        let sc = (1 - squash * 0.50) * (1 - pour * 0.94)
        let rot = (1 - lay) * (i % 2 == 0 ? -0.6 : 0.6) + pour * 0.5
        pXformA(c, pivot: CGPoint(x: px, y: py), rot: rot) {
            pRuleCardA(c, at: CGPoint(x: px, y: py), cardW, cardH, seed: i,
                       alpha: min(1, lay * 1.4) * (1 - pour), scale: max(0.02, sc))
        }
    }

    // The claim, ticking up and then held.
    let cv = Int((5520 * aIO(aq(f, 4, 88))).rounded())
    let tk = aq(f, 4, 88) * 88
    pCounterPillA(c, at: CGPoint(x: 856, y: 664), 208, cv, "RULES", aEase(aq(f, 11, 12)),
                  f < 96 ? aPulse(tk - floor(tk)) : aPulse(aq(f, 92, 12)))

    // The phone takes the pour.
    let rise = aBack(aq(f, 116, 30), 1.5)
    if rise > 0.001 {
        let float = f > 148 ? sin(CGFloat(f) * 0.07) * 5 : 0
        let cy = phoneCy + (1 - rise) * 680 + float
        pGlowA(c, at: CGPoint(x: CW / 2, y: cy), 470, oRGB("#FFD9A8"),
               0.16 + 0.30 * aPulse(aq(f, 132, 44)))
        device(c, assets.shot, centre: CGPoint(x: CW / 2, y: cy), width: 420, alpha: aEase(aq(f, 116, 9)),
               cropTop: 0.10)
        // The glass lights up as the last cards land in it.
        let flash = aPulse(aq(f, 134, 34)) * 0.45 + aPulse(aq(f, 160, 76)) * 0.10
        if flash > 0.004 {
            let sr = pScreenA(centre: CGPoint(x: CW / 2, y: cy), width: 420, cropTop: 0.10)
            sRect(c, sr, 42, oRGB("#FFF6EC", flash))
        }
    }

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

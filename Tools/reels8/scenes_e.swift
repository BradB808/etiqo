// Set 8, batch E: ids 38, 39, 40, 42, 43, 44.
//
// Vanuatu, Liechtenstein, Eswatini, Syria, Benin, Timor-Leste. Six one-off scenes in which the
// motion is the fact: a vine that stops dead against an elastic that will not, an incursion that
// nothing on screen reacts to, price tags that refuse to stick, a bend leaving a loaded shaft, a
// cloth that falls and becomes the object's outline, and a word finished by whoever is breathing.
//
// Everything local to this file carries an `E` suffix so no other batch can clash. All page
// geometry is y-DOWN and flipped on the way into the context.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Local helpers (batch E)

/// Linear blend between two sRGB colours.
private func mixE(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let x = min(1, max(0, t))
    guard let ca = a.components, let cb = b.components, ca.count >= 3, cb.count >= 3 else { return b }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * x, green: ca[1] + (cb[1] - ca[1]) * x,
                   blue: ca[2] + (cb[2] - ca[2]) * x, alpha: a.alpha + (b.alpha - a.alpha) * x)
}

private func alphaE(_ col: CGColor, _ a: CGFloat) -> CGColor { col.copy(alpha: a) ?? col }

/// A y-UP CGPath built from y-DOWN page points, so it can be filled, stroked or handed to aSticker.
private func pPathE(_ pts: [CGPoint], closed: Bool = true) -> CGPath {
    let p = CGMutablePath()
    guard let first = pts.first else { return p }
    p.move(to: CGPoint(x: first.x, y: CH - first.y))
    for k in pts.dropFirst() { p.addLine(to: CGPoint(x: k.x, y: CH - k.y)) }
    if closed { p.closeSubpath() }
    return p
}

private func pStrokeE(_ c: CGContext, _ pts: [CGPoint], _ w: CGFloat, _ col: CGColor,
                      closed: Bool = false, dash: [CGFloat]? = nil, phase: CGFloat = 0) {
    guard pts.count > 1 else { return }
    c.saveGState()
    if let dash { c.setLineDash(phase: phase, lengths: dash); c.setLineCap(.butt) }
    else { c.setLineCap(.round) }
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineJoin(.round)
    c.addPath(pPathE(pts, closed: closed)); c.strokePath()
    c.restoreGState()
}

private func pFillE(_ c: CGContext, _ pts: [CGPoint], _ col: CGColor) {
    guard pts.count > 2 else { return }
    c.setFillColor(col); c.addPath(pPathE(pts)); c.fillPath()
}

/// Clip to a y-DOWN rect.
private func pClipRectE(_ c: CGContext, _ r: CGRect) {
    c.addRect(CGRect(x: r.minX, y: CH - r.maxY, width: r.width, height: r.height)); c.clip()
}

private func pQuadE(_ p0: CGPoint, _ cp: CGPoint, _ p2: CGPoint, _ t: CGFloat) -> CGPoint {
    let m = 1 - t
    return CGPoint(x: m * m * p0.x + 2 * m * t * cp.x + t * t * p2.x,
                   y: m * m * p0.y + 2 * m * t * cp.y + t * t * p2.y)
}

/// Even arc-length resample of a CLOSED polygon. Two shapes resampled to the same count morph
/// into one another point by point, which is how the Benin cloth takes an object's silhouette.
private func pResampleE(_ pts: [CGPoint], _ n: Int) -> [CGPoint] {
    guard pts.count > 2, n > 2 else { return pts }
    var segs: [CGFloat] = []
    var total: CGFloat = 0
    for i in 0..<pts.count {
        let a = pts[i], b = pts[(i + 1) % pts.count]
        let d = hypot(b.x - a.x, b.y - a.y)
        segs.append(d); total += d
    }
    guard total > 1 else { return pts }
    var out: [CGPoint] = []
    var idx = 0, acc: CGFloat = 0
    for k in 0..<n {
        let target = total * CGFloat(k) / CGFloat(n)
        while idx < segs.count - 1 && acc + segs[idx] < target { acc += segs[idx]; idx += 1 }
        let a = pts[idx], b = pts[(idx + 1) % pts.count]
        let t = segs[idx] > 0.001 ? (target - acc) / segs[idx] : 0
        out.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
    }
    return out
}

/// Point and heading a fraction `s` along an OPEN polyline.
private func pAlongE(_ pts: [CGPoint], _ s: CGFloat) -> (p: CGPoint, ang: CGFloat) {
    guard pts.count > 1 else { return (pts.first ?? .zero, 0) }
    var lens: [CGFloat] = []
    var total: CGFloat = 0
    for i in 0..<(pts.count - 1) {
        let d = hypot(pts[i + 1].x - pts[i].x, pts[i + 1].y - pts[i].y)
        lens.append(d); total += d
    }
    guard total > 1 else { return (pts[0], 0) }
    let target = min(1, max(0, s)) * total
    var acc: CGFloat = 0
    for i in 0..<lens.count {
        if acc + lens[i] >= target || i == lens.count - 1 {
            let t = lens[i] > 0.001 ? (target - acc) / lens[i] : 0
            let a = pts[i], b = pts[i + 1]
            return (CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t),
                    atan2(b.y - a.y, b.x - a.x))
        }
        acc += lens[i]
    }
    return (pts[pts.count - 1], 0)
}

// MARK: - 38 Vanuatu — vine-drop

/// The land-dive tower: two splayed legs, rungs and cross braces. Wide at the soil, narrow at the
/// platform, which is what makes the vertical read as height rather than as a ladder.
private func pTowerE(_ c: CGContext, top: CGFloat, base: CGFloat, wood: CGColor, dark: CGColor) {
    let span = max(1, base - top)
    func lx(_ y: CGFloat) -> CGFloat { 356 - 104 * (y - top) / span }
    func rx(_ y: CGFloat) -> CGFloat { 444 + 104 * (y - top) / span }
    var y = top + 24
    while y < base {
        let y2 = min(base, y + 76)
        sLine(c, CGPoint(x: lx(y), y: y), CGPoint(x: rx(y2), y: y2), 8, dark)
        sLine(c, CGPoint(x: rx(y), y: y), CGPoint(x: lx(y2), y: y2), 8, dark)
        y += 76
    }
    y = top + 24
    while y <= base + 1 {
        sLine(c, CGPoint(x: lx(y) - 8, y: y), CGPoint(x: rx(y) + 8, y: y), 12, wood)
        y += 76
    }
    sLine(c, CGPoint(x: lx(top), y: top), CGPoint(x: lx(base), y: base), 22, wood)
    sLine(c, CGPoint(x: rx(top), y: top), CGPoint(x: rx(base), y: base), 22, wood)
    sLine(c, CGPoint(x: lx(top) + 6, y: top), CGPoint(x: lx(base) + 6, y: base), 7,
          alphaE(dark, 0.55))
}

/// The coil on the platform. `r` shrinks to nothing as the vine pays out.
private func pCoilE(_ c: CGContext, at p: CGPoint, r: CGFloat, vine: CGColor, dark: CGColor) {
    guard r > 3 else { return }
    for i in 0..<5 {
        let rr = r * (1 - CGFloat(i) * 0.17)
        guard rr > 3 else { continue }
        c.setStrokeColor(i % 2 == 0 ? vine : dark); c.setLineWidth(9)
        c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rr, y: CH - p.y - rr * 0.44,
                                           width: rr * 2, height: rr * 0.88), transform: nil))
        c.strokePath()
    }
}

/// The countdown the eye reads the fall against: 30 m at the top, 0 at the soil.
private func pGaugeE(_ c: CGContext, x: CGFloat, top: CGFloat, bot: CGFloat, tip: CGFloat,
                     fill: CGColor, ink: CGColor) {
    let w: CGFloat = 38
    sRect(c, CGRect(x: x, y: top, width: w, height: bot - top), 19, oRGB("#000000", 0.46))
    let level = min(bot, max(top, tip))
    sRect(c, CGRect(x: x + 5, y: level, width: w - 10, height: bot - level), 14, fill)
    for i in 0...6 {
        let ty = top + (bot - top) * CGFloat(i) / 6
        sLine(c, CGPoint(x: x + w + 7, y: ty), CGPoint(x: x + w + (i % 3 == 0 ? 30 : 17), y: ty),
              5, alphaE(ink, 0.7))
    }
    sText(c, "30 m", sFont(28, .bold), alphaE(ink, 0.8), cx: x + w / 2 + 34, top: top - 40,
          width: 170)
    sText(c, "0", sFont(28, .bold), alphaE(ink, 0.8), cx: x + w / 2, top: bot + 10, width: 90)
    sPoly(c, [CGPoint(x: x + w + 4, y: level), CGPoint(x: x + w + 40, y: level - 16),
              CGPoint(x: x + w + 40, y: level + 16)], ink)
    let m = Int((30 * (bot - level) / max(1, bot - top)).rounded())
    sText(c, "\(m)", sFont(34, .heavy), ink, cx: x + w + 74, top: level - 24, width: 120)
}

private func pDustE(_ c: CGContext, at p: CGPoint, t: CGFloat, col: CGColor) {
    guard t > 0.001, t < 1 else { return }
    for i in 0..<16 {
        let dir: CGFloat = i % 2 == 0 ? -1 : 1
        let sp = 80 + sRnd(i * 9 + 3) * 230
        let x = p.x + dir * sp * ease(t)
        let y = p.y - 14 - sRnd(i * 5 + 1) * 54 * t - 48 * t * t
        let rr = 16 + sRnd(i * 13 + 7) * 30 + t * 40
        sEllipse(c, CGPoint(x: x, y: y), rr, rr * 0.62, alphaE(col, 0.62 * (1 - t)))
    }
}

private func pPalmE(_ c: CGContext, x: CGFloat, base: CGFloat, h: CGFloat, sway: CGFloat,
                    col: CGColor) {
    let topP = CGPoint(x: x + sway * 15, y: base - h)
    c.setStrokeColor(col); c.setLineWidth(16); c.setLineCap(.round)
    c.move(to: CGPoint(x: x, y: CH - base))
    c.addQuadCurve(to: CGPoint(x: topP.x, y: CH - topP.y),
                   control: CGPoint(x: x - 24 + sway * 8, y: CH - (base - h * 0.56)))
    c.strokePath()
    for i in 0..<7 {
        let a = -CGFloat.pi * 0.96 + CGFloat(i) / 6 * .pi * 0.92
        let len: CGFloat = 92 + sRnd(i * 3 + 2) * 40
        let tip = CGPoint(x: topP.x + cos(a) * len, y: topP.y + sin(a) * len * 0.6 + 30)
        c.setLineWidth(13)
        c.move(to: CGPoint(x: topP.x, y: CH - topP.y))
        c.addQuadCurve(to: CGPoint(x: tip.x, y: CH - tip.y),
                       control: CGPoint(x: (topP.x + tip.x) / 2 + sway * 9,
                                        y: CH - (min(topP.y, tip.y) - 36)))
        c.strokePath()
    }
}

private func pSoilE(_ c: CGContext, top: CGFloat, h: CGFloat, soil: CGColor, dark: CGColor) {
    sRect(c, CGRect(x: 0, y: top, width: CW, height: h), 0, soil)
    sRect(c, CGRect(x: 0, y: top, width: CW, height: 12), 0, aTint(soil, 0.28))
    // Tilled furrows opening out toward the camera, so the whole strip has depth in it.
    var row = 0
    var y = top + 34
    while y < CH {
        let step = 34 + CGFloat(row) * 13
        let off = CGFloat(row % 2) * 90
        var x = -60 + off
        while x < CW + 60 {
            sLine(c, CGPoint(x: x, y: y), CGPoint(x: x + 92 + CGFloat(row) * 12, y: y + 5),
                  7 + CGFloat(row), dark)
            x += 150 + CGFloat(row) * 22
        }
        sRect(c, CGRect(x: 0, y: y + step * 0.55, width: CW, height: 3), 0,
              aTint(soil, 0.1))
        y += step
        row += 1
    }
}

func sceneVineDrop(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#E81E3B")
    let deep = c8(r, "deep", "#3F1219")
    ground(c, deep: mixE(deep, oRGB("#0A2A16"), 0.66), accent: accent, f: f, pattern: .grid)

    let hy = headline(c, s8(r, "headline"), f: f)
    let soilTop: CGFloat = 1330
    let towerTop = max(492, hy + 60)
    let vTop = towerTop + 22
    let tipRest = soilTop - 36

    aRays(c, at: CGPoint(x: 400, y: towerTop), count: 16, radius: 1000,
          colour: oRGB("#FFF6EC", 0.028), spin: CGFloat(f) * 0.004)

    // The fall. Accelerating payout, then two frames of snap and absolute stillness after.
    let lip = vTop + 62 * ease(q(f, 30, 12))
    let fall = q(f, 42, 48)
    var tipY = lip + (tipRest - lip) * fall * fall
    if f >= 90 { tipY = tipRest + wob(q(f, 90, 9), 16, 1.5) }
    if f >= 99 { tipY = tipRest }

    // Jungle band behind the tower, so the lower third is never bare colour.
    for i in 0..<13 {
        let x = CGFloat(i) * 96 - 40
        let h = 96 + sRnd(i * 17 + 3) * 96
        let bob = sin(CGFloat(f) * 0.03 + CGFloat(i)) * 4
        sEllipse(c, CGPoint(x: x, y: soilTop - h + bob), 78, h * 0.62, oRGB("#0F2B18"))
    }
    sRect(c, CGRect(x: 0, y: soilTop - 40, width: CW, height: 40), 0, oRGB("#0F2B18"))
    pPalmE(c, x: 88, base: soilTop, h: 320, sway: sin(CGFloat(f) * 0.045), col: oRGB("#123A20"))
    pPalmE(c, x: 962, base: soilTop, h: 268, sway: sin(CGFloat(f) * 0.045 + 1.7),
           col: oRGB("#123A20"))
    pPalmE(c, x: 806, base: soilTop, h: 206, sway: sin(CGFloat(f) * 0.045 + 3.1),
           col: oRGB("#0C2314"))
    pSoilE(c, top: soilTop, h: CH - soilTop, soil: oRGB("#6E2C17"), dark: oRGB("#48190C"))

    pTowerE(c, top: towerTop, base: soilTop, wood: oRGB("#C08A3E"), dark: oRGB("#7B5220"))
    sRect(c, CGRect(x: 296, y: towerTop - 21, width: 240, height: 21), 7, oRGB("#DCA149"))
    sRect(c, CGRect(x: 296, y: towerTop, width: 240, height: 7), 3, oRGB("#7B5220"))

    // Streaks that scroll upward past the tip while the vine is paying out.
    if f > 44 && f < 94 {
        let sp = min(1, CGFloat(f - 44) / 18)
        for i in 0..<12 {
            let ph = (CGFloat(i) * 0.0833 + CGFloat(f) * 0.05).truncatingRemainder(dividingBy: 1)
            let sy = tipY - ph * 560
            guard sy > vTop else { continue }
            let sx = 400 + (i % 2 == 0 ? -1 : 1) * (58 + sRnd(i * 5 + 11) * 46)
            sLine(c, CGPoint(x: sx, y: sy), CGPoint(x: sx, y: sy + 76), 5,
                  oRGB("#FFF6EC", 0.15 * sp * (1 - ph)))
        }
    }

    let coilR = 62 * (1 - min(1, max(0, (tipY - lip) / max(1, tipRest - lip))))
    pCoilE(c, at: CGPoint(x: 400, y: towerTop - 36), r: coilR, vine: oRGB("#2E7D34"),
           dark: oRGB("#123D1C"))

    // The vine. It sways only while it is moving; from frame 99 it is mathematically dead.
    let sway = f < 90 ? min(1, CGFloat(max(0, f - 40)) / 14) : max(0, 1 - CGFloat(f - 90) / 8)
    var vine: [CGPoint] = []
    for i in 0...30 {
        let t = CGFloat(i) / 30
        let x = 400 + sin(t * 4.2 + CGFloat(f) * 0.28) * 17 * sway * t
        vine.append(CGPoint(x: x, y: vTop + (tipY - vTop) * t))
    }
    pStrokeE(c, vine, 18, oRGB("#0F3318"))
    pStrokeE(c, vine, 10, oRGB("#2E7D34"))
    for i in stride(from: 4, to: 29, by: 5) {
        let p = vine[i]
        sEllipse(c, CGPoint(x: p.x + (i % 10 == 4 ? 20 : -20), y: p.y), 17, 9, oRGB("#3F9B41"))
    }
    let tp = vine[30]
    sRect(c, CGRect(x: tp.x - 42, y: tp.y - 10, width: 84, height: 36), 16, oRGB("#8A5A22"))
    sRect(c, CGRect(x: tp.x - 42, y: tp.y - 10, width: 84, height: 12), 5, oRGB("#D8A050"))
    sEllipse(c, CGPoint(x: tp.x, y: tp.y + 8), 13, 13, oRGB("#3F2A10"))

    pGaugeE(c, x: 92, top: vTop, bot: tipRest, tip: tipY, fill: accent, ink: INK)
    pDustE(c, at: CGPoint(x: 400, y: soilTop + 6), t: q(f, 90, 36), col: oRGB("#EFC38A"))

    // The imposter: a desaturated dashed elastic that keeps wobbling long after the vine is still.
    let gA = ease(q(f, 99, 10)) * (1 - ease(q(f, 138, 20)))
    if gA > 0.01 {
        let drop = ease(q(f, 99, 15))
        let restY: CGFloat = 1148
        let gy = 540 + (restY - 540) * drop + wob(q(f, 113, 58), 182, 4)
        var gp: [CGPoint] = []
        for i in 0...22 {
            let t = CGFloat(i) / 22
            gp.append(CGPoint(x: 764 + sin(t * 3.1 + CGFloat(f) * 0.3) * 9 * (1.2 - drop),
                              y: 540 + (gy - 540) * t))
        }
        c.saveGState(); c.setAlpha(gA)
        pStrokeE(c, gp, 14, oRGB("#C3CDD3"), dash: [28, 20], phase: CGFloat(f) * 0.7)
        sEllipse(c, gp[22], 26, 26, oRGB("#C3CDD3"))
        sEllipse(c, gp[22], 13, 13, oRGB("#3A4247"))
        sText(c, "elastic", sFont(36, .heavy), oRGB("#C3CDD3"), cx: 852, top: 548, width: 260)
        c.restoreGState()
    }

    let duck = pulse(q(f, 90, 28))
    ollie(c, feet: CGPoint(x: 656, y: soilTop - 2), scale: 0.54,
          expr: f < 88 ? .thinking : (f < 132 ? .shocked : .happy),
          pose: f > 152 ? .armsUp : .idle, lean: -0.07 * duck, blink: blinkOf(f),
          look: CGPoint(x: -0.55, y: f < 96 ? 0.9 : 0.15), squash: 0.17 * duck,
          rim: RIM_L, canvasHeight: CH)

    caption(c, s8(r, "line1"), f: f, at: 150)
}

// MARK: - 39 Liechtenstein — sleeping-border

/// An alpine ridge as a flat silhouette. Deterministic, so it is identical on frame 0 and frame 197.
private func pRidgeE(_ c: CGContext, top: CGFloat, base: CGFloat, seed: Int, col: CGColor) {
    var pts: [CGPoint] = [CGPoint(x: -40, y: base)]
    for i in 0...12 {
        let x = -40 + CGFloat(i) * (CW + 80) / 12
        let h = 44 + sRnd(seed &* 31 &+ i &* 7) * 96 + (i % 3 == 0 ? 44 : 0)
        pts.append(CGPoint(x: x, y: base - h))
        if i < 12 {
            pts.append(CGPoint(x: x + (CW + 80) / 24, y: base - h * 0.42 - 18))
        }
    }
    pts.append(CGPoint(x: CW + 40, y: base))
    _ = top
    pFillE(c, pts, col)
}

/// A house with square windows. `lit` exists and is authored, and in this scene is never non-zero.
private func pHouseE(_ c: CGContext, cx: CGFloat, base: CGFloat, w: CGFloat, h: CGFloat,
                     wall: CGColor, roof: CGColor, lit: CGFloat, win: CGFloat) {
    sRect(c, CGRect(x: cx - w / 2, y: base - h, width: w, height: h), 6, wall)
    sPoly(c, [CGPoint(x: cx - w / 2 - 14, y: base - h),
              CGPoint(x: cx, y: base - h - w * 0.42),
              CGPoint(x: cx + w / 2 + 14, y: base - h)], roof)
    let cols = w > 150 ? 2 : 1
    for i in 0..<cols {
        let wx = cx - (CGFloat(cols - 1) * (win + 22)) / 2 + CGFloat(i) * (win + 22)
        let wy = base - h + h * 0.28
        sRect(c, CGRect(x: wx - win / 2, y: wy, width: win, height: win), 4,
              mixE(oRGB("#0A0E1A"), oRGB("#FFC65A"), lit))
        sLine(c, CGPoint(x: wx - win / 2, y: wy + win / 2), CGPoint(x: wx + win / 2, y: wy + win / 2),
              3, alphaE(wall, 0.9))
        sLine(c, CGPoint(x: wx, y: wy), CGPoint(x: wx, y: wy + win), 3, alphaE(wall, 0.9))
    }
}

private func pBarnE(_ c: CGContext, cx: CGFloat, base: CGFloat, w: CGFloat, h: CGFloat,
                    wall: CGColor, roof: CGColor) {
    sRect(c, CGRect(x: cx - w / 2, y: base - h, width: w, height: h), 5, wall)
    sPoly(c, [CGPoint(x: cx - w / 2 - 10, y: base - h),
              CGPoint(x: cx - w * 0.3, y: base - h - w * 0.3),
              CGPoint(x: cx + w * 0.3, y: base - h - w * 0.3),
              CGPoint(x: cx + w / 2 + 10, y: base - h)], roof)
    sRect(c, CGRect(x: cx - w * 0.16, y: base - h * 0.62, width: w * 0.32, height: h * 0.62), 4,
          aShade(wall, 0.5))
}

/// A cow in profile: a body bar, a head that nods once, four stub legs.
private func pCowE(_ c: CGContext, cx: CGFloat, base: CGFloat, s: CGFloat, chew: CGFloat,
                   body: CGColor, patch: CGColor) {
    for dx in [CGFloat(-0.62), -0.28, 0.24, 0.56] {
        sLine(c, CGPoint(x: cx + dx * 66 * s, y: base - 30 * s), CGPoint(x: cx + dx * 66 * s, y: base),
              9 * s, aShade(body, 0.55))
    }
    sRect(c, CGRect(x: cx - 62 * s, y: base - 74 * s, width: 124 * s, height: 46 * s), 18 * s, body)
    sEllipse(c, CGPoint(x: cx - 18 * s, y: base - 56 * s), 20 * s, 13 * s, patch)
    sEllipse(c, CGPoint(x: cx + 30 * s, y: base - 66 * s), 14 * s, 10 * s, patch)
    let hy = base - 88 * s + chew * 5 * s
    sRect(c, CGRect(x: cx + 50 * s, y: hy, width: 42 * s, height: 34 * s), 13 * s, body)
    sLine(c, CGPoint(x: cx + 52 * s, y: hy + 2 * s), CGPoint(x: cx + 44 * s, y: hy - 12 * s),
          7 * s, body)
    sLine(c, CGPoint(x: cx - 62 * s, y: base - 66 * s), CGPoint(x: cx - 76 * s, y: base - 30 * s),
          7 * s, aShade(body, 0.6))
}

func sceneSleepingBorder(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#E51D29")
    let night = oRGB("#070B18")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, night)
    sRect(c, CGRect(x: 0, y: 420, width: CW, height: 1500), 0, oRGB("#0C1430"))

    // Stars: the only light in the frame other than one torch. They twinkle, nothing else moves
    // that is not the column.
    for i in 0..<54 {
        let x = sRnd(i * 7 + 1) * CW
        let y = 224 + sRnd(i * 13 + 5) * 186
        let tw = 0.32 + 0.5 * (0.5 + 0.5 * sin(CGFloat(f) * 0.07 + sRnd(i * 3) * 6.2))
        sEllipse(c, CGPoint(x: x, y: y), 2.6 + sRnd(i * 11) * 2.6, 2.6 + sRnd(i * 11) * 2.6,
                 oRGB("#DCE6FF", tw * 0.85))
    }

    headline(c, s8(r, "headline"), f: f)

    // The valley plate.
    let plate = CGRect(x: 40, y: 428, width: 1000, height: 938)
    aSticker(c, CGPath(roundedRect: CGRect(x: plate.minX, y: CH - plate.maxY, width: plate.width,
                                           height: plate.height), cornerWidth: 34, cornerHeight: 34,
                       transform: nil),
             fill: oRGB("#0E1A33"), rim: oRGB("#1C2B4E"), width: 8, drop: 12)
    c.saveGState()
    pClipRectE(c, plate)
    c.translateBy(x: 0, y: -74)
    sRect(c, CGRect(x: plate.minX, y: 1010, width: plate.width, height: 580), 0, oRGB("#16264A"))
    pRidgeE(c, top: 560, base: 704, seed: 5, col: oRGB("#22345C"))
    pRidgeE(c, top: 600, base: 806, seed: 19, col: oRGB("#182948"))
    pRidgeE(c, top: 640, base: 906, seed: 31, col: oRGB("#111C36"))
    // A conifer band on the middle slope, so the valley is not an empty field.
    for i in 0..<26 {
        let x = 30 + CGFloat(i) * 40 + sRnd(i * 7 + 2) * 20
        let h = 44 + sRnd(i * 11 + 5) * 46
        let by: CGFloat = 964 + sRnd(i * 3 + 1) * 34
        sPoly(c, [CGPoint(x: x, y: by - h), CGPoint(x: x + h * 0.34, y: by),
                  CGPoint(x: x - h * 0.34, y: by)], oRGB("#0E1930"))
    }
    aHalftone(c, CGRect(x: plate.minX, y: 1080, width: plate.width, height: 330),
              colour: oRGB("#33487A", 0.55), pitch: 30, angle: 0, from: 0.05, to: 0.7)

    // The road. It was here before them and it is here after them; it is not a trail.
    var road: [CGPoint] = []
    for i in 0...20 {
        let t = CGFloat(i) / 20
        road.append(CGPoint(x: 40 + t * 1010, y: 1268 - sin(t * 2.4) * 62))
    }
    pStrokeE(c, road, 20, oRGB("#2B3F6C"))
    pStrokeE(c, road, 5, oRGB("#3D5289"))

    // Six unlit houses. `lit` is authored on every one of them and is never triggered.
    pHouseE(c, cx: 762, base: 1046, w: 118, h: 96, wall: oRGB("#22345C"), roof: oRGB("#0D1526"),
            lit: 0, win: 26)
    pHouseE(c, cx: 906, base: 1054, w: 126, h: 100, wall: oRGB("#243761"), roof: oRGB("#0D1526"),
            lit: 0, win: 27)
    pHouseE(c, cx: 646, base: 1062, w: 112, h: 92, wall: oRGB("#21335A"), roof: oRGB("#0D1526"),
            lit: 0, win: 25)
    pHouseE(c, cx: 966, base: 1128, w: 150, h: 122, wall: oRGB("#273B66"), roof: oRGB("#101A2E"),
            lit: 0, win: 32)
    pHouseE(c, cx: 824, base: 1136, w: 146, h: 118, wall: oRGB("#253963"), roof: oRGB("#101A2E"),
            lit: 0, win: 31)
    pBarnE(c, cx: 596, base: 1188, w: 156, h: 104, wall: oRGB("#273B65"), roof: oRGB("#0E1728"))

    // The nearest house, with the window Ollie is asleep in.
    let hx: CGFloat = 664, hb: CGFloat = 1258
    pHouseE(c, cx: hx, base: hb, w: 336, h: 272, wall: oRGB("#2D426E"), roof: oRGB("#121D33"),
            lit: 0, win: 0)
    let winR = CGRect(x: hx - 94, y: hb - 236, width: 188, height: 180)
    sRect(c, winR, 8, oRGB("#0A1120"))
    sLine(c, CGPoint(x: winR.minX, y: winR.midY), CGPoint(x: winR.maxX, y: winR.midY), 6,
          oRGB("#16223E"))
    sLine(c, CGPoint(x: winR.midX, y: winR.minY), CGPoint(x: winR.midX, y: winR.maxY), 6,
          oRGB("#16223E"))
    c.saveGState()
    pClipRectE(c, winR.insetBy(dx: 5, dy: 5))
    ollie(c, feet: CGPoint(x: hx + 2, y: winR.maxY - 8 + sin(CGFloat(f) * 0.075) * 3),
          scale: 0.55, expr: .neutral, pose: .idle, lean: 0.12, blink: 0.86,
          look: CGPoint(x: 0, y: -0.2), limbs: false, shadow: false,
          rim: oRGB("#33507F"), rimWidth: 16, canvasHeight: CH)
    c.restoreGState()
    c.setStrokeColor(oRGB("#2C4066")); c.setLineWidth(8)
    c.addPath(CGPath(roundedRect: CGRect(x: winR.minX, y: CH - winR.maxY, width: winR.width,
                                         height: winR.height), cornerWidth: 8, cornerHeight: 8,
                     transform: nil))
    c.strokePath()

    // Z's on a loop whose rhythm never breaks for the whole 6.6 seconds.
    for k in 0..<3 {
        let t = CGFloat((f + k * 16) % 48) / 48
        let zf = sFont(26 + 20 * t, .heavy)
        sText(c, "Z", zf, oRGB("#8FA8D8", sin(t * .pi) * 0.85),
              cx: winR.maxX + 18 + sin(t * 3.1) * 22, top: winR.minY - 26 - t * 96, width: 90)
    }

    pCowE(c, cx: 900, base: 1264, s: 1.06,
          chew: sin(min(1, max(0, CGFloat(f - 126) / 24)) * .pi * 4) * (f > 126 && f < 152 ? 1 : 0),
          body: oRGB("#2D426E"), patch: oRGB("#33456B"))

    // The border. Faint gold, dashed, and it does absolutely nothing when it is crossed.
    var border: [CGPoint] = []
    for i in 0...17 { border.append(CGPoint(x: 520 + sin(CGFloat(i) * 0.5) * 5,
                                            y: 500 + CGFloat(i) * 56)) }
    pStrokeE(c, border, 7, oRGB("#C9A24B", 0.42 + 0.1 * sin(CGFloat(f) * 0.05)), dash: [22, 20])
    sText(c, "LI", sFont(30, .heavy), oRGB("#C9A24B", 0.55), cx: 574, top: 600, width: 90)
    sText(c, "CH", sFont(30, .heavy), oRGB("#C9A24B", 0.55), cx: 468, top: 600, width: 90)

    // The column. Roughly 170 dots, three abreast, on a wandering path in and back out. Nothing is
    // drawn behind them, so when they leave the frame is the frame from 0.0s.
    let march: [CGPoint] = [
        CGPoint(x: -70, y: 1302), CGPoint(x: 110, y: 1294), CGPoint(x: 300, y: 1276),
        CGPoint(x: 430, y: 1250), CGPoint(x: 552, y: 1224), CGPoint(x: 676, y: 1200),
        CGPoint(x: 800, y: 1212), CGPoint(x: 878, y: 1258), CGPoint(x: 838, y: 1310),
        CGPoint(x: 692, y: 1326), CGPoint(x: 540, y: 1318), CGPoint(x: 372, y: 1316),
        CGPoint(x: 196, y: 1310), CGPoint(x: -70, y: 1306)]
    let head = (CGFloat(f) - 44) / 132 * 1.46
    for i in 0..<171 {
        let rank = CGFloat(i / 3)
        let s = head - rank * 0.0074
        guard s > 0, s < 1 else { continue }
        let hit = pAlongE(march, s)
        let lat = CGFloat(i % 3 - 1) * 11 + sin(CGFloat(f) * 0.35 + CGFloat(i) * 1.7) * 2.2
        let nx = -sin(hit.ang), ny = cos(hit.ang)
        let a = min(1, min(s / 0.02, (1 - s) / 0.02))
        sEllipse(c, CGPoint(x: hit.p.x + nx * lat, y: hit.p.y + ny * lat), 4.4, 4.4,
                 alphaE(accent, 0.9 * a))
    }
    // One torch, swinging, carried at the head of the column.
    if head > 0.01 && head < 1.02 {
        let hit = pAlongE(march, min(0.999, max(0.001, head)))
        let a = min(1, min(head / 0.05, (1.04 - head) / 0.08))
        let sw = hit.ang + sin(CGFloat(f) * 0.11) * 0.5
        let tip = CGPoint(x: hit.p.x + cos(sw) * 250, y: hit.p.y + sin(sw) * 250)
        sPoly(c, [hit.p,
                  CGPoint(x: tip.x - sin(sw) * 44, y: tip.y + cos(sw) * 44),
                  CGPoint(x: tip.x + sin(sw) * 44, y: tip.y - cos(sw) * 44)],
              oRGB("#FFD166", 0.3 * a))
        sEllipse(c, hit.p, 10, 10, oRGB("#FFE9B4", 0.95 * a))
    }
    c.restoreGState()

    caption(c, s8(r, "line1"), f: f, at: 150)
}

// MARK: - 40 Eswatini — tag-refusal

private func pBowlE(_ c: CGContext, cx: CGFloat, top: CGFloat, w: CGFloat, body: CGColor,
                    band: CGColor) {
    let h = w * 0.62
    sPoly(c, [CGPoint(x: cx - w / 2, y: top), CGPoint(x: cx + w / 2, y: top),
              CGPoint(x: cx + w * 0.31, y: top + h), CGPoint(x: cx - w * 0.31, y: top + h)], body)
    sEllipse(c, CGPoint(x: cx, y: top + h), w * 0.31, w * 0.11, aShade(body, 0.62))
    sEllipse(c, CGPoint(x: cx, y: top), w / 2, w * 0.15, aTint(body, 0.2))
    sEllipse(c, CGPoint(x: cx, y: top), w * 0.4, w * 0.11, aShade(body, 0.45))
    for i in 0..<5 {
        let x = cx - w * 0.3 + CGFloat(i) * w * 0.15
        sPoly(c, [CGPoint(x: x, y: top + h * 0.38), CGPoint(x: x + w * 0.06, y: top + h * 0.52),
                  CGPoint(x: x, y: top + h * 0.66), CGPoint(x: x - w * 0.06, y: top + h * 0.52)],
              band)
    }
}

private func pBasketE(_ c: CGContext, cx: CGFloat, top: CGFloat, w: CGFloat, body: CGColor,
                      weave: CGColor) {
    let h = w * 0.92
    sPoly(c, [CGPoint(x: cx - w / 2, y: top), CGPoint(x: cx + w / 2, y: top),
              CGPoint(x: cx + w * 0.36, y: top + h), CGPoint(x: cx - w * 0.36, y: top + h)], body)
    for i in 1..<6 {
        let y = top + CGFloat(i) * h / 6
        let hw = w / 2 - (w * 0.14) * CGFloat(i) / 6
        sLine(c, CGPoint(x: cx - hw, y: y), CGPoint(x: cx + hw, y: y), 5, weave)
    }
    for i in 0..<5 {
        let t = CGFloat(i) / 4 - 0.5
        sLine(c, CGPoint(x: cx + t * w, y: top), CGPoint(x: cx + t * w * 0.72, y: top + h), 4, weave)
    }
    sEllipse(c, CGPoint(x: cx, y: top), w / 2, w * 0.13, aTint(body, 0.24))
    sEllipse(c, CGPoint(x: cx, y: top), w * 0.4, w * 0.09, aShade(body, 0.4))
}

private func pNecklaceE(_ c: CGContext, cx: CGFloat, top: CGFloat, w: CGFloat, cols: [CGColor]) {
    var pts: [CGPoint] = []
    for i in 0...13 {
        let t = CGFloat(i) / 13
        let a = .pi * (0.08 + t * 0.84)
        pts.append(CGPoint(x: cx - cos(a) * w / 2, y: top + sin(a) * w * 0.66))
    }
    pStrokeE(c, pts, 7, oRGB("#0E0A08"))
    for (i, p) in pts.enumerated() {
        sEllipse(c, p, 19, 19, cols[i % cols.count])
        sEllipse(c, CGPoint(x: p.x - 5, y: p.y - 5), 6, 6,
                 aTint(cols[i % cols.count], 0.45))
    }
    sPoly(c, [CGPoint(x: cx - 24, y: top + w * 0.64), CGPoint(x: cx + 24, y: top + w * 0.64),
              CGPoint(x: cx, y: top + w * 0.94)], cols[3 % cols.count])
}

/// The red turaco feather: a quill with two barb lobes and a lit spine.
private func pFeatherE(_ c: CGContext, cx: CGFloat, top: CGFloat, h: CGFloat, crimson: CGColor,
                       dark: CGColor) {
    let w = h * 0.32
    var left: [CGPoint] = [], right: [CGPoint] = []
    for i in 0...14 {
        let t = CGFloat(i) / 14
        let bulge = sin(t * .pi) * (0.55 + 0.45 * sin(t * 2.6))
        left.append(CGPoint(x: cx - w * bulge, y: top + h * t))
        right.append(CGPoint(x: cx + w * bulge, y: top + h * t))
    }
    pFillE(c, left.reversed() + right, crimson)
    for i in 1..<14 {
        let t = CGFloat(i) / 14
        sLine(c, CGPoint(x: cx, y: top + h * t), left[i], 3, alphaE(dark, 0.55))
        sLine(c, CGPoint(x: cx, y: top + h * t), right[i], 3, alphaE(dark, 0.55))
    }
    sLine(c, CGPoint(x: cx, y: top + 4), CGPoint(x: cx, y: top + h + h * 0.13), 7, dark)
    sEllipse(c, CGPoint(x: cx, y: top + h * 0.2), w * 0.2, h * 0.1, aTint(crimson, 0.36))
}

/// A leopard-spot hide swatch: a soft-cornered patch with rosettes.
private func pHideE(_ c: CGContext, cx: CGFloat, top: CGFloat, w: CGFloat, h: CGFloat,
                    gold: CGColor, ink: CGColor) {
    sRect(c, CGRect(x: cx - w / 2, y: top, width: w, height: h), 20, gold)
    c.saveGState()
    pClipRectE(c, CGRect(x: cx - w / 2, y: top, width: w, height: h))
    for i in 0..<13 {
        let x = cx - w / 2 + sRnd(i * 7 + 2) * w
        let y = top + sRnd(i * 13 + 4) * h
        let rr = 8 + sRnd(i * 5 + 9) * 7
        sEllipse(c, CGPoint(x: x, y: y), rr, rr * 0.86, ink)
        sEllipse(c, CGPoint(x: x + rr * 0.35, y: y + rr * 0.25), rr * 0.42, rr * 0.36,
                 aTint(gold, 0.18))
    }
    c.restoreGState()
    for i in 0..<7 {
        let x = cx - w / 2 + 8 + CGFloat(i) * (w - 16) / 6
        sLine(c, CGPoint(x: x, y: top + h), CGPoint(x: x + 4, y: top + h + 15), 5, aShade(gold, 0.8))
    }
}

/// A swing tag on a string. `grip` 1 is stuck flat, 0 is hanging free.
private func pTagE(_ c: CGContext, at p: CGPoint, rot: CGFloat, s: CGFloat, paper: CGColor,
                   ink: CGColor) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: -rot); c.scaleBy(x: s, y: s)
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 0, y: 0))
    path.addLine(to: CGPoint(x: 34, y: -34))
    path.addLine(to: CGPoint(x: 34, y: -128))
    path.addLine(to: CGPoint(x: -34, y: -128))
    path.addLine(to: CGPoint(x: -34, y: -34))
    path.closeSubpath()
    c.setFillColor(oRGB("#000000", 0.24))
    c.saveGState(); c.translateBy(x: 5, y: -8); c.addPath(path); c.fillPath(); c.restoreGState()
    c.setFillColor(paper); c.addPath(path); c.fillPath()
    c.setStrokeColor(aShade(paper, 0.7)); c.setLineWidth(5); c.addPath(path); c.strokePath()
    c.setFillColor(ink)
    c.fillEllipse(in: CGRect(x: -8, y: -30, width: 16, height: 16))
    c.setLineWidth(7); c.setStrokeColor(ink); c.setLineCap(.round)
    c.move(to: CGPoint(x: -18, y: -66)); c.addLine(to: CGPoint(x: 18, y: -66)); c.strokePath()
    c.move(to: CGPoint(x: -18, y: -92)); c.addLine(to: CGPoint(x: 6, y: -92)); c.strokePath()
    c.restoreGState()
}

/// A Nguni shield outline as a closed point ring, so it can be stroked a fraction at a time.
private func pShieldRingE(cx: CGFloat, cy: CGFloat, h: CGFloat) -> [CGPoint] {
    var pts: [CGPoint] = []
    let w = h * 0.62
    for i in 0..<48 {
        let a = CGFloat(i) / 48 * .pi * 2 - .pi / 2
        let taper = pow(abs(cos(a)), 0.55)
        pts.append(CGPoint(x: cx + sin(a) * w / 2 * (0.74 + 0.26 * (1 - taper)),
                           y: cy - cos(a) * h / 2))
    }
    return pts
}

func sceneTagRefusal(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#D82109")
    let deep = c8(r, "deep", "#3F1812")
    ground(c, deep: mixE(deep, oRGB("#5A3416"), 0.35), accent: accent, f: f, pattern: .chevron)
    headline(c, s8(r, "headline"), f: f)

    let railY: CGFloat = 1046
    let xs: [CGFloat] = [140, 350, 540, 736, 940]
    let crimson = oRGB("#D0102A"), goldHide = oRGB("#D9A83C")

    // The shield, drawn first at the top so items dock in front of it.
    // Two ropes carry the rail up out of frame, so the middle third is never bare.
    for rx in [CGFloat(62), CGFloat(1018)] {
        let sway = sin(CGFloat(f) * 0.05 + rx * 0.01) * 5
        pStrokeE(c, [CGPoint(x: rx + sway, y: 216), CGPoint(x: rx + sway * 0.5, y: 640),
                     CGPoint(x: rx, y: railY + 6)], 10, oRGB("#B79A6C", 0.8))
    }

    let shieldOn = ease(q(f, 132, 22))
    let shieldCy: CGFloat = 790
    let ring = pShieldRingE(cx: 540, cy: shieldCy, h: 440)
    // The shield hangs there from the first second, unlit but perfectly readable. Only the gold
    // and the warmth of the hide are new; nothing about it arrives late.
    let show = ease(q(f, 4, 22))
    if show > 0.01 {
        if shieldOn > 0.01 {
            aRays(c, at: CGPoint(x: 540, y: shieldCy), count: 18, radius: 560 * shieldOn,
                  colour: oRGB("#F5C542", 0.12 * shieldOn), spin: CGFloat(f) * 0.006)
        }
        c.saveGState(); c.setAlpha(show)
        // The peg it hangs from, so it is fixed to something.
        sLine(c, CGPoint(x: 540, y: shieldCy - 250), CGPoint(x: 540, y: shieldCy + 250), 14,
              mixE(oRGB("#4A3524"), oRGB("#6E4A22"), shieldOn))
        sEllipse(c, CGPoint(x: 540, y: shieldCy - 250), 17, 17,
                 mixE(oRGB("#6B5A48"), oRGB("#F5C542"), shieldOn))
        pFillE(c, ring, mixE(oRGB("#2A1D15"), oRGB("#1A120E"), shieldOn))
        c.saveGState()
        c.addPath(pPathE(ring)); c.clip()
        for i in 0..<7 {
            let y = shieldCy - 214 + CGFloat(i) * 62
            sRect(c, CGRect(x: 376, y: y, width: 328, height: 38), 0,
                  i % 2 == 0 ? mixE(oRGB("#6E5C48"), oRGB("#EFE4D2"), shieldOn)
                             : mixE(oRGB("#413020"), oRGB("#8C6A3E"), shieldOn))
        }
        c.restoreGState()
        sLine(c, CGPoint(x: 540, y: shieldCy - 250), CGPoint(x: 540, y: shieldCy + 250), 13,
              mixE(oRGB("#4A3524"), oRGB("#6E4A22"), shieldOn))
        pStrokeE(c, ring, 10, mixE(oRGB("#7A6446"), oRGB("#8A6E44"), shieldOn), closed: true)
        // The gold stroke draws itself round the rim rather than appearing.
        if shieldOn > 0.01 {
            let n = Int(CGFloat(48) * ease(q(f, 138, 26)))
            if n > 1 {
                var part = Array(ring[0..<min(48, n)])
                part.append(ring[min(47, n)])
                pStrokeE(c, part, 15, oRGB("#F5C542"))
                pStrokeE(c, part, 6, oRGB("#FFF0B8"))
            }
        }
        c.restoreGState()
    }

    // The rail. It never stops swinging, before or after the sorting.
    sRect(c, CGRect(x: 20, y: railY, width: CW - 40, height: 15), 7, oRGB("#7A5227"))
    sRect(c, CGRect(x: 20, y: railY, width: CW - 40, height: 5), 2, oRGB("#A97739"))
    for x in xs {
        c.setStrokeColor(oRGB("#D6D2C4")); c.setLineWidth(9); c.setLineCap(.round)
        c.addArc(center: CGPoint(x: x, y: CH - railY - 2), radius: 19, startAngle: 0.4,
                 endAngle: .pi - 0.4, clockwise: true)
        c.strokePath()
        sLine(c, CGPoint(x: x, y: railY + 20), CGPoint(x: x, y: railY + 62), 6, oRGB("#D6D2C4"))
    }

    // Which tags stick and which refuse.
    let stick = [true, false, true, false, true]
    let lift = ease(q(f, 96, 40))
    let dock = ease(q(f, 130, 22))

    for k in 0..<5 {
        let x = xs[k]
        let swing = sin(CGFloat(f) * 0.055 + CGFloat(k) * 1.3) * 0.045
        c.saveGState()
        c.translateBy(x: x, y: CH - railY - 24); c.rotate(by: -swing)
        c.translateBy(x: -x, y: -(CH - railY - 24))
        switch k {
        case 0: pBowlE(c, cx: x, top: railY + 66, w: 222, body: oRGB("#5E7E96"),
                       band: oRGB("#8A6642"))
        case 2: pBasketE(c, cx: x, top: railY + 60, w: 200, body: oRGB("#C7A76D"),
                         weave: oRGB("#7A5F35"))
        case 4: pNecklaceE(c, cx: x, top: railY + 56, w: 208,
                           cols: [oRGB("#3F5C74"), oRGB("#E4D7BE"), oRGB("#2A2119"),
                                  oRGB("#B9863C")])
        default: break
        }
        c.restoreGState()

        // The two restricted items: they hang, then leave the shop upward.
        if !stick[k] {
            let target = CGPoint(x: CGFloat(540), y: k == 1 ? 452 : 726)
            let hang = CGPoint(x: x, y: railY + 56)
            let travel = k == 1 ? lift : ease(q(f, 104, 40))
            let px = hang.x + (target.x - hang.x) * easeIO(travel)
            let py = hang.y + (target.y - hang.y) * easeIO(travel)
            let tilt = (1 - travel) * (k == 1 ? 0.42 : -0.34) + sin(CGFloat(f) * 0.055 +
                CGFloat(k) * 1.3) * 0.05 * (1 - travel)
            c.saveGState()
            c.translateBy(x: px, y: CH - py); c.rotate(by: -tilt); c.translateBy(x: -px, y: py - CH)
            if k == 1 {
                pFeatherE(c, cx: px, top: py, h: 262 * (1 - 0.18 * travel), crimson: crimson,
                          dark: oRGB("#5C0A16"))
            } else {
                pHideE(c, cx: px, top: py, w: 190 * (1 - 0.22 * travel),
                       h: 210 * (1 - 0.22 * travel), gold: goldHide, ink: oRGB("#1C1510"))
            }
            c.restoreGState()
            if travel > 0.02 && travel < 1 {
                for j in 0..<5 {
                    let t = CGFloat(j) / 5
                    sEllipse(c, CGPoint(x: px + sin(CGFloat(f) * 0.2 + t * 5) * 16,
                                        y: py + 130 + t * 130),
                             9 - t * 6, 9 - t * 6, oRGB("#F5C542", 0.4 * (1 - t) * travel))
                }
            }
        }

        // The tags.
        let arrive = ease(q(f, 8 + k * 5, 30))
        let anchorY = railY + 132
        if stick[k] {
            let settle = back(q(f, 36 + k * 6, 22), 2.6)
            let ty = 820 + (anchorY - 820) * arrive
            let sy = arrive >= 1 ? anchorY + wob(q(f, 36 + k * 6, 26), 9, 3) : ty
            let rot = (1 - arrive) * sin(CGFloat(f) * 0.22) * 0.4
            sLine(c, CGPoint(x: x + 62, y: railY + 20), CGPoint(x: x + 62, y: sy), 4,
                  oRGB("#E8DCC4"))
            pTagE(c, at: CGPoint(x: x + 62, y: sy), rot: rot, s: 1.05 * min(1, max(0.2, settle)),
                  paper: oRGB("#F2E7CE"), ink: oRGB("#2A2119"))
        } else {
            // Refusal: the tag rotates, loses grip, the string goes slack, then it leaf-falls.
            let slip = ease(q(f, 66, 12))
            let fallT = q(f, 76, 34)
            let ty = 820 + (anchorY - 820) * arrive + slip * 26
            let fy = ty + (1352 - ty) * fallT * fallT
            let fx = x + 54 + sin(fallT * 7.4) * 66 * fallT
            let rot = slip * 1.1 + fallT * 4.6
            if fallT < 0.02 {
                var slack: [CGPoint] = []
                for i in 0...10 {
                    let t = CGFloat(i) / 10
                    slack.append(CGPoint(x: x + 54 + sin(t * .pi) * 26 * slip,
                                         y: railY + 20 + (ty - railY - 20) * t + sin(t * .pi) * 22 * slip))
                }
                pStrokeE(c, slack, 4, oRGB("#E8DCC4"))
            }
            let vis = 1 - ease(q(f, 122, 16))
            if vis > 0.01 {
                c.saveGState(); c.setAlpha(vis)
                pTagE(c, at: CGPoint(x: fx, y: fy), rot: rot, s: 1.05, paper: oRGB("#F2E7CE"),
                      ink: oRGB("#2A2119"))
                c.restoreGState()
            }
        }
    }

    // The headband above the shield, with the feather standing upright in it once docked.
    if dock > 0.01 {
        c.saveGState(); c.setAlpha(dock)
        sRect(c, CGRect(x: 420, y: 606, width: 240, height: 50), 22, oRGB("#2A2119"))
        for i in 0..<7 {
            sRect(c, CGRect(x: 434 + CGFloat(i) * 32, y: 614, width: 20, height: 34), 9,
                  i % 2 == 0 ? oRGB("#F5C542") : oRGB("#EFE4D2"))
        }
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 152)
}

// MARK: - 42 Syria — peel-lift

private func pOvenE(_ c: CGContext, cx: CGFloat, top: CGFloat, base: CGFloat, w: CGFloat,
                    clay: CGColor, glow: CGFloat) {
    let body = CGRect(x: cx - w / 2, y: top, width: w, height: base - top)
    aSticker(c, aArchPath(body), fill: clay, rim: aShade(clay, 0.55), width: 12, drop: 14)
    for i in 0..<5 {
        let y = top + 168 + CGFloat(i) * 66
        guard y < base - 20 else { continue }
        let inset = 14 + CGFloat(i) * 3
        sLine(c, CGPoint(x: cx - w / 2 + inset, y: y), CGPoint(x: cx + w / 2 - inset, y: y), 5,
              aShade(clay, 0.72))
    }
    sRect(c, CGRect(x: cx - w / 2 - 26, y: base - 26, width: w + 52, height: 40), 12,
          aShade(clay, 0.5))
    let mouth = CGRect(x: cx - 98, y: base - 292, width: 196, height: 292)
    c.setFillColor(oRGB("#0B0605")); c.addPath(aArchPath(mouth)); c.fillPath()
    if glow > 0.01 {
        c.saveGState()
        c.addPath(aArchPath(mouth)); c.clip()
        sRect(c, CGRect(x: mouth.minX, y: mouth.minY, width: mouth.width, height: mouth.height), 0,
              oRGB("#E8481C", 0.9 * glow))
        sRect(c, CGRect(x: mouth.minX, y: mouth.maxY - 92, width: mouth.width, height: 92), 0,
              oRGB("#FFC24A", 0.85 * glow))
        for i in 0..<6 {
            let fx = mouth.minX + 18 + CGFloat(i) * 24
            let fh = 44 + sin(CGFloat(i) * 1.7) * 20
            sEllipse(c, CGPoint(x: fx, y: mouth.maxY - 26), 16, fh * 0.5,
                     oRGB("#FFE08C", 0.5 * glow))
        }
        c.restoreGState()
        aRays(c, at: CGPoint(x: mouth.midX, y: mouth.midY), count: 16, radius: 420 * glow,
              colour: oRGB("#FF9A3C", 0.09 * glow), spin: 0.4)
    }
    c.setStrokeColor(aShade(clay, 0.45)); c.setLineWidth(10)
    c.addPath(aArchPath(mouth)); c.strokePath()
}

private func pLoafE(_ c: CGContext, at p: CGPoint, w: CGFloat, col: CGColor, score: CGColor) {
    sEllipse(c, CGPoint(x: p.x, y: p.y + 5), w * 0.5, w * 0.23, oRGB("#000000", 0.2))
    sEllipse(c, p, w * 0.5, w * 0.27, col)
    sEllipse(c, CGPoint(x: p.x, y: p.y - w * 0.06), w * 0.4, w * 0.17, aTint(col, 0.16))
    for i in 0..<3 {
        let x = p.x - w * 0.2 + CGFloat(i) * w * 0.2
        sLine(c, CGPoint(x: x - 9, y: p.y - w * 0.02), CGPoint(x: x + 9, y: p.y + w * 0.06), 4,
              score)
    }
}

private func pZigE(_ c: CGContext, at p: CGPoint, s: CGFloat, a: CGFloat, col: CGColor) {
    guard a > 0.02 else { return }
    for side in [CGFloat(-1), CGFloat(1)] {
        var pts: [CGPoint] = []
        for i in 0...5 {
            pts.append(CGPoint(x: p.x + side * (30 + CGFloat(i) * 19 * s),
                               y: p.y + (i % 2 == 0 ? -17 : 17) * s))
        }
        pStrokeE(c, pts, 8, alphaE(col, a))
    }
}

private func pRingE(_ c: CGContext, at p: CGPoint, radius: CGFloat, a: CGFloat, col: CGColor) {
    guard a > 0.01, radius > 3 else { return }
    c.saveGState()
    c.setStrokeColor(alphaE(col, a)); c.setLineWidth(10)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - radius, y: CH - p.y - radius * 0.24,
                                       width: radius * 2, height: radius * 0.48), transform: nil))
    c.strokePath()
    c.restoreGState()
}

/// A faceless baker. Everything is placed by rotating local y-DOWN offsets about the feet, so the
/// 22-degree lean-back never has to be undone with a context transform.
private func pBakerE(_ c: CGContext, feet: CGPoint, lean: CGFloat, grip: CGPoint, cloth: CGColor,
                     apron: CGColor, band: CGColor, ink: CGColor) {
    func bp(_ lx: CGFloat, _ ly: CGFloat) -> CGPoint {
        CGPoint(x: feet.x + lx * cos(lean) + ly * sin(lean),
                y: feet.y - lx * sin(lean) + ly * cos(lean))
    }
    sLine(c, bp(-24, 0), bp(-18, -116), 26, ink)
    sLine(c, bp(24, 0), bp(18, -116), 26, ink)
    sEllipse(c, bp(-28, 2), 26, 12, ink)
    sEllipse(c, bp(28, 2), 26, 12, ink)
    sPoly(c, [bp(-48, -104), bp(-42, -252), bp(42, -252), bp(48, -104)], cloth)
    sPoly(c, [bp(-45, -118), bp(-40, -232), bp(40, -232), bp(45, -118)], apron)
    sPoly(c, [bp(-43, -176), bp(-42, -148), bp(42, -148), bp(43, -176)], band)
    sEllipse(c, bp(0, -304), 46, 48, cloth)
    sPoly(c, [bp(-50, -330), bp(50, -330), bp(44, -352), bp(-44, -352)], ink)
    sEllipse(c, bp(0, -352), 46, 16, ink)
    let shoulder = bp(-34, -246)
    let shoulder2 = bp(30, -240)
    sLine(c, shoulder, grip, 24, cloth)
    sLine(c, shoulder2, CGPoint(x: grip.x + 66, y: grip.y - 6), 24, aShade(cloth, 0.86))
    sEllipse(c, grip, 22, 20, ink)
    sEllipse(c, CGPoint(x: grip.x + 66, y: grip.y - 6), 22, 20, ink)
}

func scenePeelLift(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#09D87E")
    let deep = c8(r, "deep", "#123F2C")
    ground(c, deep: mixE(deep, oRGB("#0A0705"), 0.72), accent: accent, f: f, pattern: .arcs)
    headline(c, s8(r, "headline"), f: f)

    let groundY: CGFloat = 1345

    // How much bend is in the shaft. It judders lower, then the ring takes it out entirely.
    var sag: CGFloat = 1
    if f >= 36 { sag = 1 + 0.09 * ease(q(f, 36, 21)) + sin(CGFloat(f) * 0.9) * 0.012 * pulse(q(f, 36, 22)) }
    if f >= 78 { sag = 1.09 + (-0.08 - 1.09) * ease(q(f, 78, 12)) }
    if f >= 90 { sag = -0.05 + wob(q(f, 90, 26), 0.11, 3) }
    if f >= 116 { sag = 0 }

    let glide = easeIO(q(f, 114, 38))
    let lift = ease(q(f, 156, 30))
    let dx = 168 * glide, dy = 74 * glide - 34 * lift

    // The oven.
    // Chimney smoke: the frame's constant motion and the thing that fills the upper third.
    // A bread rack on the wall behind, so the left of the frame carries the bakery from the
    // headline down to the peel instead of being flat colour until the phrase lands.
    for (si, sy) in [(0, CGFloat(672)), (1, CGFloat(886))] {
        let n = si == 0 ? 5 : 4
        sRect(c, CGRect(x: 40, y: sy, width: 496, height: 22), 8, oRGB("#4E382C"))
        sRect(c, CGRect(x: 40, y: sy, width: 496, height: 7), 3, oRGB("#6B4E3B"))
        for k in 0..<2 {
            let bx: CGFloat = k == 0 ? 92 : 486
            sRect(c, CGRect(x: bx - 9, y: sy + 22, width: 18, height: 44), 6, oRGB("#3A2A22"))
        }
        for k in 0..<n {
            let lx = 96 + CGFloat(k) * (392 / CGFloat(n - 1))
            let bob = sin(CGFloat(f) * 0.03 + CGFloat(k) + CGFloat(si)) * 2
            pLoafE(c, at: CGPoint(x: lx, y: sy - 12 + bob), w: 104, col: oRGB("#C9A06A"),
                   score: oRGB("#8E6127"))
        }
    }
    for i in 0..<10 {
        let t = (CGFloat(i) / 10 + CGFloat(f) * 0.0075).truncatingRemainder(dividingBy: 1)
        let y = 566 - t * 110
        let rr = 12 + t * 40
        sEllipse(c, CGPoint(x: 876 + sin(t * 3.6 + CGFloat(i)) * 54 * t, y: y), rr, rr * 0.86,
                 oRGB("#E4D6C4", 0.16 * (1 - t)))
    }
    sRect(c, CGRect(x: 846, y: 574, width: 60, height: 76), 10, oRGB("#8C2A15"))
    sRect(c, CGRect(x: 838, y: 566, width: 76, height: 22), 8, oRGB("#B4381E"))
    pOvenE(c, cx: 876, top: 636, base: 1300, w: 404, clay: oRGB("#B4381E"),
           glow: ease(q(f, 128, 26)) * (0.55 + 0.45 * ease(q(f, 150, 24))))
    sRect(c, CGRect(x: 0, y: groundY, width: CW, height: 8), 0, oRGB("#3A2A22"))
    sRect(c, CGRect(x: 0, y: groundY + 8, width: CW, height: CH - groundY - 8), 0,
          oRGB("#191210"))
    // Fired-clay floor tiles, opening out toward the camera, warmed by whatever the arch throws.
    var fy = groundY + 26
    var frow = 0
    while fy < CH {
        let step = 40 + CGFloat(frow) * 16
        sLine(c, CGPoint(x: 0, y: fy), CGPoint(x: CW, y: fy), 5, oRGB("#2E211C"))
        var fx = -80 + CGFloat(frow % 2) * 120
        while fx < CW + 80 {
            sLine(c, CGPoint(x: fx, y: fy), CGPoint(x: fx, y: fy + step), 5, oRGB("#2E211C"))
            fx += 210 + CGFloat(frow) * 40
        }
        fy += step
        frow += 1
    }
    let spill = ease(q(f, 128, 26)) * (0.55 + 0.45 * ease(q(f, 150, 24)))
    if spill > 0.01 {
        sPoly(c, [CGPoint(x: 778, y: groundY), CGPoint(x: 974, y: groundY),
                  CGPoint(x: 1080, y: CH), CGPoint(x: 640, y: CH)],
              oRGB("#E8481C", 0.14 * spill))
    }

    // The peel. One quadratic whose control point is the whole mechanic.
    let g = CGPoint(x: 170 + dx, y: 1080 + dy)
    let pEnd = CGPoint(x: 676 + dx, y: 1032 + 104 * sag + dy)
    let ctrl = CGPoint(x: 424 + dx, y: 1036 + 214 * sag + dy)
    let straight = min(1, max(0, 1 - sag))
    let shaftCol = mixE(oRGB("#5F7080"), oRGB("#F2E8DA"), straight)
    let ripple = f >= 90 && f < 118 ? wob(q(f, 90, 26), 13, 3) : 0
    var shaft: [CGPoint] = []
    for i in 0...26 {
        let t = CGFloat(i) / 26
        var p = pQuadE(g, ctrl, pEnd, t)
        p.y += sin(t * .pi * 3) * ripple
        shaft.append(p)
    }
    pStrokeE(c, shaft, 26, oRGB("#20262B"))
    pStrokeE(c, shaft, 16, shaftCol)
    pStrokeE(c, shaft.map { CGPoint(x: $0.x, y: $0.y - 5) }, 4, alphaE(oRGB("#FFFFFF"), 0.34))

    // The paddle and its load.
    let pang = 0.30 * sag
    c.saveGState()
    c.translateBy(x: pEnd.x, y: CH - pEnd.y); c.rotate(by: -pang)
    c.translateBy(x: -pEnd.x, y: pEnd.y - CH)
    sRect(c, CGRect(x: pEnd.x - 24, y: pEnd.y - 20, width: 176, height: 34), 15,
          mixE(oRGB("#54646F"), oRGB("#E7DCCB"), straight))
    sRect(c, CGRect(x: pEnd.x - 24, y: pEnd.y - 20, width: 176, height: 10), 5,
          alphaE(oRGB("#FFFFFF"), 0.22))
    let slide = ease(q(f, 122, 30))
    for i in 0..<3 {
        let lx = pEnd.x + 10 + CGFloat(i) * 52 + slide * (140 + CGFloat(i) * 24)
        let a = 1 - ease(q(f, 128 + i * 7, 18))
        guard a > 0.02 else { continue }
        c.saveGState(); c.setAlpha(a)
        pLoafE(c, at: CGPoint(x: lx, y: pEnd.y - 34), w: 84, col: oRGB("#E0B776"),
               score: oRGB("#A9762F"))
        c.restoreGState()
    }
    c.restoreGState()

    // Strain, flickering at the midpoint while the bend is still in the shaft.
    let strain = pulse(q(f, 36, 42)) * (0.5 + 0.5 * abs(sin(CGFloat(f) * 0.55)))
    pZigE(c, at: shaft[13], s: 1, a: strain * 0.9, col: oRGB("#FFD166"))

    pBakerE(c, feet: CGPoint(x: 160 + dx * 0.7, y: groundY),
            lean: 0.38 * min(1, max(0, sag)) + 0.02 * sin(CGFloat(f) * 0.1),
            grip: g, cloth: mixE(oRGB("#63747F"), oRGB("#EFE5D6"), straight * 0.7),
            apron: mixE(oRGB("#4E5C66"), oRGB("#F7F1E6"), straight * 0.7), band: accent,
            ink: oRGB("#161B1F"))

    // Ollie says it from the roadside and does not touch the load.
    let walk = easeIO(q(f, 57, 20))
    ollie(c, feet: CGPoint(x: -110 + (388 + 110) * walk, y: groundY - 2), scale: 0.56,
          expr: f < 74 ? .neutral : (f < 120 ? .happy : .delighted),
          pose: f >= 72 ? .point : .idle, lean: 0.05 * (1 - walk), blink: blinkOf(f),
          look: CGPoint(x: 0.6, y: 0.25), rim: RIM_L, canvasHeight: CH)

    // The ring he sends along the ground. When it reaches the grip, the bend leaves the shaft.
    for k in 0..<2 {
        let t = q(f, 72 + k * 16, 34)
        if t > 0.001 && t < 1 {
            pRingE(c, at: CGPoint(x: 388, y: groundY - 6), radius: 40 + 560 * ease(t),
                   a: 0.65 * (1 - t), col: accent)
        }
    }

    // The phrase, said at the moment the arm goes up.
    let ph = s8(r, "phrase")
    if !ph.isEmpty {
        let pa = back(q(f, 74, 20), 2.4)
        if pa > 0.02 {
            let pf = sFont(46, .heavy)
            let w = wid(ph, pf, track: 2) + 88
            c.saveGState(); c.setAlpha(min(1, ease(q(f, 74, 14))))
            c.translateBy(x: 540, y: CH - 524); c.scaleBy(x: pa, y: pa)
            c.translateBy(x: -540, y: -(CH - 524))
            aSticker(c, CGPath(roundedRect: CGRect(x: 540 - w / 2, y: CH - 566, width: w,
                                                   height: 84), cornerWidth: 42, cornerHeight: 42,
                               transform: nil),
                     fill: oRGB("#12100E", 0.92), rim: accent, width: 7, drop: 8)
            sText(c, ph, pf, INK, cx: 540, top: 502, width: w, track: 2)
            c.restoreGState()
        }
    }

    caption(c, s8(r, "line1"), f: f, at: 150)
}

// MARK: - 43 Benin — cloth-drape

/// Silhouettes, authored as closed y-DOWN polygons so a cloth can be resampled onto them.
private func pStoneShapeE(_ cx: CGFloat, _ base: CGFloat, _ w: CGFloat, _ h: CGFloat) -> [CGPoint] {
    var pts: [CGPoint] = []
    for i in 0...18 {
        let t = CGFloat(i) / 18
        let a = t * .pi
        let bump = 1 + 0.11 * sin(t * 7.4) + 0.06 * sin(t * 3.1)
        pts.append(CGPoint(x: cx - cos(a) * w / 2 * bump, y: base - sin(a) * h * bump))
    }
    return pts
}

private func pTrunkShapeE(_ cx: CGFloat, _ base: CGFloat) -> [CGPoint] {
    [CGPoint(x: cx - 74, y: base), CGPoint(x: cx - 66, y: base - 170),
     CGPoint(x: cx - 76, y: base - 256), CGPoint(x: cx - 52, y: base - 326),
     CGPoint(x: cx - 18, y: base - 350), CGPoint(x: cx + 24, y: base - 342),
     CGPoint(x: cx + 58, y: base - 302), CGPoint(x: cx + 68, y: base - 220),
     CGPoint(x: cx + 60, y: base - 120), CGPoint(x: cx + 74, y: base)]
}

private func pPostShapeE(_ cx: CGFloat, _ base: CGFloat) -> [CGPoint] {
    [CGPoint(x: cx - 47, y: base), CGPoint(x: cx - 47, y: base - 307),
     CGPoint(x: cx - 76, y: base - 312), CGPoint(x: cx - 76, y: base - 374),
     CGPoint(x: cx - 39, y: base - 398), CGPoint(x: cx + 39, y: base - 398),
     CGPoint(x: cx + 76, y: base - 374), CGPoint(x: cx + 76, y: base - 312),
     CGPoint(x: cx + 47, y: base - 307), CGPoint(x: cx + 47, y: base)]
}

private func pMoundShapeE(_ cx: CGFloat, _ base: CGFloat) -> [CGPoint] {
    var pts: [CGPoint] = []
    for i in 0...16 {
        let t = CGFloat(i) / 16
        let a = t * .pi
        pts.append(CGPoint(x: cx - cos(a) * 152, y: base - sin(a) * 124 * (1 + 0.06 * sin(t * 5))))
    }
    return pts
}

private func pStakeShapeE(_ cx: CGFloat, _ base: CGFloat) -> [CGPoint] {
    [CGPoint(x: cx - 16, y: base), CGPoint(x: cx - 16, y: base - 146),
     CGPoint(x: cx, y: base - 180), CGPoint(x: cx + 16, y: base - 146),
     CGPoint(x: cx + 16, y: base)]
}

/// The bounding rectangle a loose sheet hangs as, wound the same way as the silhouettes above so
/// the point-by-point morph does not twist.
private func pLooseRectE(_ pts: [CGPoint], pad: CGFloat) -> [CGPoint] {
    var minX = pts[0].x, maxX = pts[0].x, minY = pts[0].y, maxY = pts[0].y
    for p in pts {
        minX = min(minX, p.x); maxX = max(maxX, p.x)
        minY = min(minY, p.y); maxY = max(maxY, p.y)
    }
    return [CGPoint(x: minX - pad, y: maxY + pad * 0.3), CGPoint(x: minX - pad, y: minY - pad),
            CGPoint(x: maxX + pad, y: minY - pad), CGPoint(x: maxX + pad, y: maxY + pad * 0.3)]
}

private func pHaloE(_ c: CGContext, at p: CGPoint, radius: CGFloat, a: CGFloat, col: CGColor) {
    guard a > 0.01 else { return }
    sEllipse(c, p, radius * 1.06, radius * 1.16, alphaE(col, 0.08 * a))
    c.saveGState()
    c.setStrokeColor(alphaE(col, 0.5 * a)); c.setLineWidth(7)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - radius, y: CH - p.y - radius * 1.1,
                                       width: radius * 2, height: radius * 2.2), transform: nil))
    c.strokePath()
    c.restoreGState()
    for i in 0..<14 {
        let ang = CGFloat(i) / 14 * .pi * 2
        let rr = radius * (1.18 + 0.09 * sin(ang * 3))
        sEllipse(c, CGPoint(x: p.x + cos(ang) * rr, y: p.y + sin(ang) * rr * 1.1), 5, 5,
                 alphaE(col, 0.6 * a))
    }
}

private func pBowlOfferE(_ c: CGContext, at p: CGPoint, w: CGFloat, col: CGColor) {
    sEllipse(c, CGPoint(x: p.x, y: p.y + 4), w * 0.52, w * 0.14, oRGB("#000000", 0.24))
    sPoly(c, [CGPoint(x: p.x - w / 2, y: p.y - w * 0.3), CGPoint(x: p.x + w / 2, y: p.y - w * 0.3),
              CGPoint(x: p.x + w * 0.3, y: p.y), CGPoint(x: p.x - w * 0.3, y: p.y)], col)
    sEllipse(c, CGPoint(x: p.x, y: p.y - w * 0.3), w / 2, w * 0.14, aTint(col, 0.22))
    sEllipse(c, CGPoint(x: p.x, y: p.y - w * 0.3), w * 0.38, w * 0.1, aShade(col, 0.5))
}

func sceneClothDrape(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#53D809")
    let deep = c8(r, "deep", "#233F12")
    ground(c, deep: mixE(deep, oRGB("#2C1509"), 0.62), accent: oRGB("#C86A2A"), f: f,
           pattern: .dots)
    headline(c, s8(r, "headline"), f: f)

    let vergeTop: CGFloat = 1180
    // A far band of bush first, then the near treeline. Between them they carry the frame from
    // just under the headline down to the verge, so nothing sits on empty colour.
    for i in 0..<11 {
        let x = CGFloat(i) * 116 - 40
        let h = 262 + sRnd(i * 31 + 7) * 148
        sEllipse(c, CGPoint(x: x, y: vergeTop - h + sin(CGFloat(f) * 0.021 + CGFloat(i)) * 3),
                 108, h * 0.5, oRGB("#1F2C11"))
    }
    for i in 0..<15 {
        let x = CGFloat(i) * 82 - 30
        let h = 150 + sRnd(i * 23 + 5) * 190
        sEllipse(c, CGPoint(x: x, y: vergeTop - h + sin(CGFloat(f) * 0.028 + CGFloat(i)) * 4),
                 66, h * 0.56, oRGB("#2E3A16"))
        sLine(c, CGPoint(x: x, y: vergeTop), CGPoint(x: x, y: vergeTop - h * 0.6), 13,
              oRGB("#241E10"))
    }
    // Laterite verge and road.
    sRect(c, CGRect(x: 0, y: vergeTop, width: CW, height: 46), 0,
          mixE(oRGB("#3A4A16"), accent, 0.34))
    aTornEdge(c, y: vergeTop + 46, colour: oRGB("#8A4218"), seed: 4, above: false, amp: 16)
    sRect(c, CGRect(x: 0, y: vergeTop + 120, width: CW, height: 70), 0, oRGB("#9C5222"))
    sRect(c, CGRect(x: 0, y: vergeTop + 190, width: CW, height: 200), 0, oRGB("#7A3D19"))
    for i in 0..<9 {
        let x = CGFloat(i) * 132 - 40 + CGFloat(f % 30)
        sRect(c, CGRect(x: x, y: vergeTop + 148, width: 66, height: 12), 6, oRGB("#C2743B", 0.5))
    }
    aHalftone(c, CGRect(x: 0, y: vergeTop + 190, width: CW, height: 200),
              colour: oRGB("#4A2110", 0.6), pitch: 28, angle: 0, from: 0.1, to: 0.9)

    let grey = oRGB("#7C8083"), greyDark = oRGB("#565B5F")
    let crimson = oRGB("#C4161C")
    let shapes: [[CGPoint]] = [
        pStoneShapeE(206, vergeTop, 252, 154),
        pTrunkShapeE(452, vergeTop),
        pPostShapeE(706, vergeTop),
        pMoundShapeE(942, vergeTop)]
    let starts = [33, 63, 81, 99]

    // The two controls. They never warm and never halo; the only difference is the cloth.
    let rock = pStoneShapeE(340, vergeTop + 112, 116, 68)
    pFillE(c, rock, grey)
    pStrokeE(c, rock, 6, greyDark, closed: true)
    let stake = pStakeShapeE(846, vergeTop + 92)
    pFillE(c, stake, grey)
    pStrokeE(c, stake, 6, greyDark, closed: true)

    for k in 0..<4 {
        let raw = shapes[k]
        let at = starts[k]
        let sil = pResampleE(raw, 52)
        let loose = pResampleE(pLooseRectE(raw, pad: 30), 52)

        // Bare grey object, visible only until its cloth lands. It is never revealed again.
        let covered = ease(q(f, at + 18, 6))
        if covered < 1 {
            c.saveGState(); c.setAlpha(1 - covered)
            pFillE(c, raw, grey)
            pStrokeE(c, raw, 6, greyDark, closed: true)
            if k == 1 {
                for i in 0..<7 {
                    sLine(c, CGPoint(x: 424 + CGFloat(i) * 14, y: vergeTop - 52 - CGFloat(i) * 34),
                          CGPoint(x: 432 + CGFloat(i) * 14, y: vergeTop - 10 - CGFloat(i) * 34),
                          5, greyDark)
                }
            }
            c.restoreGState()
        }

        guard f >= at else { continue }
        let billow = easeIO(q(f, at, 18))
        let conform = ease(q(f, at + 22, 10))
        let flutter = (1 - conform) * (1 - billow * 0.5)
        let entry = (1 - billow) * -420
        let dropY = (1 - billow) * -150

        var cloth: [CGPoint] = []
        for i in 0..<52 {
            let a = loose[i], b = sil[i]
            let t = ease(conform)
            var p = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            p.x += entry + sin(CGFloat(i) * 0.62 + CGFloat(f) * 0.24) * 20 * flutter
            p.y += dropY + cos(CGFloat(i) * 0.51 + CGFloat(f) * 0.2) * 16 * flutter
            cloth.append(p)
        }
        pFillE(c, cloth, crimson)
        c.saveGState()
        c.addPath(pPathE(cloth)); c.clip()
        var mn = cloth[0].y, mx = cloth[0].y
        for p in cloth { mn = min(mn, p.y); mx = max(mx, p.y) }
        sRect(c, CGRect(x: 0, y: mn + (mx - mn) * 0.66, width: CW, height: mx - mn), 0,
              aShade(crimson, 0.76))
        // Two fold creases resolving down the face.
        let cr = ease(q(f, at + 32, 12))
        if cr > 0.02 {
            for j in 0..<2 {
                let x0 = cloth[0].x + (cloth[26].x - cloth[0].x) * (j == 0 ? 0.34 : 0.66)
                var fold: [CGPoint] = []
                for i in 0...10 {
                    let t = CGFloat(i) / 10
                    fold.append(CGPoint(x: x0 + sin(t * 2.6 + CGFloat(j) * 1.4) * 13,
                                        y: mn + (mx - mn) * t))
                }
                pStrokeE(c, fold, 6, alphaE(aShade(crimson, 0.6), 0.85 * cr))
                pStrokeE(c, fold.map { CGPoint(x: $0.x + 8, y: $0.y) }, 3,
                         alphaE(aTint(crimson, 0.35), 0.5 * cr))
            }
        }
        c.restoreGState()
        pStrokeE(c, cloth, 5, aShade(crimson, 0.62), closed: true)

        // Each marked shape raises a halo. The two controls raise nothing.
        var hx: CGFloat = 0, hy: CGFloat = 0
        var wMin = raw[0].x, wMax = raw[0].x, hTop = raw[0].y
        for p in sil { hx += p.x; hy += p.y }
        for p in raw { wMin = min(wMin, p.x); wMax = max(wMax, p.x); hTop = min(hTop, p.y) }
        let hr = max(84, min(140, max(wMax - wMin, vergeTop - hTop) * 0.5))
        pHaloE(c, at: CGPoint(x: hx / 52, y: (hTop + vergeTop) / 2),
               radius: hr,
               a: ease(q(f, 126 + k * 8, 22)) * (0.72 + 0.28 * pulse(q(f, 126 + k * 8, 70))),
               col: oRGB("#F2C94C"))

        // An offering bowl slides in at the foot.
        let bo = easeIO(q(f, 159 + k * 6, 22))
        if bo > 0.02 {
            pBowlOfferE(c, at: CGPoint(x: hx / 52 + 130 - 44 * bo, y: vergeTop + 34), w: 86,
                        col: oRGB("#E8B33C"))
        }
    }

    caption(c, s8(r, "line1"), f: f, at: 150)
}

// MARK: - 44 Timor-Leste — steam-ending

private func pSlabGeomE(_ cx: CGFloat, _ cy: CGFloat, _ scale: CGFloat)
    -> (font: CTFont, w: CGFloat, h: CGFloat, wordCx: CGFloat, sock: CGRect) {
    let fs = max(8, 112 * scale)
    let font = sFont(fs, .heavy)
    let ww = wid("OBRIGAD", font, track: 3)
    let sockW = fs * 0.92
    let gap = 20 * scale
    let content = ww + gap + sockW
    let x0 = cx - content / 2
    return (font, content + 150 * scale, fs * 1.62, x0 + ww / 2,
            CGRect(x: x0 + ww + gap, y: cy - sockW * 0.66, width: sockW, height: sockW * 1.32))
}

/// The word slab with a socket cut into its right end. `fill` is how solidly the socket is
/// occupied; the slab and the letter always carry the same hue, which is the whole read.
private func pSlabE(_ c: CGContext, cx: CGFloat, cy: CGFloat, scale: CGFloat, hue: CGColor,
                    letter: String, fill: CGFloat, alpha: CGFloat) {
    guard alpha > 0.01, scale > 0.03 else { return }
    let g = pSlabGeomE(cx, cy, scale)
    c.saveGState(); c.setAlpha(alpha)
    aSticker(c, CGPath(roundedRect: CGRect(x: cx - g.w / 2, y: CH - (cy + g.h / 2), width: g.w,
                                           height: g.h), cornerWidth: 26 * scale,
                       cornerHeight: 26 * scale, transform: nil),
             fill: aShade(hue, 0.30), rim: hue, width: max(3, 9 * scale), drop: 9 * scale)
    let th = hgt("OBRIGAD", g.font, width: 4000)
    sText(c, "OBRIGAD", g.font, INK, cx: g.wordCx, top: cy - th / 2 + th * 0.055,
          width: g.w, track: 3)
    sRect(c, g.sock, 10 * scale, oRGB("#080505", 0.94))
    sRect(c, CGRect(x: g.sock.minX, y: g.sock.minY, width: g.sock.width, height: 7 * scale),
          3 * scale, oRGB("#000000", 0.6))
    if fill > 0.02 {
        c.saveGState(); c.setAlpha(fill)
        sRect(c, g.sock.insetBy(dx: 4 * scale, dy: 4 * scale), 8 * scale, hue)
        let lh = hgt(letter, g.font, width: 4000)
        sText(c, letter, g.font, oRGB("#0E0A09"), cx: g.sock.midX, top: cy - lh / 2 + lh * 0.055,
              width: g.sock.width + 200)
        c.restoreGState()
    }
    c.restoreGState()
}

private func pCupE(_ c: CGContext, cx: CGFloat, base: CGFloat, lift: CGFloat, hue: CGColor) {
    sEllipse(c, CGPoint(x: cx, y: base + 10), 130, 26, oRGB("#000000", 0.3))
    sEllipse(c, CGPoint(x: cx, y: base), 128, 28, aShade(hue, 0.66))
    sEllipse(c, CGPoint(x: cx, y: base - 8), 106, 20, aTint(hue, 0.12))
    let top = base - 22 - 142 - lift
    let bot = base - 22 - lift
    c.setStrokeColor(aShade(hue, 0.7)); c.setLineWidth(20); c.setLineCap(.round)
    c.addArc(center: CGPoint(x: cx + 90, y: CH - (top + 60)), radius: 41, startAngle: -1.3,
             endAngle: 1.3, clockwise: true)
    c.strokePath()
    sPoly(c, [CGPoint(x: cx - 87, y: top), CGPoint(x: cx + 87, y: top),
              CGPoint(x: cx + 63, y: bot), CGPoint(x: cx - 63, y: bot)], hue)
    sPoly(c, [CGPoint(x: cx + 30, y: top), CGPoint(x: cx + 87, y: top),
              CGPoint(x: cx + 63, y: bot), CGPoint(x: cx + 22, y: bot)], aShade(hue, 0.82))
    sEllipse(c, CGPoint(x: cx, y: bot), 63, 14, aShade(hue, 0.6))
    sEllipse(c, CGPoint(x: cx, y: top), 87, 20, aTint(hue, 0.2))
    sEllipse(c, CGPoint(x: cx, y: top), 71, 15, oRGB("#2A140C"))
}

/// The two badge tiles: circle-with-arrow and circle-with-cross, drawn rather than typed.
private func pBadgeE(_ c: CGContext, at p: CGPoint, s: CGFloat, male: Bool, hue: CGColor,
                     tile: CGColor) {
    sRect(c, CGRect(x: p.x - 56 * s, y: p.y - 56 * s, width: 112 * s, height: 112 * s), 28 * s,
          tile)
    c.saveGState()
    c.setStrokeColor(alphaE(hue, 0.55)); c.setLineWidth(5 * s)
    c.addPath(CGPath(roundedRect: CGRect(x: p.x - 56 * s, y: CH - p.y - 56 * s, width: 112 * s,
                                         height: 112 * s), cornerWidth: 28 * s,
                     cornerHeight: 28 * s, transform: nil))
    c.strokePath(); c.restoreGState()
    c.saveGState()
    c.setStrokeColor(hue); c.setLineWidth(9 * s); c.setLineCap(.round)
    let cyy = male ? p.y + 8 * s : p.y - 10 * s
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - 24 * s, y: CH - cyy - 24 * s, width: 48 * s,
                                       height: 48 * s), transform: nil))
    c.strokePath()
    if male {
        c.move(to: CGPoint(x: p.x + 17 * s, y: CH - (cyy - 17 * s)))
        c.addLine(to: CGPoint(x: p.x + 38 * s, y: CH - (cyy - 38 * s)))
        c.strokePath()
        c.move(to: CGPoint(x: p.x + 16 * s, y: CH - (cyy - 38 * s)))
        c.addLine(to: CGPoint(x: p.x + 38 * s, y: CH - (cyy - 38 * s)))
        c.addLine(to: CGPoint(x: p.x + 38 * s, y: CH - (cyy - 16 * s)))
        c.strokePath()
    } else {
        c.move(to: CGPoint(x: p.x, y: CH - (cyy + 24 * s)))
        c.addLine(to: CGPoint(x: p.x, y: CH - (cyy + 56 * s)))
        c.strokePath()
        c.move(to: CGPoint(x: p.x - 15 * s, y: CH - (cyy + 42 * s)))
        c.addLine(to: CGPoint(x: p.x + 15 * s, y: CH - (cyy + 42 * s)))
        c.strokePath()
    }
    c.restoreGState()
}

/// A steam curl: vapour beads along a quadratic, thinning at both ends.
private func pSteamE(_ c: CGContext, from a: CGPoint, to b: CGPoint, prog: CGFloat, f: Int,
                     alpha: CGFloat, warm: CGColor, rim: CGColor) {
    guard prog > 0.01, alpha > 0.01 else { return }
    let ctrl = CGPoint(x: a.x + (b.x - a.x) * 0.1, y: (a.y + b.y) / 2 - 130)
    let n = 26
    for i in 0...n {
        let t = CGFloat(i) / CGFloat(n)
        guard t <= prog else { break }
        var p = pQuadE(a, ctrl, b, t)
        p.x += sin(t * 7.2 + CGFloat(f) * 0.2) * 22 * (1 - t * 0.6)
        let jitter = 0.7 + 0.55 * sRnd(i * 13 + 3)
        let rr = (9 + 30 * sin(min(1, t / max(0.05, prog)) * .pi * 0.92)) * (0.5 + 0.5 * prog)
            * jitter
        let al = alpha * (0.16 + 0.34 * sin(t * .pi))
        sEllipse(c, p, rr + 6, rr + 6, alphaE(rim, al * 0.35))
        sEllipse(c, p, rr, rr, alphaE(warm, al))
    }
}

func sceneSteamEnding(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#DD1909")
    let deep = c8(r, "deep", "#3F1612")
    ground(c, deep: mixE(deep, oRGB("#070505"), 0.78), accent: accent, f: f, pattern: .stripes)
    headline(c, s8(r, "headline"), f: f)

    let slate = oRGB("#7E94A6")
    let warm = oRGB("#F7EFE0"), rim = oRGB("#F2C94C")
    let neutral = oRGB("#4C4643")
    let cupBase: CGFloat = 1230
    let leftX: CGFloat = 186, rightX: CGFloat = 894

    // Slab one: the settle, then the drift left in the final third.
    let split = easeIO(q(f, 132, 28))
    let cx1 = 540 + (322 - 540) * split
    let cy1 = 752 + (700 - 752) * split
    let sc1 = 1 + (0.62 - 1) * split
    let settle = back(q(f, 4, 24), 2.0)

    var hue1 = neutral
    hue1 = mixE(hue1, slate, ease(q(f, 66, 10)) * (1 - ease(q(f, 80, 10))))
    hue1 = mixE(hue1, accent, ease(q(f, 118, 10)) * (1 - ease(q(f, 132, 12))))
    hue1 = mixE(hue1, slate, ease(q(f, 132, 16)))

    var fill1 = ease(q(f, 66, 6)) * (1 - ease(q(f, 80, 10)))
    fill1 = max(fill1, ease(q(f, 118, 6)) * (1 - ease(q(f, 128, 8))))
    fill1 = max(fill1, ease(q(f, 138, 12)))
    let letter1 = f < 102 ? "U" : (f < 134 ? "A" : "U")

    let g1 = pSlabGeomE(cx1, cy1, sc1 * min(1.06, max(0.05, settle)))
    let sock1 = CGPoint(x: g1.sock.midX, y: g1.sock.midY)

    // Cups. The left one lifts twice, the right one lifts and stays up.
    let liftL = 92 * ease(q(f, 30, 15)) - 92 * ease(q(f, 72, 13)) + 92 * ease(q(f, 130, 15))
    let liftR = 92 * ease(q(f, 92, 15))
    // Idle vapour off both cups, climbing the whole height of the frame above them. Nothing in
    // this scene is ever completely still, and the band over the slab is never flat colour.
    for (cxx, hu) in [(leftX, slate), (rightX, accent)] {
        let lf = cxx == leftX ? liftL : liftR
        let dir: CGFloat = cxx == leftX ? 1 : -1
        for i in 0..<15 {
            let t = (CGFloat(i) / 15 + CGFloat(f) * 0.0062).truncatingRemainder(dividingBy: 1)
            let y = cupBase - 176 - lf - t * 640
            let x = cxx + dir * t * t * 104 + sin(t * 6.4 + CGFloat(i) * 1.3) * 36 * t
            let rr = 10 + t * 48
            sEllipse(c, CGPoint(x: x, y: y), rr + 8, rr + 8, alphaE(rim, 0.05 * (1 - t)))
            sEllipse(c, CGPoint(x: x, y: y), rr, rr, alphaE(aTint(hu, 0.7), 0.2 * (1 - t * 0.88)))
        }
    }

    pSlabE(c, cx: cx1, cy: cy1, scale: sc1 * min(1.06, max(0.05, settle)), hue: hue1,
           letter: letter1, fill: fill1, alpha: ease(q(f, 2, 12)))

    // Slab two, breathed into being by the right cup.
    let born = ease(q(f, 140, 26))
    if born > 0.01 {
        pSlabE(c, cx: 726, cy: 890, scale: 0.62 * (0.72 + 0.28 * born), hue: accent, letter: "A",
               fill: ease(q(f, 152, 14)), alpha: born)
    }

    // Left cup's breath: a curl that stiffens into a U and drops into the socket.
    let progL = ease(q(f, 36, 24))
    let alL = ease(q(f, 36, 12)) * (1 - ease(q(f, 76, 14)))
    let curlTopL = CGPoint(x: sock1.x - 40, y: sock1.y - 96)
    pSteamE(c, from: CGPoint(x: leftX, y: cupBase - 128 - liftL), to: curlTopL, prog: progL, f: f,
            alpha: alL, warm: warm, rim: rim)
    let formU = ease(q(f, 52, 9))
    let travU = easeIO(q(f, 60, 9))
    if formU > 0.02 && travU < 1 {
        let px = curlTopL.x + (sock1.x - curlTopL.x) * travU
        let py = curlTopL.y + (sock1.y - curlTopL.y) * travU
        let lf = sFont(max(10, 98 * sc1 * formU), .heavy)
        let lh = hgt("U", lf, width: 4000)
        c.saveGState(); c.setAlpha(min(1, formU))
        sRect(c, CGRect(x: px - 46 * sc1, y: py - 60 * sc1, width: 92 * sc1, height: 120 * sc1),
              10, mixE(warm, slate, travU))
        sText(c, "U", lf, oRGB("#0E0A09"), cx: px, top: py - lh / 2 + lh * 0.055, width: 260)
        c.restoreGState()
    }
    // The socket rim closes on the letter.
    let closeU = pulse(q(f, 66, 14))
    if closeU > 0.02 {
        c.saveGState()
        c.setStrokeColor(alphaE(slate, closeU)); c.setLineWidth(9)
        c.addPath(CGPath(roundedRect: CGRect(x: g1.sock.minX - 8 * closeU,
                                             y: CH - g1.sock.maxY - 8 * closeU,
                                             width: g1.sock.width + 16 * closeU,
                                             height: g1.sock.height + 16 * closeU),
                         cornerWidth: 12, cornerHeight: 12, transform: nil))
        c.strokePath(); c.restoreGState()
    }
    // The U dissolves and the vapour sinks back into the cup that made it.
    let sink = q(f, 80, 22)
    if sink > 0.01 && sink < 1 {
        for i in 0..<14 {
            let t = min(1, sink * 1.3 - CGFloat(i) * 0.04)
            guard t > 0 else { continue }
            let a = CGPoint(x: sock1.x, y: sock1.y)
            let b = CGPoint(x: leftX, y: cupBase - 120 - liftL)
            let p = pQuadE(a, CGPoint(x: (a.x + b.x) / 2, y: a.y - 90), b, easeIO(t))
            sEllipse(c, CGPoint(x: p.x + sin(CGFloat(i) * 1.7 + CGFloat(f) * 0.2) * 14, y: p.y),
                     16 - 10 * t, 16 - 10 * t, alphaE(warm, 0.55 * (1 - t)))
        }
    }

    // Right cup's breath: the A, then a whole second slab.
    let progR = ease(q(f, 98, 22))
    let alR = ease(q(f, 98, 12)) * (1 - ease(q(f, 126, 12)))
    let curlTopR = CGPoint(x: sock1.x + 44, y: sock1.y - 96)
    pSteamE(c, from: CGPoint(x: rightX, y: cupBase - 128 - liftR), to: curlTopR, prog: progR, f: f,
            alpha: alR, warm: warm, rim: rim)
    let formA = ease(q(f, 108, 9))
    let travA = easeIO(q(f, 112, 9))
    if formA > 0.02 && travA < 1 {
        let px = curlTopR.x + (sock1.x - curlTopR.x) * travA
        let py = curlTopR.y + (sock1.y - curlTopR.y) * travA
        let lf = sFont(max(10, 98 * formA), .heavy)
        let lh = hgt("A", lf, width: 4000)
        c.saveGState(); c.setAlpha(min(1, formA))
        sRect(c, CGRect(x: px - 46, y: py - 60, width: 92, height: 120), 10,
              mixE(warm, accent, travA))
        sText(c, "A", lf, oRGB("#0E0A09"), cx: px, top: py - lh / 2 + lh * 0.055, width: 260)
        c.restoreGState()
    }
    // The second slab condensing out of the right cup's vapour.
    let cond = ease(q(f, 132, 22)) * (1 - ease(q(f, 158, 18)))
    if cond > 0.02 {
        pSteamE(c, from: CGPoint(x: rightX, y: cupBase - 128 - liftR),
                to: CGPoint(x: 726, y: 890), prog: 1, f: f, alpha: cond * 0.85, warm: warm,
                rim: rim)
        for i in 0..<18 {
            let t = (CGFloat(i) / 18 + CGFloat(f) * 0.02).truncatingRemainder(dividingBy: 1)
            sEllipse(c, CGPoint(x: 726 + cos(CGFloat(i) * 1.9) * 230 * (1 - t),
                                y: 890 + sin(CGFloat(i) * 2.4) * 84 * (1 - t)),
                     6 + 8 * (1 - t), 6 + 8 * (1 - t), alphaE(warm, 0.4 * cond * t))
        }
    }

    pCupE(c, cx: leftX, base: cupBase, lift: liftL, hue: slate)
    pCupE(c, cx: rightX, base: cupBase, lift: liftR, hue: accent)
    pBadgeE(c, at: CGPoint(x: leftX, y: cupBase + 74), s: 0.92, male: true, hue: slate,
            tile: oRGB("#1A1614"))
    pBadgeE(c, at: CGPoint(x: rightX, y: cupBase + 74), s: 0.92, male: false, hue: accent,
            tile: oRGB("#1A1614"))

    caption(c, s8(r, "line1"), f: f, at: 150)
}

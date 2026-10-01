// Set 8, batch B: scenes 18-24.
//
//   18 Uzbekistan     three-pours      a bowl filled and emptied three times, the colour is the fact
//   19 Sudan          pyramid-pour     a famous pyramid used as a vessel, filled past its capacity
//   20 Marshall Is.   shunting-sail    a hull that never turns; only the sail changes ends
//   21 Lithuania      stem-pairing     stems bracketed into pairs, and the parity that reverses
//   22 Lesotho        two-beat-unroll  a blanket that advances only on the two frames the claps land
//   23 Argentina      mate-hub         a route repeated until the accumulated line is the rule
//   24 Bahrain        pearl-xray       nine opaque pearls made transparent, and one extracted
//
// Every helper here is prefixed p...B so it cannot collide with another batch. Remember that the
// context is y-UP and every shared helper takes y-DOWN, so raw CGContext work converts with CH - y.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Shared local helpers

/// Rotate/scale about a y-DOWN anchor while keeping every call inside in absolute y-DOWN space.
/// A positive angle reads as counter-clockwise on screen.
private func pXformB(_ c: CGContext, _ p: CGPoint, rot: CGFloat = 0, sx: CGFloat = 1,
                     sy: CGFloat = 1, _ body: () -> Void) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y)
    c.rotate(by: rot); c.scaleBy(x: sx, y: sy)
    c.translateBy(x: -p.x, y: -(CH - p.y))
    body()
    c.restoreGState()
}

/// The same rotation applied to a single point, so a spout tip can be found after the pot tips.
private func pRotB(_ pt: CGPoint, _ o: CGPoint, _ a: CGFloat) -> CGPoint {
    let dx = pt.x - o.x, dy = pt.y - o.y
    return CGPoint(x: o.x + dx * cos(a) + dy * sin(a), y: o.y - dx * sin(a) + dy * cos(a))
}

private func pMixB(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let u = min(1, max(0, t))
    let ca = a.components ?? [0, 0, 0, 1], cb = b.components ?? [0, 0, 0, 1]
    guard ca.count >= 3, cb.count >= 3 else { return a }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * u, green: ca[1] + (cb[1] - ca[1]) * u,
                   blue: ca[2] + (cb[2] - ca[2]) * u, alpha: a.alpha)
}

/// A polyline stroke in y-DOWN coordinates. Round caps and joins, because everything in this set is
/// drawn as if with a brush pen.
private func pStrokePtsB(_ c: CGContext, _ pts: [CGPoint], _ w: CGFloat, _ col: CGColor) {
    guard pts.count > 1 else { return }
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round); c.setLineJoin(.round)
    c.move(to: CGPoint(x: pts[0].x, y: CH - pts[0].y))
    for pt in pts.dropFirst() { c.addLine(to: CGPoint(x: pt.x, y: CH - pt.y)) }
    c.strokePath()
    c.restoreGState()
}

private func pQuadB(_ a: CGPoint, _ k: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
    let u = 1 - t
    return CGPoint(x: u * u * a.x + 2 * u * t * k.x + t * t * b.x,
                   y: u * u * a.y + 2 * u * t * k.y + t * t * b.y)
}

private func pRingB(_ c: CGContext, _ p: CGPoint, _ rad: CGFloat, _ w: CGFloat, _ col: CGColor) {
    guard rad > 1 else { return }
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w)
    c.addEllipse(in: CGRect(x: p.x - rad, y: CH - p.y - rad, width: rad * 2, height: rad * 2))
    c.strokePath()
    c.restoreGState()
}

/// The lower half of an ellipse, as a path in context space: the inside of any bowl in this file.
private func pHalfDiscB(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx - rx, y: CH - cy))
    for i in 0...30 {
        let a = CGFloat(i) / 30 * .pi
        p.addLine(to: CGPoint(x: cx - cos(a) * rx, y: CH - (cy + sin(a) * ry)))
    }
    p.closeSubpath()
    return p
}

private func pPuffB(_ c: CGContext, at p: CGPoint, t: CGFloat, col: CGColor) {
    guard t > 0, t < 1 else { return }
    c.saveGState(); c.setAlpha((1 - t) * 0.75)
    for i in 0..<3 {
        let d = (CGFloat(i) - 1) * 34 * (0.4 + t)
        sEllipse(c, CGPoint(x: p.x + d, y: p.y - 8 - t * 26), 12 + t * 20, 8 + t * 12, col)
    }
    c.restoreGState()
}

// MARK: - 18 · Uzbekistan · three-pours
//
// The bowl fills and empties twice and fills a third time. Nothing else in the scene changes, so
// the only thing carrying meaning is the colour of the stream: silt, then oil, then tea.

private func pCottonB(_ c: CGContext, _ p: CGPoint, _ rad: CGFloat, _ col: CGColor) {
    for i in 0..<5 {
        let a = CGFloat(i) / 5 * .pi * 2 - .pi / 2
        sEllipse(c, CGPoint(x: p.x + cos(a) * rad * 0.58, y: p.y + sin(a) * rad * 0.58),
                 rad * 0.44, rad * 0.44, col)
    }
    sEllipse(c, p, rad * 0.28, rad * 0.28, aShade(col, 0.74))
}

private func pTeapotB(_ c: CGContext, at p: CGPoint, tilt: CGFloat, pivot: CGPoint, lid: CGFloat,
                      body: CGColor, dark: CGColor, motif: CGColor) {
    pXformB(c, pivot, rot: tilt) {
        sEllipse(c, CGPoint(x: p.x, y: p.y + 120), 100, 17, oRGB("#0E2A57", 0.16))
        sRect(c, CGRect(x: p.x - 62, y: p.y + 80, width: 124, height: 30), 13, dark)
        var spt: [CGPoint] = []
        for i in 0...10 {
            spt.append(pQuadB(CGPoint(x: p.x + 46, y: p.y - 76),
                              CGPoint(x: p.x + 126, y: p.y - 118),
                              CGPoint(x: p.x + 172, y: p.y - 102), CGFloat(i) / 10))
        }
        spt.append(CGPoint(x: p.x + 166, y: p.y - 74))
        for i in 0...10 {
            spt.append(pQuadB(CGPoint(x: p.x + 142, y: p.y - 70),
                              CGPoint(x: p.x + 110, y: p.y - 42),
                              CGPoint(x: p.x + 74, y: p.y - 6), CGFloat(i) / 10))
        }
        sPoly(c, spt, body)
        var hp: [CGPoint] = []
        for i in 0...16 {
            let a = -CGFloat.pi * 0.44 + CGFloat(i) / 16 * CGFloat.pi * 1.88
            hp.append(CGPoint(x: p.x - 90 + cos(a) * 70, y: p.y - 8 - sin(a) * 66))
        }
        pStrokePtsB(c, hp, 25, body)
        sEllipse(c, p, 112, 100, body)
        sEllipse(c, CGPoint(x: p.x - 34, y: p.y - 26), 62, 52, aTint(body, 0.13))
        sRect(c, CGRect(x: p.x - 46, y: p.y - 124, width: 92, height: 36), 12, dark)
        let ly = p.y - 134 - lid
        sEllipse(c, CGPoint(x: p.x, y: ly), 68, 23, body)
        sEllipse(c, CGPoint(x: p.x, y: ly - 20), 47, 33, body)
        sEllipse(c, CGPoint(x: p.x, y: ly - 52), 15, 15, dark)
        pCottonB(c, CGPoint(x: p.x + 8, y: p.y + 18), 38, motif)
    }
}

private func pPialaB(_ c: CGContext, centre p: CGPoint, rx: CGFloat, ry: CGFloat, level: CGFloat,
                     tilt: CGFloat, body: CGColor, dark: CGColor, liquid: CGColor, motif: CGColor) {
    pXformB(c, CGPoint(x: p.x, y: p.y + ry), rot: tilt) {
        sEllipse(c, CGPoint(x: p.x, y: p.y + ry + 24), rx * 0.8, 13, oRGB("#0E2A57", 0.16))
        sRect(c, CGRect(x: p.x - 38, y: p.y + ry - 10, width: 76, height: 26), 10, dark)
        let path = pHalfDiscB(p.x, p.y, rx, ry)
        c.setFillColor(body); c.addPath(path); c.fillPath()
        if level > 0.02 {
            let sy = p.y + (1 - level) * ry
            c.saveGState(); c.addPath(path); c.clip()
            sRect(c, CGRect(x: p.x - rx, y: sy, width: rx * 2, height: ry + 8), 0, liquid)
            c.restoreGState()
            let d = 1 - level
            let lrx = rx * sqrt(max(0.03, 1 - d * d))
            sEllipse(c, CGPoint(x: p.x, y: sy), lrx, min(14, lrx * 0.18), aTint(liquid, 0.3))
        }
        sRect(c, CGRect(x: p.x - rx, y: p.y - 9, width: rx * 2, height: 18), 9, dark)
        pCottonB(c, CGPoint(x: p.x, y: p.y + ry * 0.5), 34, motif)
    }
}

private func pStreamB(_ c: CGContext, _ a: CGPoint, _ k: CGPoint, _ b: CGPoint, _ t0: CGFloat,
                      _ t1: CGFloat, _ w: CGFloat, _ col: CGColor, gloss: Bool) {
    guard t1 > t0 else { return }
    var pts: [CGPoint] = []
    for i in 0...24 { pts.append(pQuadB(a, k, b, t0 + (t1 - t0) * CGFloat(i) / 24)) }
    pStrokePtsB(c, pts, w, col)
    if gloss {
        pStrokePtsB(c, pts.map { CGPoint(x: $0.x - w * 0.24, y: $0.y) }, w * 0.3,
                    oRGB("#FFF0C8", 0.8))
    }
}

func sceneThreePours(_ c: CGContext, _ r: R8, _ f: Int) {
    let cream = oRGB("#F2E3C4"), cobalt = oRGB("#17458A"), dark = oRGB("#0E2A57")
    let inkD = oRGB("#15303F"), niche = oRGB("#E4CFA2")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, cream)
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .dots, ink: oRGB("#17458A", 0.08),
             scale: 1.5, phase: CGFloat(f) * 0.2)
    headline(c, s8(r, "headline"), f: f, ink: inkD)

    // A tea-house niche, so the frame is furnished from the headline to the counter cloth rather
    // than holding one strip of props in the middle.
    aHalftone(c, CGRect(x: 0, y: 1300, width: CW, height: 620), colour: oRGB("#17458A", 0.18),
              pitch: 30, angle: 0, from: 0.05, to: 0.95)
    let arch = CGRect(x: 62, y: 476, width: 956, height: 706)
    c.setFillColor(niche); c.addPath(aArchPath(arch)); c.fillPath()
    c.saveGState(); c.addPath(aArchPath(arch)); c.clip()
    aPattern(c, arch, .arcs, ink: oRGB("#17458A", 0.09), scale: 1.2, phase: CGFloat(f) * 0.12)
    c.restoreGState()
    c.setStrokeColor(cobalt); c.setLineWidth(13)
    c.addPath(aArchPath(arch)); c.strokePath()
    c.setStrokeColor(oRGB("#17458A", 0.35)); c.setLineWidth(5)
    c.addPath(aArchPath(arch.insetBy(dx: 30, dy: 30).offsetBy(dx: 0, dy: 15))); c.strokePath()
    for i in 0..<3 {
        pCottonB(c, CGPoint(x: 540 + CGFloat(i - 1) * 168, y: 592 + abs(CGFloat(i - 1)) * 54),
                 30, oRGB("#FFF6EC"))
    }

    let potC = CGPoint(x: 348, y: 1070), foot = CGPoint(x: 348, y: 1180), potS: CGFloat = 1.72
    let pivot = CGPoint(x: 454, y: 1162)
    let bowl = CGPoint(x: 836, y: 1074)
    let brx: CGFloat = 180, bry: CGFloat = 92

    var tip = ease(q(f, 27, 7)) * (1 - ease(q(f, 45, 9)))
    tip = max(tip, ease(q(f, 63, 7)) * (1 - ease(q(f, 81, 9))))
    tip = max(tip, ease(q(f, 99, 7)) * (1 - ease(q(f, 120, 12))))
    let tilt = -0.5 * tip
    let lid = pulse(q(f, 6, 20)) * 16 + wob(q(f, 27, 40), 4, 3)

    var level = ease(q(f, 32, 15)) - ease(q(f, 50, 12))
    level += ease(q(f, 68, 15)) - ease(q(f, 86, 12))
    level += ease(q(f, 104, 17))
    level = min(1, max(0, level))
    var bowlTip = ease(q(f, 46, 6)) * (1 - ease(q(f, 58, 8)))
    bowlTip += ease(q(f, 82, 6)) * (1 - ease(q(f, 94, 8)))
    bowlTip *= 0.5

    // The third bowl is the one you are handed: it slides forward and grows.
    let hand = easeIO(q(f, 168, 26))
    let bc = CGPoint(x: bowl.x + (612 - bowl.x) * hand, y: bowl.y + (1044 - bowl.y) * hand)
    let bs = 1 + 0.3 * hand

    // Counter plank, then the cloth that carries the three pours.
    sRect(c, CGRect(x: 46, y: 1178, width: 988, height: 50), 16, aShade(cobalt, 0.5))
    sRect(c, CGRect(x: 46, y: 1178, width: 988, height: 18), 8, aTint(cobalt, 0.22))
    sRect(c, CGRect(x: 88, y: 1226, width: 904, height: 148), 14, cobalt)
    sRect(c, CGRect(x: 88, y: 1236, width: 904, height: 9), 5, oRGB("#FFF6EC", 0.5))
    sRect(c, CGRect(x: 88, y: 1358, width: 904, height: 9), 5, oRGB("#FFF6EC", 0.5))
    for i in 0..<2 {
        pCottonB(c, CGPoint(x: 172 + CGFloat(i) * 736, y: 1300), 40, oRGB("#FFF6EC", 0.6))
    }

    pXformB(c, foot, sx: potS, sy: potS) {
        pTeapotB(c, at: potC, tilt: tilt, pivot: pivot, lid: lid, body: cobalt, dark: dark,
                 motif: oRGB("#FFF6EC"))
    }

    let grade = [oRGB("#8A7350"), oRGB("#D08C22"), oRGB("#93210F")]
    let sp0 = pRotB(CGPoint(x: potC.x + 190, y: potC.y - 90), pivot, tilt)
    let spout = CGPoint(x: foot.x + (sp0.x - foot.x) * potS, y: foot.y + (sp0.y - foot.y) * potS)
    for (k, w) in [(30, 16), (66, 16), (102, 19)].enumerated() {
        let t1 = ease(q(f, w.0, 8)), t0 = ease(q(f, w.0 + w.1 - 6, 7))
        guard t1 > t0 + 0.01 else { continue }
        pStreamB(c, spout, CGPoint(x: (spout.x + bowl.x) / 2 + 20, y: spout.y - 70),
                 CGPoint(x: bowl.x - 14, y: bowl.y + 4), t0, t1, 22, grade[k], gloss: k == 1)
    }
    for (k, s) in [49, 85].enumerated() {
        let t1 = ease(q(f, s, 7)), t0 = ease(q(f, s + 6, 7))
        guard t1 > t0 + 0.01 else { continue }
        pStreamB(c, CGPoint(x: bowl.x - brx * 0.72, y: bowl.y - 4),
                 CGPoint(x: (bowl.x + potC.x) / 2, y: 660),
                 CGPoint(x: potC.x + 34, y: 852), t0, t1, 18, grade[k], gloss: false)
    }

    let liq = f < 63 ? grade[0] : (f < 99 ? grade[1] : grade[2])
    pXformB(c, bc, sx: bs, sy: bs) {
        pPialaB(c, centre: bc, rx: brx, ry: bry, level: level, tilt: bowlTip, body: cobalt,
                dark: dark, liquid: liq, motif: oRGB("#FFF6EC"))
    }

    if f > 130 {
        for i in 0..<3 {
            var pts: [CGPoint] = []
            let ph = CGFloat(f) * 0.09 + CGFloat(i) * 2.1
            for j in 0...12 {
                let u = CGFloat(j) / 12
                pts.append(CGPoint(x: bc.x + (CGFloat(i) - 1) * 52 * bs + sin(ph + u * 3.6) * 26,
                                   y: bc.y - 34 * bs - u * 330))
            }
            c.saveGState(); c.setAlpha(0.55 * min(1, q(f, 130, 16)))
            pStrokePtsB(c, pts, 15, oRGB("#FFFFFF"))
            c.restoreGState()
        }
    }

    // Three dots, one per pour, each with the name of that pour.
    let names = ["loy", "moy", "choy"], fills = [60, 96, 138]
    for i in 0..<3 {
        let dx = 540 + CGFloat(i - 1) * 150
        sEllipse(c, CGPoint(x: dx, y: 1276), 26, 26, oRGB("#0E2A57", 0.55))
        let on = back(q(f, fills[i], 15), 2.4)
        guard on > 0.01 else { continue }
        sEllipse(c, CGPoint(x: dx, y: 1276), 26 * min(1.3, on), 26 * min(1.3, on), grade[i])
        c.saveGState(); c.setAlpha(min(1, on * 1.2))
        sText(c, names[i], sFont(38, .heavy), oRGB("#FFF6EC"), cx: dx, top: 1310, width: 240)
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 150, rim: cobalt)
}

// MARK: - 19 · Sudan · pyramid-pour
//
// The famous pyramid is drawn once, hollow, as a container. Everything else in the frame is a
// quantity that will not fit inside it.

private func pNubianB(_ c: CGContext, base p: CGPoint, w: CGFloat, h: CGFloat, rot: CGFloat,
                      col: CGColor, edge: CGColor) {
    pXformB(c, p, rot: rot) {
        sPoly(c, [CGPoint(x: p.x - w / 2, y: p.y), CGPoint(x: p.x, y: p.y - h),
                  CGPoint(x: p.x + w / 2, y: p.y)], col)
        for i in 1...3 {
            let u = CGFloat(i) / 4, hw = w / 2 * (1 - u)
            sLine(c, CGPoint(x: p.x - hw, y: p.y - h * u), CGPoint(x: p.x + hw, y: p.y - h * u),
                  3, oRGB("#FFF6EC", 0.26))
        }
        sRect(c, CGRect(x: p.x - 8, y: p.y - 28, width: 16, height: 28), 4, aTint(col, 0.5))
        sLine(c, CGPoint(x: p.x - w / 2, y: p.y), CGPoint(x: p.x + w / 2, y: p.y), 5, edge)
    }
}

func scenePyramidPour(_ c: CGContext, _ r: R8, _ f: Int) {
    let sand = oRGB("#EFDDB4"), ink = oRGB("#241A12")
    let red = oRGB("#C8102E"), black = oRGB("#1A1614"), green = oRGB("#0B6E3B")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, sand)
    aRays(c, at: CGPoint(x: 900, y: 600), count: 18, radius: 940, colour: oRGB("#DB8A22", 0.13),
          spin: CGFloat(f) * 0.004)
    let sr = 66 + sin(CGFloat(f) * 0.07) * 3
    sEllipse(c, CGPoint(x: 900, y: 600), sr, sr, oRGB("#E9A93C"))
    aHalftone(c, CGRect(x: 0, y: 1060, width: CW, height: 860), colour: oRGB("#B8873A", 0.45),
              pitch: 28, angle: 0, from: 0.04, to: 0.9)
    headline(c, s8(r, "headline"), f: f, ink: ink)

    // The sand line sits well clear of the caption plate, which starts around y=1330 on a
    // five-line payoff, so nothing in the pile is ever half-eaten by it.
    let sandY: CGFloat = 1272
    sRect(c, CGRect(x: 0, y: sandY, width: CW, height: CH - sandY), 0, oRGB("#E2CB9B"))
    for i in 0..<2 {
        let yy = sandY + 34 + CGFloat(i) * 40
        sLine(c, CGPoint(x: 40 + sRnd(i * 3) * 200, y: yy),
              CGPoint(x: 520 + sRnd(i * 5) * 480, y: yy), 4, oRGB("#C9AF7C"))
    }
    sLine(c, CGPoint(x: 0, y: sandY), CGPoint(x: CW, y: sandY), 7, green)

    // Interior slots pack bottom row up; after that the drifts run outward off both edges.
    let nw: CGFloat = 62, nh: CGFloat = 126
    var slots: [CGPoint] = []
    for (row, n) in [13, 10, 7, 4, 1].enumerated() {
        let by = sandY - CGFloat(row) * 118
        let gapX: CGFloat = [64, 64, 62, 58, 50][row]
        for i in 0..<n {
            slots.append(CGPoint(x: 540 + (CGFloat(i) - CGFloat(n - 1) / 2) * gapX, y: by))
        }
    }
    for k in 0..<8 {
        let side: CGFloat = k % 2 == 0 ? -1 : 1
        let step = CGFloat(k / 2)
        slots.append(CGPoint(x: 540 + side * (452 + step * 62),
                             y: sandY - (k % 4 == 3 ? 40 : 0)))
    }

    func launchOf(_ i: Int) -> Int { 24 + Int((Double(i) * 3.0).rounded()) }
    let fallLen = 20
    var lastLand = -100
    for i in 0..<slots.count where launchOf(i) + fallLen <= f {
        lastLand = max(lastLand, launchOf(i) + fallLen)
    }
    let jig = wob(q(f, lastLand, 12), 5, 2.5)

    for (i, s) in slots.enumerated() {
        let l = launchOf(i)
        guard f >= l else { continue }
        let p = q(f, l, fallLen)
        let landed = p >= 1
        let yy = landed ? s.y + jig : 430 + (s.y - 430) * (p * p)
        let rot = landed ? wob(q(f, l + fallLen, 16), 0.09, 2)
                         : (sRnd(i * 7) - 0.5) * 1.7 * (1 - p)
        pNubianB(c, base: CGPoint(x: s.x, y: yy), w: nw, h: nh, rot: rot,
                 col: i % 2 == 0 ? black : red, edge: green)
        if landed && f - (l + fallLen) < 14 {
            pPuffB(c, at: s, t: q(f, l + fallLen, 14), col: oRGB("#C9AF7C"))
        }
    }

    let apex = CGPoint(x: 540, y: 706)
    let peri = [CGPoint(x: 138, y: sandY), apex, CGPoint(x: 942, y: sandY),
                CGPoint(x: 138, y: sandY)]
    let cut = ease(q(f, 2, 26)) * 3
    var out: [CGPoint] = [peri[0]]
    for si in 0..<3 {
        let t = min(1, max(0, cut - CGFloat(si)))
        guard t > 0 else { break }
        out.append(CGPoint(x: peri[si].x + (peri[si + 1].x - peri[si].x) * t,
                           y: peri[si].y + (peri[si + 1].y - peri[si].y) * t))
        if t < 1 { break }
    }
    pStrokePtsB(c, out, 9, ink)

    caption(c, s8(r, "line1"), f: f, at: 150, rim: red)
}

// MARK: - 20 · Marshall Islands · shunting-sail
//
// The hull never rotates a single degree. Only the sail changes ends, so the same object serves the
// arrival and the departure, and the two wakes end up as one band.

private func pHullB(_ c: CGContext, at p: CGPoint, half: CGFloat, col: CGColor, dark: CGColor) {
    sPoly(c, [CGPoint(x: p.x - half, y: p.y), CGPoint(x: p.x - half * 0.72, y: p.y - 34),
              CGPoint(x: p.x + half * 0.72, y: p.y - 34), CGPoint(x: p.x + half, y: p.y),
              CGPoint(x: p.x + half * 0.72, y: p.y + 42), CGPoint(x: p.x - half * 0.72, y: p.y + 42)],
          col)
    sRect(c, CGRect(x: p.x - half * 0.7, y: p.y - 10, width: half * 1.4, height: 14), 7, dark)
    sEllipse(c, CGPoint(x: p.x, y: p.y + 18), half * 0.46, 11, aShade(col, 0.86))
    sEllipse(c, CGPoint(x: p.x - half * 0.86, y: p.y), 9, 9, dark)
    sEllipse(c, CGPoint(x: p.x + half * 0.86, y: p.y), 9, 9, dark)
}

private func pOutriggerB(_ c: CGContext, at p: CGPoint, col: CGColor, dark: CGColor) {
    sLine(c, CGPoint(x: p.x - 100, y: p.y - 96), CGPoint(x: p.x - 124, y: p.y), 14, dark)
    sLine(c, CGPoint(x: p.x + 100, y: p.y - 96), CGPoint(x: p.x + 76, y: p.y), 14, dark)
    sPoly(c, [CGPoint(x: p.x - 172, y: p.y), CGPoint(x: p.x - 128, y: p.y - 18),
              CGPoint(x: p.x + 128, y: p.y - 18), CGPoint(x: p.x + 172, y: p.y),
              CGPoint(x: p.x + 124, y: p.y + 20), CGPoint(x: p.x - 124, y: p.y + 20)], col)
}

private func pSailB(_ c: CGContext, base b: CGPoint, lean: CGFloat, cloth: CGColor,
                    stripe: CGColor, spar: CGColor) {
    let phi = lean * 0.5, psi = phi + lean * 0.95
    let peak = CGPoint(x: b.x + sin(phi) * 388, y: b.y - cos(phi) * 388)
    let tip = CGPoint(x: b.x + sin(psi) * 318, y: b.y - cos(psi) * 318)
    let mid = (phi + psi) / 2
    let ctrl = CGPoint(x: (peak.x + tip.x) / 2 + sin(mid) * 78,
                       y: (peak.y + tip.y) / 2 - cos(mid) * 78)
    var pts: [CGPoint] = [b]
    for i in 0...16 { pts.append(pQuadB(peak, ctrl, tip, CGFloat(i) / 16)) }
    sPoly(c, pts, cloth)
    sLine(c, b, tip, 21, stripe)
    sLine(c, b, peak, 16, spar)
    sEllipse(c, b, 14, 14, spar)
}

func sceneShuntingSail(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#16233B"), accent = c8(r, "accent", "#456EB8")
    let sandCol = oRGB("#E4C089"), sandDark = oRGB("#9A7038")
    let orange = oRGB("#E8622F"), white = oRGB("#FFF6EC")
    ground(c, deep: deep, accent: accent, f: f, pattern: .waves, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    sRect(c, CGRect(x: 0, y: 640, width: CW, height: CH - 640), 0, aShade(accent, 0.6))
    aHalftone(c, CGRect(x: 0, y: 1100, width: CW, height: 820), colour: oRGB("#7FB4E0", 0.35),
              pitch: 30, angle: 0, from: 0.05, to: 0.9)
    for i in 0..<7 {
        var pts: [CGPoint] = []
        let yy = 690 + CGFloat(i) * 78
        for j in 0...20 {
            let x = CGFloat(j) / 20 * CW
            pts.append(CGPoint(x: x, y: yy + sin(x * 0.011 + CGFloat(f) * 0.06 + CGFloat(i)) * 8))
        }
        pStrokePtsB(c, pts, 6, oRGB("#FFFFFF", 0.10))
    }

    for px in [CGFloat(120), CGFloat(960)] {
        let bob = sin(CGFloat(f) * 0.09 + px * 0.01) * 5
        sLine(c, CGPoint(x: px, y: 1266), CGPoint(x: px, y: 1052 + bob), 17, sandDark)
        sPoly(c, [CGPoint(x: px, y: 1048 + bob), CGPoint(x: px + 68, y: 1074 + bob),
                  CGPoint(x: px, y: 1100 + bob)], orange)
    }

    var hx: CGFloat = 200
    hx += 700 * easeIO(q(f, 30, 36))
    hx -= 680 * easeIO(q(f, 90, 36))
    hx += 320 * easeIO(q(f, 140, 22))
    var lean: CGFloat = 1
    lean -= 2 * easeIO(q(f, 66, 24))
    lean += 2 * easeIO(q(f, 126, 15))

    let mt = easeIO(q(f, 160, 26))
    let w1 = 200 + 700 * easeIO(q(f, 30, 36))
    let w2 = 900 - 680 * easeIO(q(f, 90, 36))
    if f >= 30 {
        pStrokePtsB(c, [CGPoint(x: 150 - 30 * mt, y: 1252 + 17 * mt),
                        CGPoint(x: w1 + (990 - w1) * mt, y: 1252 + 17 * mt)], 12, orange)
    }
    if f >= 90 {
        pStrokePtsB(c, [CGPoint(x: 940 + 50 * mt, y: 1298 - 17 * mt),
                        CGPoint(x: w2 - (w2 - 100) * mt, y: 1298 - 17 * mt)], 12,
                    oRGB("#FFF6EC", 0.92))
    }

    pOutriggerB(c, at: CGPoint(x: hx, y: 1200), col: sandCol, dark: sandDark)
    pSailB(c, base: CGPoint(x: hx, y: 1098), lean: lean, cloth: white, stripe: orange,
           spar: sandDark)
    pHullB(c, at: CGPoint(x: hx, y: 1110), half: 205, col: sandCol, dark: sandDark)

    let phrase = s8(r, "phrase")
    if !phrase.isEmpty {
        let pf = sFont(54, .heavy)
        let w = wid(phrase, pf, track: 4) + 104
        let ap = back(q(f, 148, 20), 2.0)
        if ap > 0.01 {
            pXformB(c, CGPoint(x: 540, y: 1338), sx: ap, sy: ap) {
                sRect(c, CGRect(x: 540 - w / 2, y: 1300, width: w, height: 78), 39, orange)
                sText(c, phrase, pf, oRGB("#20140C"), cx: 540, top: 1316, width: w, track: 4)
            }
        }
    }

    caption(c, s8(r, "line1"), f: f, at: 152)
}

// MARK: - 21 · Lithuania · stem-pairing
//
// Everything attaches; the parity is the point. Twelve stems bracket cleanly into six pairs, and
// removing one leaves a stem that visibly has no partner.

private func pStemB(_ c: CGContext, base: CGPoint, head: CGPoint, headR: CGFloat, stem: CGColor,
                    petal: CGColor, core: CGColor) {
    let mx = (base.x + head.x) / 2 - (head.x - base.x) * 0.14
    pStrokePtsB(c, [base, CGPoint(x: mx, y: (base.y + head.y) / 2), head], 13, stem)
    let ang = atan2(head.x - base.x, base.y - head.y)
    for k in 0..<2 {
        let u: CGFloat = k == 0 ? 0.40 : 0.60
        let side: CGFloat = k == 0 ? -1 : 1
        let lp = CGPoint(x: base.x + (head.x - base.x) * u, y: base.y + (head.y - base.y) * u)
        pXformB(c, lp, rot: ang - side * 0.85) {
            sEllipse(c, CGPoint(x: lp.x + side * 30, y: lp.y), 30, 12, stem)
        }
    }
    for i in 0..<5 {
        let a = CGFloat(i) / 5 * .pi * 2 - .pi / 2
        sEllipse(c, CGPoint(x: head.x + cos(a) * headR * 0.6, y: head.y + sin(a) * headR * 0.6),
                 headR * 0.52, headR * 0.52, petal)
    }
    sEllipse(c, head, headR * 0.34, headR * 0.34, core)
}

private func pBracketB(_ c: CGContext, cx: CGFloat, y: CGFloat, w: CGFloat, split: CGFloat,
                       col: CGColor) {
    guard w > 4 else { return }
    let h: CGFloat = 30, o = split * 58
    for side in [CGFloat(-1), CGFloat(1)] {
        let x0 = cx + side * o
        pStrokePtsB(c, [CGPoint(x: x0 + side * w / 2, y: y - h),
                        CGPoint(x: x0 + side * w / 2, y: y),
                        CGPoint(x: x0 + side * (split > 0.01 ? w / 5 : 0), y: y)], 12, col)
    }
}

private func pDoorB(_ c: CGContext, at p: CGPoint, w: CGFloat, h: CGFloat, col: CGColor,
                    trim: CGColor, bell: CGColor) {
    let rect = CGRect(x: p.x - w / 2, y: p.y - h, width: w, height: h)
    c.setFillColor(col); c.addPath(aArchPath(rect)); c.fillPath()
    c.setStrokeColor(trim); c.setLineWidth(14); c.addPath(aArchPath(rect)); c.strokePath()
    sRect(c, CGRect(x: rect.minX + 46, y: rect.minY + 170, width: w - 92, height: 110), 12, trim)
    sRect(c, CGRect(x: rect.minX + 46, y: rect.minY + 306, width: w - 92, height: 110), 12, trim)
    sEllipse(c, CGPoint(x: rect.maxX - 46, y: rect.minY + 258), 14, 14, bell)
    sLine(c, CGPoint(x: rect.maxX + 52, y: rect.minY + 92),
          CGPoint(x: rect.maxX + 52, y: rect.minY + 126), 8, trim)
    sEllipse(c, CGPoint(x: rect.maxX + 52, y: rect.minY + 146), 24, 24, bell)
}

func sceneStemPairing(_ c: CGContext, _ r: R8, _ f: Int) {
    let slate = oRGB("#5E6C7B")
    let cool = ease(q(f, 76, 18)) * (1 - ease(q(f, 128, 18)))
    let flat = ease(q(f, 74, 24)) * (1 - ease(q(f, 130, 26)))
    let fan = 1 - 0.45 * flat
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0,
          pMixB(c8(r, "deep", "#3F3412"), oRGB("#28313C"), cool))
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .stripes,
             ink: oRGB("#FFFFFF", 0.04), scale: 1.8, phase: CGFloat(f) * 0.5)
    aHalftone(c, CGRect(x: 0, y: 1150, width: CW, height: 770),
              colour: pMixB(oRGB("#F6BF1D", 0.34), oRGB("#5E6C7B", 0.34), cool), pitch: 32,
              angle: 0, from: 0.05, to: 0.8)
    headline(c, s8(r, "headline"), f: f)

    let dim = cool * 0.55
    let green = pMixB(oRGB("#2F7A3A"), slate, dim)
    let red = pMixB(oRGB("#C1272D"), oRGB("#6B4750"), dim)
    let gold = pMixB(oRGB("#F6BF1D"), slate, dim)
    let paper = pMixB(oRGB("#FFF6EC"), slate, dim)

    let stone = ease(q(f, 80, 22)) * (1 - ease(q(f, 128, 20)))
    if stone > 0.01 {
        let ty = 1358 - 420 * stone
        let rect = CGRect(x: 296, y: ty, width: 490, height: 1358 - ty)
        c.setFillColor(oRGB("#454E59")); c.addPath(aArchPath(rect)); c.fillPath()
        c.setStrokeColor(oRGB("#6E7683")); c.setLineWidth(12)
        c.addPath(aArchPath(rect)); c.strokePath()
        sRect(c, CGRect(x: 356, y: ty + 128, width: 370, height: 12), 6, oRGB("#6E7683"))
        sRect(c, CGRect(x: 356, y: ty + 182, width: 286, height: 12), 6, oRGB("#6E7683"))
    }
    let door = ease(q(f, 130, 26))
    if door > 0.01 {
        pDoorB(c, at: CGPoint(x: 540 + 900 * (1 - door), y: 1358), w: 400, h: 440,
               col: oRGB("#8A4B22"), trim: oRGB("#F6BF1D"), bell: oRGB("#FFE9A8"))
    }
    sRect(c, CGRect(x: 60, y: 1352, width: 960, height: 14), 7, aShade(gold, 0.62))

    // One group: it lies down whole and stands back up whole.
    c.saveGState()
    let piv = CGPoint(x: 540, y: 1330)
    c.translateBy(x: piv.x + 250 * flat, y: CH - piv.y + 60 * flat)
    c.rotate(by: (.pi / 2) * flat + wob(q(f, 0, 70), 0.02, 1.5))
    c.translateBy(x: -piv.x, y: -(CH - piv.y))

    for i in 0..<12 {
        let pair = i / 2, front = i % 2 == 0
        let t = CGFloat(pair) - 2.5
        let drop = 24 + pair * 8
        guard f >= drop else { continue }
        let dy = -300 * (1 - back(q(f, drop, 16), 1.5))
        var b = CGPoint(x: 540 + t * 15 * fan, y: 1300 + dy)
        var h = CGPoint(x: 540 + (t * 74 + (front ? -17 : 17)) * fan,
                        y: (front ? 872 : 792) + abs(t) * 19 + dy)
        var alpha: CGFloat = 1
        if i == 10 { h.y -= 54 * ease(q(f, 156, 22)) }
        if i == 11 {
            let lift = ease(q(f, 96, 30))
            b = CGPoint(x: b.x + 160 * lift, y: b.y - 500 * lift)
            h = CGPoint(x: h.x + 160 * lift, y: h.y - 500 * lift)
            alpha = 1 - ease(q(f, 116, 16))
        }
        guard alpha > 0.01 else { continue }
        c.saveGState(); c.setAlpha(alpha)
        pStemB(c, base: b, head: h, headR: 42, stem: green, petal: red, core: gold)
        c.restoreGState()
    }

    // The odd stem, ringed once everything else has a partner.
    if f > 158 {
        let hp = CGPoint(x: 540 + (2.5 * 74 - 17) * fan, y: 872 + 2.5 * 19 - 54)
        pRingB(c, hp, 74 + pulse(q(f, 160, 38)) * 16, 8, oRGB("#FFF6EC", 0.85))
    }

    sPoly(c, [CGPoint(x: 540, y: 1352), CGPoint(x: 352, y: 1168), CGPoint(x: 728, y: 1168)], gold)
    sPoly(c, [CGPoint(x: 540, y: 1352), CGPoint(x: 540, y: 1168), CGPoint(x: 728, y: 1168)],
          aShade(gold, 0.84))
    sLine(c, CGPoint(x: 358, y: 1172), CGPoint(x: 722, y: 1172), 14, aShade(gold, 0.66))
    let tie = sin(CGFloat(f) * 0.09) * 9
    pStrokePtsB(c, [CGPoint(x: 462, y: 1272), CGPoint(x: 540, y: 1258), CGPoint(x: 618, y: 1272),
                    CGPoint(x: 664, y: 1322 + tie)], 12, red)

    for k in 0..<6 {
        let bx = 540 + (CGFloat(k) - 2.5) * 74 * fan
        var sc = back(q(f, 24 + k * 8 + 13, 12), 2.2)
        var split: CGFloat = 0
        if k == 5 { split = ease(q(f, 104, 16)); sc *= (1 - ease(q(f, 110, 14))) }
        guard sc > 0.01 else { continue }
        pBracketB(c, cx: bx, y: 1120, w: 66 * fan * min(1.15, sc), split: split, col: paper)
    }
    c.restoreGState()

    caption(c, s8(r, "line1"), f: f, at: 152, rim: oRGB("#F6BF1D"))
}

// MARK: - 22 · Lesotho · two-beat-unroll
//
// The roll advances on exactly two frames: the frame the first clap lands and the frame the second
// one does. Nothing else moves it.

private func pCrescentB(_ c: CGContext, at p: CGPoint, rad: CGFloat, thick: CGFloat, rot: CGFloat,
                        col: CGColor) {
    var pts: [CGPoint] = []
    let a0 = rot - 1.15, a1 = rot + 1.15
    for i in 0...18 {
        let a = a0 + (a1 - a0) * CGFloat(i) / 18
        pts.append(CGPoint(x: p.x + sin(a) * rad, y: p.y - cos(a) * rad))
    }
    for i in 0...18 {
        let a = a1 - (a1 - a0) * CGFloat(i) / 18
        pts.append(CGPoint(x: p.x + sin(a) * (rad - thick), y: p.y - cos(a) * (rad - thick)))
    }
    sPoly(c, pts, col)
}

private func pRollB(_ c: CGContext, at p: CGPoint, rad: CGFloat, spin: CGFloat, body: CGColor,
                    band: CGColor, band2: CGColor) {
    guard rad > 3 else { return }
    sEllipse(c, CGPoint(x: p.x, y: p.y + rad + 16), rad * 0.9, 16, oRGB("#000000", 0.25))
    sEllipse(c, p, rad, rad, body)
    c.saveGState()
    c.addEllipse(in: CGRect(x: p.x - rad, y: CH - p.y - rad, width: rad * 2, height: rad * 2))
    c.clip()
    pXformB(c, p, rot: spin) {
        for i in -2...2 {
            let yy = p.y + CGFloat(i) * rad * 0.42
            sRect(c, CGRect(x: p.x - rad, y: yy - 11, width: rad * 2, height: 22), 0,
                  i % 2 == 0 ? band : band2)
        }
    }
    c.restoreGState()
    pRingB(c, p, rad - 6, 8, aShade(body, 0.6))
    var sp: [CGPoint] = []
    for i in 0...26 {
        let a = spin + CGFloat(i) / 26 * 5.4
        let rr = rad * 0.22 + CGFloat(i) / 26 * rad * 0.6
        sp.append(CGPoint(x: p.x + sin(a) * rr, y: p.y - cos(a) * rr))
    }
    pStrokePtsB(c, sp, 6, oRGB("#FFF6EC", 0.5))
}

private func pHatB(_ c: CGContext, at p: CGPoint, h: CGFloat, col: CGColor, band: CGColor) {
    let hw = h * 0.54
    sPoly(c, [CGPoint(x: p.x - hw, y: p.y), CGPoint(x: p.x, y: p.y - h),
              CGPoint(x: p.x + hw, y: p.y)], col)
    sRect(c, CGRect(x: p.x - hw - 14, y: p.y - 16, width: hw * 2 + 28, height: 24), 12, band)
    sRect(c, CGRect(x: p.x - hw * 0.6, y: p.y - h * 0.58, width: hw * 1.2, height: 15), 7, band)
    var sp: [CGPoint] = []
    for i in 0...20 {
        let a = CGFloat(i) / 20 * 6.0
        sp.append(CGPoint(x: p.x + sin(a) * (3 + CGFloat(i) * 1.5),
                          y: p.y - h - 12 - cos(a) * (3 + CGFloat(i) * 1.2)))
    }
    pStrokePtsB(c, sp, 8, col)
}

func sceneTwoBeatUnroll(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#12203F"), accent = c8(r, "accent", "#0948D8")
    let cloth = oRGB("#123C9C"), white = oRGB("#FFF6EC"), green = oRGB("#0D7A3E")
    let ochre = oRGB("#D89A2B")
    ground(c, deep: deep, accent: accent, f: f, pattern: .chevron)
    headline(c, s8(r, "headline"), f: f)

    let gy: CGFloat = 1250
    sLine(c, CGPoint(x: 40, y: gy), CGPoint(x: 1040, y: gy), 10, oRGB("#FFF6EC", 0.5))

    var rx: CGFloat = 250
    rx += 310 * ease(q(f, 48, 11))
    rx += 300 * easeIO(q(f, 90, 36))
    let payout = min(1, (rx - 250) / 610)
    let rad = 122 * pow(1 - payout, 0.62)
    let settle = 1 + wob(q(f, 162, 26), 0.05, 2)

    if payout > 0.01 {
        pXformB(c, CGPoint(x: 250, y: gy), sy: settle) {
            sRect(c, CGRect(x: 250, y: gy - 240, width: rx - 250, height: 240), 10, cloth)
            for k in 0..<5 {
                let snap = ease(q(f, 126 + k * 7, 15))
                let inset = (1 - snap) * min(150, (rx - 250) * 0.3)
                sRect(c, CGRect(x: 250 + inset, y: gy - 216 + CGFloat(k) * 44 + (1 - snap) * 6,
                                width: max(0, rx - 250 - inset * 2), height: 26), 13,
                      k % 2 == 0 ? white : green)
            }
            sRect(c, CGRect(x: 250, y: gy - 240, width: rx - 250, height: 16), 8, ochre)
        }
    }
    pRollB(c, at: CGPoint(x: rx, y: gy - rad), rad: rad, spin: -(rx - 250) / 74,
           body: cloth, band: white, band2: green)

    let drop = back(q(f, 144, 26), 1.9)
    if drop > 0.01 {
        pHatB(c, at: CGPoint(x: 540, y: 1014 - (1 - drop) * 460), h: 190, col: white, band: green)
    }

    // The two beats, drawn as rings off the point where the palms meet.
    for (i, at) in [48, 90].enumerated() {
        let t = q(f, at, i == 0 ? 22 : 24)
        guard t > 0, t < 1 else { continue }
        c.saveGState()
        c.clip(to: CGRect(x: 0, y: CH - 1370, width: CW, height: 1170))
        pRingB(c, CGPoint(x: 540, y: 700), (i == 0 ? 620 : 380) * ease(t),
               (i == 0 ? 17 : 11) * (1 - t), oRGB("#FFF6EC", (i == 0 ? 1 : 0.5) * (1 - t)))
        c.restoreGState()
    }

    let up = ease(q(f, 30, 18))
    let cy = 1780 - 1080 * up + 900 * ease(q(f, 156, 30))
    var gap: CGFloat = 208
    gap -= 130 * ease(q(f, 42, 6))
    gap += 96 * ease(q(f, 56, 12))
    gap -= 88 * ease(q(f, 84, 6))
    gap += 78 * ease(q(f, 98, 12))
    if up > 0.01 {
        // Clipped to the safe band: the palms rise into frame and lower back out of it.
        c.saveGState()
        c.clip(to: CGRect(x: 0, y: CH - 1660, width: CW, height: 1460))
        pCrescentB(c, at: CGPoint(x: 540 - gap, y: cy), rad: 132, thick: 40, rot: -1.57, col: white)
        pCrescentB(c, at: CGPoint(x: 540 + gap, y: cy), rad: 132, thick: 40, rot: 1.57, col: white)
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 152, rim: oRGB("#0948D8"))
}

// MARK: - 23 · Argentina · mate-hub
//
// Out and back, out and back, with the travelled line never rubbed out. After five trips the
// accumulated path is a five-pointed star, and there is no line anywhere around the rim.

private func pKettleB(_ c: CGContext, at p: CGPoint, tilt: CGFloat, body: CGColor, dark: CGColor) {
    pXformB(c, CGPoint(x: p.x - 40, y: p.y + 78), rot: tilt) {
        sPoly(c, [CGPoint(x: p.x + 54, y: p.y - 22), CGPoint(x: p.x + 150, y: p.y - 76),
                  CGPoint(x: p.x + 174, y: p.y - 44), CGPoint(x: p.x + 88, y: p.y + 20)], body)
        pStrokePtsB(c, [CGPoint(x: p.x - 52, y: p.y - 48), CGPoint(x: p.x, y: p.y - 116),
                        CGPoint(x: p.x + 52, y: p.y - 48)], 15, dark)
        sRect(c, CGRect(x: p.x - 76, y: p.y - 64, width: 152, height: 150), 40, body)
        sRect(c, CGRect(x: p.x - 48, y: p.y - 82, width: 96, height: 30), 14, dark)
        sRect(c, CGRect(x: p.x - 64, y: p.y - 26, width: 128, height: 16), 8, aShade(body, 0.78))
    }
}

private func pGourdB(_ c: CGContext, at p: CGPoint, level: CGFloat, body: CGColor, rim: CGColor,
                     brew: CGColor) {
    sLine(c, CGPoint(x: p.x + 8, y: p.y - 8), CGPoint(x: p.x + 66, y: p.y - 94), 13,
          oRGB("#D8DEE4"))
    sEllipse(c, CGPoint(x: p.x + 68, y: p.y - 98), 15, 15, oRGB("#D8DEE4"))
    sEllipse(c, p, 56, 60, body)
    sEllipse(c, CGPoint(x: p.x, y: p.y + 38), 38, 28, aShade(body, 0.82))
    if level > 0.03 {
        c.saveGState()
        c.addEllipse(in: CGRect(x: p.x - 46, y: CH - p.y - 50, width: 92, height: 100))
        c.clip()
        sRect(c, CGRect(x: p.x - 50, y: p.y + 50 - 100 * level, width: 100, height: 100 * level),
              0, brew)
        c.restoreGState()
    }
    pRingB(c, p, 53, 9, rim)
}

func sceneMateHub(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#469EE2")
    let sky = aTint(accent, 0.4), inkD = oRGB("#0E3350")
    let gold = oRGB("#F2C14E"), green = oRGB("#1E6B34"), grey = oRGB("#94A0AB")
    let white = oRGB("#FFF6EC")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, sky)
    aRays(c, at: CGPoint(x: 540, y: 940), count: 24, radius: 1250, colour: oRGB("#FFFFFF", 0.15),
          spin: CGFloat(f) * 0.0025)
    aHalftone(c, CGRect(x: 0, y: 1240, width: CW, height: 680), colour: oRGB("#2F79B4", 0.4),
              pitch: 30, angle: 0, from: 0.05, to: 0.9)
    headline(c, s8(r, "headline"), f: f, ink: inkD)

    let hub = CGPoint(x: 540, y: 940), rad: CGFloat = 380
    let retire = ease(q(f, 156, 20))
    var seat: [CGPoint] = []
    for h in [CGFloat(0), 2, 4, 7, 10] {
        let a = h / 12 * .pi * 2
        let rr = h == 10 ? rad + 86 * retire : rad
        seat.append(CGPoint(x: hub.x + sin(a) * rr, y: hub.y - cos(a) * rr))
    }

    var gp = CGPoint(x: hub.x + 78, y: hub.y + 14)
    var lvl: CGFloat = 1
    var spoke: [CGFloat] = [0, 0, 0, 0, 0]
    var pourAt = -100
    for (s, len, idx) in [(30, 32, 0), (66, 26, 1), (94, 26, 2), (122, 24, 3), (146, 38, 4)] {
        let oL = Int(CGFloat(len) * 0.38), hL = Int(CGFloat(len) * 0.26)
        let outP = easeIO(q(f, s, oL))
        spoke[idx] = max(spoke[idx], outP)
        guard f >= s else { continue }
        let tt = outP - easeIO(q(f, s + oL + hL, len - oL - hL))
        gp = CGPoint(x: hub.x + (seat[idx].x - hub.x) * tt + 78 * (1 - tt),
                     y: hub.y + (seat[idx].y - hub.y) * tt + 14 * (1 - tt))
        lvl = idx == 4 ? 1 : 1 - ease(q(f, s + oL, hL))
        lvl += ease(q(f, s + len - 6, 12))
        lvl = min(1, max(0, lvl))
        pourAt = s + len - 6
    }

    for i in 0..<5 where spoke[i] > 0.01 {
        pStrokePtsB(c, [hub, CGPoint(x: hub.x + (seat[i].x - hub.x) * spoke[i],
                                     y: hub.y + (seat[i].y - hub.y) * spoke[i])], 17, green)
    }
    let byp = ease(q(f, 182, 16))
    if byp > 0.01 {
        let ca: CGFloat = 10.0 / 12 * .pi * 2 + 0.5
        let ctrl = CGPoint(x: hub.x + sin(ca) * (rad + 300), y: hub.y - cos(ca) * (rad + 300))
        var pts: [CGPoint] = []
        for i in 0...20 { pts.append(pQuadB(hub, ctrl, seat[0], CGFloat(i) / 20 * byp)) }
        pStrokePtsB(c, pts, 17, green)
        gp = pQuadB(hub, ctrl, seat[0], byp)
    }

    for i in 0..<5 {
        let sc = min(1.08, back(q(f, 4 + i * 4, 20), 2.0))
        guard sc > 0.01 else { continue }
        let dim = i == 4 ? retire : 0
        sEllipse(c, seat[i], 100 * sc, 100 * sc, pMixB(white, grey, dim))
        pRingB(c, seat[i], 100 * sc, 9, pMixB(inkD, aShade(grey, 0.8), dim))
        // A seated figure from directly overhead: a head and two shoulders.
        sEllipse(c, seat[i], 34 * sc, 34 * sc, pMixB(aShade(accent, 0.8), grey, dim))
        sEllipse(c, CGPoint(x: seat[i].x, y: seat[i].y + 54 * sc), 52 * sc, 20 * sc,
                 pMixB(aTint(accent, 0.1), grey, dim))
    }

    sEllipse(c, hub, 132, 132, gold)
    pRingB(c, hub, 132, 10, aShade(gold, 0.7))
    pKettleB(c, at: CGPoint(x: hub.x - 34, y: hub.y - 10),
             tilt: -0.5 * pulse(q(f, pourAt, 12)), body: oRGB("#37536B"), dark: oRGB("#22394C"))
    pGourdB(c, at: gp, level: lvl, body: oRGB("#7A5A2E"), rim: oRGB("#C9A45C"), brew: green)

    caption(c, s8(r, "line1"), f: f, at: 152, rim: oRGB("#F2C14E"))
}

// MARK: - 24 · Bahrain · pearl-xray
//
// Nine identical pearls, made transparent by a scan bar and left that way. Eight are rings all the
// way down; the ninth has a bead at its core, and that one is taken out of the tray.

private func pPearlSolidB(_ c: CGContext, at p: CGPoint, rad: CGFloat) {
    sEllipse(c, p, rad, rad, oRGB("#DDE2E9"))
    sEllipse(c, CGPoint(x: p.x, y: p.y - rad * 0.2), rad * 0.94, rad * 0.72, oRGB("#F3F6FA"))
    sEllipse(c, CGPoint(x: p.x - rad * 0.28, y: p.y - rad * 0.34), rad * 0.26, rad * 0.17,
             oRGB("#FFFFFF"))
}

private func pPearlSectionB(_ c: CGContext, at p: CGPoint, rad: CGFloat, fake: Bool) {
    sEllipse(c, p, rad, rad, oRGB("#EDF1F6"))
    if fake {
        pRingB(c, p, rad - 6, 9, oRGB("#9EA9B4"))
        sEllipse(c, p, rad * 0.74, rad * 0.74, oRGB("#6F757D"))
        sEllipse(c, CGPoint(x: p.x - rad * 0.22, y: p.y - rad * 0.22), rad * 0.18, rad * 0.18,
                 oRGB("#7E858D"))
    } else {
        for i in 0..<5 {
            pRingB(c, p, rad - 7 - CGFloat(i) * (rad - 14) / 5, 7, oRGB("#95A3B0"))
        }
        sEllipse(c, p, 7, 7, oRGB("#6F757D"))
    }
}

private func pBoxB(_ c: CGContext, at p: CGPoint, w: CGFloat, h: CGFloat, gate: CGFloat,
                   body: CGColor, red: CGColor) {
    sRect(c, CGRect(x: p.x - w / 2, y: p.y - h, width: w, height: h), 18, body)
    sRect(c, CGRect(x: p.x - w / 2 + 20, y: p.y - h + 40, width: w - 40, height: h - 70), 12,
          aShade(body, 0.66))
    sRect(c, CGRect(x: p.x - w / 2, y: p.y - 30, width: w, height: 30), 10, red)
    sRect(c, CGRect(x: p.x - w / 2, y: p.y - h, width: w, height: 16), 8, aTint(body, 0.16))
    pXformB(c, CGPoint(x: p.x - w / 2 + 8, y: p.y - h + 8), rot: gate * 1.55) {
        sRect(c, CGRect(x: p.x - w / 2 + 8, y: p.y - h - 16, width: w - 8, height: 24), 12, red)
    }
}

func scenePearlXray(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = oRGB("#2B2F36"), red = c8(r, "accent", "#E51D29"), cyan = oRGB("#3FD8E8")
    ground(c, deep: deep, accent: red, f: f, pattern: .grid)
    headline(c, s8(r, "headline"), f: f)

    let cols: [CGFloat] = [250, 470, 690], rows: [CGFloat] = [800, 950, 1100]
    let pr: CGFloat = 68
    let barY = 706 + 480 * easeIO(q(f, 30, 50))
    let refill = ease(q(f, 174, 22))
    let tilt = -0.075 * (ease(q(f, 136, 18)) - ease(q(f, 180, 16)))

    let arrive = ease(q(f, 118, 20))
    if arrive > 0.01 {
        c.saveGState(); c.setAlpha(arrive)
        sPoly(c, [CGPoint(x: 812, y: 980), CGPoint(x: 872, y: 980), CGPoint(x: 978, y: 1192),
                  CGPoint(x: 912, y: 1192)], oRGB("#4A515C"))
        sLine(c, CGPoint(x: 826, y: 984), CGPoint(x: 928, y: 1190), 10, red)
        sLine(c, CGPoint(x: 872, y: 980), CGPoint(x: 978, y: 1192), 7, oRGB("#5E6672"))
        pBoxB(c, at: CGPoint(x: 894, y: 1352), w: 240, h: 168, gate: ease(q(f, 170, 18)),
              body: oRGB("#3A4049"), red: red)
        c.restoreGState()
    }

    pXformB(c, CGPoint(x: 806, y: 1170), rot: tilt) {
        sPoly(c, [CGPoint(x: 110, y: 690), CGPoint(x: 840, y: 690), CGPoint(x: 806, y: 1170),
                  CGPoint(x: 144, y: 1170)], oRGB("#474D57"))
        sPoly(c, [CGPoint(x: 142, y: 720), CGPoint(x: 808, y: 720), CGPoint(x: 778, y: 1142),
                  CGPoint(x: 172, y: 1142)], oRGB("#31373F"))
        sRect(c, CGRect(x: 110, y: 690, width: 730, height: 18), 9, oRGB("#5E6672"))
        for i in 0..<9 {
            guard !(i == 7 && f >= 124) else { continue }
            let p = CGPoint(x: cols[i % 3], y: rows[i / 3])
            pPearlSolidB(c, at: p, rad: pr)
            let top = p.y - pr - 3
            let h = min(pr * 2 + 6, max(0, barY - top)) * (1 - refill)
            guard h > 1 else { continue }
            c.saveGState()
            c.clip(to: CGRect(x: p.x - pr - 3, y: CH - top - h, width: pr * 2 + 6, height: h))
            pPearlSectionB(c, at: p, rad: pr, fake: i == 7)
            c.restoreGState()
        }
    }

    if f > 24 && f < 152 {
        let a = min(1, q(f, 24, 8)) * (1 - ease(q(f, 138, 12)))
        c.saveGState(); c.setAlpha(a)
        sRect(c, CGRect(x: 120, y: barY - 6, width: 710, height: 12), 6, cyan)
        sRect(c, CGRect(x: 120, y: barY - 30, width: 710, height: 48), 7, oRGB("#3FD8E8", 0.16))
        sEllipse(c, CGPoint(x: 120, y: barY), 17, 17, cyan)
        sEllipse(c, CGPoint(x: 830, y: barY), 17, 17, cyan)
        c.restoreGState()
    }

    let odd = CGPoint(x: cols[1], y: rows[2])
    let ringP = ease(q(f, 108, 18))
    if ringP > 0.01 && f < 126 {
        pRingB(c, odd, 190 - 104 * ringP, 13, oRGB("#E51D29", min(1, ringP * 1.6)))
    }
    if f >= 124 {
        let lift = easeIO(q(f, 124, 18))
        let toChute = easeIO(q(f, 142, 14))
        let slide = easeIO(q(f, 156, 22))
        var p = CGPoint(x: odd.x, y: odd.y - 190 * lift)
        p = CGPoint(x: p.x + (838 - p.x) * toChute, y: p.y + (996 - p.y) * toChute)
        p = CGPoint(x: p.x + (894 - p.x) * slide, y: p.y + (1290 - p.y) * slide)
        let sc = 1 - 0.3 * slide
        c.saveGState()
        if slide > 0.7 { c.clip(to: CGRect(x: 0, y: CH - 1196, width: CW, height: 1196)) }
        pPearlSolidB(c, at: p, rad: pr * sc)
        pRingB(c, p, pr * sc + 14, 11, oRGB("#E51D29", 1 - slide * 0.4))
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 152, rim: red)
}

// Set 9, batch E: ids 61-70.
//
// Spain, Oman, Haiti, Mauritius, Romania, Venezuela, Afghanistan, Micronesia, Malta, Nicaragua.
// Ten one-off scenes, each built so the motion is the fact: a linkage that slips one tooth and
// never closes again, a hinge that ends in one point of contact, an interlock that gives zero
// motion until the last tooth seats, a body free everywhere except its feet, a rank that loses its
// alignment board by board, threads that tear out the instant the phone goes away, a needle that
// inverts while the object does not move, a stone that never moves at all, a queue reordered by
// the one at the back, and a map that has its labels deleted.
//
// Everything here is local to this file. Shared furniture comes from reels8/core.swift,
// artkit.swift, scenes.swift, ollie.swift and flags.swift and is never edited.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Local helpers (suffix E, so no other batch can clash)

/// Linear blend between two sRGB colours.
private func mixE(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let x = min(1, max(0, t))
    guard let ca = a.components, let cb = b.components, ca.count >= 3, cb.count >= 3 else { return b }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * x, green: ca[1] + (cb[1] - ca[1]) * x,
                   blue: ca[2] + (cb[2] - ca[2]) * x, alpha: a.alpha + (b.alpha - a.alpha) * x)
}

/// Clip to a y-DOWN rect.
private func lClipE(_ c: CGContext, _ r: CGRect) {
    c.addRect(CGRect(x: r.minX, y: CH - r.maxY, width: r.width, height: r.height)); c.clip()
}

/// A y-DOWN polygon as a path, for clipping and stickers.
private func lPathE(_ pts: [CGPoint]) -> CGPath {
    let p = CGMutablePath()
    guard let first = pts.first else { return p }
    p.move(to: CGPoint(x: first.x, y: CH - first.y))
    for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.x, y: CH - q.y)) }
    p.closeSubpath()
    return p
}

/// Dashed straight line, y-DOWN, drawn from a to b up to `prog` of its length.
private func lDashE(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor,
                    seg: CGFloat = 20, gap: CGFloat = 15, prog: CGFloat = 1) {
    let dx = b.x - a.x, dy = b.y - a.y
    let full = sqrt(dx * dx + dy * dy)
    guard full > 1 else { return }
    let len = full * min(1, max(0, prog))
    let ux = dx / full, uy = dy / full
    var t: CGFloat = 0
    while t < len {
        let e = min(len, t + seg)
        sLine(c, CGPoint(x: a.x + ux * t, y: a.y + uy * t),
              CGPoint(x: a.x + ux * e, y: a.y + uy * e), w, col)
        t += seg + gap
    }
}

/// Stroked arc. `a0`/`a1` are radians measured CLOCKWISE from twelve o'clock, y-DOWN centre.
private func lArcE(_ c: CGContext, at p: CGPoint, r: CGFloat, from a0: CGFloat, to a1: CGFloat,
                   w: CGFloat, _ col: CGColor, cap: CGLineCap = .round) {
    guard abs(a1 - a0) > 0.0008, r > 0.5 else { return }
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(cap)
    c.addArc(center: CGPoint(x: p.x, y: CH - p.y), radius: r,
             startAngle: .pi / 2 - a0, endAngle: .pi / 2 - a1, clockwise: a1 > a0)
    c.strokePath()
    c.restoreGState()
}

/// The point at clockwise-from-up angle `a` on a circle, y-DOWN.
private func lPolE(_ p: CGPoint, _ r: CGFloat, _ a: CGFloat) -> CGPoint {
    CGPoint(x: p.x + sin(a) * r, y: p.y - cos(a) * r)
}

// Local-space drawing, for use INSIDE an already translated / rotated context. These do NOT flip
// y: author the prop in y-UP local units, positive y is up.
private func lEllE(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat,
                   _ col: CGColor) {
    c.setFillColor(col)
    c.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
}

private func lRectE(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                    _ rad: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(roundedRect: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h),
                     cornerWidth: rad, cornerHeight: rad, transform: nil))
    c.fillPath()
}

private func lPolyE(_ c: CGContext, _ pts: [CGPoint], _ col: CGColor) {
    guard let first = pts.first else { return }
    c.setFillColor(col)
    c.move(to: first)
    for q in pts.dropFirst() { c.addLine(to: q) }
    c.closePath(); c.fillPath()
}

private func lLineE(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor) {
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round)
    c.move(to: a); c.addLine(to: b); c.strokePath()
}

// MARK: - 61 Spain — slipped-tooth

/// A horizontal hour scale with ticks and numerals, drawing in left to right.
private func pScaleRuleE(_ c: CGContext, y: CGFloat, x0: CGFloat, x1: CGFloat, prog: CGFloat,
                         col: CGColor, below: Bool) {
    let w = (x1 - x0) * min(1, max(0, prog))
    guard w > 3 else { return }
    sRect(c, CGRect(x: x0, y: y - 8, width: w, height: 16), 8, col)
    for h in 6...22 {
        let x = x0 + (x1 - x0) * CGFloat(h - 6) / 16
        guard x <= x0 + w + 1 else { continue }
        let major = h % 2 == 0
        let d: CGFloat = major ? 36 : 22
        let a = CGPoint(x: x, y: below ? y + 8 : y - 8)
        sLine(c, a, CGPoint(x: x, y: below ? y + d : y - d), major ? 8 : 5, col)
        if major {
            sText(c, "\(h)", sFont(28, .heavy), col, cx: x,
                  top: below ? y + d + 6 : y - d - 40, width: 110)
        }
    }
}

private func pSunEmblemE(_ c: CGContext, at p: CGPoint, r: CGFloat, col: CGColor) {
    for i in 0..<12 {
        let a = CGFloat(i) / 12 * .pi * 2
        sLine(c, CGPoint(x: p.x + cos(a) * (r + 16), y: p.y + sin(a) * (r + 16)),
              CGPoint(x: p.x + cos(a) * (r + 40), y: p.y + sin(a) * (r + 40)), 9, col)
    }
    sEllipse(c, p, r, r, col)
    sEllipse(c, p, r - 12, r - 12, aTint(col, 0.35))
}

private func pMealChipE(_ c: CGContext, at p: CGPoint, label: String, lit: CGFloat,
                        bone: CGColor, ink: CGColor, hot: CGColor) {
    let box = CGRect(x: p.x - 118, y: p.y - 46, width: 236, height: 92)
    sRect(c, box.insetBy(dx: -7, dy: -7), 26, mixE(oRGB("#0B0803", 0.55), hot, lit))
    sRect(c, box, 20, bone)
    sEllipse(c, CGPoint(x: box.minX + 44, y: p.y + 2), 26, 26, ink)
    sEllipse(c, CGPoint(x: box.minX + 44, y: p.y + 2), 14, 14, bone)
    sLine(c, CGPoint(x: box.minX + 84, y: p.y - 22), CGPoint(x: box.minX + 84, y: p.y + 24), 6, ink)
    sLine(c, CGPoint(x: box.minX + 75, y: p.y - 22), CGPoint(x: box.minX + 75, y: p.y - 4), 5, ink)
    sLine(c, CGPoint(x: box.minX + 93, y: p.y - 22), CGPoint(x: box.minX + 93, y: p.y - 4), 5, ink)
    sText(c, label, sFont(36, .heavy), ink, cx: box.minX + 166, top: p.y - 24, width: 150)
}

func sceneSlippedTooth(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D350F"), accent = c8(r, "accent", "#DDBD2C")
    ground(c, deep: deep, accent: accent, f: f, pattern: .grid)
    headline(c, s8(r, "headline"), f: f)

    let x0: CGFloat = 130, x1: CGFloat = 990, pitch = (x1 - x0) / 16
    func hx(_ h: CGFloat) -> CGFloat { x0 + pitch * (h - 6) }
    let solarY: CGFloat = 790, clockY: CGFloat = 1146
    let gold = oRGB("#F2CB4E"), bone = oRGB("#F7EDD6"), charcoal = oRGB("#221708")
    let hot = oRGB("#E8451F")

    // Solar hour: the one driver. It rests, travels a third, holds for the jolt, then runs on.
    let solar: CGFloat
    if f < 34 { solar = 6 }
    else if f < 54 { solar = 6 + 5.3 * easeIO(q(f, 34, 20)) }
    else if f < 72 { solar = 11.3 }
    else { solar = 11.3 + 9.9 * easeIO(q(f, 72, 116)) }
    let slip = f < 54 ? 0 : back(q(f, 54, 14), 2.6)     // one whole hour, with a hard jolt

    // Daylight band behind the solar rule.
    let dl = ease(q(f, 8, 22))
    sRect(c, CGRect(x: hx(7), y: 676, width: (hx(21) - hx(7)) * dl, height: 150), 24,
          oRGB("#F6D98A", 0.30))
    sRect(c, CGRect(x: hx(7), y: 676, width: (hx(21) - hx(7)) * dl, height: 10), 5,
          oRGB("#F6D98A", 0.5))
    pSunEmblemE(c, at: CGPoint(x: 962, y: 570), r: 44, col: gold)

    // Ladder linkage: seventeen rungs, sheared sideways by exactly one rung.
    for h in 6...22 {
        let a = ease(q(f, 10 + h - 6, 14))
        guard a > 0.01 else { continue }
        let tx = hx(CGFloat(h)), bx = hx(CGFloat(h)) + slip * pitch
        sLine(c, CGPoint(x: tx, y: solarY + 18), CGPoint(x: bx, y: clockY - 18), 7,
              bone.copy(alpha: 0.34 * a)!)
    }

    // The offset wedge: opens on the jolt and never narrows again.
    if slip > 0.01 {
        let sx = hx(solar), cx = hx(solar + slip)
        sPoly(c, [CGPoint(x: sx, y: solarY + 14), CGPoint(x: sx, y: clockY - 14),
                  CGPoint(x: cx, y: clockY - 14)], hot.copy(alpha: 0.82)!)
    }

    // Solar scale: rule, gnomon, hard-edged shadow bar, travelling marker.
    pScaleRuleE(c, y: solarY, x0: x0, x1: x1, prog: ease(q(f, 2, 20)), col: gold, below: false)
    let tip = hx(solar)
    sRect(c, CGRect(x: 140, y: solarY + 12, width: max(0, tip - 140), height: 24), 4, charcoal)
    sRect(c, CGRect(x: 128, y: solarY - 104, width: 26, height: 104), 6, bone)
    sEllipse(c, CGPoint(x: 141, y: solarY - 104), 16, 16, gold)
    sPoly(c, [CGPoint(x: tip, y: solarY + 2), CGPoint(x: tip - 32, y: solarY + 66),
              CGPoint(x: tip + 32, y: solarY + 66)], bone)
    sPoly(c, [CGPoint(x: tip, y: solarY + 18), CGPoint(x: tip - 18, y: solarY + 54),
              CGPoint(x: tip + 18, y: solarY + 54)], charcoal)

    // Clock scale: rule and its own travelling marker.
    pScaleRuleE(c, y: clockY, x0: x0, x1: x1, prog: ease(q(f, 6, 20)), col: gold, below: true)
    let cm = hx(solar + slip)
    sPoly(c, [CGPoint(x: cm, y: clockY - 2), CGPoint(x: cm - 32, y: clockY - 66),
              CGPoint(x: cm + 32, y: clockY - 66)], bone)
    sPoly(c, [CGPoint(x: cm, y: clockY - 18), CGPoint(x: cm - 18, y: clockY - 54),
              CGPoint(x: cm + 18, y: clockY - 54)], slip > 0.4 ? hot : charcoal)

    // The 1940 lever: throws down and stays down.
    let th = -1.15 + 1.28 * back(q(f, 54, 16), 1.7)
    let lp = CGPoint(x: 168, y: 1276)
    sLine(c, lp, CGPoint(x: lp.x + cos(th) * 160, y: lp.y + sin(th) * 160), 22, bone)
    sEllipse(c, CGPoint(x: lp.x + cos(th) * 160, y: lp.y + sin(th) * 160), 27, 27, hot)
    sEllipse(c, lp, 30, 30, gold)
    sEllipse(c, lp, 12, 12, charcoal)
    let lb = CGRect(x: 214, y: 1326, width: 158, height: 66)
    sRect(c, lb, 16, bone)
    sText(c, "1940", sFont(40, .heavy), charcoal, cx: lb.midX, top: lb.minY + 11, width: lb.width)

    // Meal chips, pinned to the clock scale, dropping plumb lines up to the solar hour.
    let chips: [(CGFloat, CGFloat, String, Int)] = [(14, 13, "14:00", 108), (21.5, 20.5, "21:30", 130)]
    for (ch, sh, label, at) in chips {
        let p = back(q(f, at, 18), 2.0)
        guard p > 0.02 else { continue }
        let cxp = CGPoint(x: min(hx(ch), 918), y: 1266 - 40 * (1 - p))
        let lit = ch > 20 ? ease(q(f, 158, 16)) * (0.5 + 0.5 * pulse(q(f, 158, 40))) : 0
        lDashE(c, CGPoint(x: cxp.x, y: cxp.y - 46), CGPoint(x: hx(sh), y: solarY + 44), 6,
               bone.copy(alpha: 0.85)!, prog: ease(q(f, at + 10, 16)))
        if f > at + 22 { sEllipse(c, CGPoint(x: hx(sh), y: solarY + 40), 12, 12, bone) }
        pMealChipE(c, at: cxp, label: label, lit: lit, bone: bone, ink: charcoal, hot: hot)
    }

    caption(c, s8(r, "line1"), f: f, at: 118)
}

// MARK: - 62 Oman — nose-tap

/// A faceless profile: dome head with one nose bump, on a column body, hinged at the feet.
/// `lean` is radians; positive tips the figure to its left (screen left).
private func pProfileE(_ c: CGContext, feet: CGPoint, s: CGFloat, lean: CGFloat, faceRight: Bool,
                       body: CGColor) {
    c.saveGState()
    c.translateBy(x: feet.x, y: CH - feet.y)
    c.rotate(by: lean)
    c.scaleBy(x: faceRight ? s : -s, y: s)
    // A bone rim, so a dark profile never disappears into a warm ground.
    for pass in 0..<2 {
        let col = pass == 0 ? oRGB("#FFF3DC") : body
        let g: CGFloat = pass == 0 ? 13 : 0
        lEllE(c, 4, 12, 70 + g, 21 + g, col)                       // foot lozenge
        lRectE(c, -22, 100, 52 + g * 2, 190 + g, 26, col)          // back leg
        lRectE(c, 26, 100, 52 + g * 2, 190 + g, 26, col)           // front leg
        lRectE(c, 0, 270, 170 + g * 2, 200 + g * 2, 56, col)       // torso
        lRectE(c, 0, 344, 122 + g * 2, 76 + g * 2, 34, col)        // shoulders
        lEllE(c, 0, 412, 100 + g, 102 + g, col)                    // dome head
        lPolyE(c, [CGPoint(x: 66, y: 434 + g), CGPoint(x: 140 + g, y: 412),
                   CGPoint(x: 66, y: 390 - g)], col)               // nose bump
    }
    lRectE(c, -40, 470, 150, 50, 24, aShade(body, 0.72))   // head band
    lRectE(c, 0, 186, 178, 28, 14, aShade(body, 0.74))     // waist sash
    c.restoreGState()
}

private func pPalmE(_ c: CGContext, x: CGFloat, base: CGFloat, h: CGFloat, sway: CGFloat,
                    col: CGColor) {
    let top = CGPoint(x: x + sway * 16, y: base - h)
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(16); c.setLineCap(.round)
    c.move(to: CGPoint(x: x, y: CH - base))
    c.addQuadCurve(to: CGPoint(x: top.x, y: CH - top.y),
                   control: CGPoint(x: x - 30 + sway * 8, y: CH - (base - h * 0.55)))
    c.strokePath()
    for i in 0..<7 {
        let a = -CGFloat.pi * 0.96 + CGFloat(i) / 6 * .pi * 0.92
        let len: CGFloat = 92 + sRnd(i * 3) * 40
        let tp = CGPoint(x: top.x + cos(a) * len, y: top.y + sin(a) * len * 0.6 + 24)
        c.setLineWidth(12)
        c.move(to: CGPoint(x: top.x, y: CH - top.y))
        c.addQuadCurve(to: CGPoint(x: tp.x, y: CH - tp.y),
                       control: CGPoint(x: (top.x + tp.x) / 2 + sway * 10,
                                        y: CH - (min(top.y, tp.y) - 40)))
        c.strokePath()
    }
    c.restoreGState()
}

func sceneNoseTap(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D1D0F")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, deep)
    aRays(c, at: CGPoint(x: 540, y: 980), count: 24, radius: 1500, colour: oRGB("#FFFFFF", 0.05),
          spin: CGFloat(f) * 0.003)

    // Contact count warms the sand a step at a time.
    let taps = [60, 84, 96, 180].filter { f >= $0 }.count
    let sand = mixE(oRGB("#D79A5E"), oRGB("#F6C888"), CGFloat(taps) / 4)
    let dune = mixE(oRGB("#E9B87F"), oRGB("#FFE7B6"), CGFloat(taps) / 4)
    sRect(c, CGRect(x: 0, y: 880, width: CW, height: CH - 880), 0, dune)
    c.saveGState()
    c.setFillColor(sand)
    c.move(to: CGPoint(x: 0, y: CH - 1120))
    for i in 0...12 {
        let x = CGFloat(i) / 12 * CW
        c.addLine(to: CGPoint(x: x, y: CH - (1040 + sin(CGFloat(i) * 0.9 + 1) * 34)))
    }
    c.addLine(to: CGPoint(x: CW, y: 0)); c.addLine(to: CGPoint(x: 0, y: 0))
    c.closePath(); c.fillPath()
    c.restoreGState()
    aHalftone(c, CGRect(x: 0, y: 1440, width: CW, height: 480),
              colour: aShade(sand, 0.8).copy(alpha: 0.6)!, pitch: 28, angle: 0, from: 0.1, to: 1.0)
    sLine(c, CGPoint(x: 0, y: 1430), CGPoint(x: CW, y: 1430), 8, aShade(sand, 0.76))
    // Foreground ripples and pebbles, so the near sand is never a blank field.
    for i in 0..<16 {
        let ry = 1470 + CGFloat(i / 4) * 62
        let rx = 40 + sRnd(i * 13) * 900
        sLine(c, CGPoint(x: rx, y: ry + sRnd(i * 5) * 18),
              CGPoint(x: rx + 120 + sRnd(i * 7) * 130, y: ry + sRnd(i * 5) * 18), 7,
              aShade(sand, 0.84).copy(alpha: 0.7)!)
    }
    for i in 0..<7 {
        let px = 70 + sRnd(i * 23) * 940, py = 1480 + sRnd(i * 31) * 190
        sEllipse(c, CGPoint(x: px, y: py), 15 + sRnd(i * 3) * 12, 10 + sRnd(i * 9) * 7,
                 aShade(sand, 0.7))
    }

    let sway = sin(CGFloat(f) * 0.06)
    pPalmE(c, x: 116, base: 1090, h: 400, sway: sway, col: oRGB("#20361F"))
    pPalmE(c, x: 972, base: 1074, h: 350, sway: -sway, col: oRGB("#1B2E1B"))

    headline(c, s8(r, "headline"), f: f)

    // Ollie's hinge, and the friend's mirror of it.
    var oLean: CGFloat = sin(CGFloat(f) * 0.07) * 0.006
    if f >= 34 && f < 60 { oLean = 0.14 * ease(q(f, 34, 26)) }
    else if f >= 60 && f < 72 { oLean = 0.14 - 0.0525 * ease(q(f, 60, 12)) }
    else if f >= 72 && f < 84 { oLean = 0.0875 + 0.0525 * ease(q(f, 72, 12)) }
    else if f >= 84 && f < 93 { oLean = 0.14 - 0.035 * ease(q(f, 84, 9)) }
    else if f >= 93 && f < 102 { oLean = 0.105 + 0.035 * ease(q(f, 93, 9)) }
    else if f >= 102 && f < 126 { oLean = 0.14 * (1 - ease(q(f, 102, 24))) }
    else if f >= 126 && f < 141 { oLean = -0.055 * ease(q(f, 126, 15)) }
    else if f >= 141 && f < 158 { oLean = -0.055 * (1 - ease(q(f, 141, 10))) + wob(q(f, 141, 17), 0.03, 3) }
    else if f >= 158 && f < 166 { oLean = wob(q(f, 158, 12), 0.012, 3) }
    else { oLean = -0.14 * ease(q(f, 166, 14)) }

    // Friend: same hinge, mirrored, then away and out of frame.
    if f < 132 {
        var aLean = -oLean
        var ax: CGFloat = 238
        if f >= 102 {
            let g = ease(q(f, 102, 26))
            aLean = 0.30 * g
            ax = 238 - 520 * g
        }
        c.saveGState(); c.setAlpha(1 - ease(q(f, 118, 14)))
        pProfileE(c, feet: CGPoint(x: ax, y: 1430), s: 1.0, lean: aLean, faceRight: true,
                  body: oRGB("#1B4034"))
        c.restoreGState()
    }

    // The stranger walks in and waits at a deliberately wide gap, then hinges in first.
    if f >= 104 {
        let inP = easeIO(q(f, 104, 26))
        let sx = 1310 - 328 * inP
        var sLean: CGFloat = 0
        if f >= 156 { sLean = 0.14 * back(q(f, 156, 18), 1.4) }
        pProfileE(c, feet: CGPoint(x: sx, y: 1430), s: 1.0, lean: sLean, faceRight: false,
                  body: oRGB("#12251E"))
    }

    ollie(c, feet: CGPoint(x: 610, y: 1430), scale: 1.3,
          expr: f >= 178 ? .delighted : (f >= 126 && f < 158 ? .worried : .happy),
          pose: .idle, lean: oLean, blink: blinkOf(f), rim: RIM_D, canvasHeight: CH)

    // The lean he was about to make: authored, greyed out, retracted.
    if f >= 126 && f < 158 {
        let g = f < 141 ? ease(q(f, 126, 15)) : 1 - ease(q(f, 141, 12))
        let hub = CGPoint(x: 610, y: 1000)
        for i in 0...9 {
            let t = CGFloat(i) / 9
            guard t <= g else { break }
            let a = 0.24 + t * 0.62
            sEllipse(c, lPolE(hub, 92, a), 7, 7, oRGB("#B9C2C6", 0.7 * g))
        }
        if g > 0.7 {
            let tp = lPolE(hub, 92, 0.86)
            sPoly(c, [CGPoint(x: tp.x + 16, y: tp.y + 4), CGPoint(x: tp.x - 12, y: tp.y - 12),
                      CGPoint(x: tp.x - 4, y: tp.y + 20)], oRGB("#B9C2C6", 0.7 * g))
        }
    }

    // Contact rings: warm, full, and smaller each time the amplitude decays.
    let rings: [(Int, CGFloat)] = [(60, 1.0), (84, 0.72), (96, 0.5), (180, 1.2)]
    for (at, k) in rings {
        let p = q(f, at, 34)
        guard p > 0, p < 1 else { continue }
        let cp = at == 180 ? CGPoint(x: 786, y: 1042) : CGPoint(x: 434, y: 1042)
        for j in 0..<2 {
            let pj = p - CGFloat(j) * 0.18
            guard pj > 0 else { continue }
            lArcE(c, at: cp, r: 30 + 190 * k * ease(pj), from: 0, to: .pi * 2, w: 12 * (1 - pj),
                  oRGB("#FFF0CC", (1 - pj) * 0.85 * k))
        }
    }

    caption(c, s8(r, "line1"), f: f, at: 120)
}

// MARK: - 63 Haiti — greeting-teeth

private func pToothRingE(_ c: CGContext, at p: CGPoint, r: CGFloat, rot: CGFloat, seated: Int,
                         face: CGColor, tooth: CGColor) {
    sEllipse(c, p, r, r, aShade(face, 0.72))
    sEllipse(c, p, r - 30, r - 30, face)
    sEllipse(c, p, r - 104, r - 104, aShade(face, 0.58))
    sEllipse(c, p, r - 128, r - 128, face)
    for i in 0..<5 {
        let a = rot + CGFloat(i) / 5 * .pi * 2
        let np = lPolE(p, r - 16, a)
        c.saveGState()
        c.translateBy(x: np.x, y: CH - np.y); c.rotate(by: -a)
        c.setFillColor(aShade(face, 0.42))
        c.fill(CGRect(x: -32, y: -34, width: 64, height: 68))
        if i < seated {
            c.setFillColor(tooth)
            c.addPath(CGPath(roundedRect: CGRect(x: -25, y: -30, width: 50, height: 60),
                             cornerWidth: 8, cornerHeight: 8, transform: nil))
            c.fillPath()
        }
        c.restoreGState()
    }
    for i in 0..<24 {
        let a = rot + CGFloat(i) / 24 * .pi * 2
        sLine(c, lPolE(p, r - 34, a), lPolE(p, r - 46, a), 6, aShade(face, 0.5))
    }
}

private func pPersonDiscE(_ c: CGContext, at p: CGPoint, r: CGFloat, rot: CGFloat,
                          body: CGColor, tooth: CGColor, ink: CGColor) {
    sEllipse(c, CGPoint(x: p.x, y: p.y + r * 1.02), r * 0.86, r * 0.15, oRGB("#000000", 0.16))
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: -rot)
    lEllE(c, 0, 0, r, r, body)
    lPolyE(c, [CGPoint(x: -22, y: r - 4), CGPoint(x: -16, y: r + 30),
               CGPoint(x: 16, y: r + 30), CGPoint(x: 22, y: r - 4)], tooth)
    c.restoreGState()
    sEllipse(c, CGPoint(x: p.x, y: p.y - r * 0.2), r * 0.32, r * 0.32, ink)
    sRect(c, CGRect(x: p.x - r * 0.42, y: p.y + r * 0.16, width: r * 0.84, height: r * 0.52),
          r * 0.2, ink)
}

private func pBucketE(_ c: CGContext, at p: CGPoint, w: CGFloat, fill: CGFloat, col: CGColor,
                      water: CGColor) {
    let h = w * 1.05
    sPoly(c, [CGPoint(x: p.x - w / 2, y: p.y - h), CGPoint(x: p.x + w / 2, y: p.y - h),
              CGPoint(x: p.x + w * 0.36, y: p.y), CGPoint(x: p.x - w * 0.36, y: p.y)], col)
    if fill > 0.02 {
        let fh = h * 0.82 * min(1, fill)
        sPoly(c, [CGPoint(x: p.x - w * 0.36 - (w * 0.14) * fill, y: p.y - fh),
                  CGPoint(x: p.x + w * 0.36 + (w * 0.14) * fill, y: p.y - fh),
                  CGPoint(x: p.x + w * 0.34, y: p.y - 4), CGPoint(x: p.x - w * 0.34, y: p.y - 4)],
              water)
    }
    sRect(c, CGRect(x: p.x - w / 2 - 4, y: p.y - h - 12, width: w + 8, height: 16), 8,
          aShade(col, 0.72))
}

func sceneGreetingTeeth(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#DD2C46")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#5E3A12"))
    aRays(c, at: CGPoint(x: 700, y: 1000), count: 22, radius: 1500, colour: oRGB("#FFFFFF", 0.05),
          spin: CGFloat(f) * 0.0025)
    sRect(c, CGRect(x: 0, y: 1420, width: CW, height: CH - 1420), 0, oRGB("#8A5A20"))
    sRect(c, CGRect(x: 0, y: 1560, width: CW, height: CH - 1560), 0, oRGB("#7A4C18"))
    aHalftone(c, CGRect(x: 0, y: 1100, width: CW, height: 340), colour: oRGB("#C98A33", 0.5),
              pitch: 30, angle: 0, from: 0.05, to: 1.0)
    aHalftone(c, CGRect(x: 0, y: 1440, width: CW, height: 480), colour: oRGB("#5C370E", 0.55),
              pitch: 26, angle: 0, from: 0.1, to: 1.0)
    sLine(c, CGPoint(x: 0, y: 1420), CGPoint(x: CW, y: 1420), 9, oRGB("#4A2C0C"))
    // Yard floor: stones and dry tufts, so the near ground is never a blank field.
    for i in 0..<11 {
        let px = 40 + sRnd(i * 19) * 990, py = 1460 + sRnd(i * 29) * 250
        sEllipse(c, CGPoint(x: px, y: py), 14 + sRnd(i * 5) * 16, 9 + sRnd(i * 11) * 9,
                 oRGB("#6A4110"))
    }
    for i in 0..<8 {
        let px = 60 + sRnd(i * 37) * 960, py = 1500 + sRnd(i * 41) * 220
        for j in 0..<3 {
            sLine(c, CGPoint(x: px + CGFloat(j) * 12 - 12, y: py),
                  CGPoint(x: px + CGFloat(j) * 20 - 26, y: py - 34), 6, oRGB("#5E6B24"))
        }
    }

    headline(c, s8(r, "headline"), f: f)

    let cobalt = oRGB("#1B49C4"), bone = oRGB("#F4EDDF"), cyan = oRGB("#3FD6E8")
    let ink = oRGB("#141018")

    // Five greetings, each seating one tooth and advancing the ring one notch.
    let greet = [72, 84, 96, 108, 120]
    var seated = 0
    var ringRot: CGFloat = 0
    for (i, g) in greet.enumerated() {
        let p = back(q(f, g + 6, 10), 2.0)
        if f >= g + 6 { seated = i + 1 }
        ringRot += (.pi * 2 / 5) * min(1.05, p)
    }
    let freed = ease(q(f, 132, 24))
    ringRot += freed * .pi * 2 * 0.55

    pToothRingE(c, at: CGPoint(x: 760, y: 1060), r: 212, rot: ringRot, seated: seated,
                face: cobalt, tooth: bone)

    // Standpipe, spout, crank.
    let waterP = ease(q(f, 158, 26))
    sRect(c, CGRect(x: 722, y: 812, width: 78, height: 612), 16, oRGB("#0E2A6E"))
    sRect(c, CGRect(x: 732, y: 812, width: 58, height: 612), 12, oRGB("#DCE6F2"))
    if waterP > 0.01 {
        sRect(c, CGRect(x: 740, y: 1414 - 594 * waterP, width: 42, height: 594 * waterP), 10, cyan)
    }
    sRect(c, CGRect(x: 700, y: 790, width: 122, height: 40), 14, oRGB("#0E2A6E"))
    sRect(c, CGRect(x: 786, y: 872, width: 96, height: 46), 14, oRGB("#DCE6F2"))
    sRect(c, CGRect(x: 786, y: 872, width: 96, height: 12), 6, oRGB("#0E2A6E"))
    sRect(c, CGRect(x: 848, y: 900, width: 40, height: 62), 12, oRGB("#DCE6F2"))
    sRect(c, CGRect(x: 848, y: 946, width: 40, height: 18), 8, oRGB("#0E2A6E"))

    var crank: CGFloat = -1.35
    if f < 132 {
        for k in 0..<3 {
            let s = 30 + k * 14
            if f >= s && f < s + 14 { crank += 0.34 * pulse(q(f, s, 14)) }
        }
    } else {
        crank = -1.35 + .pi * 2 * ease(q(f, 132, 24))
    }
    let hub = CGPoint(x: 760, y: 860)
    sLine(c, hub, CGPoint(x: hub.x + cos(crank) * 210, y: hub.y + sin(crank) * 210), 20, bone)
    sEllipse(c, CGPoint(x: hub.x + cos(crank) * 210, y: hub.y + sin(crank) * 210), 26, 26, accent)
    sEllipse(c, hub, 28, 28, bone)

    // Five waiting people, each with a bucket at the foot.
    let dx: [CGFloat] = [124, 268, 412, 556, 700]
    for (i, x) in dx.enumerated() {
        let inP = back(q(f, 4 + i * 3, 18), 1.8)
        guard inP > 0.02 else { continue }
        let turn = f >= greet[i] ? ease(q(f, greet[i], 12)) * (.pi * 2 / 5) : 0
        c.saveGState()
        c.translateBy(x: x, y: CH - 1252); c.scaleBy(x: inP, y: inP)
        c.translateBy(x: -x, y: -(CH - 1252))
        pPersonDiscE(c, at: CGPoint(x: x, y: 1252), r: 88, rot: turn,
                     body: i % 2 == 0 ? bone : accent, tooth: i % 2 == 0 ? cobalt : bone, ink: ink)
        c.restoreGState()
    }
    // Buckets last, so no neighbour's disc buries them.
    for (i, x) in dx.enumerated() {
        guard f >= 4 + i * 3 else { continue }
        pBucketE(c, at: CGPoint(x: x + 76, y: 1428), w: 86,
                 fill: waterP * 1.1, col: i % 2 == 0 ? accent : bone, water: cyan)
    }
    pBucketE(c, at: CGPoint(x: 900, y: 1418), w: 92, fill: waterP * 1.2, col: bone, water: cyan)

    // Greeting strokes: a short mark that travels from Ollie to the person he faces.
    for (i, g) in greet.enumerated() {
        let p = q(f, g, 10)
        guard p > 0, p < 1 else { continue }
        let a = CGPoint(x: 872, y: 1150), b = CGPoint(x: dx[i] + 78, y: 1220)
        let t = ease(p)
        let mp = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t - 150 * pulse(p))
        for j in 0..<4 {
            let tj = max(0, t - CGFloat(j) * 0.1)
            let q2 = CGPoint(x: a.x + (b.x - a.x) * tj, y: a.y + (b.y - a.y) * tj - 150 * pulse(tj))
            sEllipse(c, q2, 22 - CGFloat(j) * 4, 22 - CGFloat(j) * 4,
                     oRGB("#FFE8A6", 0.9 - CGFloat(j) * 0.2))
        }
        lArcE(c, at: mp, r: 44, from: -1.1, to: 1.1, w: 11, oRGB("#FFE8A6", 0.95))
    }

    // Water: one stroke out of the spout, fanning into every bucket at once.
    if f >= 158 {
        let w = ease(q(f, 158, 20))
        for (i, x) in (dx.map { $0 + 76 } + [900]).enumerated() {
            let tx = x
            let sp = CGPoint(x: 866, y: 950)
            for j in 0..<14 {
                let t = CGFloat(j) / 13 * w
                let px = sp.x + (tx - sp.x) * t
                let py = sp.y + (1372 - sp.y) * t * t + sin(CGFloat(f) * 0.4 + CGFloat(i)) * 3
                sEllipse(c, CGPoint(x: px, y: py), 11, 14, cyan.copy(alpha: 0.9)!)
            }
        }
    }

    ollie(c, feet: CGPoint(x: 910, y: 1420), scale: 0.72,
          expr: f >= 158 ? .delighted : (f >= 72 ? .happy : (f >= 30 ? .worried : .neutral)),
          pose: f >= 132 ? .armsUp : (f >= 72 ? .wave : .presentLeft),
          lean: f < 72 ? 0.06 : -0.05, blink: blinkOf(f), rim: RIM_L, canvasHeight: CH)

    caption(c, s8(r, "line1"), f: f, at: 124)
}

// MARK: - 64 Mauritius — feet-down

/// The dancer: everything above the line is free, the two foot lozenges are not.
private func pDancerE(_ c: CGContext, hip: CGPoint, ground: CGFloat, h: CGFloat, tilt: CGFloat,
                      swing: CGFloat, skirt: CGFloat, footL: CGFloat, footR: CGFloat,
                      col: CGColor, skirtCol: CGColor, liftR: CGFloat = 0) {
    let k = h / 620
    // Legs run from the hips down to feet welded to the line.
    sLine(c, CGPoint(x: hip.x - 30 * k, y: hip.y + 20), CGPoint(x: footL, y: ground - 16),
          46 * k, col)
    sLine(c, CGPoint(x: hip.x + 30 * k, y: hip.y + 20), CGPoint(x: footR, y: ground - 16 - liftR),
          46 * k, col)
    sEllipse(c, CGPoint(x: footL, y: ground - 9), 66 * k, 19 * k, col)
    sEllipse(c, CGPoint(x: footR, y: ground - 9 - liftR), 66 * k, 19 * k, col)

    // Skirt: a filled arc hung from the hips, lagging the body, cut short so the legs read.
    let sw = 250 * k
    sPoly(c, [CGPoint(x: hip.x - 108 * k, y: hip.y - 120 * k),
              CGPoint(x: hip.x + 108 * k, y: hip.y - 120 * k),
              CGPoint(x: hip.x + sw + skirt, y: hip.y + 62 * k),
              CGPoint(x: hip.x - sw + skirt, y: hip.y + 62 * k)], skirtCol)
    lArcE(c, at: CGPoint(x: hip.x + skirt, y: hip.y - 120 * k), r: sw + 4,
          from: .pi / 2, to: .pi * 1.5, w: 24 * k, skirtCol)

    c.saveGState()
    c.translateBy(x: hip.x, y: CH - hip.y)
    c.rotate(by: tilt)
    lRectE(c, 0, 132 * k, 172 * k, 250 * k, 62 * k, col)          // torso
    c.saveGState()
    c.rotate(by: swing)
    lRectE(c, -152 * k, 200 * k, 210 * k, 48 * k, 24 * k, col)    // left arm bar
    lRectE(c, 152 * k, 240 * k, 210 * k, 48 * k, 24 * k, col)     // right arm bar
    c.restoreGState()
    lEllE(c, 0, 326 * k, 76 * k, 82 * k, col)                     // dome head
    c.restoreGState()
}

func sceneFeetDown(_ c: CGContext, _ r: R8, _ f: Int) {
    let gy: CGFloat = 1400
    // Banded sunset: the whole upper field, so nothing is ever empty behind the dancer.
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#2A0F16"))
    let bands = [oRGB("#EA2839"), oRGB("#1A206D"), oRGB("#FFD500"), oRGB("#00A551")]
    for (i, col) in bands.enumerated() {
        let top = 470 + CGFloat(i) * 208
        let p = ease(q(f, 2 + i * 3, 16))
        sRect(c, CGRect(x: 0, y: top, width: CW * p, height: 210), 0, col)
    }
    aHalftone(c, CGRect(x: 0, y: 900, width: CW, height: 400), colour: oRGB("#2A0F16", 0.45),
              pitch: 30, angle: 0, from: 0.05, to: 0.95)
    sRect(c, CGRect(x: 0, y: 1300, width: CW, height: CH - 1300), 0, oRGB("#F0B79A"))
    sRect(c, CGRect(x: 0, y: 1560, width: CW, height: CH - 1560), 0, oRGB("#E0A184"))
    aHalftone(c, CGRect(x: 0, y: 1400, width: CW, height: 520), colour: oRGB("#C97F5F", 0.55),
              pitch: 26, angle: 0, from: 0.08, to: 1.0)
    for i in 0..<14 {
        let ry = 1470 + CGFloat(i / 3) * 78
        let rx = 20 + sRnd(i * 17) * 900
        sLine(c, CGPoint(x: rx, y: ry), CGPoint(x: rx + 150 + sRnd(i * 7) * 160, y: ry + 6), 8,
              oRGB("#D48F6C", 0.75))
    }
    for i in 0..<6 {
        let px = 60 + sRnd(i * 23) * 950, py = 1500 + sRnd(i * 37) * 230
        sEllipse(c, CGPoint(x: px, y: py), 17, 11, oRGB("#C98263"))
    }

    headline(c, s8(r, "headline"), f: f)

    // The reference line, drawn before anything else moves and never crossed.
    let drawn = ease(q(f, 0, 8))
    sLine(c, CGPoint(x: 0, y: gy), CGPoint(x: CW * drawn, y: gy), 11, oRGB("#3A1C12"))

    let beat: CGFloat = 15
    let t = (CGFloat(f) - 24) / beat
    let amp = 0.34 + 0.66 * ease(q(f, 66, 60))
    let ph = t * .pi * 2
    let hipX = 470 + 70 * amp * sin(ph)
    let tilt = -0.28 * amp * sin(ph + 0.6)
    let swing = 0.34 * amp * sin(ph + .pi)
    let skirtLag = 200 * amp * sin((t - 2 / beat) * .pi * 2) * 0.5
    let fL = 396 + 45 * amp * sin(ph)
    let fR = 560 + 45 * amp * sin(ph + .pi)

    // Sand smears: every past foot position, never a footprint.
    var k = 24
    while k < f {
        let tk = (CGFloat(k) - 24) / beat
        let ak = 0.34 + 0.66 * ease(q(k, 66, 60))
        let a = 396 + 45 * ak * sin(tk * .pi * 2), b = 560 + 45 * ak * sin(tk * .pi * 2 + .pi)
        sLine(c, CGPoint(x: a - 48, y: gy + 16), CGPoint(x: a + 48, y: gy + 16), 15,
              oRGB("#B4692F", 0.46))
        sLine(c, CGPoint(x: b - 48, y: gy + 38), CGPoint(x: b + 48, y: gy + 38), 15,
              oRGB("#B4692F", 0.40))
        k += 3
    }

    // Ravanne: the drum flexes once a beat, and drops out for two frames on the lifted foot.
    let silent = f >= 118 && f < 121
    let flex = silent ? 0 : abs(sin(ph)) * amp
    sEllipse(c, CGPoint(x: 128, y: 880), 122 + 8 * flex, 122 + 8 * flex, oRGB("#EA2839"))
    sEllipse(c, CGPoint(x: 128, y: 880), 100 - 6 * flex, 100 - 6 * flex, oRGB("#F4E9D4"))
    sEllipse(c, CGPoint(x: 128, y: 880), 68 - 10 * flex, 68 - 10 * flex, oRGB("#E2D2B4"))
    for i in 0..<10 {
        let a = CGFloat(i) / 10 * .pi * 2
        sEllipse(c, CGPoint(x: 128 + cos(a) * 111, y: 880 + sin(a) * 111), 11, 11, oRGB("#F4E9D4"))
    }
    if !silent {
        lArcE(c, at: CGPoint(x: 128, y: 880), r: 142 + 62 * flex, from: -0.9, to: 0.9,
              w: 11, oRGB("#FFD500", 0.55 * (1 - flex)))
    }

    pDancerE(c, hip: CGPoint(x: hipX, y: 1062), ground: gy, h: 620, tilt: tilt, swing: swing,
             skirt: skirtLag, footL: fL, footR: fR, col: oRGB("#140C10"),
             skirtCol: oRGB("#2B171D"))

    // The visitor: enters, lifts a foot once, and never does it again.
    if f >= 100 {
        let inP = easeIO(q(f, 100, 16))
        let vx = 1190 - 330 * inP
        let vt = (CGFloat(f) - 24) / beat
        let vph = vt * .pi * 2
        let lift = f >= 114 && f < 132 ? pulse(q(f, 114, 18)) * 62 : 0
        let frozen = f >= 118 && f < 124
        let vAmp: CGFloat = f >= 132 ? 0.9 : 0.25
        let vTilt = frozen ? 0.1 : -0.2 * vAmp * sin(vph)
        let vfL = vx - 66 + (f >= 132 ? 38 * sin(vph) : 0)
        let vfR = vx + 66 + (f >= 132 ? 38 * sin(vph + .pi) : 0)
        if lift > 2 {
            // A blank patch of sand under the foot that left the line.
            sRect(c, CGRect(x: vfR - 76, y: gy + 6, width: 152, height: 44), 16, oRGB("#F6C6AC"))
        }
        pDancerE(c, hip: CGPoint(x: vx + (f >= 132 ? 34 * vAmp * sin(vph) : 0), y: 1116),
                 ground: gy, h: 540, tilt: vTilt,
                 swing: frozen ? 0.2 : 0.28 * vAmp * sin(vph + .pi),
                 skirt: f >= 132 ? 120 * sin(vph - 0.6) : 0,
                 footL: vfL, footR: vfR, col: oRGB("#1B1016"), skirtCol: oRGB("#33202A"),
                 liftR: lift)
        if lift > 2 {
            lDashE(c, CGPoint(x: vfR - 74, y: gy + 4), CGPoint(x: vfR + 74, y: gy + 4), 6,
                   oRGB("#B0402C"), seg: 14, gap: 11)
        }
    }

    caption(c, s8(r, "line1"), f: f, at: 122)
}

// MARK: - 65 Romania — rank-breaks

private func pVignetteE(_ c: CGContext, kind: Int, at p: CGPoint, k: CGFloat, ink: CGColor,
                        red: CGColor, green: CGColor) {
    switch kind % 7 {
    case 0:  // bottle and stool
        sRect(c, CGRect(x: p.x - 20 * k, y: p.y - 26 * k, width: 16 * k, height: 40 * k), 4, green)
        sRect(c, CGRect(x: p.x - 17 * k, y: p.y - 34 * k, width: 10 * k, height: 12 * k), 3, green)
        sRect(c, CGRect(x: p.x + 2 * k, y: p.y - 4 * k, width: 30 * k, height: 8 * k), 3, red)
        sLine(c, CGPoint(x: p.x + 7 * k, y: p.y + 4 * k), CGPoint(x: p.x + 7 * k, y: p.y + 16 * k), 5 * k, ink)
        sLine(c, CGPoint(x: p.x + 27 * k, y: p.y + 4 * k), CGPoint(x: p.x + 27 * k, y: p.y + 16 * k), 5 * k, ink)
    case 1:  // cart
        sRect(c, CGRect(x: p.x - 30 * k, y: p.y - 16 * k, width: 60 * k, height: 22 * k), 4, red)
        sEllipse(c, CGPoint(x: p.x - 16 * k, y: p.y + 14 * k), 12 * k, 12 * k, ink)
        sEllipse(c, CGPoint(x: p.x + 18 * k, y: p.y + 14 * k), 12 * k, 12 * k, ink)
        sLine(c, CGPoint(x: p.x + 30 * k, y: p.y - 8 * k), CGPoint(x: p.x + 46 * k, y: p.y - 18 * k), 5 * k, ink)
    case 2:  // scythe
        sLine(c, CGPoint(x: p.x - 18 * k, y: p.y + 22 * k), CGPoint(x: p.x + 12 * k, y: p.y - 26 * k), 7 * k, ink)
        lArcE(c, at: CGPoint(x: p.x - 14 * k, y: p.y - 22 * k), r: 30 * k, from: 0.3, to: 1.7,
              w: 7 * k, red)
    case 3:  // fiddle
        sEllipse(c, CGPoint(x: p.x - 4 * k, y: p.y + 8 * k), 20 * k, 24 * k, red)
        sEllipse(c, CGPoint(x: p.x - 4 * k, y: p.y - 6 * k), 14 * k, 14 * k, red)
        sLine(c, CGPoint(x: p.x - 4 * k, y: p.y - 14 * k), CGPoint(x: p.x + 14 * k, y: p.y - 34 * k), 6 * k, ink)
    case 4:  // house
        sPoly(c, [CGPoint(x: p.x, y: p.y - 30 * k), CGPoint(x: p.x + 32 * k, y: p.y - 4 * k),
                  CGPoint(x: p.x - 32 * k, y: p.y - 4 * k)], red)
        sRect(c, CGRect(x: p.x - 24 * k, y: p.y - 4 * k, width: 48 * k, height: 30 * k), 3, ink)
    case 5:  // goat
        sRect(c, CGRect(x: p.x - 26 * k, y: p.y - 6 * k, width: 46 * k, height: 24 * k), 8 * k, ink)
        sEllipse(c, CGPoint(x: p.x + 26 * k, y: p.y - 12 * k), 13 * k, 11 * k, ink)
        sLine(c, CGPoint(x: p.x + 28 * k, y: p.y - 22 * k), CGPoint(x: p.x + 40 * k, y: p.y - 34 * k), 5 * k, ink)
        sLine(c, CGPoint(x: p.x - 18 * k, y: p.y + 16 * k), CGPoint(x: p.x - 18 * k, y: p.y + 30 * k), 5 * k, ink)
        sLine(c, CGPoint(x: p.x + 12 * k, y: p.y + 16 * k), CGPoint(x: p.x + 12 * k, y: p.y + 30 * k), 5 * k, ink)
    default:  // stool and jug
        sRect(c, CGRect(x: p.x - 28 * k, y: p.y - 4 * k, width: 34 * k, height: 8 * k), 3, red)
        sLine(c, CGPoint(x: p.x - 22 * k, y: p.y + 4 * k), CGPoint(x: p.x - 22 * k, y: p.y + 22 * k), 6 * k, ink)
        sLine(c, CGPoint(x: p.x - 2 * k, y: p.y + 4 * k), CGPoint(x: p.x - 2 * k, y: p.y + 22 * k), 6 * k, ink)
        sEllipse(c, CGPoint(x: p.x + 22 * k, y: p.y + 4 * k), 16 * k, 20 * k, green)
    }
}

func sceneRankBreaks(_ c: CGContext, _ r: R8, _ f: Int) {
    // Overcast sky, held constant for all six seconds: the only thing that changes is order.
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#525C66"))
    sRect(c, CGRect(x: 0, y: 620, width: CW, height: 500), 0, oRGB("#5C666F"))
    aHalftone(c, CGRect(x: 0, y: 900, width: CW, height: 560), colour: oRGB("#3C444C", 0.5),
              pitch: 30, angle: 0, from: 0.05, to: 0.9)
    // A far treeline, so the overcast band above the boards is never bare.
    for i in 0..<13 {
        let tx = -20 + CGFloat(i) * 92 + sRnd(i * 7) * 30
        let th: CGFloat = 66 + sRnd(i * 13) * 76
        sPoly(c, [CGPoint(x: tx, y: 742 - th), CGPoint(x: tx + 44, y: 748),
                  CGPoint(x: tx - 44, y: 748)], oRGB("#454E52"))
    }
    sRect(c, CGRect(x: 0, y: 740, width: CW, height: 22), 0, oRGB("#4A5359"))
    sRect(c, CGRect(x: 0, y: 1390, width: CW, height: CH - 1390), 0, oRGB("#5C6135"))
    sRect(c, CGRect(x: 0, y: 1560, width: CW, height: CH - 1560), 0, oRGB("#4E5330"))
    sLine(c, CGPoint(x: 0, y: 1392), CGPoint(x: CW, y: 1392), 8, oRGB("#454A28"))
    aHalftone(c, CGRect(x: 0, y: 1420, width: CW, height: 500), colour: oRGB("#3B4024", 0.5),
              pitch: 26, angle: 0, from: 0.1, to: 1.0)
    for i in 0..<26 {
        let gx = 10 + sRnd(i * 11) * 1060, gy2 = 1450 + sRnd(i * 23) * 260
        for j in 0..<3 {
            sLine(c, CGPoint(x: gx + CGFloat(j) * 11, y: gy2),
                  CGPoint(x: gx + CGFloat(j) * 17 - 12, y: gy2 - 42), 7, oRGB("#6E7440"))
        }
        if sRnd(i * 5) > 0.72 {
            sEllipse(c, CGPoint(x: gx + 6, y: gy2 - 48), 10, 10, oRGB("#D6C24A"))
        }
    }

    headline(c, s8(r, "headline"), f: f)

    let cols: [CGFloat] = [130, 300, 650, 820, 990]
    let rows: [CGFloat] = [770, 930, 1090, 1250]
    let grey = oRGB("#8B929A"), cobalt = oRGB("#1F52C8"), sun = oRGB("#F3C623")
    let ink = oRGB("#141625"), red = oRGB("#D33A2C"), green = oRGB("#2E9159")

    // Scattered snap order: no wave, no direction.
    let order = (0..<20).sorted { sRnd($0 * 17 + 5) < sRnd($1 * 17 + 5) }
    var snapAt = [Int](repeating: 0, count: 20)
    for (k, idx) in order.enumerated() {
        let t = CGFloat(k) / 19
        snapAt[idx] = 36 + Int(126 * pow(t, 0.62))
    }
    var lastTilt: CGFloat = 0

    for rI in 0..<4 {
        for cI in 0..<5 {
            let idx = rI * 5 + cI
            let x = cols[cI], y = rows[rI]
            let at = snapAt[idx]
            let p = q(f, at, 6)
            let sgn: CGFloat = sRnd(idx * 7 + 1) > 0.5 ? 1 : -1
            let tilt = sgn * (4 + sRnd(idx * 11 + 3) * 7) * .pi / 180
            let rot = tilt * (ease(p) + wob(q(f, at + 4, 10), 0.34, 2))
            if cI == 2 && rI == 3 { lastTilt = f >= at ? tilt : 0 }
            let fill = mixE(grey, cobalt, ease(p))
            c.saveGState()
            c.translateBy(x: x, y: CH - (y + 210)); c.rotate(by: -rot)
            lRectE(c, 0, 105, 124, 210, 10, fill)
            lRectE(c, 0, 168, 172, 26, 10, fill)      // cross bar
            lRectE(c, 0, 200, 64, 22, 8, aShade(fill, 0.82))
            if p > 0.35 {
                let op = ease(min(1, (p - 0.35) / 0.65))
                lRectE(c, 0, 112, 92, 74 * op, 6, sun)
                c.restoreGState()
                let px = x, py = y + 210 - 112
                c.saveGState()
                c.translateBy(x: x, y: CH - (y + 210)); c.rotate(by: -rot)
                c.translateBy(x: -x, y: -(CH - (y + 210)))
                if op > 0.5 {
                    pVignetteE(c, kind: idx, at: CGPoint(x: px, y: py), k: 0.72 * op, ink: ink,
                               red: red, green: green)
                }
                // Paired rule-lines whose end glyphs match: the rhyme, as shapes.
                let rl = ease(q(f, 120 + idx, 20))
                if rl > 0.02 {
                    let g = idx % 4
                    for j in 0..<2 {
                        let ly = y + 210 - 58 + CGFloat(j) * 20
                        sLine(c, CGPoint(x: x - 40 * rl, y: ly), CGPoint(x: x + 22 * rl, y: ly), 5,
                              oRGB("#F7F2E4", 0.9))
                        let ep = CGPoint(x: x + 30 * rl, y: ly)
                        if g == 0 { sEllipse(c, ep, 7 * rl, 7 * rl, sun) }
                        else if g == 1 { sRect(c, CGRect(x: ep.x - 6 * rl, y: ep.y - 6 * rl,
                                                         width: 12 * rl, height: 12 * rl), 2, sun) }
                        else if g == 2 { sPoly(c, [CGPoint(x: ep.x, y: ep.y - 8 * rl),
                                                   CGPoint(x: ep.x + 8 * rl, y: ep.y + 6 * rl),
                                                   CGPoint(x: ep.x - 8 * rl, y: ep.y + 6 * rl)], sun) }
                        else { sPoly(c, [CGPoint(x: ep.x, y: ep.y - 8 * rl),
                                         CGPoint(x: ep.x + 8 * rl, y: ep.y),
                                         CGPoint(x: ep.x, y: ep.y + 8 * rl),
                                         CGPoint(x: ep.x - 8 * rl, y: ep.y)], sun) }
                    }
                }
                c.restoreGState()
            } else {
                c.restoreGState()
            }
        }
    }

    // Ollie in the aisle: hat at his chest, then on crooked at the angle of the board beside him.
    let onHead = ease(q(f, 164, 18))
    ollie(c, feet: CGPoint(x: 466, y: 1470), scale: 0.82,
          expr: f >= 164 ? .happy : .neutral, pose: onHead > 0.5 ? .idle : .presentRight,
          lean: 0, blink: blinkOf(f), rim: RIM_L, canvasHeight: CH)
    let chest = CGPoint(x: 672, y: 1296), head = CGPoint(x: 466, y: 1172)
    let hp = CGPoint(x: chest.x + (head.x - chest.x) * onHead,
                     y: chest.y + (head.y - chest.y) * onHead)
    c.saveGState()
    c.translateBy(x: hp.x, y: CH - hp.y); c.rotate(by: -lastTilt * onHead)
    lRectE(c, 0, 0, 132, 18, 9, oRGB("#241F12"))
    lRectE(c, 0, 27, 84, 50, 14, oRGB("#3A3320"))
    c.restoreGState()

    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 66 Venezuela — hook-recoil

private func pShopRowE(_ c: CGContext, f: Int) {
    let cols = [oRGB("#F2C230"), oRGB("#20439B"), oRGB("#CE2B37"), oRGB("#E8DCC0")]
    var x: CGFloat = -30
    var i = 0
    while x < CW {
        let w: CGFloat = 190 + sRnd(i * 5) * 90
        sRect(c, CGRect(x: x, y: 700, width: w - 12, height: 720), 6,
              aShade(cols[i % cols.count], 0.86))
        // First floor: shutters and a sill, so the upper facade is not a flat band.
        for j in 0..<2 {
            let wx = x + 28 + CGFloat(j) * (w - 100)
            sRect(c, CGRect(x: wx, y: 748, width: 62, height: 96), 6, oRGB("#22190F"))
            sRect(c, CGRect(x: wx - 8, y: 840, width: 78, height: 12), 4, oRGB("#F7EFDC", 0.7))
        }
        sRect(c, CGRect(x: x, y: 866, width: w - 12, height: 26), 4, oRGB("#F7EFDC"))
        // Awning trapezoid.
        sPoly(c, [CGPoint(x: x + 6, y: 892), CGPoint(x: x + w - 18, y: 892),
                  CGPoint(x: x + w - 40, y: 972), CGPoint(x: x + 28, y: 972)],
              cols[(i + 2) % cols.count])
        for j in 0..<4 {
            sLine(c, CGPoint(x: x + 34 + CGFloat(j) * 34, y: 898),
                  CGPoint(x: x + 30 + CGFloat(j) * 34, y: 970), 6, oRGB("#F7EFDC", 0.55))
        }
        x += w; i += 1
    }
    // Cable and two lamps: the only thing swaying.
    let sag = sin(CGFloat(f) * 0.05) * 6
    c.saveGState()
    c.setStrokeColor(oRGB("#221A14")); c.setLineWidth(6)
    c.move(to: CGPoint(x: 0, y: CH - 600))
    c.addQuadCurve(to: CGPoint(x: CW, y: CH - 596), control: CGPoint(x: 540, y: CH - (676 + sag)))
    c.strokePath()
    c.restoreGState()
    for lx in [CGFloat(300), CGFloat(780)] {
        let ly = 654 + sag * 0.8
        sLine(c, CGPoint(x: lx, y: 630), CGPoint(x: lx, y: ly), 5, oRGB("#221A14"))
        sEllipse(c, CGPoint(x: lx, y: ly + 18), 20, 24, oRGB("#FFD983"))
        sEllipse(c, CGPoint(x: lx, y: ly + 18), 42, 46, oRGB("#FFD983", 0.13))
    }
}

func sceneHookRecoil(_ c: CGContext, _ r: R8, _ f: Int) {
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#3A2A12"))
    aRays(c, at: CGPoint(x: 540, y: 760), count: 20, radius: 1400, colour: oRGB("#FFE7A8", 0.06),
          spin: CGFloat(f) * 0.002)
    pShopRowE(c, f: f)
    sRect(c, CGRect(x: 0, y: 1420, width: CW, height: CH - 1420), 0, oRGB("#8A775A"))
    sRect(c, CGRect(x: 0, y: 1520, width: CW, height: CH - 1520), 0, oRGB("#6B5335"))
    sLine(c, CGPoint(x: 0, y: 1420), CGPoint(x: CW, y: 1420), 8, oRGB("#2E2213"))
    sLine(c, CGPoint(x: 0, y: 1520), CGPoint(x: CW, y: 1520), 7, oRGB("#3B2E1B"))
    for j in 0..<7 {
        sLine(c, CGPoint(x: CGFloat(j) * 165, y: 1424), CGPoint(x: CGFloat(j) * 165 - 30, y: 1516),
              6, oRGB("#6B5335", 0.8))
    }
    aHalftone(c, CGRect(x: 0, y: 1520, width: CW, height: 400), colour: oRGB("#4A3A22", 0.5),
              pitch: 26, angle: 0, from: 0.1, to: 1.0)
    // Long shadows down the pavement, so the near ground reads as a plane.
    for j in 0..<5 {
        let bx = 60 + CGFloat(j) * 240
        sPoly(c, [CGPoint(x: bx, y: 1424), CGPoint(x: bx + 90, y: 1424),
                  CGPoint(x: bx + 190, y: 1918), CGPoint(x: bx + 40, y: 1918)],
              oRGB("#4A3A22", 0.28))
    }
    sEllipse(c, CGPoint(x: 300, y: 1560), 44, 16, oRGB("#5A4726"))
    sEllipse(c, CGPoint(x: 820, y: 1622), 52, 19, oRGB("#5A4726"))

    headline(c, s8(r, "headline"), f: f)

    let doorX: [CGFloat] = [24, 232, 726, 918]
    let doorW: [CGFloat] = [136, 118, 120, 138]
    let notch: [CGFloat] = [160, 350, 726, 1056]
    let cold = oRGB("#CFF3FF")

    let closeP = ease(q(f, 178, 16))
    for i in 0..<4 {
        sRect(c, CGRect(x: doorX[i] - 14, y: 962, width: doorW[i] + 28, height: 458), 10,
              oRGB("#3A2C1A"))
        sRect(c, CGRect(x: doorX[i], y: 980, width: doorW[i], height: 440), 8, oRGB("#08070C"))
        sRect(c, CGRect(x: doorX[i] - 20, y: 946, width: doorW[i] + 40, height: 22), 8,
              oRGB("#241C12"))
        let nx = notch[i]
        sRect(c, CGRect(x: nx - 8, y: 1014 + 16 * closeP, width: 16, height: 62 * (1 - closeP)), 7,
              oRGB("#7EDCEF", 0.85))
    }

    // Phone: up in the hand, then down and behind the body.
    let desc = easeIO(q(f, 108, 26))
    let ph = CGPoint(x: 660 + (540 - 660) * desc, y: 900 + (1240 - 900) * desc)
    let hooked = [30, 42, 54, 66].filter { f >= $0 + 18 }.count
    let torn = f >= 126

    // Traveller, pulled off vertical while the threads hold.
    let pull = torn ? 0.06 * (1 - ease(q(f, 126, 14))) : 0.06 * ease(q(f, 48, 40))
    let walk = easeIO(q(f, 168, 24))
    let bodyX = 540 + 700 * walk
    let step = walk > 0 && walk < 1 ? sin(CGFloat(f) * 0.5) * 30 : 0
    let ink = oRGB("#15121A")

    func drawPhone() {
        let heat = mixE(oRGB("#FFF6EC"), oRGB("#FF3B18"), CGFloat(hooked) / 4)
        c.saveGState()
        c.translateBy(x: ph.x + 700 * walk, y: CH - ph.y); c.rotate(by: -0.1 + 0.1 * desc)
        lRectE(c, 0, 0, 96, 168, 16, oRGB("#0E0D14"))
        c.setStrokeColor(torn ? oRGB("#FFF6EC") : heat); c.setLineWidth(9)
        c.addPath(CGPath(roundedRect: CGRect(x: -48, y: -84, width: 96, height: 168),
                         cornerWidth: 16, cornerHeight: 16, transform: nil))
        c.strokePath()
        lRectE(c, 0, 10, 66, 108, 6, oRGB("#3A4A5A"))
        c.restoreGState()
    }
    if desc > 0.62 { drawPhone() }

    c.saveGState()
    c.translateBy(x: bodyX, y: CH - 1420); c.rotate(by: pull)
    lLineE(c, CGPoint(x: -34, y: 0), CGPoint(x: -34 - step * 0.4, y: 190), 46, ink)
    lLineE(c, CGPoint(x: 34, y: 0), CGPoint(x: 34 + step * 0.4, y: 190), 46, ink)
    lRectE(c, 0, 290, 180, 220, 60, ink)
    lEllE(c, 0, 430, 70, 76, ink)
    // Arm to the phone, and the watch wrist.
    let handY = 480 - 300 * desc
    lLineE(c, CGPoint(x: 62, y: 356), CGPoint(x: 118, y: handY), 40, ink)
    lLineE(c, CGPoint(x: -62, y: 356), CGPoint(x: -122, y: 296), 40, ink)
    c.restoreGState()

    // Watch on the far wrist, with a cuff that turns over it at the end.
    let wp = CGPoint(x: 418 + 700 * walk, y: 1122)
    sEllipse(c, wp, 30, 30, oRGB("#EFE2C4"))
    sEllipse(c, wp, 20, 20, oRGB("#C9A227"))
    if f >= 150 {
        let cf = ease(q(f, 150, 16))
        sRect(c, CGRect(x: wp.x - 38, y: wp.y - 36 * cf, width: 76, height: 72 * cf), 14, ink)
    }

    if desc <= 0.62 { drawPhone() }

    // Threads: dead straight, under tension, and the only straight lines in the frame.
    let targets: [(Int, Int, CGPoint)] = [(0, 30, ph), (1, 42, ph), (2, 54, ph), (3, 66, ph),
                                          (0, 78, wp), (3, 84, wp)]
    for (di, at, tgt) in targets {
        let root = CGPoint(x: notch[di], y: 1046)
        let isWatch = at >= 78
        let breakAt = isWatch ? 150 : 126
        let grow = ease(q(f, at, 18))
        if f < breakAt {
            let tip = CGPoint(x: root.x + (tgt.x - root.x) * grow,
                              y: root.y + (tgt.y - root.y) * grow)
            sLine(c, root, tip, 5, cold.copy(alpha: 0.9)!)
            sEllipse(c, tip, 9, 9, cold)
            if grow >= 1 {
                lArcE(c, at: tip, r: 16, from: 1.2, to: 4.6, w: 6, cold)
            }
        } else {
            let rp = ease(q(f, breakAt, 14))
            let d = 1 - rp
            let wobx = wob(q(f, breakAt, 20), 26, 3)
            let tip = CGPoint(x: root.x + (tgt.x - root.x) * d + wobx,
                              y: root.y + (tgt.y - root.y) * d)
            if d > 0.03 {
                sLine(c, root, tip, 5, cold.copy(alpha: 0.9 * d + 0.1)!)
                sEllipse(c, tip, 9 * d, 9 * d, cold)
            } else {
                for j in 0..<3 {
                    lArcE(c, at: CGPoint(x: root.x + 14, y: root.y), r: 10 + CGFloat(j) * 9,
                          from: 0, to: .pi * 1.9, w: 4, cold.copy(alpha: 0.7 * (1 - closeP))!)
                }
            }
        }
    }

    // The gesture plate: it fires, and nothing crosses the frame from it.
    if f >= 90 {
        let gp = back(q(f, 90, 18), 1.9)
        c.saveGState()
        c.translateBy(x: 262, y: CH - 640); c.scaleBy(x: gp, y: gp)
        lRectE(c, 0, 0, 360, 268, 34, oRGB("#F7EFDC"))
        lRectE(c, 0, 0, 360, 268, 34, oRGB("#F7EFDC"))
        c.setStrokeColor(oRGB("#1A1410")); c.setLineWidth(11)
        c.addPath(CGPath(roundedRect: CGRect(x: -180, y: -134, width: 360, height: 268),
                         cornerWidth: 34, cornerHeight: 34, transform: nil))
        c.strokePath()
        // Lens eye.
        c.setLineWidth(13); c.setLineCap(.round)
        c.move(to: CGPoint(x: -104, y: 26))
        c.addQuadCurve(to: CGPoint(x: 104, y: 26), control: CGPoint(x: 0, y: 122))
        c.strokePath()
        c.move(to: CGPoint(x: -104, y: 26))
        c.addQuadCurve(to: CGPoint(x: 104, y: 26), control: CGPoint(x: 0, y: -46))
        c.strokePath()
        lEllE(c, 0, 30, 34, 34, oRGB("#1A1410"))
        // Fingertip drawing the lower lid down and holding it.
        let hold = ease(q(f, 100, 10))
        lRectE(c, 14, -34 - 26 * hold, 96, 40, 20, oRGB("#E8622F"))
        lEllE(c, -32, -32 - 26 * hold, 22, 22, oRGB("#E8622F"))
        c.setLineWidth(11)
        c.move(to: CGPoint(x: -96, y: 10))
        c.addQuadCurve(to: CGPoint(x: 60, y: 6), control: CGPoint(x: -18, y: -30 - 30 * hold))
        c.strokePath()
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 120)
}

// MARK: - 67 Afghanistan — needle-flip

private func pThumbTileE(_ c: CGContext, at p: CGPoint, s: CGFloat, rot: CGFloat, bone: CGColor,
                         ink: CGColor) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot); c.scaleBy(x: s, y: s)
    lRectE(c, 0, 0, 220, 220, 28, bone)
    lRectE(c, -6, -30, 128, 104, 22, ink)                 // fist
    lRectE(c, -52, 44, 46, 96, 22, ink)                   // thumb up
    lLineE(c, CGPoint(x: 24, y: -6), CGPoint(x: 52, y: -6), 8, bone)
    lLineE(c, CGPoint(x: 24, y: -34), CGPoint(x: 52, y: -34), 8, bone)
    c.restoreGState()
}

private func pHeartTileE(_ c: CGContext, at p: CGPoint, s: CGFloat, rot: CGFloat, bone: CGColor,
                         ink: CGColor, red: CGColor) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot); c.scaleBy(x: s, y: s)
    lRectE(c, 0, 0, 220, 220, 28, bone)
    lEllE(c, -34, 4, 38, 38, red)
    lEllE(c, 34, 4, 38, 38, red)
    lPolyE(c, [CGPoint(x: -68, y: -4), CGPoint(x: 68, y: -4), CGPoint(x: 0, y: -84)], red)
    lRectE(c, 0, 22, 186, 40, 20, ink)                    // flat hand laid across it
    lRectE(c, 78, 44, 30, 62, 15, ink)                    // thumb of the flat hand
    c.restoreGState()
}

func sceneNeedleFlip(_ c: CGContext, _ r: R8, _ f: Int) {
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#131A16"))
    aRays(c, at: CGPoint(x: 540, y: 1240), count: 26, radius: 1500, colour: oRGB("#FFFFFF", 0.04),
          spin: CGFloat(f) * 0.002)

    let piv = CGPoint(x: 540, y: 1246)
    let R: CGFloat = 432
    let bone = oRGB("#F4EEDC"), ink = oRGB("#1B1A18")
    let red = oRGB("#B3182B"), green = oRGB("#2E9E4B")

    // Dial: charcoal face on a plinth, two zones, a neutral detent at top centre.
    sPoly(c, [CGPoint(x: 452, y: 1240), CGPoint(x: 628, y: 1240), CGPoint(x: 676, y: 1404),
              CGPoint(x: 404, y: 1404)], oRGB("#2B332E"))
    sRect(c, CGRect(x: 384, y: 1386, width: 312, height: 34), 12, oRGB("#39423B"))
    c.saveGState()
    lClipE(c, CGRect(x: 0, y: piv.y - R - 80, width: CW, height: R + 96))
    sEllipse(c, piv, R + 62, R + 62, oRGB("#232A26"))
    c.restoreGState()
    sRect(c, CGRect(x: piv.x - R - 62, y: piv.y, width: (R + 62) * 2, height: 30), 0,
          oRGB("#232A26"))
    lArcE(c, at: piv, r: R, from: -1.92, to: 1.92, w: 118, oRGB("#2E3630"), cap: .butt)
    let flash = (f >= 54 && f < 96) ? pulse(q(f % 21, 0, 21)) : 0
    lArcE(c, at: piv, r: R, from: -1.92, to: -0.2, w: 118,
          mixE(red, oRGB("#FF6A50"), flash * 0.7), cap: .butt)
    lArcE(c, at: piv, r: R, from: 0.2, to: 1.92, w: 118, green, cap: .butt)
    lArcE(c, at: piv, r: R, from: -0.05, to: 0.05, w: 118, bone, cap: .butt)
    for i in 0...22 {
        let a = -1.92 + CGFloat(i) / 22 * 3.84
        sLine(c, lPolE(piv, R + 60, a), lPolE(piv, R + (i % 2 == 0 ? 30 : 42), a),
              i % 2 == 0 ? 8 : 5, bone.copy(alpha: 0.85)!)
    }
    lArcE(c, at: piv, r: R + 66, from: -1.95, to: 1.95, w: 9, bone.copy(alpha: 0.5)!)
    sPoly(c, [CGPoint(x: piv.x - 22, y: piv.y - R - 78), CGPoint(x: piv.x + 22, y: piv.y - R - 78),
              CGPoint(x: piv.x, y: piv.y - R - 40)], bone)

    headline(c, s8(r, "headline"), f: f)

    // The ground strip: the only colour-wiping element in the frame.
    var ochre: CGFloat = f >= 39 ? ease(q(f, 39, 15)) : 0
    if f >= 156 {
        let w1 = q(f, 156, 12), w2 = q(f, 168, 12), w3 = q(f, 180, 12), w4 = q(f, 189, 9)
        ochre = 1 - ease(w1) + ease(w2) - ease(w3) + ease(w4)
    }
    let strip = mixE(oRGB("#4E5D6B"), oRGB("#C08A34"), min(1, max(0, ochre)))
    sRect(c, CGRect(x: 0, y: 1352, width: CW, height: 88), 0, strip)
    sLine(c, CGPoint(x: 0, y: 1352), CGPoint(x: CW, y: 1352), 7, aShade(strip, 0.68))
    for j in 0..<9 {
        sLine(c, CGPoint(x: 30 + CGFloat(j) * 128, y: 1382),
              CGPoint(x: 120 + CGFloat(j) * 128, y: 1382), 8, aShade(strip, 0.8))
    }

    // Needle: deep green, then 180 degrees into the red in five frames, and a hard stop.
    var needle: CGFloat = 1.3
    if f >= 39 && f < 150 {
        needle = 1.3 - 2.6 * ease(q(f, 39, 5)) + wob(q(f, 44, 26), 0.16, 5)
    } else if f >= 150 {
        needle = -1.3 + 1.3 * back(q(f, 150, 14), 2.4)
        if f >= 164 { needle = wob(q(f, 164, 14), 0.02, 3) }
    }
    let tip = lPolE(piv, R - 20, needle)
    let base = lPolE(piv, 26, needle)
    sPoly(c, [CGPoint(x: base.x + cos(needle) * 34, y: base.y + sin(needle) * 34),
              CGPoint(x: base.x - cos(needle) * 34, y: base.y - sin(needle) * 34),
              lPolE(piv, R - 8, needle)], oRGB("#12100E"))
    sPoly(c, [CGPoint(x: base.x + cos(needle) * 26, y: base.y + sin(needle) * 26),
              CGPoint(x: base.x - cos(needle) * 26, y: base.y - sin(needle) * 26), tip],
          f >= 39 && f < 150 ? oRGB("#FF3B18") : bone)
    sEllipse(c, piv, 52, 52, bone)
    sEllipse(c, piv, 30, 30, ink)

    // Confirmation ring on the detent.
    if f >= 158 {
        let p = q(f, 158, 30)
        if p < 1 { lArcE(c, at: piv, r: 70 + 260 * ease(p), from: 0, to: .pi * 2, w: 14 * (1 - p),
                         green.copy(alpha: 0.9 * (1 - p))!) }
    }

    // The tile on the pivot boss: identical for the first three seconds, then swapped.
    let lift = f >= 105 ? easeIO(q(f, 105, 21)) : 0
    if lift < 1 {
        pThumbTileE(c, at: CGPoint(x: 540 + 120 * lift, y: 1146 + 660 * lift * lift),
                    s: 1 - 0.1 * lift, rot: -0.5 * lift, bone: bone, ink: ink)
    }
    if f >= 126 {
        let set = back(q(f, 126, 24), 1.8)
        pHeartTileE(c, at: CGPoint(x: 540 + 260 * (1 - set), y: 1146 - 420 * (1 - set)),
                    s: 1, rot: 0.6 * (1 - set), bone: bone, ink: ink, red: red)
    }

    if f >= 88 {
        let inP = easeIO(q(f, 88, 20))
        ollie(c, feet: CGPoint(x: 1210 - 330 * inP, y: 1430), scale: 0.86,
              expr: f >= 150 ? .delighted : (f >= 105 ? .thinking : .shocked),
              pose: f >= 150 ? .wave : (f >= 105 ? .hold : .point),
              lean: f >= 105 && f < 150 ? -0.05 : 0, blink: blinkOf(f), rim: RIM_L,
              canvasHeight: CH)
    }

    caption(c, s8(r, "line1"), f: f, at: 118)
}

// MARK: - 68 Micronesia — still-stone

private func pFacelessE(_ c: CGContext, at p: CGPoint, h: CGFloat, col: CGColor, phase: CGFloat,
                        reach: CGFloat) {
    let k = h / 220
    sEllipse(c, CGPoint(x: p.x, y: p.y + 4), 46 * k, 11 * k, oRGB("#000000", 0.16))
    sLine(c, CGPoint(x: p.x - 16 * k, y: p.y - 78 * k), CGPoint(x: p.x - 18 * k, y: p.y), 26 * k, col)
    sLine(c, CGPoint(x: p.x + 16 * k, y: p.y - 78 * k), CGPoint(x: p.x + 18 * k, y: p.y), 26 * k, col)
    sRect(c, CGRect(x: p.x - 38 * k, y: p.y - 168 * k, width: 76 * k, height: 100 * k), 30 * k, col)
    sEllipse(c, CGPoint(x: p.x, y: p.y - 190 * k), 34 * k, 36 * k, col)
    // One arm reaches for the stake.
    let ax = p.x + (36 + 46 * reach) * k, ay = p.y - (150 - 34 * reach + phase * 8) * k
    sLine(c, CGPoint(x: p.x + 30 * k, y: p.y - 150 * k), CGPoint(x: ax, y: ay), 22 * k, col)
}

private func pStakeE(_ c: CGContext, at p: CGPoint, h: CGFloat, staff: CGColor, flag: CGColor) {
    sRect(c, CGRect(x: p.x - 9, y: p.y - h, width: 18, height: h), 8, staff)
    sPoly(c, [CGPoint(x: p.x + 6, y: p.y - h), CGPoint(x: p.x + 96, y: p.y - h + 28),
              CGPoint(x: p.x + 6, y: p.y - h + 56)], flag)
}

func sceneStillStone(_ c: CGContext, _ r: R8, _ f: Int) {
    let sandY: CGFloat = 1250
    // Sky, sand, sea. The sky darkens toward the top so the headline holds.
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#123A63"))
    for i in 0..<26 {
        let t = CGFloat(i) / 25
        sRect(c, CGRect(x: 0, y: 200 + t * 800, width: CW, height: 34), 0,
              mixE(oRGB("#1D4572"), oRGB("#BFE3F2"), t))
    }
    sRect(c, CGRect(x: 0, y: 1060, width: CW, height: 190), 0, oRGB("#E8CFA0"))
    aHalftone(c, CGRect(x: 0, y: 1060, width: CW, height: 190), colour: oRGB("#C9A86E", 0.6),
              pitch: 24, angle: 0, from: 0.1, to: 0.9)

    headline(c, s8(r, "headline"), f: f)

    // The hero: locked position, scale and rotation for all 198 frames.
    let stone = oRGB("#9A9A93")
    sEllipse(c, CGPoint(x: 540, y: 1246), 320, 26, oRGB("#000000", 0.2))
    sRect(c, CGRect(x: 420, y: 1110, width: 78, height: 150), 18, aShade(stone, 0.72))
    sRect(c, CGRect(x: 582, y: 1110, width: 78, height: 150), 18, aShade(stone, 0.72))
    sEllipse(c, CGPoint(x: 540, y: 800), 318, 318, aShade(stone, 0.66))
    sEllipse(c, CGPoint(x: 540, y: 800), 296, 296, stone)
    sEllipse(c, CGPoint(x: 540, y: 800), 250, 250, aTint(stone, 0.1))
    sEllipse(c, CGPoint(x: 540, y: 800), 62, 62, oRGB("#3D4A52"))
    sEllipse(c, CGPoint(x: 540, y: 800), 52, 52, oRGB("#20303B"))
    for i in 0..<9 {
        let a = CGFloat(i) / 9 * .pi * 2 + 0.4
        sLine(c, lPolE(CGPoint(x: 540, y: 800), 96, a), lPolE(CGPoint(x: 540, y: 800), 240, a), 6,
              aShade(stone, 0.86))
    }

    // The claim: one stake, three handovers, a divot left behind each time.
    let stops: [CGFloat] = [250, 530, 880, 640]
    let hand = [30, 63, 96]
    var stakeX = stops[0]
    var stakeLift: CGFloat = 0
    var carrier = 0
    for (i, h) in hand.enumerated() {
        if f >= h {
            let up = ease(q(f, h, 10))
            let across = easeIO(q(f, h + 10, 14))
            let down = ease(q(f, h + 24, 8))
            stakeX = stops[i] + (stops[i + 1] - stops[i]) * across
            stakeLift = (up - down) * 130
            carrier = i + 1
        }
    }
    let shore = f >= 162 ? easeIO(q(f, 162, 20)) : 0
    if shore > 0 {
        stakeX = stops[3] + (800 - stops[3]) * shore
        stakeLift = 130 * pulse(q(f, 162, 22))
    }
    for (i, s) in stops.enumerated() {
        guard i < 3, f >= hand[i] + 12 else { continue }
        let p = ease(q(f, hand[i] + 12, 8))
        sEllipse(c, CGPoint(x: s, y: sandY - 4), 30 * p, 11 * p, oRGB("#8B6C3E"))
        sEllipse(c, CGPoint(x: s, y: sandY - 7), 24 * p, 8 * p, oRGB("#6A5029"))
    }
    // Puff on each pull.
    for h in hand + [162] where f >= h && f < h + 14 {
        let p = q(f, h, 14)
        for j in 0..<5 {
            let a = CGFloat(j) / 5 * .pi * 2
            sEllipse(c, CGPoint(x: stakeX + cos(a) * 40 * p, y: sandY - 10 - 30 * p),
                     16 * (1 - p), 12 * (1 - p), oRGB("#FFF3DC", 0.7 * (1 - p)))
        }
    }

    let fx: [CGFloat] = [190, 470, 830]
    for (i, x) in fx.enumerated() {
        let reach = abs(stakeX - x) < 190 ? max(0, 1 - abs(stakeX - x) / 190) : 0
        let walk = i == 2 && shore > 0 ? (800 - 830) * shore : 0
        pFacelessE(c, at: CGPoint(x: x + walk, y: sandY), h: 230,
                   col: i == 1 ? oRGB("#243748") : oRGB("#2C4457"),
                   phase: sin(CGFloat(f) * 0.06 + CGFloat(i)) * 0.5,
                   reach: carrier == i || carrier == i + 1 ? reach : reach * 0.4)
    }
    pStakeE(c, at: CGPoint(x: stakeX, y: sandY - stakeLift), h: 210, staff: oRGB("#123A63"),
            flag: oRGB("#F7F2E6"))

    // The sea simply becomes see-through. Nothing rises and nothing sinks.
    c.saveGState()
    lClipE(c, CGRect(x: 0, y: sandY, width: CW, height: CH - sandY))
    sRect(c, CGRect(x: 0, y: sandY, width: CW, height: CH - sandY), 0, oRGB("#C6B183"))
    let sunk = CGPoint(x: 800, y: 1364)
    c.saveGState()
    c.translateBy(x: sunk.x, y: CH - sunk.y); c.rotate(by: 0.34)
    lEllE(c, 0, 0, 112, 112, oRGB("#63717B"))
    lEllE(c, 0, 0, 96, 96, oRGB("#8794A0"))
    lEllE(c, 0, 0, 24, 24, oRGB("#2A3C48"))
    c.restoreGState()
    pStakeE(c, at: CGPoint(x: 934, y: 1414), h: 112, staff: oRGB("#123A63"), flag: oRGB("#DCEAF2"))
    let clear = ease(q(f, 126, 36))
    sRect(c, CGRect(x: 0, y: sandY, width: CW, height: CH - sandY), 0,
          oRGB("#2E7FB0", 1 - 0.5 * clear))
    for i in 0..<16 {
        let y = sandY + 22 + CGFloat(i) * 26
        let ph = sin(CGFloat(f) * 0.07 + CGFloat(i) * 0.8) * 26
        sLine(c, CGPoint(x: 40 + ph + CGFloat(i % 3) * 300, y: y),
              CGPoint(x: 210 + ph + CGFloat(i % 3) * 300, y: y), 7,
              oRGB("#DCF1FA", 0.4 - CGFloat(i) * 0.015))
    }
    c.restoreGState()
    sLine(c, CGPoint(x: 0, y: sandY), CGPoint(x: CW, y: sandY), 7, oRGB("#B99A66"))

    // The plumb line: the claim reaching a stone nobody will ever move again.
    if f >= 180 {
        lDashE(c, CGPoint(x: 800, y: sandY), CGPoint(x: 800, y: 1364), 6, oRGB("#FFF6EC"),
               seg: 16, gap: 12, prog: ease(q(f, 180, 14)))
        if f >= 190 { sEllipse(c, CGPoint(x: 800, y: 1364), 12, 12, oRGB("#FFF6EC")) }
    }

    caption(c, s8(r, "line1"), f: f, at: 124)
}

// MARK: - 69 Malta — line-jump

private func pMonumentE(_ c: CGContext, kind: Int, x: CGFloat, base: CGFloat, s: CGFloat,
                        col: CGColor, glow: CGFloat) {
    switch kind {
    case 0:  // stepped pyramid
        for i in 0..<6 {
            let w = (420 - CGFloat(i) * 62) * s
            let h: CGFloat = 84 * s
            sRect(c, CGRect(x: x - w / 2, y: base - h * CGFloat(i + 1), width: w, height: h + 2),
                  4, i % 2 == 0 ? col : aShade(col, 0.9))
        }
    case 1:  // trilithon
        sRect(c, CGRect(x: x - 150 * s, y: base - 430 * s, width: 86 * s, height: 430 * s), 8, col)
        sRect(c, CGRect(x: x + 64 * s, y: base - 430 * s, width: 86 * s, height: 430 * s), 8, col)
        sRect(c, CGRect(x: x - 190 * s, y: base - 520 * s, width: 380 * s, height: 92 * s), 10,
              aShade(col, 0.88))
    case 2:  // colonnade arc
        sRect(c, CGRect(x: x - 200 * s, y: base - 470 * s, width: 400 * s, height: 66 * s), 8,
              aShade(col, 0.88))
        for i in 0..<4 {
            let cx = x - 150 * s + CGFloat(i) * 100 * s
            sRect(c, CGRect(x: cx - 26 * s, y: base - 404 * s, width: 52 * s, height: 404 * s), 8, col)
            if i < 3 {
                lArcE(c, at: CGPoint(x: cx + 50 * s, y: base - 344 * s), r: 50 * s,
                      from: -1.57, to: 1.57, w: 22 * s, aShade(col, 0.94))
            }
        }
        sRect(c, CGRect(x: x - 216 * s, y: base - 34 * s, width: 432 * s, height: 34 * s), 6,
              aShade(col, 0.82))
    default:  // lobed megalith temple with a lintelled doorway
        sEllipse(c, CGPoint(x: x - 158 * s, y: base - 250 * s), 124 * s, 116 * s, col)
        sEllipse(c, CGPoint(x: x + 158 * s, y: base - 250 * s), 124 * s, 116 * s, col)
        sEllipse(c, CGPoint(x: x, y: base - 300 * s), 158 * s, 150 * s, col)
        sRect(c, CGRect(x: x - 272 * s, y: base - 268 * s, width: 544 * s, height: 268 * s),
              18 * s, col)
        for i in 0..<7 {
            let sx = x - 232 * s + CGFloat(i) * 78 * s
            sLine(c, CGPoint(x: sx, y: base - 258 * s), CGPoint(x: sx, y: base - 8 * s), 6,
                  aShade(col, 0.86))
        }
        sLine(c, CGPoint(x: x - 268 * s, y: base - 150 * s),
              CGPoint(x: x + 268 * s, y: base - 150 * s), 6, aShade(col, 0.86))
        // Doorway with its lintel, lighting warm from inside.
        let d = CGRect(x: x - 62 * s, y: base - 230 * s, width: 124 * s, height: 230 * s)
        sRect(c, d, 6, aShade(col, 0.55))
        sRect(c, d.insetBy(dx: 12 * s, dy: 0), 4, mixE(oRGB("#2B2118"), oRGB("#FF9E3D"), glow))
        if glow > 0.02 {
            sEllipse(c, CGPoint(x: d.midX, y: d.midY), 150 * s * glow, 150 * s * glow,
                     oRGB("#FF9E3D", 0.2 * glow))
        }
        sRect(c, CGRect(x: x - 104 * s, y: base - 268 * s, width: 208 * s, height: 46 * s), 9 * s,
              aShade(col, 0.9))
    }
}

func sceneLineJump(_ c: CGContext, _ r: R8, _ f: Int) {
    let gy: CGFloat = 1400
    let ink = oRGB("#2A1B14")
    // Pale Maltese sky: this scene takes dark type rather than the house cream.
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#E9E2D0"))
    for i in 0..<22 {
        let t = CGFloat(i) / 21
        sRect(c, CGRect(x: 0, y: CGFloat(i) * 62, width: CW, height: 64), 0,
              mixE(oRGB("#CFE2EC"), oRGB("#F3ECDC"), t))
    }
    aHalftone(c, CGRect(x: 0, y: 900, width: CW, height: 500), colour: oRGB("#C6B79A", 0.55),
              pitch: 28, angle: 0, from: 0.04, to: 0.85)
    // A pale sun and two flat clouds, so the sky above the row is never bare.
    sEllipse(c, CGPoint(x: 880, y: 660), 74, 74, oRGB("#F6E6B8"))
    for (cx, cy, k) in [(CGFloat(250), CGFloat(600), CGFloat(1)), (CGFloat(640), CGFloat(720), CGFloat(0.72))] {
        let dx = cx + CGFloat(f) * 0.22 * k
        sEllipse(c, CGPoint(x: dx, y: cy), 96 * k, 40 * k, oRGB("#FFFFFF", 0.7))
        sEllipse(c, CGPoint(x: dx - 70 * k, y: cy + 12 * k), 62 * k, 28 * k, oRGB("#FFFFFF", 0.7))
        sEllipse(c, CGPoint(x: dx + 72 * k, y: cy + 14 * k), 56 * k, 25 * k, oRGB("#FFFFFF", 0.7))
    }
    sRect(c, CGRect(x: 0, y: gy, width: CW, height: CH - gy), 0, oRGB("#DCD0B4"))
    sRect(c, CGRect(x: 0, y: 1540, width: CW, height: CH - 1540), 0, oRGB("#CBBC99"))
    aHalftone(c, CGRect(x: 0, y: 1430, width: CW, height: 490), colour: oRGB("#A8996F", 0.55),
              pitch: 26, angle: 0, from: 0.1, to: 1.0)
    for i in 0..<10 {
        let px = 30 + sRnd(i * 19) * 1010, py = 1460 + sRnd(i * 31) * 240
        sEllipse(c, CGPoint(x: px, y: py), 18 + sRnd(i * 7) * 16, 11 + sRnd(i * 3) * 8,
                 oRGB("#BCAC85"))
    }
    sLine(c, CGPoint(x: 0, y: 1540), CGPoint(x: CW, y: 1540), 6, oRGB("#B3A47E"))

    headline(c, s8(r, "headline"), f: f, ink: ink)

    // The ground line, which becomes a time axis.
    let drawn = ease(q(f, 0, 12))
    sLine(c, CGPoint(x: 0, y: gy), CGPoint(x: CW * drawn, y: gy), 8, ink)
    for i in 0..<27 {
        let x = 20 + CGFloat(i) * 40
        guard x < CW * drawn else { continue }
        sLine(c, CGPoint(x: x, y: gy), CGPoint(x: x, y: gy + (i % 3 == 0 ? 26 : 15)), 5,
              oRGB("#2A1B14", 0.45))
    }

    // The migration: the temple walks the whole length and the others step aside.
    let travel = easeIO(q(f, 42, 66))
    var tx = 926 - 690 * travel
    if f >= 108 { tx = 236 + wob(q(f, 108, 18), 16, 2) }
    let hopAt = [(0, 100), (1, 78), (2, 56)]      // pyramid, trilithon, colonnade
    let homeX: [CGFloat] = [170, 430, 690]
    let slate = oRGB("#8D8F92")

    // The respace: distance becomes date.
    let re = easeIO(q(f, 120, 42))
    let finalX: [CGFloat] = [806, 900, 986]

    for (k, at) in hopAt {
        let hop = q(f, at, 8)
        let base = homeX[k] + (hop > 0 ? 260 * ease(hop) : 0)
        let x = base + (finalX[k] - base) * re
        let lift = pulse(hop) * 70
        let sq = 1 - 0.16 * pulse(hop)
        c.saveGState()
        c.translateBy(x: x, y: CH - gy); c.scaleBy(x: 2 - sq, y: sq)
        c.translateBy(x: -x, y: -(CH - gy))
        pMonumentE(c, kind: k, x: x, base: gy - lift, s: 0.94 - 0.28 * re, col: slate, glow: 0)
        c.restoreGState()
        if hop > 0 && hop < 1 {
            for j in 0..<3 {
                let a = 0.6 + CGFloat(j) * 0.6
                sLine(c, CGPoint(x: base - 60 + CGFloat(j) * 60, y: gy - 12),
                      CGPoint(x: base - 80 + CGFloat(j) * 60, y: gy - 52 * a), 6,
                      oRGB("#B3402C", 0.7 * (1 - hop)))
            }
        }
    }

    let glow = ease(q(f, 168, 22))
    pMonumentE(c, kind: 3, x: tx, base: gy, s: 0.86, col: oRGB("#D9A857"), glow: glow)

    // The payload is the gap, and a single tie line holds it open.
    if re > 0.05 {
        let a: CGFloat = 320, b = 320 + 400 * re
        sLine(c, CGPoint(x: a, y: 1240), CGPoint(x: b, y: 1240), 6, oRGB("#B3182B", 0.9))
        sLine(c, CGPoint(x: a, y: 1210), CGPoint(x: a, y: 1270), 6, oRGB("#B3182B", 0.9))
        sLine(c, CGPoint(x: b, y: 1210), CGPoint(x: b, y: 1270), 6, oRGB("#B3182B", 0.9))
    }

    caption(c, s8(r, "line1"), f: f, at: 122)
}

// MARK: - 70 Nicaragua — four-anchors

private func pVolcanoE(_ c: CGContext, x: CGFloat, base: CGFloat, w: CGFloat, h: CGFloat,
                       col: CGColor, lit: CGFloat) {
    sPoly(c, [CGPoint(x: x, y: base - h), CGPoint(x: x + w / 2, y: base),
              CGPoint(x: x - w / 2, y: base)], col)
    sPoly(c, [CGPoint(x: x, y: base - h), CGPoint(x: x + w * 0.16, y: base - h * 0.66),
              CGPoint(x: x - w * 0.16, y: base - h * 0.66)], aTint(col, 0.3))
    if lit > 0.02 {
        sEllipse(c, CGPoint(x: x, y: base - h - 8), 22 * lit, 14 * lit, oRGB("#FF7A2F", 0.9))
    }
}

private func pSunHalfE(_ c: CGContext, at p: CGPoint, r: CGFloat, right: Bool, col: CGColor,
                       lit: CGFloat) {
    c.saveGState()
    lClipE(c, CGRect(x: right ? p.x - r : p.x, y: p.y - r, width: r, height: r * 2))
    sEllipse(c, p, r, r, col)
    sEllipse(c, p, r * 0.72, r * 0.72, aTint(col, 0.35))
    c.restoreGState()
    for i in 0..<7 {
        let a = (right ? 1 : -1) * (CGFloat(i) / 6 - 0.5) * .pi * 0.9
        let d = right ? CGPoint(x: p.x - 1, y: p.y) : CGPoint(x: p.x + 1, y: p.y)
        let s = CGPoint(x: d.x + (right ? -1 : 1) * cos(a) * (r + 16),
                        y: d.y + sin(a) * (r + 16))
        let e = CGPoint(x: d.x + (right ? -1 : 1) * cos(a) * (r + 16 + 34 + 14 * lit),
                        y: d.y + sin(a) * (r + 16 + 34 + 14 * lit))
        sLine(c, s, e, 9, col)
    }
}

func sceneFourAnchors(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#0F2B3D"), accent = c8(r, "accent", "#2C95DD")
    ground(c, deep: deep, accent: accent, f: f, pattern: .dots)
    headline(c, s8(r, "headline"), f: f)

    let field = CGRect(x: 46, y: 580, width: 988, height: 862)
    sRect(c, field.insetBy(dx: -10, dy: -10), 30, oRGB("#0A1C27", 0.5))
    sRect(c, field, 24, oRGB("#EFE7D6"))

    let vx: [CGFloat] = [105, 285, 465, 645, 825, 1005]
    let vy: [CGFloat] = [730, 900, 1070, 1240, 1410]
    let block = oRGB("#C3BCA9"), plate = oRGB("#9AA0A4")

    c.saveGState()
    lClipE(c, field)
    // Blocks first, then the white street channels over them.
    for i in 0..<5 {
        for j in 0..<4 {
            let bx = vx[i] + 15, by = vy[j] + 15
            sRect(c, CGRect(x: bx, y: by, width: 150, height: 140), 10, block)
            sRect(c, CGRect(x: bx, y: by, width: 150, height: 12), 6, aShade(block, 0.9))
        }
    }
    let build = ease(q(f, 2, 22))
    for x in vx {
        sRect(c, CGRect(x: x - 15, y: field.minY, width: 30, height: field.height * build), 0,
              oRGB("#FDFAF2"))
    }
    for y in vy {
        sRect(c, CGRect(x: field.minX, y: y - 15, width: field.width * build, height: 30), 0,
              oRGB("#FDFAF2"))
    }

    // Every street named, every door numbered — then all of it detaches and stops existing.
    for i in 0..<5 {
        for j in 0..<4 {
            let idx = i * 4 + j
            let go = 36 + Int(sRnd(idx * 13 + 2) * 22)
            let p = q(f, go, 14)
            guard p < 1 else { continue }
            let up = ease(p) * 20, sc = 1 - ease(p)
            let a = 1 - ease(p)
            let bx = vx[i] + 90, by = vy[j] + 85
            c.saveGState()
            c.translateBy(x: bx, y: CH - (by - up)); c.scaleBy(x: sc, y: sc)
            lRectE(c, 0, 0, 62, 40, 8, oRGB("#8E9499", 0.9 * a))
            c.restoreGState()
            sText(c, "\(12 + idx * 3)", sFont(26 * max(0.01, sc), .bold), oRGB("#4C555C", a),
                  cx: bx, top: by - up - 15 * sc, width: 90)
        }
    }
    for j in 0..<5 {
        for i in 0..<2 {
            let idx = j * 2 + i
            let go = 36 + Int(sRnd(idx * 7 + 9) * 22)
            let p = q(f, go, 14)
            guard p < 1 else { continue }
            let a = 1 - ease(p), sc = 1 - ease(p)
            let px = vx[i * 3 + 1] + 90, py = vy[j] - 1 - ease(p) * 20
            c.saveGState()
            c.translateBy(x: px, y: CH - py); c.scaleBy(x: sc, y: sc)
            lRectE(c, 0, 0, 176, 30, 9, plate.copy(alpha: a)!)
            lRectE(c, 0, 0, 138, 7, 4, oRGB("#EFE7D6", a))
            c.restoreGState()
        }
    }
    for i in 0..<2 {
        let go = 40 + Int(sRnd(i * 17 + 4) * 20)
        let p = q(f, go, 14)
        guard p < 1 else { continue }
        let a = 1 - ease(p), sc = 1 - ease(p)
        let px = vx[i * 2 + 1], py = 880 + CGFloat(i) * 300 - ease(p) * 20
        c.saveGState()
        c.translateBy(x: px, y: CH - py); c.rotate(by: .pi / 2); c.scaleBy(x: sc, y: sc)
        lRectE(c, 0, 0, 168, 28, 9, plate.copy(alpha: a)!)
        lRectE(c, 0, 0, 130, 7, 4, oRGB("#EFE7D6", a))
        c.restoreGState()
    }
    c.restoreGState()

    // Four anchors bloom at the edges and stay.
    let bloom = back(q(f, 60, 22), 1.8)
    if bloom > 0.02 {
        let lakeLit = f >= 84 && f < 120 ? pulse(q(f, 84, 36)) : (f >= 156 ? 0.6 : 0)
        c.saveGState()
        lClipE(c, field)
        sRect(c, CGRect(x: field.minX, y: field.minY, width: field.width,
                        height: 96 * min(1, bloom)), 0,
              mixE(oRGB("#118C93"), oRGB("#3ED8DC"), lakeLit))
        for i in 0..<5 {
            let y = field.minY + 24 + CGFloat(i) * 17
            let ph = sin(CGFloat(f) * 0.06 + CGFloat(i)) * 20
            sLine(c, CGPoint(x: 90 + ph + CGFloat(i) * 170, y: y),
                  CGPoint(x: 250 + ph + CGFloat(i) * 170, y: y), 6, oRGB("#D6F7F8", 0.55))
        }
        c.restoreGState()
        let sunR = 86 * min(1, bloom)
        let rLit = f >= 120 && f < 150 ? pulse(q(f, 120, 30)) : (f >= 156 ? 0.6 : 0)
        pSunHalfE(c, at: CGPoint(x: field.maxX, y: 1030), r: sunR, right: true,
                  col: mixE(oRGB("#D9A32B"), oRGB("#FFE07A"), rLit), lit: rLit)
        pSunHalfE(c, at: CGPoint(x: field.minX, y: 1030), r: sunR, right: false,
                  col: oRGB("#C08C25"), lit: 0)
        let vLit = f >= 150 && f < 180 ? pulse(q(f, 150, 30)) : (f >= 156 ? 0.5 : 0)
        pVolcanoE(c, x: 470, base: 1442, w: 210 * min(1, bloom), h: 150 * min(1, bloom),
                  col: oRGB("#25313D"), lit: vLit)
        pVolcanoE(c, x: 620, base: 1442, w: 168 * min(1, bloom), h: 116 * min(1, bloom),
                  col: oRGB("#2F3D4A"), lit: vLit)
    }

    // Navigation by attraction: no route is ever drawn.
    let stopsX: [CGFloat] = [375, 375, 375, 555, 555]
    let stopsY: [CGFloat] = [1325, 1155, 985, 985, 1155]
    let jumpAt = [90, 108, 126, 150]
    var idx = 0
    var tp = CGPoint(x: stopsX[0], y: stopsY[0])
    var leanX: CGFloat = 0, leanY: CGFloat = 0
    for (i, at) in jumpAt.enumerated() {
        guard f >= at else { break }
        let p = ease(q(f, at, 6))
        tp = CGPoint(x: stopsX[i] + (stopsX[i + 1] - stopsX[i]) * p,
                     y: stopsY[i] + (stopsY[i + 1] - stopsY[i]) * p)
        if p < 1 {
            leanX = (stopsX[i + 1] - stopsX[i]) * 0.001
            leanY = (stopsY[i + 1] - stopsY[i]) * 0.001
        }
        idx = i + 1
    }
    // Destination door block pops open.
    if idx >= 4 {
        let d = back(q(f, 158, 18), 2.0)
        sRect(c, CGRect(x: 555 - 34, y: 1155 - 6, width: 68, height: 78 * d), 6, oRGB("#B3182B"))
        sRect(c, CGRect(x: 555 - 26, y: 1155 + 2, width: 52, height: 62 * d), 4, oRGB("#FFD98A"))
    }
    for j in 0..<4 {
        let t = CGFloat(j) * 0.16
        let q2 = CGPoint(x: tp.x - leanX * 700 * t, y: tp.y - leanY * 700 * t)
        sEllipse(c, q2, 36 - CGFloat(j) * 7, 36 - CGFloat(j) * 7,
                 oRGB("#0D4FA8", 0.55 - CGFloat(j) * 0.13))
    }
    sEllipse(c, tp, 38, 38, oRGB("#0D4FA8"))
    sEllipse(c, tp, 16, 16, oRGB("#FFFFFF"))

    caption(c, s8(r, "line1"), f: f, at: 126)
}

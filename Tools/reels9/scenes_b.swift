// Set 9, batch B: ids 31-40.
//
// Philippines, Burkina Faso, Poland, United Arab Emirates, Thailand, Madagascar, Slovenia, Nepal,
// Guatemala, Armenia. Ten one-off scenes. Each one is built so the animation IS the fact: a bead
// that only reaches the right street when the chin is at the right height, a world state run
// forward and all the way back, a word that dams a return channel, a pendulum stopped by its own
// target, a foot that aborts, a crust that lifts itself off the clay, three arrangements of legs
// of which only one can walk, a taint that crosses every joint but not an air gap, a carpet
// manufactured and then licensed away, and a handshake cut by a plane.
//
// Everything here is local to this file. Shared furniture comes from reels8/core.swift,
// artkit.swift, scenes.swift, ollie.swift and flags.swift and is never edited.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Local helpers (suffix B, so no other batch can clash)

/// Linear blend between two sRGB colours.
private func mixB(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let x = min(1, max(0, t))
    guard let ca = a.components, let cb = b.components, ca.count >= 3, cb.count >= 3 else { return b }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * x, green: ca[1] + (cb[1] - ca[1]) * x,
                   blue: ca[2] + (cb[2] - ca[2]) * x, alpha: a.alpha + (b.alpha - a.alpha) * x)
}

/// Drain a colour toward its own luminance. Used wherever a lane or a vessel "fails".
private func greyB(_ col: CGColor, _ t: CGFloat) -> CGColor {
    guard let cc = col.components, cc.count >= 3 else { return col }
    let l = cc[0] * 0.3 + cc[1] * 0.59 + cc[2] * 0.11
    return mixB(col, CGColor(srgbRed: l, green: l, blue: l, alpha: col.alpha), t)
}

/// Clip to a y-DOWN rect.
private func clipB(_ c: CGContext, _ r: CGRect) {
    c.addRect(CGRect(x: r.minX, y: CH - r.maxY, width: r.width, height: r.height)); c.clip()
}

/// Stroke a y-DOWN polyline.
private func strokeB(_ c: CGContext, _ pts: [CGPoint], _ w: CGFloat, _ col: CGColor,
                     dash: [CGFloat]? = nil) {
    guard pts.count > 1 else { return }
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round); c.setLineJoin(.round)
    if let dash { c.setLineDash(phase: 0, lengths: dash) }
    c.move(to: CGPoint(x: pts[0].x, y: CH - pts[0].y))
    for p in pts.dropFirst() { c.addLine(to: CGPoint(x: p.x, y: CH - p.y)) }
    c.strokePath()
    c.restoreGState()
}

/// A y-DOWN quadratic stroke, for streams and spouts.
private func curveB(_ c: CGContext, _ a: CGPoint, _ ctrl: CGPoint, _ b: CGPoint, _ w: CGFloat,
                    _ col: CGColor) {
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round)
    c.move(to: CGPoint(x: a.x, y: CH - a.y))
    c.addQuadCurve(to: CGPoint(x: b.x, y: CH - b.y), control: CGPoint(x: ctrl.x, y: CH - ctrl.y))
    c.strokePath()
    c.restoreGState()
}

/// Point a fraction `t` along a y-DOWN polyline, by arc length.
private func alongB(_ pts: [CGPoint], _ t: CGFloat) -> CGPoint {
    guard pts.count > 1 else { return pts.first ?? .zero }
    var segs: [CGFloat] = [], total: CGFloat = 0
    for i in 1..<pts.count {
        let d = hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)
        segs.append(d); total += d
    }
    var want = min(1, max(0, t)) * total
    for i in 0..<segs.count {
        if want <= segs[i] || i == segs.count - 1 {
            let k = segs[i] < 0.01 ? 0 : min(1, want / segs[i])
            return CGPoint(x: pts[i].x + (pts[i + 1].x - pts[i].x) * k,
                           y: pts[i].y + (pts[i + 1].y - pts[i].y) * k)
        }
        want -= segs[i]
    }
    return pts[pts.count - 1]
}

// Local-space drawing, for use INSIDE a translated / rotated context. These do NOT flip y, so
// author the prop in y-UP local units: positive y is up.
private func lEllB(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat,
                   _ col: CGColor) {
    c.setFillColor(col)
    c.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
}

private func lRectB(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                    _ rad: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(roundedRect: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h),
                     cornerWidth: rad, cornerHeight: rad, transform: nil))
    c.fillPath()
}

private func lPolyB(_ c: CGContext, _ pts: [CGPoint], _ col: CGColor) {
    guard let first = pts.first else { return }
    c.setFillColor(col); c.move(to: first)
    for q in pts.dropFirst() { c.addLine(to: q) }
    c.closePath(); c.fillPath()
}

private func lLineB(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor) {
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round)
    c.move(to: a); c.addLine(to: b); c.strokePath()
}

/// A faceless standing figure: dome head, capsule torso, two legs. `arms` lifts both arms.
private func pFigureB(_ c: CGContext, x: CGFloat, base: CGFloat, h: CGFloat, col: CGColor,
                      arms: CGFloat = 0, stride: CGFloat = 0) {
    let hw = h * 0.21
    let headR = h * 0.15
    let torsoTop = base - h + headR * 2.2
    sRect(c, CGRect(x: x - hw / 2, y: torsoTop, width: hw, height: base - torsoTop - h * 0.24),
          hw * 0.42, col)
    sEllipse(c, CGPoint(x: x, y: base - h + headR), headR, headR * 1.04, col)
    let legTop = base - h * 0.27
    sLine(c, CGPoint(x: x - hw * 0.24, y: legTop),
          CGPoint(x: x - hw * 0.32 - stride * h * 0.11, y: base), h * 0.082, col)
    sLine(c, CGPoint(x: x + hw * 0.24, y: legTop),
          CGPoint(x: x + hw * 0.32 + stride * h * 0.11, y: base), h * 0.082, col)
    let sy = torsoTop + h * 0.10
    let ax = hw * 0.62 + h * 0.10 * (1 - arms)
    let ay = sy + h * 0.30 - h * 0.54 * arms
    sLine(c, CGPoint(x: x - hw * 0.44, y: sy), CGPoint(x: x - ax, y: ay), h * 0.075, col)
    sLine(c, CGPoint(x: x + hw * 0.44, y: sy), CGPoint(x: x + ax, y: ay), h * 0.075, col)
}

// MARK: - 31 Philippines — chin-chute

private let chuteYB: [CGFloat] = [760, 960, 1160]
private let basketXB: [CGFloat] = [940, 760, 560]

private func pTroughB(_ i: Int) -> [CGPoint] {
    switch i {
    case 0: return [CGPoint(x: 430, y: 760), CGPoint(x: 880, y: 796), CGPoint(x: 880, y: 880),
                    CGPoint(x: 660, y: 918), CGPoint(x: 660, y: 1006), CGPoint(x: 940, y: 1052),
                    CGPoint(x: 940, y: 1240)]
    case 1: return [CGPoint(x: 430, y: 960), CGPoint(x: 566, y: 994), CGPoint(x: 566, y: 1090),
                    CGPoint(x: 760, y: 1130), CGPoint(x: 760, y: 1240)]
    default: return [CGPoint(x: 430, y: 1160), CGPoint(x: 562, y: 1186), CGPoint(x: 506, y: 1214),
                     CGPoint(x: 560, y: 1240)]
    }
}

/// Featureless dome head in profile facing right, with a lip lozenge that compresses to an oval.
private func pHeadChinB(_ c: CGContext, at p: CGPoint, purse: CGFloat, bone: CGColor,
                        lip: CGColor) {
    sRect(c, CGRect(x: p.x - 46, y: p.y + 60, width: 78, height: 110), 18, aShade(bone, 0.86))
    sEllipse(c, CGPoint(x: p.x, y: p.y - 22), 86, 90, bone)
    sPoly(c, [CGPoint(x: p.x - 64, y: p.y + 4), CGPoint(x: p.x + 50, y: p.y - 10),
              CGPoint(x: p.x + 74, y: p.y + 52), CGPoint(x: p.x + 16, y: p.y + 98),
              CGPoint(x: p.x - 50, y: p.y + 70)], bone)
    sEllipse(c, CGPoint(x: p.x + 4, y: p.y + 26), 68, 58, bone)
    sPoly(c, [CGPoint(x: p.x + 48, y: p.y - 32), CGPoint(x: p.x + 98, y: p.y + 2),
              CGPoint(x: p.x + 50, y: p.y + 10)], bone)
    sEllipse(c, CGPoint(x: p.x + 26, y: p.y - 42), 11, 11, aShade(bone, 0.40))
    let lw = 34 - 19 * purse, lh = 14 + 20 * purse
    sEllipse(c, CGPoint(x: p.x + 66 + 14 * purse, y: p.y + 34), lw, lh, lip)
    sEllipse(c, CGPoint(x: p.x + 66 + 14 * purse, y: p.y + 34), lw * 0.44, lh * 0.38,
             aShade(lip, 0.5))
}

private func pBasketB(_ c: CGContext, x: CGFloat, kind: Int, lit: CGFloat, red: CGColor,
                      gold: CGColor) {
    let top: CGFloat = 1240, bot: CGFloat = 1340
    let rim = mixB(red, gold, lit)
    if lit > 0.02 { aRays(c, at: CGPoint(x: x, y: top + 50), count: 14, radius: 180 * lit,
                          colour: gold.copy(alpha: 0.20 * lit) ?? gold, spin: 0.3) }
    sRect(c, CGRect(x: x - 76, y: top, width: 152, height: bot - top), 14,
          mixB(oRGB("#0A1830"), gold, lit * 0.34))
    let ink = mixB(oRGB("#9FB6D2"), oRGB("#2A1B14"), lit)
    switch kind {
    case 0:
        sRect(c, CGRect(x: x - 24, y: top + 30, width: 48, height: 56), 5, ink)
        sPoly(c, [CGPoint(x: x - 32, y: top + 30), CGPoint(x: x, y: top - 8),
                  CGPoint(x: x + 32, y: top + 30)], ink)
        sRect(c, CGRect(x: x - 5, y: top - 40, width: 10, height: 34), 5, ink)
        sRect(c, CGRect(x: x - 17, y: top - 28, width: 34, height: 9), 4, ink)
    case 1:
        sRect(c, CGRect(x: x - 52, y: top + 28, width: 104, height: 46), 9, ink)
        sRect(c, CGRect(x: x - 36, y: top + 6, width: 72, height: 26), 7, ink)
        sEllipse(c, CGPoint(x: x - 30, y: top + 80), 13, 13, ink)
        sEllipse(c, CGPoint(x: x + 30, y: top + 80), 13, 13, ink)
    default:
        sPoly(c, [CGPoint(x: x - 60, y: top + 34), CGPoint(x: x, y: top - 4),
                  CGPoint(x: x + 60, y: top + 34)], ink)
        sRect(c, CGRect(x: x - 50, y: top + 34, width: 100, height: 13), 5, ink)
        sRect(c, CGRect(x: x - 38, y: top + 54, width: 76, height: 28), 6, ink)
    }
    c.saveGState()
    c.setStrokeColor(rim); c.setLineWidth(10 + 6 * lit); c.setLineJoin(.round)
    c.addPath(CGPath(roundedRect: CGRect(x: x - 76, y: CH - bot, width: 152, height: bot - top),
                     cornerWidth: 14, cornerHeight: 14, transform: nil))
    c.strokePath(); c.restoreGState()
}

func sceneChinChute(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#0F233D"), accent = c8(r, "accent", "#2C79DD")
    let bone = oRGB("#F3ECDF"), gold = oRGB("#FFC53D"), red = oRGB("#D8353F")
    ground(c, deep: deep, accent: accent, f: f, pattern: .grid)
    headline(c, s8(r, "headline"), f: f)

    let draw = ease(q(f, -10, 22))
    sRect(c, CGRect(x: 390, y: 1340 - 720 * draw, width: 640, height: 720 * draw), 26,
          mixB(deep, oRGB("#173762"), 0.95))
    sRect(c, CGRect(x: 390, y: 620, width: 640 * draw, height: 13), 6, oRGB("#2E5589"))
    sRect(c, CGRect(x: 60, y: 1340, width: 990 * draw, height: 18), 9, bone)

    let basketLit: [CGFloat] = [ease(q(f, 168, 12)), ease(q(f, 96, 12)), 0]
    for i in 0..<3 {
        let pts = pTroughB(i)
        let d = ease(q(f, -12 + i * 5, 22))
        c.saveGState(); c.setAlpha(d)
        strokeB(c, pts, 44, oRGB("#08152B"))
        strokeB(c, pts, 28, mixB(bone, deep, 0.26))
        strokeB(c, pts, 9, oRGB("#08152B", 0.45))
        c.restoreGState()
        let my = chuteYB[i]
        sRect(c, CGRect(x: 394, y: my - 44, width: 70, height: 88), 13, oRGB("#08152B"))
        sRect(c, CGRect(x: 401, y: my - 36, width: 56, height: 72), 10,
              mixB(mixB(bone, deep, 0.12), gold, basketLit[i] * 0.55))
        pBasketB(c, x: basketXB[i], kind: i, lit: basketLit[i], red: red, gold: gold)
    }

    // Slider rail and the head that rides it. Its height on the rail is the chin.
    sRect(c, CGRect(x: 241, y: 690, width: 18, height: 560), 9, mixB(bone, deep, 0.45))
    for y in chuteYB { sRect(c, CGRect(x: 224, y: y - 6, width: 52, height: 12), 6, bone) }
    let headY = 960 - 200 * easeIO(q(f, 96, 34))
    let purse = min(1, pulse(q(f, 54, 16)) + pulse(q(f, 132, 14)))
    pHeadChinB(c, at: CGPoint(x: 250, y: headY), purse: purse, bone: bone, lip: red)
    sRect(c, CGRect(x: 228, y: headY - 30, width: 44, height: 60), 12, aShade(bone, 0.72))

    // The tool this country does not reach for.
    let stuck = CGPoint(x: 392, y: 1064)
    let fRise = ease(q(f, 30, 12)), fPush = pulse(q(f, 42, 12)), fDie = ease(q(f, 50, 14))
    if fRise > 0.01 && fDie < 0.99 {
        let fy = 1420 - 356 * fRise + 320 * fDie
        let col = mixB(oRGB("#E4E0D6"), oRGB("#61697A"), fDie)
        c.saveGState(); c.setAlpha(1 - fDie * 0.9)
        sRect(c, CGRect(x: 96, y: fy + 22, width: 84, height: 320), 26, aShade(col, 0.78))
        sRect(c, CGRect(x: 108, y: fy - 28, width: 232 + 30 * fPush, height: 56), 28, col)
        sEllipse(c, CGPoint(x: 344 + 30 * fPush, y: fy), 22, 22, aShade(col, 0.86))
        c.restoreGState()
        if fPush > 0.35 && fDie < 0.25 {
            for k in 0..<3 {
                sLine(c, CGPoint(x: 424 + CGFloat(k) * 16, y: 1032 + CGFloat(k) * 22),
                      CGPoint(x: 452 + CGFloat(k) * 16, y: 1018 + CGFloat(k) * 22), 7,
                      oRGB("#FFFFFF", 0.55 * fPush))
            }
        }
    }
    // The bead the finger cannot budge never moves a single pixel.
    if f > 24 {
        sRect(c, CGRect(x: 368, y: 1090, width: 50, height: 12), 6, mixB(bone, deep, 0.4))
        sEllipse(c, stuck, 24, 24, f > 64 ? mixB(gold, oRGB("#6C7382"), 0.6) : gold)
    }

    // Dotted routes hold on the wall behind everything that follows.
    if f > 96 { strokeB(c, pTroughB(1), 8, gold.copy(alpha: 0.5) ?? gold, dash: [10, 16]) }
    if f > 168 { strokeB(c, pTroughB(0), 8, gold.copy(alpha: 0.5) ?? gold, dash: [10, 16]) }

    func runB(_ start: Int, _ trough: Int, _ fromY: CGFloat) {
        guard f >= start else { return }
        let rel = q(f, start, 8), fall = q(f, start + 8, 32)
        var p: CGPoint
        if fall <= 0 { p = CGPoint(x: 334 + 96 * ease(rel), y: fromY + 32 - 32 * ease(rel)) }
        else { p = alongB(pTroughB(trough), ease(fall)) }
        let rattle = (fall > 0 && fall < 1) ? sin(CGFloat(f) * 0.9) * 7 : 0
        sEllipse(c, CGPoint(x: p.x, y: p.y + rattle), 27, 27, oRGB("#08152B", 0.45))
        sEllipse(c, CGPoint(x: p.x, y: p.y + rattle), 24, 24, gold)
        sEllipse(c, CGPoint(x: p.x - 7, y: p.y - 8 + rattle), 8, 8, oRGB("#FFF3CF"))
    }
    runB(62, 1, 960)
    runB(140, 0, 760)

    // Travellers set off for the lit tower.
    if f > 158 {
        for k in 0..<2 {
            let t = ease(q(f, 162 + k * 9, 40))
            pFigureB(c, x: 150 + CGFloat(k) * 96 + 240 * t, base: 1340, h: 116, col: bone,
                     stride: sin(CGFloat(f) * 0.35 + CGFloat(k) * 2))
        }
    }
    caption(c, s8(r, "line1"), f: f, at: 116)
}

// MARK: - 32 Burkina Faso — bolt-return

private func pHorseB(_ c: CGContext, x: CGFloat, base: CGFloat, lift: CGFloat, tail: CGFloat,
                     col: CGColor, saddle: CGColor) {
    let bodyY = base - 200
    sRect(c, CGRect(x: x - 130, y: bodyY - 60, width: 260, height: 120), 56, col)
    sPoly(c, [CGPoint(x: x + 78, y: bodyY - 52), CGPoint(x: x + 152, y: bodyY - 196),
              CGPoint(x: x + 198, y: bodyY - 182), CGPoint(x: x + 132, y: bodyY - 18)], col)
    sRect(c, CGRect(x: x + 152, y: bodyY - 216, width: 100, height: 48), 20, col)
    sPoly(c, [CGPoint(x: x + 160, y: bodyY - 214), CGPoint(x: x + 150, y: bodyY - 256),
              CGPoint(x: x + 184, y: bodyY - 214)], col)
    sEllipse(c, CGPoint(x: x + 238, y: bodyY - 186), 10, 8, oRGB("#0F0C12"))
    sLine(c, CGPoint(x: x - 92, y: bodyY + 40), CGPoint(x: x - 106, y: base), 26, col)
    sLine(c, CGPoint(x: x - 52, y: bodyY + 40), CGPoint(x: x - 66, y: base), 22, col)
    for k in 0..<2 {
        let sx = x + 78 - CGFloat(k) * 34
        let a = -0.10 - lift * 1.30 - CGFloat(k) * 0.16
        let len: CGFloat = 190
        let kx = sx + sin(a) * len * 0.55, ky = bodyY + 40 + cos(a) * len * 0.55
        let tx = kx + sin(a + 0.7 * lift) * len * 0.5, ty = ky + cos(a + 0.7 * lift) * len * 0.5
        sLine(c, CGPoint(x: sx, y: bodyY + 34), CGPoint(x: kx, y: ky), 24 - CGFloat(k) * 3, col)
        sLine(c, CGPoint(x: kx, y: ky), CGPoint(x: tx, y: ty), 20 - CGFloat(k) * 3, col)
    }
    sPoly(c, [CGPoint(x: x - 42, y: bodyY - 62), CGPoint(x: x + 52, y: bodyY - 62),
              CGPoint(x: x + 36, y: bodyY - 8), CGPoint(x: x - 30, y: bodyY - 8)], saddle)
    sRect(c, CGRect(x: x - 46, y: bodyY - 86, width: 28, height: 32), 13, saddle)
    strokeB(c, [CGPoint(x: x - 126, y: bodyY - 48),
                CGPoint(x: x - 170 + tail * 18, y: bodyY + 10),
                CGPoint(x: x - 152 + tail * 30, y: bodyY + 78)], 22, col)
}

func sceneBoltReturn(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#DD462C")
    let out = (ease(q(f, 30, 12)) + ease(q(f, 45, 12)) + ease(q(f, 60, 15))) / 3
    let ret = (ease(q(f, 93, 12)) + ease(q(f, 108, 12)) + ease(q(f, 123, 15))) / 3
    let u = max(0, out - ret)                                  // the one master number
    let indigo = oRGB("#141C4A"), fire = mixB(oRGB("#E24A1E"), accent, 0.4)

    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, mixB(oRGB("#0D1130"), oRGB("#4E1710"), u))
    sRect(c, CGRect(x: 0, y: 430, width: CW, height: 570), 0, mixB(indigo, fire, u))
    aHalftone(c, CGRect(x: 0, y: 740, width: CW, height: 260),
              colour: mixB(oRGB("#3A2E7A"), oRGB("#FFC24A"), u).copy(alpha: 0.5)!,
              pitch: 26, angle: 0, from: 0.05, to: 0.95)
    let sunY = 960 - 150 * u
    sEllipse(c, CGPoint(x: 890, y: sunY), 78 + 22 * u, 78 + 22 * u,
             mixB(oRGB("#EFE3B6"), oRGB("#FFE27A"), u))
    aRays(c, at: CGPoint(x: 890, y: sunY), count: 18, radius: 460,
          colour: oRGB("#FFD98A", 0.05 + 0.12 * u), spin: CGFloat(f) * 0.004)
    for i in 0..<26 {
        let sx = 30 + sRnd(i * 5) * 1020, sy = 450 + sRnd(i * 9) * 420
        let tw = 0.5 + 0.5 * abs(sin(CGFloat(f) * 0.06 + sRnd(i * 3) * 6))
        sEllipse(c, CGPoint(x: sx, y: sy), 4, 4, oRGB("#FFF6EC", (1 - u) * 0.55 * tw))
    }
    headline(c, s8(r, "headline"), f: f)

    // Ground runs to the bottom of the frame, so nothing is ever a black band.
    sRect(c, CGRect(x: 0, y: 1000, width: CW, height: 920), 0,
          mixB(oRGB("#6A421F"), oRGB("#874A1D"), u))
    sRect(c, CGRect(x: 0, y: 1000, width: CW, height: 26), 0,
          mixB(oRGB("#8E5F2C"), oRGB("#B36527"), u))
    aPattern(c, CGRect(x: 0, y: 1026, width: CW, height: 894), .dots, ink: oRGB("#000000", 0.05),
             scale: 1.4)

    // Mud wall, lifted clear of the ground tone.
    let wallD = ease(q(f, -8, 22))
    sRect(c, CGRect(x: 0, y: 1010 - 280 * wallD, width: 430, height: 280 * wallD), 12,
          mixB(oRGB("#D2A059"), oRGB("#E7AC4D"), u))
    sRect(c, CGRect(x: 0, y: 1010 - 280 * wallD, width: 430 * wallD, height: 16), 8,
          mixB(oRGB("#F0D5A0"), oRGB("#FFD68C"), u))
    for k in 0..<5 {
        sLine(c, CGPoint(x: 0, y: 758 + CGFloat(k) * 52),
              CGPoint(x: 430 * wallD, y: 758 + CGFloat(k) * 52), 5, oRGB("#8A5C29", 0.5))
        sLine(c, CGPoint(x: 90 + CGFloat(k) * 84, y: 758 + CGFloat(k % 2) * 52),
              CGPoint(x: 90 + CGFloat(k) * 84, y: 810 + CGFloat(k % 2) * 52), 5,
              oRGB("#8A5C29", 0.5))
    }

    // The ruler: a seated cloaked mass on his step.
    let crimson = oRGB("#8E1226"), goldTrim = oRGB("#E9B444")
    sEllipse(c, CGPoint(x: 210, y: 1322), 190, 26, oRGB("#000000", 0.26))
    sRect(c, CGRect(x: 46, y: 1250, width: 320, height: 66), 10, oRGB("#A46F31"))
    sPoly(c, [CGPoint(x: 78, y: 1250), CGPoint(x: 142, y: 1072), CGPoint(x: 278, y: 1072),
              CGPoint(x: 342, y: 1250)], crimson)
    sRect(c, CGRect(x: 78, y: 1220, width: 264, height: 24), 12, goldTrim)
    sEllipse(c, CGPoint(x: 210, y: 1054), 76, 50, crimson)
    sEllipse(c, CGPoint(x: 210, y: 1000), 52, 54, oRGB("#3A2118"))
    sRect(c, CGRect(x: 150, y: 962, width: 120, height: 28), 13, goldTrim)
    sLine(c, CGPoint(x: 142, y: 1136), CGPoint(x: 278, y: 1136), 12, goldTrim)
    sLine(c, CGPoint(x: 342, y: 1146), CGPoint(x: 408, y: 1214), 24, crimson)

    // Gate: posts and one hinged leaf, geared to the same number.
    sRect(c, CGRect(x: 700, y: 850, width: 54, height: 502), 8, oRGB("#7A5122"))
    sRect(c, CGRect(x: 1026, y: 850, width: 54, height: 502), 8, oRGB("#7A5122"))
    let leafW = 272 * (1 - 0.86 * u)
    sRect(c, CGRect(x: 1026 - leafW, y: 872, width: leafW, height: 478), 8,
          mixB(oRGB("#5E3A18"), oRGB("#7B461B"), u))
    for k in 0..<4 {
        let lx = 1026 - leafW + leafW * (CGFloat(k) + 0.5) / 4
        sLine(c, CGPoint(x: lx, y: 888), CGPoint(x: lx, y: 1334), 7, oRGB("#3E2510", 0.7))
    }

    // Horse and its shadow. The shadow is the only thing that does not come back.
    let notch = 100 * easeIO(q(f, 150, 20))
    sEllipse(c, CGPoint(x: 540 + notch, y: 1364), 156, 28, oRGB("#000000", 0.32))
    if notch > 6 {
        strokeB(c, [CGPoint(x: 386, y: 1364), CGPoint(x: 540, y: 1364)], 5,
                oRGB("#FFF6EC", 0.4), dash: [10, 12])
        sLine(c, CGPoint(x: 386, y: 1344), CGPoint(x: 386, y: 1384), 5, oRGB("#FFF6EC", 0.55))
    }
    pHorseB(c, x: 540, base: 1350, lift: u, tail: sin(CGFloat(f) * 0.11),
            col: oRGB("#2B2530"), saddle: mixB(oRGB("#C0392B"), goldTrim, 0.35))

    // The bolt: the driver itself, riding a slot plate so it reads as a mechanism.
    sRect(c, CGRect(x: 470, y: 796, width: 630, height: 66), 28, oRGB("#3A2A12"))
    sRect(c, CGRect(x: 484, y: 810, width: 604, height: 12), 6, oRGB("#241806"))
    let headX = 700 + 340 * u
    sRect(c, CGRect(x: headX - 336, y: 806, width: 336, height: 48), 24, oRGB("#C9922F"))
    sRect(c, CGRect(x: headX - 328, y: 812, width: 320, height: 14), 7, oRGB("#F1D076"))
    sEllipse(c, CGPoint(x: headX, y: 830), 36, 36, oRGB("#E4B44A"))
    sEllipse(c, CGPoint(x: headX - 8, y: 821), 13, 13, oRGB("#FFF0C2"))
    sRect(c, CGRect(x: 546, y: 784, width: 86, height: 92), 14, oRGB("#8B6B24"))
    sRect(c, CGRect(x: 560, y: 798, width: 58, height: 64), 10, oRGB("#2E2107"))

    // Five elders arrive, plant, lean, and leave.
    let inP = easeIO(q(f, 75, 18)), offP = easeIO(q(f, 138, 18))
    if inP > 0.01 && offP < 0.99 {
        for k in 0..<5 {
            let home = 786 + CGFloat(k) * 76
            let x = 1280 + (home - 1280) * inP + (1280 - home) * offP
            let leaning: CGFloat = (f >= 93 && f < 138) ? 1 : 0
            pFigureB(c, x: x, base: 1350, h: 292 + CGFloat(k % 2) * 26,
                     col: k % 2 == 0 ? oRGB("#FBF3E2") : oRGB("#A8834F"),
                     arms: 0.55 + 0.45 * leaning,
                     stride: (inP < 1 || offP > 0) ? sin(CGFloat(f) * 0.4 + CGFloat(k)) : 0)
        }
    }
    for i in 0..<18 {
        let dx = (CGFloat(f) * (0.7 + sRnd(i * 3)) + sRnd(i * 7) * 1100)
            .truncatingRemainder(dividingBy: 1140) - 40
        sEllipse(c, CGPoint(x: dx, y: 1120 + sRnd(i * 11) * 260), 7 + sRnd(i * 5) * 9, 4,
                 oRGB("#FFE9C4", 0.16))
    }
    caption(c, s8(r, "line1"), f: f, at: 128)
}

// MARK: - 33 Poland — change-gate

/// Local-space coin, for use inside a translated / rotated context.
private func pCoinB(_ c: CGContext, rad: CGFloat, spin: CGFloat, brass: CGColor) {
    lEllB(c, 0, -6, rad, rad, oRGB("#3A0C14", 0.5))
    lEllB(c, 0, 0, rad, rad, brass)
    lEllB(c, 0, 0, rad * 0.68, rad * 0.68, aShade(brass, 0.80))
    lLineB(c, CGPoint(x: cos(spin) * rad * 0.36, y: sin(spin) * rad * 0.36),
           CGPoint(x: -cos(spin) * rad * 0.36, y: -sin(spin) * rad * 0.36), 8, aTint(brass, 0.55))
}

func sceneChangeGate(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D0F21"), accent = c8(r, "accent", "#DD2C4A")
    let brass = oRGB("#E0A63A"), crimson = oRGB("#B41B33"), white = oRGB("#F4EDE3")
    ground(c, deep: deep, accent: accent, f: f, pattern: .stripes)
    headline(c, s8(r, "headline"), f: f)

    // Shelf behind the counter, so the band under the headline carries something.
    sRect(c, CGRect(x: 40, y: 486, width: 1000, height: 254), 18, oRGB("#5A1524"))
    sRect(c, CGRect(x: 40, y: 620, width: 1000, height: 14), 7, oRGB("#8B2436"))
    sRect(c, CGRect(x: 40, y: 726, width: 1000, height: 14), 7, oRGB("#8B2436"))
    for k in 0..<9 {
        let jx = 92 + CGFloat(k) * 112
        let h: CGFloat = 62 + sRnd(k * 7) * 46
        sRect(c, CGRect(x: jx, y: 620 - h, width: 66, height: h), 10,
              mixB(oRGB("#D8C6A6"), brass, sRnd(k * 3)))
        sRect(c, CGRect(x: jx + 20, y: 620 - h - 18, width: 26, height: 20), 6, oRGB("#7A2436"))
        let h2: CGFloat = 44 + sRnd(k * 11) * 46
        sRect(c, CGRect(x: jx + 6, y: 726 - h2, width: 54, height: h2), 9,
              mixB(oRGB("#E7DCC6"), crimson, sRnd(k * 5) * 0.5))
    }

    // Counter slab with its two channels.
    sRect(c, CGRect(x: 40, y: 760, width: 1000, height: 680), 30, white)
    sRect(c, CGRect(x: 40, y: 760, width: 1000, height: 22), 11, aShade(white, 0.88))
    sRect(c, CGRect(x: 60, y: 812, width: 940, height: 100), 22, oRGB("#7A0E1E"))
    sRect(c, CGRect(x: 60, y: 826, width: 940, height: 74), 18, crimson)
    sRect(c, CGRect(x: 150, y: 1172, width: 860, height: 116), 24, oRGB("#7A0E1E"))
    sRect(c, CGRect(x: 150, y: 1186, width: 860, height: 90), 20, crimson)
    sRect(c, CGRect(x: 950, y: 790, width: 68, height: 140), 12, oRGB("#1B0810"))
    sRect(c, CGRect(x: 950, y: 930, width: 68, height: 254), 12, oRGB("#2B0C16"))
    sText(c, "KASA", sFont(34, .heavy), aShade(crimson, 0.5), cx: 690, top: 1000, width: 300)
    sRect(c, CGRect(x: 600, y: 1058, width: 180, height: 8), 4, aShade(white, 0.9))

    // Purse at the return end.
    let shut1 = f < 132 ? ease(q(f, 112, 16)) : 0
    let shut2 = ease(q(f, 184, 12))
    let flap = max(shut1, shut2)
    sRect(c, CGRect(x: 46, y: 1132, width: 170, height: 200), 30, oRGB("#6E1424"))
    sRect(c, CGRect(x: 62, y: 1162, width: 138, height: 152), 22, oRGB("#3E0B14"))
    c.saveGState()
    c.translateBy(x: 208, y: CH - 1146); c.rotate(by: -1.2 * (1 - flap))
    lRectB(c, -78, -20, 174, 40, 18, oRGB("#8C1A2C"))
    lEllB(c, -152, -20, 15, 15, brass)
    c.restoreGState()
    let banked = f > 150 ? min(6, max(0, (f - 152) / 7)) : 0
    for k in 0..<banked {
        sEllipse(c, CGPoint(x: 92 + CGFloat(k % 3) * 40, y: 1292 - CGFloat(k / 3) * 34), 19, 19,
                 brass)
    }

    // Beat one: the banknote goes in.
    let noteT = ease(q(f, -8, 40))
    if noteT < 1 {
        let nx = -260 + 1200 * noteT
        sRect(c, CGRect(x: nx, y: 832, width: 240, height: 74), 9, oRGB("#EFE6D2"))
        sRect(c, CGRect(x: nx + 14, y: 846, width: 212, height: 46), 6, oRGB("#C9BFA6", 0.7))
        for k in 0..<4 {
            let cx = nx + 20 + CGFloat(k % 2) * 194, cy: CGFloat = 840 + CGFloat(k / 2) * 48
            sRect(c, CGRect(x: cx, y: cy, width: 26, height: 5), 2, crimson)
            sRect(c, CGRect(x: cx, y: cy, width: 5, height: 18), 2, crimson)
        }
    }

    // The chip. Deliberately identical on both runs; only its landing frame differs.
    func chipB(_ cx: CGFloat, _ cy: CGFloat, _ alpha: CGFloat) {
        guard alpha > 0.01 else { return }
        c.saveGState(); c.setAlpha(alpha)
        sRect(c, CGRect(x: cx - 176, y: cy - 64, width: 352, height: 140), 22, oRGB("#5A0A18"))
        sRect(c, CGRect(x: cx - 170, y: cy - 72, width: 340, height: 140), 22, crimson)
        sRect(c, CGRect(x: cx - 170, y: cy - 72, width: 340, height: 20), 10, aTint(crimson, 0.3))
        let word = s8(r, "phrase").isEmpty ? "Dziękuję" : s8(r, "phrase")
        let wf = fit(word, .heavy, width: 300, maxH: 76, from: 62, to: 30)
        sText(c, word, wf, white, cx: cx, top: cy - 42, width: 320)
        c.restoreGState()
    }

    let faceX: CGFloat = 508
    if f < 132 {
        // Run one: coins roll left, the chip dams them, everything drains back into the till.
        let backT = easeIO(q(f, 96, 32))
        for k in 0..<6 {
            let sp = 36 + k * 4
            guard f >= sp else { continue }
            var x = 970 - 9.0 * CGFloat(f - sp)
            let stop = faceX + 46 + CGFloat(k) * 92
            x = max(stop, x)
            if k == 0 && f > 74 && f < 86 { x += 30 * pulse(q(f, 74, 12)) }
            x += (1000 - x) * backT
            c.saveGState()
            c.translateBy(x: x, y: CH - 1230); c.rotate(by: 0.55 * backT)
            pCoinB(c, rad: 44, spin: -CGFloat(f) * 0.16, brass: brass)
            c.restoreGState()
        }
        if f >= 66 {
            let drop = back(q(f, 66, 16))
            let lift = ease(q(f, 118, 14))
            chipB(332, 1146 - 900 * (1 - drop) - 760 * lift, 1)
            if f > 74 && f < 112 {
                sLine(c, CGPoint(x: faceX, y: 1192), CGPoint(x: faceX, y: 1268), 9,
                      oRGB("#FFF6EC", 0.75 * (1 - q(f, 94, 18))))
            }
        }
    } else {
        // Run two: the same chip, one second later.
        for k in 0..<6 {
            let sp = 136 + k * 2
            guard f >= sp else { continue }
            let x = 970 - 18.0 * CGFloat(f - sp)
            guard x > 168 else { continue }
            c.saveGState()
            c.translateBy(x: x, y: CH - 1230)
            pCoinB(c, rad: 44, spin: -CGFloat(f) * 0.22, brass: brass)
            c.restoreGState()
        }
        // Held clear of the floor until the last coin is past, then it plants on bare channel.
        let hover = 1078 + 78 * ease(q(f, 182, 12))
        chipB(332, hover, ease(q(f, 144, 14)))
        if f > 184 {
            strokeB(c, [CGPoint(x: 200, y: 1300), CGPoint(x: 462, y: 1300)], 7,
                    oRGB("#FFF6EC", 0.6 * ease(q(f, 186, 8))), dash: [12, 14])
        }
    }
    caption(c, s8(r, "line1"), f: f, at: 118)
}

// MARK: - 34 United Arab Emirates — swing-catch

/// The dallah, hanging nose-down from a pivot at the local origin. Spout tip is at (150, -478).
private func pDallahB(_ c: CGContext, brass: CGColor) {
    lLineB(c, CGPoint(x: 0, y: 0), CGPoint(x: 0, y: -286), 14, oRGB("#3A2B1C"))
    // Spout first, so the body overlaps its root.
    c.setStrokeColor(brass); c.setLineWidth(30); c.setLineCap(.round)
    c.move(to: CGPoint(x: 84, y: -348))
    c.addQuadCurve(to: CGPoint(x: 150, y: -472), control: CGPoint(x: 180, y: -352))
    c.strokePath()
    lEllB(c, 150, -478, 19, 19, aShade(brass, 0.78))
    c.setStrokeColor(brass); c.setLineWidth(22)
    c.move(to: CGPoint(x: -84, y: -308))
    c.addQuadCurve(to: CGPoint(x: -70, y: -428), control: CGPoint(x: -178, y: -366))
    c.strokePath()
    lPolyB(c, [CGPoint(x: -86, y: -300), CGPoint(x: 86, y: -300), CGPoint(x: 106, y: -370),
               CGPoint(x: 80, y: -444), CGPoint(x: -80, y: -444), CGPoint(x: -106, y: -370)], brass)
    lEllB(c, 0, -444, 80, 28, brass)
    lRectB(c, 0, -294, 136, 28, 14, aTint(brass, 0.22))
    lPolyB(c, [CGPoint(x: -22, y: -272), CGPoint(x: 22, y: -272), CGPoint(x: 13, y: -234),
               CGPoint(x: -13, y: -234)], brass)
    lEllB(c, 0, -226, 36, 17, aTint(brass, 0.3))
}

func sceneSwingCatch(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D160F"), accent = c8(r, "accent", "#DD472C")
    let sand = oRGB("#E7D8B8"), bone = oRGB("#F6EEDD")
    let amber = oRGB("#B4661D"), saffron = oRGB("#E7A22B")
    ground(c, deep: deep, accent: accent, f: f, pattern: .arcs)
    headline(c, s8(r, "headline"), f: f)

    sRect(c, CGRect(x: 40, y: 476, width: 1000, height: 984), 40, sand)
    aPattern(c, CGRect(x: 40, y: 476, width: 1000, height: 984), .dots,
             ink: oRGB("#A98F5C", 0.20), scale: 1.3)
    // A run of arches along the top, so the band under the headline is not blank sand.
    for k in 0..<7 {
        let ax = 100 + CGFloat(k) * 144
        c.saveGState()
        c.setStrokeColor(oRGB("#C4A874")); c.setLineWidth(11)
        c.addPath(aArchPath(CGRect(x: ax, y: 512, width: 108, height: 118)))
        c.strokePath(); c.restoreGState()
    }
    sRect(c, CGRect(x: 40, y: 646, width: 1000, height: 12), 6, oRGB("#C4A874"))

    let pivot = CGPoint(x: 540, y: 700)
    let amp: CGFloat = 0.606
    let caught = 130
    func theta(_ n: Int) -> CGFloat { -amp * sin(.pi * 2 * CGFloat(n - 3) / 60) }
    let th = f >= caught ? theta(caught) : theta(f)
    // Page position of a local point on the swinging body, at pendulum angle `a`.
    func swung(_ a: CGFloat, _ lx: CGFloat, _ ly: CGFloat) -> CGPoint {
        CGPoint(x: pivot.x + lx * cos(a) - ly * sin(a), y: pivot.y - (lx * sin(a) + ly * cos(a)))
    }

    sRect(c, CGRect(x: 340, y: 654, width: 400, height: 34), 16, oRGB("#3A2B1C"))
    sRect(c, CGRect(x: 508, y: 676, width: 64, height: 44), 14, oRGB("#3A2B1C"))
    sEllipse(c, pivot, 22, 22, oRGB("#C08A3A"))
    sEllipse(c, CGPoint(x: pivot.x - 5, y: pivot.y - 7), 8, 8, oRGB("#F0D79A"))

    // The arc it keeps, and the arc it will never finish.
    for i in 0...26 {
        let a = -amp + 2 * amp * CGFloat(i) / 26
        let p = swung(a, 150, -478)
        let past = f >= caught && a < th
        sEllipse(c, p, 7, 7, oRGB("#8E7444", past ? 0.14 : 0.44))
    }

    // Table the cup stands on.
    sRect(c, CGRect(x: 190, y: 1306, width: 700, height: 28), 14, oRGB("#8C6A3C"))
    sRect(c, CGRect(x: 236, y: 1334, width: 28, height: 106), 8, oRGB("#6E5029"))
    sRect(c, CGRect(x: 822, y: 1334, width: 28, height: 106), 8, oRGB("#6E5029"))
    sEllipse(c, CGPoint(x: 316, y: 1296), 80, 22, oRGB("#D8C49A"))
    for k in 0..<5 {
        sEllipse(c, CGPoint(x: 278 + CGFloat(k) * 19, y: 1286), 16, 12, oRGB("#7A4A22"))
    }

    var fill: CGFloat = 0
    for pf in [33, 63, 93] where f >= pf { fill = max(0, 1 - CGFloat(f - pf) / 30) }
    if f >= caught { fill = 0 }

    // The cup. Set down at 1.9s, then the wobble that ends it.
    let rest = CGPoint(x: 690, y: 1240)
    var cupP = rest, cupRot: CGFloat = 0
    if f >= 48 && f < 66 { cupP.y = rest.y - 56 * pulse(q(f, 48, 18)) }
    if f >= 116 {
        let lunge = min(1, CGFloat(f - 116) / 14)
        let ret = ease(q(f, 142, 24))
        let k = lunge * (1 - ret)
        cupP = CGPoint(x: rest.x - 120 * k, y: rest.y - 25 * k)
        cupRot = -0.50 * k + (f < caught ? wob(q(f, 116, 14), 0.24, 2) : 0)
    }
    sEllipse(c, CGPoint(x: rest.x, y: rest.y + 74), 128, 30, bone)
    sEllipse(c, CGPoint(x: rest.x, y: rest.y + 70), 100, 22, aShade(bone, 0.9))

    // The pour: a stream on the exact frames the spout is over the cup.
    for pf in [33, 63, 93] where f >= pf && f < pf + 8 {
        let s = q(f, pf, 8)
        let tip = swung(theta(f), 150, -490)
        curveB(c, tip, CGPoint(x: (tip.x + rest.x) / 2, y: tip.y + 40),
               CGPoint(x: rest.x, y: tip.y + 16 + (rest.y - 34 - tip.y) * s), 16, saffron)
        for k in 0..<3 {
            sEllipse(c, CGPoint(x: rest.x - 20 + CGFloat(k) * 20, y: rest.y - 40 + sRnd(k * 7) * 20),
                     6, 6, saffron)
        }
    }

    c.saveGState()
    c.translateBy(x: cupP.x, y: CH - cupP.y); c.rotate(by: cupRot)
    lPolyB(c, [CGPoint(x: -86, y: 58), CGPoint(x: 86, y: 58), CGPoint(x: 60, y: -56),
               CGPoint(x: -60, y: -56)], bone)
    lEllB(c, 0, -56, 60, 16, aShade(bone, 0.86))
    if fill > 0.01 {
        let h = 100 * fill
        c.saveGState()
        c.addPath(CGPath(rect: CGRect(x: -80, y: -52, width: 160, height: 108), transform: nil))
        c.clip()
        lRectB(c, 0, -52 + h / 2, 164, h, 0, amber)
        lEllB(c, 0, -52 + h, 64, 13, aTint(amber, 0.2))
        c.restoreGState()
    }
    lEllB(c, 0, 58, 86, 18, aShade(bone, 0.8))
    c.restoreGState()

    c.saveGState()
    c.translateBy(x: pivot.x, y: CH - pivot.y); c.rotate(by: th)
    pDallahB(c, brass: oRGB("#4B3A22"))
    c.restoreGState()

    // Caught: a hard contact mark and a dead stop.
    if f >= caught {
        let sp = pulse(min(1, q(f, caught, 14)))
        let tip = swung(th, 150, -478)
        for k in 0..<7 {
            let a = CGFloat(k) / 7 * .pi * 2
            sLine(c, CGPoint(x: tip.x + cos(a) * 28, y: tip.y + sin(a) * 28),
                  CGPoint(x: tip.x + cos(a) * (48 + 28 * sp), y: tip.y + sin(a) * (48 + 28 * sp)),
                  9, oRGB("#C0392B", 0.9 * (1 - q(f, caught + 10, 30))))
        }
        sRect(c, CGRect(x: tip.x - 78, y: tip.y - 9, width: 156, height: 18), 9,
              oRGB("#C0392B", 0.92))
    }

    // Beat ticks, so the constant period is legible at a glance.
    for k in 0..<4 {
        let on: CGFloat = f >= [33, 63, 93, caught][k] ? 1 : 0.18
        let col = k == 3 ? oRGB("#C0392B") : amber
        sEllipse(c, CGPoint(x: 856 + CGFloat(k) * 52, y: 1394), 18, 18, col.copy(alpha: on) ?? col)
    }
    caption(c, s8(r, "line1"), f: f, at: 120)
}

// MARK: - 35 Thailand — sole-abort

private func pSoleB(_ c: CGContext, at p: CGPoint, rot: CGFloat, col: CGColor) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    lRectB(c, 0, 0, 340, 132, 58, col)
    lRectB(c, 138, 6, 100, 112, 50, col)
    lRectB(c, 0, 46, 330, 24, 12, aTint(col, 0.22))
    for k in 0..<5 { lRectB(c, -124 + CGFloat(k) * 64, -22, 42, 56, 15, aTint(col, 0.16)) }
    c.restoreGState()
}

private func pNoteB(_ c: CGContext, at p: CGPoint, rot: CGFloat, med: CGFloat, sharp: CGFloat) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    lRectB(c, 0, 0, 280, 124, 10, oRGB("#F2E9D6"))
    lRectB(c, 0, 0, 254, 98, 6, oRGB("#DCCFB4", 0.9))
    let field = mixB(oRGB("#B79E7C"), oRGB("#9E1B2F"), sharp)
    let rx = 24 + 64 * med, ry = 30 + 82 * med
    let mx = -66 + 66 * med
    lEllB(c, mx, 0, rx, ry, field)
    lEllB(c, mx, 0, rx * 0.82, ry * 0.84, aTint(field, 0.10 + 0.14 * sharp))
    let pf = mixB(oRGB("#C6B292"), oRGB("#F7EEDD"), sharp)
    c.saveGState()
    c.addPath(CGPath(ellipseIn: CGRect(x: mx - rx * 0.84, y: -ry * 0.86, width: rx * 1.68,
                                       height: ry * 1.72), transform: nil))
    c.clip()
    lEllB(c, mx + rx * 0.04, ry * 0.62, rx * 0.72, ry * 0.50, pf)      // shoulders
    lEllB(c, mx + rx * 0.06, -ry * 0.20, rx * 0.36, ry * 0.34, pf)     // head
    lPolyB(c, [CGPoint(x: mx + rx * 0.40, y: -ry * 0.16), CGPoint(x: mx + rx * 0.56, y: -ry * 0.02),
               CGPoint(x: mx + rx * 0.38, y: ry * 0.04)], pf)          // nose
    c.restoreGState()
    for k in 0..<3 { lRectB(c, 80, -32 + CGFloat(k) * 32, 88, 10, 5, oRGB("#B7A88A", 0.8)) }
    c.restoreGState()
}

func sceneSoleAbort(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D120F"), accent = c8(r, "accent", "#D83149")
    let tile = oRGB("#66766C"), joint = oRGB("#43524A")
    ground(c, deep: deep, accent: accent, f: f, pattern: .chevron)
    headline(c, s8(r, "headline"), f: f)

    // Back wall with a shuttered front, then a tiled floor in perspective.
    sRect(c, CGRect(x: 0, y: 470, width: CW, height: 300), 0, oRGB("#465350"))
    for k in 0..<22 {
        sLine(c, CGPoint(x: 26 + CGFloat(k) * 50, y: 490), CGPoint(x: 26 + CGFloat(k) * 50, y: 744),
              9, oRGB("#3A4643"))
    }
    sRect(c, CGRect(x: 0, y: 744, width: CW, height: 26), 0, oRGB("#2C3532"))
    sRect(c, CGRect(x: 0, y: 770, width: CW, height: 1150), 0, tile)
    c.saveGState()
    clipB(c, CGRect(x: 0, y: 770, width: CW, height: 1150))
    var ry: CGFloat = 770, step: CGFloat = 26
    while ry < 1960 { strokeB(c, [CGPoint(x: -20, y: ry), CGPoint(x: CW + 20, y: ry)], 6, joint)
                      ry += step; step *= 1.28 }
    for k in -8...8 {
        strokeB(c, [CGPoint(x: 540 + CGFloat(k) * 38, y: 770),
                    CGPoint(x: 540 + CGFloat(k) * 300, y: 1960)], 6, joint)
    }
    c.restoreGState()
    aHalftone(c, CGRect(x: 0, y: 770, width: CW, height: 300), colour: oRGB("#3F4A45", 0.35),
              pitch: 24, angle: 0, from: 0.8, to: 0)
    // A bench against the wall, so the mid ground is never bare tile.
    sRect(c, CGRect(x: 40, y: 700, width: 400, height: 34), 12, oRGB("#8A6A46"))
    sRect(c, CGRect(x: 66, y: 734, width: 26, height: 84), 8, oRGB("#6B5133"))
    sRect(c, CGRect(x: 388, y: 734, width: 26, height: 84), 8, oRGB("#6B5133"))
    sEllipse(c, CGPoint(x: 240, y: 826), 220, 22, oRGB("#43524A", 0.5))
    sRect(c, CGRect(x: 880, y: 690, width: 130, height: 128), 20, oRGB("#8A4A32"))
    for k in 0..<5 {
        let a = -0.9 + CGFloat(k) * 0.45
        sEllipse(c, CGPoint(x: 945 + sin(a) * 78, y: 660 - cos(a) * 66), 44, 26, oRGB("#3E6B45"))
    }
    sEllipse(c, CGPoint(x: 945, y: 826), 96, 20, oRGB("#43524A", 0.5))
    // A shrine shelf in the middle, so the back wall carries something too.
    sRect(c, CGRect(x: 520, y: 560, width: 250, height: 30), 8, oRGB("#8A6A46"))
    sRect(c, CGRect(x: 548, y: 590, width: 194, height: 150), 10, oRGB("#3A4643"))
    sPoly(c, [CGPoint(x: 548, y: 590), CGPoint(x: 645, y: 520), CGPoint(x: 742, y: 590)],
          oRGB("#C89A3A"))
    sEllipse(c, CGPoint(x: 645, y: 668), 42, 50, oRGB("#C89A3A"))
    sRect(c, CGRect(x: 596, y: 700, width: 98, height: 40), 8, oRGB("#8A6A46"))
    // Coins that spilled with the note, resting at three depths.
    for (cx, cy, cr) in [(348.0, 1042.0, 16.0), (610.0, 1096.0, 19.0), (868.0, 1148.0, 22.0)] {
        sEllipse(c, CGPoint(x: CGFloat(cx), y: CGFloat(cy) + CGFloat(cr) * 0.5),
                 CGFloat(cr) * 1.3, CGFloat(cr) * 0.5, oRGB("#43524A", 0.5))
        sEllipse(c, CGPoint(x: CGFloat(cx), y: CGFloat(cy)), CGFloat(cr), CGFloat(cr) * 0.44,
                 oRGB("#D8A455"))
        sEllipse(c, CGPoint(x: CGFloat(cx), y: CGFloat(cy)), CGFloat(cr) * 0.6,
                 CGFloat(cr) * 0.26, oRGB("#B4802F"))
    }

    // Purse spills at 0.4s.
    let spill = ease(q(f, 12, 14))
    sRect(c, CGRect(x: 108, y: 1116, width: 156, height: 118), 46, oRGB("#7A2233"))
    sRect(c, CGRect(x: 128, y: 1140, width: 116, height: 62), 26, oRGB("#511524"))
    c.saveGState()
    c.translateBy(x: 256, y: CH - 1128); c.rotate(by: -0.4 - 1.2 * spill)
    lRectB(c, 46, 0, 100, 28, 14, oRGB("#96304A"))
    lEllB(c, 96, 0, 15, 15, oRGB("#D8A455"))
    c.restoreGState()

    // The note skates flat, decelerating.
    let travel = ease(q(f, 16, 96))
    let uprightT = ease(q(f, 156, 26))
    let noteP = CGPoint(x: 260 + 440 * travel, y: 1190 - 100 * uprightT)
    let med = min(1, ease(q(f, 60, 56)) * 0.72 + uprightT * 0.28)
    let sharp = min(1, ease(q(f, 66, 50)) * 0.7 + uprightT * 0.3)

    // Sole: arc in, freeze, abort back and up, set down flat.
    let inT = easeIO(q(f, 30, 78))
    let outT = easeIO(q(f, 120, 40))
    let arcT = max(0, inT - outT * 0.66)
    let sx = 250 + 450 * arcT
    let sy = 862 + 172 * arcT
    let srot = -0.96 + 0.84 * arcT
    if outT < 0.92 {
        sEllipse(c, CGPoint(x: sx + 60, y: 1246), 210 - 126 * arcT, (210 - 126 * arcT) * 0.24,
                 oRGB("#2B332E", 0.10 + 0.30 * arcT))
        pSoleB(c, at: CGPoint(x: sx, y: sy), rot: srot, col: oRGB("#2F3A34"))
        if f >= 106 && f < 128 {
            sLine(c, CGPoint(x: 730, y: 1098), CGPoint(x: 870, y: 1098), 8, oRGB("#FFF6EC", 0.85))
            sLine(c, CGPoint(x: 730, y: 1126), CGPoint(x: 870, y: 1126), 8, oRGB("#FFF6EC", 0.85))
            sLine(c, CGPoint(x: 800, y: 1098), CGPoint(x: 800, y: 1126), 6, oRGB("#FFF6EC", 0.85))
            sText(c, "30", sFont(38, .heavy), oRGB("#FFF6EC"), cx: 930, top: 1090, width: 120)
        }
    } else {
        pSoleB(c, at: CGPoint(x: 274, y: 1214), rot: 0, col: oRGB("#2F3A34"))
        sEllipse(c, CGPoint(x: 290, y: 1250), 184, 28, oRGB("#2B332E", 0.34))
    }

    pNoteB(c, at: noteP, rot: -1.36 * uprightT + 0.04, med: med, sharp: sharp)

    // Ollie dives full length and cups it.
    if f >= 118 {
        let dive = easeIO(q(f, 118, 40))
        let ox = -150 + 690 * dive
        for k in 0..<9 {
            let d = CGFloat(k) * 48
            sEllipse(c, CGPoint(x: ox - 140 - d, y: 1248 + sRnd(k * 5) * 24),
                     30 - CGFloat(k) * 2, 13,
                     oRGB("#FFF6EC", 0.32 * (1 - CGFloat(k) / 9) * (1 - ease(q(f, 154, 24)))))
        }
        ollie(c, feet: CGPoint(x: ox, y: 1260), scale: 0.78,
              expr: dive < 0.9 ? .shocked : .delighted, pose: .hold,
              lean: 0.7 * (1 - ease(q(f, 150, 26))), blink: blinkOf(f),
              look: CGPoint(x: 0.6, y: 0.2), spin: 0, squash: 0.22 * (1 - dive),
              rim: RIM_D, canvasHeight: CH)
    }
    caption(c, s8(r, "line1"), f: f, at: 122)
}

// MARK: - 36 Madagascar — char-lift

private func pCharPlateB(_ i: Int) -> [CGPoint] {
    // Local pot space, y-UP, origin at the base centre.
    if i < 7 {
        let x = -190 + CGFloat(i) * 55
        return [CGPoint(x: x, y: 8), CGPoint(x: x + 52, y: 4 + sRnd(i * 3) * 8),
                CGPoint(x: x + 48, y: 62 + sRnd(i * 7) * 16),
                CGPoint(x: x + 4, y: 58 + sRnd(i * 11) * 12)]
    }
    let k = i - 7
    let side: CGFloat = k < 2 ? -1 : 1
    let y0: CGFloat = 62 + CGFloat(k % 2) * 68
    let x0 = side * (206 + CGFloat(k % 2) * 16)
    return [CGPoint(x: x0, y: y0), CGPoint(x: x0 - side * 52, y: y0 + 2),
            CGPoint(x: x0 - side * 46, y: y0 + 62), CGPoint(x: x0 + side * 8, y: y0 + 68)]
}

func sceneCharLift(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D0F13"), accent = c8(r, "accent", "#DD412C")
    let clay = oRGB("#B4602F"), pale = oRGB("#E4C79F"), char = oRGB("#171213")
    ground(c, deep: deep, accent: accent, f: f, pattern: .waves)
    headline(c, s8(r, "headline"), f: f)

    let baseY: CGFloat = 1320, potH: CGFloat = 560
    let fillLocal: CGFloat = 310                     // global y = 1010
    let departs: [Int] = (0..<11).map { 42 + $0 * 8 }
    var gone = 0
    for d in departs where f >= d + 26 { gone += 1 }
    let water = mixB(oRGB("#CFD7D2"), oRGB("#26160F"), CGFloat(gone) / 11)
    let flameOn = f >= 10 && f < 130

    // A running count, so the transfer is plainly discrete — and the band under the
    // headline is never empty.
    sRect(c, CGRect(x: 150, y: 484, width: 780, height: 92), 24, oRGB("#000000", 0.26))
    for i in 0..<11 {
        let on = i < gone
        let cx = 214 + CGFloat(i) * 66
        sEllipse(c, CGPoint(x: cx, y: 530), 22, 22, oRGB("#F0E3CE", on ? 1 : 0.20))
        if on { sEllipse(c, CGPoint(x: cx, y: 530), 11, 11, char) }
    }

    if flameOn {
        for k in 0..<7 {
            let fx = 338 + CGFloat(k) * 44
            let h = 60 + 44 * abs(sin(CGFloat(f) * 0.34 + CGFloat(k) * 1.4))
            sPoly(c, [CGPoint(x: fx - 21, y: 1384), CGPoint(x: fx, y: 1384 - h),
                      CGPoint(x: fx + 21, y: 1384)], oRGB("#D8331F"))
            sPoly(c, [CGPoint(x: fx - 10, y: 1384), CGPoint(x: fx, y: 1384 - h * 0.55),
                      CGPoint(x: fx + 10, y: 1384)], oRGB("#F5B02C"))
        }
        sRect(c, CGRect(x: 300, y: 1380, width: 340, height: 16), 8, oRGB("#5B2A16"))
    }

    // Beaker, and the liquid it receives, filling to the identical line.
    let pourT = easeIO(q(f, 168, 26))
    if pourT > 0.01 {
        let topY = 1354 - 344 * pourT
        sRect(c, CGRect(x: 838, y: topY, width: 144, height: 1354 - topY), 10, water)
        sEllipse(c, CGPoint(x: 910, y: topY), 72, 13, aTint(water, 0.14))
    }
    c.saveGState()
    c.setStrokeColor(oRGB("#F3EEE6")); c.setLineWidth(12); c.setLineJoin(.round)
    c.addPath(CGPath(roundedRect: CGRect(x: 832, y: CH - 1360, width: 156, height: 420),
                     cornerWidth: 14, cornerHeight: 14, transform: nil))
    c.strokePath(); c.restoreGState()
    sLine(c, CGPoint(x: 818, y: 1010), CGPoint(x: 1000, y: 1010), 6, oRGB("#2E9E5B"))
    sPoly(c, [CGPoint(x: 818, y: 1010), CGPoint(x: 786, y: 990), CGPoint(x: 786, y: 1030)],
          oRGB("#2E9E5B"))

    // The pot, rotated about its base to show the scoured floor, then tipped to pour.
    let showFloor = 0.24 * pulse(q(f, 128, 32))
    let tipOver = -0.36 * easeIO(q(f, 164, 28)) * (1 - ease(q(f, 190, 7)))
    let pivX: CGFloat = tipOver < -0.005 ? 196 : 0
    let ang = showFloor + tipOver
    func potPage(_ p: CGPoint) -> CGPoint {
        let dx = p.x - pivX, dy = p.y
        return CGPoint(x: 470 + pivX + dx * cos(ang) - dy * sin(ang),
                       y: baseY - (dx * sin(ang) + dy * cos(ang)))
    }
    c.saveGState()
    c.translateBy(x: 470 + pivX, y: CH - baseY)
    c.rotate(by: ang)
    c.translateBy(x: -pivX, y: 0)

    let potPts = [CGPoint(x: -196, y: 0), CGPoint(x: 196, y: 0), CGPoint(x: 282, y: potH * 0.72),
                  CGPoint(x: 288, y: potH), CGPoint(x: -288, y: potH),
                  CGPoint(x: -282, y: potH * 0.72)]
    let inner = potPts.map { CGPoint(x: $0.x * 0.93, y: $0.y * 0.985 + 8) }
    lPolyB(c, potPts, clay)
    lPolyB(c, inner, pale)
    lRectB(c, 0, potH + 8, 600, 32, 16, clay)

    // Water: a fixed field that never changes level, only value.
    c.saveGState()
    c.addPath(CGPath(rect: CGRect(x: -272, y: 10, width: 544,
                                  height: max(1, (fillLocal - 10) * (1 - pourT))), transform: nil))
    c.clip()
    lPolyB(c, inner, water)
    c.restoreGState()
    lLineB(c, CGPoint(x: -290, y: fillLocal), CGPoint(x: 290, y: fillLocal), 5,
           oRGB("#F3EEE6", 0.75))
    lPolyB(c, [CGPoint(x: 286, y: fillLocal), CGPoint(x: 326, y: fillLocal + 22),
               CGPoint(x: 326, y: fillLocal - 22)], oRGB("#2E9E5B"))

    // Eleven plates: welded, then gone, exposing pale clay in exactly their own shape.
    for i in 0..<11 {
        let d = departs[i]
        let rise = q(f, d, 26)
        let pts = pCharPlateB(i)
        if rise <= 0 {
            let crack = ease(q(f, 30, 24))
            lPolyB(c, pts.map { CGPoint(x: $0.x + crack * 3, y: $0.y) }, char)
            lPolyB(c, pts.map { CGPoint(x: $0.x * 0.95 + 3, y: $0.y * 0.95 + 3) },
                   oRGB("#2A1A12"))
        } else if rise < 1 {
            let cx0 = pts.reduce(CGFloat(0)) { $0 + $1.x } / 4
            let cy0 = pts.reduce(CGFloat(0)) { $0 + $1.y } / 4
            let y = cy0 + (fillLocal - cy0) * ease(rise)
            let x = cx0 * (1 - rise * 0.35) + sin(rise * 7 + CGFloat(i)) * 30
            c.saveGState()
            c.translateBy(x: x, y: y); c.rotate(by: rise * 1.6)
            lPolyB(c, pts.map { CGPoint(x: $0.x - cx0, y: $0.y - cy0) }, char)
            c.restoreGState()
            if rise > 0.78 {
                let s = (rise - 0.78) / 0.22
                for k in 0..<5 {
                    lEllB(c, x + (sRnd(i * 7 + k) - 0.5) * 100,
                          fillLocal + 16 + s * 70 + CGFloat(k) * 14,
                          22 + s * 30, 15 + s * 20, oRGB("#8A7A70", 0.40 * (1 - s)))
                }
            }
        }
    }
    // Bare scoured floor, exposed in exactly the shapes the crust left.
    if gone > 0 {
        lLineB(c, CGPoint(x: -190, y: 16), CGPoint(x: -190 + CGFloat(gone) / 11 * 386, y: 16), 14,
               pale)
    }
    if showFloor > 0.05 {
        lEllB(c, 0, 24, 210, 44 * (showFloor / 0.24), aTint(pale, 0.34))
        lEllB(c, 0, 24, 188, 32 * (showFloor / 0.24), pale)
    }
    c.restoreGState()

    // The stream leaves the pot's own tipped rim corner.
    if tipOver < -0.10 && pourT < 0.99 {
        let lip = potPage(CGPoint(x: 288, y: potH))
        curveB(c, lip, CGPoint(x: lip.x + 20, y: lip.y + 120), CGPoint(x: 906, y: 1000), 18, water)
    }
    caption(c, s8(r, "line1"), f: f, at: 124)
}

// MARK: - 37 Slovenia — gait-two

private func pLegB(_ c: CGContext, hip: CGPoint, phase: CGFloat, ground g: CGFloat,
                   col: CGColor, jam: CGFloat = 0) {
    let swing = sin(phase) * 0.55 + jam
    let kneeX = hip.x + sin(swing) * 56
    let kneeY = hip.y + 62
    let lift = max(0, cos(phase)) * 34
    let footX = kneeX + sin(swing * 1.5) * 44
    let footY = g - lift
    let bar = aTint(col, 0.32)
    sLine(c, hip, CGPoint(x: kneeX, y: kneeY), 26, bar)
    sLine(c, CGPoint(x: kneeX, y: kneeY), CGPoint(x: footX, y: footY), 23, bar)
    sEllipse(c, CGPoint(x: kneeX, y: kneeY), 14, 14, aShade(bar, 0.8))
    sEllipse(c, CGPoint(x: footX + 12, y: footY), 30, 12, bar)
}

func sceneGaitTwo(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#0F173D"), accent = c8(r, "accent", "#2C4BDD")
    let bone = oRGB("#EFE6D5"), slate = oRGB("#5D6A86"), carmine = oRGB("#C0392B")
    ground(c, deep: deep, accent: accent, f: f, pattern: .grid)
    headline(c, s8(r, "headline"), f: f)

    let grounds: [CGFloat] = [790, 1070, 1350]
    let fade = ease(q(f, 156, 26))
    let t = CGFloat(f)
    var labels: [(CGFloat, CGColor, String)] = []

    for lane in 0..<3 {
        let g = grounds[lane]
        let isB = lane == 1
        let laneBg = isB ? mixB(oRGB("#16204A"), oRGB("#6B4E2A"), fade)
                         : greyB(oRGB("#16204A"), fade * 0.9)
        let win = isB ? mixB(bone, oRGB("#FFE3B4"), fade) : greyB(bone, fade)
        sRect(c, CGRect(x: 50, y: g - 250, width: 980, height: 268), 26, laneBg)
        sRect(c, CGRect(x: 50, y: g, width: 980 * ease(q(f, lane * 5, 22)), height: 14), 7,
              isB ? mixB(win, carmine, fade) : win)
        sRect(c, CGRect(x: 176, y: g - 238, width: 10, height: 244), 5, win)
        sRect(c, CGRect(x: 930, y: g - 200, width: 24, height: 206), 9, win)
        labels.append((g - 244, isB ? mixB(win, carmine, fade) : (win.copy(alpha: 0.72) ?? win),
                       ["ONE LEG", "TWO LEGS", "THREE LEGS"][lane]))

        // A held anticipation, so the frames before the release are never dead.
        let crouch = f < 36 ? pulse(q(f, 18, 20)) * 12 : 0
        var x: CGFloat = 200, bob: CGFloat = crouch, pitch: CGFloat = 0
        if lane == 0 {
            if f >= 36 {
                let ph = (t - 36) / 22
                let k = ph - ph.rounded(.down)
                bob = -sin(k * .pi) * 74
                pitch = sin(k * .pi * 2) * 0.20
            }
        } else if isB {
            x = 200 + 740 * min(1, q(f, 36, 114))
            if f >= 150 { x = 940 - 30 * wob(q(f, 150, 30), 1, 2) }
            if f >= 36 { bob = -abs(sin((t - 36) * 0.26)) * 16 }
        } else {
            x = 200 + 130 * easeIO(q(f, 36, 40))
            if f >= 74 { pitch = wob(q(f, 74, 124), 0.22, 16) }
            if f >= 36 { bob = -abs(sin((t - 36) * 0.4)) * 9 }
        }

        let bodyCol = isB ? slate : greyB(slate, fade)
        let hipY = g - 96 + bob
        let hip = CGPoint(x: x, y: hipY)
        if lane == 0 {
            pLegB(c, hip: hip, phase: (t - 36) * 0.285, ground: g, col: bodyCol)
        } else if isB {
            pLegB(c, hip: CGPoint(x: x - 26, y: hipY), phase: (t - 36) * 0.26, ground: g,
                  col: aShade(bodyCol, 0.74))
            pLegB(c, hip: CGPoint(x: x + 26, y: hipY), phase: (t - 36) * 0.26 + .pi, ground: g,
                  col: bodyCol)
        } else {
            for k in 0..<3 {
                let jam = f >= 58 ? sin(t * 0.5 + CGFloat(k) * 2.1) * 0.32 : 0
                pLegB(c, hip: CGPoint(x: x - 34 + CGFloat(k) * 34, y: hipY),
                      phase: (t - 36) * 0.4 + CGFloat(k) * 2.1, ground: g,
                      col: k == 1 ? aShade(bodyCol, 0.70) : bodyCol, jam: jam)
            }
        }
        c.saveGState()
        c.translateBy(x: x, y: CH - hipY); c.rotate(by: pitch)
        lEllB(c, 0, 2, 62, 22, aShade(bodyCol, 0.66))
        lRectB(c, 0, 62, 128, 108, 30, bodyCol)
        lEllB(c, 0, 116, 62, 44, bodyCol)
        c.restoreGState()

        if !isB && f > 44 {
            for k in 0..<4 {
                let a = 0.18 * (1 - fade * 0.6) * (0.4 + 0.6 * abs(sin(t * 0.2 + CGFloat(k))))
                sEllipse(c, CGPoint(x: x - 60 + CGFloat(k) * 40, y: g - 10), 28, 8,
                         oRGB("#FFF6EC", a))
            }
        }
        if isB && f > 44 {
            strokeB(c, [CGPoint(x: 200, y: g - 8), CGPoint(x: x, y: g - 8)], 7,
                    mixB(carmine, oRGB("#FFC98A"), fade), dash: [16, 18])
        }
    }
    // Labels last, so a body never eats one.
    for (y, col, s) in labels {
        sText(c, s, sFont(32, .heavy), col, cx: 356, top: y, width: 340, align: .left)
    }
    caption(c, s8(r, "line1"), f: f, at: 118)
}

// MARK: - 38 Nepal — gap-pour

private func pJugB(_ c: CGContext, at p: CGPoint, h: CGFloat, body: CGColor, fill: CGColor) {
    let w = h * 0.46
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y)
    // Handle behind the body.
    c.setStrokeColor(aShade(body, 0.88)); c.setLineWidth(h * 0.055); c.setLineCap(.round)
    c.move(to: CGPoint(x: -w * 0.24, y: h * 0.78))
    c.addQuadCurve(to: CGPoint(x: -w * 0.34, y: h * 0.34),
                   control: CGPoint(x: -w * 0.92, y: h * 0.58))
    c.strokePath()
    // Spout: a tapered wedge off the neck.
    lPolyB(c, [CGPoint(x: w * 0.16, y: h * 0.80), CGPoint(x: w * 0.95, y: h * 0.99),
               CGPoint(x: w * 0.99, y: h * 0.90), CGPoint(x: w * 0.22, y: h * 0.66)], body)
    // Body, neck, rim, foot.
    lPolyB(c, [CGPoint(x: -w * 0.42, y: 0), CGPoint(x: w * 0.42, y: 0),
               CGPoint(x: w * 0.52, y: h * 0.30), CGPoint(x: w * 0.44, y: h * 0.62),
               CGPoint(x: -w * 0.44, y: h * 0.62), CGPoint(x: -w * 0.52, y: h * 0.30)], body)
    lRectB(c, 0, h * 0.74, w * 0.52, h * 0.26, w * 0.10, body)
    lRectB(c, 0, h * 0.88, w * 0.70, h * 0.09, w * 0.05, aTint(body, 0.18))
    lRectB(c, 0, h * 0.03, w * 1.06, h * 0.06, w * 0.04, aShade(body, 0.78))
    lRectB(c, 0, h * 0.30, w * 0.46, h * 0.34, w * 0.08, fill)
    c.restoreGState()
}

/// Spout tip of a jug drawn by `pJugB`, in page coordinates.
private func pJugTipB(_ p: CGPoint, _ h: CGFloat) -> CGPoint {
    CGPoint(x: p.x + h * 0.46 * 0.97, y: p.y - h * 0.95)
}

private func pCupB(_ c: CGContext, at p: CGPoint, w: CGFloat, body: CGColor, fill: CGColor,
                   fillFrom: CGFloat, rot: CGFloat = 0) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    let h = w * 0.92
    lPolyB(c, [CGPoint(x: -w * 0.36, y: 0), CGPoint(x: w * 0.36, y: 0),
               CGPoint(x: w * 0.5, y: h), CGPoint(x: -w * 0.5, y: h)], body)
    c.saveGState()
    c.addPath(CGPath(rect: CGRect(x: -w * 0.46, y: h * 0.14, width: w * 0.92, height: h * 0.76),
                     transform: nil))
    c.clip()
    lRectB(c, 0, h * 0.54, w * 1.1, h * 0.9, 0, oRGB("#F7F2E8"))
    if fillFrom > 0.01 {
        let top = h * 0.92, bot = h * 0.12
        let cut = top - (top - bot) * min(1, fillFrom)
        lRectB(c, 0, (top + cut) / 2, w * 1.1, top - cut, 0, fill)
    }
    c.restoreGState()
    lEllB(c, 0, h, w * 0.5, w * 0.13, aTint(body, 0.22))
    c.restoreGState()
}

/// Faceless dome head in profile facing left, with a mouth that opens.
private func pDomeHeadB(_ c: CGContext, at p: CGPoint, h: CGFloat, rot: CGFloat, col: CGColor,
                        open: CGFloat) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    let k = h / 260
    lRectB(c, 16 * k, -150 * k, 86 * k, 120 * k, 22 * k, aShade(col, 0.86))
    lEllB(c, 0, 0, 96 * k, 104 * k, col)
    lPolyB(c, [CGPoint(x: 62 * k, y: 12 * k), CGPoint(x: -60 * k, y: 6 * k),
               CGPoint(x: -84 * k, y: -58 * k), CGPoint(x: -20 * k, y: -104 * k),
               CGPoint(x: 60 * k, y: -80 * k)], col)
    lPolyB(c, [CGPoint(x: -58 * k, y: 34 * k), CGPoint(x: -108 * k, y: 0),
               CGPoint(x: -58 * k, y: -10 * k)], col)
    lEllB(c, -34 * k, 34 * k, 12 * k, 12 * k, aShade(col, 0.42))
    lEllB(c, -74 * k, (-16 - 12 * open) * k, (26 + 6 * open) * k, (12 + 22 * open) * k,
          aShade(col, 0.40))
    c.restoreGState()
}

func sceneGapPour(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D1F0F"), accent = c8(r, "accent", "#DD442C")
    let brass = oRGB("#D3A03E"), slate = oRGB("#7C8288"), white = oRGB("#F7F2E8")
    ground(c, deep: deep, accent: accent, f: f, pattern: .arcs)
    headline(c, s8(r, "headline"), f: f)
    sRect(c, CGRect(x: 260, y: 486, width: 560 * ease(q(f, 14, 20)), height: 11), 6,
          oRGB("#2C63C6"))

    // The room: a panel and a shelf, so no band of the hero is bare ground.
    sRect(c, CGRect(x: 40, y: 520, width: 1000, height: 900), 30, oRGB("#5A1C10"))
    sRect(c, CGRect(x: 90, y: 742, width: 900, height: 20), 10, oRGB("#8A3A1C"))
    for k in 0..<5 {
        let sx = 150 + CGFloat(k) * 180
        let sh: CGFloat = 58 + sRnd(k * 7) * 44
        sRect(c, CGRect(x: sx, y: 742 - sh, width: 74, height: sh), 12,
              mixB(oRGB("#B98A45"), oRGB("#8A3A1C"), sRnd(k * 3) * 0.6))
        sRect(c, CGRect(x: sx + 22, y: 742 - sh - 20, width: 30, height: 22), 7, oRGB("#8A3A1C"))
    }

    let slide = ease(q(f, 106, 22))
    if slide < 0.995 {
        c.saveGState()
        c.translateBy(x: -1320 * slide, y: 0)
        let lipT = ease(q(f, 32, 10))
        let jugT = ease(q(f, 56, 14))
        let c2T = ease(q(f, 74, 14))
        let c3T = ease(q(f, 84, 14))

        sRect(c, CGRect(x: 100, y: 1290, width: 880, height: 42), 14,
              mixB(oRGB("#9A6B2E"), slate, jugT))
        sRect(c, CGRect(x: 124, y: 1332, width: 832, height: 28), 9, oRGB("#5E3F1B"))

        pJugB(c, at: CGPoint(x: 270, y: 1290), h: 520, body: mixB(brass, slate, jugT),
              fill: mixB(white, slate, jugT))
        // The standing pour: a frozen stream that is itself a joint.
        let tip = pJugTipB(CGPoint(x: 270, y: 1290), 520)
        curveB(c, tip, CGPoint(x: 500, y: 880), CGPoint(x: 662, y: 1128), 17,
               mixB(white, slate, max(c2T, c3T)))
        curveB(c, CGPoint(x: 662, y: 1128), CGPoint(x: 748, y: 1080),
               CGPoint(x: 826, y: 1128), 14, mixB(white, slate, c3T))

        let liftT = pulse(q(f, 28, 32))
        let cupOne = CGPoint(x: 500 + 288 * liftT, y: 1290 - 288 * liftT)
        pCupB(c, at: CGPoint(x: 662, y: 1290), w: 156, body: mixB(brass, slate, c2T),
              fill: mixB(white, slate, 1), fillFrom: c2T)
        pCupB(c, at: CGPoint(x: 826, y: 1290), w: 156, body: mixB(brass, slate, c3T),
              fill: mixB(white, slate, 1), fillFrom: c3T)
        pCupB(c, at: cupOne, w: 156, body: mixB(brass, slate, lipT),
              fill: mixB(white, slate, 1), fillFrom: lipT, rot: -0.55 * liftT)
        pDomeHeadB(c, at: CGPoint(x: 906, y: 890), h: 320, rot: 0.10, col: oRGB("#D8CBB4"),
                   open: liftT)
        for (jx, jy, jt) in [(560, 1332, lipT), (380, 1332, jugT), (300, 1080, jugT),
                             (662, 1152, c2T), (826, 1152, c3T)] {
            let s = pulse(min(1, jt * 1.6))
            if s > 0.03 {
                sEllipse(c, CGPoint(x: CGFloat(jx), y: CGFloat(jy)), 18 + 28 * s, 18 + 28 * s,
                         oRGB("#FFF6EC", 0.35 * s))
            }
        }
        let cord = ease(q(f, 96, 12))
        if cord > 0.02 {
            let box = CGRect(x: 540 - 470 * cord, y: 1100 - 350 * cord,
                             width: 200 + 500 * cord, height: 260 + 220 * cord)
            c.saveGState()
            c.setStrokeColor(oRGB("#FFF6EC", 0.85)); c.setLineWidth(9)
            c.setLineDash(phase: CGFloat(f) * 2, lengths: [22, 20])
            c.addPath(CGPath(roundedRect: CGRect(x: box.minX, y: CH - box.maxY, width: box.width,
                                                 height: box.height),
                             cornerWidth: 28, cornerHeight: 28, transform: nil))
            c.strokePath(); c.restoreGState()
        }
        c.restoreGState()
    }

    // The cure: height, and a band of empty air the taint cannot cross.
    if f >= 118 {
        let riseT = ease(q(f, 118, 22)), stream = ease(q(f, 140, 18))
        let jugP = CGPoint(x: 356, y: 1240 - 280 * riseT)
        sRect(c, CGRect(x: 380, y: 1290, width: 580, height: 42), 14, oRGB("#9A6B2E"))
        sRect(c, CGRect(x: 404, y: 1332, width: 532, height: 28), 9, oRGB("#5E3F1B"))
        pCupB(c, at: CGPoint(x: 520, y: 1290), w: 156, body: brass, fill: white, fillFrom: 0)
        let tip = pJugTipB(jugP, 360)
        pDomeHeadB(c, at: CGPoint(x: 848, y: 1076), h: 320,
                   rot: -0.32 * ease(q(f, 144, 20)), col: oRGB("#D8CBB4"),
                   open: ease(q(f, 144, 20)))
        if stream > 0.02 {
            let endY = tip.y + (1006 - tip.y) * stream
            let endX = tip.x + (760 - tip.x) * stream
            curveB(c, tip, CGPoint(x: tip.x + 160, y: tip.y + 50), CGPoint(x: endX, y: endY), 15,
                   oRGB("#FFFFFF"))
        }
        pJugB(c, at: jugP, h: 360, body: brass, fill: white)
        let br = ease(q(f, 158, 18))
        if br > 0.02 {
            let y0 = tip.y + 14, y1: CGFloat = 1000
            let bx: CGFloat = 200
            sLine(c, CGPoint(x: bx, y: y0), CGPoint(x: bx, y: y0 + (y1 - y0) * br), 10,
                  oRGB("#FFF6EC"))
            sLine(c, CGPoint(x: bx - 40, y: y0), CGPoint(x: bx + 40, y: y0), 10, oRGB("#FFF6EC"))
            sLine(c, CGPoint(x: bx - 40, y: y1), CGPoint(x: bx + 40, y: y1), 10,
                  oRGB("#FFF6EC", br))
            sText(c, "NO CONTACT", sFont(32, .heavy), oRGB("#FFF6EC", br), cx: bx,
                  top: y1 + 26, width: 340)
        }
    }
    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 39 Guatemala — stencil-sift

private struct MotifB { let x: CGFloat; let y: CGFloat; let r: CGFloat; let kind: Int
                        let cycle: Int }

private func motifPathB(_ m: MotifB) -> CGPath {
    let p = CGMutablePath()
    let cy = CH - m.y
    switch m.kind {
    case 0:
        p.move(to: CGPoint(x: m.x, y: cy - m.r))
        p.addLine(to: CGPoint(x: m.x + m.r, y: cy))
        p.addLine(to: CGPoint(x: m.x, y: cy + m.r))
        p.addLine(to: CGPoint(x: m.x - m.r, y: cy))
        p.closeSubpath()
    case 1:
        p.addEllipse(in: CGRect(x: m.x - m.r, y: cy - m.r, width: m.r * 2, height: m.r * 2))
    default:
        let t = m.r * 0.40
        p.addRect(CGRect(x: m.x - m.r, y: cy - t, width: m.r * 2, height: t * 2))
        p.addRect(CGRect(x: m.x - t, y: cy - m.r, width: t * 2, height: m.r * 2))
    }
    return p
}

private func motifsB() -> [MotifB] {
    var out: [MotifB] = []
    for row in 0..<5 { for col in 0..<4 {
        out.append(MotifB(x: 224 + CGFloat(col) * 208, y: 654 + CGFloat(row) * 168, r: 62,
                          kind: 0, cycle: 0))
    } }
    for row in 0..<4 { for col in 0..<3 {
        out.append(MotifB(x: 330 + CGFloat(col) * 208, y: 740 + CGFloat(row) * 168, r: 44,
                          kind: 1, cycle: 1))
    } }
    for row in 0..<6 { for col in 0..<5 {
        out.append(MotifB(x: 180 + CGFloat(col) * 166, y: 610 + CGFloat(row) * 140, r: 26,
                          kind: 2, cycle: 2))
    } }
    return out
}

func sceneStencilSift(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#0F363D"), accent = c8(r, "accent", "#2F9ADB")
    let asphalt = oRGB("#4A5054"), kerb = oRGB("#6E7880")
    let cols = [oRGB("#E0218A"), oRGB("#F2A62A"), oRGB("#22A06B")]
    ground(c, deep: deep, accent: accent, f: f, pattern: .dots, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let street = CGRect(x: 120, y: 560, width: 840, height: 840)
    let stage = CGRect(x: 0, y: 500, width: CW, height: 1020)   // nothing draws above this
    sRect(c, CGRect(x: 60, y: 560, width: 60, height: 840), 8, kerb)
    sRect(c, CGRect(x: 960, y: 560, width: 60, height: 840), 8, kerb)
    sRect(c, street, 6, asphalt)
    aPattern(c, street, .dots, ink: oRGB("#000000", 0.10), scale: 0.9)

    let cycStart = [-6, 70, 98], rainFrom = [28, 78, 104], rainLen = [38, 22, 18],
        liftAt = [66, 98, 120]
    let insets: [CGFloat] = [0, 74, 36]
    let float0 = 140, floatEnd = 192
    let floatY = 520 + 1040 * easeIO(q(f, float0, floatEnd - float0))
    let ms = motifsB()

    for m in ms {
        let k = m.cycle
        let fillT = ease(q(f, rainFrom[k] + Int(sRnd(Int(m.x + m.y)) * 8), rainLen[k]))
        guard fillT > 0.01 else { continue }
        let dead = f >= float0 && floatY > m.y ? min(1, (floatY - m.y) / 90) : 0
        let col = mixB(cols[k], oRGB("#6A6F72"), dead)
        c.saveGState()
        c.addPath(motifPathB(m)); c.clip()
        c.setFillColor(col)
        c.fill(CGRect(x: m.x - m.r - 4, y: CH - (m.y + m.r), width: m.r * 2 + 8, height: m.r * 2 * fillT))
        c.restoreGState()
        if dead > 0.02 && dead < 1 {
            for j in 0..<5 {
                let a = CGFloat(j) / 5 * .pi * 2
                sEllipse(c, CGPoint(x: m.x + cos(a) * m.r * (1 + dead * 1.3),
                                    y: m.y + sin(a) * m.r * (1 + dead) - dead * 46), 8, 8,
                         mixB(cols[k], oRGB("#8A8F92"), dead).copy(alpha: 1 - dead) ?? col)
            }
        }
    }

    // Stencil plates: drop, sit, lift. Clipped so they never touch the headline.
    for k in 0..<3 {
        let drop = back(q(f, cycStart[k], 24), 1.4)
        let lift = ease(q(f, liftAt[k], 12))
        guard lift < 1 else { continue }
        let dy = -960 * (1 - drop) - 960 * lift
        c.saveGState()
        clipB(c, stage)
        c.setAlpha(1 - lift * 0.9)
        c.translateBy(x: 0, y: -dy)
        let plate = street.insetBy(dx: insets[k], dy: insets[k])
        let card = CGMutablePath()
        card.addRect(CGRect(x: plate.minX, y: CH - plate.maxY, width: plate.width,
                            height: plate.height))
        for m in ms where m.cycle == k { card.addPath(motifPathB(m)) }
        c.setFillColor(oRGB("#D9CFBC"))
        c.addPath(card); c.fillPath(using: .evenOdd)
        c.setStrokeColor(oRGB("#A2947C")); c.setLineWidth(7)
        c.addPath(card); c.strokePath()
        c.restoreGState()

        // Sawdust raining: over card it bounces, over a cut-out it goes through.
        let rf = q(f, rainFrom[k], rainLen[k])
        if rf > 0 && rf < 1 && lift < 0.05 {
            c.saveGState(); clipB(c, stage)
            for i in 0..<150 {
                let px = street.minX + sRnd(i * 7 + k * 91) * street.width
                let t0 = sRnd(i * 13 + k * 31)
                let t = rf * 1.7 - t0 * 0.7
                guard t > 0, t < 1.3 else { continue }
                let py = street.minY + min(1, t) * street.height
                let hit = ms.contains { $0.cycle == k && abs($0.x - px) < $0.r * 0.7 &&
                                        abs($0.y - py) < $0.r * 0.6 }
                let bounce = !hit && t > 0.9
                let bx = px + (bounce ? (sRnd(i * 3) - 0.5) * 110 * (t - 0.9) * 8 : 0)
                let by = py - (bounce ? (t - 0.9) * 280 : 0)
                c.setFillColor(cols[k].copy(alpha: bounce ? max(0, 1 - (t - 0.9) * 6) : 0.95)!)
                c.fill(CGRect(x: bx - 6, y: CH - by - 6, width: 13, height: 13))
            }
            c.restoreGState()
        }
    }

    // Kerbs pack with figure-tokens, and not one of them stands on the street.
    for side in 0..<2 {
        for i in 0..<11 {
            let t = ease(q(f, 96 + i * 3 + side * 2, 18))
            guard t > 0.01 else { continue }
            let x: CGFloat = side == 0 ? 90 : 990
            let y = 1372 - CGFloat(i) * 74
            c.saveGState(); c.setAlpha(t)
            sEllipse(c, CGPoint(x: x, y: y + 14 + 44 * (1 - t)), 26, 30, oRGB("#2A343A"))
            sEllipse(c, CGPoint(x: x, y: y + 44 * (1 - t)), 17, 17, oRGB("#EFDFBF"))
            c.restoreGState()
        }
    }

    // The one licensed object.
    if f >= float0 - 8 {
        c.saveGState(); clipB(c, stage)
        let fy = floatY
        sRect(c, CGRect(x: 200, y: fy - 320, width: 680, height: 320), 22, oRGB("#12161A"))
        sRect(c, CGRect(x: 236, y: fy - 286, width: 608, height: 24), 12, oRGB("#C79A34"))
        sRect(c, CGRect(x: 430, y: fy - 408, width: 220, height: 96), 16, oRGB("#12161A"))
        sEllipse(c, CGPoint(x: 540, y: fy - 368), 32, 32, oRGB("#E8C15C"))
        for k in 0..<12 {
            let lx = 226 + CGFloat(k) * 58
            let sw = sin(CGFloat(f) * 0.5 + CGFloat(k) * 1.3) * 15
            sLine(c, CGPoint(x: lx, y: fy), CGPoint(x: lx + sw, y: fy + 88), 16, oRGB("#12161A"))
        }
        sRect(c, CGRect(x: 200, y: fy, width: 680, height: 13), 7, oRGB("#2A3136"))
        c.restoreGState()
    }
    caption(c, s8(r, "line1"), f: f, at: 120)
}

// MARK: - 40 Armenia — threshold-cut

private func pCrackB(_ c: CGContext, t: CGFloat, col: CGColor) {
    guard t > 0.01 else { return }
    let up: [CGPoint] = [CGPoint(x: 540, y: 1400), CGPoint(x: 558, y: 1290),
                         CGPoint(x: 526, y: 1160), CGPoint(x: 554, y: 1020),
                         CGPoint(x: 532, y: 900), CGPoint(x: 548, y: 812)]
    let fork1: [CGPoint] = [CGPoint(x: 548, y: 812), CGPoint(x: 452, y: 776),
                            CGPoint(x: 344, y: 752)]
    let fork2: [CGPoint] = [CGPoint(x: 548, y: 812), CGPoint(x: 648, y: 768),
                            CGPoint(x: 756, y: 744)]
    func partial(_ pts: [CGPoint], _ k: CGFloat) -> [CGPoint] {
        guard k > 0.01 else { return [] }
        var out = [pts[0]]
        let n = CGFloat(pts.count - 1)
        for i in 1..<pts.count {
            let seg = min(1, max(0, k * n - CGFloat(i - 1)))
            if seg <= 0 { break }
            out.append(CGPoint(x: pts[i - 1].x + (pts[i].x - pts[i - 1].x) * seg,
                               y: pts[i - 1].y + (pts[i].y - pts[i - 1].y) * seg))
        }
        return out
    }
    strokeB(c, partial(up, min(1, t / 0.6)), 9, col)
    if t > 0.6 {
        let k = (t - 0.6) / 0.4
        strokeB(c, partial(fork1, k), 7, col)
        strokeB(c, partial(fork2, k), 7, col)
    }
}

func sceneThresholdCut(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D310F"), accent = c8(r, "accent", "#DDAF2C")
    let wallC = oRGB("#D8A96C"), stone = oRGB("#A97C46"), charcoal = oRGB("#33302B")
    let hot = oRGB("#D93B2B")
    ground(c, deep: deep, accent: accent, f: f, pattern: .chevron, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let d = ease(q(f, -6, 22))
    sRect(c, CGRect(x: 0, y: 616, width: CW * d, height: 28), 6, stone)
    for k in 0..<9 {
        let cx = 60 + CGFloat(k) * 120
        sPoly(c, [CGPoint(x: cx, y: 578), CGPoint(x: cx + 36, y: 614),
                  CGPoint(x: cx, y: 650), CGPoint(x: cx - 36, y: 614)],
              stone.copy(alpha: 0.55 * d) ?? stone)
    }
    sRect(c, CGRect(x: 0, y: 680, width: CW, height: 720 * d), 0, wallC)
    aPattern(c, CGRect(x: 0, y: 680, width: CW, height: 720), .grid, ink: oRGB("#A97C46", 0.35),
             scale: 1.9)
    // Two carved niches, so the wall above the figures is never a bare field.
    for nx: CGFloat in [190, 880] {
        c.saveGState()
        c.setFillColor(oRGB("#B98C55"))
        c.addPath(aArchPath(CGRect(x: nx - 88, y: 800, width: 176, height: 300)))
        c.fillPath()
        c.setFillColor(oRGB("#8A6636"))
        c.addPath(aArchPath(CGRect(x: nx - 66, y: 824, width: 132, height: 262)))
        c.fillPath()
        c.restoreGState()
        sRect(c, CGRect(x: nx - 15, y: 890, width: 30, height: 150), 6, oRGB("#D8A96C"))
        sRect(c, CGRect(x: nx - 62, y: 930, width: 124, height: 28), 6, oRGB("#D8A96C"))
        sEllipse(c, CGPoint(x: nx, y: 890), 26, 26, oRGB("#D8A96C"))
        sRect(c, CGRect(x: nx - 96, y: 1090, width: 192, height: 20), 6, stone)
    }
    // Floor runs to the bottom of the frame, laid in flagstones.
    sRect(c, CGRect(x: 0, y: 1400, width: CW, height: 520), 0, oRGB("#7E5D33"))
    sRect(c, CGRect(x: 0, y: 1400, width: CW, height: 16), 0, oRGB("#5E4325"))
    for row in 0..<4 {
        let fy = 1440 + CGFloat(row) * 118
        sLine(c, CGPoint(x: 0, y: fy), CGPoint(x: CW, y: fy), 8, oRGB("#5E4325", 0.65))
        for col in 0..<6 {
            let fx = CGFloat(col) * 200 + (row % 2 == 0 ? 0 : 100)
            sLine(c, CGPoint(x: fx, y: fy), CGPoint(x: fx, y: fy + 118), 8, oRGB("#5E4325", 0.65))
        }
    }
    sRect(c, CGRect(x: 700, y: 1424, width: 360, height: 66), 10, oRGB("#8E2F2B"))
    for k in 0..<6 {
        let cx = 736 + CGFloat(k) * 60
        sPoly(c, [CGPoint(x: cx, y: 1430), CGPoint(x: cx + 25, y: 1457),
                  CGPoint(x: cx, y: 1484), CGPoint(x: cx - 25, y: 1457)], oRGB("#E0B25C", 0.85))
    }
    // Doorway aperture, with a hint of the room beyond.
    sRect(c, CGRect(x: 420, y: 800, width: 240, height: 600), 0, oRGB("#2A2016"))
    sRect(c, CGRect(x: 420, y: 1300, width: 240, height: 100), 0, oRGB("#3B2C1C"))
    sRect(c, CGRect(x: 448, y: 1180, width: 184, height: 16), 6, oRGB("#5A452C"))
    sRect(c, CGRect(x: 378, y: 800, width: 44, height: 600), 0, stone)
    sRect(c, CGRect(x: 658, y: 800, width: 44, height: 600), 0, stone)
    sRect(c, CGRect(x: 356, y: 736, width: 368, height: 66), 6, stone)
    sRect(c, CGRect(x: 368, y: 748, width: 344, height: 13), 6, aTint(stone, 0.2))

    // The plane.
    let flare = pulse(q(f, 54, 30))
    let live: CGFloat = (f >= 54 && f < 150) ? 0.55 : 0
    let dim = ease(q(f, 168, 24))
    let hotOn = max(flare, live) * (1 - dim)
    sLine(c, CGPoint(x: 540, y: 802), CGPoint(x: 540, y: 1400), 6 + 12 * hotOn,
          mixB(oRGB("#6A4E27"), hot, hotOn))
    sLine(c, CGPoint(x: 540, y: 1400), CGPoint(x: 540, y: 1460), 6 + 10 * hotOn,
          mixB(oRGB("#5E4325"), hot, hotOn))

    let crackT = ease(q(f, 63, 34)) * (1 - ease(q(f, 156, 26)))
    pCrackB(c, t: crackT, col: hot)

    // Figures. The second one walks fully through.
    let walk = easeIO(q(f, 96, 46))
    let leftX = 300 + 420 * walk
    let rightX = 780 + 160 * walk
    let stepping = walk > 0.01 && walk < 0.99
    sEllipse(c, CGPoint(x: leftX, y: 1408), 96, 20, oRGB("#5E4527", 0.45))
    sEllipse(c, CGPoint(x: rightX, y: 1408), 96, 20, oRGB("#5E4527", 0.45))
    pFigureB(c, x: leftX, base: 1400, h: 430, col: charcoal, arms: 0.41,
             stride: stepping ? sin(CGFloat(f) * 0.36) : 0)
    pFigureB(c, x: rightX, base: 1400, h: 430, col: aShade(charcoal, 1.22), arms: 0.41,
             stride: stepping ? sin(CGFloat(f) * 0.36 + 1.6) : 0)

    // The link bar: one object, twice.
    func linkB(_ a: CGFloat, _ b: CGFloat, _ grow: CGFloat, _ split: CGFloat) {
        let mid = (a + b) / 2
        let y: CGFloat = 1188
        let reach = (mid - a) * min(1, grow)
        let shove = split * 64
        for s in 0..<2 {
            let sign: CGFloat = s == 0 ? 1 : -1
            let x0 = s == 0 ? a : b
            let x1 = x0 + sign * reach - sign * shove
            let lo = min(x0, x1), hi = max(x0, x1)
            guard hi - lo > 8 else { continue }
            let jitter = split > 0.02 ? wob(split, 9, 5) : 0
            sRect(c, CGRect(x: lo, y: y - 26 + jitter, width: hi - lo, height: 52), 26, accent)
            sRect(c, CGRect(x: lo + 12, y: y - 16 + jitter, width: max(4, hi - lo - 24),
                            height: 12), 6, aTint(accent, 0.42))
        }
    }
    if f < 96 {
        linkB(381, 699, ease(q(f, 30, 24)), f >= 54 ? min(1, ease(q(f, 54, 14))) : 0)
        if f >= 54 && f < 78 {
            let s = pulse(q(f, 54, 24))
            for k in 0..<6 {
                let a = CGFloat(k) / 6 * .pi * 2
                sLine(c, CGPoint(x: 540 + cos(a) * 34, y: 1188 + sin(a) * 34),
                      CGPoint(x: 540 + cos(a) * (62 + 34 * s), y: 1188 + sin(a) * (62 + 34 * s)),
                      9, hot.copy(alpha: 0.9 * s) ?? hot)
            }
        }
    } else if f >= 140 {
        linkB(leftX + 81, rightX - 81, ease(q(f, 140, 26)), 0)
        if f > 170 {
            aRays(c, at: CGPoint(x: (leftX + rightX) / 2, y: 1188), count: 14,
                  radius: 240 * ease(q(f, 170, 18)),
                  colour: accent.copy(alpha: 0.13) ?? accent, spin: CGFloat(f) * 0.01)
        }
    }
    caption(c, s8(r, "line1"), f: f, at: 122)
}

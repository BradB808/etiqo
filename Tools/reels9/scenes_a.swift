// Set 9, batch A: ids 21-30.
//
// Bulgaria, Iran, Japan, Niger, Czechia, Vietnam, Israel, Tunisia, Serbia, Kazakhstan.
//
// Ten one-off scenes. In each of them the motion IS the fact: two plugs physically swap sockets
// and stay crossed, an offered dish gains substance only on the third pass, an escalator hinges
// through edge-on and comes back as its own mirror, three suitors outbid each other and shed the
// lot in one frame, a count that starts at a fixed stub, a walker the traffic solves for ahead of,
// a queue that lives in a column rather than on the floor, a price geared to a buyer's feet, a
// seated body hardening from the ground up, and one cut that fills two holes.
//
// Everything local to this file is prefixed p / l and suffixed A so the other batches cannot
// clash. Shared furniture comes from core.swift, artkit.swift, scenes.swift and ollie.swift and is
// never edited here.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Local helpers (batch A)

/// Linear blend between two sRGB colours.
private func mixA(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let x = min(1, max(0, t))
    guard let ca = a.components, let cb = b.components, ca.count >= 3, cb.count >= 3 else { return b }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * x, green: ca[1] + (cb[1] - ca[1]) * x,
                   blue: ca[2] + (cb[2] - ca[2]) * x, alpha: a.alpha + (b.alpha - a.alpha) * x)
}

/// Stroke a y-DOWN polyline. `dash` is optional, `closed` shuts the loop.
private func lStrokeA(_ c: CGContext, _ pts: [CGPoint], _ w: CGFloat, _ col: CGColor,
                      closed: Bool = false, dash: [CGFloat]? = nil) {
    guard pts.count > 1 else { return }
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round); c.setLineJoin(.round)
    if let dash { c.setLineDash(phase: 0, lengths: dash) }
    c.move(to: CGPoint(x: pts[0].x, y: CH - pts[0].y))
    for p in pts.dropFirst() { c.addLine(to: CGPoint(x: p.x, y: CH - p.y)) }
    if closed { c.closePath() }
    c.strokePath()
    c.restoreGState()
}

/// Stroke a y-DOWN rounded rect outline.
private func lRingA(_ c: CGContext, _ r: CGRect, _ rad: CGFloat, _ w: CGFloat, _ col: CGColor,
                    dash: [CGFloat]? = nil) {
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineJoin(.round)
    if let dash { c.setLineDash(phase: 0, lengths: dash) }
    c.addPath(CGPath(roundedRect: CGRect(x: r.minX, y: CH - r.maxY, width: r.width,
                                         height: r.height),
                     cornerWidth: rad, cornerHeight: rad, transform: nil))
    c.strokePath(); c.restoreGState()
}

/// Stroke a y-DOWN circle.
private func lCircA(_ c: CGContext, _ p: CGPoint, _ rad: CGFloat, _ w: CGFloat, _ col: CGColor) {
    c.saveGState(); c.setStrokeColor(col); c.setLineWidth(w)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rad, y: CH - p.y - rad, width: rad * 2,
                                       height: rad * 2), transform: nil))
    c.strokePath(); c.restoreGState()
}

/// A quadratic bezier sampled into a y-DOWN polyline.
private func lQuadA(_ a: CGPoint, _ ctrl: CGPoint, _ b: CGPoint, _ n: Int = 26) -> [CGPoint] {
    (0...n).map { i in
        let t = CGFloat(i) / CGFloat(n), m = 1 - t
        return CGPoint(x: m * m * a.x + 2 * m * t * ctrl.x + t * t * b.x,
                       y: m * m * a.y + 2 * m * t * ctrl.y + t * t * b.y)
    }
}

/// A dome: half an ellipse standing on a flat base at `base.y`, y-DOWN.
private func pDomeA(_ c: CGContext, base: CGPoint, rx: CGFloat, ry: CGFloat, _ col: CGColor) {
    var pts: [CGPoint] = []
    for i in 0...44 {
        let a = CGFloat(i) / 44 * .pi
        pts.append(CGPoint(x: base.x - cos(a) * rx, y: base.y - sin(a) * ry))
    }
    sPoly(c, pts, col)
}

/// A featureless standing figure: rounded-rect torso, a neck and a clearly separate dome head.
private func pFigureA(_ c: CGContext, x: CGFloat, footY: CGFloat, h: CGFloat, w: CGFloat,
                      _ col: CGColor) {
    let headR = w * 0.44
    let headC = CGPoint(x: x, y: footY - h + headR)
    let bodyTop = headC.y + headR * 1.62
    sRect(c, CGRect(x: x - w * 0.16, y: headC.y + headR * 0.6, width: w * 0.32, height: headR),
          w * 0.12, aShade(col, 0.86))
    sRect(c, CGRect(x: x - w / 2, y: bodyTop, width: w, height: footY - bodyTop), w * 0.4, col)
    sEllipse(c, headC, headR, headR * 1.1, col)
}

// MARK: - 21 Bulgaria — crossed-cables

/// A socket plate with a notched mouth and a lamp circle. `lit` 0..1 drives the glow.
private func pSocketA(_ c: CGContext, cx: CGFloat, label: String, lampCol: CGColor, lit: CGFloat,
                      bone: CGColor, dark: CGColor) {
    let plate = CGRect(x: cx - 116, y: 1012, width: 232, height: 196)
    sRect(c, CGRect(x: plate.minX + 10, y: plate.minY + 14, width: plate.width,
                    height: plate.height), 26, oRGB("#000000", 0.30))
    sRect(c, plate, 26, bone)
    sRect(c, CGRect(x: cx - 56, y: 1000, width: 112, height: 50), 14, dark)
    sRect(c, CGRect(x: cx - 20, y: 994, width: 40, height: 44), 11, mixA(dark, bone, 0.2))
    sText(c, label, sFont(46, .heavy), dark, cx: cx, top: 1056, width: 232, track: 5)
    if lit > 0.02 {
        sEllipse(c, CGPoint(x: cx, y: 1150), 76 + 20 * lit, 76 + 20 * lit,
                 lampCol.copy(alpha: 0.30 * lit)!)
    }
    sEllipse(c, CGPoint(x: cx, y: 1150), 46, 46, mixA(aShade(lampCol, 0.32), lampCol, lit))
    sEllipse(c, CGPoint(x: cx - 15, y: 1137), 13, 10, oRGB("#FFFFFF", 0.20 + 0.55 * lit))
    lCircA(c, CGPoint(x: cx, y: 1150), 46, 8, dark)
    for s in [CGFloat(-1), 1] {
        sEllipse(c, CGPoint(x: cx + s * 92, y: 1190), 9, 9, aShade(bone, 0.6))
    }
}

/// The three consequence icons: rice bowl, side chair, signpost.
private func pConseqA(_ c: CGContext, kind: Int, at p: CGPoint, _ col: CGColor, _ hot: CGColor) {
    let k: CGFloat = 0.7
    switch kind {
    case 0:
        var bowl: [CGPoint] = [CGPoint(x: p.x - 58 * k, y: p.y - 6)]
        for i in 0...20 {
            let a = CGFloat(i) / 20 * .pi
            bowl.append(CGPoint(x: p.x - cos(a) * 58 * k, y: p.y - 6 + sin(a) * 46 * k))
        }
        sPoly(c, bowl, col)
        sRect(c, CGRect(x: p.x - 70 * k, y: p.y - 20, width: 140 * k, height: 20), 10, hot)
        sRect(c, CGRect(x: p.x - 40 * k, y: p.y + 52 * k, width: 80 * k, height: 14), 7, col)
        for j in 0..<3 {
            let sx = p.x - 34 * k + CGFloat(j) * 34 * k
            lStrokeA(c, lQuadA(CGPoint(x: sx, y: p.y - 34), CGPoint(x: sx + 14, y: p.y - 54),
                               CGPoint(x: sx - 4, y: p.y - 74)), 8, col.copy(alpha: 0.7)!)
        }
    case 1:
        sRect(c, CGRect(x: p.x - 62 * k, y: p.y - 92 * k, width: 26, height: 108 * k), 10, col)
        sRect(c, CGRect(x: p.x - 70 * k, y: p.y - 102 * k, width: 122 * k, height: 22), 10, hot)
        sRect(c, CGRect(x: p.x - 70 * k, y: p.y + 6, width: 132 * k, height: 24), 11, col)
        sRect(c, CGRect(x: p.x - 60 * k, y: p.y + 30, width: 20, height: 62 * k), 9, col)
        sRect(c, CGRect(x: p.x + 40 * k, y: p.y + 30, width: 20, height: 62 * k), 9, col)
    default:
        sRect(c, CGRect(x: p.x - 11, y: p.y - 92 * k, width: 22, height: 186 * k), 10, col)
        sPoly(c, [CGPoint(x: p.x - 70, y: p.y - 90 * k), CGPoint(x: p.x + 40, y: p.y - 90 * k),
                  CGPoint(x: p.x + 74, y: p.y - 62 * k), CGPoint(x: p.x + 40, y: p.y - 34 * k),
                  CGPoint(x: p.x - 70, y: p.y - 34 * k)], hot)
        sPoly(c, [CGPoint(x: p.x + 68, y: p.y - 16), CGPoint(x: p.x - 42, y: p.y - 16),
                  CGPoint(x: p.x - 76, y: p.y + 12), CGPoint(x: p.x - 42, y: p.y + 40),
                  CGPoint(x: p.x + 68, y: p.y + 40)], col)
    }
}

func sceneCrossedCables(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = oRGB("#0E3A22"), red = c8(r, "accent", "#DD4F2C")
    let bone = oRGB("#F3E9D8"), green = oRGB("#3FC271"), dark = oRGB("#10261A")
    let slack = oRGB("#8E8778")
    ground(c, deep: deep, accent: red, f: f, pattern: .grid)
    headline(c, s8(r, "headline"), f: f)

    // A schematic frame, so the diagram owns the whole width rather than floating in the middle.
    let board = CGRect(x: 96, y: 466, width: 888, height: 884)
    lRingA(c, board, 34, 6, oRGB("#FFF6EC", 0.28), dash: [26, 22])
    for p in [CGPoint(x: board.minX + 34, y: board.minY + 34),
              CGPoint(x: board.maxX - 34, y: board.minY + 34),
              CGPoint(x: board.minX + 34, y: board.maxY - 34),
              CGPoint(x: board.maxX - 34, y: board.maxY - 34)] {
        lCircA(c, p, 15, 6, oRGB("#FFF6EC", 0.30))
        lStrokeA(c, [CGPoint(x: p.x - 11, y: p.y), CGPoint(x: p.x + 11, y: p.y)], 5,
                 oRGB("#FFF6EC", 0.30))
    }

    let intro = back(q(f, -6, 18))
    let nod1 = q(f, 36, 24), nod2 = q(f, 84, 24), shake = q(f, 126, 24)
    let nodOff = (f >= 36 && f < 60 ? sin(nod1 * .pi * 4) * 34 * (1 - nod1 * 0.4) : 0)
        + (f >= 84 && f < 108 ? sin(nod2 * .pi * 4) * 34 * (1 - nod2 * 0.4) : 0)
    let shakeOff = f >= 126 && f < 150 ? sin(shake * .pi * 4) * 42 * (1 - shake * 0.4) : 0
    let hx = 540 + shakeOff, hy = 800 + nodOff

    // Head on its pin pivot, with the two axis arrows on its face.
    sEllipse(c, CGPoint(x: 540, y: 852), 34, 34, bone)
    sRect(c, CGRect(x: 516, y: 846, width: 48, height: 72), 12, bone)
    lStrokeA(c, [CGPoint(x: 470, y: 918), CGPoint(x: 610, y: 918)], 12, bone)
    c.saveGState(); c.setAlpha(min(1, intro))
    pDomeA(c, base: CGPoint(x: hx, y: hy + 130 * intro), rx: 188 * intro, ry: 272 * intro,
           oRGB("#F8D68C"))
    pDomeA(c, base: CGPoint(x: hx, y: hy + 120 * intro), rx: 176 * intro, ry: 260 * intro, bone)
    c.restoreGState()
    let vLive: CGFloat = (f >= 36 && f < 62) || (f >= 84 && f < 112) ? 1 : 0.3
    let hLive: CGFloat = f >= 126 && f < 156 ? 1 : 0.3
    let vc = mixA(oRGB("#9AA79A"), red, vLive), hc = mixA(oRGB("#9AA79A"), green, hLive)
    lStrokeA(c, [CGPoint(x: hx - 88, y: hy - 218), CGPoint(x: hx - 88, y: hy - 62)], 13, vc)
    for s in [CGFloat(-1), 1] {
        sPoly(c, [CGPoint(x: hx - 88, y: hy - 140 + s * 88),
                  CGPoint(x: hx - 118, y: hy - 140 + s * 46),
                  CGPoint(x: hx - 58, y: hy - 140 + s * 46)], vc)
    }
    lStrokeA(c, [CGPoint(x: hx + 14, y: hy - 140), CGPoint(x: hx + 170, y: hy - 140)], 13, hc)
    for s in [CGFloat(-1), 1] {
        sPoly(c, [CGPoint(x: hx + 92 + s * 88, y: hy - 140),
                  CGPoint(x: hx + 92 + s * 46, y: hy - 170),
                  CGPoint(x: hx + 92 + s * 46, y: hy - 110)], hc)
    }
    let mouth = ease(q(f, 156, 14))
    sEllipse(c, CGPoint(x: hx, y: hy - 44), 74, 8 + 32 * mouth, dark)
    if mouth > 0.4 { sEllipse(c, CGPoint(x: hx, y: hy - 34), 48, 16 * mouth, mixA(dark, red, 0.5)) }

    // Cables. The left anchor is the nod input, the right anchor the shake input.
    let swap = easeIO(q(f, 60, 24))
    let sag = 22 + 230 * ease(q(f, 164, 26))
    let restY: CGFloat = 1002
    for i in 0..<2 {
        let ax = hx + (i == 0 ? -132 : 132), ay = hy - 4
        let home: CGFloat = i == 0 ? 340 : 740
        let away: CGFloat = i == 0 ? 740 : 340
        let px = home + (away - home) * swap
        let py = restY - (i == 0 ? 190 : 56) * sin(swap * .pi)
        let live: CGFloat = f < 60 ? (i == 0 ? nod1 : 0) : (f >= 84 ? 1 : 0)
        let col = f >= 164 ? slack : mixA(bone, red, min(1, live) * (f >= 84 ? 1 : 0.6))
        let pts = lQuadA(CGPoint(x: ax, y: ay), CGPoint(x: (ax + px) / 2, y: (ay + py) / 2 + sag),
                         CGPoint(x: px, y: py))
        lStrokeA(c, pts, 30, oRGB("#000000", 0.24))
        lStrokeA(c, pts, 21, col)
        sEllipse(c, CGPoint(x: px, y: py), 25, 25, f >= 164 ? slack : col)
        sRect(c, CGRect(x: px - 14, y: py, width: 28, height: 40), 8, dark)
    }

    // Sockets and lamps. Nod fires DA until the swap, NE after it; the shake fires DA.
    let daLit = max(f >= 36 && f < 84 ? pulse(min(1, nod1 * 1.4)) : 0,
                    max(f >= 126 && f < 168 ? min(1, shake * 2) : 0, f >= 168 ? 1 : 0))
    let neLit = max(f >= 84 && f < 126 ? min(1, nod2 * 1.6) : 0, f >= 168 ? 1 : 0)
    pSocketA(c, cx: 340, label: "DA", lampCol: green, lit: daLit, bone: bone, dark: dark)
    pSocketA(c, cx: 740, label: "NE", lampCol: red, lit: neLit, bone: bone, dark: dark)

    // Spoken chips on rigid rods, bypassing the wiring entirely.
    let rod = ease(q(f, 158, 26))
    if rod > 0.01 {
        for i in 0..<2 {
            let tgt = CGPoint(x: i == 0 ? 340 : 740, y: 1098)
            let src = CGPoint(x: hx + (i == 0 ? -40 : 40), y: hy - 24)
            let tip = CGPoint(x: src.x + (tgt.x - src.x) * rod, y: src.y + (tgt.y - src.y) * rod)
            lStrokeA(c, [src, tip], 13, oRGB("#F8D68C"))
            let mid = CGPoint(x: src.x + (tip.x - src.x) * 0.54, y: src.y + (tip.y - src.y) * 0.54)
            sRect(c, CGRect(x: mid.x - 74, y: mid.y - 38, width: 148, height: 76), 36,
                  i == 0 ? green : red)
            sText(c, i == 0 ? "da" : "ne", sFont(48, .heavy), dark, cx: mid.x, top: mid.y - 32,
                  width: 148)
        }
    }

    // Consequence icons: they leave one by one, and only the signpost comes back.
    let outAt = [96, 108, 120]
    for k in 0..<3 {
        var dx = 1260 * ease(q(f, outAt[k], 16))
        if k == 2 { dx *= (1 - ease(q(f, 150, 18))) }
        let px = 250 + CGFloat(k) * 290 + dx
        guard px < 1260 else { continue }
        c.saveGState(); c.setAlpha(min(1, ease(q(f, 8 + k * 6, 16))))
        pConseqA(c, kind: k, at: CGPoint(x: px, y: 1306), bone, k == 2 ? green : red)
        c.restoreGState()
    }
    caption(c, s8(r, "line1"), f: f, at: 124)
}

// MARK: - 22 Iran — hollow-offer

/// The offered dish in one of three states: 0 dashed ghost, 1 heavy hollow, 2 filled saffron.
private func pDishA(_ c: CGContext, at p: CGPoint, state: Int, rock: CGFloat, saffron: CGColor,
                    chalk: CGColor, pine: CGColor) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rock); c.translateBy(x: -p.x, y: -(CH - p.y))
    var bowl: [CGPoint] = []
    for i in 0...30 {
        let a = CGFloat(i) / 30 * .pi
        bowl.append(CGPoint(x: p.x - cos(a) * 118, y: p.y + sin(a) * 62))
    }
    if state == 2 {
        sPoly(c, bowl + [CGPoint(x: p.x + 118, y: p.y)], saffron)
        sRect(c, CGRect(x: p.x - 128, y: p.y - 16, width: 256, height: 26), 13,
              aShade(saffron, 0.82))
        sEllipse(c, CGPoint(x: p.x - 40, y: p.y + 24), 30, 14, aTint(saffron, 0.35))
        sEllipse(c, CGPoint(x: p.x + 34, y: p.y + 30), 20, 10, aTint(saffron, 0.25))
    }
    let col = state == 0 ? chalk : pine
    let w: CGFloat = state == 0 ? 8 : 20
    lStrokeA(c, bowl, w, col, dash: state == 0 ? [22, 18] : nil)
    lStrokeA(c, [CGPoint(x: p.x - 130, y: p.y), CGPoint(x: p.x + 130, y: p.y)], w, col,
             dash: state == 0 ? [22, 18] : nil)
    c.restoreGState()
}

/// Ollie's own limbs, so the reaching arm can be animated instead of picked from a fixed pose.
/// Mirrors the geometry in ollie.swift exactly; call it before `ollie(..., limbs: false)`.
private func pOllieLimbsA(_ c: CGContext, feet: CGPoint, scale s: CGFloat, reach: CGPoint) {
    func w(_ lx: CGFloat, _ ly: CGFloat) -> CGPoint {
        CGPoint(x: feet.x + lx * s, y: feet.y - ly * s)
    }
    sEllipse(c, CGPoint(x: feet.x, y: feet.y - 6 * s), 129 * s, 30 * s, oRGB("#000000", 0.22))
    for dx in [CGFloat(-52), 52] {
        lStrokeA(c, [w(dx, 72), w(dx, 22)], 24 * s + 13, RIM_D)
        sEllipse(c, w(dx + (dx < 0 ? -6 : 6), 16), 28 * s + 13, 14 * s + 13, RIM_D)
        lStrokeA(c, [w(dx, 72), w(dx, 22)], 24 * s, OLLIE_LIMB)
        sEllipse(c, w(dx + (dx < 0 ? -6 : 6), 16), 28 * s, 14 * s, OLLIE_INK)
    }
    // Right arm hangs; the left one reaches wherever the scene sends it.
    let rs = w(134, 180), rh = w(212, 166), ls = w(-134, 180)
    for (a, b, hand) in [(rs, rh, rh), (ls, reach, reach)] {
        lStrokeA(c, [a, b], 26 * s + 13, RIM_D)
        sEllipse(c, hand, 32 * s + 13, 32 * s + 13, RIM_D)
    }
    for (a, b, hand) in [(rs, rh, rh), (ls, reach, reach)] {
        lStrokeA(c, [a, b], 26 * s, OLLIE_LIMB)
        sEllipse(c, hand, 32 * s, 32 * s, OLLIE_LIMB)
    }
}

/// A shoulder angle marker: an arc plus the limb's current angle as a tick.
private func pAngleA(_ c: CGContext, at p: CGPoint, ang: CGFloat, col: CGColor) {
    c.saveGState(); c.setStrokeColor(col); c.setLineWidth(7)
    c.addArc(center: CGPoint(x: p.x, y: CH - p.y), radius: 66, startAngle: ang - 0.34,
             endAngle: ang + 0.34, clockwise: false)
    c.strokePath(); c.restoreGState()
    lStrokeA(c, [p, CGPoint(x: p.x + cos(ang) * 80, y: p.y - sin(ang) * 80)], 7, col)
}

func sceneHollowOffer(_ c: CGContext, _ r: R8, _ f: Int) {
    let wall = oRGB("#BEDCD8"), floor = oRGB("#F1E3CB"), pine = oRGB("#1F4038")
    let saffron = oRGB("#F2A324"), chalk = oRGB("#F4FAF7"), ink = oRGB("#123A38")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, wall)
    // A tiled niche fills the wall, so the air above the figures is never a dead band.
    c.setFillColor(oRGB("#9AC6C0"))
    c.addPath(aArchPath(CGRect(x: 250, y: 470, width: 580, height: 760))); c.fillPath()
    c.saveGState(); c.setStrokeColor(oRGB("#7FB4AE")); c.setLineWidth(12)
    c.addPath(aArchPath(CGRect(x: 250, y: 470, width: 580, height: 760))); c.strokePath()
    c.restoreGState()
    for k in 0..<4 {
        let y = 700 + CGFloat(k) * 130
        lStrokeA(c, [CGPoint(x: 268, y: y), CGPoint(x: 812, y: y)], 5, oRGB("#7FB0AA"))
    }
    for k in 0..<5 {
        lStrokeA(c, [CGPoint(x: 268 + CGFloat(k) * 136, y: 560),
                     CGPoint(x: 268 + CGFloat(k) * 136, y: 1220)], 5, oRGB("#7FB0AA"))
    }
    for (li, lx) in [CGFloat(120), 960].enumerated() {
        let sway = sin(CGFloat(f) * 0.045 + CGFloat(li) * 2.1) * 16
        lStrokeA(c, [CGPoint(x: lx, y: 400), CGPoint(x: lx + sway * 0.4, y: 560)], 6,
                 oRGB("#7FB4AE"))
        sPoly(c, [CGPoint(x: lx + sway * 0.5 - 46, y: 600), CGPoint(x: lx + sway * 0.5 + 46, y: 600),
                  CGPoint(x: lx + sway + 30, y: 730), CGPoint(x: lx + sway - 30, y: 730)], saffron)
        sRect(c, CGRect(x: lx + sway * 0.4 - 34, y: 560, width: 68, height: 44), 12, pine)
        sRect(c, CGRect(x: lx + sway - 24, y: 730, width: 48, height: 20), 9, pine)
    }
    sRect(c, CGRect(x: 0, y: 1400, width: CW, height: CH - 1400), 0, floor)
    sRect(c, CGRect(x: 0, y: 1386, width: CW, height: 22), 0, oRGB("#8FB6B0"))
    sRect(c, CGRect(x: 90, y: 1436, width: 900, height: 110), 16, oRGB("#C4553A"))
    aPattern(c, CGRect(x: 90, y: 1436, width: 900, height: 110), .chevron,
             ink: oRGB("#F1E3CB", 0.5), scale: 0.7)
    headline(c, s8(r, "headline"), f: f, ink: ink)

    let floorY: CGFloat = 1400
    let hostDip: CGFloat = -0.15 * ease(q(f, 96, 12)) * (1 - ease(q(f, 168, 14)))
    pFigureA(c, x: 180, footY: floorY, h: 560, w: 168, pine)

    // Which offer is on the table, and how solid it is.
    var state = -1
    var rock: CGFloat = 0
    let armOut: CGFloat
    if f < 30 { armOut = 0; state = -1 }
    else if f < 60 { armOut = ease(q(f, 30, 12)) * (1 - ease(q(f, 50, 10))) + 0.02; state = 0 }
    else if f < 96 { armOut = 1; state = 1; rock = wob(q(f, 74, 22), 0.12, 3) }
    else { armOut = 1; state = 2 }
    let shoulder = CGPoint(x: 254, y: 1120)
    let handHost = CGPoint(x: shoulder.x + 216 * max(0.16, armOut),
                           y: shoulder.y - 22 + 54 * (1 - armOut) - sin(hostDip) * 190)
    let hostDish = CGPoint(x: handHost.x + 86, y: handHost.y - 44)

    // Ollie the guest. His hand-bar crosses the dish's centre line every time it reaches, so an
    // offer with no substance is one his hand goes clean through.
    let feet = CGPoint(x: 920, y: floorY - abs(sin(CGFloat(f) * 0.07)) * 6)
    let sc: CGFloat = 1.0
    let probe: CGFloat
    if f < 36 { probe = 0 }
    else if f < 60 { probe = pulse(q(f, 36, 24)) }
    else if f < 96 { probe = pulse(q(f, 62, 30)) }
    else if f < 132 { probe = 0 }
    else if f < 156 { probe = ease(q(f, 132, 24)) }
    else { probe = 1 - 0.96 * ease(q(f, 156, 30)) }
    let ollieDip: CGFloat = 0.15 * ease(q(f, 170, 16))
    let handO = CGPoint(x: 708 - 212 * probe,
                        y: 1216 - 150 * probe + sin(ollieDip) * 150)
    let transfer = f >= 150 ? ease(q(f, 150, 10)) : 0
    let dishP = CGPoint(x: hostDish.x + (handO.x - 6 - hostDish.x) * transfer,
                        y: hostDish.y + (handO.y - 54 - hostDish.y) * transfer)

    // Host arm first, then the dish over it, so a hollow outline is never lost in the limb.
    lStrokeA(c, [shoulder, handHost], 40, pine)
    sRect(c, CGRect(x: handHost.x - 34, y: handHost.y - 21, width: 112, height: 42), 21, pine)
    pAngleA(c, at: shoulder, ang: hostDip, col: oRGB("#1F4038", 0.5))

    pOllieLimbsA(c, feet: feet, scale: sc, reach: handO)
    ollie(c, feet: feet, scale: sc,
          expr: f >= 168 ? .delighted : (f >= 60 && f < 132 ? .worried : .neutral),
          pose: .idle, lean: 0.04 * probe, blink: blinkOf(f), limbs: false, shadow: false,
          rim: RIM_D, canvasHeight: CH)
    pAngleA(c, at: CGPoint(x: feet.x - 134 * sc, y: feet.y - 180 * sc), ang: .pi - ollieDip,
            col: oRGB("#8E3417", 0.75))
    if state >= 0 {
        pDishA(c, at: dishP, state: state, rock: rock, saffron: saffron, chalk: chalk, pine: pine)
    }
    // The ring ticks on the second offer: it resists, and says so.
    if f >= 72 && f < 96 {
        let t = q(f, 72, 22)
        for k in 0..<3 {
            let rr = 130 + CGFloat(k) * 46 + t * 110
            c.saveGState(); c.setStrokeColor(pine.copy(alpha: 0.5 * (1 - t))!); c.setLineWidth(8)
            c.addArc(center: CGPoint(x: dishP.x, y: CH - dishP.y), radius: rr,
                     startAngle: 0.5, endAngle: 1.6, clockwise: false)
            c.strokePath(); c.restoreGState()
        }
    }
    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 23 Japan — escalator-flip

/// One rider: a rounded-rect body with a dome head, drawn upright and never mirrored.
private func pRiderA(_ c: CGContext, at p: CGPoint, k: CGFloat, walking: Bool, phase: CGFloat,
                     body: CGColor, head: CGColor) {
    guard k > 0.03 else { return }
    let w = 86 * k
    sEllipse(c, CGPoint(x: p.x, y: p.y + 8), w * 0.62, 13 * k, oRGB("#0E1622", 0.16))
    if walking {
        let s = sin(phase) * 26
        lStrokeA(c, [CGPoint(x: p.x, y: p.y - 56), CGPoint(x: p.x + s * k, y: p.y)],
                 19 * max(k, 0.2), body)
        lStrokeA(c, [CGPoint(x: p.x, y: p.y - 56), CGPoint(x: p.x - s * k, y: p.y)],
                 19 * max(k, 0.2), body)
    }
    sRect(c, CGRect(x: p.x - w / 2, y: p.y - 176, width: w, height: walking ? 124 : 176),
          w * 0.42, body)
    sEllipse(c, CGPoint(x: p.x, y: p.y - 210), 37 * k, 39, head)
}

func sceneEscalatorFlip(_ c: CGContext, _ r: R8, _ f: Int) {
    let paper = oRGB("#F2F4F7"), steel = oRGB("#D3D9E2"), shade = oRGB("#A8B4C4")
    let slate = oRGB("#4C5A6E"), crimson = c8(r, "accent", "#DD2C4A"), ink = oRGB("#1A2230")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, paper)
    aPattern(c, CGRect(x: 0, y: 470, width: CW, height: 1060), .grid, ink: oRGB("#1A2230", 0.07),
             scale: 1.5)
    // Ceiling rail, a hanging concourse sign and a tiled floor: the slab has a station round it.
    sRect(c, CGRect(x: 0, y: 470, width: CW, height: 16), 0, shade)
    sRect(c, CGRect(x: 0, y: 1440, width: CW, height: 130), 0, oRGB("#E2E7EE"))
    lStrokeA(c, [CGPoint(x: 0, y: 1440), CGPoint(x: CW, y: 1440)], 7, shade)
    for k in 0..<9 {
        lStrokeA(c, [CGPoint(x: CGFloat(k) * 130 + 30, y: 1450),
                     CGPoint(x: CGFloat(k) * 130 - 30, y: 1560)], 4, oRGB("#CDD5DF"))
    }
    let hy = headline(c, s8(r, "headline"), f: f, ink: ink)
    let rule = ease(q(f, 18, 20))
    lStrokeA(c, [CGPoint(x: 540 - 210 * rule, y: hy + 40),
                 CGPoint(x: 540 + 210 * rule, y: hy + 40)], 9, crimson)

    // The hinge: scaleX 1 -> 0 -> -1 about x=540, with two frames held edge-on.
    var sx: CGFloat = 1
    if f >= 72 && f < 86 { sx = 1 - easeIO(q(f, 72, 14)) }
    else if f >= 86 && f < 88 { sx = 0 }
    else if f >= 88 && f < 102 { sx = -easeIO(q(f, 88, 14)) }
    else if f >= 102 { sx = -1 }
    func mir(_ x: CGFloat) -> CGFloat { 540 + (x - 540) * sx }

    let dx: CGFloat = 0.648, dy: CGFloat = -0.762
    let nx: CGFloat = -0.762, ny: CGFloat = -0.648
    let halfL: CGFloat = 500, halfW: CGFloat = 158
    func pt(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        CGPoint(x: mir(540 + dx * u + nx * v), y: 1000 + dy * u + ny * v)
    }
    sPoly(c, [pt(-halfL - 60, -halfW - 6), pt(halfL + 60, -halfW - 6),
              pt(halfL + 60, -halfW - 104), pt(-halfL - 60, -halfW - 104)], shade)
    // Treads, scrolling for all 198 frames and never breaking stride.
    let scroll = CGFloat(f) * 4.6
    let pitch: CGFloat = 58
    var k = -12
    while k < 30 {
        let u = -halfL - 60 + CGFloat(k) * pitch + scroll.truncatingRemainder(dividingBy: pitch)
        k += 1
        guard u > -halfL - 60, u < halfL + 60 else { continue }
        sPoly(c, [pt(u - 24, -halfW), pt(u + 24, -halfW), pt(u + 24, halfW), pt(u - 24, halfW)],
              steel)
        sPoly(c, [pt(u + 24, -halfW), pt(u + 31, -halfW), pt(u + 31, halfW), pt(u + 24, halfW)],
              shade)
    }
    lStrokeA(c, [pt(-halfL - 60, 0), pt(halfL + 60, 0)], 5, oRGB("#8FA0B4"), dash: [22, 20])
    for v in [halfW + 22, -halfW - 22] {
        sPoly(c, [pt(-halfL - 74, v - 13), pt(halfL + 74, v - 13),
                  pt(halfL + 74, v + 13), pt(-halfL - 74, v + 13)], slate)
    }

    // Riders. Standers ride the treads; a walker climbs the clear lane past them.
    // Riders leave the slab before their heads can reach the headline.
    let span = halfL + 300 + 160
    for i in 0..<3 {
        let u = (CGFloat(i) * 205 - 260 + scroll).truncatingRemainder(dividingBy: span) - halfL - 70
        guard u < 300 else { continue }
        pRiderA(c, at: pt(u, 96), k: abs(sx), walking: false, phase: 0, body: slate,
                head: oRGB("#6C7B90"))
    }
    let wu = ((CGFloat(f) * 12.4 + 300).truncatingRemainder(dividingBy: span * 1.3)) - halfL - 130
    if wu < 300 {
        pRiderA(c, at: pt(wu, -96), k: abs(sx), walking: true, phase: CGFloat(f) * 0.5,
                body: oRGB("#26344A"), head: oRGB("#6C7B90"))
    }

    // Newel post at the low end, carrying the city chip.
    let post = pt(-halfL - 108, 0)
    sRect(c, CGRect(x: post.x - 80, y: post.y - 34, width: 160, height: 210), 24, slate)
    let chipW: CGFloat = 280 * max(0.06, abs(sx))
    sRect(c, CGRect(x: post.x - chipW / 2, y: post.y - 168, width: chipW, height: 96), 22, crimson)
    if abs(sx) > 0.5 {
        sText(c, sx > 0 ? "TOKYO" : "OSAKA", sFont(50, .heavy), oRGB("#FFF6EC"), cx: post.x,
              top: post.y - 138, width: 320, track: 4)
    }
    if f >= 162 {
        let uw = ease(q(f, 162, 20)) * 140
        lStrokeA(c, [CGPoint(x: post.x - uw, y: post.y - 48),
                     CGPoint(x: post.x + uw, y: post.y - 48)], 10, crimson)
    }
    if abs(sx) < 0.14 {
        let a = 1 - abs(sx) / 0.14
        sRect(c, CGRect(x: 522, y: 500, width: 36, height: 960), 18, crimson.copy(alpha: 0.3 * a)!)
        sRect(c, CGRect(x: 534, y: 500, width: 12, height: 960), 6, crimson.copy(alpha: a)!)
    }
    // Hanging signage, in front of everything the way station signage actually hangs.
    lStrokeA(c, [CGPoint(x: 220, y: 486), CGPoint(x: 220, y: 530)], 6, shade)
    lStrokeA(c, [CGPoint(x: 480, y: 486), CGPoint(x: 480, y: 530)], 6, shade)
    sRect(c, CGRect(x: 170, y: 530, width: 360, height: 90), 12, slate)
    sText(c, "CONCOURSE", sFont(40, .bold), oRGB("#F2F4F7"), cx: 350, top: 556, width: 360,
          track: 3)
    caption(c, s8(r, "line1"), f: f, at: 128, rim: oRGB("#B9C2D0"))
}

// MARK: - 24 Niger — outbid

/// One suitor: a tall narrow column, a head oval and whatever ornament he has bid so far.
private func pSuitorA(_ c: CGContext, x: CGFloat, ground gy: CGFloat, plume: CGFloat,
                      stripe: CGFloat, tooth: CGFloat, centre: CGFloat, beads: Int,
                      bells: CGFloat, ink: CGColor, ochre: CGColor, chalk: CGColor) {
    let topY = gy - 340
    sEllipse(c, CGPoint(x: x, y: gy + 8), 74, 16, oRGB("#6B4A22", 0.32))
    sRect(c, CGRect(x: x - 48, y: topY, width: 96, height: gy - topY), 40, ink)
    let head = CGPoint(x: x, y: topY - 58)
    sEllipse(c, head, 60, 72, ink)
    if plume > 1 {
        lStrokeA(c, lQuadA(CGPoint(x: x, y: head.y - 62),
                           CGPoint(x: x - 30, y: head.y - 62 - plume * 0.6),
                           CGPoint(x: x + 16, y: head.y - 62 - plume)), 18, ink)
        for k in 0..<10 {
            let t = CGFloat(k) / 9
            let py = head.y - 62 - plume * t
            let px = x - 30 * sin(t * .pi) + 16 * t * t
            lStrokeA(c, [CGPoint(x: px, y: py), CGPoint(x: px - 34 - 16 * t, y: py - 18)], 8, chalk)
            lStrokeA(c, [CGPoint(x: px, y: py), CGPoint(x: px + 34 + 16 * t, y: py - 18)], 8, ochre)
        }
    }
    if stripe > 0.01 {
        c.saveGState(); c.setAlpha(stripe)
        for k in 0..<3 {
            sRect(c, CGRect(x: head.x - 58, y: head.y - 40 + CGFloat(k) * 28, width: 116,
                            height: 13), 6, ochre)
        }
        c.restoreGState()
    }
    if centre > 0.01 {
        c.saveGState(); c.setAlpha(centre)
        sRect(c, CGRect(x: head.x - 6, y: head.y - 68, width: 12, height: 132), 6, chalk)
        c.restoreGState()
    }
    if tooth > 0.01 {
        c.saveGState(); c.setAlpha(tooth)
        sRect(c, CGRect(x: head.x - 40, y: head.y + 32, width: 80, height: 23), 8, chalk)
        c.restoreGState()
    }
    for rI in 0..<max(0, beads) {
        for k in 0..<8 {
            sEllipse(c, CGPoint(x: x - 50 + CGFloat(k) * 14.5, y: topY + 40 + CGFloat(rI) * 34),
                     9, 9, k % 2 == 0 ? chalk : ochre)
        }
    }
    if bells > 0.01 {
        c.saveGState(); c.setAlpha(bells)
        for k in 0..<4 {
            sEllipse(c, CGPoint(x: x - 34 + CGFloat(k) * 23, y: gy - 40), 11, 13, ochre)
        }
        c.restoreGState()
    }
}

func sceneOutbid(_ c: CGContext, _ r: R8, _ f: Int) {
    let sky = oRGB("#EBD9B4"), sand = oRGB("#D5A85C"), ink = oRGB("#241B14")
    let ochre = oRGB("#B4581F"), chalk = oRGB("#F6EEDC"), ribbon = c8(r, "accent", "#DD7C2C")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, sky)
    let gy: CGFloat = 1360
    sEllipse(c, CGPoint(x: 540, y: 1010), 330, 330, oRGB("#F3E0B4"))
    aRays(c, at: CGPoint(x: 540, y: 1010), count: 22, radius: 1300, colour: oRGB("#FFFFFF", 0.36),
          spin: CGFloat(f) * 0.002)
    var dune: [CGPoint] = [CGPoint(x: -20, y: 1360)]
    for k in 0...20 {
        let x = -20 + CGFloat(k) * 56
        dune.append(CGPoint(x: x, y: 1206 + sin(CGFloat(k) * 0.7) * 32))
    }
    dune.append(CGPoint(x: 1100, y: 1360))
    sPoly(c, dune, oRGB("#DFC38A"))
    // A distant crowd ringing the dance ground, irregular so it never reads as a fence.
    for k in 0..<34 {
        let x = -10 + CGFloat(k) * 33 + sRnd(k * 5) * 26
        let h = 52 + sRnd(k * 7) * 74
        let col = k % 3 == 0 ? oRGB("#6E4E2A") : oRGB("#84603A")
        sRect(c, CGRect(x: x - 17, y: 1300 - h, width: 34, height: h), 16, col)
        sEllipse(c, CGPoint(x: x, y: 1300 - h - 4), 19, 21, col)
        if sRnd(k * 11) > 0.66 {
            sPoly(c, [CGPoint(x: x - 24, y: 1300 - h - 12), CGPoint(x: x + 24, y: 1300 - h - 12),
                      CGPoint(x: x, y: 1300 - h - 48)], oRGB("#A8763C"))
        }
    }
    sRect(c, CGRect(x: 0, y: gy, width: CW, height: CH - gy), 0, sand)
    aHalftone(c, CGRect(x: 0, y: gy, width: CW, height: 240), colour: oRGB("#8A5A1E", 0.42),
              pitch: 24, angle: 0, from: 0.15, to: 0.9)
    lStrokeA(c, [CGPoint(x: 0, y: gy), CGPoint(x: CW, y: gy)], 9, oRGB("#9A6A28"))
    headline(c, s8(r, "headline"), f: f, ink: ink)

    let xs: [CGFloat] = [280, 540, 800]
    let steps: [[(Int, CGFloat)]] = [[(49, 80), (81, 150), (112, 200)],
                                     [(60, 124), (91, 216), (118, 290)],
                                     [(70, 176), (102, 296), (120, 380)]]
    let orn: [[Int]] = [[18, 85, 39, 81, 108], [28, 95, 55, 91, 103], [39, 105, 44, 102, 105]]
    let shed = f >= 162 ? ease(q(f, 162, 3)) : 0
    let intro = back(q(f, -4, 18))

    for i in 0..<3 {
        var plume: CGFloat = 0
        for (fr, h) in steps[i] where f >= fr { plume = h * ease(q(f, fr, 8)) }
        let keep: CGFloat = (i == 1 || shed < 0.5) ? 1 : 0
        let beads = ((f >= orn[i][3] ? 1 : 0) + (f >= orn[i][4] ? 1 : 0))
        c.saveGState(); c.setAlpha(min(1, intro))
        pSuitorA(c, x: xs[i], ground: gy, plume: plume * keep * intro,
                 stripe: ease(q(f, orn[i][0], 8)) * keep, tooth: ease(q(f, orn[i][1], 8)) * keep,
                 centre: ease(q(f, orn[i][2], 8)) * keep, beads: keep > 0.5 ? beads : 0,
                 bells: ease(q(f, orn[i][3] + 6, 8)) * keep, ink: ink, ochre: ochre, chalk: chalk)
        c.restoreGState()
    }

    // Everything the losers wore, on the ground, one frame after the choice.
    if shed > 0 {
        for k in 0..<52 {
            let side: CGFloat = k % 2 == 0 ? 280 : 800
            let t = min(1, ease(q(f, 162 + k % 5, 20)))
            let x = side + (sRnd(k * 7) - 0.5) * 240
            let y0 = gy - 340 - sRnd(k * 3) * 320
            let y = y0 + (gy - 10 - y0) * t * t
            let w = 18 + sRnd(k * 11) * 34
            c.saveGState(); c.translateBy(x: x, y: CH - y); c.rotate(by: sRnd(k * 5) * 6 + t * 4)
            c.setFillColor([chalk, ochre, ink][k % 3])
            c.fill(CGRect(x: -w / 2, y: -7, width: w, height: 14)); c.restoreGState()
        }
        for k in 0..<8 {
            let side: CGFloat = k % 2 == 0 ? 280 : 800
            let t = ease(q(f, 163, 26))
            sEllipse(c, CGPoint(x: side + (sRnd(k * 13) - 0.5) * 220, y: gy - 12 - t * 44),
                     34 + t * 68, 20 + t * 30, oRGB("#C79A55", 0.42 * (1 - t)))
        }
    }
    // Calabash pots on the dance ground, so the foreground band carries something.
    for (k, cx) in [CGFloat(120), 975, 690].enumerated() {
        let by = gy + 4 + CGFloat(k) * 12
        sEllipse(c, CGPoint(x: cx, y: by + 6), 62, 16, oRGB("#6B4A22", 0.3))
        sEllipse(c, CGPoint(x: cx, y: by - 44), 58, 52, oRGB("#8A5A1E"))
        sEllipse(c, CGPoint(x: cx, y: by - 84), 34, 20, oRGB("#C08B44"))
        sRect(c, CGRect(x: cx - 40, y: by - 62, width: 80, height: 14), 7, oRGB("#B4581F"))
    }

    // The chooser: the only thing that translates in six seconds.
    if f >= 118 {
        let wx = 1040 - (1040 - 668) * min(1, CGFloat(f - 118) / 32)
        let step = abs(sin(CGFloat(f) * 0.32))
        sEllipse(c, CGPoint(x: wx, y: gy + 10), 54, 14, oRGB("#6B4A22", 0.3))
        sPoly(c, [CGPoint(x: wx - 84, y: gy), CGPoint(x: wx + 84, y: gy),
                  CGPoint(x: wx + 44, y: gy - 200), CGPoint(x: wx - 44, y: gy - 200)],
              oRGB("#3A2A50"))
        sRect(c, CGRect(x: wx - 46, y: gy - 350, width: 92, height: 170), 40, oRGB("#2C2038"))
        sEllipse(c, CGPoint(x: wx, y: gy - 390), 50, 54, oRGB("#2C2038"))
        sPoly(c, [CGPoint(x: wx - 62, y: gy - 408), CGPoint(x: wx + 62, y: gy - 408),
                  CGPoint(x: wx, y: gy - 500)], oRGB("#7C3A5A"))
        lStrokeA(c, [CGPoint(x: wx - 30, y: gy - 40), CGPoint(x: wx - 30 - step * 30, y: gy)], 20,
                 oRGB("#3A2A50"))
        let lift = ease(q(f, 150, 12))
        let rp = CGPoint(x: wx - 44 - 26 * lift, y: gy - 330 - 200 * lift)
        lStrokeA(c, [CGPoint(x: wx - 42, y: gy - 300), rp], 20, oRGB("#2C2038"))
        if f < 158 { sRect(c, CGRect(x: rp.x - 30, y: rp.y - 18, width: 60, height: 36), 14, ribbon) }
        if f >= 158 {
            let crest = gy - 340 - 58 - 62 - 290
            sRect(c, CGRect(x: 512, y: crest - 42, width: 68, height: 40), 17, ribbon)
            lStrokeA(c, [CGPoint(x: 546, y: crest - 2), CGPoint(x: 528, y: crest + 56)], 10, ribbon)
        }
    }
    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 25 Czechia — stub-origin

private func pGlassA(_ c: CGContext, x: CGFloat, base: CGFloat, k: CGFloat, amber: CGColor,
                     foam: CGColor, glass: CGColor) {
    guard k > 0.02 else { return }
    let w: CGFloat = 150, h: CGFloat = 286
    sEllipse(c, CGPoint(x: x, y: base + 8), w * 0.56, 18, oRGB("#000000", 0.30))
    sRect(c, CGRect(x: x - w / 2, y: base - h, width: w, height: h), 18, glass)
    sRect(c, CGRect(x: x - w / 2 + 10, y: base - h + 60, width: w - 20, height: h - 76), 13, amber)
    sRect(c, CGRect(x: x - w / 2 + 10, y: base - h + 16, width: w - 20, height: 56), 13, foam)
    sEllipse(c, CGPoint(x: x, y: base - h + 22), w / 2 - 10, 18, foam)
    sRect(c, CGRect(x: x - w / 2 + 22, y: base - h + 84, width: 18, height: h - 140), 9,
          oRGB("#FFFFFF", 0.28))
    sRect(c, CGRect(x: x + w / 2 - 6, y: base - h + 70, width: 40, height: 140), 20,
          oRGB("#FFFFFF", 0.14))
    sRect(c, CGRect(x: x - w / 2, y: base - 18, width: w, height: 18), 9, aTint(glass, 0.3))
}

func sceneStubOrigin(_ c: CGContext, _ r: R8, _ f: Int) {
    let blue = oRGB("#132C55"), bone = oRGB("#EFE2CA"), red = c8(r, "accent", "#DD362C")
    let amber = oRGB("#D89323"), foam = oRGB("#FBF3E2"), glass = oRGB("#C9D8E4", 0.55)
    ground(c, deep: blue, accent: red, f: f, pattern: .stripes, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    // Panelled back wall the whole width, then bar-back shelving on the right.
    sRect(c, CGRect(x: 0, y: 560, width: CW, height: 680), 0, aShade(blue, 0.66))
    for k in 0..<9 {
        lStrokeA(c, [CGPoint(x: CGFloat(k) * 124 + 40, y: 560),
                     CGPoint(x: CGFloat(k) * 124 + 40, y: 1240)], 5, oRGB("#FFFFFF", 0.07))
    }
    sRect(c, CGRect(x: 0, y: 560, width: CW, height: 22), 0, aTint(blue, 0.2))
    let bb = CGRect(x: 650, y: 620, width: 430, height: 620)
    sRect(c, bb, 0, aShade(blue, 0.44))
    for s in 0..<3 {
        let sy = 730 + CGFloat(s) * 172
        for b in 0..<7 {
            let bx = bb.minX + 34 + CGFloat(b) * 60
            let bh = 82 + sRnd(s * 7 + b) * 48
            let col = [amber, bone, red, oRGB("#2F7A4E")][((s * 7 + b) % 4)]
            sRect(c, CGRect(x: bx - 16, y: sy - bh, width: 32, height: bh), 10,
                  col.copy(alpha: 0.9)!)
            sRect(c, CGRect(x: bx - 7, y: sy - bh - 24, width: 14, height: 26), 6, aShade(col, 0.7))
        }
        sRect(c, CGRect(x: bb.minX, y: sy, width: bb.width, height: 15), 7, aTint(blue, 0.24))
    }
    for lx in [CGFloat(120), 960] {
        lStrokeA(c, [CGPoint(x: lx, y: 470), CGPoint(x: lx, y: 572)], 6, aTint(blue, 0.3))
        sPoly(c, [CGPoint(x: lx - 60, y: 648), CGPoint(x: lx + 60, y: 648),
                  CGPoint(x: lx + 26, y: 572), CGPoint(x: lx - 26, y: 572)], oRGB("#2E4A78"))
        sEllipse(c, CGPoint(x: lx, y: 660), 26, 20, oRGB("#FFE0A0"))
        sEllipse(c, CGPoint(x: lx, y: 664), 84, 60, oRGB("#FFE0A0", 0.10))
    }

    // Counter: the lip draws across, then the row settles onto it.
    let lip = ease(q(f, -4, 24))
    sRect(c, CGRect(x: 0, y: 1240, width: CW * lip, height: 30), 0, bone)
    sRect(c, CGRect(x: 0, y: 1270, width: CW * lip, height: 290), 0, aShade(blue, 0.78))
    aPattern(c, CGRect(x: 0, y: 1270, width: CW * lip, height: 290), .grid,
             ink: oRGB("#FFFFFF", 0.07), scale: 1.1)

    // Five bars. The stub is the origin and it never moves except at the correction.
    let xs: [CGFloat] = [200, 336, 452, 568, 684]
    let baseH: [CGFloat] = [150, 262, 262, 262, 262]
    let raise2 = back(q(f, 39, 20)) * (1 - ease(q(f, 158, 14)))
    let raiseStub = back(q(f, 158, 20))
    for i in 0..<5 {
        let settle = back(q(f, 6 + i * 3, 20))
        var h = baseH[i] * settle
        if i == 1 { h += 300 * raise2 }
        if i == 0 { h += 300 * raiseStub }
        var litT: CGFloat = 0
        if f >= 57 { litT = i <= 1 ? ease(q(f, 57 + i * 12, 10)) : 0 }
        if f >= 168 && i == 1 { litT *= (1 - ease(q(f, 168, 10))) }
        let col = mixA(bone, red, litT)
        let bx = xs[i]
        sEllipse(c, CGPoint(x: bx, y: 1248), 52, 13, oRGB("#000000", 0.3))
        if litT > 0.5 {
            sEllipse(c, CGPoint(x: bx, y: 1240 - h + 40), 76, 76, red.copy(alpha: 0.16)!)
        }
        sRect(c, CGRect(x: bx - 50, y: 1240 - h, width: 100, height: h), 50, col)
        sRect(c, CGRect(x: bx - 32, y: 1240 - h + 24, width: 20, height: max(12, h - 70)), 10,
              oRGB("#FFFFFF", 0.20))
    }
    // The origin bracket under the stub: the fixed end of every span.
    lStrokeA(c, [CGPoint(x: 148, y: 1198), CGPoint(x: 148, y: 1300)], 8, red)
    lStrokeA(c, [CGPoint(x: 148, y: 1300), CGPoint(x: 252, y: 1300)], 8, red)
    let spanT = f >= 57 ? min(1, ease(q(f, 57, 24))) * (f >= 168 ? 1 - ease(q(f, 168, 12)) : 1) : 0
    if spanT > 0.01 {
        sRect(c, CGRect(x: 146, y: 1290, width: (f >= 168 ? 108 : 288) * spanT, height: 22), 11, red)
    }

    // Two glasses arrive because two bars are lit, and one leaves when the span shortens.
    let inA = ease(q(f, 81, 22)), inB = ease(q(f, 93, 22))
    let outB = ease(q(f, 174, 22))
    let thud = wob(q(f, 100, 16), 6, 3)
    for k in 0..<3 where inB < 1 && inB > 0.05 {
        let sx = 1260 - (1260 - 440) * inB + 110 + CGFloat(k) * 52
        lStrokeA(c, [CGPoint(x: sx, y: 1300 + CGFloat(k) * 30),
                     CGPoint(x: sx + 84, y: 1300 + CGFloat(k) * 30)], 7,
                 oRGB("#FFF6EC", 0.32 * (1 - inB)))
    }
    pGlassA(c, x: 1260 - (1260 - 250) * inA, base: 1366 + thud, k: inA, amber: amber, foam: foam,
            glass: glass)
    if outB < 1 {
        pGlassA(c, x: 1260 - (1260 - 440) * inB + (1260 - 440) * outB, base: 1366 + thud * 0.7,
                k: inB, amber: amber, foam: foam, glass: glass)
    }
    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 26 Vietnam — ghost-ahead

private func pWalkYA(_ f: Int) -> CGFloat {
    let ff = CGFloat(f)
    if f < 30 { return 1490 - 60 * ease(q(f, 0, 30)) }
    if f < 66 { return 1430 - 130 * (ff - 30) / 36 }
    if f < 90 { return 1300 }
    if f < 108 { return 1300 + 160 * easeIO(q(f, 90, 18)) }
    if f < 168 { return 1460 - 760 * (ff - 108) / 60 }
    return 700 - 160 * (ff - 168) / 30
}

private func pGhostKA(_ f: Int) -> CGFloat {
    if f < 30 { return ease(q(f, 8, 20)) }
    if f < 66 { return 1 }
    if f < 75 { return 1 - ease(q(f, 66, 9)) }
    if f < 114 { return 0 }
    if f < 180 { return ease(q(f, 114, 12)) }
    return 1 - ease(q(f, 180, 16))
}

/// A motorbike seen from above: lozenge body, two dot wheels, a rider dot.
private func pBikeA(_ c: CGContext, at p: CGPoint, col: CGColor, ink: CGColor) {
    sRect(c, CGRect(x: p.x - 66, y: p.y - 25, width: 132, height: 50), 24, col)
    sEllipse(c, CGPoint(x: p.x - 48, y: p.y), 17, 17, ink)
    sEllipse(c, CGPoint(x: p.x + 48, y: p.y), 17, 17, ink)
    sRect(c, CGRect(x: p.x - 76, y: p.y - 30, width: 16, height: 60), 8, ink)
    sEllipse(c, CGPoint(x: p.x + 6, y: p.y), 24, 24, ink)
    sEllipse(c, CGPoint(x: p.x + 6, y: p.y), 12, 12, aTint(col, 0.3))
}

/// The walker from above, solid or as his own dashed projection.
private func pTokenA(_ c: CGContext, at p: CGPoint, solid: Bool, col: CGColor, k: CGFloat) {
    guard k > 0.02 else { return }
    if solid {
        sRect(c, CGRect(x: p.x - 78, y: p.y - 16, width: 156, height: 32), 16, col)
        sRect(c, CGRect(x: p.x - 26, y: p.y + 24, width: 22, height: 54), 11, col)
        sRect(c, CGRect(x: p.x + 4, y: p.y + 24, width: 22, height: 54), 11, col)
        sEllipse(c, CGPoint(x: p.x, y: p.y - 4), 44, 44, col)
        sEllipse(c, CGPoint(x: p.x, y: p.y - 4), 22, 22, oRGB("#8A2018"))
    } else {
        c.saveGState(); c.setAlpha(k)
        c.setStrokeColor(col); c.setLineWidth(8); c.setLineDash(phase: 0, lengths: [19, 15])
        c.addPath(CGPath(ellipseIn: CGRect(x: p.x - 44, y: CH - p.y + 4 - 44, width: 88,
                                           height: 88), transform: nil))
        c.strokePath()
        c.addPath(CGPath(roundedRect: CGRect(x: p.x - 78, y: CH - p.y - 16, width: 156, height: 32),
                         cornerWidth: 16, cornerHeight: 16, transform: nil))
        c.strokePath(); c.restoreGState()
    }
}

func sceneGhostAhead(_ c: CGContext, _ r: R8, _ f: Int) {
    let lacquer = oRGB("#5A1710"), road = oRGB("#7E1D14"), pave = oRGB("#C98A3C")
    let yellow = oRGB("#F2C230"), bone = oRGB("#F4EBDA"), alarm = oRGB("#FF3B24")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, lacquer)
    aRays(c, at: CGPoint(x: 540, y: 1020), count: 24, radius: 1400, colour: oRGB("#FFFFFF", 0.04),
          spin: CGFloat(f) * 0.003)
    sRect(c, CGRect(x: 0, y: 440, width: CW, height: 186), 0, pave)
    sRect(c, CGRect(x: 0, y: 1414, width: CW, height: 156), 0, pave)
    aPattern(c, CGRect(x: 0, y: 440, width: CW, height: 186), .grid, ink: oRGB("#8A5A1E", 0.35))
    aPattern(c, CGRect(x: 0, y: 1414, width: CW, height: 156), .grid, ink: oRGB("#8A5A1E", 0.35))
    sRect(c, CGRect(x: 0, y: 600, width: CW, height: 26), 0, oRGB("#8A5A1E"))
    sRect(c, CGRect(x: 0, y: 1414, width: CW, height: 26), 0, oRGB("#8A5A1E"))
    sRect(c, CGRect(x: 0, y: 626, width: CW, height: 788), 0, road)
    headline(c, s8(r, "headline"), f: f)

    let wy = pWalkYA(f), gk = pGhostKA(f)
    let gy = wy - 300 * gk
    let wx: CGFloat = 620

    if f >= 168 {
        let a = 0.16 * ease(q(f, 168, 18))
        sRect(c, CGRect(x: wx - 110, y: 636, width: 220, height: 770), 100, oRGB("#F4EBDA", a))
    }
    lStrokeA(c, [CGPoint(x: 872, y: 640), CGPoint(x: 872, y: 1402)], 7, oRGB("#F2C230", 0.45),
             dash: [26, 24])

    let lanes: [CGFloat] = [690, 778, 866, 954, 1042, 1130, 1218, 1306, 1394]
    let speeds: [CGFloat] = [11.5, 9.8, 12.6, 10.4, 13.2, 9.2, 11.6, 12.4, 10.8]
    // The last three lanes are phased so they reach the walker while he is standing still.
    let offs: [CGFloat] = [191, 382, 573, 764, 955, 1146, 1427, 1249, 1210]
    let stops: [CGFloat] = [0, 0, 0, 0, 0, 0, 706, 838, 970]
    let L: CGFloat = 1720
    for i in 0..<lanes.count {
        let lane = lanes[i], sp = speeds[i]
        let u = (CGFloat(f) * sp + offs[i]).truncatingRemainder(dividingBy: L)
        var x = 1280 - u
        var delta: CGFloat = 0
        if u > 408 {
            let fk = max(0, f - Int((u - 408) / sp))
            let gk2 = pGhostKA(fk)
            if gk2 > 0.5 {
                let gy2 = pWalkYA(fk) - 300 * gk2
                if lane > gy2 - 190 && lane < gy2 + 140 { delta = (gy2 + 168) - lane }
            }
            delta *= min(1, (u - 408) / 160)
        }
        var col = yellow
        // With no marker to solve for, the three nearest bikes simply run into him and stop.
        if i >= 6 {
            let stop = stops[i]
            if f >= 58 && f < 100 {
                if x < stop { x = stop; col = alarm }
                delta = 0
            } else if f >= 100 && f < 118 {
                let t = easeIO(q(f, 100, 18))
                if x < stop { x = stop + (x - stop) * t; if t < 0.45 { col = alarm } }
                delta = 0
            }
        }
        guard x > -160 else { continue }
        var track: [CGPoint] = [CGPoint(x: 1280, y: lane)]
        if delta != 0 {
            track.append(CGPoint(x: 872, y: lane))
            track.append(CGPoint(x: 712, y: lane + delta))
        }
        track.append(CGPoint(x: max(-80, x), y: lane + delta))
        lStrokeA(c, track, 6, oRGB("#F2C230", 0.34))
        pBikeA(c, at: CGPoint(x: x, y: lane + delta), col: col, ink: oRGB("#3A0D08"))
    }

    if gk > 0.02 {
        lStrokeA(c, [CGPoint(x: wx, y: wy - 56), CGPoint(x: wx, y: gy + 56)], 7,
                 oRGB("#F4EBDA", 0.6 * gk), dash: [16, 15])
        pTokenA(c, at: CGPoint(x: wx, y: gy), solid: false, col: bone, k: gk)
    }
    if f >= 62 && f < 100 {
        sEllipse(c, CGPoint(x: 660, y: wy), 106 + 34 * pulse(q(f, 62, 38)), 106,
                 alarm.copy(alpha: 0.22)!)
    }
    pTokenA(c, at: CGPoint(x: wx, y: wy), solid: true, col: bone, k: 1)
    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 27 Israel — column-order

private func pChipA(_ c: CGContext, at p: CGPoint, fill: CGColor, blank: Bool) {
    let w: CGFloat = 104, h: CGFloat = 66
    sRect(c, CGRect(x: p.x - w / 2 + 6, y: p.y - h / 2 + 7, width: w, height: h), 17,
          oRGB("#123049", 0.22))
    sRect(c, CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), 17,
          blank ? oRGB("#E7E0D2") : fill)
    if blank {
        lStrokeA(c, [CGPoint(x: p.x - 28, y: p.y), CGPoint(x: p.x + 28, y: p.y)], 6,
                 oRGB("#9CA6AE"), dash: [13, 11])
    } else {
        sRect(c, CGRect(x: p.x - w / 2 + 11, y: p.y - h / 2 + 10, width: 15, height: h - 20), 7,
              oRGB("#FFFFFF", 0.35))
    }
}

func sceneColumnOrder(_ c: CGContext, _ r: R8, _ f: Int) {
    let wall = oRGB("#E6DFCE"), floorC = oRGB("#F5EFE0"), cobalt = c8(r, "accent", "#2C74DD")
    let amber = oRGB("#E29A24"), ink = oRGB("#16324A")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, wall)
    sRect(c, CGRect(x: 0, y: 1362, width: CW, height: CH - 1362), 0, floorC)
    lStrokeA(c, [CGPoint(x: 0, y: 1362), CGPoint(x: CW, y: 1362)], 8, oRGB("#C6BCA6"))
    for k in 0..<7 {
        lStrokeA(c, [CGPoint(x: CGFloat(k) * 190 - 20, y: 1372),
                     CGPoint(x: CGFloat(k) * 190 - 120, y: 1470)], 4, oRGB("#D9D0BC"))
    }
    aPattern(c, CGRect(x: 0, y: 470, width: 860, height: 950), .grid, ink: oRGB("#16324A", 0.05),
             scale: 1.6)
    // Waiting-room furniture, so the upper wall carries something.
    sRect(c, CGRect(x: 0, y: 470, width: CW, height: 18), 0, oRGB("#CFC6B2"))
    sRect(c, CGRect(x: 340, y: 470, width: 240, height: 26), 8, oRGB("#F8F2E2"))
    lCircA(c, CGPoint(x: 168, y: 640), 66, 10, oRGB("#8C8674"))
    lStrokeA(c, [CGPoint(x: 168, y: 640), CGPoint(x: 168, y: 596)], 8, oRGB("#8C8674"))
    lStrokeA(c, [CGPoint(x: 168, y: 640), CGPoint(x: 204, y: 656)], 8, oRGB("#8C8674"))
    sRect(c, CGRect(x: 330, y: 580, width: 250, height: 210), 12, oRGB("#D6CDB8"))
    for k in 0..<4 {
        sRect(c, CGRect(x: 352, y: 606 + CGFloat(k) * 44, width: 206 - CGFloat(k) * 24,
                        height: 16), 8, oRGB("#B7AC93"))
    }
    headline(c, s8(r, "headline"), f: f, ink: ink)

    // Window and bench.
    sRect(c, CGRect(x: 620, y: 840, width: 210, height: 210), 10, oRGB("#B6D2E4"))
    lStrokeA(c, [CGPoint(x: 725, y: 840), CGPoint(x: 725, y: 1050)], 9, wall)
    lStrokeA(c, [CGPoint(x: 620, y: 945), CGPoint(x: 830, y: 945)], 9, wall)
    lRingA(c, CGRect(x: 620, y: 840, width: 210, height: 210), 10, 10, oRGB("#9AA79E"))
    sRect(c, CGRect(x: 110, y: 1162, width: 420, height: 36), 12, oRGB("#9C7B4C"))
    sRect(c, CGRect(x: 132, y: 1198, width: 26, height: 164), 9, oRGB("#7C5F38"))
    sRect(c, CGRect(x: 480, y: 1198, width: 26, height: 164), 9, oRGB("#7C5F38"))

    // The service hatch: shut, then an amber mouth.
    let hatch = f >= 116 ? 1 : ease(q(f, 106, 12))
    sRect(c, CGRect(x: 792, y: 960, width: 116, height: 372), 12, oRGB("#B8AE97"))
    sRect(c, CGRect(x: 804, y: 972 + 348 * (1 - hatch), width: 92, height: 348 * hatch), 9, amber)
    sEllipse(c, CGPoint(x: 850, y: 1146), 150, 224, amber.copy(alpha: 0.14 * hatch)!)

    // Two registers. First the floor, which shuffles for no reason.
    let fills = [oRGB("#C64A3C"), oRGB("#D8912B"), oRGB("#3D9C6A"), oRGB("#3E6FB8"),
                 oRGB("#8A5CB4"), oRGB("#1F9A9A"), oRGB("#BE4478")]
    let homeX: [CGFloat] = [200, 320, 440, 700, 150, 570, 780]
    let homeY: [CGFloat] = [1162, 1162, 1162, 1362, 1362, 1362, 1362]
    let awayX: [CGFloat] = [200, 320, 630, 700, 150, 260, 716]
    let owner = [4, 0, 6, 2, 1, 3, 5]
    let popAt = [114, 152]
    var gone = [Int: Int]()
    for (k, fr) in popAt.enumerated() where f >= fr { gone[owner[k]] = fr }

    for i in 0..<7 {
        let sh = easeIO(q(f, 30 + i * 4, 36))
        var x = homeX[i] + (awayX[i] - homeX[i]) * sh
        var y = homeY[i]
        var k: CGFloat = 1
        if let fr = gone[i] {
            let t = ease(q(f, fr, 26))
            x += (846 - x) * t; y += (1300 - y) * t
            k = 1 - max(0, ease(q(f, fr + 22, 10)))
        }
        guard k > 0.02 else { continue }
        c.saveGState(); c.setAlpha(k)
        if y > 1250 {
            sEllipse(c, CGPoint(x: x, y: y + 8), 58, 15, oRGB("#1A2A38", 0.16))
            pFigureA(c, x: x, footY: y, h: i == 4 ? 250 : 410, w: 124, fills[i])
        } else {
            sRect(c, CGRect(x: x - 58, y: y - 186, width: 116, height: 190), 44, fills[i])
            sEllipse(c, CGPoint(x: x, y: y - 240), 50, 54, fills[i])
            sRect(c, CGRect(x: x - 50, y: y, width: 82, height: 220), 34, fills[i])
        }
        c.restoreGState()
    }

    // Ollie, who joins by appending rather than by finding a back.
    let walk = easeIO(q(f, 56, 34))
    let ox = -130 + (470 + 130) * walk
    ollie(c, feet: CGPoint(x: ox, y: 1362 - abs(sin(CGFloat(f) * 0.3)) * 8 * (1 - walk)),
          scale: 0.92, expr: f >= 100 ? .happy : .neutral,
          pose: f >= 92 && f < 116 ? .chin : .idle, blink: blinkOf(f), rim: RIM_D, canvasHeight: CH)

    // Now the column, which is flawless the whole six seconds.
    let topY: CGFloat = 560, pitch: CGFloat = 100
    var popped = 0
    for fr in popAt where f >= fr + 8 { popped += 1 }
    var slide: CGFloat = 0
    for fr in popAt where f >= fr { slide += ease(q(f, fr, 12)) }
    sRect(c, CGRect(x: 900, y: 506, width: 120, height: 900), 30, cobalt.copy(alpha: 0.14)!)
    let appended = ease(q(f, 100, 18))
    for k in 0..<7 {
        let idx = CGFloat(k) - slide
        guard idx > -0.6 else { continue }
        let p = CGPoint(x: 960, y: topY + idx * pitch)
        let leaving = popped > 0 && idx < 0.02 ? 1 - ease(q(f, popAt[max(0, popped - 1)], 10)) : 1
        c.saveGState(); c.setAlpha(min(1, ease(q(f, 4 + k * 3, 14)) * leaving))
        pChipA(c, at: p, fill: fills[owner[k]], blank: false)
        c.restoreGState()
    }
    if appended > 0.01 {
        let from = CGPoint(x: ox + 56, y: 1250)
        let to = CGPoint(x: 960, y: topY + (7 - slide) * pitch)
        let p = CGPoint(x: from.x + (to.x - from.x) * appended,
                        y: from.y + (to.y - from.y) * appended)
        pChipA(c, at: p, fill: cobalt, blank: true)
    }
    let capY = topY + (7 - slide + (appended > 0.5 ? 1 : 0)) * pitch + 28
    sRect(c, CGRect(x: 896, y: capY, width: 128, height: 24), 12, cobalt)
    sRect(c, CGRect(x: 896, y: topY - 74, width: 128, height: 24), 12, cobalt)
    lStrokeA(c, [CGPoint(x: 900, y: topY - 48), CGPoint(x: 900, y: capY)], 8, cobalt)
    lStrokeA(c, [CGPoint(x: 1020, y: topY - 48), CGPoint(x: 1020, y: capY)], 8, cobalt)
    caption(c, s8(r, "line1"), f: f, at: 128)
}

// MARK: - 28 Tunisia — price-walk

private func pTubeA(_ c: CGContext, x: CGFloat, top: CGFloat, base: CGFloat, colTop: CGFloat,
                    amber: CGColor, glassC: CGColor, cap: CGFloat) {
    sRect(c, CGRect(x: x - 50, y: top, width: 100, height: base - top), 22, glassC)
    sRect(c, CGRect(x: x - 38, y: colTop, width: 76, height: base - 20 - colTop), 14, amber)
    sEllipse(c, CGPoint(x: x, y: colTop + 5), 38, 14, aTint(amber, 0.3))
    sRect(c, CGRect(x: x - 30, y: top + 28, width: 15, height: base - top - 70), 8,
          oRGB("#FFFFFF", 0.35))
    var y = base - 44
    while y > top + 34 {
        lStrokeA(c, [CGPoint(x: x + 54, y: y), CGPoint(x: x + 84, y: y)], 6, oRGB("#3C5B7C", 0.55))
        y -= 40
    }
    sRect(c, CGRect(x: x - 62, y: top - 34 - 40 * cap, width: 124, height: 34), 14,
          oRGB("#2B5D93"))
}

func scenePriceWalk(_ c: CGContext, _ r: R8, _ f: Int) {
    let cream = oRGB("#F3EBDC"), cobalt = oRGB("#2B5D93"), amber = oRGB("#D98A1E")
    let red = c8(r, "accent", "#DD372C"), ink = oRGB("#123253"), glassC = oRGB("#CBDCE9", 0.6)
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, cream)
    aHalftone(c, CGRect(x: 0, y: 380, width: CW, height: 620), colour: oRGB("#C9B79A", 0.5),
              pitch: 30, angle: 0.3, from: 0.45, to: 0.05)
    // A rug rail, a shelf of pots and a run of arches: the stall has stock in it.
    sRect(c, CGRect(x: 560, y: 470, width: 470, height: 26), 10, cobalt)
    for k in 0..<3 {
        let rx = 580 + CGFloat(k) * 152
        sRect(c, CGRect(x: rx, y: 496, width: 128, height: 250), 8,
              [oRGB("#C0563C"), oRGB("#3E7F72"), oRGB("#C99A2E")][k])
        aPattern(c, CGRect(x: rx, y: 496, width: 128, height: 250), .chevron,
                 ink: oRGB("#F3EBDC", 0.45), scale: 0.5)
    }
    sRect(c, CGRect(x: 60, y: 640, width: 380, height: 20), 8, cobalt)
    for k in 0..<4 {
        let px = 108 + CGFloat(k) * 96
        sEllipse(c, CGPoint(x: px, y: 596), 38, 44, oRGB("#B4703C"))
        sRect(c, CGRect(x: px - 16, y: 534, width: 32, height: 30), 10, oRGB("#8E5427"))
    }
    for k in 0..<3 {
        let ax = 560 + CGFloat(k) * 172
        c.setFillColor(oRGB("#E4D8C2"))
        c.addPath(aArchPath(CGRect(x: ax, y: 790, width: 140, height: 230))); c.fillPath()
    }
    sRect(c, CGRect(x: 0, y: 1368, width: CW, height: CH - 1368), 0, oRGB("#D9C9AE"))
    lStrokeA(c, [CGPoint(x: 0, y: 1368), CGPoint(x: CW, y: 1368)], 8, oRGB("#B7A386"))
    for k in 0..<8 {
        lStrokeA(c, [CGPoint(x: CGFloat(k) * 160, y: 1380),
                     CGPoint(x: CGFloat(k) * 160 - 90, y: 1480)], 5, oRGB("#C4B091"))
    }
    headline(c, s8(r, "headline"), f: f, ink: ink)

    // Doorway: a dark reveal with the street beyond, and a step out to it.
    c.setFillColor(oRGB("#2A1D13"))
    c.addPath(aArchPath(CGRect(x: 860, y: 700, width: 200, height: 668))); c.fillPath()
    c.setFillColor(oRGB("#F6D48A"))
    c.addPath(aArchPath(CGRect(x: 886, y: 746, width: 148, height: 622))); c.fillPath()
    sRect(c, CGRect(x: 886, y: 1200, width: 148, height: 168), 0, oRGB("#E0A24D"))
    sRect(c, CGRect(x: 852, y: 1350, width: 216, height: 34), 8, oRGB("#C9B392"))

    // Ollie's x is the master driver for everything else in the frame.
    var ox: CGFloat
    if f < 30 { ox = 420 }
    else if f < 78 { ox = 420 + 280 * (CGFloat(f) - 30) / 48 }
    else if f < 90 { ox = 700 }
    else if f < 114 { ox = 700 - 120 * easeIO(q(f, 90, 24)) }
    else if f < 162 { ox = 580 + 320 * (CGFloat(f) - 114) / 48 }
    else { ox = 900 }
    let notches = (ox - 420) / 60
    let colTop = 530 + floor(notches) * 40

    // Counter, trader and the tube whose column is bound to that x.
    sRect(c, CGRect(x: 40, y: 1000, width: 480, height: 368), 16, cobalt)
    sRect(c, CGRect(x: 26, y: 982, width: 508, height: 38), 16, aTint(cobalt, 0.25))
    aPattern(c, CGRect(x: 40, y: 1038, width: 480, height: 330), .chevron,
             ink: oRGB("#FFFFFF", 0.10))
    pFigureA(c, x: 138, footY: 1000, h: 350, w: 132, oRGB("#2C4C36"))
    let tap = f >= 162 ? wob(q(f, 162, 20), 18, 3) : 0
    lStrokeA(c, [CGPoint(x: 196, y: 848), CGPoint(x: 268 + tap, y: 884)], 28, oRGB("#2C4C36"))
    pTubeA(c, x: 320, top: 470, base: 1000, colTop: colTop, amber: amber, glassC: glassC,
           cap: ease(q(f, 172, 16)))
    // The chalk rule: the price he will actually pay, and the only red in frame.
    let ruleT = ease(q(f, -2, 22))
    lStrokeA(c, [CGPoint(x: 0, y: 850), CGPoint(x: CW * ruleT, y: 850)], 8, red)
    sRect(c, CGRect(x: 600, y: 782, width: 190, height: 54), 14, red)
    sText(c, "PAY HERE", sFont(30, .heavy), oRGB("#FFF6EC"), cx: 695, top: 792, width: 190,
          track: 2)
    if colTop >= 842 {
        sEllipse(c, CGPoint(x: 320, y: 850), 96 + 26 * pulse(q(f, 150, 40)), 46,
                 red.copy(alpha: 0.22)!)
    }

    let stride = (f >= 30 && f < 78) || (f >= 114 && f < 162) ? abs(sin(CGFloat(f) * 0.36)) * 10 : 0
    ollie(c, feet: CGPoint(x: ox, y: 1368 - stride), scale: 0.96,
          expr: f >= 162 ? .delighted : (f >= 90 && f < 114 ? .cheeky : .neutral),
          pose: f >= 90 && f < 114 ? .point : .idle, lean: f >= 90 && f < 114 ? -0.06 : 0.05,
          blink: blinkOf(f), rim: RIM_D, canvasHeight: CH)

    if f >= 170 {
        let t = ease(q(f, 170, 26))
        let px = 110 + 350 * t
        sRect(c, CGRect(x: px - 62, y: 888, width: 124, height: 92), 14, oRGB("#C9B08A"))
        lStrokeA(c, [CGPoint(x: px, y: 888), CGPoint(x: px, y: 980)], 10, red)
        lStrokeA(c, [CGPoint(x: px - 62, y: 934), CGPoint(x: px + 62, y: 934)], 10, red)
    }
    caption(c, s8(r, "line1"), f: f, at: 128)
}

// MARK: - 29 Serbia — stiff-slide

/// The seated figure, side elevation. `hard` counts how many stages have converted, 0..3.
private func pSeatedA(_ c: CGContext, x: CGFloat, seatY: CGFloat, footY: CGFloat, hard: Int,
                      warm: CGColor, cold: CGColor) {
    let c1 = hard >= 1 ? cold : warm, c2 = hard >= 2 ? cold : warm, c3 = hard >= 3 ? cold : warm
    let hip = CGPoint(x: x, y: seatY - 18)
    let knee = CGPoint(x: x + 148, y: seatY - 8)
    let foot = CGPoint(x: x + 168, y: footY)
    if hard >= 1 {
        sPoly(c, [CGPoint(x: hip.x - 10, y: hip.y - 30), CGPoint(x: knee.x + 10, y: knee.y - 34),
                  CGPoint(x: knee.x + 10, y: knee.y + 30), CGPoint(x: hip.x - 10, y: hip.y + 30)],
              c1)
        sPoly(c, [CGPoint(x: knee.x - 26, y: knee.y - 30), CGPoint(x: knee.x + 14, y: knee.y - 30),
                  CGPoint(x: foot.x + 18, y: foot.y), CGPoint(x: foot.x - 34, y: foot.y)], c1)
        sPoly(c, [CGPoint(x: foot.x - 36, y: foot.y - 24), CGPoint(x: foot.x + 70, y: foot.y - 24),
                  CGPoint(x: foot.x + 70, y: foot.y), CGPoint(x: foot.x - 36, y: foot.y)], c1)
    } else {
        lStrokeA(c, [hip, knee], 60, c1)
        lStrokeA(c, [knee, foot], 52, c1)
        sRect(c, CGRect(x: foot.x - 34, y: foot.y - 26, width: 104, height: 28), 14, c1)
    }
    if hard >= 2 {
        sPoly(c, [CGPoint(x: x - 62, y: seatY - 12), CGPoint(x: x + 54, y: seatY - 12),
                  CGPoint(x: x + 42, y: seatY - 244), CGPoint(x: x - 50, y: seatY - 228)], c2)
        sPoly(c, [CGPoint(x: x + 24, y: seatY - 208), CGPoint(x: x + 72, y: seatY - 204),
                  CGPoint(x: x + 86, y: seatY - 62), CGPoint(x: x + 40, y: seatY - 58)], c2)
    } else {
        sRect(c, CGRect(x: x - 60, y: seatY - 246, width: 116, height: 240), 50, c2)
        lStrokeA(c, [CGPoint(x: x + 40, y: seatY - 206), CGPoint(x: x + 64, y: seatY - 64)], 44, c2)
    }
    if hard >= 3 {
        sPoly(c, [CGPoint(x: x - 52, y: seatY - 228), CGPoint(x: x + 44, y: seatY - 242),
                  CGPoint(x: x + 60, y: seatY - 294), CGPoint(x: x - 46, y: seatY - 284)], c3)
        sPoly(c, [CGPoint(x: x - 48, y: seatY - 292), CGPoint(x: x + 46, y: seatY - 298),
                  CGPoint(x: x + 62, y: seatY - 372), CGPoint(x: x + 4, y: seatY - 420),
                  CGPoint(x: x - 58, y: seatY - 362)], c3)
    } else {
        sRect(c, CGRect(x: x - 56, y: seatY - 296, width: 112, height: 68), 30, c3)
        sEllipse(c, CGPoint(x: x + 2, y: seatY - 358), 64, 68, c3)
    }
}

func sceneStiffSlide(_ c: CGContext, _ r: R8, _ f: Int) {
    let air = oRGB("#2E3942"), wallC = oRGB("#7C6350"), concrete = oRGB("#93999E")
    let warm = oRGB("#C4402C"), cold = oRGB("#5EC6E0"), slate = oRGB("#3E5B72")
    let wood = oRGB("#A5722F"), boneC = oRGB("#F2ECDD"), gold = c8(r, "accent", "#D7A632")
    ground(c, deep: air, accent: gold, f: f, rays: false, halftone: false)
    // A warm facade behind, so the upper air is never a dead band.
    sRect(c, CGRect(x: 0, y: 470, width: CW, height: 700), 0, wallC)
    sRect(c, CGRect(x: 0, y: 470, width: CW, height: 24), 0, aShade(wallC, 0.7))
    for k in 0..<4 {
        let wx = 60 + CGFloat(k) * 258
        sRect(c, CGRect(x: wx, y: 546, width: 168, height: 230), 10, oRGB("#2B3740"))
        sRect(c, CGRect(x: wx, y: 546, width: 168, height: 48), 10, oRGB("#F0C46A"))
        lStrokeA(c, [CGPoint(x: wx + 84, y: 594), CGPoint(x: wx + 84, y: 776)], 7, wallC)
    }
    sRect(c, CGRect(x: 90, y: 830, width: 900, height: 66), 8, oRGB("#B8402E"))
    for k in 0..<15 {
        sRect(c, CGRect(x: 90 + CGFloat(k) * 60, y: 896, width: 30, height: 34), 4,
              k % 2 == 0 ? oRGB("#B8402E") : boneC)
    }
    lStrokeA(c, [CGPoint(x: 0, y: 1120), CGPoint(x: CW, y: 1120)], 8, oRGB("#3A2E24"))
    sRect(c, CGRect(x: 0, y: 1350, width: CW, height: 220), 0, oRGB("#6E767C"))
    aPattern(c, CGRect(x: 0, y: 1350, width: CW, height: 220), .grid, ink: oRGB("#000000", 0.13))
    headline(c, s8(r, "headline"), f: f)

    let stepTop: CGFloat = 1120
    sRect(c, CGRect(x: 120, y: stepTop, width: 580, height: 230), 6, concrete)
    sRect(c, CGRect(x: 120, y: stepTop, width: 580, height: 24), 6, aTint(concrete, 0.22))
    sRect(c, CGRect(x: 120, y: 1282, width: 580, height: 68), 4, aShade(concrete, 0.76))

    let hard = f >= 96 ? 3 : (f >= 72 ? 2 : (f >= 48 ? 1 : 0))
    let seatX: CGFloat = 400
    let sit = back(q(f, -6, 20))
    let slide = f >= 132 ? min(1, CGFloat(f - 132) / 16) : 0
    let soften = ease(q(f, 152, 30))
    let boardX = seatX + 460 * slide

    for k in 0..<3 {
        let t = q(f, 24 + k * 8, 46)
        guard t > 0 else { continue }
        let a = 0.55 * pulse(min(1, t * 1.2)) * (1 - CGFloat(hard) * 0.22)
        let rise = stepTop - 30 - CGFloat(k) * 48 - t * 80
        c.saveGState(); c.setStrokeColor(cold.copy(alpha: a)!); c.setLineWidth(10)
        c.addArc(center: CGPoint(x: seatX + 40, y: CH - rise - 100), radius: 100 + CGFloat(k) * 38,
                 startAngle: 0.55, endAngle: 2.6, clockwise: false)
        c.strokePath(); c.restoreGState()
    }

    // The bench that will receive the board.
    sRect(c, CGRect(x: 740, y: 1156, width: 330, height: 32), 10, wood)
    sRect(c, CGRect(x: 740, y: 1078, width: 330, height: 24), 9, aShade(wood, 0.9))
    sRect(c, CGRect(x: 770, y: 1102, width: 22, height: 54), 6, aShade(wood, 0.8))
    sRect(c, CGRect(x: 1018, y: 1102, width: 22, height: 54), 6, aShade(wood, 0.8))
    sRect(c, CGRect(x: 774, y: 1188, width: 24, height: 162), 8, aShade(wood, 0.7))
    sRect(c, CGRect(x: 1012, y: 1188, width: 24, height: 162), 8, aShade(wood, 0.7))

    if slide > 0.3 {
        sRect(c, CGRect(x: seatX - 74, y: stepTop - 6, width: 168, height: 30), 6, slate)
    }
    if f >= 168 {
        let t = ease(q(f, 168, 18))
        let ny = stepTop - 260 + 254 * t
        sRect(c, CGRect(x: seatX - 74, y: ny, width: 168, height: 30), 5, boneC)
        for k in 0..<3 {
            lStrokeA(c, [CGPoint(x: seatX - 58, y: ny + 8 + CGFloat(k) * 8),
                         CGPoint(x: seatX + 76, y: ny + 8 + CGFloat(k) * 8)], 3, oRGB("#9C978C"))
        }
    }

    // The body itself, hardening from the seat upward and then simply removed.
    let seatY = stepTop + 36 * slide
    let hardNow = soften > 0.62 ? 0 : (soften > 0.32 ? 1 : hard)
    c.saveGState(); c.setAlpha(min(1, sit))
    pSeatedA(c, x: boardX, seatY: seatY, footY: 1350, hard: hardNow,
             warm: warm, cold: mixA(cold, warm, soften))
    c.restoreGState()
    for (k, fr) in [48, 72, 96].enumerated() where f >= fr && f < fr + 12 {
        let a = 1 - q(f, fr, 12)
        let zy = stepTop - 70 - CGFloat(k) * 130
        var z: [CGPoint] = []
        for i in 0...6 { z.append(CGPoint(x: seatX + 130 + CGFloat(i) * 26,
                                          y: zy + (i % 2 == 0 ? -24 : 24))) }
        lStrokeA(c, z, 10, cold.copy(alpha: a)!)
    }

    // The headscarf figure: constant speed in, no slowing down.
    if f >= 114 {
        let hx = 1160 - 470 * min(1, CGFloat(f - 114) / 34)
        sEllipse(c, CGPoint(x: hx, y: 1358), 52, 14, oRGB("#000000", 0.3))
        pFigureA(c, x: hx, footY: 1350, h: 540, w: 138, oRGB("#1E2A48"))
        sPoly(c, [CGPoint(x: hx - 84, y: 892), CGPoint(x: hx + 84, y: 892),
                  CGPoint(x: hx, y: 776)], oRGB("#1E2A48"))
        if f >= 122 {
            lStrokeA(c, [CGPoint(x: hx - 50, y: 1100), CGPoint(x: hx - 176, y: 1126)], 40,
                     oRGB("#1E2A48"))
            sRect(c, CGRect(x: hx - 206, y: 1106, width: 54, height: 44), 20, oRGB("#1E2A48"))
        }
    }
    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 30 Kazakhstan — one-cut

/// The ram's-horn ornament: a ribbon around two opposed spirals, so the outline is its own
/// 180-degree rotation and each loose piece fits the other sheet's hole after one half turn.
private func pHornA(_ ctr: CGPoint, _ s: CGFloat) -> [CGPoint] {
    func arm(_ sg: CGFloat) -> [CGPoint] {
        (0...42).map { i -> CGPoint in
            let t = CGFloat(i) / 42
            let ang = CGFloat.pi - t * 2.15 * .pi
            let rad = 92 - 68 * t
            return CGPoint(x: sg * (92 + cos(ang) * rad), y: sg * (sin(ang) * rad))
        }
    }
    let mid = Array(arm(-1).reversed()) + arm(1)
    let n = mid.count
    var left: [CGPoint] = [], right: [CGPoint] = []
    for (i, p) in mid.enumerated() {
        let a = mid[max(0, i - 1)], b = mid[min(n - 1, i + 1)]
        var dx = b.x - a.x, dy = b.y - a.y
        let len = max(0.0001, sqrt(dx * dx + dy * dy)); dx /= len; dy /= len
        let u = abs(CGFloat(i) - CGFloat(n - 1) / 2) / (CGFloat(n - 1) / 2)
        let w = 32 - 22 * u * u
        left.append(CGPoint(x: p.x - dy * w, y: p.y + dx * w))
        right.append(CGPoint(x: p.x + dy * w, y: p.y - dx * w))
    }
    return (left + right.reversed()).map { CGPoint(x: ctr.x + $0.x * s, y: ctr.y + $0.y * s) }
}

private func pFeltA(_ c: CGContext, ctr: CGPoint, w: CGFloat, h: CGFloat, fill: CGColor,
                    hole: Bool, ground g: CGColor) {
    sRect(c, CGRect(x: ctr.x - w / 2 + 12, y: ctr.y - h / 2 + 16, width: w, height: h), 28,
          oRGB("#06272B", 0.32))
    sRect(c, CGRect(x: ctr.x - w / 2, y: ctr.y - h / 2, width: w, height: h), 28, fill)
    lRingA(c, CGRect(x: ctr.x - w / 2 + 26, y: ctr.y - h / 2 + 26, width: w - 52, height: h - 52),
           18, 7, aShade(fill, 0.8))
    if hole {
        sPoly(c, pHornA(ctr, 0.74), g)
        lStrokeA(c, pHornA(ctr, 0.74), 7, aShade(fill, 0.66), closed: true)
    }
}

func sceneOneCut(_ c: CGContext, _ r: R8, _ f: Int) {
    let steppe = oRGB("#0F3D38"), crimson = oRGB("#C4243A"), bone = oRGB("#EFE3CB")
    let charcoal = oRGB("#141614"), gold = oRGB("#E0AE3C")
    ground(c, deep: steppe, accent: c8(r, "accent", "#2CCADD"), f: f, pattern: .arcs,
           halftone: false)
    // A rail of finished swatches, so the air above the bench is never empty.
    sRect(c, CGRect(x: 90, y: 486, width: 900, height: 18), 8, gold.copy(alpha: 0.6)!)
    for k in 0..<5 {
        let sx = 160 + CGFloat(k) * 190
        lStrokeA(c, [CGPoint(x: sx, y: 486), CGPoint(x: sx, y: 520)], 5, gold.copy(alpha: 0.5)!)
        sRect(c, CGRect(x: sx - 62, y: 520, width: 124, height: 128), 14,
              k % 2 == 0 ? aShade(crimson, 0.72) : aShade(bone, 0.62))
        sPoly(c, pHornA(CGPoint(x: sx, y: 584), 0.30),
              k % 2 == 0 ? aShade(bone, 0.62) : aShade(crimson, 0.72))
    }
    // The bench the whole job happens on.
    sRect(c, CGRect(x: 0, y: 1268, width: CW, height: 96), 0, aShade(steppe, 0.56))
    lStrokeA(c, [CGPoint(x: 0, y: 1268), CGPoint(x: CW, y: 1268)], 9, gold.copy(alpha: 0.55)!)
    aHalftone(c, CGRect(x: 0, y: 1364, width: CW, height: 220), colour: gold.copy(alpha: 0.3)!,
              pitch: 28, angle: 0, from: 0.5, to: 0.02)
    headline(c, s8(r, "headline"), f: f)

    let intro = back(q(f, -4, 18))
    let cutT = easeIO(q(f, 24, 48))
    let sep = easeIO(q(f, 72, 24))
    let lift = easeIO(q(f, 96, 14))
    let spin = easeIO(q(f, 112, 16))
    let drop = easeIO(q(f, 130, 14))
    let leftC = CGPoint(x: 524 - 252 * sep, y: 934)
    let rightC = CGPoint(x: 560 + 260 * sep, y: 968)

    c.saveGState(); c.setAlpha(min(1, intro))
    pFeltA(c, ctr: rightC, w: 520, h: 560, fill: bone, hole: cutT > 0.99, ground: steppe)
    pFeltA(c, ctr: leftC, w: 520, h: 560, fill: crimson, hole: cutT > 0.99, ground: steppe)
    c.restoreGState()

    // The single pass: one path, stroked behind a travelling blade, cutting both sheets at once.
    if cutT > 0.001 && cutT < 0.999 {
        let ring = pHornA(CGPoint(x: 542, y: 952), 0.74)
        let n = max(2, Int(CGFloat(ring.count) * cutT))
        lStrokeA(c, Array(ring[0..<n]), 9, charcoal)
        let bp = ring[min(ring.count - 1, n)]
        sRect(c, CGRect(x: bp.x - 17, y: bp.y - 46, width: 34, height: 60), 9, oRGB("#D8DEE4"))
        sPoly(c, [CGPoint(x: bp.x - 17, y: bp.y + 14), CGPoint(x: bp.x + 17, y: bp.y + 14),
                  CGPoint(x: bp.x, y: bp.y + 50)], oRGB("#9AA6B2"))
        sEllipse(c, CGPoint(x: bp.x, y: bp.y - 54), 19, 19, gold)
    }

    // The exchange: both loose pieces ride one turntable through a single half turn.
    let discY: CGFloat = 726
    if lift > 0.01 && drop < 0.999 {
        sEllipse(c, CGPoint(x: 540, y: discY), 158, 158, aShade(steppe, 0.45))
        sEllipse(c, CGPoint(x: 540, y: discY), 146, 146, aTint(steppe, 0.16))
        lCircA(c, CGPoint(x: 540, y: discY), 146, 7, gold.copy(alpha: 0.7)!)
        for k in 0..<12 {
            let a = CGFloat(k) / 12 * .pi * 2 + spin * .pi
            sEllipse(c, CGPoint(x: 540 + cos(a) * 128, y: discY + sin(a) * 128), 8, 8,
                     gold.copy(alpha: 0.85)!)
        }
    }
    // Nothing is loose until the pass closes: before that there is only a cut line.
    for i in 0..<2 where cutT > 0.99 {
        let home = i == 0 ? leftC : rightC
        let seat = i == 0 ? rightC : leftC
        let onDisc = CGPoint(x: 540 + (i == 0 ? -112 : 112) * cos(spin * .pi), y: discY)
        var p = home
        if drop > 0.001 {
            p = CGPoint(x: onDisc.x + (seat.x - onDisc.x) * drop,
                        y: onDisc.y + (seat.y - onDisc.y) * drop)
        } else if lift > 0.001 {
            p = CGPoint(x: home.x + (onDisc.x - home.x) * lift,
                        y: home.y + (onDisc.y - home.y) * lift)
        }
        let settle = drop > 0.98 ? wob(q(f, 144, 10), 5, 3) : 0
        let rot = (lift > 0.001 && drop < 0.999) ? spin * .pi : 0
        let pts = pHornA(CGPoint(x: 0, y: 0), 0.74).map {
            CGPoint(x: $0.x * cos(rot) - $0.y * sin(rot), y: $0.x * sin(rot) + $0.y * cos(rot))
        }
        let world = pts.map { CGPoint(x: p.x + $0.x, y: p.y + $0.y + settle) }
        c.saveGState(); c.setAlpha(min(1, intro))
        sPoly(c, world, i == 0 ? crimson : bone)
        lStrokeA(c, world, 6, aShade(i == 0 ? crimson : bone, 0.72), closed: true)
        c.restoreGState()
    }

    // The whip-stitch, dash by dash, locking each inlay into the other's field.
    if f >= 132 {
        let t = ease(q(f, 132, 46))
        for ctr in [leftC, rightC] {
            let ring = pHornA(ctr, 0.74)
            let step = max(1, ring.count / 22)
            var k = 0
            while k < ring.count {
                if CGFloat(k) / CGFloat(ring.count) <= t {
                    let p = ring[k]
                    let nx = ring[(k + step) % ring.count]
                    var dx = nx.x - p.x, dy = nx.y - p.y
                    let len = max(0.001, sqrt(dx * dx + dy * dy)); dx /= len; dy /= len
                    lStrokeA(c, [CGPoint(x: p.x + dy * 11, y: p.y - dx * 11),
                                 CGPoint(x: p.x - dy * 11, y: p.y + dx * 11)], 6, gold)
                }
                k += step
            }
        }
    }

    // The scrap tray, tipped forward on the bench and visibly empty.
    let tip = ease(q(f, 180, 16))
    let trayY: CGFloat = 1348
    sEllipse(c, CGPoint(x: 540, y: trayY + 12), 168, 20, oRGB("#000000", 0.30))
    sPoly(c, [CGPoint(x: 404, y: trayY - 62), CGPoint(x: 676, y: trayY - 62),
              CGPoint(x: 648, y: trayY + 6), CGPoint(x: 432, y: trayY + 6)], oRGB("#A07A42"))
    sEllipse(c, CGPoint(x: 540, y: trayY - 62), 136, 22 + 26 * tip, oRGB("#C79B58"))
    sEllipse(c, CGPoint(x: 540, y: trayY - 60), 122, 17 + 22 * tip, oRGB("#6B4E27"))
    c.saveGState(); c.setStrokeColor(gold.copy(alpha: 0.6)!); c.setLineWidth(6)
    c.addPath(CGPath(ellipseIn: CGRect(x: 404, y: CH - trayY + 62 - (22 + 26 * tip),
                                       width: 272, height: (22 + 26 * tip) * 2), transform: nil))
    c.strokePath(); c.restoreGState()
    caption(c, s8(r, "line1"), f: f, at: 128)
}

// Set 9, batch D: scenes 51-60.
//
//   51 seventeen-register  India         a fan of note leaves closing so one numeral registers
//   52 twelve-coins        Zimbabwe      a countable pool of change emptied before the hero arrives
//   53 wheel-retake        Ireland       the reel scrubs itself backwards and retakes the greeting
//   54 confluence          Iraq          tributaries fusing with conserved width into one trunk
//   55 hat-shadow          China         an object and its shadow decoupled by one fill swap
//   56 level-tip           Kiribati      a floor geared to the tallest head in the room
//   57 own-tab             Netherlands   an extraction that fails, then two that do not
//   58 buried-constant     Georgia       one buried element held while the surface is replaced
//   59 one-lap             Maldives      the ground turns under a walker who never moves
//   60 own-wedge           Gambia        territory in a shared bowl as clipped radial erosion
//
// Everything here is local to this file. Shared helpers come from reels8/core.swift, scenes.swift,
// artkit.swift, ollie.swift and flags.swift, and none of them are edited.

import AppKit
import CoreGraphics
import CoreText

// MARK: - batch-local utilities

private func lerpD(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    a + (b - a) * min(1, max(0, t))
}

private func mixD(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let x = min(1, max(0, t))
    guard let ca = a.components, let cb = b.components, ca.count >= 3, cb.count >= 3 else { return b }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * x, green: ca[1] + (cb[1] - ca[1]) * x,
                   blue: ca[2] + (cb[2] - ca[2]) * x, alpha: a.alpha + (b.alpha - a.alpha) * x)
}

/// Stroke a y-DOWN polyline. The flip happens here so no caller has to remember it.
private func pStrokeD(_ c: CGContext, _ pts: [CGPoint], _ w: CGFloat, _ col: CGColor,
                      dash: [CGFloat]? = nil) {
    guard pts.count > 1 else { return }
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round); c.setLineJoin(.round)
    if let dash { c.setLineDash(phase: 0, lengths: dash); c.setLineCap(.butt) }
    c.move(to: CGPoint(x: pts[0].x, y: CH - pts[0].y))
    for p in pts.dropFirst() { c.addLine(to: CGPoint(x: p.x, y: CH - p.y)) }
    c.strokePath()
    c.restoreGState()
}

/// Points along an arc in y-DOWN space. Angles are screen elevation: 0 = right, +90 = up.
private func pArcD(_ o: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ a0: CGFloat, _ a1: CGFloat,
                   _ n: Int) -> [CGPoint] {
    (0...max(1, n)).map { i -> CGPoint in
        let a = a0 + (a1 - a0) * CGFloat(i) / CGFloat(max(1, n))
        return CGPoint(x: o.x + cos(a) * rx, y: o.y - sin(a) * ry)
    }
}

/// Rotate a y-DOWN point about a y-DOWN origin. Positive angle reads counter-clockwise on screen.
private func pRotD(_ p: CGPoint, _ o: CGPoint, _ a: CGFloat) -> CGPoint {
    let dx = p.x - o.x, dy = p.y - o.y
    return CGPoint(x: o.x + dx * cos(a) + dy * sin(a), y: o.y - dx * sin(a) + dy * cos(a))
}

/// Draw text centred on a point in the CURRENT (already transformed, y-UP) space.
private func pLocalTextD(_ c: CGContext, _ s: String, _ font: CTFont, _ col: CGColor,
                         at p: CGPoint, rot: CGFloat = 0) {
    let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: col])
    let line = CTLineCreateWithAttributedString(a)
    let b = CTLineGetBoundsWithOptions(line, [])
    c.saveGState()
    c.translateBy(x: p.x, y: p.y); c.rotate(by: rot)
    c.textPosition = CGPoint(x: -b.width / 2, y: -b.height / 2 - b.minY)
    CTLineDraw(line, c)
    c.restoreGState()
}

/// A faceless figure: dome head, rounded torso, two legs. y-DOWN. Returns the shoulder point.
@discardableResult
private func pPersonD(_ c: CGContext, feet: CGPoint, h: CGFloat, body: CGColor, dark: CGColor,
                      step: CGFloat = 0) -> CGPoint {
    let hr = h * 0.15
    let headY = feet.y - h + hr
    let torso = CGRect(x: feet.x - h * 0.17, y: headY + hr * 0.7, width: h * 0.34, height: h * 0.44)
    let hipY = torso.maxY
    sLine(c, CGPoint(x: feet.x - h * 0.05, y: hipY - 8),
          CGPoint(x: feet.x - h * 0.07 + sin(step) * h * 0.1, y: feet.y), h * 0.075, dark)
    sLine(c, CGPoint(x: feet.x + h * 0.05, y: hipY - 8),
          CGPoint(x: feet.x + h * 0.07 - sin(step) * h * 0.1, y: feet.y), h * 0.075, dark)
    sRect(c, torso, torso.width * 0.42, body)
    sEllipse(c, CGPoint(x: feet.x, y: headY), hr, hr, body)
    return CGPoint(x: feet.x, y: torso.minY + h * 0.06)
}

// MARK: - 51 seventeen-register (India)

/// One abstract, non-lexical script mark built from bars, loops, bowls and descenders.
/// Drawn in the CURRENT y-UP local space, centred on the origin.
private func pScriptMarkD(_ c: CGContext, seed: Int, size s: CGFloat, _ col: CGColor) {
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(max(4, s * 0.10)); c.setLineCap(.round)
    c.setLineJoin(.round)
    let kind = seed % 6
    if kind == 0 || kind == 3 || seed % 2 == 0 {                       // top bar
        c.move(to: CGPoint(x: -s * 0.42, y: s * 0.34)); c.addLine(to: CGPoint(x: s * 0.42, y: s * 0.34))
    }
    // a stem, always, but placed differently
    let sx = (sRnd(seed * 3) - 0.5) * s * 0.5
    c.move(to: CGPoint(x: sx, y: s * 0.34)); c.addLine(to: CGPoint(x: sx, y: -s * 0.16))
    c.strokePath()
    switch kind {
    case 0:                                                            // bowl on the right
        c.addArc(center: CGPoint(x: s * 0.16, y: 0), radius: s * 0.24,
                 startAngle: .pi * 1.5, endAngle: .pi * 0.5, clockwise: false)
    case 1:                                                            // full loop
        c.addEllipse(in: CGRect(x: -s * 0.3, y: -s * 0.3, width: s * 0.5, height: s * 0.5))
    case 2:                                                            // descender hook
        c.move(to: CGPoint(x: sx, y: -s * 0.16))
        c.addCurve(to: CGPoint(x: sx - s * 0.34, y: -s * 0.5),
                   control1: CGPoint(x: sx, y: -s * 0.4),
                   control2: CGPoint(x: sx - s * 0.1, y: -s * 0.5))
    case 3:                                                            // two feet
        c.move(to: CGPoint(x: -s * 0.34, y: -s * 0.3)); c.addLine(to: CGPoint(x: -s * 0.34, y: s * 0.1))
        c.move(to: CGPoint(x: s * 0.3, y: -s * 0.3)); c.addLine(to: CGPoint(x: s * 0.3, y: s * 0.16))
    case 4:                                                            // sideways bowl
        c.addArc(center: CGPoint(x: 0, y: -s * 0.06), radius: s * 0.3,
                 startAngle: .pi, endAngle: 0, clockwise: true)
    default:                                                           // knot
        c.addArc(center: CGPoint(x: -s * 0.16, y: 0), radius: s * 0.2,
                 startAngle: 0, endAngle: .pi * 2, clockwise: false)
        c.move(to: CGPoint(x: s * 0.36, y: s * 0.3)); c.addLine(to: CGPoint(x: s * 0.06, y: -s * 0.34))
    }
    c.strokePath()
    if seed % 3 == 0 {
        c.setFillColor(col)
        c.fillEllipse(in: CGRect(x: s * 0.3, y: -s * 0.36, width: s * 0.12, height: s * 0.12))
    }
    c.restoreGState()
}

/// One banknote leaf, pivoted at its bottom-left corner. `ang` lifts it off the closed stack.
private func pNoteLeafD(_ c: CGContext, pivot: CGPoint, ang: CGFloat, open t: CGFloat,
                        len: CGFloat, wd: CGFloat,
                        seed: Int, paper: CGColor, band: CGColor, edge: CGColor,
                        numeral: String, ink: CGColor, mark: CGColor, gold: CGFloat) {
    c.saveGState()
    c.translateBy(x: pivot.x, y: CH - pivot.y)
    c.rotate(by: ang)
    let body = CGPath(roundedRect: CGRect(x: 0, y: 0, width: len, height: wd),
                      cornerWidth: 16, cornerHeight: 16, transform: nil)
    c.setFillColor(oRGB("#000000", 0.16))
    c.saveGState(); c.translateBy(x: 6, y: -8); c.addPath(body); c.fillPath(); c.restoreGState()
    c.setFillColor(paper); c.addPath(body); c.fillPath()
    // saffron / green bands along the long edges
    c.setFillColor(band); c.fill(CGRect(x: 0, y: wd - 26, width: len, height: 26))
    c.setFillColor(edge); c.fill(CGRect(x: 0, y: 0, width: len, height: 22))
    // guilloche: nested arcs at the outboard end plus an inset keyline
    c.setStrokeColor(aShade(band, 0.8)); c.setLineWidth(3)
    c.stroke(CGRect(x: 16, y: 16, width: len - 32, height: wd - 32))
    for k in 0..<5 {
        let rr = 34 + CGFloat(k) * 22
        c.addArc(center: CGPoint(x: len - 34, y: wd / 2), radius: rr,
                 startAngle: .pi * 0.5, endAngle: .pi * 1.5, clockwise: false)
        c.strokePath()
    }
    if gold > 0.01 {                                                   // the sweep travelling the fan
        c.setFillColor(oRGB("#F7D477", gold * 0.5))
        c.fill(CGRect(x: 0, y: 0, width: len, height: wd))
    }
    pLocalTextD(c, numeral, sFont(lerpD(158, 64, t), .heavy), ink,
                at: CGPoint(x: lerpD(len * 0.74, len * 0.90, t), y: lerpD(wd * 0.62, 40, t)))
    c.saveGState()
    c.translateBy(x: lerpD(len * 0.74, len * 0.66, t) + (sRnd(seed * 5) - 0.5) * lerpD(74, 22, t),
                  y: lerpD(wd * 0.20, 30, t) + (sRnd(seed * 9) - 0.5) * lerpD(34, 10, t))
    pScriptMarkD(c, seed: seed, size: lerpD(124, 54, t), mark)
    c.restoreGState()
    c.restoreGState()
}

func sceneSeventeenRegister(_ c: CGContext, _ r: R8, _ f: Int) {
    let chalk = oRGB("#EDE3CE"), saff = c8(r, "accent", "#DD8D2C"), green = oRGB("#3F7A46")
    let navy = oRGB("#141F33"), grey = oRGB("#8E877C"), paper = oRGB("#FBF3E3")
    ground(c, deep: chalk, accent: saff, f: f, pattern: .arcs, rays: false, halftone: false)
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: 250), 0, saff)
    sRect(c, CGRect(x: 0, y: 1400, width: CW, height: 520), 0, green)
    aHalftone(c, CGRect(x: 0, y: 250, width: CW, height: 300), colour: saff.copy(alpha: 0.5)!,
              pitch: 26, angle: 0, from: 1.0, to: 0.0)
    headline(c, s8(r, "headline"), f: f, ink: navy)

    let P = CGPoint(x: 250, y: 1345), LEN: CGFloat = 780, WD: CGFloat = 240
    let N = 17
    // the sweep the fan will take, drawn faintly from the first frame
    for rr in [CGFloat(300), 540, 790] {
        pStrokeD(c, pArcD(P, rr, rr, 0.03, 86 * .pi / 180, 20), 3, oRGB("#C9B79A", 0.55))
    }
    for k in 0..<9 {
        let a = CGFloat(k) / 8 * (86 * .pi / 180)
        sLine(c, CGPoint(x: P.x + cos(a) * 790, y: P.y - sin(a) * 790),
              CGPoint(x: P.x + cos(a) * 830, y: P.y - sin(a) * 830), 4, oRGB("#C9B79A", 0.55))
    }
    // stack seam under the closed note: one hairline per leaf, thickening as they are counted in
    let seam = Int(q(f, -6, 26) * CGFloat(N))
    for k in 0..<max(1, seam) {
        sLine(c, CGPoint(x: P.x + 14, y: P.y + 5 + CGFloat(k) * 2.6),
              CGPoint(x: P.x + LEN - 14, y: P.y + 5 + CGFloat(k) * 2.6), 1.4,
              aTint(grey, 0.25))
    }
    let intro = back(q(f, -8, 26))
    let tipT = ease(q(f, 170, 22))
    var openMax: CGFloat = 0
    for i in 0..<N {
        let open = ease(q(f, 18 + Int(CGFloat(i) * 1.6), 18))
        let shut = easeIO(q(f, 90 + (16 - i) * 2, 26))
        let t = max(0, open - shut)
        let ang = t * (CGFloat(i) / CGFloat(N - 1)) * (86 * .pi / 180)
        let seed = i * 7 + 3
        openMax = max(openMax, t)
        let lift = (1 - intro) * 260
        c.saveGState()
        c.translateBy(x: 0, y: -lift)
        pNoteLeafD(c, pivot: P, ang: ang, open: t, len: LEN, wd: WD, seed: seed, paper: paper,
                   band: i % 2 == 0 ? saff : green, edge: i % 2 == 0 ? green : saff,
                   numeral: "500", ink: navy.copy(alpha: 1 - tipT)!, mark: grey,
                   gold: pulse(open) * (1 - shut))
        c.restoreGState()
    }
    // closing, every mark piles into one unmatched thicket while the numerals land dead on
    let thicket = 1 - openMax
    if thicket > 0.04 && f > 60 {
        c.saveGState()
        c.translateBy(x: P.x, y: CH - P.y)
        for i in 0..<N {
            let seed = i * 7 + 3
            c.saveGState()
            c.translateBy(x: LEN * 0.74 + (sRnd(seed * 5) - 0.5) * 78,
                          y: WD * 0.20 + (sRnd(seed * 9) - 0.5) * 40)
            pScriptMarkD(c, seed: seed, size: 124, grey.copy(alpha: 0.5 * thicket)!)
            c.restoreGState()
        }
        c.restoreGState()
    }

    // the payoff: one crisp numeral, and the chai glass it lands on as a price
    let numP = CGPoint(x: P.x + LEN * 0.74, y: P.y - WD * 0.60)
    if f >= 156 {
        let rise = back(q(f, 156, 26))
        let gy = 1430 - rise * 90
        c.saveGState(); c.translateBy(x: -366, y: 0)
        sEllipse(c, CGPoint(x: 756, y: gy + 10), 128, 26, oRGB("#B99A6A"))
        sPoly(c, [CGPoint(x: 648, y: gy - 300), CGPoint(x: 864, y: gy - 300),
                  CGPoint(x: 826, y: gy), CGPoint(x: 686, y: gy)], oRGB("#EFE6D0", 0.96))
        sPoly(c, [CGPoint(x: 662, y: gy - 186), CGPoint(x: 850, y: gy - 186),
                  CGPoint(x: 822, y: gy - 8), CGPoint(x: 690, y: gy - 8)], oRGB("#B4703A"))
        sRect(c, CGRect(x: 636, y: gy - 322, width: 240, height: 26), 13, oRGB("#F6EFDD"))
        for k in 0..<3 {
            let ph = CGFloat(f - 156) * 0.11 + CGFloat(k) * 1.3
            sLine(c, CGPoint(x: 700 + CGFloat(k) * 56 + sin(ph) * 20, y: gy - 350),
                  CGPoint(x: 700 + CGFloat(k) * 56 + sin(ph + 1.5) * 24, y: gy - 430),
                  9, oRGB("#FFFFFF", 0.42))
        }
        c.restoreGState()
        let tip = ease(q(f, 170, 22))
        let np = CGPoint(x: lerpD(numP.x, 390, tip), y: lerpD(numP.y, gy - 366, tip))
        c.saveGState(); c.translateBy(x: np.x, y: CH - np.y); c.rotate(by: -tip * 0.22)
        pLocalTextD(c, "500", sFont(150, .heavy), navy, at: .zero)
        c.restoreGState()
    }
    caption(c, s8(r, "line1"), f: f, at: 124, rim: RIM_D)
}

// MARK: - 52 twelve-coins (Zimbabwe)

private func pCoinTileD(_ c: CGContext, _ p: CGPoint, _ s: CGFloat, _ face: CGColor) {
    sEllipse(c, CGPoint(x: p.x + 3, y: p.y + 4), s / 2, s / 2, oRGB("#000000", 0.28))
    sEllipse(c, p, s / 2, s / 2, face)
    sEllipse(c, p, s / 2 - 7, s / 2 - 7, aShade(face, 0.86))
    sRect(c, CGRect(x: p.x - s * 0.16, y: p.y - s * 0.05, width: s * 0.32, height: s * 0.1), 4,
          aShade(face, 0.66))
}

private func pNoteBarD(_ c: CGContext, _ rect: CGRect, _ col: CGColor) {
    sRect(c, rect.offsetBy(dx: 5, dy: 7), 12, oRGB("#000000", 0.26))
    sRect(c, rect, 12, col)
    sRect(c, rect.insetBy(dx: 12, dy: 10), 8, aTint(col, 0.16))
    sEllipse(c, CGPoint(x: rect.midX, y: rect.midY), rect.height * 0.28, rect.height * 0.34,
             aShade(col, 0.78))
}

func sceneTwelveCoins(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D360F"), gold = c8(r, "accent", "#DDC22C")
    let teak = oRGB("#8A5A2E"), teakTop = oRGB("#A8703C")
    let nickel = oRGB("#E7EBEF"), tray = oRGB("#241A12"), noteG = oRGB("#5C8A5E")
    let bone = oRGB("#F0E6D2"), slate = oRGB("#C9BFAE")
    ground(c, deep: deep, accent: gold, f: f, pattern: .chevron, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let counterY: CGFloat = 1080, floorY: CGFloat = 1400
    // shelf of stock behind the vendor, so the upper band is never bare
    sRect(c, CGRect(x: 60, y: 700, width: 980, height: 16), 8, aShade(teak, 0.8))
    for i in 0..<7 {
        let x = 110 + CGFloat(i) * 135
        let bob = sin(CGFloat(f) * 0.05 + CGFloat(i)) * 3
        sRect(c, CGRect(x: x, y: 610 + bob, width: 90, height: 90), 18,
              i % 2 == 0 ? aShade(gold, 0.75) : oRGB("#B4573A"))
        sRect(c, CGRect(x: x + 14, y: 636 + bob, width: 62, height: 22), 6, bone)
    }
    // vendor, behind the counter
    let vArm = ease(q(f, 126, 12)) - ease(q(f, 140, 12))
    sRect(c, CGRect(x: 452, y: 830, width: 176, height: 260), 62, oRGB("#9C6E48"))
    sEllipse(c, CGPoint(x: 540, y: 782), 74, 74, oRGB("#B4885E"))
    let vHand = CGPoint(x: lerpD(628, 320, vArm), y: lerpD(940, 1000, vArm))
    sLine(c, CGPoint(x: 596, y: 900), vHand, 34, oRGB("#B4885E"))
    sEllipse(c, vHand, 22, 22, oRGB("#C79A6E"))

    // the counter
    sRect(c, CGRect(x: 0, y: counterY + 100, width: CW, height: floorY - counterY - 100), 0, teak)
    sRect(c, CGRect(x: 0, y: counterY, width: CW, height: 100), 0, teakTop)
    sRect(c, CGRect(x: 0, y: counterY, width: CW, height: 12), 0, aTint(teakTop, 0.28))
    sRect(c, CGRect(x: 0, y: floorY, width: CW, height: CH - floorY), 0, aShade(deep, 0.7))
    for k in 0..<9 {
        sLine(c, CGPoint(x: -60 + CGFloat(k) * 140, y: floorY),
              CGPoint(x: -160 + CGFloat(k) * 170, y: CH), 5, oRGB("#000000", 0.18))
    }
    for k in 0..<7 {
        sRect(c, CGRect(x: 30 + CGFloat(k) * 156, y: counterY + 150, width: 96, height: 8), 4,
              aShade(teak, 0.78))
    }

    // change tray, twelve tiles, and the tick scale beside it
    let TRAY = CGRect(x: 150, y: 930, width: 274, height: 240)
    sRect(c, TRAY.insetBy(dx: -10, dy: -10), 22, aShade(teak, 0.72))
    sRect(c, TRAY, 16, tray)
    func gone(_ i: Int) -> (Int, Int)? {                 // (start frame, customer index)
        if i >= 7 { return (36 + (11 - i) * 4, 0) }
        if i >= 3 { return (60 + (6 - i) * 4, 1) }
        return (84 + (2 - i) * 5, 2)
    }
    let custX: [CGFloat] = [905, 905, 905]
    var remaining = 0
    for i in 0..<12 {
        let col = i % 4, row = i / 4
        let p = CGPoint(x: TRAY.minX + 34 + CGFloat(col) * 68, y: TRAY.minY + 42 + CGFloat(row) * 68)
        let g = gone(i)!
        let t = ease(q(f, g.0, 14))
        if t <= 0 { remaining += 1 }
        if t >= 1 { continue }
        let hand = CGPoint(x: custX[g.1] - 70, y: 1010)
        let drop = back(q(f, -14 + i, 16))
        let pos = CGPoint(x: lerpD(p.x, hand.x, t),
                          y: lerpD(p.y - (1 - drop) * 320, hand.y, t) - pulse(t) * 150)
        pCoinTileD(c, pos, 54, nickel)
    }
    for k in 0..<12 {
        let y = TRAY.maxY - 14 - CGFloat(k) * 20
        let on = k < remaining
        sRect(c, CGRect(x: 62, y: y, width: on ? 62 : 32, height: 12), 5, on ? gold : oRGB("#6B6152"))
    }
    sLine(c, CGPoint(x: 54, y: TRAY.minY + 10), CGPoint(x: 54, y: TRAY.maxY), 7, slate)
    // the lid, closing once the tray is bare
    let lid = ease(q(f, 100, 12))
    if lid > 0 {
        sRect(c, CGRect(x: TRAY.minX - 10, y: TRAY.minY - 10, width: TRAY.width + 20,
                        height: (TRAY.height + 20) * lid), 16, aTint(teak, 0.1))
        sRect(c, CGRect(x: TRAY.midX - 40, y: TRAY.minY - 10 + (TRAY.height + 20) * lid - 18,
                        width: 80, height: 14), 7, slate)
    }
    // till
    sRect(c, CGRect(x: 560, y: 990, width: 220, height: 92), 14, aShade(teak, 0.62))
    sRect(c, CGRect(x: 584, y: 984, width: 172, height: 20), 8, oRGB("#1A130E"))

    // three customers, one at a time
    for k in 0..<3 {
        let inF = 24 + k * 24, outF = 52 + k * 24
        let a = ease(q(f, inF, 10)) - ease(q(f, outF, 10))
        guard a > 0.01 else { continue }
        let x = custX[k] + (1 - a) * 260
        let sh = pPersonD(c, feet: CGPoint(x: x, y: floorY - 6), h: 420,
                          body: mixD(bone, gold, CGFloat(k) * 0.3), dark: oRGB("#2C2118"))
        sLine(c, sh, CGPoint(x: x - 76, y: 1010), 30, oRGB("#2C2118"))
        if f >= inF + 6 && f <= outF {
            pNoteBarD(c, CGRect(x: lerpD(x - 150, 620, ease(q(f, inF + 6, 12))), y: 1006,
                                width: 190, height: 68), noteG)
        }
    }

    // Ollie arrives after the change has gone
    if f >= 100 {
        let walk = ease(q(f, 100, 16))
        let ox = lerpD(1240, 940, walk)
        ollie(c, feet: CGPoint(x: ox, y: floorY - 4), scale: 1.02, expr: f > 132 && f < 156 ? .worried : .happy,
              pose: f > 140 ? .presentLeft : .hold, lean: 0, blink: blinkOf(f),
              rim: RIM_L, canvasHeight: CH)
        // the big note, offered and returned
        if f >= 112 && f < 152 {
            let outT = ease(q(f, 112, 14)), backT = ease(q(f, 134, 14))
            let x = lerpD(lerpD(840, 596, outT), 840, backT)
            pNoteBarD(c, CGRect(x: x, y: 1000, width: 300, height: 84), noteG)
            if f >= 126 && f < 136 {
                for k in 0..<5 {
                    let a = CGFloat(k) / 5 * .pi * 2
                    sLine(c, CGPoint(x: 330 + cos(a) * 40, y: 1000 - sin(a) * 40),
                          CGPoint(x: 330 + cos(a) * 66, y: 1000 - sin(a) * 66), 8, oRGB("#EBE0CB"))
                }
            }
        }
        // pouch tipped, seven small tiles seated into the slot
        if f >= 140 {
            let tip = ease(q(f, 140, 14))
            c.saveGState()
            c.translateBy(x: 880, y: CH - 940); c.rotate(by: -tip * 1.1)
            c.setFillColor(oRGB("#6E4A2A"))
            c.fillEllipse(in: CGRect(x: -52, y: -60, width: 104, height: 120))
            c.setFillColor(oRGB("#4A3018")); c.fill(CGRect(x: -40, y: 44, width: 80, height: 18))
            c.restoreGState()
            for k in 0..<7 {
                let t = ease(q(f, 148 + k * 4, 12))
                guard t > 0 else { continue }
                let sx = 862.0, sy = 950.0
                let dx = 600 + CGFloat(k) * 24
                let p = CGPoint(x: lerpD(sx, dx, t), y: lerpD(sy, 994, t) - pulse(t) * 90)
                pCoinTileD(c, p, 44, nickel)
            }
        }
        // the sale completes
        if f >= 172 {
            let s = ease(q(f, 172, 18))
            let lx = lerpD(380, 700, s)
            sEllipse(c, CGPoint(x: lx, y: 1052), 92, 54, oRGB("#A9702F"))
            sEllipse(c, CGPoint(x: lx, y: 1038), 84, 46, oRGB("#E0A960"))
            for k in 0..<3 {
                sLine(c, CGPoint(x: lx - 36 + CGFloat(k) * 36, y: 1018),
                      CGPoint(x: lx - 22 + CGFloat(k) * 36, y: 1044), 7, oRGB("#9C6229"))
            }
        }
    }
    caption(c, s8(r, "line1"), f: f, at: 122)
}

// MARK: - 53 wheel-retake (Ireland)

private func pHedgeD(_ c: CGContext, x: CGFloat, top: CGFloat, bottom: CGFloat, side: CGFloat,
                     phase: CGFloat, _ col: CGColor) {
    var y = bottom
    var i = 0
    while y > top {
        let t = (bottom - y) / max(1, bottom - top)
        let s = lerpD(150, 34, t)
        let off = sin(phase * 0.9 + CGFloat(i) * 1.7) * 8
        sEllipse(c, CGPoint(x: x + side * s * 0.42 + off, y: y), s * 0.8, s * 0.62,
                 mixD(col, oRGB("#0E2C1A"), t * 0.55))
        y -= s * 0.72
        i += 1
    }
}

private func pCarD(_ c: CGContext, at p: CGPoint, w: CGFloat, body: CGColor, bar: CGFloat) {
    let h = w * 0.78
    sRect(c, CGRect(x: p.x - w / 2, y: p.y - h, width: w, height: h), w * 0.16, body)
    sRect(c, CGRect(x: p.x - w * 0.36, y: p.y - h * 0.86, width: w * 0.72, height: h * 0.42),
          w * 0.1, oRGB("#20303A"))
    sEllipse(c, CGPoint(x: p.x - w * 0.3, y: p.y - h * 0.42), w * 0.08, w * 0.08, oRGB("#FFE9A8"))
    sEllipse(c, CGPoint(x: p.x + w * 0.3, y: p.y - h * 0.42), w * 0.08, w * 0.08, oRGB("#FFE9A8"))
    if bar > 0.01 && w > 90 {                              // the other driver's own lifted bar
        let o = CGPoint(x: p.x - w * 0.1, y: p.y - h * 0.66)
        let a = bar * 0.7
        sLine(c, o, CGPoint(x: o.x + cos(a) * w * 0.2, y: o.y - sin(a) * w * 0.2), w * 0.07,
              oRGB("#F3E4CE"))
    }
}

func sceneWheelRetake(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D330F"), orange = c8(r, "accent", "#DD8E2C")
    let hedge = oRGB("#1E5C33"), lane = oRGB("#6E7276"), cream = oRGB("#E9DCC4")
    let charcoal = oRGB("#2A2E31")
    ground(c, deep: oRGB("#12351F"), accent: orange, f: f, pattern: nil, rays: false, halftone: false)
    _ = deep

    // effective frame: pass one, a hard rewind, then the retake
    var e = f, rewind: CGFloat = 0
    if f >= 90 && f < 102 { e = Int(90 * (1 - CGFloat(f - 90) / 12)); rewind = 1 }
    else if f >= 102 { e = -1 }
    let p: CGFloat = f >= 102 ? q(f, 102, 72) : q(e, 0, 84)
    let depth = pow(p, 2.2)
    let carY = 630 + 600 * depth
    let carW = 40 + 240 * depth

    // sky, lane, hedges
    sRect(c, CGRect(x: 0, y: 440, width: CW, height: 200), 0, oRGB("#9FB9C4"))
    let scroll = CGFloat(f >= 102 ? f - 102 : e) * (f >= 90 && f < 102 ? 1 : 1)
    sPoly(c, [CGPoint(x: 480, y: 630), CGPoint(x: 600, y: 630),
              CGPoint(x: 880, y: 1250), CGPoint(x: 200, y: 1250)], lane)
    for k in 0..<7 {
        let ph = (CGFloat(k) * 0.16 + scroll * 0.006).truncatingRemainder(dividingBy: 1)
        let d = pow(ph, 2.2)
        let y = 630 + 610 * d
        let w = 8 + 30 * d
        sRect(c, CGRect(x: 540 - w / 2, y: y, width: w, height: 24 + 60 * d), 6,
              oRGB("#F2EDE2", 0.9))
    }
    pHedgeD(c, x: 300, top: 612, bottom: 1290, side: -1, phase: scroll * 0.2, hedge)
    pHedgeD(c, x: 790, top: 612, bottom: 1290, side: 1, phase: scroll * 0.2 + 2, hedge)
    sEllipse(c, CGPoint(x: 540, y: 638), 300, 44, oRGB("#0F3A22"))

    // the half-second window
    let washA = 0.30 + pulse(q(f % 40, 0, 40)) * 0.10
    sRect(c, CGRect(x: 0, y: 900, width: CW, height: 160), 0, oRGB("#FFF6EC", washA * 0.5))
    sLine(c, CGPoint(x: 0, y: 900), CGPoint(x: CW, y: 900), 4, oRGB("#FFF6EC", 0.6))
    sLine(c, CGPoint(x: 0, y: 1060), CGPoint(x: CW, y: 1060), 4, oRGB("#FFF6EC", 0.6))

    // the smudge left by pass one
    if f < 102 && e > 68 {
        let sa = min(1, CGFloat(e - 68) / 14) * (rewind > 0 ? min(1, CGFloat(e - 68) / 14) : 1)
        for k in 0..<8 {
            let d2 = max(0, depth - CGFloat(k) * 0.055)
            sEllipse(c, CGPoint(x: 540, y: 630 + 600 * d2), (40 + 240 * d2) * 0.6,
                     (40 + 240 * d2) * 0.38, oRGB("#9AA0A4", sa * 0.42))
        }
    }
    let barLift: CGFloat = {
        if f >= 102 { return ease(q(f, 140, 12)) * (1 - ease(q(f, 186, 10))) }
        if rewind > 0 { return e > 72 ? ease(q(e, 72, 8)) : 0 }
        return ease(q(e, 72, 8)) - ease(q(e, 84, 6))
    }()
    pCarD(c, at: CGPoint(x: 540, y: carY), w: carW, body: oRGB("#C8493A"),
          bar: f >= 148 ? ease(q(f, 148, 8)) : 0)

    // dashboard and the wheel: the biggest moving thing in frame
    sRect(c, CGRect(x: 0, y: 1180, width: CW, height: 150), 0, cream)
    sRect(c, CGRect(x: 0, y: 1180, width: CW, height: 16), 0, aShade(cream, 0.8))
    sRect(c, CGRect(x: 120, y: 1224, width: 300, height: 54), 26, aShade(cream, 0.9))
    sRect(c, CGRect(x: 700, y: 1224, width: 220, height: 54), 26, aShade(cream, 0.9))
    let O = CGPoint(x: 540, y: 1700)
    sRect(c, CGRect(x: 486, y: 1300, width: 108, height: 300), 20, aShade(charcoal, 0.8))
    pStrokeD(c, pArcD(O, 470, 470, 0.09 * .pi, 0.91 * .pi, 48), 74, charcoal)
    pStrokeD(c, pArcD(O, 470, 470, 0.10 * .pi, 0.90 * .pi, 48), 18, aTint(charcoal, 0.16))
    pStrokeD(c, [CGPoint(x: 200, y: 1470), CGPoint(x: 880, y: 1470)], 54, charcoal)
    sEllipse(c, CGPoint(x: 540, y: 1470), 96, 96, aTint(charcoal, 0.1))
    // the one articulated element, and the biggest moving thing on screen
    let hinge = CGPoint(x: 612, y: 1240)
    let a = barLift * (42 * .pi / 180)
    let tipP = CGPoint(x: hinge.x + cos(a) * 132, y: hinge.y - sin(a) * 132 - 16)
    sLine(c, hinge, tipP, 58, oRGB("#20242A"))
    sLine(c, hinge, tipP, 44, oRGB("#4A5158"))
    sEllipse(c, tipP, 26, 26, oRGB("#5A626A"))
    sEllipse(c, hinge, 20, 20, oRGB("#20242A"))

    // the warm dot, crossing and splitting
    if f >= 160 {
        let t = ease(q(f, 160, 18))
        let from = CGPoint(x: 540, y: carY - carW * 0.5)
        let to = CGPoint(x: tipP.x + 30, y: tipP.y - 40)
        if t < 1 {
            let pt = CGPoint(x: lerpD(from.x, to.x, t), y: lerpD(from.y, to.y, t) - pulse(t) * 120)
            sEllipse(c, pt, 26, 26, orange)
        } else {
            let s = ease(q(f, 178, 20))
            sEllipse(c, CGPoint(x: to.x + s * 220, y: to.y + s * 60), 22 - s * 6, 22 - s * 6,
                     orange.copy(alpha: 1 - s * 0.6)!)
            sEllipse(c, CGPoint(x: from.x - s * 260, y: from.y - s * 200), 22 - s * 6, 22 - s * 6,
                     orange.copy(alpha: 1 - s * 0.6)!)
        }
    }
    // scrub furniture, so the rewind reads as footage and not as a mistake
    if rewind > 0 {
        for k in 0..<26 {
            let y = CGFloat(k) * 74 + CGFloat((f * 37) % 74)
            sRect(c, CGRect(x: 0, y: y, width: CW, height: 3), 0, oRGB("#FFFFFF", 0.16))
        }
        for k in 0..<3 {
            let x = 470 - CGFloat(k) * 58
            sPoly(c, [CGPoint(x: x, y: 560), CGPoint(x: x + 44, y: 530),
                      CGPoint(x: x + 44, y: 590)], oRGB("#FFF6EC", 0.9))
        }
    }
    headline(c, s8(r, "headline"), f: f)
    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 54 confluence (Iraq)

private func pRiverTreeD() -> (p: [CGPoint], parent: [Int], depth: [Int], dir: [CGFloat]) {
    // A delta run backwards: four generations laid on widening ellipses about the river mouth,
    // each node fed by the nearest node of the generation outside it.
    let M = CGPoint(x: 540, y: 1120)
    let counts = [1, 2, 5, 12, 28]
    let rx: [CGFloat] = [0, 185, 350, 465, 510]
    let ry: [CGFloat] = [0, 140, 300, 480, 618]
    var p = [M]
    var parent = [-1], depth = [0], dir: [CGFloat] = [.pi / 2]
    var prevStart = 0, prevCount = 1
    for g in 1...4 {
        let n = counts[g]
        let genStart = p.count
        for i in 0..<n {
            let t = (CGFloat(i) + 0.5) / CGFloat(n)
            let a = (12 + 156 * t) * .pi / 180 + (sRnd(g * 31 + i) - 0.5) * 0.07
            let k = 0.88 + 0.24 * sRnd(g * 17 + i * 3)
            p.append(CGPoint(x: M.x + cos(a) * rx[g] * k, y: M.y - sin(a) * ry[g] * k))
            parent.append(prevStart + min(prevCount - 1,
                                          Int(CGFloat(i) * CGFloat(prevCount) / CGFloat(n))))
            depth.append(g); dir.append(a)
        }
        prevStart = genStart; prevCount = n
    }
    return (p, parent, depth, dir)
}

/// A bowed course between two points: rivers do not run in straight lines.
private func pBowD(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat, _ n: Int) -> [CGPoint] {
    let dx = b.x - a.x, dy = b.y - a.y
    let cp = CGPoint(x: (a.x + b.x) / 2 - dy * k, y: (a.y + b.y) / 2 + dx * k)
    return (0...n).map { i -> CGPoint in
        let t = CGFloat(i) / CGFloat(n), u = 1 - t
        return CGPoint(x: u * u * a.x + 2 * u * t * cp.x + t * t * b.x,
                       y: u * u * a.y + 2 * u * t * cp.y + t * t * b.y)
    }
}

private func pPrefixD(_ pts: [CGPoint], _ t: CGFloat) -> [CGPoint] {
    let n = max(1, Int(ceil(min(1, max(0, t)) * CGFloat(pts.count - 1))))
    return Array(pts.prefix(n + 1))
}

private func pTentD(_ c: CGContext, _ p: CGPoint, _ s: CGFloat, _ red: CGColor) {
    guard s > 2 else { return }
    sPoly(c, [CGPoint(x: p.x, y: p.y - s), CGPoint(x: p.x + s * 0.72, y: p.y),
              CGPoint(x: p.x - s * 0.72, y: p.y)], oRGB("#F4EDE0"))
    sPoly(c, [CGPoint(x: p.x, y: p.y - s), CGPoint(x: p.x + s * 0.28, y: p.y),
              CGPoint(x: p.x - s * 0.28, y: p.y)], red)
}

func sceneConfluence(_ c: CGContext, _ r: R8, _ f: Int) {
    let sand = oRGB("#E3D6BC"), dust = oRGB("#C6B79A"), bone = oRGB("#EFE7D6")
    let flow = oRGB("#1F5A3E"), deepFlow = oRGB("#0B241A")
    let gold = oRGB("#D9A441"), red = c8(r, "accent", "#DD2C37")
    ground(c, deep: sand, accent: dust, f: f, pattern: .waves, rays: false, halftone: false)
    sRect(c, CGRect(x: 40, y: 500, width: CW - 80, height: 960), 26, aTint(sand, 0.22))
    for k in 0..<9 {
        pStrokeD(c, pArcD(CGPoint(x: 200 + CGFloat(k) * 100, y: 1500), 260 + CGFloat(k) * 20,
                          340, 0.2 * .pi, 0.8 * .pi, 18), 3, dust.copy(alpha: 0.5)!)
    }
    headline(c, s8(r, "headline"), f: f, ink: oRGB("#22301F"))

    let T = pRiverTreeD()
    let W: [CGFloat] = [150, 84, 48, 26, 12]
    let winFrom = [132, 104, 76, 44, -10], winLen = [22, 26, 28, 32, 44]
    let bank = oRGB("#F2E9D4", 0.85)
    // two ghost courses, present from the first frame and never still
    for g in 0..<2 {
        let pts = (0...24).map { i -> CGPoint in
            let t = CGFloat(i) / 24
            return CGPoint(x: 300 + CGFloat(g) * 420 + sin(t * 3.1 + CGFloat(g) + CGFloat(f) * 0.01) * 96,
                           y: 510 + t * 950)
        }
        pStrokeD(c, pts, 46, bone.copy(alpha: 0.55)!)
    }
    // the trunk into the forecourt
    let tt = ease(q(f, 126, 22))
    if tt > 0 {
        pStrokeD(c, [CGPoint(x: 540, y: 1114), CGPoint(x: 540, y: 1120 + 164 * tt)], W[0] + 14, bank)
        pStrokeD(c, [CGPoint(x: 540, y: 1120), CGPoint(x: 540, y: 1120 + 160 * tt)], W[0], deepFlow)
    }
    // edges, thin first so the fat ones cover their junctions
    for d in stride(from: 4, through: 1, by: -1) {
        for n in 0..<T.p.count where T.depth[n] == d {
            let t = ease(q(f, winFrom[d] + Int(sRnd(n * 5) * 9), winLen[d]))
            guard t > 0 else { continue }
            let a = T.p[n], b = T.p[T.parent[n]]
            let col = mixD(flow, deepFlow, CGFloat(4 - d) / 4)
            let bow = (sRnd(n * 3) - 0.5) * 0.42
            var path: [CGPoint] = []
            if d == 4 {                       // leaves reach out to the frame edge
                let dv = CGPoint(x: cos(T.dir[n]), y: -sin(T.dir[n]))
                var m: CGFloat = 900
                if dv.x > 0.002 { m = min(m, (1046 - a.x) / dv.x) }
                if dv.x < -0.002 { m = min(m, (34 - a.x) / dv.x) }
                if dv.y > 0.002 { m = min(m, (1446 - a.y) / dv.y) }
                if dv.y < -0.002 { m = min(m, (514 - a.y) / dv.y) }
                let far = CGPoint(x: a.x + dv.x * max(40, m), y: a.y + dv.y * max(40, m))
                path = pBowD(far, a, bow * 0.7, 16) + pBowD(a, b, bow, 14)
            } else {
                path = pBowD(a, b, bow, 16)
            }
            let shown = pPrefixD(path, t)
            pStrokeD(c, shown, W[d] + 12, bank)
            pStrokeD(c, shown, W[d], col)
            if t < 1, let h = shown.last { sEllipse(c, h, W[d] * 0.85, W[d] * 0.85, bone) }
            if t >= 1 {
                sEllipse(c, b, W[d - 1] * 0.52, W[d - 1] * 0.52, mixD(flow, deepFlow, 0.7))
            }
        }
    }
    // chevrons scrolling down the trunk
    if tt > 0.4 {
        for k in 0..<5 {
            let y = 1120 + (CGFloat(k) * 34 + CGFloat(f) * 2.4).truncatingRemainder(dividingBy: 160)
            pStrokeD(c, [CGPoint(x: 500, y: y - 16), CGPoint(x: 540, y: y),
                         CGPoint(x: 580, y: y - 16)], 8, oRGB("#7FCBA4", 0.75))
        }
    }
    // tents on the banks, each pushing a bowl into the flow and springing straight back
    for n in 0..<T.p.count where T.depth[n] == 2 || T.depth[n] == 3 {
        let arrive = winFrom[T.depth[n]] + Int(sRnd(n * 5) * 8) + 10
        let pop = back(q(f, arrive, 10))
        guard pop > 0 else { continue }
        let a = T.dir[n] + .pi / 2
        let side: CGFloat = n % 2 == 0 ? 1 : -1
        let base = CGPoint(x: T.p[n].x + cos(a) * 52 * side, y: T.p[n].y - sin(a) * 52 * side)
        pTentD(c, base, 58 * min(1.12, pop), red)
        let push = q(f, arrive + 8, 14)
        if push > 0 && push < 1 {
            let bp = CGPoint(x: lerpD(base.x, T.p[n].x, push), y: lerpD(base.y - 14, T.p[n].y, push))
            sEllipse(c, bp, 14, 11, oRGB("#F6EEDD"))
            sEllipse(c, CGPoint(x: bp.x, y: bp.y - 3), 10, 6, oRGB("#D9C9A8"))
        }
    }
    for k in 0..<8 {
        let arrive = 140 + k * 5
        let pop = back(q(f, arrive, 10))
        guard pop > 0 else { continue }
        let side: CGFloat = k % 2 == 0 ? -1 : 1
        pTentD(c, CGPoint(x: 540 + side * (114 + CGFloat(k / 2) * 14), y: 1170 + CGFloat(k / 2) * 42),
               56 * min(1.12, pop), red)
    }
    // bowls riding the trunk
    if tt > 0.6 {
        for k in 0..<6 {
            let ph = (CGFloat(f) * 0.014 + CGFloat(k) * 0.17).truncatingRemainder(dividingBy: 1)
            let bp = CGPoint(x: 540 + sin(ph * 7 + CGFloat(k)) * 44, y: 1120 + ph * 160)
            sEllipse(c, bp, 15, 11, oRGB("#F6EEDD"))
            sEllipse(c, CGPoint(x: bp.x, y: bp.y - 3), 10, 6, oRGB("#D9C9A8"))
        }
    }
    // the dome and its forecourt
    let dm = back(q(f, 150, 22))
    if dm > 0 {
        c.saveGState()
        c.translateBy(x: 540, y: CH - 1400); c.scaleBy(x: dm, y: dm)
        c.translateBy(x: -540, y: -(CH - 1400))
        sRect(c, CGRect(x: 320, y: 1400, width: 440, height: 80), 12, aTint(gold, 0.34))
        sRect(c, CGRect(x: 356, y: 1372, width: 368, height: 36), 10, gold)
        sPoly(c, pArcD(CGPoint(x: 540, y: 1376), 136, 118, 0, .pi, 26) +
              [CGPoint(x: 404, y: 1376)], gold)
        sRect(c, CGRect(x: 530, y: 1206, width: 20, height: 56), 10, aShade(gold, 0.85))
        sEllipse(c, CGPoint(x: 540, y: 1200), 18, 18, aTint(gold, 0.4))
        c.restoreGState()
    }
    caption(c, s8(r, "line1"), f: f, at: 126, rim: RIM_D)
}

// MARK: - 55 hat-shadow (China)

private func pHatD(_ c: CGContext, _ p: CGPoint, _ w: CGFloat, _ col: CGColor, band: CGColor?) {
    sEllipse(c, p, w / 2, w * 0.13, col)
    sRect(c, CGRect(x: p.x - w * 0.29, y: p.y - w * 0.42, width: w * 0.58, height: w * 0.42),
          w * 0.16, col)
    if let band {
        sRect(c, CGRect(x: p.x - w * 0.30, y: p.y - w * 0.10, width: w * 0.60, height: w * 0.09),
              4, band)
    }
}

/// A single hard shadow that can be a hat, or three figures, or anything between.
private func pShadowFigD(_ c: CGContext, _ p: CGPoint, _ h: CGFloat, _ col: CGColor,
                         turned: Bool, slump: CGFloat) {
    sEllipse(c, CGPoint(x: p.x, y: p.y - h), h * 0.20, h * 0.20, col)
    sRect(c, CGRect(x: p.x - h * 0.17, y: p.y - h * 0.80 + slump * h * 0.1,
                    width: h * 0.34, height: h * 0.80 - slump * h * 0.1), h * 0.12, col)
    if turned {
        sRect(c, CGRect(x: p.x - h * 0.26, y: p.y - h * 0.74 + slump * h * 0.12,
                        width: h * 0.52, height: h * 0.11), h * 0.05, col)
    }
}

func sceneHatShadow(_ c: CGContext, _ r: R8, _ f: Int) {
    let wall = oRGB("#8E1F1C"), wallHi = oRGB("#B03028"), table = oRGB("#6B3B1E")
    let gold = oRGB("#D8A64A"), shade = oRGB("#380A0C"), green = oRGB("#69B22A")
    let grey = oRGB("#C4BCB0"), red = c8(r, "accent", "#DD312C"), paper = oRGB("#E9C9A0")
    ground(c, deep: wall, accent: gold, f: f, pattern: .grid, rays: false, halftone: false)
    sRect(c, CGRect(x: 0, y: 470, width: CW, height: 770), 0, wallHi)
    aPattern(c, CGRect(x: 0, y: 470, width: CW, height: 770), .arcs, ink: oRGB("#FFFFFF", 0.07),
             scale: 1.4)
    sRect(c, CGRect(x: 0, y: 596, width: CW, height: 10), 0, oRGB("#C68A3C", 0.55))
    sRect(c, CGRect(x: 0, y: 620, width: CW, height: 5), 0, oRGB("#C68A3C", 0.4))
    sRect(c, CGRect(x: 0, y: 1240, width: CW, height: 20), 0, gold)
    sRect(c, CGRect(x: 0, y: 1260, width: CW, height: 130), 0, table)
    sRect(c, CGRect(x: 0, y: 1390, width: CW, height: CH - 1390), 0, aShade(table, 0.62))
    headline(c, s8(r, "headline"), f: f)

    let settle = back(q(f, -10, 24))
    let open = ease(q(f, 24, 42))
    let liftT = ease(q(f, 40, 40))
    let drop = ease(q(f, 138, 22))
    let hatY = lerpD(1160, 770, liftT) + drop * 360
    let hatFill = f >= 72 ? mixD(grey, green, ease(q(f, 72, 6))) : grey
    let morph = ease(q(f, 78, 18)) * (1 - ease(q(f, 138, 10)))

    // the shadow goes first: it is the thing that lies
    let anchor = CGPoint(x: 748, y: lerpD(1180, 720, liftT) + drop * 260)
    c.saveGState(); c.setAlpha(0.92 * (1 - drop))
    if morph < 0.02 {
        pHatD(c, anchor, 320 * 1.35, shade, band: nil)
    } else {
        let sp = 90 * morph
        pShadowFigD(c, CGPoint(x: anchor.x - 40 - sp, y: anchor.y + 200 + morph * 210),
                    lerpD(150, 380, morph), shade, turned: false, slump: 0)
        pShadowFigD(c, CGPoint(x: anchor.x + 60 + sp * 0.5, y: anchor.y + 200 + morph * 210),
                    lerpD(150, 380, morph), shade, turned: false, slump: 0)
        pShadowFigD(c, CGPoint(x: anchor.x + 252, y: anchor.y + 250 + morph * 120),
                    lerpD(120, 250, morph), shade, turned: true, slump: 1)
        let hs = 56 * morph
        let hp = CGPoint(x: anchor.x - 12, y: anchor.y + 70 - morph * 80)
        sEllipse(c, CGPoint(x: hp.x - hs * 0.5, y: hp.y), hs * 0.58, hs * 0.58, shade)
        sEllipse(c, CGPoint(x: hp.x + hs * 0.5, y: hp.y), hs * 0.58, hs * 0.58, shade)
        sPoly(c, [CGPoint(x: hp.x - hs, y: hp.y + hs * 0.18),
                  CGPoint(x: hp.x + hs, y: hp.y + hs * 0.18),
                  CGPoint(x: hp.x, y: hp.y + hs * 1.6)], shade)
    }
    c.restoreGState()

    // the hat sits BEHIND the box, so it is genuinely inside it until it lifts
    if f < 158 { pHatD(c, CGPoint(x: 400, y: hatY), 320, hatFill, band: aShade(hatFill, 0.78)) }
    if f >= 150 {
        let up = back(q(f, 150, 30))
        c.saveGState(); c.setAlpha(0.92)
        pHatD(c, CGPoint(x: 1000, y: lerpD(1180, 830, up)), 300 * 1.32, shade, band: nil)
        c.restoreGState()
        pHatD(c, CGPoint(x: 850, y: lerpD(1160, 870, up)), 300, red, band: aShade(red, 0.72))
    }

    // the boxes, their ribbons and four paper petals each
    for (k, bx) in [CGFloat(400), CGFloat(850)].enumerated() {
        let second = k == 1
        let o = second ? ease(q(f, 150, 22)) : open * (1 - drop)
        let top: CGFloat = 1100
        let wob0 = second ? 0 : wob(q(f, -10, 30), 0.16, 3)
        c.saveGState()
        c.translateBy(x: bx, y: CH - 1240); c.rotate(by: wob0)
        c.scaleBy(x: second ? 1 : settle, y: second ? 1 : settle)
        c.translateBy(x: -bx, y: -(CH - 1240))
        for j in 0..<4 {
            let a = CGFloat(j) * .pi / 2 + .pi / 4
            let ang = o * 1.12
            let px = bx + cos(a) * 190 * sin(ang)
            let py = top + 30 - cos(ang) * 120 - sin(a) * 26
            sPoly(c, [CGPoint(x: bx - 34, y: top + 44), CGPoint(x: bx + 34, y: top + 44),
                      CGPoint(x: px + 104, y: py), CGPoint(x: px - 104, y: py)],
                  j % 2 == 0 ? paper : aShade(paper, 0.9))
            sPoly(c, [CGPoint(x: bx - 16, y: top + 44), CGPoint(x: px + 36, y: py + 8),
                      CGPoint(x: px - 36, y: py + 8)], aShade(paper, 0.8))
        }
        sRect(c, CGRect(x: bx - 118, y: top, width: 236, height: 142), 16, red)
        sRect(c, CGRect(x: bx - 16, y: top, width: 32, height: 142), 4, gold)
        sRect(c, CGRect(x: bx - 118, y: top + 56, width: 236, height: 24), 6, gold)
        sEllipse(c, CGPoint(x: bx, y: top + 4), 34, 18, gold)
        c.restoreGState()
    }
    caption(c, s8(r, "line1"), f: f, at: 120)
}

// MARK: - 56 level-tip (Kiribati)

/// A seated figure: folded-leg trapezoid, column body, dome head. Head sits at `headTop`.
private func pSeatedD(_ c: CGContext, x: CGFloat, plankY: CGFloat, headTop: CGFloat,
                      _ body: CGColor, _ dark: CGColor) {
    let hr: CGFloat = 46
    sPoly(c, [CGPoint(x: x - 76, y: plankY), CGPoint(x: x + 76, y: plankY),
              CGPoint(x: x + 46, y: plankY - 70), CGPoint(x: x - 46, y: plankY - 70)], dark)
    sRect(c, CGRect(x: x - 34, y: headTop + hr * 1.7, width: 68, height: plankY - 70 - headTop - hr * 1.7),
          22, aShade(body, 0.88))
    sEllipse(c, CGPoint(x: x, y: headTop + hr), hr, hr, body)
}

/// The calm dot cluster above a seated head, scattering as the floor tips.
private func pClusterD(_ c: CGContext, at p: CGPoint, seed: Int, scatter: CGFloat, _ col: CGColor) {
    for k in 0..<5 {
        let a = CGFloat(k) / 5 * .pi * 2 + CGFloat(seed)
        let base = CGPoint(x: p.x + cos(a) * 22, y: p.y - 14 + sin(a) * 12)
        let off = CGPoint(x: cos(a * 2.3 + CGFloat(seed)) * 70 * scatter,
                          y: -sin(a * 1.7) * 54 * scatter - 30 * scatter)
        sEllipse(c, CGPoint(x: base.x + off.x, y: base.y + off.y), 9 - scatter * 3, 9 - scatter * 3,
                 col.copy(alpha: 1 - scatter * 0.45)!)
    }
}

func sceneLevelTip(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D210F"), tan = oRGB("#C9A06A"), tanD = oRGB("#9A7444")
    let ocean = oRGB("#1B4F8A"), chalk = oRGB("#F2EADC"), chalkD = oRGB("#B9AE9B")
    let coral = oRGB("#E4694C"), sun = oRGB("#F3C64B")
    ground(c, deep: deep, accent: coral, f: f, pattern: .stripes, rays: true, halftone: false)

    let plankY: CGFloat = 1300, lineY: CGFloat = 1010, fulc = CGPoint(x: 540, y: plankY)
    // maneaba roof and posts, framing the hero
    sPoly(c, [CGPoint(x: 540, y: 430), CGPoint(x: 1060, y: 640), CGPoint(x: 20, y: 640)], tanD)
    sPoly(c, [CGPoint(x: 540, y: 466), CGPoint(x: 1010, y: 640), CGPoint(x: 70, y: 640)], tan)
    sRect(c, CGRect(x: 0, y: 640, width: CW, height: 26), 0, tanD)
    sRect(c, CGRect(x: 62, y: 660, width: 30, height: 660), 8, tanD)
    sRect(c, CGRect(x: 988, y: 660, width: 30, height: 660), 8, tanD)
    sRect(c, CGRect(x: 62, y: 764, width: 956, height: 20), 6, tanD)
    for k in 0..<7 {
        let x = 140 + CGFloat(k) * 134
        sRect(c, CGRect(x: x, y: 666, width: 16, height: 100), 6, aShade(tan, 0.86))
        for j in 0..<3 {
            let sw = sin(CGFloat(f) * 0.04 + CGFloat(k) + CGFloat(j)) * 5
            sLine(c, CGPoint(x: x + 8, y: 784),
                  CGPoint(x: x + 8 + sw, y: 784 + 46 + CGFloat(j) * 8), 6,
                  aShade(tan, 0.94))
        }
    }
    headline(c, s8(r, "headline"), f: f)

    // the walker's fold and where he is along the plank
    let on = ease(q(f, -10, 40))
    let fold = easeIO(q(f, 90, 24))
    let theta = fold * (100 * .pi / 180)
    let hipY: CGFloat = 1140, torso: CGFloat = 300, hr: CGFloat = 50
    let headTop = hipY - cos(theta) * torso - hr * 2 * cos(theta * 0.4)
    let clear = max(0, lineY - headTop)
    let walkX = lerpD(-90, 250, on) + ease(q(f, 114, 52)) * 370
    let onPlank = min(1, max(0, (walkX - 30) / 150))
    let tilt = (clear / 276) * onPlank * (9 * .pi / 180)
    let sitting = ease(q(f, 168, 20))

    // everything on the floor rotates with it
    c.saveGState()
    c.translateBy(x: fulc.x, y: CH - fulc.y); c.rotate(by: -tilt)
    c.translateBy(x: -fulc.x, y: -(CH - fulc.y))
    sRect(c, CGRect(x: 60, y: plankY, width: 960, height: 34), 8, tan)
    sRect(c, CGRect(x: 60, y: plankY + 34, width: 960, height: 14), 4, tanD)
    let slide = -(tilt / (9 * .pi / 180)) * 62
    let seats: [CGFloat] = [150, 268, 386, 760, 878, 996]
    for (i, sx) in seats.enumerated() {
        let x = sx + slide * (1 + CGFloat(i % 3) * 0.18)
        pSeatedD(c, x: x, plankY: plankY, headTop: lineY, chalk, chalkD)
        pClusterD(c, at: CGPoint(x: x, y: lineY - 30), seed: i, scatter: abs(slide) / 62, sun)
    }
    // the walker: hinged at the hip, arc marker sweeping the fold
    if sitting < 0.9 {
        let wx = walkX
        let step = sin(CGFloat(f) * 0.4) * (f > 114 && f < 166 ? 1 : (f < 62 ? 1 : 0))
        sLine(c, CGPoint(x: wx, y: hipY), CGPoint(x: wx - 26 + step * 34, y: plankY), 32, chalkD)
        sLine(c, CGPoint(x: wx, y: hipY), CGPoint(x: wx + 26 - step * 34, y: plankY), 32, chalkD)
        let sh = CGPoint(x: wx + sin(theta) * torso, y: hipY - cos(theta) * torso)
        sLine(c, CGPoint(x: wx, y: hipY), sh, lerpD(88, 66, fold), chalk)
        sEllipse(c, CGPoint(x: wx, y: hipY), 22, 22, chalkD)
        let hp = CGPoint(x: sh.x + sin(theta) * hr * 1.4, y: sh.y - cos(theta) * hr * 1.4)
        sEllipse(c, hp, hr, hr, chalk)
        sLine(c, CGPoint(x: wx + sin(theta) * torso * 0.7, y: hipY - cos(theta) * torso * 0.7),
              CGPoint(x: wx + sin(theta) * torso * 0.7 + 60, y: hipY - cos(theta) * torso * 0.7 + 70),
              26, chalkD)
        if fold > 0.02 && fold < 0.99 {
            pStrokeD(c, pArcD(CGPoint(x: wx, y: hipY), 210, 210, .pi / 2,
                              .pi / 2 - theta, 16), 7, coral)
            sEllipse(c, CGPoint(x: wx + sin(theta) * 210, y: hipY - cos(theta) * 210), 12, 12, coral)
        }
    } else {
        pSeatedD(c, x: 620, plankY: plankY, headTop: lineY, chalk, chalkD)
        pClusterD(c, at: CGPoint(x: 620, y: lineY - 30), seed: 9, scatter: 0, sun)
    }
    c.restoreGState()

    // the fulcrum and its angle marker do not move
    sPoly(c, [fulc, CGPoint(x: 468, y: 1440), CGPoint(x: 612, y: 1440)], tanD)
    sEllipse(c, fulc, 16, 16, coral)
    if tilt > 0.004 {
        pStrokeD(c, pArcD(fulc, 190, 190, .pi, .pi + tilt, 14), 9, coral)
        pStrokeD(c, [CGPoint(x: 350, y: plankY), CGPoint(x: 540, y: plankY)], 5,
                 coral.copy(alpha: 0.6)!, dash: [16, 14])
    }
    // the ruled level line is absolute: it never rotates
    pStrokeD(c, [CGPoint(x: 30, y: lineY), CGPoint(x: 1050, y: lineY)], 9, ocean)
    for sx in [CGFloat(150), 268, 386, 620, 760, 878, 996] {
        sLine(c, CGPoint(x: sx, y: lineY - 22), CGPoint(x: sx, y: lineY + 22), 8, ocean)
    }
    caption(c, s8(r, "line1"), f: f, at: 124)
}

// MARK: - 57 own-tab (Netherlands)

private func pTabFigD(_ c: CGContext, x: CGFloat, floorY: CGFloat, h: CGFloat, lean: CGFloat,
                      _ body: CGColor, _ dark: CGColor) -> (chest: CGPoint, shoulder: CGPoint) {
    let hr = h * 0.15
    let headY = floorY - h + hr
    let torso = CGRect(x: x - h * 0.14, y: headY + hr * 0.72, width: h * 0.28, height: h * 0.46)
    sLine(c, CGPoint(x: x - h * 0.06, y: torso.maxY - 10), CGPoint(x: x - h * 0.08, y: floorY),
          h * 0.08, dark)
    sLine(c, CGPoint(x: x + h * 0.06, y: torso.maxY - 10), CGPoint(x: x + h * 0.08, y: floorY),
          h * 0.08, dark)
    c.saveGState()
    c.translateBy(x: x, y: CH - floorY); c.rotate(by: lean); c.translateBy(x: -x, y: -(CH - floorY))
    sRect(c, torso, torso.width * 0.4, body)
    sEllipse(c, CGPoint(x: x, y: headY), hr, hr, body)
    c.restoreGState()
    return (CGPoint(x: x, y: torso.minY + h * 0.16), CGPoint(x: x, y: torso.minY + h * 0.04))
}

private func pTabD(_ c: CGContext, at p: CGPoint, rot: CGFloat, w: CGFloat, h: CGFloat,
                   _ face: CGColor, _ edge: CGColor) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    c.setFillColor(oRGB("#000000", 0.2))
    c.fill(CGRect(x: -w / 2 + 5, y: -h / 2 - 6, width: w, height: h))
    c.setFillColor(face)
    c.addPath(CGPath(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h),
                     cornerWidth: 12, cornerHeight: 12, transform: nil)); c.fillPath()
    c.setFillColor(edge); c.fill(CGRect(x: -w / 2 + 14, y: -h * 0.06, width: w * 0.56, height: 9))
    c.setFillColor(edge.copy(alpha: 0.6)!)
    c.fill(CGRect(x: -w / 2 + 14, y: -h * 0.28, width: w * 0.34, height: 7))
    c.restoreGState()
}

func sceneOwnTab(_ c: CGContext, _ r: R8, _ f: Int) {
    let cream = oRGB("#F0E4CE"), slate = oRGB("#54606E"), slateD = oRGB("#39434E")
    let bone = oRGB("#FBF6EC"), navy = oRGB("#1D2B3A"), orange = oRGB("#E77A22")
    let grey = oRGB("#9A958C")
    ground(c, deep: cream, accent: orange, f: f, pattern: .dots, rays: false, halftone: false)
    aHalftone(c, CGRect(x: 0, y: 900, width: CW, height: 600), colour: oRGB("#C9B492", 0.5),
              pitch: 30, angle: 0, from: 0.0, to: 0.8)
    headline(c, s8(r, "headline"), f: f, ink: navy)

    let floorY: CGFloat = 1440, H: CGFloat = 740
    let apr = ease(q(f, -14, 30))
    let LX: CGFloat = 380 - (1 - apr) * 110, RX: CGFloat = 700 + (1 - apr) * 110
    let chestY: CGFloat = 1010, clasp = CGPoint(x: 540, y: 940)
    let recL = CGPoint(x: LX - 80, y: 900), recR = CGPoint(x: RX + 80, y: 900)
    sLine(c, CGPoint(x: 40, y: floorY), CGPoint(x: 1040, y: floorY), 8, oRGB("#C3AE8C"))
    sEllipse(c, CGPoint(x: 540, y: floorY + 8), 420, 26, oRGB("#C3AE8C", 0.5))

    // the failed pull rocks the left figure back on his heels
    let pull = pulse(q(f, 30, 30))
    let recoil = ease(q(f, 56, 8)) * (1 - ease(q(f, 76, 14)))
    let leanL = -pull * 0.05 + recoil * 0.09
    let bodyL = pTabFigD(c, x: LX, floorY: floorY, h: H, lean: leanL, slate, slateD)
    let bodyR = pTabFigD(c, x: RX, floorY: floorY, h: H, lean: 0, slate, slateD)
    _ = bodyL; _ = bodyR

    // arms into the clasp
    let armUp = ease(q(f, 6, 18))
    let clasped = armUp * (f < 66 || f > 96 ? 1 : 1)
    sLine(c, CGPoint(x: LX + 60, y: 960),
          CGPoint(x: lerpD(LX + 60, clasp.x - 30, clasped), y: lerpD(1120, clasp.y, clasped)),
          34, slateD)
    sLine(c, CGPoint(x: RX - 60, y: 960),
          CGPoint(x: lerpD(RX - 60, clasp.x + 30, clasped), y: lerpD(1120, clasp.y, clasped)),
          34, slateD)
    let glow = f >= 150 ? 1.0 : (f >= 66 && f < 126 ? 0.22 : 0.6)
    sRect(c, CGRect(x: clasp.x - 76, y: clasp.y - 34, width: 152, height: 68), 34,
          mixD(slateD, orange, CGFloat(glow)))
    if f >= 150 {
        for k in 0..<8 {
            let a = CGFloat(k) / 8 * .pi * 2 + CGFloat(f) * 0.03
            sEllipse(c, CGPoint(x: clasp.x + cos(a) * 118, y: clasp.y - sin(a) * 78), 9, 9,
                     orange.copy(alpha: 0.55)!)
        }
    }

    // beat one: the left arm reaches across and pulls a tab that does not move
    if f >= 27 && f < 66 {
        let reach = ease(q(f, 27, 12)) * (1 - ease(q(f, 54, 8)))
        let hand = CGPoint(x: lerpD(LX + 90, RX - 40, reach), y: lerpD(1060, chestY, reach))
        sLine(c, CGPoint(x: LX + 40, y: 1080), hand, 30, slateD)
        sEllipse(c, hand, 24, 24, slate)
        if f >= 44 && f < 50 {                      // the strain flicker: flat grey, inert
            for k in 0..<7 {
                let a = CGFloat(k) / 7 * .pi * 2
                sLine(c, CGPoint(x: RX + cos(a) * 74, y: chestY - sin(a) * 54),
                      CGPoint(x: RX + cos(a) * 104, y: chestY - sin(a) * 74), 8, grey)
            }
        }
    }

    // beat two: each lifts its OWN tab, which crosses to the other's shoulder
    let lift = ease(q(f, 88, 14))
    let travel = easeIO(q(f, 126, 34))
    for (i, sx) in [LX, RX].enumerated() {
        // the slot stays drawn as an outline, so you can see what left
        c.saveGState()
        c.setStrokeColor(mixD(slateD, bone, 0.35)); c.setLineWidth(6)
        c.setLineDash(phase: 0, lengths: [14, 12])
        c.stroke(CGRect(x: sx - 65, y: CH - chestY - 35, width: 130, height: 70))
        c.restoreGState()
        let dst = i == 0 ? recR : recL
        let src = CGPoint(x: sx, y: chestY)
        let up = CGPoint(x: sx + (i == 0 ? -20 : 20), y: chestY - 60 * lift)
        var p = up
        var rot: CGFloat = 0
        if travel > 0 {
            p = CGPoint(x: lerpD(up.x, dst.x, travel),
                        y: lerpD(up.y, dst.y, travel) - pulse(travel) * 150)
            rot = travel * .pi
        }
        if lift < 1 { p = CGPoint(x: lerpD(src.x, up.x, lift), y: lerpD(src.y, up.y, lift)) }
        // the receiver, closing and lighting the frame its tab seats
        let seated = travel > 0.97 ? 1.0 : 0.0
        let rc = i == 0 ? recL : recR
        sRect(c, CGRect(x: rc.x - 75, y: rc.y - 40, width: 150, height: 80), 22,
              mixD(slateD, orange, CGFloat(seated)))
        pTabD(c, at: p, rot: rot, w: 130, h: 70, bone, navy)
    }
    caption(c, s8(r, "line1"), f: f, at: 128, rim: RIM_D)
}

// MARK: - 58 buried-constant (Georgia)

/// Points around a qvevri: a narrow mouth, a swelling body, a pointed foot. y-DOWN.
private func pQvevriPtsD(_ cx: CGFloat, mouth: CGFloat, belly: CGFloat, foot: CGFloat,
                         mw: CGFloat, bw: CGFloat) -> [CGPoint] {
    var left: [CGPoint] = [], right: [CGPoint] = []
    for i in 0...16 {
        let t = CGFloat(i) / 16
        let y = mouth + (belly - mouth) * t
        let w = mw + (bw - mw) * sin(t * .pi / 2)
        left.append(CGPoint(x: cx - w, y: y)); right.append(CGPoint(x: cx + w, y: y))
    }
    for i in 1...16 {
        let t = CGFloat(i) / 16
        let y = belly + (foot - belly) * t
        let w = bw * cos(t * .pi / 2 * 0.97)
        left.append(CGPoint(x: cx - w, y: y)); right.append(CGPoint(x: cx + w, y: y))
    }
    return left + right.reversed()
}

private func pProp58D(_ c: CGContext, kind: Int, at p: CGPoint, ink: CGColor, fill: CGColor) {
    switch kind {
    case 0:                                                    // amphora
        sPoly(c, [CGPoint(x: p.x - 60, y: p.y - 200), CGPoint(x: p.x + 60, y: p.y - 200),
                  CGPoint(x: p.x + 78, y: p.y - 90), CGPoint(x: p.x + 20, y: p.y),
                  CGPoint(x: p.x - 20, y: p.y), CGPoint(x: p.x - 78, y: p.y - 90)], fill)
        sRect(c, CGRect(x: p.x - 74, y: p.y - 216, width: 148, height: 24), 10, ink)
        pStrokeD(c, pArcD(CGPoint(x: p.x - 76, y: p.y - 150), 44, 54, .pi / 2, -.pi / 2, 12), 12, ink)
        pStrokeD(c, pArcD(CGPoint(x: p.x + 76, y: p.y - 150), 44, 54, .pi / 2, .pi * 1.5, 12), 12, ink)
    case 1:                                                    // treading trough
        sPoly(c, [CGPoint(x: p.x - 150, y: p.y - 150), CGPoint(x: p.x + 150, y: p.y - 150),
                  CGPoint(x: p.x + 112, y: p.y), CGPoint(x: p.x - 112, y: p.y)], fill)
        sRect(c, CGRect(x: p.x - 150, y: p.y - 160, width: 300, height: 22), 8, ink)
        sRect(c, CGRect(x: p.x - 118, y: p.y - 96, width: 236, height: 40), 8, oRGB("#7C2A45"))
    case 2:                                                    // barrel
        sRect(c, CGRect(x: p.x - 96, y: p.y - 210, width: 192, height: 210), 40, fill)
        sRect(c, CGRect(x: p.x - 100, y: p.y - 160, width: 200, height: 20), 6, ink)
        sRect(c, CGRect(x: p.x - 100, y: p.y - 70, width: 200, height: 20), 6, ink)
    case 3:                                                    // cart
        sRect(c, CGRect(x: p.x - 140, y: p.y - 160, width: 280, height: 90), 12, fill)
        sEllipse(c, CGPoint(x: p.x - 84, y: p.y - 40), 44, 44, ink)
        sEllipse(c, CGPoint(x: p.x + 84, y: p.y - 40), 44, 44, ink)
        sLine(c, CGPoint(x: p.x + 140, y: p.y - 140), CGPoint(x: p.x + 220, y: p.y - 180), 12, ink)
    case 4:                                                    // steel tank
        sRect(c, CGRect(x: p.x - 88, y: p.y - 250, width: 176, height: 250), 22, fill)
        sEllipse(c, CGPoint(x: p.x, y: p.y - 250), 88, 26, ink)
        sRect(c, CGRect(x: p.x - 30, y: p.y - 110, width: 60, height: 46), 8, ink)
    case 5:                                                    // crate
        sRect(c, CGRect(x: p.x - 110, y: p.y - 150, width: 220, height: 150), 8, fill)
        sLine(c, CGPoint(x: p.x - 110, y: p.y - 150), CGPoint(x: p.x + 110, y: p.y), 10, ink)
        sLine(c, CGPoint(x: p.x + 110, y: p.y - 150), CGPoint(x: p.x - 110, y: p.y), 10, ink)
    case 6:                                                    // bottle
        sRect(c, CGRect(x: p.x - 54, y: p.y - 170, width: 108, height: 170), 18, fill)
        sRect(c, CGRect(x: p.x - 20, y: p.y - 250, width: 40, height: 90), 12, fill)
        sRect(c, CGRect(x: p.x - 24, y: p.y - 262, width: 48, height: 22), 8, ink)
        sRect(c, CGRect(x: p.x - 46, y: p.y - 120, width: 92, height: 54), 6, ink)
    default:                                                   // glass
        sPoly(c, [CGPoint(x: p.x - 56, y: p.y - 190), CGPoint(x: p.x + 56, y: p.y - 190),
                  CGPoint(x: p.x + 14, y: p.y - 70), CGPoint(x: p.x - 14, y: p.y - 70)], fill)
        sRect(c, CGRect(x: p.x - 12, y: p.y - 80, width: 24, height: 66), 4, ink)
        sRect(c, CGRect(x: p.x - 52, y: p.y - 18, width: 104, height: 18), 8, ink)
        sPoly(c, [CGPoint(x: p.x - 50, y: p.y - 140), CGPoint(x: p.x + 50, y: p.y - 140),
                  CGPoint(x: p.x + 15, y: p.y - 72), CGPoint(x: p.x - 15, y: p.y - 72)],
              oRGB("#7C2A45"))
    }
}

func sceneBuriedConstant(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D160F"), accent = c8(r, "accent", "#DD472C")
    let white = oRGB("#F4F1EA"), ink = oRGB("#39434F"), clay = oRGB("#8E4A2E")
    let prop = oRGB("#C6D1DB")
    let garnet = oRGB("#7C1F3A"), lineC = oRGB("#2A1B14")
    ground(c, deep: deep, accent: accent, f: f, pattern: .grid, rays: true, halftone: false)
    let gY: CGFloat = 950
    sRect(c, CGRect(x: 0, y: 470, width: CW, height: gY - 470), 0, white)
    aPattern(c, CGRect(x: 0, y: 470, width: CW, height: gY - 470), .grid,
             ink: oRGB("#2A3340", 0.07), scale: 0.9)
    sRect(c, CGRect(x: 0, y: gY, width: CW, height: CH - gY), 0, aShade(clay, 0.5))
    headline(c, s8(r, "headline"), f: f)

    // surface objects, swapped on an accelerating cadence
    let pairs: [(Int, Int)] = [(0, 1), (2, 3), (4, 5), (6, 7)]
    let ins = [26, 66, 102, 138], outs = [62, 98, 134, 168]
    for (k, pr) in pairs.enumerated() {
        let a = easeIO(q(f, ins[k], 12)), b = easeIO(q(f, outs[k], 10))
        guard a > 0 else { continue }
        let x1 = lerpD(-320, 300, a) + b * 1400
        let x2 = lerpD(1420, 800, a) - b * 1400
        for (px, kind) in [(x1, pr.0), (x2, pr.1)] {
            c.saveGState()
            c.translateBy(x: px, y: CH - gY); c.scaleBy(x: 1.42, y: 1.42)
            c.translateBy(x: -px, y: -(CH - gY))
            pProp58D(c, kind: kind, at: CGPoint(x: px, y: gY), ink: ink, fill: prop)
            c.restoreGState()
        }
    }
    // strata accumulating downward, one band per swap
    for k in 0..<8 {
        let t = ease(q(f, 24 + k * 18, 14))
        guard t > 0 else { continue }
        let y = gY + 10 + CGFloat(k) * 22
        sRect(c, CGRect(x: 0, y: y, width: CW * t, height: 22), 0,
              k % 2 == 0 ? mixD(clay, oRGB("#E39352"), 0.55) : mixD(clay, oRGB("#5C2C18"), 0.6))
        pStrokeD(c, [CGPoint(x: 0, y: y + 22), CGPoint(x: CW * t, y: y + 22)], 2,
                 oRGB("#000000", 0.14))
    }
    // the buried constant
    for k in 0..<70 {
        let px = 30 + sRnd(k * 5) * 1020, py = 1180 + sRnd(k * 9) * 250
        sEllipse(c, CGPoint(x: px, y: py), 4 + sRnd(k * 3) * 9, 3 + sRnd(k * 7) * 6,
                 oRGB("#000000", 0.13))
    }
    let pts = pQvevriPtsD(540, mouth: gY, belly: 1200, foot: 1430, mw: 78, bw: 180)
    sPoly(c, pts.map { CGPoint(x: $0.x + 8, y: $0.y + 8) }, oRGB("#2A1008", 0.4))
    sPoly(c, pts, oRGB("#A8402C"))
    pStrokeD(c, pts + [pts[0]], 9, lineC)
    c.saveGState()
    c.translateBy(x: 540, y: CH - 1200)
    c.rotate(by: -CGFloat(f) * (.pi * 2 / 198))
    c.setStrokeColor(garnet); c.setLineWidth(16); c.setLineCap(.round)
    for k in 0..<3 {
        let a0 = CGFloat(k) / 3 * .pi * 2
        c.move(to: CGPoint(x: cos(a0) * 18, y: sin(a0) * 18))
        for i in 1...12 {
            let t = CGFloat(i) / 12
            let a = a0 + t * 2.1
            c.addLine(to: CGPoint(x: cos(a) * (20 + t * 108), y: sin(a) * (20 + t * 108)))
        }
        c.strokePath()
    }
    c.restoreGState()
    // the mouth, flush with the line
    sRect(c, CGRect(x: 446, y: gY - 18, width: 188, height: 30), 12, oRGB("#C05B3C"))
    let snap = ease(q(f, -8, 16))
    pStrokeD(c, [CGPoint(x: 540 - 560 * snap, y: gY), CGPoint(x: 540 + 560 * snap, y: gY)], 12, lineC)
    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 59 one-lap (Maldives)

private func pWalkerTokenD(_ c: CGContext, at p: CGPoint, h: CGFloat, phase: Int, _ col: CGColor) {
    let sw: CGFloat = phase % 8 < 4 ? 1 : -1
    sLine(c, CGPoint(x: p.x, y: p.y - h * 0.34), CGPoint(x: p.x - h * 0.16 * sw, y: p.y), h * 0.13, col)
    sLine(c, CGPoint(x: p.x, y: p.y - h * 0.34), CGPoint(x: p.x + h * 0.16 * sw, y: p.y), h * 0.13, col)
    sRect(c, CGRect(x: p.x - h * 0.15, y: p.y - h * 0.72, width: h * 0.3, height: h * 0.42),
          h * 0.13, col)
    sEllipse(c, CGPoint(x: p.x, y: p.y - h * 0.84), h * 0.17, h * 0.17, col)
}

/// One island seen from directly above: shallows, sand, palms, and exactly one jetty.
private func pIslandD(_ r0: CGFloat) -> CGFloat { r0 }

func sceneOneLap(_ c: CGContext, _ r: R8, _ f: Int) {
    let lagoon = oRGB("#0D3E66"), shallow = oRGB("#2FB6C4"), sand = oRGB("#F1E6CE")
    let palm = oRGB("#4E8C46"), red = c8(r, "accent", "#DD2C46"), ink = oRGB("#141A20")
    let white = oRGB("#FFF6EC")
    ground(c, deep: lagoon, accent: shallow, f: f, pattern: .waves, rays: false, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let spin = easeIO(q(f, 18, 108)) * .pi * 2
    let shrink = easeIO(q(f, 144, 24))
    let cen = CGPoint(x: lerpD(540, 400, shrink), y: lerpD(1040, 900, shrink))
    let R = lerpD(380, 228, shrink)
    let step = ease(q(f, 126, 16))

    func drawIsland(_ o: CGPoint, _ rad: CGFloat, _ rot: CGFloat, _ seed: Int, mode: Int) {
        sEllipse(c, o, rad * 1.16, rad * 1.16, shallow.copy(alpha: 0.55)!)
        sEllipse(c, o, rad, rad, sand)
        // palm fringe
        for k in 0..<Int(rad / 22) {
            let a = CGFloat(k) / (rad / 22) * .pi * 2 + rot + CGFloat(seed)
            let rr = rad * (0.80 + 0.14 * sRnd(k * 3 + seed))
            sEllipse(c, CGPoint(x: o.x + cos(a) * rr, y: o.y - sin(a) * rr), rad * 0.075,
                     rad * 0.075, mixD(palm, oRGB("#2F5F30"), sRnd(k * 7) * 0.6))
        }
        // the jetty: exactly one, on the rim
        let ja = .pi / 2 + rot
        let jb = CGPoint(x: o.x + cos(ja) * rad, y: o.y - sin(ja) * rad)
        let jt = CGPoint(x: o.x + cos(ja) * (rad + rad * 0.28), y: o.y - sin(ja) * (rad + rad * 0.28))
        pStrokeD(c, [CGPoint(x: o.x + cos(ja) * rad * 0.8, y: o.y - sin(ja) * rad * 0.8), jt],
                 rad * 0.07, red)
        sEllipse(c, jt, rad * 0.055, rad * 0.055, red)
        _ = jb
        if mode == 1 {
            // rim notch marker, the only progress marker
            let na = .pi / 2 + rot
            sPoly(c, [CGPoint(x: o.x + cos(na - 0.09) * rad * 1.02, y: o.y - sin(na - 0.09) * rad * 1.02),
                      CGPoint(x: o.x + cos(na + 0.09) * rad * 1.02, y: o.y - sin(na + 0.09) * rad * 1.02),
                      CGPoint(x: o.x + cos(na) * rad * 0.84, y: o.y - sin(na) * rad * 0.84)], red)
            // dashed footpath ring
            c.saveGState()
            c.setStrokeColor(white.copy(alpha: 0.8)!); c.setLineWidth(rad * 0.022)
            c.setLineDash(phase: 0, lengths: [rad * 0.09, rad * 0.07])
            c.strokeEllipse(in: CGRect(x: o.x - rad * 0.84, y: CH - o.y - rad * 0.84,
                                       width: rad * 1.68, height: rad * 1.68))
            c.restoreGState()
            // stilt villa row on the lower right rim
            for k in 0..<7 {
                let a = rot - 0.55 - CGFloat(k) * 0.15
                let rr = rad * (1.02 + CGFloat(k % 2) * 0.1)
                let p = CGPoint(x: o.x + cos(a) * rr, y: o.y - sin(a) * rr)
                pStrokeD(c, [CGPoint(x: o.x + cos(a) * rad * 0.92, y: o.y - sin(a) * rad * 0.92), p],
                         rad * 0.02, oRGB("#D8C9A8"))
                sRect(c, CGRect(x: p.x - rad * 0.055, y: p.y - rad * 0.055, width: rad * 0.11,
                                height: rad * 0.11), rad * 0.02, white)
            }
            // pool lozenge
            let pa = rot + .pi
            sRect(c, CGRect(x: o.x + cos(pa) * rad * 0.42 - rad * 0.2,
                            y: o.y - sin(pa) * rad * 0.42 - rad * 0.09,
                            width: rad * 0.4, height: rad * 0.18), rad * 0.09, shallow)
            // interior: a service track and a few roofs, so the turn is unmistakable
            for k in 0..<6 {
                let a = rot + 1.1 + CGFloat(k) * 0.62
                let rr = rad * (0.30 + 0.22 * sRnd(k * 11))
                let p = CGPoint(x: o.x + cos(a) * rr, y: o.y - sin(a) * rr)
                sRect(c, CGRect(x: p.x - rad * 0.055, y: p.y - rad * 0.045,
                                width: rad * 0.11, height: rad * 0.09), rad * 0.02,
                      k % 2 == 0 ? oRGB("#D9C9A8") : oRGB("#C4B79A"))
            }
            pStrokeD(c, pArcD(o, rad * 0.5, rad * 0.5, rot + 0.4, rot + 3.0, 18), rad * 0.03,
                     oRGB("#DED0B4"))
        } else if mode == 2 {
            sRect(c, CGRect(x: o.x - rad * 0.56, y: o.y - rad * 0.04, width: rad * 0.44,
                            height: rad * 0.4), rad * 0.07, white)      // shop block
            sRect(c, CGRect(x: o.x + rad * 0.1, y: o.y + rad * 0.04, width: rad * 0.46,
                            height: rad * 0.32), rad * 0.05, palm)      // football pitch
            sRect(c, CGRect(x: o.x + rad * 0.14, y: o.y + rad * 0.18, width: rad * 0.38,
                            height: rad * 0.03), 0, white)
            sRect(c, CGRect(x: o.x - rad * 0.1, y: o.y - rad * 0.72, width: rad * 0.2,
                            height: rad * 0.62), rad * 0.08, white)     // minaret needle
            sEllipse(c, CGPoint(x: o.x, y: o.y - rad * 0.78), rad * 0.15, rad * 0.15, white)
            sRect(c, CGRect(x: o.x - rad * 0.02, y: o.y - rad * 0.98, width: rad * 0.05,
                            height: rad * 0.14), 0, white)
        }
    }
    drawIsland(cen, R, spin, 0, mode: 1)
    // the walker never moves until his one step onto the jetty
    let wy = lerpD(1040 - 380 * 0.84, 1040 - 380 * 1.12, step)
    let wp = shrink > 0
        ? CGPoint(x: cen.x, y: cen.y - R * 1.12)
        : CGPoint(x: 540, y: wy)
    pWalkerTokenD(c, at: wp, h: lerpD(140, 90, shrink), phase: f, ink)

    // the country runs out: three more single-jetty discs slide in
    if shrink > 0 {
        let spots = [CGPoint(x: 880, y: 700), CGPoint(x: 910, y: 1140), CGPoint(x: 220, y: 1210)]
        for (k, s) in spots.enumerated() {
            let t = easeIO(q(f, 150 + k * 8, 20))
            guard t > 0 else { continue }
            let from = [CGPoint(x: 1420, y: 620), CGPoint(x: 1420, y: 1240), CGPoint(x: -320, y: 1260)][k]
            let p = CGPoint(x: lerpD(from.x, s.x, t), y: lerpD(from.y, s.y, t))
            drawIsland(p, k == 0 ? 148 : 118, CGFloat(k) * 1.4 + 2.6, k + 3,
                       mode: k == 0 ? 2 : 0)
        }
        // the seaplane arc, drawn and stopped
        let a = ease(q(f, 172, 22))
        if a > 0 {
            let from = CGPoint(x: cen.x, y: cen.y - R * 1.3), to = CGPoint(x: 880, y: 700)
            var pts: [CGPoint] = []
            for i in 0...24 {
                let t = CGFloat(i) / 24 * a
                pts.append(CGPoint(x: lerpD(from.x, to.x, t),
                                   y: lerpD(from.y, to.y, t) - sin(t * .pi) * 200))
            }
            pStrokeD(c, pts, 6, white, dash: [22, 16])
            if let last = pts.last { sEllipse(c, last, 12, 12, white) }
        }
    }
    caption(c, s8(r, "line1"), f: f, at: 128)
}

// MARK: - 60 own-wedge (Gambia)

private func pWedgeClipD(_ c: CGContext, o: CGPoint, r0: CGFloat, a0: CGFloat, a1: CGFloat) {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: o.x, y: CH - o.y))
    for i in 0...18 {
        let a = a0 + (a1 - a0) * CGFloat(i) / 18
        p.addLine(to: CGPoint(x: o.x + cos(a) * r0, y: CH - (o.y - sin(a) * r0)))
    }
    p.closeSubpath()
    c.addPath(p); c.clip()
}

private func pFishD(_ c: CGContext, at p: CGPoint, h: CGFloat, _ col: CGColor, _ dark: CGColor) {
    sPoly(c, [CGPoint(x: p.x, y: p.y - h / 2), CGPoint(x: p.x + h * 0.26, y: p.y),
              CGPoint(x: p.x, y: p.y + h * 0.32), CGPoint(x: p.x - h * 0.26, y: p.y)], col)
    sPoly(c, [CGPoint(x: p.x, y: p.y + h * 0.24), CGPoint(x: p.x + h * 0.2, y: p.y + h * 0.5),
              CGPoint(x: p.x - h * 0.2, y: p.y + h * 0.5)], col)
    sEllipse(c, CGPoint(x: p.x, y: p.y - h * 0.28), h * 0.05, h * 0.05, dark)
    sLine(c, CGPoint(x: p.x - h * 0.14, y: p.y), CGPoint(x: p.x + h * 0.14, y: p.y), 5, dark)
}

func sceneOwnWedge(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D0F12"), rice = oRGB("#F3E7CE"), sauce = oRGB("#D2762A")
    let clayC = oRGB("#5B3325"), gold = oRGB("#F0C042"), grey = oRGB("#8B8377")
    let red = oRGB("#CE1126"), blue = oRGB("#0C1C8C"), green = oRGB("#3A7728")
    ground(c, deep: deep, accent: sauce, f: f, pattern: .terrazzo, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f, width: 1010)

    let O = CGPoint(x: 540, y: 1010), R: CGFloat = 430
    let intro = back(q(f, -6, 24))
    c.saveGState()
    c.translateBy(x: O.x, y: CH - O.y); c.scaleBy(x: intro, y: intro)
    c.translateBy(x: -O.x, y: -(CH - O.y))
    // bowl, patterned rim, sauce ring, rice field
    sEllipse(c, CGPoint(x: O.x, y: O.y + 16), R + 10, R + 10, oRGB("#000000", 0.3))
    sEllipse(c, O, R, R, clayC)
    for k in 0..<48 {
        let a = CGFloat(k) / 48 * .pi * 2
        let cols = [red, blue, green]
        pStrokeD(c, [CGPoint(x: O.x + cos(a) * (R - 26), y: O.y - sin(a) * (R - 26)),
                     CGPoint(x: O.x + cos(a) * R, y: O.y - sin(a) * R)], 26, cols[k % 3])
    }
    sEllipse(c, O, R - 28, R - 28, sauce)
    sEllipse(c, O, R - 56, R - 56, rice)

    let deg = CGFloat.pi / 180
    let seats: [CGFloat] = [90 * deg, 162 * deg, 234 * deg, 306 * deg, 18 * deg]
    let cross = ease(q(f, 96, 8)) * (1 - ease(q(f, 111, 34)))
    let flash = pulse(q(f, 102, 24))

    for (i, sa) in seats.enumerated() {
        // each crater is clipped hard to its own 72-degree wedge
        c.saveGState()
        pWedgeClipD(c, o: O, r0: R, a0: sa - 36 * deg, a1: sa + 36 * deg)
        var depth: CGFloat = 0
        for b in 0..<12 {
            let at = 30 + b * 6 + i * 3 + (b >= 8 ? 84 : 0)
            depth += 17 * back(q(f, at, 7))
        }
        // the crater is a sector: its straight radial edges are produced by the clip, not drawn
        let rOut = R - 58, rIn = max(148, rOut - depth)
        if depth > 6 {
            var pts = pArcD(O, rOut, rOut, sa - 31 * deg, sa + 31 * deg, 16)
            pts += pArcD(O, rIn, rIn, sa + 31 * deg, sa - 31 * deg, 16)
            sPoly(c, pts, clayC)
            for b in 0..<3 {                                   // bite lozenges on the eaten edge
                let ba = sa + (CGFloat(b) - 1) * 19 * deg
                let bite = 30 + 12 * sin(CGFloat(f) * 0.12 + CGFloat(b + i))
                sEllipse(c, CGPoint(x: O.x + cos(ba) * rIn, y: O.y - sin(ba) * rIn), bite, bite,
                         clayC)
            }
        }
        c.restoreGState()
        // the trespass: the near lobe bulges into the neighbour's wedge, then is pushed back
        if i == 3 && cross > 0.01 {
            c.saveGState()
            pWedgeClipD(c, o: O, r0: R, a0: seats[2] - 36 * deg, a1: seats[2] + 36 * deg)
            let ba = sa - 32 * deg - cross * 0.34
            for k in 0..<3 {
                let rr = R - 130 - CGFloat(k) * 74
                sEllipse(c, CGPoint(x: O.x + cos(ba) * rr, y: O.y - sin(ba) * rr),
                         104 * cross, 104 * cross, clayC)
            }
            c.restoreGState()
        }
    }
    // the rule, invisible until it is broken
    for k in 0..<5 {
        let a = seats[k] + 36 * deg
        let live = max(flash, f > 100 ? 0.42 : 0)
        guard live > 0.01 else { continue }
        pStrokeD(c, [CGPoint(x: O.x + cos(a) * 118, y: O.y - sin(a) * 118),
                     CGPoint(x: O.x + cos(a) * (R - 26), y: O.y - sin(a) * (R - 26))],
                 3 + flash * 13, gold.copy(alpha: min(1, live))!)
    }
    pFishD(c, at: O, h: 200, sauce, clayC)
    // rim seat marks, the approach bar and its greyed mirror
    for (i, sa) in seats.enumerated() {
        let p = CGPoint(x: O.x + cos(sa) * (R + 42), y: O.y - sin(sa) * (R + 42))
        pStrokeD(c, pArcD(O, R + 42, R + 42, sa - 0.16, sa + 0.16, 8), 22, oRGB("#EFE3CB"))
        let push = 0.5 + 0.5 * sin(CGFloat(f) * 0.16 + CGFloat(i))
        let ha = sa + 0.34
        let hr = R + 30 - push * 120
        pStrokeD(c, [CGPoint(x: O.x + cos(ha) * (hr + 60), y: O.y - sin(ha) * (hr + 60)),
                     CGPoint(x: O.x + cos(ha) * hr, y: O.y - sin(ha) * hr)], 30, oRGB("#E8D7B4"))
        let ma = sa - 0.34
        pStrokeD(c, [CGPoint(x: O.x + cos(ma) * (R + 90), y: O.y - sin(ma) * (R + 90)),
                     CGPoint(x: O.x + cos(ma) * (R + 30), y: O.y - sin(ma) * (R + 30))], 30,
                 grey.copy(alpha: 0.5)!)
        _ = p
    }
    c.restoreGState()
    caption(c, s8(r, "line1"), f: f, at: 124)
}

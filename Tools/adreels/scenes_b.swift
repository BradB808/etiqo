// Adverts 06-10. Batch B.
//
// Five paid placements, not editorial posts. Every one of them is already moving on frame zero,
// puts the phone on screen unobscured for well over a second, and holds Apple's badge to the last
// frame. The headline sits at the top, the hero between y=470 and y=1330, the call to action
// underneath — the same furniture in the same place across all ten, which is the thing that makes a
// bought set look bought rather than assembled.
//
// Local props are `p`-prefixed and `B`-suffixed so batch A cannot collide with them.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Local helpers (batch B)

/// Linear blend between two colours. Used for the cool-to-warm lerp in `room-warms`.
private func pMixB(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    guard let x = a.components, let y = b.components, x.count >= 3, y.count >= 3 else { return b }
    let k = min(1, max(0, t))
    return CGColor(srgbRed: x[0] + (y[0] - x[0]) * k, green: x[1] + (y[1] - x[1]) * k,
                   blue: x[2] + (y[2] - x[2]) * k, alpha: 1)
}

/// A stroked arc. Angles are context angles (y-UP), zero at three o'clock, so `clockwise` reads the
/// way it looks on screen. The centre is y-DOWN like every other helper here.
private func pArcB(_ c: CGContext, _ p: CGPoint, _ rad: CGFloat, _ a0: CGFloat, _ a1: CGFloat,
                   _ w: CGFloat, _ col: CGColor, clockwise: Bool = true) {
    guard rad > 1, abs(a1 - a0) > 0.004 else { return }
    let path = CGMutablePath()
    path.addArc(center: CGPoint(x: p.x, y: CH - p.y), radius: rad, startAngle: a0, endAngle: a1,
                clockwise: clockwise)
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round)
    c.addPath(path); c.strokePath()
    c.restoreGState()
}

/// A rounded panel with a soft drop, so nothing in the hero band sits flat on the ground.
private func pPanelB(_ c: CGContext, _ r: CGRect, _ rad: CGFloat, _ col: CGColor,
                     drop: CGFloat = 30) {
    c.saveGState()
    if drop > 0 {
        c.setShadow(offset: CGSize(width: 0, height: -drop * 0.45), blur: drop,
                    color: oRGB("#000000", 0.40))
    }
    sRect(c, r, rad, col)
    c.restoreGState()
}

/// One line of text centred on a point rather than hung from its top.
private func pTextMidB(_ c: CGContext, _ s: String, _ fnt: CTFont, _ col: CGColor, cx: CGFloat,
                       cy: CGFloat, width: CGFloat, track: CGFloat = 0) {
    let h = aHgt(s, fnt, width: width)
    sText(c, s, fnt, col, cx: cx, top: cy - h / 2, width: width, track: track)
}

/// A pill of small caps. The counter in `stamp-collect`, the labels in `ninety-seconds`.
private func pChipB(_ c: CGContext, _ s: String, centre: CGPoint, size: CGFloat, fill: CGColor,
                    ink: CGColor, track: CGFloat = 4, padX: CGFloat = 34) {
    let fnt = sFont(size, .bold)
    let w = aWid(s, fnt, track: track) + padX * 2
    let h = size * 2.0
    pPanelB(c, CGRect(x: centre.x - w / 2, y: centre.y - h / 2, width: w, height: h), h / 2, fill,
            drop: 20)
    pTextMidB(c, s, fnt, ink, cx: centre.x + track / 2, cy: centre.y, width: w + 40, track: track)
}

/// Paper confetti. Deterministic, so a re-render is frame-identical.
private func pConfettiB(_ c: CGContext, at p: CGPoint, _ t: CGFloat, n: Int, _ cols: [CGColor],
                        spread: CGFloat = 1) {
    guard t > 0.001, t < 1 else { return }
    for i in 0..<n {
        let a = sRnd(i * 7) * .pi * 2
        let spd = (260 + sRnd(i * 13) * 540) * spread
        let x = p.x + cos(a) * spd * t
        let y = p.y - sin(a) * spd * t + 720 * t * t
        let s = 16 + sRnd(i * 5) * 16
        c.saveGState()
        c.setAlpha(max(0, 1 - t * 1.1))
        c.translateBy(x: x, y: CH - y)
        c.rotate(by: a + t * 7 * (sRnd(i * 3) > 0.5 ? 1 : -1))
        c.setFillColor(cols[i % cols.count])
        c.addPath(CGPath(roundedRect: CGRect(x: -s / 2, y: -s * 0.34, width: s, height: s * 0.68),
                         cornerWidth: 3, cornerHeight: 3, transform: nil))
        c.fillPath()
        c.restoreGState()
    }
}

/// An expanding ring, used wherever something arrives and needs a settle.
private func pPulseB(_ c: CGContext, at p: CGPoint, _ t: CGFloat, from r0: CGFloat, to r1: CGFloat,
                     _ col: CGColor, width: CGFloat = 12) {
    guard t > 0.001, t < 1 else { return }
    let e = aEase(t)
    let rad = r0 + (r1 - r0) * e
    c.saveGState()
    c.setStrokeColor(col.copy(alpha: col.alpha * (1 - e))!)
    c.setLineWidth(width * (1 - e * 0.6))
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rad, y: CH - p.y - rad, width: rad * 2,
                                       height: rad * 2), transform: nil))
    c.strokePath()
    c.restoreGState()
}

/// A flat speaker: cabinet, cone, two sound arcs that swell on a cue.
private func pSpeakerB(_ c: CGContext, at p: CGPoint, size s: CGFloat, ink: CGColor, live: CGFloat) {
    sRect(c, CGRect(x: p.x - s * 0.46, y: p.y - s * 0.22, width: s * 0.30, height: s * 0.44),
          s * 0.08, ink)
    sPoly(c, [CGPoint(x: p.x - s * 0.18, y: p.y - s * 0.22),
              CGPoint(x: p.x + s * 0.10, y: p.y - s * 0.48),
              CGPoint(x: p.x + s * 0.10, y: p.y + s * 0.48),
              CGPoint(x: p.x - s * 0.18, y: p.y + s * 0.22)], ink)
    for k in 0..<3 {
        let rad = s * (0.30 + CGFloat(k) * 0.19) * (1 + live * 0.06)
        let a = 0.26 + live * 0.74 - CGFloat(k) * 0.09
        pArcB(c, CGPoint(x: p.x + s * 0.10, y: p.y), rad, -0.60, 0.60,
              s * 0.085, ink.copy(alpha: max(0, min(1, a)))!, clockwise: false)
    }
}

/// A rubber stamp: scalloped ring, flag inside, date bar. It rocks as it settles.
private func pStampB(_ c: CGContext, at p: CGPoint, rad: CGFloat, flag: String, tilt: CGFloat,
                     ink: CGColor, land: CGFloat) {
    guard land > 0.001 else { return }
    let e = aEase(land)
    let scale = 1 + (1 - e) * 0.85
    let rock = aWob(min(1, land * 1.6), 0.10, 2.2)
    c.saveGState()
    c.setAlpha(min(1, land * 2.2))
    c.translateBy(x: p.x, y: CH - p.y)
    c.rotate(by: tilt + rock)
    c.scaleBy(x: scale, y: scale)
    c.translateBy(x: -p.x, y: -(CH - p.y))
    sEllipse(c, p, rad, rad, oRGB("#FFF6EC", 0.14))
    aStampRing(c, at: p, radius: rad, colour: ink, width: rad * 0.11)
    sGlyph(c, flag, at: CGPoint(x: p.x, y: p.y - rad * 0.16), size: rad * 0.74,
           alpha: min(1, land * 2.2))
    sRect(c, CGRect(x: p.x - rad * 0.44, y: p.y + rad * 0.32, width: rad * 0.88, height: rad * 0.15),
          rad * 0.075, ink)
    c.restoreGState()
}

/// A faceless figure: rounded-rect body, dome head, no face and no fingers. `turn` swings it from
/// facing away (0) to facing the centre (1); `lean` tips the whole thing.
private func pFigureB(_ c: CGContext, feet: CGPoint, h: CGFloat, body: CGColor, head: CGColor,
                      turn: CGFloat, lean: CGFloat) {
    let bw = h * 0.44
    c.saveGState()
    c.translateBy(x: feet.x, y: CH - feet.y)
    c.rotate(by: lean)
    c.translateBy(x: -feet.x, y: -(CH - feet.y))
    sEllipse(c, CGPoint(x: feet.x, y: feet.y + 4), bw * 0.62, h * 0.045, oRGB("#000000", 0.24))
    // Shoulders taper, so the silhouette is a person and not a pill.
    sPoly(c, [CGPoint(x: feet.x - bw * 0.36, y: feet.y - h * 0.60),
              CGPoint(x: feet.x + bw * 0.36, y: feet.y - h * 0.60),
              CGPoint(x: feet.x + bw * 0.50, y: feet.y - h * 0.30),
              CGPoint(x: feet.x - bw * 0.50, y: feet.y - h * 0.30)], body)
    sRect(c, CGRect(x: feet.x - bw / 2, y: feet.y - h * 0.46, width: bw, height: h * 0.46),
          bw * 0.30, body)
    sRect(c, CGRect(x: feet.x - bw * 0.10, y: feet.y - h * 0.68, width: bw * 0.20, height: h * 0.10),
          bw * 0.10, body)
    sEllipse(c, CGPoint(x: feet.x, y: feet.y - h * 0.79), h * 0.155, h * 0.170, head)
    // Facing away: a dark nape and a collar line. Facing in: a soft lit plate. Never a face.
    if turn < 0.99 {
        sEllipse(c, CGPoint(x: feet.x, y: feet.y - h * 0.755), h * 0.125, h * 0.125,
                 oRGB("#000000", 0.26 * (1 - turn)))
        sLine(c, CGPoint(x: feet.x - bw * 0.30, y: feet.y - h * 0.585),
              CGPoint(x: feet.x + bw * 0.30, y: feet.y - h * 0.585), h * 0.022,
              oRGB("#000000", 0.22 * (1 - turn)))
    }
    if turn > 0.01 {
        sEllipse(c, CGPoint(x: feet.x - h * 0.028, y: feet.y - h * 0.815), h * 0.100, h * 0.098,
                 oRGB("#FFFFFF", 0.20 * turn))
        sRect(c, CGRect(x: feet.x - bw * 0.22, y: feet.y - h * 0.60, width: bw * 0.44,
                        height: h * 0.055), bw * 0.10, oRGB("#FFFFFF", 0.18 * turn))
    }
    c.restoreGState()
}

/// The app mark: rounded square, a globe, a meridian and two latitudes. It pairs with Apple's badge
/// at the bottom of the frame — it never replaces it.
private func pMarkB(_ c: CGContext, at p: CGPoint, size s: CGFloat) {
    let r = CGRect(x: p.x - s / 2, y: p.y - s / 2, width: s, height: s)
    pPanelB(c, r, s * 0.26, oRGB("#F0632E"), drop: 22)
    sRect(c, CGRect(x: r.minX, y: r.minY, width: s, height: s * 0.42), s * 0.26,
          oRGB("#FF8A45", 0.50))
    let rad = s * 0.30
    sEllipse(c, p, rad, rad, oRGB("#FFF6EC"))
    c.saveGState()
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rad, y: CH - p.y - rad, width: rad * 2,
                                       height: rad * 2), transform: nil))
    c.clip()
    let g = oRGB("#E0562A", 0.90)
    sLine(c, CGPoint(x: p.x - rad, y: p.y), CGPoint(x: p.x + rad, y: p.y), s * 0.028, g)
    sLine(c, CGPoint(x: p.x - rad, y: p.y - rad * 0.55), CGPoint(x: p.x + rad, y: p.y - rad * 0.55),
          s * 0.024, g)
    sLine(c, CGPoint(x: p.x - rad, y: p.y + rad * 0.55), CGPoint(x: p.x + rad, y: p.y + rad * 0.55),
          s * 0.024, g)
    c.setStrokeColor(g); c.setLineWidth(s * 0.026)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rad * 0.46, y: CH - p.y - rad, width: rad * 0.92,
                                       height: rad * 2), transform: nil))
    c.strokePath()
    c.restoreGState()
}

/// A light sweep across the glass, clipped to the phone body including its turn squash.
private func pSweepB(_ c: CGContext, centre: CGPoint, width w: CGFloat, height dh: CGFloat,
                     squash: CGFloat, _ t: CGFloat) {
    guard t > 0.001, t < 1 else { return }
    c.saveGState()
    c.translateBy(x: centre.x, y: CH - centre.y)
    c.scaleBy(x: max(0.05, squash), y: 1)
    c.addPath(CGPath(roundedRect: CGRect(x: -w / 2, y: -dh / 2, width: w, height: dh),
                     cornerWidth: w * 0.125, cornerHeight: w * 0.125, transform: nil))
    c.clip()
    c.rotate(by: -0.44)
    let travel = w * 2.8
    let bx = -travel / 2 - 240 + travel * t
    c.clip(to: CGRect(x: bx, y: -dh, width: 240, height: dh * 2))
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp,
                          colors: [oRGB("#FFFFFF", 0), oRGB("#FFFFFF", 0.46),
                                   oRGB("#FFFFFF", 0)] as CFArray, locations: [0, 0.5, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: bx, y: 0), end: CGPoint(x: bx + 240, y: 0),
                             options: [])
    }
    c.restoreGState()
}

// MARK: - 06 ninety-seconds

func adNinetySeconds(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#B07013"), deep: aCol(r, "deep", "#7C4B08"), f: f)
    adHeadline(c, a8(r, "headline"), f: f)
    let ink = aCol(r, "ink", "#FFF6E6")
    let hot = oRGB("#FFD9A8")
    let done = f >= 138

    // Seconds left. It falls fast and then slows through the last ten, which is where the tension
    // in a countdown actually lives.
    var rem: CGFloat = 90
    if f >= 24 { rem = 90 * pow(1 - min(1, CGFloat(f - 24) / 114), 1.55) }
    if done { rem = 0 }
    let frac = rem / 90

    // The product is up by frame 24 — the phone is the thing being advertised, not the clock. The
    // whole hero is already part-way in on frame zero: a paid impression cannot afford a blank one.
    let rise = aBack(aq(f + 7, 0, 30), 1.4)
    let float = sin(CGFloat(f) * 0.055) * 4 * aEase(aq(f, 34, 20))
    device(c, assets.shot, centre: CGPoint(x: 764, y: 890 + float + (1 - rise) * 250), width: 388,
           rotation: (1 - rise) * 0.05, alpha: aEase(aq(f + 7, 0, 14)))

    let rc = CGPoint(x: 316, y: 786), rr: CGFloat = 186
    let fade = aEase(aq(f + 7, 0, 16))
    sEllipse(c, rc, rr + 32, rr + 32, oRGB("#000000", 0.26 * fade))
    let drawn = aEase(aq(f + 6, 0, 22))
    pArcB(c, rc, rr, .pi / 2, .pi / 2 - .pi * 2 * drawn, 32, oRGB("#FFFFFF", 0.16))
    pArcB(c, rc, rr, .pi / 2, .pi / 2 - .pi * 2 * min(frac, drawn), 32, done ? hot : ink)

    if !done {
        let n = max(0, Int(ceil(rem - 0.0001)))
        let grow = rem <= 10 ? 1 + (1 - rem / 10) * 0.22 : 1
        c.saveGState()
        c.setAlpha(fade)
        c.translateBy(x: rc.x, y: CH - rc.y); c.scaleBy(x: grow, y: grow)
        c.translateBy(x: -rc.x, y: -(CH - rc.y))
        pTextMidB(c, "\(n)", sFont(128, .heavy), ink, cx: rc.x, cy: rc.y - 18, width: 340)
        c.restoreGState()
        pTextMidB(c, "SECONDS", sFont(28, .bold), ink.copy(alpha: 0.62 * fade)!, cx: rc.x,
                  cy: rc.y + 82, width: 340, track: 6)
    } else {
        // Zero: the ring snaps to a tick and lets go of a burst.
        let t = aq(f, 138, 18)
        for i in 0..<12 {
            let a = CGFloat(i) * .pi / 6 + 0.13
            let r0 = rr + 26 + 96 * aEase(t), r1 = r0 + 54 * (1 - t)
            sLine(c, CGPoint(x: rc.x + cos(a) * r0, y: rc.y - sin(a) * r0),
                  CGPoint(x: rc.x + cos(a) * r1, y: rc.y - sin(a) * r1), 13,
                  hot.copy(alpha: 0.75 * (1 - t))!)
        }
        let d = aEase(aq(f, 138, 12))
        let a = CGPoint(x: rc.x - 74, y: rc.y + 6), b = CGPoint(x: rc.x - 20, y: rc.y + 60)
        let e = CGPoint(x: rc.x + 82, y: rc.y - 62)
        let k1 = min(1, d * 2.2)
        sLine(c, a, CGPoint(x: a.x + (b.x - a.x) * k1, y: a.y + (b.y - a.y) * k1), 30, hot)
        if d > 0.45 {
            let k = (d - 0.45) / 0.55
            sLine(c, b, CGPoint(x: b.x + (e.x - b.x) * k, y: b.y + (e.y - b.y) * k), 30, hot)
        }
        pPulseB(c, at: rc, aq(f, 140, 26), from: rr, to: rr + 150, hot.copy(alpha: 0.6)!, width: 16)
        pConfettiB(c, at: rc, aq(f, 144, 42), n: 26, [hot, ink, oRGB("#F0632E"), oRGB("#FFB35C")])
    }

    // Six step pips and the bar under them, filling in step with the arc.
    let filled = 1 - frac
    c.saveGState(); c.setAlpha(fade)
    for i in 0..<6 {
        let lit = min(1, max(0, filled * 6 - CGFloat(i)))
        sEllipse(c, CGPoint(x: 316 - 137 + CGFloat(i) * 55, y: 1002), 12, 12,
                 pMixB(oRGB("#3A2405"), hot, lit).copy(alpha: 0.45 + lit * 0.55)!)
    }
    sRect(c, CGRect(x: 146, y: 1048, width: 340, height: 34), 17, oRGB("#000000", 0.32))
    sRect(c, CGRect(x: 146, y: 1048, width: max(34, 340 * filled), height: 34), 17, hot)
    pTextMidB(c, done ? "LESSON COMPLETE" : "LESSON PROGRESS", sFont(26, .bold),
              done ? hot : ink.copy(alpha: 0.60)!, cx: 316, cy: 1132, width: 440, track: 5)
    c.restoreGState()

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

// MARK: - 07 say-it-right

func adSayItRight(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#2A211C"), deep: aCol(r, "deep", "#140F0C"), f: f)
    adHeadline(c, a8(r, "headline"), f: f)
    let ink = aCol(r, "ink", "#F6EFE7")
    let hot = oRGB("#FFD9A8")

    // The word owns the whole frame until the phone needs the room, then the column slides left to
    // make it. Nothing about a paid impression can afford half an empty frame for three seconds.
    let shift = aIO(aq(f, 96, 34))
    let cx = 540 - 209 * shift
    let card = CGRect(x: cx - 280, y: 505, width: 560, height: 292)

    // The native script writes itself in behind a moving clip.
    let native = a8(r, "native")
    let nf = aFit(native, .heavy, width: 470, maxH: 156, from: 140, to: 62)
    let nh = aHgt(native, nf, width: 470)
    let nTop: CGFloat = 614
    let inn = aEase(aq(f + 6, 0, 16))
    let rev = aEase(aq(f + 3, 1, 47))
    c.saveGState()
    c.setAlpha(inn)
    c.translateBy(x: 0, y: (1 - inn) * -36)
    pPanelB(c, card, 42, oRGB("#FFFFFF", 0.13), drop: 32)
    sRect(c, CGRect(x: card.minX, y: card.minY, width: card.width, height: 7), 4,
          oRGB("#FFFFFF", 0.18))
    sGlyph(c, a8(r, "flag"), at: CGPoint(x: card.minX + 64, y: card.minY + 56), size: 50,
           alpha: inn)
    c.saveGState()
    c.clip(to: CGRect(x: card.minX + 26, y: CH - (nTop + nh + 30),
                      width: (card.width - 52) * rev, height: nh + 60))
    sText(c, native, nf, ink, cx: cx, top: nTop, width: 490)
    c.restoreGState()
    if rev > 0.002 && rev < 0.998 {
        sRect(c, CGRect(x: card.minX + 26 + (card.width - 52) * rev - 5, y: nTop - 14,
                        width: 10, height: nh + 28), 5, hot)
    }
    c.restoreGState()

    let mid = CGPoint(x: cx, y: nTop + nh / 2)
    pPulseB(c, at: mid, aq(f, 46, 30), from: 160, to: 440, hot.copy(alpha: 0.55)!, width: 15)
    pPulseB(c, at: mid, aq(f, 54, 30), from: 160, to: 410, hot.copy(alpha: 0.32)!, width: 11)

    // Romanisation snaps in on its own pill.
    let rp = aq(f, 66, 22)
    if rp > 0 {
        let sc = aBack(rp, 2.0)
        c.saveGState()
        c.setAlpha(min(1, rp * 3))
        c.translateBy(x: cx, y: CH - 893); c.scaleBy(x: sc, y: sc)
        c.translateBy(x: -cx, y: -(CH - 893))
        pPanelB(c, CGRect(x: cx - 246, y: 840, width: 492, height: 106), 53,
                hot.copy(alpha: 0.16)!, drop: 22)
        pTextMidB(c, a8(r, "roman"), sFont(56, .heavy), hot, cx: cx, cy: 893, width: 492)
        c.restoreGState()
        pPulseB(c, at: CGPoint(x: cx, y: 893), aq(f, 68, 24), from: 220, to: 350,
                hot.copy(alpha: 0.35)!, width: 10)
    }

    // Then the meaning, under it.
    let gp = aEase(aq(f, 90, 24))
    if gp > 0 {
        let gloss = a8(r, "gloss")
        let gf = aFit(gloss, .semibold, width: 486, maxH: 112, from: 38, to: 26, gapRatio: 0.18)
        c.saveGState(); c.setAlpha(gp)
        c.translateBy(x: 0, y: (1 - gp) * -20)
        pTextMidB(c, gloss, gf, ink.copy(alpha: 0.84)!, cx: cx, cy: 1020, width: 500)
        c.restoreGState()
    }

    // The speaker anchors the column and never quite goes still.
    let sIn = aEase(aq(f + 4, 6, 20))
    let live = max(max(aPulse(aq(f, 46, 22)), aPulse(aq(f, 66, 20))),
                   max(aPulse(aq(f, 92, 20)), 0.16 + 0.13 * sin(CGFloat(f) * 0.15)))
    c.saveGState(); c.setAlpha(sIn)
    pSpeakerB(c, at: CGPoint(x: cx, y: 962 + 228 * aIO(aq(f, 54, 24))),
              size: 156 * (0.7 + sIn * 0.3),
              ink: ink.copy(alpha: 0.52)!, live: live)
    c.restoreGState()

    // The learn screen rises into the room the column just made, and holds to the last frame.
    let up = aBack(aq(f, 104, 32), 1.5)
    let float = sin(CGFloat(f) * 0.055) * 4 * aEase(aq(f, 140, 20))
    device(c, assets.shot, centre: CGPoint(x: 832, y: 900 + float + (1 - up) * 290), width: 346,
           rotation: (1 - up) * -0.07, alpha: aEase(aq(f, 104, 14)))

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

// MARK: - 08 stamp-collect

func adStampCollect(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#C0512B"), deep: aCol(r, "deep", "#8E3417"), f: f)
    adHeadline(c, a8(r, "headline"), f: f)
    let ink = aCol(r, "ink", "#FFF3EA")
    let flags = (r["flags"] as? [String]) ?? ["🇯🇵", "🇮🇹", "🇬🇭", "🇧🇷", "🇳🇴", "🇹🇭"]
    let spots: [CGPoint] = [CGPoint(x: 250, y: 705), CGPoint(x: 843, y: 695),
                            CGPoint(x: 338, y: 945), CGPoint(x: 748, y: 935),
                            CGPoint(x: 245, y: 1165), CGPoint(x: 850, y: 1160)]

    // As the phone arrives the spread eases back a little, so both objects read.
    let back = aEase(aq(f, 92, 32))
    let sc = 1 - back * 0.12
    c.saveGState()
    c.translateBy(x: 540, y: CH - 920); c.scaleBy(x: sc, y: sc)
    c.translateBy(x: -540, y: -(CH - 920))
    c.setAlpha(1 - back * 0.14)

    // The spread opens: the left page is already there, the right one swings out from the fold.
    let lw = 450 * min(1, aBack(aq(f + 6, 0, 20), 1.5))
    let rw = 450 * aEase(aq(f + 4, 2, 22))
    pPanelB(c, CGRect(x: 540 - lw, y: 555, width: lw, height: 730), 22, oRGB("#F2E6D2"), drop: 40)
    pPanelB(c, CGRect(x: 540, y: 555, width: rw, height: 730), 22, oRGB("#EADDC6"), drop: 40)
    if rw > 4 {
        c.saveGState()
        c.clip(to: CGRect(x: 540, y: CH - 1285, width: rw, height: 730))
        sRect(c, CGRect(x: 540, y: 555, width: 52, height: 730), 0, oRGB("#000000", 0.10))
        c.restoreGState()
    }
    if lw > 4 { sLine(c, CGPoint(x: 540, y: 562), CGPoint(x: 540, y: 1278), 5,
                      oRGB("#000000", 0.20)) }

    if lw > 440 {
        let ia = oRGB("#8E3417", 0.20)
        for i in 0..<11 {
            let y = 642 + CGFloat(i) * 60
            sLine(c, CGPoint(x: 130, y: y), CGPoint(x: 500, y: y), 4, ia)
            if rw > 440 { sLine(c, CGPoint(x: 580, y: y), CGPoint(x: 950, y: y), 4, ia) }
        }
        pTextMidB(c, "ENTRIES", sFont(24, .bold), oRGB("#8E3417", 0.45), cx: 315, cy: 598,
                  width: 380, track: 5)
        if rw > 440 {
            pTextMidB(c, "VISAS", sFont(24, .bold), oRGB("#8E3417", 0.45), cx: 765, cy: 598,
                      width: 380, track: 5)
        }
    }

    // Six stamps thud down between 0.8s and 3.4s, each rocking as it lands.
    var landed = 0
    for i in 0..<6 {
        let t = aq(f, 24 + i * 13, 13)
        if t > 0.5 { landed += 1 }
        pStampB(c, at: spots[i], rad: 78, flag: flags[i % flags.count],
                tilt: (sRnd(i * 11) - 0.5) * 0.48, ink: oRGB("#8E3417", 0.82), land: t)
        pPulseB(c, at: spots[i], t, from: 76, to: 172, oRGB("#8E3417", 0.42), width: 11)
    }
    c.restoreGState()

    pChipB(c, "\(landed) OF 200 STAMPED", centre: CGPoint(x: 540, y: 498), size: 28,
           fill: oRGB("#000000", 0.44), ink: ink)

    // The profile screen rises over the spread and holds for the last two seconds. It clears the
    // call to action before the call to action arrives, so the two never overlap.
    let up = aBack(aq(f, 96, 34), 1.4)
    let float = sin(CGFloat(f) * 0.055) * 4 * aEase(aq(f, 132, 20))
    if up > 0.02 {
        sEllipse(c, CGPoint(x: 540, y: 1324), 214 * up, 30 * up, oRGB("#000000", 0.28))
    }
    device(c, assets.shot, centre: CGPoint(x: 540, y: 950 + float + (1 - up) * 400), width: 360,
           alpha: aEase(aq(f, 96, 12)))
    pPulseB(c, at: CGPoint(x: 540, y: 950), aq(f, 128, 34), from: 220, to: 480,
            oRGB("#FFD9A8", 0.42), width: 14)

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

// MARK: - 09 room-warms

func adRoomWarms(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#2F4A6B"), deep: aCol(r, "deep", "#1A2B41"), f: f)
    adHeadline(c, a8(r, "headline"), f: f)
    let cool = oRGB("#6E8095")
    let warms = [oRGB("#E8A33D"), oRGB("#E0663F"), oRGB("#D9A441"), oRGB("#C9612F"),
                 oRGB("#EFC05A"), oRGB("#E1804A")]
    let centre = CGPoint(x: 540, y: 1010)

    // The floor the ring stands on, warming outward from the middle.
    let floorIn = aEase(aq(f + 6, 0, 14))
    let glow = aEase(aq(f, 72, 74))
    sEllipse(c, centre, 470 * floorIn, 176 * floorIn, oRGB("#000000", 0.22))
    if glow > 0 {
        sEllipse(c, centre, 460 * glow, 168 * glow, oRGB("#E8A33D", 0.16))
        sEllipse(c, centre, 300 * glow, 108 * glow, oRGB("#FFD9A8", 0.14))
    }

    // Twelve figures on an ellipse, back to front. All of them behind the phone, so the product is
    // never covered by the crowd it is meant to be impressing.
    var ring: [(Int, CGPoint, CGFloat)] = []
    for i in 0..<12 {
        let a = -.pi / 2 + CGFloat(i) * .pi * 2 / 12
        ring.append((i, CGPoint(x: centre.x + cos(a) * 432, y: centre.y + sin(a) * 158),
                     0.74 + (sin(a) + 1) / 2 * 0.34))
    }
    ring.sort { $0.1.y < $1.1.y }
    for (i, p, depth) in ring {
        let pop = aBack(aq(f + 6, i * 2, 15), 1.9)
        guard pop > 0.001 else { continue }
        let warm = aEase(aq(f, 70 + i * 5, 22))
        let lean = (p.x < centre.x ? 0.055 : -0.055) * warm
        pFigureB(c, feet: CGPoint(x: p.x, y: p.y + (1 - pop) * 44), h: 252 * depth * min(1, pop),
                 body: pMixB(cool, warms[i % warms.count], warm),
                 head: pMixB(aShade(cool, 1.12), aTint(warms[i % warms.count], 0.28), warm),
                 turn: warm, lean: lean)
    }

    // The phone in the middle, up by 2.3s and held for the remaining four seconds.
    let up = aBack(aq(f, 32, 34), 1.4)
    let float = sin(CGFloat(f) * 0.055) * 4 * aEase(aq(f, 70, 20))
    if up > 0.02 {
        sEllipse(c, CGPoint(x: 540, y: 1296), 206 * up, 30 * up, oRGB("#000000", 0.22))
    }
    device(c, assets.shot, centre: CGPoint(x: 540, y: 895 + float + (1 - up) * 340), width: 372,
           alpha: aEase(aq(f, 32, 14)))
    pPulseB(c, at: CGPoint(x: 540, y: 895), aq(f, 64, 34), from: 212, to: 480,
            oRGB("#FFD9A8", 0.40), width: 14)
    pPulseB(c, at: CGPoint(x: 540, y: 895), aq(f, 134, 42), from: 212, to: 510,
            oRGB("#FFD9A8", 0.28), width: 12)

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

// MARK: - 10 hero-turn

func adHeroTurn(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#2A211C"), deep: aCol(r, "deep", "#140F0C"), f: f)
    adHeadline(c, a8(r, "headline"), f: f)
    let ink = aCol(r, "ink", "#F6EFE7")
    let hot = oRGB("#FFD9A8")
    let flags = (r["flags"] as? [String]) ?? []
    let screens = assets.screens.isEmpty ? [assets.shot].compactMap { $0 } : assets.screens

    let cy: CGFloat = 930, pw: CGFloat = 400, crop: CGFloat = 0.08
    let dh = (pw * 0.938 * 1347 / 620) * (1 - crop) + pw * 0.062

    // Five half-turns, eased in and out, landing square on at frame 156. The screen changes at the
    // extreme of each turn, where the glass is most foreshortened and the cut is invisible.
    let theta = .pi * 5 * aIO(aq(f, 4, 152))
    let turn = sin(theta)
    let squash = 1 - abs(turn) * 0.26
    let idx = min(max(0, Int(floor((theta + .pi / 2) / .pi))), max(0, screens.count - 1))

    // A slow breathing halo in three falls, so the ground behind the product is never quite still
    // and the glow has no hard edge to it.
    let breathe = 0.5 + 0.5 * sin(CGFloat(f) * 0.045)
    for k in 0..<3 {
        let g = 1 + CGFloat(k) * 0.22
        sEllipse(c, CGPoint(x: 540, y: cy - 30), (300 + 26 * breathe) * g,
                 (376 + 30 * breathe) * g, oRGB("#F0632E", 0.030))
    }

    // Flags orbit behind on an ellipse. All of them behind, so nothing ever crosses the glass.
    let spin = CGFloat(f) * 0.019
    let fadeIn = aEase(aq(f + 8, 6, 26))
    if !flags.isEmpty {
        var orbit: [(Int, CGFloat, CGPoint, CGFloat)] = []
        for i in 0..<flags.count {
            let a = spin + CGFloat(i) * .pi * 2 / CGFloat(flags.count)
            orbit.append((i, sin(a),
                          CGPoint(x: 540 + cos(a) * 412, y: cy - 70 + sin(a) * 152),
                          0.62 + (sin(a) + 1) / 2 * 0.46))
        }
        orbit.sort { $0.1 < $1.1 }
        for (i, _, p, depth) in orbit {
            sEllipse(c, CGPoint(x: p.x, y: p.y + 26 * depth), 30 * depth, 10 * depth,
                     oRGB("#000000", 0.28 * fadeIn))
            sGlyph(c, flags[i % flags.count], at: p, size: 72 * depth,
                   alpha: fadeIn * (0.34 + depth * 0.62), rot: sin(spin + CGFloat(i)) * 0.09)
        }
    }

    // The product film itself.
    let up = aBack(aq(f + 7, 0, 32), 1.35)
    let pc = CGPoint(x: 540, y: cy + (1 - up) * 300)
    sEllipse(c, CGPoint(x: 540, y: cy + dh / 2 + 24), 196 * squash * up, 26 * up,
             oRGB("#000000", 0.34))
    device(c, screens.isEmpty ? assets.shot : screens[idx], centre: pc, width: pw, turn: turn,
           alpha: aEase(aq(f + 7, 0, 14)), cropTop: crop)
    // Turned glass takes less light. It also covers the frame on which the screen changes.
    if abs(turn) > 0.02 {
        c.saveGState()
        c.translateBy(x: pc.x, y: CH - pc.y); c.scaleBy(x: squash, y: 1)
        c.setFillColor(oRGB("#000000", turn * turn * 0.46 * aEase(aq(f + 7, 0, 14))))
        c.addPath(CGPath(roundedRect: CGRect(x: -pw / 2, y: -dh / 2, width: pw, height: dh),
                         cornerWidth: pw * 0.125, cornerHeight: pw * 0.125, transform: nil))
        c.fillPath()
        c.restoreGState()
    }
    pSweepB(c, centre: pc, width: pw, height: dh, squash: squash, aq(f, 108, 26))

    // The wordmark lands above it, Apple's badge below it, confetti between the two.
    let wp = aBack(aq(f, 130, 24), 2.0)
    if wp > 0.001 {
        let mf = sFont(44, .heavy)
        let tw = aWid("ETIQO", mf, track: 10)
        let total = 68 + 22 + tw
        c.saveGState()
        c.setAlpha(min(1, aq(f, 130, 10)))
        c.translateBy(x: 540, y: CH - 492); c.scaleBy(x: wp, y: wp)
        c.translateBy(x: -540, y: -(CH - 492))
        pMarkB(c, at: CGPoint(x: 540 - total / 2 + 34, y: 492), size: 68)
        pTextMidB(c, "ETIQO", mf, ink, cx: 540 - total / 2 + 90 + tw / 2 + 5, cy: 492,
                  width: tw + 60, track: 10)
        c.restoreGState()
    }
    pConfettiB(c, at: CGPoint(x: 540, y: 620), aq(f, 150, 60), n: 30,
               [hot, ink, oRGB("#F0632E"), oRGB("#7FC3E8"), oRGB("#E8A33D")], spread: 2.1)

    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}

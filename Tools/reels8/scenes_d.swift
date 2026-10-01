// Set 8, batch D: scenes 32-37.
//
//   32 Hong Kong      fish-hull     a fish whose silhouette becomes a capsizing hull when turned
//   33 Vatican City   slat-gate     a doorway that closes on whatever gap your clothing leaves
//   34 Seychelles     held-frame    every moving thing pinned mid-cycle until one greeting lands
//   35 Dominica       island-split  one shape torn in two whose halves walk apart and stop matching
//   36 Saudi Arabia   shore-post    two signs on two shores, each facing its own people
//   37 Guinea         fold-room     flat paving hinging up into a room around a heart
//
// Every local helper is suffixed D so it cannot collide with another batch. The context is y-UP
// and every shared helper takes y-DOWN, so any raw CGContext call in this file converts with CH - y.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Shared local helpers

/// Rotate / scale about a y-DOWN anchor while everything inside stays in absolute y-DOWN space.
/// A positive angle reads as counter-clockwise on screen.
private func pXformD(_ c: CGContext, _ p: CGPoint, rot: CGFloat = 0, sx: CGFloat = 1,
                     sy: CGFloat = 1, _ body: () -> Void) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y)
    c.rotate(by: rot); c.scaleBy(x: sx, y: sy)
    c.translateBy(x: -p.x, y: -(CH - p.y))
    body()
    c.restoreGState()
}

private func pMixD(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let u = min(1, max(0, t))
    guard let ca = a.components, let cb = b.components, ca.count >= 3, cb.count >= 3 else { return a }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * u, green: ca[1] + (cb[1] - ca[1]) * u,
                   blue: ca[2] + (cb[2] - ca[2]) * u, alpha: a.alpha)
}

/// A polyline in y-DOWN coordinates, round capped like everything else in this set.
private func pStrokeD(_ c: CGContext, _ pts: [CGPoint], _ w: CGFloat, _ col: CGColor) {
    guard pts.count > 1 else { return }
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round); c.setLineJoin(.round)
    c.move(to: CGPoint(x: pts[0].x, y: CH - pts[0].y))
    for p in pts.dropFirst() { c.addLine(to: CGPoint(x: p.x, y: CH - p.y)) }
    c.strokePath(); c.restoreGState()
}

private func pRingD(_ c: CGContext, _ p: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ w: CGFloat,
                    _ col: CGColor) {
    guard rx > 0.6, ry > 0.6 else { return }
    c.saveGState(); c.setStrokeColor(col); c.setLineWidth(w)
    c.addEllipse(in: CGRect(x: p.x - rx, y: CH - p.y - ry, width: rx * 2, height: ry * 2))
    c.strokePath(); c.restoreGState()
}

private func pRectStrokeD(_ c: CGContext, _ r: CGRect, _ rad: CGFloat, _ w: CGFloat, _ col: CGColor) {
    guard r.width > 1, r.height > 1 else { return }
    c.saveGState(); c.setStrokeColor(col); c.setLineWidth(w); c.setLineJoin(.round)
    c.addPath(CGPath(roundedRect: CGRect(x: r.minX, y: CH - r.maxY, width: r.width, height: r.height),
                     cornerWidth: rad, cornerHeight: rad, transform: nil))
    c.strokePath(); c.restoreGState()
}

private func pDashD(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor,
                    on: CGFloat = 22, off: CGFloat = 18, phase: CGFloat = 0) {
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.butt)
    c.setLineDash(phase: phase, lengths: [on, off])
    c.move(to: CGPoint(x: a.x, y: CH - a.y)); c.addLine(to: CGPoint(x: b.x, y: CH - b.y))
    c.strokePath(); c.restoreGState()
}

/// Clip to a y-DOWN rect. Callers balance this with their own save/restore.
private func pClipD(_ c: CGContext, _ r: CGRect) {
    c.clip(to: CGRect(x: r.minX, y: CH - r.maxY, width: r.width, height: r.height))
}

/// A rounded label chip, centred on a y-DOWN point.
private func pChipD(_ c: CGContext, _ s: String, centre: CGPoint, size: CGFloat, fill: CGColor,
                    ink: CGColor, scale: CGFloat = 1, pad: CGFloat = 30, alpha: CGFloat = 1) {
    guard !s.isEmpty, scale > 0.02, alpha > 0.01 else { return }
    let fo = sFont(size, .bold)
    let w = wid(s, fo) + pad * 2, h = size * 1.86
    c.saveGState(); c.setAlpha(alpha)
    pXformD(c, centre, sx: scale, sy: scale) {
        sRect(c, CGRect(x: centre.x - w / 2, y: centre.y - h / 2, width: w, height: h), h / 2, fill)
        sText(c, s, fo, ink, cx: centre.x, top: centre.y - size * 0.68, width: w + 60)
    }
    c.restoreGState()
}

private func pQuadD(_ a: CGPoint, _ k: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
    let u = 1 - t
    return CGPoint(x: u * u * a.x + 2 * u * t * k.x + t * t * b.x,
                   y: u * u * a.y + 2 * u * t * k.y + t * t * b.y)
}

private func pLerpD(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

private func pLerpPtD(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
    CGPoint(x: pLerpD(a.x, b.x, t), y: pLerpD(a.y, b.y, t))
}

// MARK: - 32 · Hong Kong · fish-hull
//
// One object, two readings. The fish rolls about its own long axis and its outline becomes a
// sampan hull; the platter floods blue underneath it. The roll is caught, the blue drains and the
// correct move — lift the spine, eat what is underneath — is drawn instead.

private func pPlatterD(_ c: CGContext, _ o: CGPoint, _ rx: CGFloat, _ ry: CGFloat,
                       rim: CGColor, face: CGColor) {
    sEllipse(c, CGPoint(x: o.x + 8, y: o.y + 30), rx * 0.97, ry * 0.94, oRGB("#000000", 0.28))
    sEllipse(c, o, rx, ry, rim)
    sEllipse(c, o, rx - 30, ry - 24, face)
    sEllipse(c, CGPoint(x: o.x - rx * 0.3, y: o.y - ry * 0.34), rx * 0.3, ry * 0.16,
             oRGB("#FFFFFF", 0.16))
}

/// The belly line of the fish, reused verbatim by the hull so the silhouette really does match.
private func pBellyD(_ o: CGPoint, _ nx: CGFloat, _ tx: CGFloat, _ hh: CGFloat) -> [CGPoint] {
    var out: [CGPoint] = []
    for i in stride(from: 22, through: 0, by: -1) {
        let t = CGFloat(i) / 22
        out.append(CGPoint(x: nx + t * (tx - nx), y: o.y + sin(t * .pi) * hh * 0.86))
    }
    return out
}

private func pFishD(_ c: CGContext, _ o: CGPoint, _ len: CGFloat, pale: CGColor, shade: CGColor,
                    ink: CGColor, herb: CGColor) {
    let half = len / 2, hh = len * 0.16
    let nx = o.x - half, tx = o.x + half * 0.58
    sPoly(c, [CGPoint(x: tx - 8, y: o.y - hh * 0.5), CGPoint(x: o.x + half, y: o.y - hh * 1.02),
              CGPoint(x: o.x + half * 0.86, y: o.y), CGPoint(x: o.x + half, y: o.y + hh * 1.02),
              CGPoint(x: tx - 8, y: o.y + hh * 0.5)], shade)
    sPoly(c, [CGPoint(x: o.x - half * 0.22, y: o.y - hh * 0.86),
              CGPoint(x: o.x + half * 0.02, y: o.y - hh * 1.42),
              CGPoint(x: o.x + half * 0.26, y: o.y - hh * 0.72)], shade)
    var body: [CGPoint] = []
    for i in 0...22 {
        let t = CGFloat(i) / 22
        body.append(CGPoint(x: nx + t * (tx - nx), y: o.y - sin(t * .pi) * hh * (1 - 0.18 * t)))
    }
    body += pBellyD(o, nx, tx, hh)
    sPoly(c, body, pale)
    sPoly(c, [CGPoint(x: o.x - half * 0.1, y: o.y + hh * 0.5),
              CGPoint(x: o.x + half * 0.16, y: o.y + hh * 1.42),
              CGPoint(x: o.x + half * 0.3, y: o.y + hh * 0.42)], shade)
    // scoring cuts and a scatter of scallion, the only green in the shot
    for k in 0..<3 {
        let x = o.x - half * 0.34 + CGFloat(k) * half * 0.3
        pStrokeD(c, [CGPoint(x: x, y: o.y - hh * 0.52), CGPoint(x: x + 22, y: o.y + hh * 0.34)],
                 7, shade)
    }
    for k in 0..<5 {
        let x = o.x - half * 0.5 + CGFloat(k) * half * 0.24
        let y = o.y - hh * 0.34 + sRnd(k * 9) * hh * 0.7
        pStrokeD(c, [CGPoint(x: x - 26, y: y + 6), CGPoint(x: x + 26, y: y - 6)], 9, herb)
    }
    let gill = [CGPoint(x: nx + len * 0.15, y: o.y - hh * 0.82), CGPoint(x: nx + len * 0.2, y: o.y),
                CGPoint(x: nx + len * 0.15, y: o.y + hh * 0.7)]
    pStrokeD(c, gill, 7, shade)
    sEllipse(c, CGPoint(x: nx + len * 0.07, y: o.y - hh * 0.3), 17, 17, oRGB("#FFFDF7"))
    sEllipse(c, CGPoint(x: nx + len * 0.07, y: o.y - hh * 0.3), 8, 8, ink)
}

private func pSampanD(_ c: CGContext, _ o: CGPoint, _ len: CGFloat, hull: CGColor, dark: CGColor,
                      awning: CGColor, grow: CGFloat) {
    let half = len / 2, hh = len * 0.16
    let nx = o.x - half, tx = o.x + half * 0.58
    // the stern rises exactly where the tail was, so the outline reads as the same shape
    sPoly(c, [CGPoint(x: tx - 86, y: o.y - hh * 0.66), CGPoint(x: o.x + half, y: o.y - hh * 1.02),
              CGPoint(x: o.x + half * 0.86, y: o.y + hh * 0.08),
              CGPoint(x: tx - 86, y: o.y + hh * 0.24)], dark)
    var body: [CGPoint] = [CGPoint(x: nx, y: o.y - hh * 0.2),
                           CGPoint(x: o.x - half * 0.45, y: o.y - hh * 0.66),
                           CGPoint(x: tx, y: o.y - hh * 0.78)]
    body += pBellyD(o, nx, tx, hh)
    sPoly(c, body, hull)
    pStrokeD(c, [CGPoint(x: nx + 4, y: o.y - hh * 0.22), CGPoint(x: o.x - half * 0.45, y: o.y - hh * 0.7),
                 CGPoint(x: tx, y: o.y - hh * 0.82)], 16, dark)
    for k in 0..<5 {
        let x = o.x - half * 0.5 + CGFloat(k) * half * 0.28
        pStrokeD(c, [CGPoint(x: x, y: o.y - hh * 0.4), CGPoint(x: x, y: o.y + hh * 0.7)], 7,
                 aShade(hull, 0.84))
    }
    guard grow > 0.02 else { return }
    let mx = o.x - half * 0.04, deck = o.y - hh * 0.72
    // one solid canopy, because a sampan is read by its awning before anything else
    let aw = half * 0.46, rise = 128 * grow
    var dome: [CGPoint] = [CGPoint(x: mx - aw, y: deck + 6)]
    for i in 0...20 {
        let t = CGFloat(i) / 20 * CGFloat.pi
        dome.append(CGPoint(x: mx - cos(t) * aw, y: deck + 6 - sin(t) * rise))
    }
    sPoly(c, dome, awning)
    for k in 1..<4 {
        let t = CGFloat(k) / 4 * CGFloat.pi
        pStrokeD(c, [CGPoint(x: mx - cos(t) * aw * 0.98, y: deck + 4 - sin(t) * rise * 0.98),
                     CGPoint(x: mx - cos(t) * aw * 0.72, y: deck + 4 - sin(t) * rise * 0.5)],
                 7, aShade(awning, 0.78))
    }
    pStrokeD(c, [CGPoint(x: mx - aw - 6, y: deck + 10), CGPoint(x: mx + aw + 6, y: deck + 10)],
             13, dark)
    // a short mast at the stern with a pennant
    let mstX = o.x + half * 0.44
    pStrokeD(c, [CGPoint(x: mstX, y: deck + hh * 0.4),
                 CGPoint(x: mstX, y: deck - 150 * grow)], 14, dark)
    sPoly(c, [CGPoint(x: mstX, y: deck - 150 * grow), CGPoint(x: mstX - 78 * grow, y: deck - 118 * grow),
              CGPoint(x: mstX, y: deck - 86 * grow)], awning)
}

/// A bowl seen from just above: a rounded body, an elliptical mouth and whatever is in it.
private func pBowlD(_ c: CGContext, at p: CGPoint, w: CGFloat, body: CGColor, rimC: CGColor,
                    fill: CGColor? = nil) {
    sEllipse(c, CGPoint(x: p.x, y: p.y + w * 0.2), w * 0.5, w * 0.44, body)
    sRect(c, CGRect(x: p.x - w * 0.17, y: p.y + w * 0.52, width: w * 0.34, height: w * 0.14), 6,
          aShade(body, 0.82))
    sEllipse(c, p, w * 0.5, w * 0.17, rimC)
    sEllipse(c, p, w * 0.42, w * 0.13, aShade(rimC, 0.9))
    if let fill { sEllipse(c, CGPoint(x: p.x, y: p.y + 2), w * 0.38, w * 0.11, fill) }
}

/// A paper lantern on a cord, swinging from the ceiling. Two of these keep the upper band alive.
private func pLanternD(_ c: CGContext, at p: CGPoint, s: CGFloat, top: CGFloat, body: CGColor,
                       trim: CGColor, sway: CGFloat) {
    pXformD(c, CGPoint(x: p.x, y: top), rot: sway) {
        pStrokeD(c, [CGPoint(x: p.x, y: top), CGPoint(x: p.x, y: p.y - s * 1.14)], 6, trim)
        sEllipse(c, p, s, s * 1.14, body)
        for k in 0..<3 {
            let x = p.x - s * 0.44 + CGFloat(k) * s * 0.44
            pStrokeD(c, [CGPoint(x: x, y: p.y - s * 0.95), CGPoint(x: x, y: p.y + s * 0.95)], 5,
                     aShade(body, 0.84))
        }
        sRect(c, CGRect(x: p.x - s * 0.52, y: p.y - s * 1.24, width: s * 1.04, height: s * 0.3), 8, trim)
        sRect(c, CGRect(x: p.x - s * 0.52, y: p.y + s * 0.94, width: s * 1.04, height: s * 0.3), 8, trim)
        for k in 0..<4 {
            let x = p.x - s * 0.33 + CGFloat(k) * s * 0.22
            pStrokeD(c, [CGPoint(x: x, y: p.y + s * 1.26), CGPoint(x: x, y: p.y + s * 1.78)], 5, trim)
        }
    }
}

private func pSpineD(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, bow: CGFloat, col: CGColor,
                     rib: CGColor) {
    var pts: [CGPoint] = []
    let k = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 - bow)
    for i in 0...18 { pts.append(pQuadD(a, k, b, CGFloat(i) / 18)) }
    pStrokeD(c, pts, 12, col)
    for i in stride(from: 2, to: 17, by: 2) {
        let p = pts[i], n = pts[i + 1]
        let dx = n.x - p.x, dy = n.y - p.y
        let l = max(1, sqrt(dx * dx + dy * dy))
        pStrokeD(c, [CGPoint(x: p.x - dy / l * 17, y: p.y + dx / l * 17),
                     CGPoint(x: p.x + dy / l * 17, y: p.y - dx / l * 17)], 7, rib)
    }
}

func sceneFishHull(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3F1214"), accent = c8(r, "accent", "#F63137")
    ground(c, deep: deep, accent: accent, f: f, pattern: .waves)
    headline(c, s8(r, "headline"), f: f)

    let o = CGPoint(x: 540, y: 1086), rx: CGFloat = 432, ry: CGFloat = 124
    let L: CGFloat = 800
    let pale = oRGB("#F6ECDC"), shade = oRGB("#C9AE8B"), ink = oRGB("#2A1108")
    let herb = oRGB("#3FA65C"), blue = oRGB("#123C63"), foam = oRGB("#4E9AC6")
    let wood = oRGB("#4C1F11"), cloth = oRGB("#D8B37A"), china = oRGB("#FBF3E7")

    // two lanterns on cords keep the band under the headline alive and put the table in a room
    for (lx, ls, ph) in [(CGFloat(148), CGFloat(84), CGFloat(0)), (CGFloat(936), CGFloat(78), CGFloat(2.1))] {
        pLanternD(c, at: CGPoint(x: lx, y: 596), s: ls, top: 436, body: accent,
                  trim: oRGB("#E8B93A"), sway: sin(CGFloat(f) * 0.05 + ph) * 0.055)
    }

    // the table: dark wood under a round cloth, so the platter sits on a surface rather than in air
    sEllipse(c, CGPoint(x: 540, y: 1096), 790, 316, wood)
    sRect(c, CGRect(x: 0, y: 1096, width: CW, height: 500), 0, wood)
    sEllipse(c, CGPoint(x: 540, y: 1102), 648, 256, cloth)
    pRingD(c, CGPoint(x: 540, y: 1102), 640, 249, 15, accent)
    for k in 0..<7 {
        let t = CGFloat(k) / 6
        pStrokeD(c, [CGPoint(x: 60 + t * 960, y: 892 + sRnd(k * 5) * 16),
                     CGPoint(x: 30 + t * 960, y: 924 + sRnd(k * 7) * 16)], 5, aShade(cloth, 0.9))
    }

    // the rest of the setting, laid behind the platter so the fish still owns the middle
    pBowlD(c, at: CGPoint(x: 146, y: 928), w: 196, body: china, rimC: accent, fill: oRGB("#FFFFFF"))
    pBowlD(c, at: CGPoint(x: 944, y: 906), w: 148, body: china, rimC: accent,
           fill: oRGB("#C08B4E"))

    // the identity swaps while the object is still level — the boat has to be read as a boat
    // before it starts going over — and only then does it tip and start to slip under.
    let morph: CGFloat = f < 42 ? 0 : (f < 110 ? ease(q(f, 46, 12)) : 1 - ease(q(f, 112, 12)))
    let deg: CGFloat = f < 72 ? 4 * ease(q(f, 42, 30))
        : (f < 108 ? 4 + 38 * ease(q(f, 72, 36))
                   : (f < 132 ? 42 * (1 - easeIO(q(f, 108, 24))) : 0))
    let water: CGFloat = f < 72 ? 0 : (f < 108 ? ease(q(f, 72, 36))
                                     : (f < 134 ? 1 - ease(q(f, 108, 26)) : 0))
    let sink = max(0, deg - 16) / 26 * 96
    let spineP = easeIO(q(f, 132, 34))
    let open = ease(q(f, 168, 24))

    let inSc = 0.84 + 0.16 * back(q(f, 0, 22))
    c.saveGState()
    c.translateBy(x: o.x, y: CH - o.y); c.scaleBy(x: inSc, y: inSc)
    c.translateBy(x: -o.x, y: -(CH - o.y))
    pPlatterD(c, o, rx, ry, rim: accent, face: oRGB("#FBF3E7"))

    // the plate becomes water without the frame changing
    if water > 0.01 {
        c.saveGState(); c.setAlpha(water)
        c.saveGState()
        c.addEllipse(in: CGRect(x: o.x - rx + 30, y: CH - o.y - ry + 24,
                                width: (rx - 30) * 2, height: (ry - 24) * 2))
        c.clip()
        sRect(c, CGRect(x: o.x - rx, y: o.y - ry, width: rx * 2, height: ry * 2), 0, blue)
        for k in 0..<4 {
            let t = (CGFloat(f) * 0.02 + CGFloat(k) * 0.25).truncatingRemainder(dividingBy: 1)
            pRingD(c, o, 60 + t * 330, 18 + t * 90, 6, foam.copy(alpha: (1 - t) * 0.65)!)
        }
        c.restoreGState(); c.restoreGState()
    }

    // the object itself: fish, hull, or the fish opened along the seam
    let drawObject: () -> Void = {
        c.saveGState()
        c.translateBy(x: 0, y: -sink)
        pXformD(c, o, rot: deg * .pi / 180, sy: 1 - 0.2 * sin(deg * .pi / 180 * 1.6)) {
            if open > 0.01 {
                // the flesh underneath, which is the whole point of taking the spine out
                sPoly(c, [CGPoint(x: o.x - 385, y: o.y + 7), CGPoint(x: o.x - 70, y: o.y - 54),
                          CGPoint(x: o.x + 233, y: o.y - 9), CGPoint(x: o.x + 175, y: o.y + 63),
                          CGPoint(x: o.x - 47, y: o.y + 82)], oRGB("#F2DCC0"))
                for k in 0..<5 {
                    let x = o.x - 292 + CGFloat(k) * 117
                    pStrokeD(c, [CGPoint(x: x, y: o.y - 35), CGPoint(x: x + 19, y: o.y + 47)], 6,
                             oRGB("#DCC1A0"))
                }
                c.saveGState(); pClipD(c, CGRect(x: 0, y: o.y, width: CW, height: 470))
                pFishD(c, o, L, pale: pale, shade: shade, ink: ink, herb: herb)
                c.restoreGState()
                c.saveGState()
                pClipD(c, CGRect(x: 0, y: o.y - 470, width: CW, height: 470))
                pXformD(c, o, rot: 0.15 * open) {
                    c.saveGState()
                    c.translateBy(x: -48 * open, y: 132 * open)
                    pFishD(c, o, L, pale: pale, shade: shade, ink: ink, herb: herb)
                    c.restoreGState()
                }
                c.restoreGState()
            } else {
                if morph < 0.99 {
                    c.saveGState(); c.setAlpha(1 - morph)
                    pFishD(c, o, L, pale: pale, shade: shade, ink: ink, herb: herb)
                    c.restoreGState()
                }
                if morph > 0.01 {
                    c.saveGState(); c.setAlpha(morph)
                    pSampanD(c, o, L, hull: oRGB("#C08B4E"), dark: oRGB("#63401F"),
                             awning: accent, grow: morph)
                    c.restoreGState()
                }
            }
        }
        c.restoreGState()
    }
    let inner = CGRect(x: o.x - rx + 30, y: CH - o.y - ry + 24,
                       width: (rx - 30) * 2, height: (ry - 24) * 2)
    if water > 0.02 {
        // above the waterline the boat is drawn whole; below it, only what is inside the
        // plate exists, so it really does go under rather than sliding off the china
        c.saveGState(); pClipD(c, CGRect(x: 0, y: 0, width: CW, height: o.y - 6))
        drawObject(); c.restoreGState()
        c.saveGState(); pClipD(c, CGRect(x: 0, y: o.y - 6, width: CW, height: 760))
        c.addEllipse(in: inner); c.clip()
        drawObject(); c.restoreGState()
    } else {
        drawObject()
    }

    // the near face of the water, so the hull really does go under rather than just move down
    if water > 0.01 && sink > 1 {
        c.saveGState(); c.setAlpha(water)
        c.addEllipse(in: CGRect(x: o.x - rx + 30, y: CH - o.y - ry + 24,
                                width: (rx - 30) * 2, height: (ry - 24) * 2))
        c.clip()
        sRect(c, CGRect(x: o.x - rx, y: o.y - 2, width: rx * 2, height: ry * 2), 0, blue)
        pStrokeD(c, (0...16).map { i -> CGPoint in
            let t = CGFloat(i) / 16
            return CGPoint(x: o.x - rx + t * rx * 2,
                           y: o.y - 4 + sin(t * 9 + CGFloat(f) * 0.16) * 7)
        }, 6, foam)
        c.restoreGState()
    }
    c.restoreGState()                                     // end of the platter's entrance scale

    // the catch: the roll is stopped hard, and that hit gets its own flash
    if f >= 106 && f < 122 {
        let p = q(f, 106, 16)
        c.saveGState(); c.setAlpha((1 - p) * 0.9)
        pRingD(c, o, 180 + p * 300, 60 + p * 130, 10 * (1 - p) + 3, oRGB("#FFF6EC"))
        for k in 0..<8 {
            let a = CGFloat(k) / 8 * .pi * 2
            let d = 210 + p * 190
            pStrokeD(c, [CGPoint(x: o.x + cos(a) * d, y: o.y + sin(a) * d * 0.34),
                         CGPoint(x: o.x + cos(a) * (d + 60), y: o.y + sin(a) * (d + 60) * 0.34)],
                     9, oRGB("#FFF6EC"))
        }
        c.restoreGState()
    }

    // the near half of the setting, in front of the platter
    sEllipse(c, CGPoint(x: 168, y: 1266), 92, 30, oRGB("#000000", 0.16))
    pBowlD(c, at: CGPoint(x: 168, y: 1236), w: 168, body: china, rimC: accent, fill: oRGB("#8C3F1E"))
    sEllipse(c, CGPoint(x: 866, y: 1298), 154, 48, oRGB("#000000", 0.16))
    sEllipse(c, CGPoint(x: 866, y: 1286), 152, 47, china)
    sEllipse(c, CGPoint(x: 866, y: 1286), 126, 34, aShade(china, 0.94))

    // chopsticks: at rest, then lifting to take the spine out
    let cl = easeIO(q(f, 126, 26))
    let ca = pLerpPtD(CGPoint(x: 632, y: 1330), CGPoint(x: 572, y: 1226), cl)
    let cb = pLerpPtD(CGPoint(x: 984, y: 1216), CGPoint(x: 928, y: 1074), cl)
    pStrokeD(c, [ca, cb], 15, oRGB("#8C5A34"))
    pStrokeD(c, [CGPoint(x: ca.x, y: ca.y + 38), CGPoint(x: cb.x, y: cb.y + 38)], 15, oRGB("#A9713F"))
    pStrokeD(c, [cb, CGPoint(x: cb.x + 28, y: cb.y - 9)], 10, oRGB("#F6ECDC"))

    if spineP > 0.01 {
        let a = pLerpPtD(CGPoint(x: o.x - 290, y: o.y - 8), CGPoint(x: 762, y: 1290), spineP)
        let b = pLerpPtD(CGPoint(x: o.x + 220, y: o.y - 8), CGPoint(x: 968, y: 1276), spineP)
        pSpineD(c, a, b, bow: 30 + 62 * pulse(spineP), col: oRGB("#EFE3CE"), rib: oRGB("#CBB393"))
    }

    // steam, so the first beat is never still
    let steam = 1 - water * 0.9
    for k in 0..<3 {
        let ph = (CGFloat(f) * 0.014 + CGFloat(k) * 0.33).truncatingRemainder(dividingBy: 1)
        var pts: [CGPoint] = []
        for i in 0...10 {
            let t = CGFloat(i) / 10
            pts.append(CGPoint(x: 396 + CGFloat(k) * 148 + sin(t * 4 + ph * 6) * 24,
                               y: 952 - ph * 150 - t * 168))
        }
        c.saveGState(); c.setAlpha((1 - ph) * 0.4 * steam)
        pStrokeD(c, pts, 9, oRGB("#FFF6EC"))
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 148)
}

// MARK: - 33 · Vatican City · slat-gate
//
// The doorway decides. Three slats sit in the post and only the one facing an uncovered zone
// shoots out. Cover the gap and the barrier withdraws by itself.

private func pCeilingD(_ c: CGContext, _ box: CGRect, lit: CGFloat) {
    let stone = pMixD(oRGB("#5C5B54"), oRGB("#E8B93A"), lit)
    let cell = pMixD(oRGB("#6E6D64"), oRGB("#F7DC8A"), lit)
    sRect(c, box, 26, stone)
    let cw = box.width / 3, ch = box.height / 2
    for gx in 0..<3 { for gy in 0..<2 {
        sRect(c, CGRect(x: box.minX + CGFloat(gx) * cw + 12, y: box.minY + CGFloat(gy) * ch + 12,
                        width: cw - 24, height: ch - 24), 12, cell)
    } }
    if lit > 0.02 {
        // clipped to the corridor: unclipped these wash the whole frame yellow and the room goes
        c.saveGState(); c.setAlpha(lit * 0.34)
        pClipD(c, CGRect(x: 0, y: box.maxY - 40, width: CW, height: 1440 - box.maxY + 40))
        aRays(c, at: CGPoint(x: box.midX, y: CH - box.maxY), count: 16,
              radius: box.width * 1.4, colour: oRGB("#F5DB0A", 0.5))
        c.restoreGState()
    }
}

private func pPostD(_ c: CGContext, _ box: CGRect, mouths: [CGFloat], stone: CGColor,
                    dark: CGColor) {
    sRect(c, box, 14, stone)
    sRect(c, CGRect(x: box.minX, y: box.minY, width: 22, height: box.height), 11, aTint(stone, 0.16))
    sRect(c, CGRect(x: box.minX - 22, y: box.minY - 30, width: box.width + 44, height: 34), 12,
          aShade(stone, 0.86))
    for m in mouths {
        sRect(c, CGRect(x: box.minX - 8, y: m - 22, width: 34, height: 44), 8, dark)
    }
    for k in 0..<7 {
        let y = box.minY + 40 + CGFloat(k) * (box.height - 60) / 6
        pStrokeD(c, [CGPoint(x: box.minX + 14, y: y), CGPoint(x: box.maxX - 14, y: y)], 3,
                 aShade(stone, 0.9))
    }
}

/// A plain human silhouette: no face, no hands. `hem` is the y the garment reaches down to.
/// Deliberately large — at thumbnail size a small figure is a smudge and the mechanic dies with it.
private func pWalkerD(_ c: CGContext, x: CGFloat, hem: CGFloat, phase: CGFloat, skin: CGColor,
                      cloth: CGColor, dark: CGColor) {
    let foot: CGFloat = 1416, hip: CGFloat = 1148
    let sw = sin(phase) * 34
    // bare legs first: what the slats are actually looking for
    pStrokeD(c, [CGPoint(x: x - 30, y: hip), CGPoint(x: x - 30 - sw, y: foot - 16)], 52, skin)
    pStrokeD(c, [CGPoint(x: x + 30, y: hip), CGPoint(x: x + 30 + sw, y: foot - 16)], 52, skin)
    sRect(c, CGRect(x: x - 30 - sw - 44, y: foot - 32, width: 84, height: 34), 15, dark)
    sRect(c, CGRect(x: x + 30 + sw - 40, y: foot - 32, width: 84, height: 34), 15, dark)
    // the shorts: one shape whose lower edge is the whole argument
    sRect(c, CGRect(x: x - 78, y: 1074, width: 156, height: max(30, hem - 1074)), 26,
          aShade(cloth, 0.88))
    sRect(c, CGRect(x: x - 5, y: 1168, width: 10, height: max(2, hem - 1168)), 5, aShade(cloth, 0.7))
    sRect(c, CGRect(x: x - 81, y: 1068, width: 162, height: 26), 10, aShade(cloth, 0.6))
    sRect(c, CGRect(x: x - 72, y: 942, width: 144, height: 138), 34, cloth)
    pStrokeD(c, [CGPoint(x: x - 60, y: 982), CGPoint(x: x - 118, y: 1116)], 38, cloth)
    pStrokeD(c, [CGPoint(x: x + 60, y: 982), CGPoint(x: x + 118, y: 1116)], 38, cloth)
    sEllipse(c, CGPoint(x: x, y: 866), 60, 64, skin)
    sRect(c, CGRect(x: x - 21, y: 912, width: 42, height: 40), 14, skin)
}

func sceneSlatGate(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3F3A12"), accent = c8(r, "accent", "#F5DB0A")
    ground(c, deep: deep, accent: accent, f: f, pattern: .arcs)
    headline(c, s8(r, "headline"), f: f)

    let stone = oRGB("#6C6B62"), stoneD = oRGB("#3A3934"), floor = oRGB("#4E4D46")
    let cloth = oRGB("#FBF4E6"), skin = oRGB("#211E1A")
    let alarm = oRGB("#E02B24")

    // corridor: walls, a cornice, pilasters both edges and a tiled floor, so the frame is a
    // place rather than a grey field with two objects on it
    let corr = ease(q(f, 2, 18))
    c.saveGState(); c.setAlpha(corr)
    sRect(c, CGRect(x: 0, y: 440, width: CW, height: 1010), 0, oRGB("#5A5951"))
    sRect(c, CGRect(x: 0, y: 440, width: CW, height: 76), 0, aShade(stone, 0.8))
    sRect(c, CGRect(x: 0, y: 516, width: CW, height: 22), 0, aTint(stone, 0.18))
    for k in 0..<9 {
        let x = CGFloat(k) * 128 + 24
        sPoly(c, [CGPoint(x: x, y: 538), CGPoint(x: x + 96, y: 538), CGPoint(x: x + 48, y: 640)],
              oRGB("#000000", 0.09))
    }
    for (px, pw) in [(CGFloat(0), CGFloat(112)), (CGFloat(968), CGFloat(112))] {
        sRect(c, CGRect(x: px, y: 640, width: pw, height: 800), 0, aTint(stone, 0.1))
        sRect(c, CGRect(x: px - 16, y: 612, width: pw + 32, height: 40), 10, aShade(stone, 0.88))
        sRect(c, CGRect(x: px - 16, y: 1394, width: pw + 32, height: 46), 10, aShade(stone, 0.88))
        for k in 0..<5 {
            pStrokeD(c, [CGPoint(x: px + 22 + CGFloat(k) * 18, y: 668),
                         CGPoint(x: px + 22 + CGFloat(k) * 18, y: 1380)], 5, oRGB("#000000", 0.1))
        }
    }
    sRect(c, CGRect(x: 0, y: 1440, width: CW, height: 200), 0, floor)
    for k in 0..<11 {
        let x = CGFloat(k) * 118 + 20
        pStrokeD(c, [CGPoint(x: x, y: 1440), CGPoint(x: x - 74, y: 1620)], 5, oRGB("#000000", 0.2))
    }
    pStrokeD(c, [CGPoint(x: 0, y: 1524), CGPoint(x: CW, y: 1524)], 5, oRGB("#000000", 0.2))
    c.restoreGState()

    // ceiling panel: the entire outcome, and the only gold in the frame. It arrives at 4.2s and
    // holds for the rest of the reel, so the payoff is on screen for well over two seconds.
    let lit = ease(q(f, 126, 26))
    let gw = pLerpD(520, 830, lit), gh = pLerpD(300, 400, lit)
    pCeilingD(c, CGRect(x: 540 - gw / 2, y: 566 - (gh - 300) * 0.5, width: gw, height: gh), lit: lit)

    // the figure
    let hem: CGFloat = pLerpD(1188, 1330, ease(q(f, 96, 30)))
    let covered = hem >= 1290
    var fx: CGFloat = -140 + 560 * ease(q(f, 16, 34))           // tracks in and is stopped
    if f >= 72 { fx -= 86 * ease(q(f, 72, 24)) }                 // pushed back
    if f >= 148 { fx += 760 * easeIO(q(f, 148, 44)) }            // and finally walks through
    let moving = f < 50 || f >= 148
    let phase = moving ? CGFloat(f) * 0.42 : 0

    let jolt = f >= 72 && f < 96 ? wob(q(f, 72, 24), 20, 3) : 0
    let post = CGRect(x: 626 + jolt, y: 748, width: 158, height: 700)

    // slat: shoots out to the bare zone and stays in contact, then retracts once the gap closes
    let out: CGFloat = f < 50 ? 0 : (f < 126 ? back(q(f, 50, 20), 1.4)
                                   : 1 - easeIO(q(f, 126, 20)))
    let slatLen = max(0, post.minX + 20 - (fx + 86)) * out
    if slatLen > 2 {
        let sx = post.minX + 20 - slatLen
        sRect(c, CGRect(x: sx, y: 1266 + jolt, width: slatLen, height: 64), 12, oRGB("#8A8880"))
        sRect(c, CGRect(x: sx, y: 1266 + jolt, width: slatLen, height: 18), 8, oRGB("#B4B2A6"))
        sRect(c, CGRect(x: sx, y: 1266 + jolt, width: 18, height: 64), 8, alarm)
    }
    // the two slats that stay home, because those zones are covered
    for my in [CGFloat(972), CGFloat(1122)] {
        sRect(c, CGRect(x: post.minX - 6, y: my - 28 + jolt, width: 30, height: 56), 10,
              oRGB("#8A8880"))
    }

    pWalkerD(c, x: fx, hem: hem, phase: phase, skin: skin, cloth: cloth, dark: oRGB("#12100E"))
    pPostD(c, post, mouths: [972 + jolt, 1122 + jolt, 1298 + jolt], stone: stone, dark: stoneD)
    sRect(c, CGRect(x: 200, y: 748, width: 132, height: 700), 16, stone)
    sRect(c, CGRect(x: 176, y: 712, width: 180, height: 44), 14, aShade(stone, 0.86))
    sRect(c, CGRect(x: 176, y: 1412, width: 180, height: 44), 14, aShade(stone, 0.86))

    // impact: the stop is a hit, not a stall
    if f >= 50 && f < 78 {
        let p = q(f, 50, 28)
        c.saveGState(); c.setAlpha(1 - p)
        for k in 0..<7 {
            let a = -CGFloat.pi / 2 + (CGFloat(k) / 6 - 0.5) * 2.4
            let d = 40 + p * 96
            let hit = fx + 92
            pStrokeD(c, [CGPoint(x: hit + cos(a) * d, y: 1296 + sin(a) * d),
                         CGPoint(x: hit + cos(a) * (d + 34), y: 1296 + sin(a) * (d + 34))],
                     10, alarm)
        }
        c.restoreGState()
    }
    // the hem extending is the fix, so it gets its own marker
    if f >= 96 && f < 130 && !covered {
        c.saveGState(); c.setAlpha(0.85)
        for k in 0..<3 {
            pStrokeD(c, [CGPoint(x: fx - 44 + CGFloat(k) * 44, y: hem + 18),
                         CGPoint(x: fx - 44 + CGFloat(k) * 44, y: hem + 52)], 9, cloth)
        }
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 146)
}

// MARK: - 34 · Seychelles · held-frame
//
// Every moving element is authored normally, then pinned mid-phase and made to strain against the
// hold. One greeting reaches the driver and the whole frame lets go on the same frame.

private func pWheelD(_ c: CGContext, _ p: CGPoint, _ rad: CGFloat, angle: CGFloat, tyre: CGColor,
                     hub: CGColor, spoke: CGColor) {
    sEllipse(c, p, rad, rad, tyre)
    sEllipse(c, p, rad * 0.66, rad * 0.66, hub)
    for k in 0..<6 {
        let a = angle + CGFloat(k) / 6 * .pi * 2
        pStrokeD(c, [CGPoint(x: p.x + cos(a) * rad * 0.14, y: p.y + sin(a) * rad * 0.14),
                     CGPoint(x: p.x + cos(a) * rad * 0.6, y: p.y + sin(a) * rad * 0.6)], 9, spoke)
    }
    sEllipse(c, p, rad * 0.18, rad * 0.18, spoke)
}

private func pSeatD(_ c: CGContext, _ x: CGFloat, _ base: CGFloat, col: CGColor) {
    sRect(c, CGRect(x: x - 46, y: base - 30, width: 96, height: 30), 10, col)
    sRect(c, CGRect(x: x - 46, y: base - 148, width: 34, height: 124), 14, col)
}

private func pFrondD(_ c: CGContext, base: CGPoint, bend: CGFloat, col: CGColor, dark: CGColor) {
    // one frond hanging in from the top right, drooping under its own weight
    var spine: [CGPoint] = []
    for i in 0...12 {
        let t = CGFloat(i) / 12
        spine.append(CGPoint(x: base.x - t * 330,
                             y: base.y + t * t * 210 + sin(bend) * 60 * t))
    }
    for i in 1..<12 {
        let p = spine[i], n = spine[i + 1]
        let dx = n.x - p.x, dy = n.y - p.y
        let l = max(1, sqrt(dx * dx + dy * dy))
        let len: CGFloat = 96 - CGFloat(i) * 5
        // leaflets sweep back toward the stem rather than sticking out square
        let sweep = CGPoint(x: dx / l * 0.45, y: dy / l * 0.45)
        for s in [CGFloat(1), CGFloat(-1)] {
            pStrokeD(c, [p, CGPoint(x: p.x - dy / l * len * s + sweep.x * len,
                                    y: p.y + dx / l * len * s + sweep.y * len)], 13, col)
        }
    }
    pStrokeD(c, spine, 13, dark)
}

func sceneHeldFrame(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3F1512"), accent = c8(r, "accent", "#EE3022")
    ground(c, deep: deep, accent: accent, f: f, pattern: .stripes)
    headline(c, s8(r, "headline"), f: f)

    let sand = oRGB("#D9A96A"), busBlue = oRGB("#1E6FB8"), busDark = oRGB("#12456F")
    let slate = oRGB("#767B80"), cyan = oRGB("#38E0F0"), glass = oRGB("#BFE3F2")

    sRect(c, CGRect(x: 0, y: 1240, width: CW, height: 200), 0, sand)

    // the hold: captured at frame 18, released element by element from frame 114
    let holdIn = ease(q(f, 18, 16))
    let amp = 2 + 10 * q(f, 36, 78)
    let shake = sin(CGFloat(f) * 1.15) * amp
    func rel(_ i: Int) -> CGFloat { f >= 114 + i ? 0 : holdIn }
    func held(_ col: CGColor, _ i: Int) -> CGColor { pMixD(col, slate, rel(i)) }
    func over(_ i: Int) -> CGFloat {                 // over-speed after release, easing to a cruise
        let d = CGFloat(f - (114 + i))
        return d < 0 ? 0 : d * 0.13 + 4.2 * (1 - exp(-d / 16))
    }
    func vib(_ i: Int) -> CGFloat { rel(i) > 0.2 ? shake : 0 }

    // sun on its arc, pinned partway up
    let sunT = min(1, CGFloat(18) / 90) + over(3) * 0.012
    let sa = .pi * (0.86 - min(0.62, sunT) * 0.5)
    let sunP = CGPoint(x: 540 + cos(sa) * 470, y: 1050 - sin(sa) * 350 + vib(3))
    pStrokeD(c, (0...24).map { i -> CGPoint in
        let t = CGFloat(i) / 24 * .pi
        return CGPoint(x: 540 + cos(.pi - t) * 470, y: 1050 - sin(.pi - t) * 350)
    }, 4, oRGB("#FFFFFF", 0.22))
    sEllipse(c, sunP, 58, 58, held(oRGB("#FFD166"), 3))
    if rel(3) > 0.2 { pRingD(c, sunP, 74, 74, 5, cyan.copy(alpha: 0.9)!) }

    let frondBend: CGFloat = rel(2) > 0.2 ? 0.52
        : 0.2 + sin(CGFloat(f) * 0.07 + over(2) * 0.4) * 0.42
    let frondBase = CGPoint(x: 1076, y: 604 + vib(2) * 0.5)
    pFrondD(c, base: frondBase, bend: frondBend,
            col: held(oRGB("#2FA85C"), 2), dark: held(oRGB("#1C6E3C"), 2))
    if rel(2) > 0.2 {
        var spine: [CGPoint] = []
        for i in 0...12 {
            let t = CGFloat(i) / 12
            spine.append(CGPoint(x: frondBase.x - t * 330,
                                 y: frondBase.y + t * t * 210 + sin(frondBend) * 60 * t))
        }
        pStrokeD(c, spine, 6, cyan.copy(alpha: 0.9)!)
    }

    // the bus, in cutaway
    let bob = f >= 116 ? sin(CGFloat(f) * 0.4) * 3 : 0
    let bus = CGRect(x: 40, y: 862 + bob, width: 1000, height: 420)
    sRect(c, bus, 46, busBlue)
    sRect(c, CGRect(x: bus.minX + 22, y: bus.minY + 26, width: 966, height: 168), 26, busDark)
    for k in 0..<5 {
        sRect(c, CGRect(x: bus.minX + 44 + CGFloat(k) * 190, y: bus.minY + 42,
                        width: 156, height: 136), 18, glass)
    }
    for (k, col) in [oRGB("#F5C518"), oRGB("#EE3022"), oRGB("#2FA85C")].enumerated() {
        sRect(c, CGRect(x: bus.minX + 20, y: bus.minY + 254 + CGFloat(k) * 24,
                        width: 960, height: 18), 9, col)
    }
    sRect(c, CGRect(x: 250, y: bus.minY + 214, width: 120, height: 206), 14, aTint(busDark, 0.2))
    // driver end
    pSeatD(c, 132, bus.maxY - 18, col: oRGB("#0E3A5E"))
    let steer = CGPoint(x: 178, y: bus.minY + 178)
    let turn = ease(q(f, 114, 8)) * 0.26 + over(0) * 0.006
    pXformD(c, steer, rot: -turn) {
        pRingD(c, steer, 52, 52, 14, held(oRGB("#F0E2C8"), 0))
        for k in 0..<3 {
            let a = CGFloat(k) / 3 * .pi * 2
            pStrokeD(c, [steer, CGPoint(x: steer.x + cos(a) * 46, y: steer.y + sin(a) * 46)], 10,
                     held(oRGB("#F0E2C8"), 0))
        }
    }
    for k in 0..<3 { pSeatD(c, 470 + CGFloat(k) * 190, bus.maxY - 18, col: oRGB("#0E3A5E")) }

    ollie(c, feet: CGPoint(x: 712, y: bus.maxY - 30), scale: 0.55, expr: f >= 90 ? .delighted : .neutral,
          pose: f >= 90 ? .wave : .idle, lean: f >= 90 ? -0.12 * ease(q(f, 90, 14)) : 0,
          blink: blinkOf(f), shadow: false, rim: RIM_L, canvasHeight: CH)

    // the greeting: one thin arc travelling forward to the wheel
    if f >= 90 && f < 126 {
        let p = ease(q(f, 90, 26))
        let a = CGPoint(x: 660, y: bus.minY + 250), b = CGPoint(x: 226, y: bus.minY + 178)
        let k = CGPoint(x: 440, y: bus.minY + 60)
        var pts: [CGPoint] = []
        for i in 0...16 { pts.append(pQuadD(a, k, b, min(1, p) * CGFloat(i) / 16)) }
        c.saveGState(); c.setAlpha(min(1, (1 - q(f, 116, 10)) * 1.4))
        pStrokeD(c, pts, 8, oRGB("#FFF6EC"))
        c.restoreGState()
        let ph = s8(r, "phrase")
        if !ph.isEmpty {
            pChipD(c, ph, centre: CGPoint(x: 700, y: bus.minY + 6), size: 40,
                   fill: oRGB("#FFF6EC"), ink: oRGB("#12456F"), scale: back(q(f, 90, 16)))
        }
    }

    // wheels and road dashes
    let spin = CGFloat(18) * 0.13 + 0.7 + over(0)
    for wx in [CGFloat(250), CGFloat(860)] {
        pWheelD(c, CGPoint(x: wx + vib(0), y: 1300 + bob), 74, angle: spin + vib(0) * 0.01,
                tyre: held(oRGB("#22201E"), 0), hub: held(oRGB("#F0E2C8"), 0),
                spoke: held(oRGB("#12456F"), 0))
        if rel(0) > 0.2 { pRingD(c, CGPoint(x: wx + vib(0), y: 1300), 92, 92, 5, cyan.copy(alpha: 0.9)!) }
    }
    let dashOff = 18 * 6 + over(1) * 26 + vib(1)
    for k in -1..<7 {
        let x = (CGFloat(k) * 180 + dashOff).truncatingRemainder(dividingBy: 1260) - 100
        sRect(c, CGRect(x: x, y: 1372, width: 108, height: 16), 8, held(oRGB("#FFF6EC"), 1))
    }
    if rel(1) > 0.2 {
        pRectStrokeD(c, CGRect(x: 30, y: 1356, width: 1020, height: 48), 24, 5, cyan.copy(alpha: 0.8)!)
    }

    // the hold-outlines pop on the release frame
    if f >= 114 && f < 128 {
        let p = q(f, 114, 14)
        c.saveGState(); c.setAlpha(1 - p)
        for pt in [CGPoint(x: 250, y: 1300), CGPoint(x: 860, y: 1300), sunP,
                   CGPoint(x: 920, y: 690)] {
            pRingD(c, pt, 92 + p * 90, 92 + p * 90, 6 * (1 - p), cyan)
        }
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 146)
}

// MARK: - 35 · Dominica · island-split
//
// One filled shape everyone treats as a single place tears down the middle, and the halves walk a
// thousand kilometres apart, each growing its own outline, name, currency and language.

private let pR_ONE_D: [CGFloat] = [148, 152, 146, 150, 144, 148, 150, 146, 152, 148, 144, 150,
                                   148, 146, 152, 144, 150, 146, 148, 152, 146, 150, 144, 150]
private let pR_DOM_D: [CGFloat] = [86, 92, 104, 126, 152, 176, 190, 196, 188, 170, 146, 120,
                                   92, 96, 108, 130, 158, 182, 196, 198, 186, 164, 132, 102]
private let pR_DRP_D: [CGFloat] = [214, 196, 168, 132, 104, 92, 84, 88, 104, 132, 166, 198,
                                   212, 200, 172, 140, 108, 90, 82, 88, 102, 136, 170, 200]

/// The torn half: the outward arc survives, everything facing the seam collapses onto a ragged
/// vertical edge near the centre.
private func pHalfRadD(_ base: [CGFloat], left: Bool) -> [CGFloat] {
    var out = base
    for i in 0..<base.count {
        let a = CGFloat(i) / CGFloat(base.count) * .pi * 2
        let keep = left ? (cos(a) < -0.05) : (cos(a) > 0.05)
        if !keep { out[i] = 14 + sRnd(i * 5) * 26 }
    }
    return out
}

private func pBlobD(_ c: CGContext, centre: CGPoint, rad: [CGFloat], scale: CGFloat,
                    col: CGColor) -> [CGPoint] {
    var pts: [CGPoint] = []
    for i in 0..<rad.count {
        let a = CGFloat(i) / CGFloat(rad.count) * .pi * 2
        pts.append(CGPoint(x: centre.x + cos(a) * rad[i] * scale,
                           y: centre.y + sin(a) * rad[i] * scale))
    }
    sPoly(c, pts, col)
    return pts
}

private func pCaliperD(_ c: CGContext, y: CGFloat, x0: CGFloat, x1: CGFloat, grow: CGFloat,
                       col: CGColor) {
    let mx = (x0 + x1) / 2
    let a = pLerpD(mx, x0, grow), b = pLerpD(mx, x1, grow)
    pStrokeD(c, [CGPoint(x: a, y: y), CGPoint(x: b, y: y)], 7, col)
    for x in [a, b] {
        pStrokeD(c, [CGPoint(x: x, y: y - 42), CGPoint(x: x, y: y + 42)], 9, col)
    }
}

func sceneIslandSplit(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#09D809")
    ground(c, deep: oRGB("#080C09"), accent: accent, f: f, pattern: .grid)
    headline(c, s8(r, "headline"), f: f)

    let green = oRGB("#2FA84F"), greenD = oRGB("#1C6E3C"), gold = oRGB("#F5C518")
    let cool = oRGB("#3E6EA8"), coolD = oRGB("#2A4E79"), red = oRGB("#C6303B")
    let bone = oRGB("#F4EEE2"), night = oRGB("#0E1310")

    let sea = oRGB("#101A26")
    sRect(c, CGRect(x: 0, y: 620, width: CW, height: 760), 0, sea)
    for k in 0..<15 {
        let x = CGFloat(k) * 78 + 18
        sEllipse(c, CGPoint(x: x, y: 620), 46, 16 + sRnd(k * 3) * 12, sea)
        sEllipse(c, CGPoint(x: x + 30, y: 1380), 46, 14 + sRnd(k * 7) * 12, sea)
    }
    for k in 0..<9 {
        let y = 660 + CGFloat(k) * 80
        pStrokeD(c, (0...18).map { i -> CGPoint in
            let t = CGFloat(i) / 18
            return CGPoint(x: t * CW, y: y + sin(t * 7 + CGFloat(f) * 0.05 + CGFloat(k)) * 6)
        }, 3, oRGB("#FFFFFF", 0.07))
    }

    let tear = ease(q(f, 33, 33))
    let walk = easeIO(q(f, 66, 39))
    let cal = ease(q(f, 105, 27))
    let snap = back(q(f, 120, 14), 3.0)
    let names = back(q(f, 132, 18))
    let subs = back(q(f, 144, 18))
    let hero = pulse(q(f, 165, 33))

    let scale: CGFloat = 1.0
    let lx = pLerpD(540, 268, walk), rx2 = pLerpD(540, 838, walk)
    let shud = tear > 0 && walk < 0.02 ? wob(q(f, 33, 33), 9, 6) : 0

    if f < 33 {
        let inS = scale * (0.7 + 0.3 * back(q(f, 0, 20)))
        _ = pBlobD(c, centre: CGPoint(x: 540, y: 900), rad: pR_ONE_D, scale: inS, col: green)
        _ = pBlobD(c, centre: CGPoint(x: 528, y: 886), rad: pR_ONE_D, scale: inS * 0.68, col: greenD)
    } else {
        var lr = [CGFloat](repeating: 0, count: 24), rr = lr
        let hl = pHalfRadD(pR_ONE_D, left: true), hr = pHalfRadD(pR_ONE_D, left: false)
        for i in 0..<24 {
            lr[i] = pLerpD(pLerpD(pR_ONE_D[i], hl[i], tear), pR_DOM_D[i], walk)
            rr[i] = pLerpD(pLerpD(pR_ONE_D[i], hr[i], tear), pR_DRP_D[i], walk)
        }
        c.saveGState(); c.setAlpha(1)
        // the right half only stops being a sibling as it reshapes
        _ = pBlobD(c, centre: CGPoint(x: rx2 + shud, y: 900), rad: rr, scale: scale,
                   col: pMixD(green, cool, min(1, walk * 1.6)))
        _ = pBlobD(c, centre: CGPoint(x: rx2 + shud - 10, y: 916), rad: rr, scale: scale * 0.6,
                   col: pMixD(greenD, coolD, min(1, walk * 1.6)))
        if walk > 0.5 {
            c.saveGState(); c.setAlpha((walk - 0.5) * 2)
            sRect(c, CGRect(x: rx2 - 60, y: 872, width: 120, height: 18), 9, red)
            c.restoreGState()
        }
        let lp = pBlobD(c, centre: CGPoint(x: lx - shud, y: 900), rad: lr, scale: scale, col: green)
        _ = pBlobD(c, centre: CGPoint(x: lx - shud + 6, y: 912), rad: lr, scale: scale * 0.58,
                   col: greenD)
        if walk > 0.5 {
            c.saveGState(); c.setAlpha((walk - 0.5) * 2)
            sEllipse(c, CGPoint(x: lx - shud, y: 862), 26, 26, gold)
            c.restoreGState()
        }
        if hero > 0.02 {
            c.saveGState(); c.setAlpha(hero * 0.75)
            pStrokeD(c, lp + [lp[0]], 9, oRGB("#FFF6EC"))
            c.restoreGState()
        }
        c.restoreGState()
    }

    // the seam, drawn only while the tear is running
    if f >= 30 && f < 78 {
        let p = ease(q(f, 30, 22))
        var jag: [CGPoint] = []
        for i in 0...12 {
            let t = CGFloat(i) / 12
            jag.append(CGPoint(x: 540 + (sRnd(i * 13) - 0.5) * 46, y: 720 + t * 360 * p))
        }
        c.saveGState(); c.setAlpha(1 - ease(q(f, 62, 16)))
        pStrokeD(c, jag, 9, bone)
        c.restoreGState()
    }

    // the caliper: its label is fixed before the bars ever land, so nothing here counts
    if cal > 0.01 {
        pCaliperD(c, y: 1156, x0: 364, x1: 620, grow: cal, col: bone)
        pChipD(c, "1,000 km", centre: CGPoint(x: 492, y: 1078), size: 32, fill: bone, ink: night,
               scale: back(q(f, 108, 16)), pad: 26)
        if snap > 0.02 && f < 150 {
            c.saveGState(); c.setAlpha(max(0, 1 - q(f, 128, 18)))
            pRingD(c, CGPoint(x: 364, y: 1156), 26 * snap, 26 * snap, 5, bone)
            pRingD(c, CGPoint(x: 620, y: 1156), 26 * snap, 26 * snap, 5, bone)
            c.restoreGState()
        }
    }

    // the name chip tears with the island, then each half re-forms into its own name
    if f < 132 {
        let sp = tear * 150
        for (dx, side) in [(-sp, true), (sp, false)] {
            c.saveGState()
            pClipD(c, CGRect(x: side ? 0 : 540 + dx, y: 1160, width: side ? 540 + dx : CW, height: 130))
            pChipD(c, "Dominica", centre: CGPoint(x: 540 + dx, y: 1225), size: 40, fill: bone,
                   ink: night, scale: back(q(f, 10, 20)))
            c.restoreGState()
        }
    } else {
        pChipD(c, "Dominica", centre: CGPoint(x: 268, y: 1225), size: 38, fill: bone, ink: night,
               scale: names)
        pChipD(c, "Dominican Rep.", centre: CGPoint(x: 838, y: 1225), size: 38, fill: bone,
               ink: night, scale: names)
    }

    if subs > 0.02 {
        let drop = pLerpD(-40, 0, min(1, subs))
        pChipD(c, "EC$", centre: CGPoint(x: 190, y: 1316 + drop), size: 30, fill: gold, ink: night,
               scale: subs, pad: 24)
        pChipD(c, "English", centre: CGPoint(x: 344, y: 1316 + drop), size: 30, fill: green,
               ink: night, scale: subs, pad: 24)
        pChipD(c, "RD$", centre: CGPoint(x: 730, y: 1316 + drop), size: 30, fill: red, ink: bone,
               scale: subs, pad: 24)
        pChipD(c, "Español", centre: CGPoint(x: 902, y: 1316 + drop), size: 30, fill: cool,
               ink: bone, scale: subs, pad: 24)
    }

    caption(c, s8(r, "line1"), f: f, at: 146)
}

// MARK: - 36 · Saudi Arabia · shore-post
//
// One water, two shores, two signs. Both posts rise together and only the audience changes. The
// far board is never crossed out or dimmed — it simply keeps facing its own people.

private func pSignD(_ c: CGContext, base: CGPoint, board: CGRect, angle: CGFloat, face: CGColor,
                    timber: CGColor, body: () -> Void) {
    pXformD(c, base, rot: angle) {
        sEllipse(c, CGPoint(x: base.x, y: base.y + 8), 46, 14, oRGB("#000000", 0.2))
        sRect(c, CGRect(x: base.x - 17, y: board.maxY - 12, width: 34, height: base.y - board.maxY + 16),
              10, timber)
        sRect(c, CGRect(x: base.x - 46, y: base.y - 16, width: 92, height: 22), 10, aShade(timber, 0.8))
        sRect(c, CGRect(x: board.minX - 9, y: board.minY - 9, width: board.width + 18,
                        height: board.height + 18), 24, aShade(timber, 0.72))
        sRect(c, board, 18, face)
        body()
    }
}

private func pFootD(_ c: CGContext, _ p: CGPoint, _ rot: CGFloat, _ col: CGColor) {
    pXformD(c, p, rot: rot) {
        sEllipse(c, p, 16, 25, col)
        sEllipse(c, CGPoint(x: p.x + 3, y: p.y - 28), 10, 9, col)
    }
}

func sceneShorePost(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#123F28"), accent = c8(r, "accent", "#1CC46D")
    ground(c, deep: deep, accent: accent, f: f, pattern: .dots)
    headline(c, s8(r, "headline"), f: f)

    let sand = oRGB("#E0B972"), sandD = oRGB("#C79C56"), wet = oRGB("#BC8F4A")
    let cool = oRGB("#0C4358"), warm = oRGB("#1F8A84")
    let timber = oRGB("#8F8A7E"), timberD = oRGB("#615D54")
    let boardFace = oRGB("#F7F1E4"), green = oRGB("#0E7A44"), gold = oRGB("#D8A93A")
    let boardInk = oRGB("#1A2A33")

    let top: CGFloat = 520, bot: CGFloat = 1400
    sRect(c, CGRect(x: 0, y: top, width: 424, height: bot - top), 0, sand)
    sRect(c, CGRect(x: 656, y: top, width: 424, height: bot - top), 0, sand)
    sRect(c, CGRect(x: 396, y: top, width: 28, height: bot - top), 0, wet)
    sRect(c, CGRect(x: 656, y: top, width: 28, height: bot - top), 0, wet)

    // the channel, warming outward from the near bank only
    let warmP = ease(q(f, 132, 36))
    for k in 0..<24 {
        let t = CGFloat(k) / 23
        sRect(c, CGRect(x: 424 + t * 232, y: top, width: 11, height: bot - top), 0,
              pMixD(cool, warm, warmP * max(0, 1 - t * 1.35)))
    }
    for k in 0..<12 {
        let y = top + 26 + CGFloat(k) * 74
        pStrokeD(c, (0...14).map { i -> CGPoint in
            let t = CGFloat(i) / 14
            return CGPoint(x: 428 + t * 224,
                           y: y + sin(t * 6 + CGFloat(f) * 0.11 + CGFloat(k) * 0.8) * 9)
        }, 5, oRGB("#FFFFFF", 0.24))
    }
    for k in 0..<9 {
        let y = top + 50 + CGFloat(k) * 96
        pStrokeD(c, [CGPoint(x: 30 + sRnd(k) * 90, y: y), CGPoint(x: 190 + sRnd(k * 3) * 110, y: y - 14)],
                 7, sandD)
        pStrokeD(c, [CGPoint(x: 720 + sRnd(k * 7) * 110, y: y + 34),
                     CGPoint(x: 890 + sRnd(k * 5) * 110, y: y + 20)], 7, sandD)
    }

    for k in 0..<7 {
        let x = 40 + sRnd(k * 11) * 330, y = 600 + CGFloat(k) * 108
        sEllipse(c, CGPoint(x: x, y: y), 13, 9, sandD)
        sEllipse(c, CGPoint(x: 700 + sRnd(k * 13) * 330, y: y + 54), 11, 8, sandD)
    }

    // both posts swing up together about their buried bases
    let up = back(q(f, 33, 30), 1.8)
    let nearBase = CGPoint(x: 350, y: 1258), farBase = CGPoint(x: 800, y: 1174)
    let flip = 1 - 2 * easeIO(q(f, 66, 30))
    let farBoard = CGRect(x: 690, y: 920, width: 220, height: 130)
    let nearBoard = CGRect(x: 230, y: 1006, width: 240, height: 150)

    pSignD(c, base: farBase, board: farBoard, angle: -(1 - up) * .pi / 2,
           face: flip >= 0 ? boardFace : timber, timber: timberD) {
        pXformD(c, CGPoint(x: farBoard.midX, y: farBoard.midY), sx: max(0.03, abs(flip))) {
            if flip >= 0 {
                sText(c, "Persian", sFont(36, .heavy), boardInk, cx: farBoard.midX,
                      top: farBoard.minY + 22, width: 260)
                sText(c, "Gulf", sFont(36, .heavy), boardInk, cx: farBoard.midX,
                      top: farBoard.minY + 68, width: 260)
            } else {
                sRect(c, farBoard, 18, timber)
                sRect(c, CGRect(x: farBoard.minX + 34, y: farBoard.minY + 12, width: 26,
                                height: farBoard.height - 24), 8, aShade(timber, 0.82))
                sRect(c, CGRect(x: farBoard.maxX - 60, y: farBoard.minY + 12, width: 26,
                                height: farBoard.height - 24), 8, aShade(timber, 0.82))
                sRect(c, CGRect(x: farBoard.minX + 18, y: farBoard.midY - 11,
                                width: farBoard.width - 36, height: 22), 8, aShade(timber, 0.9))
            }
        }
    }

    pSignD(c, base: nearBase, board: nearBoard, angle: (1 - up) * .pi / 2,
           face: boardFace, timber: timberD) {
        let show = ease(q(f, 66, 24))
        c.saveGState(); c.setAlpha(show)
        sText(c, "Arabian", sFont(42, .heavy), boardInk, cx: nearBoard.midX,
              top: nearBoard.minY + 24, width: 280)
        sText(c, "Gulf", sFont(42, .heavy), boardInk, cx: nearBoard.midX,
              top: nearBoard.minY + 78, width: 280)
        c.restoreGState()
        let stroke = ease(q(f, 132, 22))
        if stroke > 0.02 {
            c.saveGState(); c.setAlpha(stroke)
            pRectStrokeD(c, nearBoard.insetBy(dx: -18, dy: -18), 28, 12, green)
            pRectStrokeD(c, nearBoard.insetBy(dx: -34, dy: -34), 36, 7, gold)
            c.restoreGState()
        }
    }

    // Ollie walks in along the near beach and plants his feet; where he stands is the argument
    for k in 0..<5 {
        let t = CGFloat(k) / 4
        let show = ease(q(f, 92 + k * 8, 10))
        guard show > 0.02 else { continue }
        c.saveGState(); c.setAlpha(show * 0.8)
        pFootD(c, CGPoint(x: -40 + t * 170, y: 1372 + (k % 2 == 0 ? 0 : 14)),
               0.22 + (k % 2 == 0 ? 0.14 : -0.14), sandD)
        c.restoreGState()
    }
    let walkP = easeIO(q(f, 84, 46))
    ollie(c, feet: pLerpPtD(CGPoint(x: -90, y: 1360), CGPoint(x: 124, y: 1360), walkP), scale: 0.7,
          expr: f >= 132 ? .happy : .neutral,
          pose: f >= 140 ? .presentRight : .idle,
          lean: walkP < 1 ? sin(CGFloat(f) * 0.34) * 0.08 : 0,
          blink: blinkOf(f), rim: RIM_L, canvasHeight: CH)

    caption(c, s8(r, "line1"), f: f, at: 146)
}

// MARK: - 37 · Guinea · fold-room
//
// The street does nothing about the pair walking hand in hand. What it does do is fold itself
// around the heart until the heart is indoors.

private func pHeartD(_ c: CGContext, _ p: CGPoint, _ s: CGFloat, _ col: CGColor) {
    guard s > 0.02 else { return }
    sEllipse(c, CGPoint(x: p.x - s * 0.42, y: p.y - s * 0.3), s * 0.48, s * 0.46, col)
    sEllipse(c, CGPoint(x: p.x + s * 0.42, y: p.y - s * 0.3), s * 0.48, s * 0.46, col)
    sPoly(c, [CGPoint(x: p.x - s * 0.86, y: p.y - s * 0.14),
              CGPoint(x: p.x, y: p.y + s * 0.92),
              CGPoint(x: p.x + s * 0.86, y: p.y - s * 0.14)], col)
}

private func pPairFigureD(_ c: CGContext, x: CGFloat, phase: CGFloat, body: CGColor,
                          dark: CGColor, armTo: CGFloat) {
    let foot: CGFloat = 1290, hip: CGFloat = 1206
    let sw = sin(phase) * 22
    pStrokeD(c, [CGPoint(x: x, y: hip), CGPoint(x: x - sw, y: foot)], 22, dark)
    pStrokeD(c, [CGPoint(x: x, y: hip), CGPoint(x: x + sw, y: foot)], 22, dark)
    sRect(c, CGRect(x: x - 30, y: 1128, width: 60, height: 88), 22, body)
    sEllipse(c, CGPoint(x: x, y: 1098), 28, 30, dark)
    pStrokeD(c, [CGPoint(x: x, y: 1150), CGPoint(x: armTo, y: 1188)], 15, dark)
    pStrokeD(c, [CGPoint(x: x, y: 1150), CGPoint(x: x - (armTo - x) * 0.34, y: 1196)], 14, dark)
}

/// One wall flap: a trapezoid hinged on its ground crease, darkening as it turns.
private func pFlapD(_ c: CGContext, hinge: (CGPoint, CGPoint), flat: (CGPoint, CGPoint),
                    up: (CGPoint, CGPoint), t: CGFloat, col: CGColor) {
    let a = pLerpPtD(flat.0, up.0, t), b = pLerpPtD(flat.1, up.1, t)
    sPoly(c, [hinge.0, hinge.1, b, a], pMixD(col, oRGB("#0D2412"), t * 0.45))
}

func sceneFoldRoom(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3F3E12"), accent = c8(r, "accent", "#F5F10A")
    ground(c, deep: deep, accent: accent, f: f, pattern: .terrazzo)
    headline(c, s8(r, "headline"), f: f)

    let paving = oRGB("#D8D2B4"), pavingD = oRGB("#B7B192")
    let wall = oRGB("#2FA85C"), roof = oRGB("#CE2B37"), glow = oRGB("#F5C518")
    let pink = oRGB("#F08BB0"), ink = oRGB("#1A1710")

    // the plaza
    let inP = ease(q(f, 2, 18))
    c.saveGState(); c.setAlpha(inP)
    sRect(c, CGRect(x: 0, y: 1252, width: CW, height: 168), 0, paving)
    pStrokeD(c, [CGPoint(x: 0, y: 1252), CGPoint(x: CW, y: 1252)], 9, pavingD)
    for k in 0..<8 {
        let x = CGFloat(k) * 152 + 44
        pStrokeD(c, [CGPoint(x: x, y: 1264), CGPoint(x: x - 34, y: 1360)], 5, pavingD)
    }
    pStrokeD(c, [CGPoint(x: 0, y: 1312), CGPoint(x: CW, y: 1312)], 5, pavingD)
    pStrokeD(c, [CGPoint(x: 0, y: 1372), CGPoint(x: CW, y: 1372)], 5, pavingD)
    c.restoreGState()

    let sq = CGRect(x: 460, y: 1236, width: 320, height: 104)
    let crease = ease(q(f, 39, 22))
    let fold = easeIO(q(f, 63, 39))            // the near flap, and the master for the creases
    let foldSide = easeIO(q(f, 69, 34))
    let foldBack = easeIO(q(f, 74, 32))
    let roofP = back(q(f, 104, 24), 1.7)
    let winP = ease(q(f, 116, 16))

    // the creases snap into the paving
    if crease > 0.02 && fold < 0.98 {
        let a = 1 - fold
        c.saveGState(); c.setAlpha(a)
        let cx = sq.midX, cy = sq.midY
        let hw = sq.width / 2 * crease, hh = sq.height / 2 * crease
        pDashD(c, CGPoint(x: cx - hw, y: cy - hh), CGPoint(x: cx + hw, y: cy - hh), 6, ink,
               on: 20, off: 16, phase: CGFloat(f) * 1.4)
        pDashD(c, CGPoint(x: cx - hw, y: cy + hh), CGPoint(x: cx + hw, y: cy + hh), 6, ink,
               on: 20, off: 16, phase: CGFloat(f) * 1.4)
        pDashD(c, CGPoint(x: cx - hw, y: cy - hh), CGPoint(x: cx - hw, y: cy + hh), 6, ink,
               on: 20, off: 16, phase: CGFloat(f) * 1.4)
        pDashD(c, CGPoint(x: cx + hw, y: cy - hh), CGPoint(x: cx + hw, y: cy + hh), 6, ink,
               on: 20, off: 16, phase: CGFloat(f) * 1.4)
        c.restoreGState()
    }

    // the heart lifts off the paving, then the walls close over it
    let lift = ease(q(f, 39, 26))
    if fold < 0.72 {
        let hy = pLerpD(1240, 1120, lift)
        c.saveGState(); c.setAlpha(1 - max(0, (fold - 0.4) / 0.32))
        pHeartD(c, CGPoint(x: 620, y: hy), 44 + pulse(q(f, 39, 40)) * 8, pink)
        c.restoreGState()
    }

    // four flaps hinge up on the creases and meet at the top
    if fold > 0.005 {
        // the near flap goes up behind everything
        pFlapD(c, hinge: (CGPoint(x: sq.minX, y: sq.maxY), CGPoint(x: sq.maxX, y: sq.maxY)),
               flat: (CGPoint(x: sq.minX + 40, y: sq.maxY + 250), CGPoint(x: sq.maxX - 40, y: sq.maxY + 250)),
               up: (CGPoint(x: sq.minX + 16, y: 1046), CGPoint(x: sq.maxX - 16, y: 1046)),
               t: fold, col: aShade(wall, 0.72))
        pFlapD(c, hinge: (CGPoint(x: sq.minX, y: sq.minY), CGPoint(x: sq.minX, y: sq.maxY)),
               flat: (CGPoint(x: sq.minX - 116, y: sq.minY + 26), CGPoint(x: sq.minX - 116, y: sq.maxY - 26)),
               up: (CGPoint(x: sq.minX + 30, y: 952), CGPoint(x: sq.minX + 30, y: 1250)),
               t: foldSide, col: aShade(wall, 0.78))
        pFlapD(c, hinge: (CGPoint(x: sq.maxX, y: sq.minY), CGPoint(x: sq.maxX, y: sq.maxY)),
               flat: (CGPoint(x: sq.maxX + 168, y: sq.minY + 22), CGPoint(x: sq.maxX + 168, y: sq.maxY - 22)),
               up: (CGPoint(x: sq.maxX - 30, y: 952), CGPoint(x: sq.maxX - 30, y: 1250)),
               t: fold, col: aShade(wall, 0.78))
        // and the far flap becomes the facade
        pFlapD(c, hinge: (CGPoint(x: sq.minX, y: sq.minY), CGPoint(x: sq.maxX, y: sq.minY)),
               flat: (CGPoint(x: sq.minX + 40, y: sq.minY - 250), CGPoint(x: sq.maxX - 40, y: sq.minY - 250)),
               up: (CGPoint(x: sq.minX, y: 940), CGPoint(x: sq.maxX, y: 940)),
               t: foldBack, col: wall)
    }

    if roofP > 0.02 {
        let ry = pLerpD(760, 940, min(1, roofP))
        sPoly(c, [CGPoint(x: 430, y: ry), CGPoint(x: 620, y: ry - 84), CGPoint(x: 810, y: ry)], roof)
        sRect(c, CGRect(x: 430, y: ry - 6, width: 380, height: 20), 10, aShade(roof, 0.82))
        sPoly(c, [CGPoint(x: 620, y: ry - 84), CGPoint(x: 620, y: ry - 40),
                  CGPoint(x: 810, y: ry)], aShade(roof, 0.86))
    }
    if winP > 0.02 {
        let s = back(min(1, winP))
        pXformD(c, CGPoint(x: 620, y: 1060), sx: s, sy: s) {
            sRect(c, CGRect(x: 548, y: 992, width: 144, height: 136), 18, oRGB("#1E3A24"))
            sRect(c, CGRect(x: 560, y: 1004, width: 120, height: 112), 12,
                  pMixD(oRGB("#7A5E1C"), glow, 0.4 + pulse(q(f, 120, 60)) * 0.6))
            pStrokeD(c, [CGPoint(x: 620, y: 1004), CGPoint(x: 620, y: 1116)], 7, oRGB("#1E3A24"))
            pStrokeD(c, [CGPoint(x: 560, y: 1060), CGPoint(x: 680, y: 1060)], 7, oRGB("#1E3A24"))
        }
        c.saveGState(); c.setAlpha(0.9)
        pHeartD(c, CGPoint(x: 620, y: 1052), 30 + sin(CGFloat(f) * 0.16) * 4, pink)
        c.restoreGState()
        c.saveGState(); c.setAlpha(0.16 + pulse(q(f, 120, 60)) * 0.14)
        aRays(c, at: CGPoint(x: 620, y: CH - 1060), count: 14, radius: 330, colour: glow)
        c.restoreGState()
    }

    // the pair crosses the whole frame and nothing reacts to them
    let t = CGFloat(f) / CGFloat(FRAMES8 - 1)
    let x1 = -110 + 1300 * t, x2 = x1 + 128
    let mid = (x1 + x2) / 2
    pPairFigureD(c, x: x1, phase: CGFloat(f) * 0.36, body: oRGB("#F5C518"), dark: ink, armTo: mid)
    pPairFigureD(c, x: x2, phase: CGFloat(f) * 0.36 + .pi, body: oRGB("#CE2B37"), dark: ink,
                 armTo: mid)
    pStrokeD(c, [CGPoint(x: mid - 22, y: 1188), CGPoint(x: mid + 22, y: 1188)], 15, ink)

    caption(c, s8(r, "line1"), f: f, at: 146)
}

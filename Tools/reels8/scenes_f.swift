// Set 8, batch F: ids 45-50.
//
//   45 matched-tokens  United Kingdom  two doors put down the identical token
//   46 shout-shrink    Zambia          volume costs you height against a fixed counter
//   47 shout-lasso     Haiti           the shout is the brake cable on a tap-tap
//   48 word-roots      Afghanistan     the thank-you is grown out of the ground you stand on
//   49 chatter-snuff   Cape Verde      the first note snuffs the room, one squiggle survives
//   50 wallet-repel    Pakistan        the banknote and the dishes have the same polarity
//
// Every prop here is a flat vector built from rects, ellipses, polys and lines. Helpers carry an
// `F` suffix so they cannot collide with the other batches.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Local helpers

/// Linear blend between two sRGB colours. Used wherever a colour is a function of a driver value
/// rather than a constant — the cooling cloth in 50, the feathered soil join in 48.
private func mixF(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let x = min(1, max(0, t))
    let p = a.components ?? [0, 0, 0, 1], r = b.components ?? [0, 0, 0, 1]
    guard p.count >= 3, r.count >= 3 else { return a }
    return CGColor(srgbRed: p[0] + (r[0] - p[0]) * x, green: p[1] + (r[1] - p[1]) * x,
                   blue: p[2] + (r[2] - p[2]) * x, alpha: a.alpha + (b.alpha - a.alpha) * x)
}

/// Quadratic bezier sample, y-DOWN like everything else in here.
private func bez2F(_ a: CGPoint, _ k: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
    let u = 1 - t
    return CGPoint(x: u * u * a.x + 2 * u * t * k.x + t * t * b.x,
                   y: u * u * a.y + 2 * u * t * k.y + t * t * b.y)
}

/// Stroke a quadratic bezier as short segments, optionally only up to `upTo`.
private func bezStrokeF(_ c: CGContext, _ a: CGPoint, _ k: CGPoint, _ b: CGPoint,
                        width: CGFloat, col: CGColor, upTo: CGFloat = 1, steps: Int = 34) {
    guard upTo > 0.01 else { return }
    var prev = a
    for i in 1...steps {
        let t = CGFloat(i) / CGFloat(steps)
        if t > upTo { break }
        let p = bez2F(a, k, b, t)
        sLine(c, prev, p, width, col)
        prev = p
    }
}

// ===========================================================================================
// MARK: - 45  matched-tokens  (United Kingdom)
// ===========================================================================================

/// A terraced front door: brick surround, fanlight, two recessed panels, letterbox and step.
/// `open` 0..1 swings the leaf away by flattening it against its hinge stile.
private func pDoorF(_ c: CGContext, x: CGFloat, top: CGFloat, w: CGFloat, h: CGFloat,
                    col: CGColor, open: CGFloat, hingeLeft: Bool) {
    sRect(c, CGRect(x: x - 36, y: top - 124, width: w + 72, height: h + 124), 10, oRGB("#4A5665"))
    sRect(c, CGRect(x: x - 18, y: top - 106, width: w + 36, height: h + 106), 8, oRGB("#606D7C"))
    // Fanlight over the door.
    sRect(c, CGRect(x: x + 4, y: top - 92, width: w - 8, height: 64), 10, oRGB("#BFD0DB"))
    sLine(c, CGPoint(x: x + w / 2, y: top - 92), CGPoint(x: x + w / 2, y: top - 28), 7,
          oRGB("#606D7C"))
    // A lit hallway behind the leaf, so an open door is warm light rather than a black hole.
    sRect(c, CGRect(x: x, y: top, width: w, height: h), 6, oRGB("#3A2A1E"))
    sRect(c, CGRect(x: x + 14, y: top + 30, width: w - 28, height: h - 30), 6, oRGB("#8A6234"))
    sRect(c, CGRect(x: x + 44, y: top + 120, width: w - 88, height: h - 120), 6, oRGB("#D69A47"))
    sRect(c, CGRect(x: x + 44, y: top + h - 86, width: w - 88, height: 86), 0, oRGB("#7A5428"))
    sEllipse(c, CGPoint(x: x + w / 2, y: top + 74), 28, 28, oRGB("#F6D77E"))

    let hinge = hingeLeft ? x : x + w
    c.saveGState()
    c.translateBy(x: hinge, y: 0)
    c.scaleBy(x: max(0.22, 1 - open * 0.78), y: 1)
    c.translateBy(x: -hinge, y: 0)
    sRect(c, CGRect(x: x, y: top, width: w, height: h), 6, col)
    sRect(c, CGRect(x: x, y: top, width: w, height: 16), 6, aTint(col, 0.22))
    // Panels proportional to the leaf, so the door can be any height.
    sRect(c, CGRect(x: x + 30, y: top + h * 0.06, width: w - 60, height: h * 0.28), 8,
          aShade(col, 0.78))
    sRect(c, CGRect(x: x + 42, y: top + h * 0.08, width: w - 84, height: h * 0.24), 6,
          aShade(col, 0.9))
    sRect(c, CGRect(x: x + 30, y: top + h * 0.46, width: w - 60, height: h * 0.44), 8,
          aShade(col, 0.78))
    sRect(c, CGRect(x: x + 42, y: top + h * 0.48, width: w - 84, height: h * 0.40), 6,
          aShade(col, 0.9))
    sRect(c, CGRect(x: x + w / 2 - 72, y: top + h * 0.375, width: 144, height: 30), 15,
          oRGB("#D9B45C"))
    sEllipse(c, CGPoint(x: hingeLeft ? x + w - 46 : x + 46, y: top + h * 0.40), 20, 20,
             oRGB("#D9B45C"))
    c.restoreGState()

    // The step, always in front of the leaf so an open door still has somewhere to put a token.
    sRect(c, CGRect(x: x - 50, y: top + h, width: w + 100, height: 62), 8, oRGB("#C7CFD7"))
    sRect(c, CGRect(x: x - 50, y: top + h, width: w + 100, height: 14), 6, oRGB("#E4EAEF"))
}

/// A sash window in the terrace wall, so the brickwork between the doors is a house, not a field.
private func pSashF(_ c: CGContext, cx: CGFloat, top: CGFloat, w: CGFloat, h: CGFloat) {
    sRect(c, CGRect(x: cx - w / 2 - 16, y: top - 16, width: w + 32, height: h + 32), 6,
          oRGB("#5A6774"))
    sRect(c, CGRect(x: cx - w / 2, y: top, width: w, height: h), 4, oRGB("#22303E"))
    sRect(c, CGRect(x: cx - w / 2 + 8, y: top + 8, width: w - 16, height: h / 2 - 14), 3,
          oRGB("#8FA6BA"))
    sRect(c, CGRect(x: cx - w / 2 + 8, y: top + h / 2 + 6, width: w - 16, height: h / 2 - 14), 3,
          oRGB("#6F8698"))
    sLine(c, CGPoint(x: cx, y: top + 6), CGPoint(x: cx, y: top + h - 6), 7, oRGB("#DDE5EC"))
    sRect(c, CGRect(x: cx - w / 2 - 4, y: top + h / 2 - 9, width: w + 8, height: 18), 4,
          oRGB("#DDE5EC"))
    // Sill.
    sRect(c, CGRect(x: cx - w / 2 - 26, y: top + h + 14, width: w + 52, height: 20), 5,
          oRGB("#C7CFD7"))
    sRect(c, CGRect(x: cx - w / 2 - 26, y: top + h + 14, width: w + 52, height: 7), 4,
          oRGB("#E4EAEF"))
}

/// The token. Both of these must be visibly the same object, so this takes no variation at all.
private func pPillF(_ c: CGContext, cx: CGFloat, cy: CGFloat, s: CGFloat) {
    guard s > 0.04 else { return }
    let w = 196 * s, h = 80 * s
    aSticker(c, CGPath(roundedRect: CGRect(x: cx - w / 2, y: CH - cy - h / 2, width: w, height: h),
                       cornerWidth: h / 2, cornerHeight: h / 2, transform: nil),
             fill: oRGB("#FFF3DC"), rim: oRGB("#2A1B14"), width: 9 * s, drop: 11 * s)
    sRect(c, CGRect(x: cx - w * 0.28, y: cy - h * 0.1, width: w * 0.56, height: h * 0.2),
          h * 0.1, oRGB("#B9A88A"))
    sEllipse(c, CGPoint(x: cx - w * 0.30, y: cy - h * 0.22), 7 * s, 7 * s, oRGB("#B9A88A"))
    sEllipse(c, CGPoint(x: cx + w * 0.30, y: cy - h * 0.22), 7 * s, 7 * s, oRGB("#B9A88A"))
}

private func pHeartF(_ c: CGContext, cx: CGFloat, cy: CGFloat, w: CGFloat, col: CGColor) {
    let r = w * 0.27
    sEllipse(c, CGPoint(x: cx - r, y: cy - r * 0.5), r, r, col)
    sEllipse(c, CGPoint(x: cx + r, y: cy - r * 0.5), r, r, col)
    sPoly(c, [CGPoint(x: cx - w * 0.5, y: cy - r * 0.28), CGPoint(x: cx + w * 0.5, y: cy - r * 0.28),
              CGPoint(x: cx, y: cy + w * 0.52)], col)
    sEllipse(c, CGPoint(x: cx - r * 1.1, y: cy - r * 0.9), r * 0.28, r * 0.28,
             oRGB("#FFFFFF", 0.55))
}

private func pThermoF(_ c: CGContext, cx: CGFloat, cy: CGFloat, h: CGFloat, col: CGColor) {
    let w = h * 0.2
    sRect(c, CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h * 0.82), w / 2,
          oRGB("#F2EFE6"))
    sEllipse(c, CGPoint(x: cx, y: cy + h * 0.36), w * 0.78, w * 0.78, col)
    sRect(c, CGRect(x: cx - w * 0.17, y: cy - h * 0.24, width: w * 0.34, height: h * 0.62),
          w * 0.17, col)
    for i in 0..<5 {
        let y = cy - h * 0.34 + CGFloat(i) * h * 0.12
        sLine(c, CGPoint(x: cx + w * 0.24, y: y), CGPoint(x: cx + w * 0.46, y: y), 5,
              oRGB("#9C958A"))
    }
}

private func pPlasterF(_ c: CGContext, cx: CGFloat, cy: CGFloat, w: CGFloat, col: CGColor) {
    let h = w * 0.34
    c.saveGState()
    c.translateBy(x: cx, y: CH - cy); c.rotate(by: -0.22); c.translateBy(x: -cx, y: -(CH - cy))
    sRect(c, CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h), h * 0.42, col)
    sRect(c, CGRect(x: cx - w * 0.17, y: cy - h * 0.42, width: w * 0.34, height: h * 0.84), 8,
          aTint(col, 0.5))
    for i in 0..<4 {
        for j in 0..<2 {
            sEllipse(c, CGPoint(x: cx - w * 0.11 + CGFloat(i) * w * 0.073,
                                y: cy - h * 0.16 + CGFloat(j) * h * 0.32), 4, 4, aShade(col, 0.7))
        }
    }
    c.restoreGState()
}

func sceneMatchedTokens(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#DF1D34")
    ground(c, deep: oRGB("#32404F"), accent: oRGB("#8FA1B1"), f: f, pattern: .grid, rays: false)

    let pave: CGFloat = 1330, doorTop: CGFloat = 700, doorH: CGFloat = 630, doorW: CGFloat = 296
    let lx: CGFloat = 54, rx: CGFloat = 730
    let lcx = lx + doorW / 2, rcx = rx + doorW / 2
    let restY: CGFloat = pave - 44

    // Eaves, then the brick band, then the pavement, kerb and road.
    sRect(c, CGRect(x: 0, y: 500, width: CW, height: pave - 500), 0, oRGB("#3C4B5B"))
    for row in 0..<12 {
        let y = 512 + CGFloat(row) * 74
        sLine(c, CGPoint(x: 0, y: y), CGPoint(x: CW, y: y), 4, oRGB("#46566A"))
        var bx: CGFloat = row % 2 == 0 ? -40 : -110
        while bx < CW {
            sLine(c, CGPoint(x: bx, y: y), CGPoint(x: bx, y: y + 74), 4, oRGB("#46566A", 0.6))
            bx += 140
        }
    }
    // The gutter and fascia sitting on top of the brickwork.
    sRect(c, CGRect(x: 0, y: 500, width: CW, height: 32), 0, oRGB("#55636F"))
    sRect(c, CGRect(x: 0, y: 492, width: CW, height: 18), 0, oRGB("#6C7A87"))

    headline(c, s8(r, "headline"), f: f)

    // Two narrow sash windows, mirrored about the centre, so the wall between the doors is a
    // house rather than a field. They sit clear of both door surrounds and of the centre line.
    pSashF(c, cx: 462, top: 758, w: 104, h: 252)
    pSashF(c, cx: 618, top: 758, w: 104, h: 252)

    // Pavement, kerb, gutter and road: the street continues to the bottom of the frame.
    sRect(c, CGRect(x: 0, y: pave, width: CW, height: CH - pave), 0, oRGB("#8A94A0"))
    sRect(c, CGRect(x: 0, y: pave, width: CW, height: 16), 0, oRGB("#A9B3BE"))
    // Paving slabs, widening as they come forward.
    for row in 0..<4 {
        let y = pave + 58 + CGFloat(row) * 62
        sLine(c, CGPoint(x: 0, y: y), CGPoint(x: CW, y: y), 5, oRGB("#79838F"))
    }
    for i in 0...8 {
        let x = CGFloat(i) * 140 - 40
        sLine(c, CGPoint(x: x, y: pave + 16), CGPoint(x: x - 84, y: 1560), 5, oRGB("#79838F"))
    }
    sRect(c, CGRect(x: 0, y: 1556, width: CW, height: 34), 0, oRGB("#B4BDC7"))
    sRect(c, CGRect(x: 0, y: 1556, width: CW, height: 12), 0, oRGB("#D2D9E0"))
    sRect(c, CGRect(x: 0, y: 1590, width: CW, height: CH - 1590), 0, oRGB("#454F59"))
    sRect(c, CGRect(x: 0, y: 1590, width: CW, height: 14), 0, oRGB("#5B6570"))
    // Double yellow lines, and a drain in the gutter.
    sRect(c, CGRect(x: 0, y: 1612, width: CW, height: 11), 0, oRGB("#D9B45C"))
    sRect(c, CGRect(x: 0, y: 1634, width: CW, height: 11), 0, oRGB("#D9B45C"))
    sRect(c, CGRect(x: 470, y: 1568, width: 140, height: 26), 5, oRGB("#3A434C"))
    for k in 0..<5 {
        sLine(c, CGPoint(x: 482 + CGFloat(k) * 30, y: 1572), CGPoint(x: 482 + CGFloat(k) * 30, y: 1590),
              6, oRGB("#6D7681"))
    }

    // Railings along the pavement between the two steps: symmetric, and they fill the near band.
    let rail = ease(q(f, 10, 24))
    if rail > 0.01 {
        c.saveGState(); c.setAlpha(rail)
        sRect(c, CGRect(x: 366, y: 1156, width: 348, height: 16), 7, oRGB("#1B2733"))
        sRect(c, CGRect(x: 366, y: 1250, width: 348, height: 11), 5, oRGB("#1B2733"))
        var rxr: CGFloat = 380
        while rxr <= 702 {
            sLine(c, CGPoint(x: rxr, y: 1148), CGPoint(x: rxr, y: pave), 12, oRGB("#1B2733"))
            sEllipse(c, CGPoint(x: rxr, y: 1140), 11, 11, oRGB("#1B2733"))
            rxr += 46
        }
        c.restoreGState()
    }

    // The centre line: the whole point is that the frame is a mirror, so say so.
    let cl = ease(q(f, 14, 26))
    c.saveGState(); c.setAlpha(0.34 * cl)
    var yy: CGFloat = 470
    while yy < pave + 220 {
        sLine(c, CGPoint(x: CW / 2, y: yy), CGPoint(x: CW / 2, y: min(pave + 220, yy + 22)), 5, INK)
        yy += 40
    }
    c.restoreGState()

    // Doors. Left leads, right follows exactly twelve frames later, frame for frame.
    let lOpen = ease(q(f, 30, 15)) - ease(q(f, 164, 16))
    var rOpen = ease(q(f, 42, 15)) - ease(q(f, 120, 14)) + ease(q(f, 134, 15)) - ease(q(f, 164, 16))
    rOpen = min(1, max(0, rOpen))
    pDoorF(c, x: lx, top: doorTop, w: doorW, h: doorH, col: accent,
           open: min(1, max(0, lOpen)), hingeLeft: true)
    pDoorF(c, x: rx, top: doorTop, w: doorW, h: doorH, col: oRGB("#1E2E52"),
           open: rOpen, hingeLeft: false)

    // Each token is lowered from the doorway to its step. Identical curve, identical distance.
    func tokenY(_ start: Int) -> CGFloat {
        let p = ease(q(f, start, 17))
        return 1010 + (restY - 1010) * p
    }
    let lPlaced = f >= 45
    if lPlaced { pPillF(c, cx: lcx, cy: min(restY, tokenY(45)), s: 1) }

    // Right hand side: token, then the tower that breaks the mirror, then the repeat.
    let squash = q(f, 102, 24)
    let towerLive = f >= 66 && f < 126
    let rFirst = f >= 57 && f < 126
    let rSecond = f >= 150

    if rFirst || rSecond {
        let sc: CGFloat = rSecond ? 1 : (1 - ease(squash))
        let base = rSecond ? min(restY, tokenY(150)) : min(restY, tokenY(57))
        pPillF(c, cx: rcx, cy: base, s: max(0.001, sc))
    }

    if towerLive {
        // A warmer, softer palette: this stack is visibly a different kind of thing.
        let sq = 1 - ease(squash)
        c.saveGState()
        c.translateBy(x: 0, y: CH - restY)
        c.scaleBy(x: 1 + ease(squash) * 0.25, y: max(0.001, sq))
        c.translateBy(x: 0, y: -(CH - restY))
        c.setAlpha(min(1, (1 - squash) * 1.6))
        let wob1 = wob(q(f, 66, 60), 26, 3.2) * (1 - squash)
        // A cool shadow band so the warm stack reads against the warm hallway behind it.
        sRect(c, CGRect(x: rcx - 128, y: 610, width: 256, height: restY - 610), 26,
              oRGB("#1B2530", 0.66))
        let items: [(CGFloat, CGFloat, Int)] = [(restY - 130, 214, 0), (restY - 360, 380, 1),
                                                (restY - 596, 180, 2)]
        for (cy, size, kind) in items {
            let appear = back(q(f, 66 + kind * 13, 16))
            guard appear > 0.02 else { continue }
            let dx = wob1 * (restY - cy) / 460 + sin(CGFloat(f) * 0.22 + CGFloat(kind)) * 7
            c.saveGState()
            c.translateBy(x: rcx + dx, y: CH - cy)
            c.scaleBy(x: appear, y: appear)
            c.translateBy(x: -(rcx + dx), y: -(CH - cy))
            switch kind {
            case 0: pHeartF(c, cx: rcx + dx, cy: cy, w: size, col: oRGB("#F0736B"))
            case 1: pThermoF(c, cx: rcx + dx, cy: cy, h: size, col: oRGB("#E8A33D"))
            default: pPlasterF(c, cx: rcx + dx, cy: cy, w: size * 2.4, col: oRGB("#EBC79A"))
            }
            c.restoreGState()
        }
        c.restoreGState()
        // The flattening line it leaves behind.
        if squash > 0.6 {
            let w = 300 * (squash - 0.6) / 0.4
            sRect(c, CGRect(x: rcx - w / 2, y: restY - 6, width: w, height: 10), 5,
                  oRGB("#EBC79A", CGFloat(1 - squash) * 3))
        }
    }

    // The level line: proof the two tokens sit at exactly the same height.
    if lPlaced && rSecond {
        let p = ease(q(f, 172, 20))
        c.saveGState(); c.setAlpha(0.5 * p)
        sLine(c, CGPoint(x: lcx + 116, y: restY),
              CGPoint(x: lcx + 116 + (rcx - lcx - 232) * p, y: restY), 4, INK)
        for x in [lcx, rcx] {
            sLine(c, CGPoint(x: x, y: restY - 74), CGPoint(x: x, y: restY - 50), 4, INK)
        }
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 150)
}

// ===========================================================================================
// MARK: - 46  shout-shrink  (Zambia)
// ===========================================================================================

/// The counter: one hard horizontal that never moves for six seconds. It is the ruler.
private func pCounterF(_ c: CGContext, top: CGFloat, floor: CGFloat, green: CGColor) {
    // Front face is near-black, so the edge itself is the brightest line in the frame.
    sRect(c, CGRect(x: 0, y: top + 56, width: CW, height: floor - top - 56), 0, oRGB("#0E2411"))
    sRect(c, CGRect(x: 0, y: top + 56, width: CW, height: 26), 0, oRGB("#07160A"))
    sRect(c, CGRect(x: 0, y: top, width: CW, height: 56), 0, green)
    sRect(c, CGRect(x: 0, y: top, width: CW, height: 16), 0, oRGB("#F3E9D2"))
    sRect(c, CGRect(x: 0, y: floor - 40, width: CW, height: 40), 0, oRGB("#050D06"))
    // Panelling on the front face, plus the hinged flap at the right hand end.
    for i in 0..<6 {
        let x = 40 + CGFloat(i) * 172
        sRect(c, CGRect(x: x, y: top + 116, width: 132, height: floor - top - 210), 10,
              oRGB("#153118"))
    }
    sLine(c, CGPoint(x: 900, y: top + 86), CGPoint(x: 900, y: floor - 46), 7, oRGB("#1E4522"))
}

/// A covered plate: domed lid, copper rim, a knob on top.
private func pPlateF(_ c: CGContext, cx: CGFloat, base: CGFloat, s: CGFloat) {
    let w = 190 * s
    sEllipse(c, CGPoint(x: cx, y: base + 6 * s), w * 0.58, 12 * s, oRGB("#000000", 0.3))
    sEllipse(c, CGPoint(x: cx, y: base), w * 0.56, 16 * s, oRGB("#F1E4CC"))
    // Dome.
    c.saveGState()
    c.addRect(CGRect(x: cx - w, y: CH - base, width: w * 2, height: 200 * s)); c.clip()
    sEllipse(c, CGPoint(x: cx, y: base), w * 0.5, 74 * s, oRGB("#D9DCDE"))
    sEllipse(c, CGPoint(x: cx - w * 0.16, y: base - 22 * s), w * 0.13, 30 * s, oRGB("#FFFFFF", 0.5))
    c.restoreGState()
    sRect(c, CGRect(x: cx - w * 0.52, y: base - 14 * s, width: w * 1.04, height: 14 * s),
          7 * s, oRGB("#C1793C"))
    sRect(c, CGRect(x: cx - 9 * s, y: base - 92 * s, width: 18 * s, height: 22 * s), 8 * s,
          oRGB("#C1793C"))
    sEllipse(c, CGPoint(x: cx, y: base - 96 * s), 17 * s, 12 * s, oRGB("#DE944F"))
}

/// A shout: straight strokes flicking outward. Alive for two frames, never travels, never lands.
private func pShoutF(_ c: CGContext, at p: CGPoint, s: CGFloat, age: CGFloat, col: CGColor) {
    let n = 6
    for i in 0..<n {
        let a = -0.85 + CGFloat(i) * (1.7 / CGFloat(n - 1))
        let r0 = (46 + sRnd(i * 7) * 16) * s * (1 + age * 0.5)
        let r1 = r0 + (78 + sRnd(i * 13) * 44) * s * (1 + age)
        sLine(c, CGPoint(x: p.x + cos(a) * r0, y: p.y + sin(a) * r0),
              CGPoint(x: p.x + cos(a) * r1, y: p.y + sin(a) * r1), 15 * s, col)
    }
}

func sceneShoutShrink(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#183F12"), accent = c8(r, "accent", "#25D809")
    ground(c, deep: deep, accent: accent, f: f, pattern: .stripes, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let top: CGFloat = 1058, floor: CGFloat = 1388
    let green = oRGB("#1B7A2E")

    // Floor first, then the counter, then Ollie in front of it.
    sRect(c, CGRect(x: 0, y: floor, width: CW, height: CH - floor), 0, oRGB("#2A2118"))
    sRect(c, CGRect(x: 0, y: floor, width: CW, height: 10), 0, oRGB("#3E3223"))
    // A pool of lamplight on the boards, so the near floor is lit rather than flat.
    for k in 0..<6 {
        sEllipse(c, CGPoint(x: 540, y: 1520), 200 + CGFloat(k) * 86, 60 + CGFloat(k) * 26,
                 oRGB("#E8C46A", 0.05))
    }
    for i in 0..<11 {
        sLine(c, CGPoint(x: CGFloat(i) * 140 - 20, y: floor + 10),
              CGPoint(x: CGFloat(i) * 140 - 200, y: CH), 6, oRGB("#3C2F21"))
    }
    for row in 0..<3 {
        let y = floor + 74 + CGFloat(row) * 98
        sLine(c, CGPoint(x: 0, y: y), CGPoint(x: CW, y: y), 5, oRGB("#3C2F21"))
    }
    // Back bar: shelves, bottles and a pendant lamp, so the upper half is a room not a field.
    sRect(c, CGRect(x: 70, y: 470, width: 940, height: 452), 16, oRGB("#123C18"))
    sRect(c, CGRect(x: 70, y: 470, width: 940, height: 18), 8, oRGB("#1E5C26"))
    for shelf in 0..<3 {
        let sy = 578 + CGFloat(shelf) * 124
        sRect(c, CGRect(x: 98, y: sy, width: 884, height: 15), 7, oRGB("#2A6B32"))
        for b in 0..<11 {
            let bx = 130 + CGFloat(b) * 80
            let bh = 58 + sRnd(shelf * 17 + b * 5) * 38
            let cols = ["#C8873A", "#E0B45E", "#8FB06A", "#B85C3A", "#D8CBA6"]
            let col = oRGB(cols[(b + shelf) % cols.count])
            sRect(c, CGRect(x: bx, y: sy - bh, width: 38, height: bh), 8, col)
            sRect(c, CGRect(x: bx + 13, y: sy - bh - 22, width: 12, height: 24), 4,
                  aShade(col, 0.8))
        }
    }
    // Back wall panelling below the shelves, so the band down to the counter is a room.
    sRect(c, CGRect(x: 0, y: 922, width: CW, height: top - 922), 0, oRGB("#10310F"))
    for i in 0..<9 {
        sRect(c, CGRect(x: 26 + CGFloat(i) * 118, y: 940, width: 82, height: top - 962), 8,
              oRGB("#164018"))
    }
    let swing = sin(CGFloat(f) * 0.045) * 10
    sLine(c, CGPoint(x: 540, y: 400), CGPoint(x: 540 + swing, y: 556), 6, oRGB("#0B2410"))
    sPoly(c, [CGPoint(x: 540 + swing - 82, y: 640), CGPoint(x: 540 + swing + 82, y: 640),
              CGPoint(x: 540 + swing + 36, y: 556), CGPoint(x: 540 + swing - 36, y: 556)],
          oRGB("#E8C46A"))
    sEllipse(c, CGPoint(x: 540 + swing, y: 646), 66, 17, oRGB("#FFF0C4"))

    pCounterF(c, top: top, floor: floor, green: green)

    // The scale ladder. Four shouts, four notches, and the last one is a cliff.
    let shouts = [30, 46, 62, 78]
    let steps: [CGFloat] = [1.42, 1.30, 1.18, 1.06, 0.58]
    var idx = 0
    for (k, sf) in shouts.enumerated() where f >= sf { idx = k + 1 }
    var sc = steps[idx]
    // One slow smooth ramp back, visibly far slower than any of the snaps down.
    if f >= 100 { sc = steps[4] + (steps[0] - steps[4]) * easeIO(q(f, 100, 40)) }
    let headY = floor - 310 * sc

    // Notch ticks up the left margin, one per lost notch.
    for k in 0..<4 where f >= shouts[k] {
        let a = ease(q(f, shouts[k], 8))
        let y = floor - 310 * steps[k + 1]
        c.saveGState(); c.setAlpha(0.75 * a)
        sLine(c, CGPoint(x: 34, y: y), CGPoint(x: 132, y: y), 9, oRGB("#F03B12"))
        var dx: CGFloat = 148
        while dx < 300 {
            sLine(c, CGPoint(x: dx, y: y), CGPoint(x: dx + 16, y: y), 5, oRGB("#F3E9D2", 0.5))
            dx += 30
        }
        c.restoreGState()
    }

    // The plate. Motionless on the counter until the very end, when it comes to him.
    let slide = easeIO(q(f, 138, 30))
    let plateX = 850 + (806 - 850) * slide
    pPlateF(c, cx: plateX, base: top + 4, s: 1.16)

    var squashV: CGFloat = 0
    for sf in shouts where f >= sf && f < sf + 5 { squashV = 0.3 * (1 - CGFloat(f - sf) / 5) }
    let expr: OllieExpr = f < 96 ? .shocked : (f < 138 ? .worried : .happy)
    let pose: OlliePose = (f >= 82 && f < 100) ? .armsUp : (f >= 168 ? .presentRight : .idle)
    ollie(c, feet: CGPoint(x: 392, y: floor), scale: sc, expr: expr, pose: pose,
          lean: f < 96 ? 0.06 : 0, blink: blinkOf(f),
          look: CGPoint(x: f >= 138 ? 0.5 : 0.2, y: 0),
          squash: squashV, rim: RIM_L, canvasHeight: CH)

    // Shouts last two frames each, so the sound is never an object in the world.
    for sf in shouts where f >= sf && f < sf + 3 {
        let age = CGFloat(f - sf) / 3
        let pre = steps[shouts.firstIndex(of: sf)!]
        c.saveGState(); c.setAlpha(1 - age * 0.6)
        pShoutF(c, at: CGPoint(x: 392 + 130 * pre, y: floor - 250 * pre), s: pre, age: age,
                col: oRGB("#F03B12"))
        c.restoreGState()
    }

    // A held stillness needs a pulse of its own, so the counter edge glints as he grows back.
    if f >= 100 && f < 142 {
        let g = pulse(q(f, 100, 42))
        c.saveGState(); c.setAlpha(0.5 * g)
        sRect(c, CGRect(x: 0, y: top, width: CW, height: 12), 0, oRGB("#FFF6EC"))
        c.restoreGState()
    }
    // Head-height marker against the fixed edge.
    c.saveGState(); c.setAlpha(0.4)
    sLine(c, CGPoint(x: 150, y: headY), CGPoint(x: 300, y: headY), 4, INK)
    c.restoreGState()

    caption(c, s8(r, "line1"), f: f, at: 148)
}

// ===========================================================================================
// MARK: - 47  shout-lasso  (Haiti)
// ===========================================================================================

/// A tap-tap in profile: painted canopy panels, open sides, a rear door, a stub nose.
private func pTapTapF(_ c: CGContext, rear rx: CGFloat, base by: CGFloat, len L: CGFloat,
                      blue: CGColor, red: CGColor, doorOpen: CGFloat, tilt: CGFloat) {
    let pivot = CGPoint(x: rx + L - 120, y: by - 52)
    c.saveGState()
    c.translateBy(x: pivot.x, y: CH - pivot.y); c.rotate(by: tilt)
    c.translateBy(x: -pivot.x, y: -(CH - pivot.y))

    // Wheels.
    for wx in [rx + 130, rx + L - 120] {
        sEllipse(c, CGPoint(x: wx, y: by - 52), 54, 54, oRGB("#1A1A1F"))
        sEllipse(c, CGPoint(x: wx, y: by - 52), 24, 24, oRGB("#E9E2D2"))
        sEllipse(c, CGPoint(x: wx, y: by - 52), 9, 9, oRGB("#8B8578"))
    }
    // Bed and body.
    sRect(c, CGRect(x: rx, y: by - 330, width: L, height: 260), 16, blue)
    sRect(c, CGRect(x: rx, y: by - 140, width: L, height: 70), 12, red)
    sRect(c, CGRect(x: rx, y: by - 156, width: L, height: 18), 8, oRGB("#F6D33C"))
    // Nose.
    sRect(c, CGRect(x: rx + L - 190, y: by - 268, width: 190, height: 200), 18, red)
    sRect(c, CGRect(x: rx + L - 170, y: by - 250, width: 116, height: 82), 12, oRGB("#BFE0EF"))
    sRect(c, CGRect(x: rx + L - 22, y: by - 132, width: 30, height: 34), 8, oRGB("#F6D33C"))
    // Open sides: bench passengers reduced to three cream blocks.
    for i in 0..<3 {
        sRect(c, CGRect(x: rx + 106 + CGFloat(i) * 122, y: by - 300, width: 90, height: 128), 12,
              oRGB("#12233C"))
        sEllipse(c, CGPoint(x: rx + 151 + CGFloat(i) * 122, y: by - 246), 30, 32,
                 oRGB("#E9C9A0"))
    }
    // Painted canopy with pattern bands.
    sRect(c, CGRect(x: rx - 14, y: by - 424, width: L - 130, height: 96), 14, red)
    sRect(c, CGRect(x: rx - 14, y: by - 424, width: L - 130, height: 26), 12, oRGB("#F6D33C"))
    for i in 0..<7 {
        let x = rx + 6 + CGFloat(i) * ((L - 150) / 7)
        sPoly(c, [CGPoint(x: x, y: by - 386), CGPoint(x: x + 26, y: by - 358),
                  CGPoint(x: x + 52, y: by - 386), CGPoint(x: x + 52, y: by - 344),
                  CGPoint(x: x + 26, y: by - 372), CGPoint(x: x, y: by - 344)],
              oRGB("#FFF6EC"))
    }
    // Canopy posts.
    for i in 0..<4 {
        let x = rx + 24 + CGFloat(i) * ((L - 180) / 3)
        sLine(c, CGPoint(x: x, y: by - 328), CGPoint(x: x, y: by - 300), 12, blue)
    }
    // Rear door, hinged at the rear edge.
    sRect(c, CGRect(x: rx + 6, y: by - 316, width: 96, height: 232), 10, oRGB("#0E1A2C"))
    c.saveGState()
    c.translateBy(x: rx + 6, y: 0); c.scaleBy(x: max(0.06, 1 - doorOpen * 0.94), y: 1)
    c.translateBy(x: -(rx + 6), y: 0)
    sRect(c, CGRect(x: rx + 6, y: by - 316, width: 96, height: 232), 10, aShade(blue, 0.86))
    sRect(c, CGRect(x: rx + 22, y: by - 300, width: 64, height: 76), 8, oRGB("#F6D33C"))
    sEllipse(c, CGPoint(x: rx + 82, y: by - 200), 9, 9, oRGB("#F6D33C"))
    c.restoreGState()
    // Rear bumper — this is what gets hooked.
    sRect(c, CGRect(x: rx - 20, y: by - 112, width: 96, height: 34), 10, oRGB("#F6D33C"))
    c.restoreGState()
}

/// A syllable of the shout, made physical.
private func pLinkF(_ c: CGContext, at p: CGPoint, text: String, s: CGFloat, rot: CGFloat) {
    guard s > 0.05 else { return }
    let w = 116 * s, h = 74 * s
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot); c.translateBy(x: -p.x, y: -(CH - p.y))
    aSticker(c, CGPath(roundedRect: CGRect(x: p.x - w / 2, y: CH - p.y - h / 2, width: w, height: h),
                       cornerWidth: 18 * s, cornerHeight: 18 * s, transform: nil),
             fill: oRGB("#F6D33C"), rim: oRGB("#2A1B14"), width: 7 * s, drop: 7 * s)
    let fo = sFont(38 * s, .heavy)
    sText(c, text, fo, oRGB("#2A1B14"), cx: p.x, top: p.y - 24 * s, width: w * 1.6)
    c.restoreGState()
}

private func pDustF(_ c: CGContext, at p: CGPoint, t: CGFloat) {
    guard t > 0, t < 1 else { return }
    for i in 0..<9 {
        let a = 3.4 + sRnd(i * 5) * 1.6
        let d = (30 + sRnd(i * 11) * 150) * t
        let rr = (18 + sRnd(i * 3) * 30) * (0.5 + t)
        sEllipse(c, CGPoint(x: p.x + cos(a) * d, y: p.y - abs(sin(a)) * d * 0.55 - 20 * t),
                 rr, rr * 0.72, oRGB("#C9BFAE", (1 - t) * 0.6))
    }
}

func sceneShoutLasso(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3F1219"), accent = c8(r, "accent", "#E81E3B")
    ground(c, deep: deep, accent: accent, f: f, pattern: .chevron, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    // The street reads top to bottom: skyline, far pavement, road, near kerb, near pavement.
    let farEdge: CGFloat = 980       // where the road meets the far pavement
    let busBase: CGFloat = 1318      // where the tap-tap's wheels sit
    let nearKerb: CGFloat = 1408     // front edge of the road

    let cols = ["#2B3E55", "#3A4F63", "#243449", "#41566B", "#2F4257", "#37485E"]
    for i in 0..<6 {
        let bx = -30 + CGFloat(i) * 195
        let bh = 320 + sRnd(i * 9) * 250
        sRect(c, CGRect(x: bx, y: farEdge - 46 - bh, width: 176, height: bh), 6, oRGB(cols[i]))
        sRect(c, CGRect(x: bx, y: farEdge - 46 - bh, width: 176, height: 22), 4,
              aTint(oRGB(cols[i]), 0.2))
        // A roof tank or a stair box, so the skyline is not a row of identical bars.
        if i % 2 == 0 {
            sRect(c, CGRect(x: bx + 40, y: farEdge - 92 - bh, width: 62, height: 48), 6,
                  aShade(oRGB(cols[i]), 0.8))
        }
        for wy in 0..<Int(bh / 96) {
            for wx in 0..<3 {
                let lit = sRnd(i * 31 + wy * 7 + wx * 3) > 0.55
                sRect(c, CGRect(x: bx + 22 + CGFloat(wx) * 50,
                                y: farEdge - 46 - bh + 48 + CGFloat(wy) * 96,
                                width: 34, height: 50), 5,
                      lit ? oRGB("#E8C46A", 0.8) : oRGB("#16202E", 0.85))
            }
        }
    }
    // Far pavement and its kerb.
    sRect(c, CGRect(x: 0, y: farEdge - 48, width: CW, height: 48), 0, oRGB("#8E887E"))
    sRect(c, CGRect(x: 0, y: farEdge - 48, width: CW, height: 12), 0, oRGB("#C4BEB1"))
    sRect(c, CGRect(x: 0, y: farEdge - 12, width: CW, height: 12), 0, oRGB("#5E5A54"))

    // The road itself, from the far kerb right down to the near kerb.
    sRect(c, CGRect(x: 0, y: farEdge, width: CW, height: nearKerb - farEdge), 0, oRGB("#45464A"))
    sRect(c, CGRect(x: 0, y: farEdge, width: CW, height: 14), 0, oRGB("#54565B"))
    sRect(c, CGRect(x: 0, y: farEdge + 150, width: CW, height: 6), 0, oRGB("#3C3D41"))
    // Patches and potholes, so the tarmac is worn rather than a flat slab.
    for i in 0..<7 {
        let px = 40 + sRnd(i * 5) * 980, py = farEdge + 40 + sRnd(i * 13) * 300
        sEllipse(c, CGPoint(x: px, y: py), 34 + sRnd(i * 3) * 44, 12 + sRnd(i * 7) * 14,
                 oRGB("#3B3C40"))
    }
    // Two lane dashes: small far, big near, so the road has depth.
    for i in 0..<7 {
        sRect(c, CGRect(x: CGFloat(i) * 190 - 60 + CGFloat(f % 190), y: farEdge + 74,
                        width: 84, height: 11), 6, oRGB("#EFE6D2", 0.42))
    }
    for i in 0..<5 {
        sRect(c, CGRect(x: CGFloat(i) * 268 - 90 + CGFloat((f * 2) % 268), y: nearKerb - 58,
                        width: 148, height: 20), 10, oRGB("#EFE6D2", 0.5))
    }
    // A manhole in the near lane.
    sEllipse(c, CGPoint(x: 706, y: nearKerb - 116), 74, 26, oRGB("#3A3B3F"))
    sEllipse(c, CGPoint(x: 706, y: nearKerb - 120), 66, 22, oRGB("#4E4F54"))
    for k in 0..<4 {
        sLine(c, CGPoint(x: 660 + CGFloat(k) * 30, y: nearKerb - 132),
              CGPoint(x: 660 + CGFloat(k) * 30, y: nearKerb - 108), 6, oRGB("#3A3B3F"))
    }

    // Near kerb and the pavement the viewer is standing on.
    sRect(c, CGRect(x: 0, y: nearKerb, width: CW, height: 40), 0, oRGB("#6E6961"))
    sRect(c, CGRect(x: 0, y: nearKerb, width: CW, height: 14), 0, oRGB("#C4BEB1"))
    sRect(c, CGRect(x: 0, y: nearKerb + 40, width: CW, height: CH - nearKerb - 40), 0,
          oRGB("#8E887E"))
    for row in 0..<3 {
        let y = nearKerb + 110 + CGFloat(row) * 84
        sLine(c, CGPoint(x: 0, y: y), CGPoint(x: CW, y: y), 6, oRGB("#7A756D"))
    }
    for i in 0...7 {
        let x = CGFloat(i) * 170 - 40
        sLine(c, CGPoint(x: x, y: nearKerb + 40), CGPoint(x: x - 110, y: CH), 6, oRGB("#7A756D"))
    }
    // A drain in the near gutter.
    sRect(c, CGRect(x: 838, y: nearKerb + 6, width: 130, height: 26), 5, oRGB("#3A3B3F"))
    for k in 0..<5 {
        sLine(c, CGPoint(x: 850 + CGFloat(k) * 28, y: nearKerb + 10),
              CGPoint(x: 850 + CGFloat(k) * 28, y: nearKerb + 28), 6, oRGB("#605C56"))
    }

    // The raised kerb block Ollie stands on, at the near-left.
    let ollieFeet: CGFloat = 1258
    sRect(c, CGRect(x: 0, y: ollieFeet, width: 336, height: nearKerb + 40 - ollieFeet), 0,
          oRGB("#9A9488"))
    sRect(c, CGRect(x: 0, y: ollieFeet, width: 336, height: 16), 0, oRGB("#CFC9BC"))
    sRect(c, CGRect(x: 320, y: ollieFeet, width: 16, height: nearKerb + 40 - ollieFeet), 0,
          oRGB("#736E66"))

    let blue = oRGB("#1D5AA8"), red = accent
    let busLen: CGFloat = 720

    // Act one: it simply does not stop.
    if f < 34 {
        let rx1 = -800 + CGFloat(f) * 72
        for i in 0..<7 {
            let y = 700 + CGFloat(i) * 74
            sLine(c, CGPoint(x: rx1 - 40 - CGFloat(i) * 40, y: y),
                  CGPoint(x: rx1 - 280 - CGFloat(i) * 70, y: y), 12, oRGB("#FFF6EC", 0.35))
        }
        pTapTapF(c, rear: rx1, base: busBase, len: busLen, blue: blue, red: red, doorOpen: 0,
                 tilt: sin(CGFloat(f) * 0.7) * 0.008)
        pDustF(c, at: CGPoint(x: rx1 - 60, y: busBase - 30), t: q(f, 16, 26))
    }

    // Act two: the one he actually stops.
    let travel = easeIO(q(f, 34, 56))
    var rx2 = -760 + (400 + 760) * travel
    if f >= 90 { rx2 = 400 + 96 * ease(q(f, 90, 22)) }
    let hooked = f >= 96
    let tilt = f >= 96 ? wob(q(f, 96, 46), -0.05, 2.4) : sin(CGFloat(f) * 0.6) * 0.006
    let doorOpen = ease(q(f, 116, 22))
    if f >= 34 {
        if f < 100 {
            for i in 0..<6 {
                let y = 720 + CGFloat(i) * 78
                sLine(c, CGPoint(x: rx2 - 40, y: y), CGPoint(x: rx2 - 220, y: y), 11,
                      oRGB("#FFF6EC", 0.26 * (1 - q(f, 84, 18))))
            }
        }
        pTapTapF(c, rear: rx2, base: busBase, len: busLen, blue: blue, red: red,
                 doorOpen: doorOpen, tilt: tilt)
    }

    // The chain. It leaves his mouth, hooks the bumper, then slackens into something walkable.
    let mouth = CGPoint(x: 214, y: 1092)
    let bumper = CGPoint(x: rx2 - 4, y: busBase - 112)
    var lift: CGFloat = -420
    if f >= 96 { lift = -420 + (420 + 130) * easeIO(q(f, 96, 44)) }
    let ctrl = CGPoint(x: (mouth.x + bumper.x) / 2, y: (mouth.y + bumper.y) / 2 + lift)

    let syll = ["MÈ", "SI", "AN", "PIL"]
    if f >= 60 {
        // How far along the chain the leading link has got.
        var lead: CGFloat = 0
        for k in 0..<4 {
            let p = ease(q(f, 60 + k * 7, 20))
            lead = max(lead, (0.25 + 0.25 * CGFloat(k)) * p)
        }
        if hooked { lead = 1 }
        bezStrokeF(c, mouth, ctrl, bumper, width: 17, col: oRGB("#F6D33C"), upTo: lead)
        // Once he is walking the chain the links step aside; a gangway, not a sentence.
        c.saveGState(); c.setAlpha(1 - ease(q(f, 146, 16)))
        for k in 0..<4 {
            let launched = q(f, 60 + k * 7, 20)
            guard launched > 0 else { continue }
            let slot = 0.22 + 0.26 * CGFloat(k)
            let t = hooked ? slot : slot * ease(launched)
            let p = bez2F(mouth, ctrl, bumper, t)
            let n = bez2F(mouth, ctrl, bumper, min(1, t + 0.06))
            pLinkF(c, at: p, text: syll[k], s: 1.16,
                   rot: -atan2(n.y - p.y, max(0.001, n.x - p.x)))
        }
        c.restoreGState()
        if hooked {
            sEllipse(c, bumper, 24, 24, oRGB("#F6D33C"))
            sEllipse(c, bumper, 11, 11, oRGB("#2A1B14"))
        }
    }

    // Impact: the road takes a hit and dust jumps at the wheels.
    if f >= 96 && f < 118 { pDustF(c, at: CGPoint(x: rx2 + 160, y: busBase - 20), t: q(f, 96, 22)) }

    // Ollie: wave, ignored, then plant, then board along the slack.
    if f < 150 {
        let pose: OlliePose = f < 34 ? .wave : (f < 60 ? .idle : .point)
        let expr: OllieExpr = f < 34 ? .happy : (f < 44 ? .sad : (f < 96 ? .shocked : .delighted))
        ollie(c, feet: CGPoint(x: 168, y: ollieFeet), scale: 1.0, expr: expr, pose: pose,
              lean: f >= 60 && f < 96 ? -0.1 : 0, blink: blinkOf(f),
              look: CGPoint(x: 0.6, y: 0), rim: RIM_L, canvasHeight: CH)
    } else {
        let t = easeIO(q(f, 150, 42)) * 0.9
        let p = bez2F(mouth, ctrl, bumper, t)
        ollie(c, feet: CGPoint(x: p.x, y: p.y - 6 + abs(sin(CGFloat(f) * 0.42)) * 8),
              scale: 0.66, expr: .delighted, pose: .armsUp, lean: 0.12, blink: blinkOf(f),
              look: CGPoint(x: 0.6, y: 0), shadow: false, rim: RIM_L, canvasHeight: CH)
    }

    caption(c, s8(r, "line1"), f: f, at: 152)
}

// ===========================================================================================
// MARK: - 48  word-roots  (Afghanistan)
// ===========================================================================================

/// The soil band: two clays feathered into each other over 160px so neither owns the join.
private func pSoilF(_ c: CGContext, top: CGFloat, h: CGFloat, w: CGFloat, indigo: CGColor,
                    ochre: CGColor, alpha: CGFloat) {
    c.saveGState(); c.setAlpha(alpha)
    let x0 = CW / 2 - w / 2, x1 = CW / 2 + w / 2
    sRect(c, CGRect(x: x0, y: top, width: min(w, max(0, 460 - x0)), height: h), 0, indigo)
    if x1 > 620 { sRect(c, CGRect(x: 620, y: top, width: x1 - 620, height: h), 0, ochre) }
    let n = 20, sw: CGFloat = 160 / CGFloat(n)
    for i in 0..<n {
        let x = 460 + CGFloat(i) * sw
        guard x >= x0, x <= x1 else { continue }
        let t = CGFloat(i) / CGFloat(n - 1)
        sRect(c, CGRect(x: x, y: top, width: sw + 1.2, height: h), 0, mixF(indigo, ochre, t))
    }
    // Interlocking teeth: many small ones, so the join reads as feathered clay, not an arrow.
    for i in 0..<18 {
        let band = h / 18
        let y = top + CGFloat(i) * band
        let reach = 24 + sRnd(i * 7) * 52
        let mid = 540 + (sRnd(i * 13) - 0.5) * 40
        guard mid - reach >= x0, mid + reach <= x1 else { continue }
        sPoly(c, [CGPoint(x: mid, y: y), CGPoint(x: mid + reach, y: y + band * 0.5),
                  CGPoint(x: mid, y: y + band)], indigo)
        sPoly(c, [CGPoint(x: mid, y: y + band * 0.5),
                  CGPoint(x: mid - reach * 0.9, y: y + band),
                  CGPoint(x: mid, y: y + band * 1.5)], ochre)
    }
    // Topsoil crust and a few pebbles.
    sRect(c, CGRect(x: x0, y: top, width: w, height: 14), 0, oRGB("#FFFFFF", 0.16))
    for i in 0..<26 {
        let x = x0 + sRnd(i * 3) * w
        sEllipse(c, CGPoint(x: x, y: top + 40 + sRnd(i * 7) * (h - 70)),
                 5 + sRnd(i * 11) * 8, 4 + sRnd(i * 13) * 6, oRGB("#000000", 0.18))
    }
    c.restoreGState()
}

/// A stem with one leaf, rising `grow` of the way from the soil to `tipY`.
private func pStemF(_ c: CGContext, x: CGFloat, soil: CGFloat, tipY: CGFloat, grow: CGFloat,
                    col: CGColor, sway: CGFloat) {
    guard grow > 0.01 else { return }
    let top = soil + (tipY - soil) * grow
    var prev = CGPoint(x: x, y: soil)
    let steps = 16
    for i in 1...steps {
        let t = CGFloat(i) / CGFloat(steps)
        let p = CGPoint(x: x + sin(t * 2.4) * sway * t, y: soil + (top - soil) * t)
        sLine(c, prev, p, 15, col)
        prev = p
    }
    // One leaf, halfway up.
    if grow > 0.45 {
        let ly = soil + (top - soil) * 0.5
        let lg = ease((grow - 0.45) / 0.4)
        sPoly(c, [CGPoint(x: x + 4, y: ly), CGPoint(x: x + 76 * lg, y: ly - 34 * lg),
                  CGPoint(x: x + 84 * lg, y: ly + 6 * lg), CGPoint(x: x + 8, y: ly + 16)], col)
        sPoly(c, [CGPoint(x: x - 4, y: ly + 46), CGPoint(x: x - 68 * lg, y: ly + 16 * lg),
                  CGPoint(x: x - 74 * lg, y: ly + 56 * lg), CGPoint(x: x - 8, y: ly + 62)],
              aShade(col, 0.82))
    }
    return
}

/// A closed bud that opens into the plate carrying the word.
private func pWordPlateF(_ c: CGContext, cx: CGFloat, cy: CGFloat, w: CGFloat, open: CGFloat,
                         word: String, soil: CGColor, dark: Bool, bud: Bool = true) {
    guard open > 0.005 else { return }
    if bud && open < 0.28 {
        let s = 1 - open / 0.28
        sEllipse(c, CGPoint(x: cx, y: cy + 46), 32 * (0.4 + s * 0.6), 58 * (0.4 + s * 0.6),
                 aShade(soil, 0.8))
        sEllipse(c, CGPoint(x: cx, y: cy + 34), 15, 28, aTint(soil, 0.25))
    }
    let g = back(min(1, open / 0.9), 1.7)
    guard g > 0.02 else { return }
    let h: CGFloat = 152
    c.saveGState()
    c.translateBy(x: cx, y: CH - cy); c.scaleBy(x: g, y: g); c.translateBy(x: -cx, y: -(CH - cy))
    // Petals behind the plate, so the plate reads as a flower head not a label.
    for i in 0..<8 {
        let a = CGFloat(i) * .pi / 4
        sEllipse(c, CGPoint(x: cx + cos(a) * w * 0.38, y: cy + sin(a) * h * 0.42),
                 w * 0.13, h * 0.24, aTint(soil, 0.16))
    }
    aSticker(c, CGPath(roundedRect: CGRect(x: cx - w / 2, y: CH - cy - h / 2, width: w, height: h),
                       cornerWidth: 34, cornerHeight: 34, transform: nil),
             fill: soil, rim: dark ? RIM_D : RIM_L, width: 9, drop: 10)
    let fo = fit(word, .heavy, width: w - 60, maxH: 100, from: 88, to: 44)
    sText(c, word, fo, dark ? oRGB("#2A1B14") : INK, cx: cx,
          top: cy - CTFontGetSize(fo) * 0.68, width: w - 40)
    c.restoreGState()
}

func sceneWordRoots(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#123F12"), accent = c8(r, "accent", "#09D809")
    ground(c, deep: deep, accent: accent, f: f, pattern: .arcs, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let soil: CGFloat = 1110, sh: CGFloat = 320
    let indigo = oRGB("#3A4A82"), ochre = oRGB("#C08A33"), red = oRGB("#BE1622")

    // A far horizon so the band has something to sit against instead of bare colour.
    for layer in 0..<2 {
        let hy: CGFloat = layer == 0 ? 940 : 1016
        let col: CGColor = layer == 0 ? oRGB("#0E2E10") : oRGB("#153C16")
        var pts: [CGPoint] = [CGPoint(x: -20, y: soil + 10)]
        var i = 0
        while i <= 13 {
            let x: CGFloat = -20 + CGFloat(i) * 90
            let wave: CGFloat = sin(CGFloat(i) * 0.9 + CGFloat(layer)) * 44
            let jag: CGFloat = sRnd(i * 7 + layer * 31) * 34
            pts.append(CGPoint(x: x, y: hy + wave + jag))
            i += 1
        }
        pts.append(CGPoint(x: CW + 20, y: soil + 10))
        sPoly(c, pts, col)
    }

    // The band draws itself in from the centre.
    let bw = CW * ease(q(f, 6, 28))
    let reveal = ease(q(f, 165, 26))
    pSoilF(c, top: soil, h: sh, w: bw, indigo: indigo, ochre: ochre, alpha: 1 - reveal * 0.55)

    // Root network under both bands: one system, revealed at the end.
    if reveal > 0.01 {
        c.saveGState(); c.setAlpha(reveal)
        // One spine running the whole width, with tapering laterals off it.
        var prev = CGPoint(x: 40, y: 1270)
        var i = 1
        while i <= 20 {
            let t = CGFloat(i) / 20
            let p = CGPoint(x: 40 + 1000 * t, y: 1270 + sin(t * 4.2) * 26)
            sLine(c, prev, p, 15, red); prev = p; i += 1
        }
        for k in 0..<9 {
            let x = 100 + CGFloat(k) * 110
            let y = 1270 + sin((x - 40) / 1000 * 4.2) * 26
            let dn = k % 2 == 0
            sLine(c, CGPoint(x: x, y: y), CGPoint(x: x + (dn ? 66 : -66), y: dn ? 1372 : 1180),
                  8, red)
            sLine(c, CGPoint(x: x + (dn ? 66 : -66), y: dn ? 1372 : 1180),
                  CGPoint(x: x + (dn ? 118 : -118), y: dn ? 1400 : 1150), 5, red)
        }
        for x in [380, 540, 700] {
            sLine(c, CGPoint(x: CGFloat(x), y: soil + 14), CGPoint(x: CGFloat(x), y: 1270), 11, red)
        }
        c.restoreGState()
    }

    // Stem one: tashakor, grown out of the indigo.
    let g1 = ease(q(f, 33, 20)) - ease(q(f, 74, 20))
    pStemF(c, x: 380, soil: soil, tipY: 878, grow: min(1, max(0, g1)), col: red,
           sway: sin(CGFloat(f) * 0.09) * 12)
    pWordPlateF(c, cx: 380, cy: 800, w: 470, open: min(1, max(0, ease(q(f, 46, 22)) - ease(q(f, 74, 18)))),
                word: "tashakor", soil: indigo, dark: false, bud: f < 74)

    // Stem two: over the join it forks and carries both at once.
    let g2 = ease(q(f, 96, 20)) - ease(q(f, 140, 22))
    let g2c = min(1, max(0, g2))
    pStemF(c, x: 540, soil: soil, tipY: 960, grow: g2c, col: red, sway: 0)
    if g2c > 0.6 {
        let fk = ease((g2c - 0.6) / 0.4)
        sLine(c, CGPoint(x: 540, y: 960), CGPoint(x: 540 - 240 * fk, y: 900 - 20 * fk), 13, red)
        sLine(c, CGPoint(x: 540, y: 960), CGPoint(x: 540 + 240 * fk, y: 900 - 20 * fk), 13, red)
    }
    let o2 = min(1, max(0, ease(q(f, 112, 22)) - ease(q(f, 140, 20))))
    pWordPlateF(c, cx: 288, cy: 770, w: 420, open: o2, word: "tashakor", soil: indigo,
                dark: false, bud: f < 140)
    pWordPlateF(c, cx: 794, cy: 770, w: 380, open: o2, word: "manana", soil: ochre,
                dark: true, bud: f < 140)

    // Stem three: manana, grown out of the ochre.
    let g3 = ease(q(f, 138, 22))
    pStemF(c, x: 700, soil: soil, tipY: 878, grow: min(1, max(0, g3)), col: red,
           sway: sin(CGFloat(f) * 0.09) * -12)
    pWordPlateF(c, cx: 744, cy: 800, w: 430, open: ease(q(f, 150, 22)), word: "manana",
                soil: ochre, dark: true)

    // Closed soil seams where a stem has withdrawn.
    for (sx, sf) in [(CGFloat(380), 86), (CGFloat(540), 152)] where f >= sf {
        let a = ease(q(f, sf, 14))
        c.saveGState(); c.setAlpha(0.7 * a)
        sEllipse(c, CGPoint(x: sx, y: soil + 12), 52, 12, oRGB("#000000", 0.3))
        sLine(c, CGPoint(x: sx - 44, y: soil + 8), CGPoint(x: sx + 44, y: soil + 8), 8,
              aShade(sx < 540 ? indigo : ochre, 0.7))
        c.restoreGState()
    }

    // Ollie walks the band. He never speaks and never carries a word.
    var ox: CGFloat = 260
    ox += (540 - 260) * easeIO(q(f, 66, 26))
    ox += (800 - 540) * easeIO(q(f, 132, 26))
    let stepping = (f >= 66 && f < 92) || (f >= 132 && f < 158)
    let bob = stepping ? abs(sin(CGFloat(f) * 0.5)) * 14 : sin(CGFloat(f) * 0.08) * 3
    ollie(c, feet: CGPoint(x: ox, y: soil - bob), scale: 0.64,
          expr: f >= 165 ? .delighted : (stepping ? .neutral : .happy),
          pose: f >= 165 ? .armsUp : .idle, lean: stepping ? 0.1 : 0, blink: blinkOf(f),
          look: CGPoint(x: 0.35, y: -0.2), rim: RIM_L, canvasHeight: CH)

    caption(c, s8(r, "line1"), f: f, at: 152)
}

// ===========================================================================================
// MARK: - 49  chatter-snuff  (Cape Verde)
// ===========================================================================================

private func pTableF(_ c: CGContext, cx: CGFloat, top: CGFloat, w: CGFloat, glasses: Int,
                     seed: Int, wood: CGColor) {
    sEllipse(c, CGPoint(x: cx, y: top), w / 2, 22, wood)
    sEllipse(c, CGPoint(x: cx, y: top - 5), w / 2, 22, aTint(wood, 0.14))
    sRect(c, CGRect(x: cx - 16, y: top, width: 32, height: 150), 6, aShade(wood, 0.7))
    sEllipse(c, CGPoint(x: cx, y: top + 154), 74, 18, aShade(wood, 0.56))
    for i in 0..<glasses {
        let gx = cx - w * 0.26 + CGFloat(i) * (w * 0.5 / CGFloat(max(1, glasses - 1)))
        let h: CGFloat = 46 + sRnd(seed &+ i * 7) * 16
        sRect(c, CGRect(x: gx - 15, y: top - h, width: 30, height: h), 6, oRGB("#8FA6C4", 0.55))
        sRect(c, CGRect(x: gx - 15, y: top - h * 0.55, width: 30, height: h * 0.55), 6,
              oRGB("#E4B14A", 0.75))
        sEllipse(c, CGPoint(x: gx, y: top - h), 15, 6, oRGB("#CFE0F2", 0.75))
    }
}

private func pGuitarF(_ c: CGContext, hole: CGPoint, amber: CGColor) {
    let body = aShade(amber, 0.86)
    c.saveGState()
    c.translateBy(x: hole.x, y: CH - hole.y); c.rotate(by: 0.3)
    c.translateBy(x: -hole.x, y: -(CH - hole.y))
    // Neck and headstock, running up and to the left.
    sLine(c, CGPoint(x: hole.x, y: hole.y - 40), CGPoint(x: hole.x, y: hole.y - 330), 34,
          oRGB("#5A3A22"))
    sRect(c, CGRect(x: hole.x - 30, y: hole.y - 400, width: 60, height: 78), 12, oRGB("#42291A"))
    for i in 0..<3 {
        sEllipse(c, CGPoint(x: hole.x - 40, y: hole.y - 386 + CGFloat(i) * 26), 9, 9, oRGB("#D8C08A"))
        sEllipse(c, CGPoint(x: hole.x + 40, y: hole.y - 386 + CGFloat(i) * 26), 9, 9, oRGB("#D8C08A"))
    }
    // Body: two bouts and a waist.
    sEllipse(c, CGPoint(x: hole.x, y: hole.y + 92), 128, 116, body)
    sEllipse(c, CGPoint(x: hole.x, y: hole.y - 44), 100, 92, body)
    sRect(c, CGRect(x: hole.x - 88, y: hole.y - 60, width: 176, height: 150), 30, body)
    sEllipse(c, CGPoint(x: hole.x, y: hole.y + 92), 106, 96, aTint(body, 0.12))
    sEllipse(c, CGPoint(x: hole.x, y: hole.y - 44), 80, 74, aTint(body, 0.12))
    sRect(c, CGRect(x: hole.x - 70, y: hole.y - 50, width: 140, height: 132), 26, aTint(body, 0.12))
    // Soundhole and bridge.
    sEllipse(c, hole, 46, 46, oRGB("#3C2A1C"))
    aStampRing(c, at: hole, radius: 54, colour: amber, width: 7)
    sRect(c, CGRect(x: hole.x - 56, y: hole.y + 128, width: 112, height: 24), 10, oRGB("#42291A"))
    for i in 0..<6 {
        let x = hole.x - 30 + CGFloat(i) * 12
        sLine(c, CGPoint(x: x, y: hole.y + 130), CGPoint(x: x, y: hole.y - 380), 3,
              oRGB("#E8E0CE", 0.85))
    }
    c.restoreGState()
}

private func pSquiggleF(_ c: CGContext, at p: CGPoint, seed: Int, f: Int, s: CGFloat,
                        col: CGColor) {
    guard s > 0.03 else { return }
    let n = 6
    var prev = CGPoint(x: p.x - 52 * s, y: p.y)
    for i in 1...n {
        let t = CGFloat(i) / CGFloat(n)
        let jitter = sin(CGFloat(f) * 0.55 + sRnd(seed &+ i * 13) * 6.2) * 11 * s
        let q2 = CGPoint(x: p.x - 52 * s + 104 * s * t,
                         y: p.y + (i % 2 == 0 ? -26 : 26) * s + jitter)
        sLine(c, prev, q2, 11 * s, col)
        prev = q2
    }
}

func sceneChatterSnuff(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#121E3F")
    let amber = oRGB("#F2B33D")
    ground(c, deep: deep, accent: oRGB("#1E3468"), f: f, pattern: .dots, rays: false,
           halftone: false)
    // The room: a darker back wall, a floor, and one warm pool of light on the stage.
    sRect(c, CGRect(x: 0, y: 1140, width: CW, height: CH - 1140), 0, oRGB("#0D1730"))
    sRect(c, CGRect(x: 0, y: 1140, width: CW, height: 10), 0, oRGB("#1B2A50"))
    // One warm pool over the stage rather than a sunburst: this is a dim room.
    let glow = 0.10 + pulse(q(f, 28, 44)) * 0.06
    for k in 0..<7 {
        sEllipse(c, CGPoint(x: 880, y: 1060), 120 + CGFloat(k) * 78, 100 + CGFloat(k) * 62,
                 amber.copy(alpha: glow * (1 - CGFloat(k) / 7) * 0.5)!)
    }
    sRect(c, CGRect(x: 0, y: 1140, width: CW, height: 6), 0, oRGB("#33456C", 0.6))

    headline(c, s8(r, "headline"), f: f)

    // Stage, stool, guitar, mic. Nobody is playing; the note simply arrives.
    sRect(c, CGRect(x: 740, y: 1150, width: 340, height: 96), 8, oRGB("#22304F"))
    sRect(c, CGRect(x: 740, y: 1150, width: 340, height: 12), 6, oRGB("#33456C"))
    sRect(c, CGRect(x: 838, y: 1150, width: 22, height: 0), 0, oRGB("#000000", 0))
    // Stool.
    sRect(c, CGRect(x: 800, y: 1150, width: 120, height: 16), 8, oRGB("#5A3A22"))
    sLine(c, CGPoint(x: 812, y: 1160), CGPoint(x: 792, y: 1246), 12, oRGB("#42291A"))
    sLine(c, CGPoint(x: 908, y: 1160), CGPoint(x: 928, y: 1246), 12, oRGB("#42291A"))
    pGuitarF(c, hole: CGPoint(x: 860, y: 1080), amber: amber)
    // Mic on a stand.
    sEllipse(c, CGPoint(x: 1010, y: 1152), 52, 14, oRGB("#1A2440"))
    sLine(c, CGPoint(x: 1010, y: 1150), CGPoint(x: 1010, y: 860), 11, oRGB("#2E3B5C"))
    sLine(c, CGPoint(x: 1010, y: 880), CGPoint(x: 968, y: 852), 10, oRGB("#2E3B5C"))
    sRect(c, CGRect(x: 940, y: 806, width: 40, height: 62), 20, oRGB("#3D4C70"))
    sEllipse(c, CGPoint(x: 960, y: 812), 24, 24, oRGB("#57678F"))

    // Tables.
    let wood = oRGB("#4A3524")
    pTableF(c, cx: 170, top: 1258, w: 250, glasses: 2, seed: 3, wood: wood)
    pTableF(c, cx: 440, top: 1224, w: 230, glasses: 3, seed: 11, wood: wood)
    pTableF(c, cx: 660, top: 1204, w: 200, glasses: 2, seed: 19, wood: wood)
    let tableX: [CGFloat] = [170, 440, 660]
    let tableY: [CGFloat] = [1258, 1224, 1204]

    // The chatter. Twenty four squiggles, plus one at the near-left table that will not stop.
    let origin = CGPoint(x: 860, y: 1080)
    let ring1 = f >= 30 ? CGFloat(f - 30) * 24 : -1
    let ring2 = f >= 132 ? CGFloat(f - 132) * 46 : -1
    let survivor = CGPoint(x: 214, y: 992)

    for i in 0..<24 {
        let p = CGPoint(x: 80 + sRnd(i * 3) * 900, y: 610 + sRnd(i * 7) * 470)
        let d = hypot(p.x - origin.x, p.y - origin.y)
        let hit = ring1 >= d ? CGFloat(ring1 - d) / 300 : 0
        let coll = min(1, max(0, hit))
        if coll < 1 {
            pSquiggleF(c, at: p, seed: i * 5, f: f, s: 1 - coll * 0.75, col: oRGB("#B9C6DA"))
        }
        if coll > 0 {
            // What the ring removes turns into residue: a dot that sinks onto the nearest table.
            var best = 0
            for (k, tx) in tableX.enumerated() where abs(tx - p.x) < abs(tableX[best] - p.x) { best = k }
            let sink = ease(coll)
            let tx = tableX[best] + (sRnd(i * 23) - 0.5) * 170
            let ty = tableY[best] - 12
            let dp = CGPoint(x: p.x + (tx - p.x) * sink, y: p.y + (ty - p.y) * sink)
            sEllipse(c, dp, 19, 19, oRGB("#0B1226", 0.5))
            sEllipse(c, dp, 16, 16, oRGB("#A9BAD6", 0.55 + sink * 0.4))
        }
    }

    // The survivor: still going, and now the only lit thing in a still room.
    let deadAt = ease(min(1, max(0, ring2 >= 720 ? CGFloat(f - 148) / 18 : 0)))
    if deadAt < 1 {
        let hot = ease(q(f, 100, 16))
        let col = mixF(oRGB("#B9C6DA"), oRGB("#F0402C"), hot)
        c.saveGState()
        c.setAlpha(1)
        if hot > 0.2 {
            sEllipse(c, survivor, 120 * (0.7 + pulse(CGFloat(f % 30) / 30) * 0.25), 70,
                     oRGB("#F0402C", 0.16))
        }
        pSquiggleF(c, at: survivor, seed: 77, f: f, s: (1 - deadAt * 0.75) * 1.25, col: col)
        c.restoreGState()
    }
    if deadAt > 0 {
        let dp = CGPoint(x: survivor.x + (170 - survivor.x) * deadAt,
                         y: survivor.y + (1246 - survivor.y) * deadAt)
        sEllipse(c, dp, 21, 21, oRGB("#3A0E0A", 0.6))
        sEllipse(c, dp, 18, 18, oRGB("#F0402C", 0.65 + deadAt * 0.35))
    }

    // The rings themselves: thin, warm, and the only thing that acts on the room.
    for (start, rr) in [(30, ring1), (132, ring2)] where rr > 0 {
        let a = max(0, 1 - rr / 1500) * (start == 30 ? 0.85 : 0.95)
        c.saveGState(); c.setAlpha(a)
        c.setStrokeColor(amber); c.setLineWidth(9)
        c.addPath(CGPath(ellipseIn: CGRect(x: origin.x - rr, y: CH - origin.y - rr * 0.72,
                                           width: rr * 2, height: rr * 1.44), transform: nil))
        c.strokePath()
        c.setLineWidth(3); c.setStrokeColor(oRGB("#FFF6EC"))
        let r2 = rr * 0.88
        c.addPath(CGPath(ellipseIn: CGRect(x: origin.x - r2, y: CH - origin.y - r2 * 0.72,
                                           width: r2 * 2, height: r2 * 1.44), transform: nil))
        c.strokePath()
        c.restoreGState()
    }

    // One long unbroken melody ribbon across the top.
    let mel = ease(q(f, 162, 30))
    if mel > 0.01 {
        var prev = CGPoint(x: 50, y: 700)
        var i = 1
        while i <= 60 {
            let t = CGFloat(i) / 60
            if t > mel { break }
            let p = CGPoint(x: 50 + 980 * t, y: 690 - sin(t * 5.4) * 74 - t * 40)
            sLine(c, prev, p, 15 - sin(t * 3.1) * 5, amber)
            prev = p; i += 1
        }
        if mel > 0.35 {
            sEllipse(c, CGPoint(x: 320, y: 618), 17, 13, amber)
            sLine(c, CGPoint(x: 337, y: 616), CGPoint(x: 337, y: 552), 7, amber)
        }
        if mel > 0.75 {
            sEllipse(c, CGPoint(x: 762, y: 636), 17, 13, amber)
            sLine(c, CGPoint(x: 779, y: 634), CGPoint(x: 779, y: 570), 7, amber)
        }
    }

    caption(c, s8(r, "line1"), f: f, at: 150)
}

// ===========================================================================================
// MARK: - 50  wallet-repel  (Pakistan)
// ===========================================================================================

private func pClothF(_ c: CGContext, top: CGFloat, h: CGFloat, col: CGColor, crack: CGFloat) {
    sRect(c, CGRect(x: -20, y: top, width: CW + 40, height: h), 10, col)
    sRect(c, CGRect(x: -20, y: top, width: CW + 40, height: 30), 0, aTint(col, 0.72))
    sRect(c, CGRect(x: -20, y: top + h - 30, width: CW + 40, height: 30), 0, aTint(col, 0.72))
    // Woven border: little cream ticks along both edges.
    for i in 0..<38 {
        let x = -10 + CGFloat(i) * 29
        sRect(c, CGRect(x: x, y: top + 8, width: 13, height: 14), 3, aShade(col, 0.72))
        sRect(c, CGRect(x: x + 14, y: top + h - 22, width: 13, height: 14), 3, aShade(col, 0.72))
    }
    for i in 0..<20 {
        let x = 10 + CGFloat(i) * 55
        sLine(c, CGPoint(x: x, y: top + 40), CGPoint(x: x, y: top + h - 40), 3,
              oRGB("#FFFFFF", 0.07))
    }
    guard crack > 0.01 else { return }
    // A hairline crack down the centre, widening with the note.
    var prev = CGPoint(x: 540, y: top)
    for i in 1...9 {
        let t = CGFloat(i) / 9
        let p = CGPoint(x: 540 + (sRnd(i * 31) - 0.5) * 44 * crack, y: top + h * t)
        sLine(c, prev, p, 3 + 20 * crack, oRGB("#171A18"))
        prev = p
    }
}

private func pPotF(_ c: CGContext, cx: CGFloat, cy: CGFloat, rx: CGFloat, rim: CGFloat,
                   body: CGColor, lid: CGColor) {
    sEllipse(c, CGPoint(x: cx, y: cy + 12), rx, rx * 0.4, oRGB("#000000", 0.26))
    sEllipse(c, CGPoint(x: cx, y: cy), rx, rx * 0.62, body)
    sEllipse(c, CGPoint(x: cx, y: cy - rx * 0.1), rx * 0.82, rx * 0.5, lid)
    sEllipse(c, CGPoint(x: cx, y: cy - rx * 0.2), rx * 0.2, rx * 0.13, aShade(lid, 0.7))
    if rim > 0.02 {
        c.saveGState(); c.setAlpha(rim)
        sEllipse(c, CGPoint(x: cx - rx * 0.34, y: cy - rx * 0.22), rx * 0.2, rx * 0.1,
                 oRGB("#FFFFFF", 0.7))
        c.restoreGState()
    }
}

private func pBreadF(_ c: CGContext, cx: CGFloat, cy: CGFloat, rx: CGFloat, rim: CGFloat) {
    sEllipse(c, CGPoint(x: cx, y: cy + 12), rx, rx * 0.42, oRGB("#000000", 0.26))
    sEllipse(c, CGPoint(x: cx, y: cy), rx, rx * 0.6, oRGB("#E4BE7C"))
    sEllipse(c, CGPoint(x: cx, y: cy - 4), rx * 0.86, rx * 0.5, oRGB("#F0D19C"))
    for i in 0..<7 {
        let a = CGFloat(i) * 0.9
        sEllipse(c, CGPoint(x: cx + cos(a) * rx * 0.45, y: cy + sin(a) * rx * 0.26),
                 rx * 0.09, rx * 0.06, oRGB("#B98B45"))
    }
    if rim > 0.02 {
        c.saveGState(); c.setAlpha(rim)
        sEllipse(c, CGPoint(x: cx - rx * 0.3, y: cy - rx * 0.24), rx * 0.24, rx * 0.09,
                 oRGB("#FFF6EC", 0.8))
        c.restoreGState()
    }
}

private func pRiceF(_ c: CGContext, cx: CGFloat, cy: CGFloat, rx: CGFloat, rim: CGFloat) {
    sEllipse(c, CGPoint(x: cx, y: cy + 12), rx, rx * 0.42, oRGB("#000000", 0.26))
    sEllipse(c, CGPoint(x: cx, y: cy), rx, rx * 0.6, oRGB("#D9CFBC"))
    sEllipse(c, CGPoint(x: cx, y: cy - 6), rx * 0.84, rx * 0.48, oRGB("#F6EFE0"))
    for i in 0..<10 {
        sEllipse(c, CGPoint(x: cx + (sRnd(i * 7) - 0.5) * rx * 1.2,
                            y: cy - 6 + (sRnd(i * 13) - 0.5) * rx * 0.5),
                 rx * 0.07, rx * 0.05, oRGB("#E0A63E"))
    }
    if rim > 0.02 {
        c.saveGState(); c.setAlpha(rim)
        sEllipse(c, CGPoint(x: cx + rx * 0.3, y: cy + rx * 0.2), rx * 0.24, rx * 0.09,
                 oRGB("#FFF6EC", 0.8))
        c.restoreGState()
    }
}

private func pTeapotF(_ c: CGContext, cx: CGFloat, cy: CGFloat, s: CGFloat, rim: CGFloat) {
    let rx = 76 * s
    sEllipse(c, CGPoint(x: cx, y: cy + 14 * s), rx, rx * 0.4, oRGB("#000000", 0.26))
    // Spout and handle first, so the body sits over their roots.
    sPoly(c, [CGPoint(x: cx + rx * 0.6, y: cy - 6 * s), CGPoint(x: cx + rx * 1.5, y: cy - 44 * s),
              CGPoint(x: cx + rx * 1.62, y: cy - 26 * s), CGPoint(x: cx + rx * 0.7, y: cy + 18 * s)],
          oRGB("#C4762F"))
    sLine(c, CGPoint(x: cx - rx * 0.7, y: cy - 10 * s), CGPoint(x: cx - rx * 1.4, y: cy - 30 * s),
          14 * s, oRGB("#C4762F"))
    sLine(c, CGPoint(x: cx - rx * 1.4, y: cy - 30 * s), CGPoint(x: cx - rx * 1.0, y: cy + 16 * s),
          14 * s, oRGB("#C4762F"))
    sEllipse(c, CGPoint(x: cx, y: cy), rx, rx * 0.78, oRGB("#D98B39"))
    sEllipse(c, CGPoint(x: cx, y: cy - rx * 0.16), rx * 0.8, rx * 0.56, oRGB("#EBA854"))
    sEllipse(c, CGPoint(x: cx, y: cy - rx * 0.6), rx * 0.36, rx * 0.2, oRGB("#C4762F"))
    sEllipse(c, CGPoint(x: cx, y: cy - rx * 0.78), rx * 0.13, rx * 0.11, oRGB("#F3C87F"))
    for i in 0..<5 {
        let a = -2.5 + CGFloat(i) * 0.5
        sEllipse(c, CGPoint(x: cx + cos(a) * rx * 0.5, y: cy + sin(a) * rx * 0.34 + rx * 0.24),
                 rx * 0.08, rx * 0.07, oRGB("#8C4A1C"))
    }
    if rim > 0.02 {
        c.saveGState(); c.setAlpha(rim)
        sEllipse(c, CGPoint(x: cx - rx * 0.4, y: cy - rx * 0.3), rx * 0.16, rx * 0.1,
                 oRGB("#FFF6EC", 0.85))
        c.restoreGState()
    }
}

private func pCupF(_ c: CGContext, cx: CGFloat, cy: CGFloat, s: CGFloat, rim: CGFloat) {
    let rx = 46 * s
    sEllipse(c, CGPoint(x: cx, y: cy + 10 * s), rx * 1.3, rx * 0.42, oRGB("#000000", 0.26))
    sEllipse(c, CGPoint(x: cx, y: cy + 4 * s), rx * 1.25, rx * 0.44, oRGB("#EDE1CC"))
    sEllipse(c, CGPoint(x: cx, y: cy - 8 * s), rx, rx * 0.5, oRGB("#FFF6EC"))
    sEllipse(c, CGPoint(x: cx, y: cy - 10 * s), rx * 0.76, rx * 0.36, oRGB("#9C6A38"))
    if rim > 0.02 {
        c.saveGState(); c.setAlpha(rim)
        sEllipse(c, CGPoint(x: cx - rx * 0.4, y: cy - 14 * s), rx * 0.2, rx * 0.09,
                 oRGB("#FFFFFF", 0.9))
        c.restoreGState()
    }
}

private func pWalletF(_ c: CGContext, cx: CGFloat, cy: CGFloat, open: CGFloat) {
    let w: CGFloat = 210, h: CGFloat = 132
    sRect(c, CGRect(x: cx - w / 2, y: cy - h / 2 + 16, width: w, height: h), 16,
          oRGB("#000000", 0.34))
    sRect(c, CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h), 16, oRGB("#5A3320"))
    // The note slot, revealed as the flap folds down.
    sRect(c, CGRect(x: cx - w / 2 + 14, y: cy - h / 2 + 12, width: w - 28, height: 30), 8,
          oRGB("#2C170D"))
    sRect(c, CGRect(x: cx - w / 2 + 12, y: cy - h / 2 + 42, width: w - 24, height: h - 58), 10,
          oRGB("#7A4A2C"))
    // The flap, hinged along its lower edge: closed it covers the slot, open it folds away.
    let hingeY = cy + 6
    c.saveGState()
    c.translateBy(x: 0, y: CH - hingeY)
    c.scaleBy(x: 1, y: max(0.1, 1 - open * 0.9))
    c.translateBy(x: 0, y: -(CH - hingeY))
    sRect(c, CGRect(x: cx - w / 2 - 4, y: cy - h / 2 - 6, width: w + 8, height: h / 2 + 12), 14,
          oRGB("#7C4726"))
    sRect(c, CGRect(x: cx - w / 2 + 10, y: cy - h / 2 + 8, width: w - 20, height: h / 2 - 16), 8,
          oRGB("#8E5730"))
    sRect(c, CGRect(x: cx - 36, y: cy - 24, width: 72, height: 28), 12, oRGB("#E0B45E"))
    c.restoreGState()
    sRect(c, CGRect(x: cx - w / 2 + 22, y: cy + h / 2 - 26, width: w - 44, height: 14), 7,
          oRGB("#8A5636"))
}

private func pNoteF(_ c: CGContext, cx: CGFloat, cy: CGFloat, lift: CGFloat) {
    guard lift > 0.005 else { return }
    let w: CGFloat = 214, h: CGFloat = 116
    c.saveGState()
    c.translateBy(x: cx, y: CH - cy); c.rotate(by: -0.05 + sin(CGFloat(cy) * 0.02) * 0.02)
    c.translateBy(x: -cx, y: -(CH - cy))
    aSticker(c, CGPath(roundedRect: CGRect(x: cx - w / 2, y: CH - cy - h / 2, width: w, height: h),
                       cornerWidth: 12, cornerHeight: 12, transform: nil),
             fill: oRGB("#DCEFC9"), rim: oRGB("#1E3A1C"), width: 9, drop: 10)
    sRect(c, CGRect(x: cx - w / 2 + 14, y: cy - h / 2 + 12, width: w - 28, height: h - 24), 8,
          oRGB("#B8DCA0"))
    sEllipse(c, CGPoint(x: cx - 54, y: cy), 34, 36, oRGB("#65956A"))
    sEllipse(c, CGPoint(x: cx - 54, y: cy), 22, 24, oRGB("#E4F2D8"))
    for i in 0..<3 {
        sRect(c, CGRect(x: cx + 4, y: cy - 28 + CGFloat(i) * 24, width: 74, height: 11), 5,
              oRGB("#65956A"))
    }
    c.restoreGState()
}

func sceneWalletRepel(_ c: CGContext, _ r: R8, _ f: Int) {
    _ = c8(r, "deep", "#123F17")
    let accent = c8(r, "accent", "#09D81C")
    // A near-black room, so the cloth is the only lit surface and the emptying really reads.
    ground(c, deep: oRGB("#0A1C0E"), accent: accent, f: f, pattern: .terrazzo, rays: true,
           halftone: false)
    headline(c, s8(r, "headline"), f: f)

    // The driver. Everything else in this scene is a function of it.
    var note = ease(q(f, 42, 60))
    if f >= 126 { note = max(0, note * (1 - ease(q(f, 126, 14)))) }
    // Dishes are geared to the note, with an overshoot on the way home.
    var gear = note
    if f >= 128 { gear = max(-0.09, 1 - back(q(f, 128, 30), 1.6)) }

    let clothTop: CGFloat = 970, clothH: CGFloat = 300
    let green = oRGB("#1E9147"), grey = oRGB("#7C817C")
    // Floor cushions along the back edge: the room this cloth is spread in.
    for i in 0..<5 {
        let cx0 = 76 + CGFloat(i) * 232
        let bob = sin(CGFloat(f) * 0.05 + CGFloat(i)) * 3
        let base = i % 2 == 0 ? oRGB("#2E7A3C") : oRGB("#256B33")
        sRect(c, CGRect(x: cx0 - 100, y: 826 + bob, width: 200, height: 132), 40, base)
        sRect(c, CGRect(x: cx0 - 100, y: 826 + bob, width: 200, height: 26), 20,
              aTint(base, 0.22))
        sRect(c, CGRect(x: cx0 - 78, y: 872 + bob, width: 156, height: 22), 11,
              oRGB("#F0E2C8", 0.42))
        sRect(c, CGRect(x: cx0 - 78, y: 908 + bob, width: 156, height: 10), 5,
              oRGB("#0F3316", 0.5))
        sRect(c, CGRect(x: cx0 - 100, y: 940 + bob, width: 200, height: 20), 10,
              oRGB("#123D1B"))
    }
    // A floor for the cloth to lie on.
    sRect(c, CGRect(x: 0, y: clothTop + clothH - 12, width: CW, height: 120), 0,
          oRGB("#050F07", 0.55))
    pClothF(c, top: clothTop, h: clothH, col: mixF(green, grey, note), crack: note)

    // Settling in: the dishes arrive at the start, then only the note moves them.
    let settle = back(q(f, 4, 24), 1.5)
    let rim = max(0, 1 - note * 1.3)
    let cy: CGFloat = 1090

    let dishes: [(CGFloat, CGFloat, Int)] = [(210, -300, 0), (352, -420, 1), (474, -540, 2),
                                             (642, 540, 3), (786, 420, 4), (912, 300, 5)]
    var teapotX: CGFloat = 642, cupX: CGFloat = 786
    for (hx, amt, kind) in dishes {
        let x = hx + amt * gear
        let y = cy - (1 - settle) * 220
        let a = min(1, settle * 1.4)
        c.saveGState(); c.setAlpha(a)
        if gear > 0.06 && abs(x - hx) > 30 {
            let dir: CGFloat = amt < 0 ? 1 : -1
            for k in 0..<3 {
                let off = CGFloat(k) * 34
                sLine(c, CGPoint(x: x + dir * (96 + off), y: y - 26 + CGFloat(k) * 26),
                      CGPoint(x: x + dir * (176 + off), y: y - 26 + CGFloat(k) * 26), 8,
                      oRGB("#FFF6EC", 0.16 * gear))
            }
        }
        switch kind {
        case 0: pPotF(c, cx: x, cy: y, rx: 104, rim: rim, body: oRGB("#B4762F"),
                      lid: oRGB("#E0AA5C"))
        case 1: pBreadF(c, cx: x, cy: y + 10, rx: 108, rim: rim)
        case 2: pRiceF(c, cx: x, cy: y, rx: 96, rim: rim)
        case 3: teapotX = x; pTeapotF(c, cx: x, cy: y - 22, s: 1.34, rim: rim)
        case 4: cupX = x; pCupF(c, cx: x, cy: y + 18, s: 1.3, rim: rim)
        default: pPotF(c, cx: x, cy: y, rx: 88, rim: rim, body: oRGB("#9A5F2A"),
                       lid: oRGB("#D2A05A"))
        }
        c.restoreGState()
    }

    // The pour: only while the spread is whole.
    let pouring = (f >= 10 && f < 46) || f >= 150
    if pouring && abs(teapotX - cupX) < 200 {
        let a: CGFloat = f < 46 ? ease(q(f, 10, 12)) * (1 - q(f, 40, 8)) : ease(q(f, 150, 14))
        c.saveGState(); c.setAlpha(a)
        var prev = CGPoint(x: teapotX + 156, y: 1024)
        for i in 1...8 {
            let t = CGFloat(i) / 8
            let p = CGPoint(x: teapotX + 156 + (cupX - teapotX - 156) * t,
                            y: 1024 + (1092 - 1024) * t * t + sin(CGFloat(f) * 0.4 + t * 3) * 2)
            sLine(c, prev, p, 11 - t * 4, oRGB("#A9743A"))
            prev = p
        }
        sEllipse(c, CGPoint(x: cupX, y: 1090), 36, 13, oRGB("#A9743A", 0.7))
        c.restoreGState()
    }

    // The wallet. In, open, and back out again — the hero act is the withdrawal.
    var wx: CGFloat = -180 + (170 + 180) * easeIO(q(f, 30, 20))
    if f >= 138 { wx = 170 - 440 * easeIO(q(f, 138, 18)) }
    let wOpen = ease(q(f, 48, 14)) * (1 - ease(q(f, 130, 12)))

    // The banknote is drawn BEHIND the wallet, so it visibly climbs out of it.
    let noteY = 1096 - 330 * note
    if f >= 44 && note > 0.01 { pNoteF(c, cx: wx + 6, cy: noteY, lift: note) }
    if f >= 26 { pWalletF(c, cx: wx, cy: 1096, open: wOpen) }

    // The repulsion is invisible, so draw the field: arcs pushing off both sides of the note.
    if note > 0.25 {
        let a = (note - 0.25) / 0.75
        c.saveGState(); c.setAlpha(a * 0.8)
        for k in 0..<4 {
            let rr = 120 + CGFloat(k) * 74 + pulse(CGFloat((f + k * 7) % 30) / 30) * 16
            c.setStrokeColor(oRGB("#F6E2A8", 0.85 - CGFloat(k) * 0.16)); c.setLineWidth(11)
            c.setLineCap(.round)
            c.addArc(center: CGPoint(x: wx + 6, y: CH - noteY), radius: rr,
                     startAngle: -0.75, endAngle: 0.75, clockwise: false)
            c.strokePath()
            c.addArc(center: CGPoint(x: wx + 6, y: CH - noteY), radius: rr,
                     startAngle: .pi - 0.75, endAngle: .pi + 0.75, clockwise: true)
            c.strokePath()
        }
        c.restoreGState()
    }

    // More than before: the host's side sends in an extra dish and a second teapot.
    if f >= 160 {
        let a1 = back(q(f, 160, 24), 1.9), a2 = back(q(f, 172, 24), 1.9)
        if a1 > 0.02 {
            let x = 1300 + (500 - 1300) * min(1, a1)
            pPotF(c, cx: x, cy: 1206, rx: 92, rim: 1, body: oRGB("#C08036"),
                  lid: oRGB("#F0C077"))
        }
        if a2 > 0.02 {
            let x = 1360 + (820 - 1360) * min(1, a2)
            pTeapotF(c, cx: x, cy: 1190, s: 1.08, rim: 1)
        }
        c.saveGState(); c.setAlpha(min(1, a1) * 0.9)
        confetti(c, progress: q(f, 162, 34) * 1.2, at: CGPoint(x: 900, y: 1120), n: 26)
        c.restoreGState()
    }

    caption(c, s8(r, "line1"), f: f, at: 148)
}

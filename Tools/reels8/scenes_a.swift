// Set 8, batch A: ids 11-17.
//
// Trinidad and Tobago, Israel, Mali, Palau, Croatia, Congo, Grenada. Seven one-off scenes, each
// built so the motion carries the fact rather than decorating it: a moonrise that inverts the
// frame's light, a motorway that empties lane by lane, a fuse that detonates into teasing, a
// crayon line nothing can cross, one ribbon that becomes a necktie without a cut, a pavement that
// turns into a runway garment by garment, and a camouflage pattern exposed by taking its jungle
// away.
//
// Everything here is local to this file. Shared furniture comes from core.swift, artkit.swift,
// scenes.swift, ollie.swift and flags.swift and is never edited.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Local helpers (prefix p / l for batch A, so no other batch can clash)

/// Linear blend between two sRGB colours. Used wherever a scene lerps a whole field's colour.
private func mixA(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let x = min(1, max(0, t))
    guard let ca = a.components, let cb = b.components, ca.count >= 3, cb.count >= 3 else { return b }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * x, green: ca[1] + (cb[1] - ca[1]) * x,
                   blue: ca[2] + (cb[2] - ca[2]) * x,
                   alpha: a.alpha + (b.alpha - a.alpha) * x)
}

/// Clip to a y-DOWN rect.
private func lClipA(_ c: CGContext, _ r: CGRect) {
    c.addRect(CGRect(x: r.minX, y: CH - r.maxY, width: r.width, height: r.height)); c.clip()
}

/// A y-DOWN polygon as a path, for clipping and stickers.
private func lPathA(_ pts: [CGPoint]) -> CGPath {
    let p = CGMutablePath()
    guard let first = pts.first else { return p }
    p.move(to: CGPoint(x: first.x, y: CH - first.y))
    for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.x, y: CH - q.y)) }
    p.closeSubpath()
    return p
}

private func lInPolyA(_ pt: CGPoint, _ pts: [CGPoint]) -> Bool {
    var inside = false
    var j = pts.count - 1
    for i in 0..<pts.count {
        let a = pts[i], b = pts[j]
        if (a.y > pt.y) != (b.y > pt.y),
           pt.x < (b.x - a.x) * (pt.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
        j = i
    }
    return inside
}

// Local-space drawing, for use INSIDE a translated / rotated context. These do NOT flip y, so
// author the prop in y-UP local units: positive y is up.
private func lEllA(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat,
                   _ col: CGColor) {
    c.setFillColor(col)
    c.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
}

private func lRectA(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                    _ rad: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(roundedRect: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h),
                     cornerWidth: rad, cornerHeight: rad, transform: nil))
    c.fillPath()
}

private func lPolyA(_ c: CGContext, _ pts: [CGPoint], _ col: CGColor) {
    guard let first = pts.first else { return }
    c.setFillColor(col)
    c.move(to: first)
    for q in pts.dropFirst() { c.addLine(to: q) }
    c.closePath(); c.fillPath()
}

private func lLineA(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor) {
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round)
    c.move(to: a); c.addLine(to: b); c.strokePath()
}

// MARK: - 11 Trinidad and Tobago — moonrise-opening

/// A flat facade with a window grid. `front` is the x the illumination has reached.
private func pFacadeA(_ c: CGContext, x: CGFloat, w: CGFloat, top: CGFloat, base: CGFloat,
                      roof: CGColor, front: CGFloat, seed: Int) {
    sRect(c, CGRect(x: x, y: top, width: w, height: base - top), 4, oRGB("#08080F"))
    sRect(c, CGRect(x: x - 8, y: top, width: w + 16, height: 13), 4, roof)
    let cols = 3
    let rows = max(2, Int((base - top - 96) / 86))
    let gw: CGFloat = w * 0.19, gh: CGFloat = 46
    let sx = x + (w - (CGFloat(cols) * gw + CGFloat(cols - 1) * (w * 0.11))) / 2
    for rI in 0..<rows {
        for cI in 0..<cols {
            let wx = sx + CGFloat(cI) * (gw + w * 0.11)
            let wy = top + 52 + CGFloat(rI) * 86
            let jitter = sRnd(seed &* 31 &+ rI &* 7 &+ cI) * 90
            let d = min(1, max(0, (front - (wx + jitter)) / 34))
            let col = mixA(oRGB("#15151F"), oRGB("#FFB63C"), ease(d))
            sRect(c, CGRect(x: wx, y: wy, width: gw, height: gh), 5, col)
            if d > 0.5 {
                sRect(c, CGRect(x: wx - 5, y: wy - 5, width: gw + 10, height: gh + 10), 8,
                      oRGB("#FFB63C", 0.16 * (d - 0.5) * 2))
            }
        }
    }
}

private func pSteelpanA(_ c: CGContext, at p: CGPoint, rx: CGFloat, glow: CGFloat) {
    sEllipse(c, CGPoint(x: p.x, y: p.y + 12), rx, rx * 0.42, oRGB("#06060B"))
    sEllipse(c, p, rx, rx * 0.42, mixA(oRGB("#2A2216"), oRGB("#E8B45C"), glow * 0.75))
    sEllipse(c, p, rx * 0.86, rx * 0.34, mixA(oRGB("#191308"), oRGB("#C99141"), glow * 0.6))
    for i in 0..<5 {
        let a = CGFloat(i) / 5 * .pi * 2 + 0.3
        sEllipse(c, CGPoint(x: p.x + cos(a) * rx * 0.5, y: p.y + sin(a) * rx * 0.2), rx * 0.19,
                 rx * 0.09, mixA(oRGB("#241B0D"), oRGB("#FFD79A"), glow))
    }
    sLine(c, CGPoint(x: p.x - rx * 0.7, y: p.y - rx * 0.22),
          CGPoint(x: p.x - rx * 0.1, y: p.y - rx * 0.33), 7, oRGB("#FFF6EC", 0.55 * glow))
}

private func pPalmA(_ c: CGContext, x: CGFloat, base: CGFloat, h: CGFloat, sway: CGFloat,
                    col: CGColor) {
    let topP = CGPoint(x: x + sway * 14, y: base - h)
    c.setStrokeColor(col); c.setLineWidth(15); c.setLineCap(.round)
    c.move(to: CGPoint(x: x, y: CH - base))
    c.addQuadCurve(to: CGPoint(x: topP.x, y: CH - topP.y),
                   control: CGPoint(x: x - 26 + sway * 6, y: CH - (base - h * 0.55)))
    c.strokePath()
    for i in 0..<6 {
        let a = -CGFloat.pi * 0.94 + CGFloat(i) / 5 * .pi * 0.88
        let len: CGFloat = 96 + sRnd(i * 3) * 34
        let tip = CGPoint(x: topP.x + cos(a) * len, y: topP.y + sin(a) * len * 0.62 + 28)
        c.setLineWidth(13)
        c.move(to: CGPoint(x: topP.x, y: CH - topP.y))
        c.addQuadCurve(to: CGPoint(x: tip.x, y: CH - tip.y),
                       control: CGPoint(x: (topP.x + tip.x) / 2 + sway * 8,
                                        y: CH - (min(topP.y, tip.y) - 34)))
        c.strokePath()
    }
}

private func pBenchA(_ c: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, col: CGColor,
                     k: CGFloat = 1) {
    sRect(c, CGRect(x: x - w / 2, y: y, width: w, height: 15 * k), 6, col)
    sRect(c, CGRect(x: x - w / 2, y: y - 52 * k, width: w, height: 12 * k), 6, col)
    sRect(c, CGRect(x: x - w / 2 + 14 * k, y: y + 15 * k, width: 15 * k, height: 74 * k), 4, col)
    sRect(c, CGRect(x: x + w / 2 - 29 * k, y: y + 15 * k, width: 15 * k, height: 74 * k), 4, col)
    sRect(c, CGRect(x: x - w / 2 + 14 * k, y: y - 52 * k, width: 14 * k, height: 68 * k), 4, col)
    sRect(c, CGRect(x: x + w / 2 - 28 * k, y: y - 52 * k, width: 14 * k, height: 68 * k), 4, col)
}

func sceneMoonriseOpening(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#E02809")
    let master = ease(q(f, 30, 150))
    let p0 = CGPoint(x: 60, y: 1140), cp = CGPoint(x: 540, y: 240), p2 = CGPoint(x: 1020, y: 1140)
    func arcPt(_ t: CGFloat) -> CGPoint {
        let m = 1 - t
        return CGPoint(x: m * m * p0.x + 2 * m * t * cp.x + t * t * p2.x,
                       y: m * m * p0.y + 2 * m * t * cp.y + t * t * p2.y)
    }
    let disc = arcPt(0.5 * master)
    let lit = min(1, max(0, (1140 - disc.y) / 450))
    let front = 40 + 1030 * master

    // Sky: the master driver. Near-black to warm indigo as a function of disc height.
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0,
          mixA(oRGB("#06060C"), oRGB("#2E1F55"), lit))
    aRays(c, at: disc, count: 20, radius: 1500, colour: oRGB("#FFF6EC", 0.014 + 0.05 * lit),
          spin: CGFloat(f) * 0.004)
    aHalftone(c, CGRect(x: 0, y: 840, width: CW, height: 560),
              colour: accent.copy(alpha: 0.07 + 0.20 * lit) ?? accent, pitch: 32, angle: 0,
              from: 0.04, to: 0.9)

    let hy = headline(c, s8(r, "headline"), f: f)
    let rule = ease(q(f, 20, 22))
    sLine(c, CGPoint(x: 540 - 220 * rule, y: hy + 42), CGPoint(x: 540 + 220 * rule, y: hy + 42),
          9, accent)

    // Dashed arc track, easing in dash by dash.
    for i in 0..<46 {
        let t = CGFloat(i) / 45
        let a = arcPt(t), b = arcPt(t + 0.0075)
        let al = ease(q(f, 2 + i / 2, 14)) * (0.20 + 0.30 * lit)
        if al > 0.01 { sLine(c, a, b, 7, oRGB("#FFF6EC", al)) }
    }

    // Stars: the empty upper sky is never empty, and they come up with the light.
    for i in 0..<44 {
        let sx = 30 + sRnd(i * 5) * 1020
        let sy = 420 + sRnd(i * 9) * 500
        guard abs(sx - disc.x) > 190 || abs(sy - disc.y) > 190 else { continue }
        let tw = 0.45 + 0.55 * abs(sin(CGFloat(f) * 0.05 + sRnd(i * 3) * 6))
        let a = (0.14 + 0.5 * lit) * tw * ease(q(f, 6 + i / 2, 20))
        let s = 4 + sRnd(i * 7) * 6
        sEllipse(c, CGPoint(x: sx, y: sy), s, s, oRGB("#FFF6EC", a))
        if sRnd(i * 11) > 0.72 {
            sLine(c, CGPoint(x: sx - s * 3, y: sy), CGPoint(x: sx + s * 3, y: sy), 2,
                  oRGB("#FFF6EC", a * 0.5))
            sLine(c, CGPoint(x: sx, y: sy - s * 3), CGPoint(x: sx, y: sy + s * 3), 2,
                  oRGB("#FFF6EC", a * 0.5))
        }
    }

    // Town band: tall enough to hold the bottom half of the frame on its own.
    let base: CGFloat = 1376
    let fx: [CGFloat] = [-10, 214, 430, 646, 862]
    let fw: [CGFloat] = [214, 206, 206, 206, 228]
    let ft: [CGFloat] = [1046, 918, 1002, 856, 986]
    for i in 0..<5 {
        pFacadeA(c, x: fx[i], w: fw[i], top: ft[i], base: base, roof: accent, front: front,
                 seed: i * 13 + 3)
    }

    // Bulb string, lighting bulb by bulb along its sag, strung above the rooftops.
    var prev = CGPoint(x: -20, y: 806)
    for i in 0...16 {
        let bx = -20 + CGFloat(i) * 69
        let by = 806 + 62 * sin(.pi * min(1, max(0, bx / CW)))
            + sin(CGFloat(f) * 0.06 + CGFloat(i) * 0.7) * 4
        let pt = CGPoint(x: bx, y: by)
        sLine(c, prev, pt, 5, oRGB("#0C0C14"))
        prev = pt
    }
    for i in 0...16 {
        let bx = -20 + CGFloat(i) * 69
        let by = 806 + 62 * sin(.pi * min(1, max(0, bx / CW)))
            + sin(CGFloat(f) * 0.06 + CGFloat(i) * 0.7) * 4
        let d = min(1, max(0, (front - bx) / 44)) * ease(q(f, 70, 12))
        if d > 0.03 {
            sEllipse(c, CGPoint(x: bx, y: by + 24), 34, 34, oRGB("#FFB63C", 0.18 * d))
            sEllipse(c, CGPoint(x: bx, y: by + 24), 14, 17,
                     mixA(oRGB("#241D12"), oRGB("#FFD68A"), ease(d)))
        } else {
            sEllipse(c, CGPoint(x: bx, y: by + 24), 11, 14, oRGB("#1A1A24"))
        }
    }

    pPalmA(c, x: 96, base: base, h: 372, sway: sin(CGFloat(f) * 0.05), col: oRGB("#05050A"))
    pPalmA(c, x: 1006, base: base, h: 326, sway: sin(CGFloat(f) * 0.05 + 1.6), col: oRGB("#05050A"))
    pSteelpanA(c, at: CGPoint(x: 892, y: 1288), rx: 108,
               glow: min(1, ease(q(f, 112, 34)) * (0.75 + 0.25 * pulse(q(f, 112, 80)))))

    // The street the town stands on, running off the bottom of the frame, with the lit windows
    // smearing down it so the strip below the town is never flat black.
    sRect(c, CGRect(x: 0, y: base, width: CW, height: CH - base), 0, oRGB("#0B0912"))
    sRect(c, CGRect(x: 0, y: base, width: CW, height: 16), 0, mixA(oRGB("#1A1622"), accent, 0.35))
    for i in 0..<11 {
        let rx = 44 + CGFloat(i) * 98
        let d = min(1, max(0, (front - rx) / 60))
        sRect(c, CGRect(x: rx - 26, y: base + 16, width: 52, height: 150), 20,
              oRGB("#FFB63C", 0.10 * d))
    }
    for i in 0..<9 {
        let sx = CGFloat(i) * 130 + 20 + sin(CGFloat(f) * 0.02) * 4
        sRect(c, CGRect(x: sx, y: base + 118, width: 74, height: 12), 6,
              oRGB("#FFF6EC", 0.06 + 0.10 * lit))
    }

    // Moon disc: pale, cool, and the only thing on the track.
    sEllipse(c, disc, 178, 178, oRGB("#FFF6EC", 0.10 + 0.10 * lit))
    sEllipse(c, disc, 108, 108, oRGB("#F4EFE0"))
    sEllipse(c, CGPoint(x: disc.x - 30, y: disc.y - 22), 21, 21, oRGB("#DED6C2"))
    sEllipse(c, CGPoint(x: disc.x + 33, y: disc.y + 27), 15, 15, oRGB("#DED6C2"))
    sEllipse(c, CGPoint(x: disc.x + 11, y: disc.y - 41), 11, 11, oRGB("#DED6C2"))

    // Bench, then Ollie standing off it into a held wave.
    pBenchA(c, x: 268, y: 1272, w: 288, col: oRGB("#1C1622"), k: 1.5)
    let st = back(q(f, 178, 20))
    let bob = sin(CGFloat(f) * 0.11) * 3
    ollie(c, feet: CGPoint(x: 268, y: 1364 + bob * (1 - st)), scale: 0.78 + 0.16 * st,
          expr: f >= 178 ? .delighted : .happy, pose: f >= 178 ? .wave : .idle,
          lean: -0.05 * st, blink: blinkOf(f), rim: RIM_L, canvasHeight: CH)

    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 12 Israel — empty-motorway

private func pCarA(_ c: CGContext, at p: CGPoint, w: CGFloat, h: CGFloat, col: CGColor,
                   k: CGFloat) {
    guard k > 0.02 else { return }
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.scaleBy(x: k, y: k)
    lRectA(c, 3, -5, w, h, 16, oRGB("#000000", 0.30))
    lRectA(c, 0, 0, w, h, 16, col)
    // Windscreen notch and rear glass, seen from above.
    lPolyA(c, [CGPoint(x: -w * 0.36, y: h * 0.16), CGPoint(x: w * 0.36, y: h * 0.16),
               CGPoint(x: w * 0.28, y: h * 0.34), CGPoint(x: -w * 0.28, y: h * 0.34)],
           oRGB("#12202E", 0.85))
    lRectA(c, 0, -h * 0.02, w * 0.72, h * 0.30, 8, aShade(col, 0.74))
    lPolyA(c, [CGPoint(x: -w * 0.32, y: -h * 0.20), CGPoint(x: w * 0.32, y: -h * 0.20),
               CGPoint(x: w * 0.26, y: -h * 0.34), CGPoint(x: -w * 0.26, y: -h * 0.34)],
           oRGB("#12202E", 0.7))
    lEllA(c, -w * 0.30, h * 0.44, 8, 5, oRGB("#FFF3D4"))
    lEllA(c, w * 0.30, h * 0.44, 8, 5, oRGB("#FFF3D4"))
    c.restoreGState()
}

private func pBicycleA(_ c: CGContext, at p: CGPoint, tilt: CGFloat, spin: CGFloat,
                       k: CGFloat = 1.5) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: tilt); c.scaleBy(x: k, y: k)
    let blue = oRGB("#0B63E5"), dark = oRGB("#101822")
    lEllA(c, 6, -10, 42, 96, oRGB("#000000", 0.22))
    // Wheels, viewed from above: two long thin contact patches on the centre line.
    for wy in [CGFloat(84), CGFloat(-84)] {
        lRectA(c, 0, wy, 15, 74, 7, dark)
        for k in 0..<5 {
            let o = (CGFloat(k) * 15 - 30 + spin).truncatingRemainder(dividingBy: 74) - 37
            lRectA(c, 0, wy + o, 21, 4, 2, oRGB("#8FA3B8"))
        }
    }
    lRectA(c, 0, 0, 11, 150, 5, blue)          // frame
    lRectA(c, 0, 62, 96, 12, 6, dark)          // handlebar
    lRectA(c, 0, -46, 34, 16, 7, dark)         // saddle
    lEllA(c, 0, 24, 26, 26, blue)              // rider torso
    lEllA(c, 0, 24, 17, 17, oRGB("#F2D3AE"))   // helmet
    lRectA(c, -32, 32, 42, 10, 5, oRGB("#F2D3AE"))
    lRectA(c, 32, 32, 42, 10, 5, oRGB("#F2D3AE"))
    c.restoreGState()
}

func sceneEmptyMotorway(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#12243F"), accent = c8(r, "accent", "#095CD7")
    ground(c, deep: deep, accent: accent, f: f, pattern: .grid, rays: false, halftone: false)
    let hy = headline(c, s8(r, "headline"), f: f)

    // Waveform bar: the country's noise, compressing to a flat line in sync with the road.
    let amp = (1 - ease(q(f, 48, 60))) + 0.14 * pulse(q(f, 176, 16))
    let wTop = hy + 46
    sRect(c, CGRect(x: 140, y: wTop, width: 800, height: 80), 24, oRGB("#000000", 0.34))
    sRect(c, CGRect(x: 168, y: wTop + 37, width: 744, height: 6), 3, oRGB("#7FC3E8", 0.5))
    for i in 0..<44 {
        let bx = 168 + CGFloat(i) * 17.6
        let h = max(4, amp * (16 + 26 * abs(sin(CGFloat(i) * 0.83 + CGFloat(f) * 0.26))))
        sRect(c, CGRect(x: bx, y: wTop + 40 - h / 2, width: 9, height: h), 4,
              mixA(oRGB("#7FC3E8"), accent, min(1, h / 34)))
    }
    let cur = 168 + 744 * (CGFloat(f % 60) / 60)
    sEllipse(c, CGPoint(x: cur, y: wTop + 40), 7, 7, oRGB("#FFF6EC", 0.75))

    // Road slab, hard shoulders, lane markings. It bleeds off the bottom of the frame.
    let roadTop: CGFloat = wTop + 132, roadBot: CGFloat = CH
    let asphalt = oRGB("#2B3549")
    sRect(c, CGRect(x: 20, y: roadTop, width: 1040, height: roadBot - roadTop), 0,
          aShade(asphalt, 0.7))
    sRect(c, CGRect(x: 106, y: roadTop, width: 868, height: roadBot - roadTop), 0, asphalt)
    for sx in [CGFloat(46), CGFloat(986)] {
        sRect(c, CGRect(x: sx, y: roadTop, width: 48, height: roadBot - roadTop), 0,
              oRGB("#0F3E8C"))
        sRect(c, CGRect(x: sx + 16, y: roadTop, width: 16, height: roadBot - roadTop), 0,
              oRGB("#EDF3F8", 0.55))
    }
    sRect(c, CGRect(x: 100, y: roadTop, width: 8, height: roadBot - roadTop), 0, oRGB("#EDF3F8"))
    sRect(c, CGRect(x: 972, y: roadTop, width: 8, height: roadBot - roadTop), 0, oRGB("#EDF3F8"))
    c.saveGState(); lClipA(c, CGRect(x: 106, y: roadTop, width: 868, height: roadBot - roadTop))
    let creep = CGFloat(min(f, 48)) * 6
    for lane in 1..<6 {
        let lx = 106 + 144.67 * CGFloat(lane)
        var y = roadTop - 120 + creep.truncatingRemainder(dividingBy: 130)
        while y < roadBot + 120 {
            sRect(c, CGRect(x: lx - 5, y: y, width: 10, height: 74), 5, oRGB("#EDF3F8", 0.82))
            y += 130
        }
    }

    // Traffic: streams, freezes at 1.6s, then drains lane by lane from the outside in.
    let cols = [oRGB("#C9CFD8"), oRGB("#8E9AA8"), oRGB("#B44B33"), oRGB("#D8C36A"),
                oRGB("#4F6B87"), oRGB("#E4E8EC"), oRGB("#6D8C6A")]
    for i in 0..<42 {
        let lane = i % 6
        let lx = 106 + 144.67 * (CGFloat(lane) + 0.5)
        let speed = 11 + sRnd(i * 5) * 5
        let travel = (sRnd(i * 3) * 1080 + CGFloat(min(f, 48)) * speed)
            .truncatingRemainder(dividingBy: 1080)
        let y = roadBot + 60 - travel
        let tier = min(lane, 5 - lane)
        let start = 48 + tier * 20 + (i / 6) * 2
        let k = 1 - ease(q(f, start, 26))
        c.saveGState(); c.setAlpha(k)
        pCarA(c, at: CGPoint(x: lx, y: y), w: 104, h: 190, col: cols[i % cols.count], k: k)
        c.restoreGState()
    }

    // A glint travelling the bare tarmac, so the still beat is never actually still.
    let glint = roadTop + (CGFloat(f % 90) / 90) * (roadBot - roadTop)
    sRect(c, CGRect(x: 106, y: glint, width: 868, height: 150), 0, oRGB("#FFF6EC", 0.035))
    c.restoreGState()

    // Overhead gantry.
    let gy = roadTop + 118
    sRect(c, CGRect(x: 20, y: gy + 22, width: 1040, height: 12), 0, oRGB("#000000", 0.28))
    sRect(c, CGRect(x: 20, y: gy, width: 1040, height: 24), 6, oRGB("#5A6675"))
    for gx in [CGFloat(266), CGFloat(686)] {
        sRect(c, CGRect(x: gx, y: gy - 58, width: 200, height: 62), 10, oRGB("#12603A"))
        sRect(c, CGRect(x: gx + 20, y: gy - 40, width: 128, height: 10), 5, oRGB("#EDF3F8"))
        sRect(c, CGRect(x: gx + 20, y: gy - 22, width: 90, height: 10), 5, oRGB("#EDF3F8"))
    }

    // The bicycle: the only saturated object left, and big enough to be the hero. It rolls on
    // while the last cars are still fading, so the bare-road beat is never empty.
    if f >= 104 {
        let travel = easeIO(q(f, 106, 62))
        let by = CH + 260 - travel * (CH + 260 - 1020) + sin(CGFloat(f) * 0.18) * 5
        pBicycleA(c, at: CGPoint(x: 540 + sin(CGFloat(f) * 0.09) * 13, y: by),
                  tilt: sin(CGFloat(f) * 0.09) * 0.045, spin: CGFloat(f) * 7, k: 2.3)
    }

    caption(c, s8(r, "line1"), f: f, at: 132)
}

// MARK: - 13 Mali — insult-fuse

/// A brass-edged door plaque. The name is drawn separately by `pEngraveA` so it can use the page
/// text helpers rather than being stuck inside this translated frame.
private func pNameplateA(_ c: CGContext, at p: CGPoint, w: CGFloat, h: CGFloat, face: CGColor,
                         tab: CGFloat, notch: CGFloat, shake: CGFloat) {
    c.saveGState()
    c.translateBy(x: p.x + shake, y: CH - p.y)
    lRectA(c, 8, -10, w, h, 16, oRGB("#000000", 0.30))
    lRectA(c, 0, 0, w, h, 16, oRGB("#E8C15A"))              // brass edge
    lRectA(c, 0, 0, w - 12, h - 12, 12, aShade(oRGB("#E8C15A"), 0.8))
    lRectA(c, 0, 0, w - 30, h - 30, 8, face)
    lRectA(c, 0, h / 2 - 24, w - 30, 8, 4, oRGB("#FFFFFF", 0.16))
    // Screw heads, so it reads as a plaque bolted to a door and not a coloured card.
    for sx in [CGFloat(-1), CGFloat(1)] {
        for sy in [CGFloat(-1), CGFloat(1)] {
            lEllA(c, sx * (w / 2 - 22), sy * (h / 2 - 22), 9, 9, aShade(oRGB("#E8C15A"), 0.62))
            lEllA(c, sx * (w / 2 - 22), sy * (h / 2 - 22) + 2, 7, 7, oRGB("#F5DC9A"))
        }
    }
    if tab > 0 { lEllA(c, w / 2, 0, 26, 34, oRGB("#E8C15A")) }
    if notch > 0 { lEllA(c, -w / 2, 0, 26, 34, oRGB("#3A2A16")) }
    c.restoreGState()
}

/// The surname, cut into the plaque: a dark bite above, a light lip below, ink in between.
private func pEngraveA(_ c: CGContext, _ name: String, cx: CGFloat, cy: CGFloat, w: CGFloat,
                       face: CGColor) {
    let ft = fit(name, .heavy, width: w, maxH: 92, from: 74, to: 34)
    let h = hgt(name, ft, width: w)
    let top = cy - h / 2
    sText(c, name, ft, oRGB("#000000", 0.45), cx: cx, top: top - 4, width: w, track: 5)
    sText(c, name, ft, oRGB("#FFFFFF", 0.30), cx: cx, top: top + 5, width: w, track: 5)
    sText(c, name, ft, aShade(face, 0.42), cx: cx, top: top, width: w, track: 5)
}

private func pBeanA(_ c: CGContext, at p: CGPoint, s: CGFloat, rot: CGFloat, col: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    lEllA(c, 0, 0, s, s * 0.66, col)
    lEllA(c, -s * 0.30, s * 0.14, s * 0.36, s * 0.26, aShade(col, 0.78))
    c.restoreGState()
}

private func pSandalA(_ c: CGContext, at p: CGPoint, s: CGFloat, rot: CGFloat, col: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    lRectA(c, 0, 0, s * 0.78, s * 1.7, s * 0.38, col)
    lLineA(c, CGPoint(x: -s * 0.32, y: s * 0.12), CGPoint(x: 0, y: s * 0.62), s * 0.16,
           aShade(col, 0.6))
    lLineA(c, CGPoint(x: s * 0.32, y: s * 0.12), CGPoint(x: 0, y: s * 0.62), s * 0.16,
           aShade(col, 0.6))
    c.restoreGState()
}

private func pFishA(_ c: CGContext, at p: CGPoint, s: CGFloat, rot: CGFloat, col: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    lEllA(c, 0, 0, s, s * 0.52, col)
    lPolyA(c, [CGPoint(x: -s * 0.85, y: 0), CGPoint(x: -s * 1.5, y: s * 0.5),
               CGPoint(x: -s * 1.5, y: -s * 0.5)], col)
    lEllA(c, s * 0.44, s * 0.12, s * 0.11, s * 0.11, oRGB("#1B1208"))
    c.restoreGState()
}

private func pSpoonA(_ c: CGContext, at p: CGPoint, s: CGFloat, rot: CGFloat, col: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    lRectA(c, 0, -s * 0.55, s * 0.28, s * 1.4, s * 0.14, col)
    lEllA(c, 0, s * 0.5, s * 0.46, s * 0.62, col)
    lEllA(c, 0, s * 0.5, s * 0.30, s * 0.44, aShade(col, 0.76))
    c.restoreGState()
}

private func pJabA(_ c: CGContext, kind: Int, at p: CGPoint, s: CGFloat, rot: CGFloat,
                   col: CGColor) {
    switch kind % 4 {
    case 0: pBeanA(c, at: p, s: s, rot: rot, col: col)
    case 1: pSandalA(c, at: p, s: s, rot: rot, col: col)
    case 2: pFishA(c, at: p, s: s * 0.8, rot: rot, col: col)
    default: pSpoonA(c, at: p, s: s, rot: rot, col: col)
    }
}

func sceneInsultFuse(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3F3E12"), accent = c8(r, "accent", "#F5F10A")
    ground(c, deep: deep, accent: accent, f: f, pattern: .chevron, halftone: false)
    let groundY: CGFloat = 1360
    // Warm sand floor.
    aTornEdge(c, y: groundY, colour: oRGB("#B98A45"), seed: 7, above: false, amp: 18)
    aHalftone(c, CGRect(x: 0, y: groundY, width: CW, height: CH - groundY),
              colour: oRGB("#7A5624", 0.5), pitch: 26, angle: 0.3, from: 0.0, to: 0.9)
    headline(c, s8(r, "headline"), f: f)

    let plateY: CGFloat = 792, pw: CGFloat = 396, ph: CGFloat = 250
    let join = back(q(f, 160, 30))
    let lx = 246 + (342 - 246) * join
    let rx = 838 - (838 - 738) * join

    // Left plate drops in and bounces.
    let drop = back(q(f, 0, 28), 2.6)
    let ly = 470 + (plateY - 470) * drop
    if f > 24 {
        let dp = q(f, 24, 22)
        for i in 0..<7 {
            let a = CGFloat(i) / 6 * .pi
            sEllipse(c, CGPoint(x: lx - cos(a) * (36 + dp * 130),
                                y: plateY + ph / 2 - dp * 26 - sin(a) * 14),
                     20 + dp * 22, 12 + dp * 12, oRGB("#D8B071", 0.5 * (1 - dp)))
        }
    }

    // Cord from left plate to right plate, sagging where it has already burnt.
    let taut = ease(q(f, 28, 18))
    let ax = CGPoint(x: lx + pw / 2 - 6, y: plateY)
    let bx = CGPoint(x: rx - pw / 2 + 6, y: plateY)
    let burn = ease(q(f, 48, 45))
    let segs = 28
    var prevPt = ax
    if f >= 28 {
        for i in 1...segs {
            let t = CGFloat(i) / CGFloat(segs)
            if t > taut { break }
            let sag = (1 - taut) * 120 + (t < burn ? 60 : 10) * sin(.pi * t)
            let pt = CGPoint(x: ax.x + (bx.x - ax.x) * t,
                             y: plateY + sag + (t < burn ? sin(CGFloat(f) * 0.2 + t * 9) * 3 : 0))
            let col = t < burn ? oRGB("#3B2411") : oRGB("#E8C15A")
            sLine(c, prevPt, pt, t < burn ? 10 : 14, col)
            prevPt = pt
        }
    }
    // The spark, white hot with a gold trail.
    if f >= 46 && burn < 1 {
        let sp = CGPoint(x: ax.x + (bx.x - ax.x) * burn, y: plateY + 60 * sin(.pi * burn))
        for k in 0..<6 {
            let tt = max(0, burn - CGFloat(k) * 0.03)
            sEllipse(c, CGPoint(x: ax.x + (bx.x - ax.x) * tt, y: plateY + 60 * sin(.pi * tt)),
                     22 - CGFloat(k) * 2.8, 22 - CGFloat(k) * 2.8,
                     oRGB("#F5C24A", 0.5 - CGFloat(k) * 0.07))
        }
        sEllipse(c, sp, 44, 44, oRGB("#FFE9A8", 0.35))
        sEllipse(c, sp, 19, 19, oRGB("#FFFDF0"))
        for k in 0..<5 {
            let a = CGFloat(k) / 5 * .pi * 2 + CGFloat(f) * 0.4
            sLine(c, sp, CGPoint(x: sp.x + cos(a) * 52, y: sp.y + sin(a) * 52), 6,
                  oRGB("#FFD979", 0.65))
        }
    }

    // The burst: a dozen big jab-objects fired on outward arcs, then heaped on the ground line.
    // Fewer and larger than a spray of confetti — each one has to read as a thing being thrown.
    let jabCols = [oRGB("#E8C15A"), oRGB("#C4462A"), oRGB("#1E9E4A"), oRGB("#F0DFA8")]
    if f >= 93 {
        for i in 0..<12 {
            let s0 = 93 + (i % 6) * 2
            let t = q(f, s0, 33)
            let a = -CGFloat.pi * 0.92 + CGFloat(i) / 11 * .pi * 0.84 + (sRnd(i * 9) - 0.5) * 0.26
            let v = 560 + sRnd(i * 7) * 300
            let fly = CGPoint(x: rx + cos(a) * v * t, y: plateY + sin(a) * v * t + 1180 * t * t)
            let off = (CGFloat(i) - 5.5) / 5.5
            let restX = 540 + off * 372 + (sRnd(i * 3) - 0.5) * 26
            let restY = groundY - 54 - (1 - abs(off)) * 148 - sRnd(i * 17) * 26
            let land = ease(q(f, 126, 33))
            let p = CGPoint(x: fly.x + (restX - fly.x) * land,
                            y: min(fly.y + (restY - fly.y) * land, restY + 6))
            let rot = (sRnd(i * 11) - 0.5) * 6 + (1 - land) * CGFloat(f) * 0.12
            pJabA(c, kind: i, at: p, s: 78 + sRnd(i * 13) * 40, rot: rot,
                  col: jabCols[i % jabCols.count])
        }
    }

    // The right plate first, so the left plate's tab lands ON TOP of its notch and the two read
    // as interlocked rather than merely touching.
    let shiver = wob(q(f, 44, 26), 12) + wob(q(f, 92, 24), 26)
    let rFace = oRGB("#C4462A"), lFace = oRGB("#1E9E4A")
    c.saveGState(); c.setAlpha(ease(q(f, 30, 16)))
    pNameplateA(c, at: CGPoint(x: rx, y: plateY), w: pw, h: ph, face: rFace,
                tab: 0, notch: join, shake: shiver)
    pEngraveA(c, "KEITA", cx: rx + shiver, cy: plateY, w: pw - 60, face: rFace)
    c.restoreGState()
    let lShake = wob(q(f, 160, 26), 8)
    pNameplateA(c, at: CGPoint(x: lx, y: ly), w: pw, h: ph, face: lFace,
                tab: join, notch: 0, shake: lShake)
    pEngraveA(c, "TRAORE", cx: lx + lShake, cy: ly, w: pw - 60, face: lFace)

    // Once joined, the spent cord hangs slack as a smile.
    if join > 0.2 {
        let d = 150 * join
        c.setStrokeColor(oRGB("#3B2411")); c.setLineWidth(13); c.setLineCap(.round)
        c.move(to: CGPoint(x: lx - pw / 2 + 30, y: CH - (plateY + ph / 2 + 10)))
        c.addQuadCurve(to: CGPoint(x: rx + pw / 2 - 30, y: CH - (plateY + ph / 2 + 10)),
                       control: CGPoint(x: 540, y: CH - (plateY + ph / 2 + 10 + d)))
        c.strokePath()
    }

    sRect(c, CGRect(x: 0, y: groundY - 6, width: CW, height: 8), 0, oRGB("#8A6229", 0.8))
    caption(c, s8(r, "line1"), f: f, at: 130)
}

// MARK: - 14 Palau — crayon-ceiling

private func pCrayonA(_ c: CGContext, at p: CGPoint, col: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: -0.5)
    lPolyA(c, [CGPoint(x: 0, y: -22), CGPoint(x: 0, y: 22), CGPoint(x: -44, y: 14),
               CGPoint(x: -44, y: -14)], col)
    lRectA(c, -104, 0, 122, 46, 10, oRGB("#F2E4C4"))
    lRectA(c, -104, 0, 122, 26, 8, col)
    lRectA(c, -176, 0, 30, 46, 10, aShade(col, 0.8))
    c.restoreGState()
}

private func pHotelA(_ c: CGContext, x: CGFloat, w: CGFloat, top: CGFloat, base: CGFloat,
                     col: CGColor) {
    guard base - top > 4 else { return }
    sRect(c, CGRect(x: x, y: top, width: w, height: base - top), 3, col)
    var y = base - 46
    var row = 0
    while y > top + 16 {
        for i in 0..<3 {
            sRect(c, CGRect(x: x + 16 + CGFloat(i) * (w - 32) / 3, y: y,
                            width: (w - 32) / 3 - 12, height: 22), 3, oRGB("#0C1622"))
        }
        y -= 52; row += 1
    }
    _ = row
}

private func pNetA(_ c: CGContext, cx: CGFloat, w: CGFloat, top: CGFloat, base: CGFloat,
                   col: CGColor) {
    guard base - top > 4 else { return }
    let pts = [CGPoint(x: cx - w / 2, y: base), CGPoint(x: cx - w / 2 * 0.86, y: top + 10),
               CGPoint(x: cx - w * 0.2, y: top), CGPoint(x: cx + w * 0.2, y: top),
               CGPoint(x: cx + w / 2 * 0.86, y: top + 10), CGPoint(x: cx + w / 2, y: base)]
    sPoly(c, pts, col)
    c.saveGState(); c.addPath(lPathA(pts)); c.clip()
    for i in 0..<9 {
        let gx = cx - w / 2 + CGFloat(i) * w / 8
        sLine(c, CGPoint(x: gx - 40, y: top), CGPoint(x: gx + 40, y: base), 4,
              oRGB("#FFF6EC", 0.22))
        sLine(c, CGPoint(x: gx + 40, y: top), CGPoint(x: gx - 40, y: base), 4,
              oRGB("#FFF6EC", 0.22))
    }
    c.restoreGState()
    sLine(c, CGPoint(x: cx - w / 2, y: base), CGPoint(x: cx + w / 2, y: base), 12, col)
}

private func pJetA(_ c: CGContext, at p: CGPoint, s: CGFloat, rot: CGFloat, col: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    lPolyA(c, [CGPoint(x: 0, y: s), CGPoint(x: s * 0.17, y: s * 0.3),
               CGPoint(x: s * 0.14, y: -s * 0.75), CGPoint(x: -s * 0.14, y: -s * 0.75),
               CGPoint(x: -s * 0.17, y: s * 0.3)], col)
    lPolyA(c, [CGPoint(x: 0, y: s * 0.18), CGPoint(x: s * 0.86, y: -s * 0.42),
               CGPoint(x: s * 0.86, y: -s * 0.6), CGPoint(x: 0, y: -s * 0.24)], col)
    lPolyA(c, [CGPoint(x: 0, y: s * 0.18), CGPoint(x: -s * 0.86, y: -s * 0.42),
               CGPoint(x: -s * 0.86, y: -s * 0.6), CGPoint(x: 0, y: -s * 0.24)], col)
    lPolyA(c, [CGPoint(x: 0, y: -s * 0.5), CGPoint(x: s * 0.34, y: -s * 0.82),
               CGPoint(x: -s * 0.34, y: -s * 0.82)], col)
    c.restoreGState()
}

private func pLinerA(_ c: CGContext, cx: CGFloat, w: CGFloat, top: CGFloat, base: CGFloat,
                     col: CGColor) {
    guard base - top > 4 else { return }
    let deckY = min(base - 14, top + (base - top) * 0.52)
    let sh = max(0, deckY - top)
    // Superstructure first: a lighter deck house, so it separates from the hull silhouette.
    sRect(c, CGRect(x: cx - w * 0.34, y: deckY - sh, width: w * 0.68, height: sh), 10,
          aTint(col, 0.22))
    for i in 0..<3 {
        let fx = cx - w * 0.18 + CGFloat(i) * w * 0.18
        sRect(c, CGRect(x: fx - 20, y: top, width: 40, height: max(0, min(sh, 72))), 12,
              aShade(col, 0.72))
    }
    var y = deckY - sh + 26
    while y < deckY - 16 {
        for i in 0..<7 {
            sRect(c, CGRect(x: cx - w * 0.30 + CGFloat(i) * w * 0.095, y: y, width: 34,
                            height: 12), 4, oRGB("#0C1622", 0.55))
        }
        y += 34
    }
    // Hull: flat stern to the left, raked bow to the right, wider than the deck house.
    sPoly(c, [CGPoint(x: cx - w / 2, y: deckY), CGPoint(x: cx + w / 2, y: deckY),
              CGPoint(x: cx + w / 2 - 40, y: base), CGPoint(x: cx - w / 2 + 28, y: base)], col)
    sRect(c, CGRect(x: cx - w / 2 + 12, y: deckY + 26, width: w - 40, height: 12), 6,
          oRGB("#FFF6EC", 0.5))
    for i in 0..<9 {
        sEllipse(c, CGPoint(x: cx - w * 0.40 + CGFloat(i) * w * 0.10, y: deckY + 68), 9, 9,
                 oRGB("#FFF6EC", 0.35))
    }
}

private func pCoralA(_ c: CGContext, at p: CGPoint, s: CGFloat, col: CGColor) {
    for i in 0..<5 {
        let a = -CGFloat.pi / 2 + (CGFloat(i) - 2) * 0.34
        sLine(c, p, CGPoint(x: p.x + cos(a) * s, y: p.y + sin(a) * s), s * 0.30, col)
    }
    sEllipse(c, CGPoint(x: p.x, y: p.y + 6), s * 0.34, s * 0.20, aShade(col, 0.8))
}

func sceneCrayonCeiling(_ c: CGContext, _ r: R8, _ f: Int) {
    let accent = c8(r, "accent", "#44BAE4")
    let deep = c8(r, "deep", "#12333F")
    // Pale, near-empty sky: this is the one scene whose ground is light, so the type flips dark.
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#EEF4F6"))
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .dots, ink: oRGB("#12333F", 0.05),
             scale: 1.4, phase: CGFloat(f) * 0.4)
    headline(c, s8(r, "headline"), f: f, ink: deep)

    let waterTop: CGFloat = 1348
    let silhouette = oRGB("#1B2C40")
    let gold = oRGB("#FFD400")

    // The line: base wobble is hand-drawn, the bow is elastic and springs back.
    let liner = easeIO(q(f, 108, 42))
    let rel = q(f, 150, 30)
    let deepBow = 92 * liner * (1 - ease(rel)) + 30 * wob(rel, 1.0, 2.4)
    func bumpA(_ x: CGFloat, _ cx: CGFloat, _ d: CGFloat, _ w: CGFloat) -> CGFloat {
        let u = (x - cx) / w
        return d * exp(-u * u)
    }
    func lineYA(_ x: CGFloat) -> CGFloat {
        var y: CGFloat = 916
        y += sin(x * 0.021) * 9 + sin(x * 0.047 + 1.3) * 7 + sin(x * 0.0083 + 0.6) * 9
        y += bumpA(x, 258, 32 * easeIO(q(f, 42, 36)) * (1 - ease(q(f, 96, 30))), 155)
        y += bumpA(x, 462, 24 * easeIO(q(f, 78, 30)) * (1 - ease(q(f, 116, 30))), 155)
        y += bumpA(x, 636, 18 * easeIO(q(f, 84, 24)) * (1 - ease(q(f, 122, 30))), 135)
        y += bumpA(x, 886, deepBow, 330)
        return y
    }

    // Water, reef and drifting life below.
    let bright = ease(q(f, 174, 22))
    sRect(c, CGRect(x: 0, y: waterTop, width: CW, height: CH - waterTop), 0,
          mixA(aShade(accent, 0.72), aShade(accent, 0.95), bright))
    for i in 0..<4 {
        let ripple = CGFloat(i) * 46
        sLine(c, CGPoint(x: 40 + ripple, y: 1392 + ripple + sin(CGFloat(f) * 0.06) * 3),
              CGPoint(x: 420 + ripple, y: 1392 + ripple + sin(CGFloat(f) * 0.06) * 3), 7,
              oRGB("#FFF6EC", 0.13))
        sLine(c, CGPoint(x: 640 - ripple, y: 1420 + ripple - sin(CGFloat(f) * 0.06) * 3),
              CGPoint(x: 1000 - ripple, y: 1420 + ripple - sin(CGFloat(f) * 0.06) * 3), 7,
              oRGB("#FFF6EC", 0.13))
    }
    pCoralA(c, at: CGPoint(x: 168, y: 1552), s: 96, col: oRGB("#C25574", 0.55 + 0.2 * bright))
    pCoralA(c, at: CGPoint(x: 286, y: 1580), s: 60, col: oRGB("#C08A4C", 0.5))
    pCoralA(c, at: CGPoint(x: 872, y: 1566), s: 84, col: oRGB("#C25574", 0.5 + 0.2 * bright))
    for i in 0..<3 {
        let dx = (CGFloat(f) * (1.4 + CGFloat(i) * 0.5) + CGFloat(i) * 400)
            .truncatingRemainder(dividingBy: 1320) - 130
        pFishA(c, at: CGPoint(x: dx, y: 1392 + CGFloat(i % 2) * 34), s: 34, rot: 0,
               col: oRGB("#0E4E68", 0.8))
    }
    let tx = (CGFloat(f) * 1.7).truncatingRemainder(dividingBy: 1360) - 160
    let ty: CGFloat = 1418 + sin(CGFloat(f) * 0.07) * 8
    sEllipse(c, CGPoint(x: tx, y: ty), 62, 42, oRGB("#0E4E68", 0.85))
    sEllipse(c, CGPoint(x: tx + 62, y: ty - 6), 18, 15, oRGB("#0E4E68", 0.85))
    for k in 0..<4 {
        sEllipse(c, CGPoint(x: tx - 30 + CGFloat(k % 2) * 62, y: ty - 26 + CGFloat(k / 2) * 52),
                 23, 15, oRGB("#0E4E68", 0.75))
    }
    sRect(c, CGRect(x: 0, y: waterTop, width: CW, height: 11), 0, oRGB("#FFF6EC", 0.75))

    // Everything the adult world sends up, each clamped by the line.
    let baseY: CGFloat = 1348
    let hotelGrow = easeIO(q(f, 42, 36))
    let hotelTop = max(lineYA(258) + 5, baseY - 520 * hotelGrow)
    pHotelA(c, x: 176, w: 164, top: hotelTop, base: baseY, col: silhouette)

    let netGrow = easeIO(q(f, 78, 30))
    let netTop = max(lineYA(462) + 5, baseY - 460 * netGrow)
    pNetA(c, cx: 462, w: 250, top: netTop, base: baseY, col: aShade(silhouette, 1.12))

    let jetGrow = easeIO(q(f, 84, 26))
    let jetY = max(lineYA(636) + 76, baseY - 470 * jetGrow)
    if jetGrow > 0.01 {
        sLine(c, CGPoint(x: 566, y: baseY - 30), CGPoint(x: 588 + 62 * jetGrow, y: jetY + 60), 9,
              oRGB("#1B2C40", 0.16))
        c.saveGState()
        lClipA(c, CGRect(x: 0, y: lineYA(636) + 4, width: CW, height: 1400))
        pJetA(c, at: CGPoint(x: 588 + 62 * jetGrow, y: jetY), s: 112, rot: 0.5, col: silhouette)
        c.restoreGState()
    }

    let linerTop = max(lineYA(886) + 5, baseY - 480 * liner)
    pLinerA(c, cx: 886, w: 340, top: linerTop, base: baseY, col: silhouette)

    // The crayon line itself, drawn last so nothing crosses it.
    let draw = ease(q(f, 0, 42))
    let endX = CW * draw
    c.setStrokeColor(gold); c.setLineWidth(26); c.setLineCap(.round); c.setLineJoin(.round)
    var x: CGFloat = 0
    var started = false
    while x <= endX {
        let pt = CGPoint(x: x, y: CH - lineYA(x))
        if started { c.addLine(to: pt) } else { c.move(to: pt); started = true }
        x += 12
    }
    if started { c.strokePath() }
    c.setStrokeColor(oRGB("#FFEC8A", 0.55)); c.setLineWidth(9)
    x = 0; started = false
    while x <= endX {
        let pt = CGPoint(x: x, y: CH - lineYA(x) - 5)
        if started { c.addLine(to: pt) } else { c.move(to: pt); started = true }
        x += 12
    }
    if started { c.strokePath() }
    if draw < 1 { pCrayonA(c, at: CGPoint(x: endX + 6, y: lineYA(endX) - 6), col: gold) }

    caption(c, s8(r, "line1"), f: f, at: 128)
}

// MARK: - 15 Croatia — knot-becomes-tie

private func pCheckA(_ c: CGContext, clip: CGPath, x0: CGFloat, y0: CGFloat, y1: CGFloat,
                     cell: CGFloat, col: CGColor) {
    c.saveGState(); c.addPath(clip); c.clip()
    var row = 0
    var y = y0
    while y < y1 {
        var col0 = row % 2
        var x = x0
        while x < x0 + 420 {
            if col0 % 2 == 0 {
                sRect(c, CGRect(x: x, y: y, width: cell, height: min(cell, y1 - y)), 0, col)
            }
            x += cell; col0 += 1
        }
        y += cell; row += 1
    }
    c.restoreGState()
}

private func pRotA(_ p: CGPoint, _ o: CGPoint, _ a: CGFloat) -> CGPoint {
    let dx = p.x - o.x, dy = p.y - o.y
    return CGPoint(x: o.x + dx * cos(a) - dy * sin(a), y: o.y + dx * sin(a) + dy * cos(a))
}

func sceneKnotBecomesTie(_ c: CGContext, _ r: R8, _ f: Int) {
    let red = c8(r, "accent", "#F52D0A")
    let blue = oRGB("#152F73")
    ground(c, deep: blue, accent: red, f: f, pattern: .arcs, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let cx: CGFloat = 540, knotY: CGFloat = 768
    let loosen = pulse(q(f, 30, 84))
    let cinch = ease(q(f, 114, 30))
    let grow = easeIO(q(f, 66, 60))
    let point = ease(q(f, 118, 34))
    let swing = sin(CGFloat(f) * 0.075) * (0.06 - 0.036 * grow) + wob(q(f, 174, 24), 0.05, 2)
    let knotW = 196 * (1 + 0.28 * loosen) - 66 * cinch
    let knotH = 118 * (1 + 0.20 * loosen) - 34 * cinch
    let tipY = 962 + (1414 - 962) * grow
    let topHalf = 104 - 44 * grow
    let tipHalf = 104 + 26 * grow

    // Ghosted date markers at knot height.
    c.saveGState(); c.setAlpha(0.26 + 0.08 * pulse(q(f, 0, 198)))
    sText(c, "1630s", sFont(38, .bold), INK, cx: 132, top: knotY - 26, width: 220)
    sText(c, "TODAY", sFont(38, .bold), INK, cx: 948, top: knotY - 26, width: 220)
    c.restoreGState()
    sLine(c, CGPoint(x: 132, y: knotY + 34), CGPoint(x: 300, y: knotY + 34), 4, oRGB("#FFF6EC", 0.2))
    sLine(c, CGPoint(x: 780, y: knotY + 34), CGPoint(x: 948, y: knotY + 34), 4, oRGB("#FFF6EC", 0.2))

    // The back end, retracting behind the blade.
    let backLen = 280 - 130 * grow
    let backHalf = 98 - 52 * grow
    let bAng = -swing * 1.7
    let bTop = knotY + knotH * 0.2
    let bPts = [CGPoint(x: cx - backHalf, y: bTop), CGPoint(x: cx + backHalf, y: bTop),
                CGPoint(x: cx + backHalf * 0.8, y: bTop + backLen),
                CGPoint(x: cx - backHalf * 0.8, y: bTop + backLen)]
        .map { pRotA($0, CGPoint(x: cx, y: knotY), bAng) }
    sPoly(c, bPts, aShade(red, 0.62))

    // The front blade: one continuous piece of cloth that lengthens and comes to a point.
    let bladeTop = knotY + knotH / 2 - 10
    var blade = [CGPoint(x: cx - topHalf, y: bladeTop), CGPoint(x: cx + topHalf, y: bladeTop),
                 CGPoint(x: cx + tipHalf, y: tipY - 132 * point),
                 CGPoint(x: cx, y: tipY),
                 CGPoint(x: cx - tipHalf, y: tipY - 132 * point)]
    blade = blade.map { pRotA($0, CGPoint(x: cx, y: knotY), swing) }
    let bladePath = lPathA(blade)
    aSticker(c, bladePath, fill: red, rim: oRGB("#0C1F52"), width: 10, drop: 12)

    // The check drains up out of the blade and pools in the knot.
    let drainTo = bladeTop + 20
    let front = tipY - (tipY - drainTo) * ease(q(f, 144, 30))
    if front > drainTo + 2 {
        pCheckA(c, clip: bladePath, x0: cx - 210, y0: bladeTop - 40, y1: front, cell: 44,
                col: oRGB("#FFFFFF"))
    }
    // Crease down the finished blade.
    if point > 0.02 {
        let a = pRotA(CGPoint(x: cx, y: bladeTop + 40), CGPoint(x: cx, y: knotY), swing)
        let b = pRotA(CGPoint(x: cx, y: tipY - 40), CGPoint(x: cx, y: knotY), swing)
        sLine(c, a, b, 8, aShade(red, 0.68).copy(alpha: point) ?? red)
    }

    // The knot, re-cinching and keeping the check.
    c.saveGState()
    c.translateBy(x: cx, y: CH - knotY); c.rotate(by: 0.4 * loosen + swing * 0.6)
    let kp = CGPath(roundedRect: CGRect(x: -knotW / 2, y: -knotH / 2, width: knotW, height: knotH),
                    cornerWidth: 26, cornerHeight: 26, transform: nil)
    aSticker(c, kp, fill: red, rim: oRGB("#0C1F52"), width: 10, drop: 10)
    c.saveGState(); c.addPath(kp); c.clip()
    var yy = -knotH / 2
    var rowI = 0
    while yy < knotH / 2 {
        var xx = -knotW / 2
        var ci = rowI % 2
        while xx < knotW / 2 {
            if ci % 2 == 0 {
                c.setFillColor(oRGB("#FFFFFF"))
                c.fill(CGRect(x: xx, y: yy, width: 34, height: 34))
            }
            xx += 34; ci += 1
        }
        yy += 34; rowI += 1
    }
    c.restoreGState()
    lRectA(c, 0, -knotH / 2 + 8, knotW * 0.94, 12, 6, aShade(red, 0.7))
    c.restoreGState()

    // Collar V strokes in around the finished knot.
    let coll = ease(q(f, 174, 20))
    if coll > 0.01 {
        let apex = CGPoint(x: cx, y: knotY + 14)
        let l = CGPoint(x: cx - 184, y: knotY - 148), rp = CGPoint(x: cx + 184, y: knotY - 148)
        sLine(c, l, CGPoint(x: l.x + (apex.x - l.x) * coll, y: l.y + (apex.y - l.y) * coll), 26,
              oRGB("#FFF6EC"))
        sLine(c, rp, CGPoint(x: rp.x + (apex.x - rp.x) * coll, y: rp.y + (apex.y - rp.y) * coll),
              26, oRGB("#FFF6EC"))
        // Shoulders slope down and away from the collar points, not straight out.
        sLine(c, l, CGPoint(x: l.x - 128 * coll, y: l.y + 62 * coll), 26, oRGB("#FFF6EC"))
        sLine(c, rp, CGPoint(x: rp.x + 128 * coll, y: rp.y + 62 * coll), 26, oRGB("#FFF6EC"))
    }

    caption(c, s8(r, "line1"), f: f, at: 132)
}

// MARK: - 16 Congo — pavement-runway

private func pShoeA(_ c: CGContext, at p: CGPoint, s: CGFloat, col: CGColor, tan: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y)
    lRectA(c, 0, -s * 0.20, s * 2.1, s * 0.24, s * 0.10, oRGB("#2A1B14"))
    lRectA(c, 0, 0, s * 2.0, s * 0.62, s * 0.24, col)
    lEllA(c, -s * 0.62, s * 0.06, s * 0.42, s * 0.30, tan)
    lLineA(c, CGPoint(x: s * 0.1, y: s * 0.3), CGPoint(x: s * 0.1, y: -s * 0.3), s * 0.09,
           aShade(col, 0.7))
    c.restoreGState()
}

private func pTrousersA(_ c: CGContext, at p: CGPoint, w: CGFloat, h: CGFloat, col: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y)
    lRectA(c, 0, h / 2 - 16, w, 34, 10, aShade(col, 0.86))
    lRectA(c, -w * 0.26, 0, w * 0.42, h, 12, col)
    lRectA(c, w * 0.26, 0, w * 0.42, h, 12, col)
    lRectA(c, -w * 0.26, -h / 2 + 8, w * 0.44, 12, 5, aShade(col, 0.74))
    lRectA(c, w * 0.26, -h / 2 + 8, w * 0.44, 12, 5, aShade(col, 0.74))
    c.restoreGState()
}

private func pShirtA(_ c: CGContext, at p: CGPoint, w: CGFloat, h: CGFloat, col: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y)
    lRectA(c, 0, 0, w, h, 22, col)
    lPolyA(c, [CGPoint(x: -w * 0.22, y: h / 2), CGPoint(x: 0, y: h / 2 - 46),
               CGPoint(x: w * 0.22, y: h / 2)], oRGB("#FFF6EC"))
    lPolyA(c, [CGPoint(x: -w * 0.24, y: h / 2 + 6), CGPoint(x: -w * 0.04, y: h / 2 - 30),
               CGPoint(x: -w * 0.16, y: h / 2 - 40)], oRGB("#FFF6EC"))
    lPolyA(c, [CGPoint(x: w * 0.24, y: h / 2 + 6), CGPoint(x: w * 0.04, y: h / 2 - 30),
               CGPoint(x: w * 0.16, y: h / 2 - 40)], oRGB("#FFF6EC"))
    for i in 0..<4 {
        lEllA(c, 0, h * 0.18 - CGFloat(i) * h * 0.20, 7, 7, oRGB("#FFF6EC"))
    }
    c.restoreGState()
}

private func pJacketA(_ c: CGContext, at p: CGPoint, w: CGFloat, h: CGFloat, col: CGColor,
                      square: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y)
    for sgn in [CGFloat(-1), CGFloat(1)] {
        lPolyA(c, [CGPoint(x: sgn * w * 0.16, y: h / 2),
                   CGPoint(x: sgn * w * 0.5, y: h / 2 - 20),
                   CGPoint(x: sgn * w * 0.5, y: -h / 2),
                   CGPoint(x: sgn * w * 0.14, y: -h / 2)], col)
        lPolyA(c, [CGPoint(x: sgn * w * 0.16, y: h / 2),
                   CGPoint(x: sgn * w * 0.40, y: h / 2 - 16),
                   CGPoint(x: sgn * w * 0.22, y: h / 2 - 128)], aShade(col, 0.74))
    }
    lPolyA(c, [CGPoint(x: -w * 0.44, y: h * 0.18), CGPoint(x: -w * 0.30, y: h * 0.18),
               CGPoint(x: -w * 0.34, y: h * 0.30)], square)
    lRectA(c, -w * 0.37, h * 0.16, 60, 12, 4, square)
    c.restoreGState()
}

private func pFedoraA(_ c: CGContext, at p: CGPoint, w: CGFloat, col: CGColor, band: CGColor) {
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y)
    lEllA(c, 0, 0, w, w * 0.24, col)
    lRectA(c, 0, w * 0.30, w * 0.62, w * 0.60, w * 0.18, col)
    lEllA(c, 0, w * 0.60, w * 0.31, w * 0.12, aShade(col, 0.8))
    lRectA(c, 0, w * 0.13, w * 0.66, w * 0.15, 6, band)
    c.restoreGState()
}

private func pCaneA(_ c: CGContext, top: CGPoint, len: CGFloat, col: CGColor, rot: CGFloat) {
    c.saveGState(); c.translateBy(x: top.x, y: CH - top.y); c.rotate(by: rot)
    lRectA(c, 0, -len / 2, 13, len, 6, col)
    c.setStrokeColor(oRGB("#E8C15A")); c.setLineWidth(15); c.setLineCap(.round)
    c.addArc(center: CGPoint(x: -26, y: 4), radius: 26, startAngle: 0, endAngle: .pi,
             clockwise: false)
    c.strokePath()
    lEllA(c, 0, -len, 10, 8, oRGB("#E8C15A"))
    c.restoreGState()
}

func scenePavementRunway(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3F3E12"), accent = c8(r, "accent", "#F5F10A")
    ground(c, deep: deep, accent: accent, f: f, pattern: .stripes, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let feetY: CGFloat = 1180
    let slabTop: CGFloat = 1180, slabH: CGFloat = 126
    let flipCols = [oRGB("#F5D311"), oRGB("#1E9E4A"), oRGB("#D0202E"), oRGB("#D62BA0")]

    // Spotlight, tightening on the last beat.
    let spot = ease(q(f, 150, 30)) - 0.55 * ease(q(f, 168, 26))
    sEllipse(c, CGPoint(x: 540, y: 1150), 520 - 190 * ease(q(f, 168, 26)),
             430 - 150 * ease(q(f, 168, 26)), oRGB("#FFF3C4", 0.05 + 0.13 * max(0, spot)))

    // Pavement: ten slabs that flip from concrete to colour, propagating out from his feet.
    for i in 0..<10 {
        let x = CGFloat(i) * 108 + 3
        let d = abs(CGFloat(i) - 4.5) - 0.5
        let start = 52 + d * 21
        let k = ease(q(f, Int(start), 16))
        let col = mixA(oRGB("#8B8F92"), flipCols[Int(d) % 4], k)
        sRect(c, CGRect(x: x, y: slabTop, width: 102, height: slabH), 5, col)
        sRect(c, CGRect(x: x, y: slabTop, width: 102, height: 12), 5, aTint(col, 0.18))
        if k > 0.02 && k < 0.98 {
            sRect(c, CGRect(x: x - 3, y: slabTop - 4, width: 108, height: slabH + 8), 6,
                  oRGB("#FFF6EC", 0.5 * pulse(k)))
        }
    }
    // Kerb, and the road beyond it running off the bottom of the frame.
    sRect(c, CGRect(x: 0, y: slabTop + slabH, width: CW, height: 22), 0, oRGB("#6E7276"))
    sRect(c, CGRect(x: 0, y: slabTop + slabH + 22, width: CW, height: CH - slabTop - slabH - 22),
          0, oRGB("#33342C"))
    for i in 0..<7 {
        sRect(c, CGRect(x: CGFloat(i) * 168 + 30, y: slabTop + slabH + 92, width: 96, height: 12),
              6, oRGB("#FFF6EC", 0.10))
    }

    // Ollie, who never moves off his spot.
    let scale: CGFloat = 1.32
    let poseNow: OlliePose = f >= 162 ? .presentRight : .idle
    ollie(c, feet: CGPoint(x: 540, y: feetY), scale: scale, expr: f >= 132 ? .cheeky : .neutral,
          pose: poseNow, lean: 0.05 * ease(q(f, 162, 24)), blink: blinkOf(f),
          squash: wob(q(f, 30, 30), 0.05), rim: RIM_L, canvasHeight: CH)

    // Garment arcs. Each flies in from an alternating edge and snaps on.
    func arriveA(_ start: Int, _ from: CGPoint, _ to: CGPoint) -> (CGPoint, CGFloat)? {
        guard f >= start else { return nil }
        let t = back(q(f, start, 22), 1.9)
        let lift = -170 * pulse(q(f, start, 22))
        return (CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t + lift),
                wob(q(f, start + 22, 18), 0.16))
    }

    if let (p, _) = arriveA(30, CGPoint(x: -260, y: 1300), CGPoint(x: 540, y: 1176)) {
        pShoeA(c, at: CGPoint(x: p.x - 74, y: p.y), s: 62, col: oRGB("#2A1B14"),
               tan: oRGB("#C98A4B"))
        pShoeA(c, at: CGPoint(x: p.x + 74, y: p.y), s: 62, col: oRGB("#2A1B14"),
               tan: oRGB("#C98A4B"))
        if f >= 52 && f < 76 {
            let d = q(f, 52, 22)
            sEllipse(c, CGPoint(x: 540, y: 1186), 90 + d * 130, 16 + d * 12,
                     oRGB("#FFF6EC", 0.4 * (1 - d)))
        }
    }
    if let (p, sq) = arriveA(60, CGPoint(x: 1340, y: 1240), CGPoint(x: 540, y: 1116)) {
        c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.scaleBy(x: 1 + sq, y: 1 - sq)
        c.translateBy(x: -p.x, y: -(CH - p.y))
        pTrousersA(c, at: p, w: 210, h: 140, col: oRGB("#1E9E4A"))
        c.restoreGState()
    }
    if let (p, sq) = arriveA(84, CGPoint(x: -300, y: 900), CGPoint(x: 540, y: 1046)) {
        c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.scaleBy(x: 1 + sq, y: 1 - sq)
        c.translateBy(x: -p.x, y: -(CH - p.y))
        pShirtA(c, at: p, w: 254, h: 214, col: oRGB("#F5D311"))
        c.restoreGState()
    }
    if let (p, sq) = arriveA(96, CGPoint(x: 1400, y: 720), CGPoint(x: 540, y: 1000)) {
        c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: sq * 0.5)
        c.translateBy(x: -p.x, y: -(CH - p.y))
        pJacketA(c, at: p, w: 470, h: 380, col: oRGB("#D0202E"), square: oRGB("#D62BA0"))
        c.restoreGState()
    }
    if let (p, sq) = arriveA(132, CGPoint(x: 540, y: -160), CGPoint(x: 540, y: 706)) {
        c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.scaleBy(x: 1 + sq, y: 1 - sq)
        c.translateBy(x: -p.x, y: -(CH - p.y))
        pFedoraA(c, at: p, w: 150, col: oRGB("#2A1B14"), band: oRGB("#D62BA0"))
        c.restoreGState()
    }
    if let (p, sq) = arriveA(140, CGPoint(x: -320, y: 1040), CGPoint(x: 748, y: 940)) {
        pCaneA(c, top: p, len: 372, col: oRGB("#3A2415"), rot: sq * 0.6 + 0.05)
        if f >= 162 {
            sEllipse(c, CGPoint(x: 766, y: 1314), 44 * pulse(q(f, 162, 20)),
                     11 * pulse(q(f, 162, 20)), oRGB("#FFF6EC", 0.4))
        }
    }

    // Velvet rope snapping in across the front.
    let rope = back(q(f, 168, 22), 2.4)
    if rope > 0.02 {
        c.saveGState(); c.setAlpha(min(1, rope * 1.4))
        for px in [CGFloat(158), CGFloat(922)] {
            sRect(c, CGRect(x: px - 14, y: 1272, width: 28, height: 148), 9, oRGB("#E8C15A"))
            sEllipse(c, CGPoint(x: px, y: 1266), 24, 24, oRGB("#E8C15A"))
            sEllipse(c, CGPoint(x: px, y: 1422), 44, 13, oRGB("#B8933F"))
        }
        c.setStrokeColor(oRGB("#8E1230")); c.setLineWidth(26); c.setLineCap(.round)
        c.move(to: CGPoint(x: 158, y: CH - 1282))
        c.addQuadCurve(to: CGPoint(x: 922, y: CH - 1282),
                       control: CGPoint(x: 540, y: CH - (1282 + 108 * rope)))
        c.strokePath()
        c.restoreGState()
    }

    // Everything starts desaturated; the wash lifts as the first garments land.
    let wash = 0.44 * (1 - ease(q(f, 18, 38)))
    if wash > 0.01 {
        sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#9AA0A6", wash))
    }

    caption(c, s8(r, "line1"), f: f, at: 134)
}

// MARK: - 17 Grenada — pattern-drain

private func pLeafA(_ c: CGContext, at p: CGPoint, s: CGFloat, rot: CGFloat, col: CGColor) {
    guard s > 0.6 else { return }
    c.saveGState(); c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    lEllA(c, 0, 0, s, s * 0.56, col)
    lEllA(c, s * 0.62, s * 0.30, s * 0.52, s * 0.34, col)
    lEllA(c, -s * 0.56, -s * 0.26, s * 0.46, s * 0.30, col)
    c.restoreGState()
}

/// The tee outline, normalised on its height. Used both to draw it and to test what is inside it.
private func pTeePtsA(_ centre: CGPoint, _ h: CGFloat) -> [CGPoint] {
    let u: [(CGFloat, CGFloat)] = [(-0.46, -0.44), (-0.20, -0.50), (-0.08, -0.44), (0.0, -0.385),
                                   (0.08, -0.44), (0.20, -0.50), (0.46, -0.44), (0.46, -0.16),
                                   (0.29, -0.20), (0.31, 0.50), (-0.31, 0.50), (-0.29, -0.20),
                                   (-0.46, -0.16)]
    return u.map { CGPoint(x: centre.x + $0.0 * h, y: centre.y + $0.1 * h) }
}

private func pSuitcaseA(_ c: CGContext, at p: CGPoint, w: CGFloat, h: CGFloat, lid: CGFloat,
                        body: CGColor) {
    // Interior, then the lid rotating shut about its top edge.
    sRect(c, CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), 20, aShade(body, 0.62))
    sRect(c, CGRect(x: p.x - w / 2 + 16, y: p.y - h / 2 + 14, width: w - 32, height: h - 28), 12,
          aShade(body, 0.42))
}

private func pSuitcaseLidA(_ c: CGContext, at p: CGPoint, w: CGFloat, h: CGFloat, shut: CGFloat,
                           body: CGColor) {
    let hinge = CGPoint(x: p.x - w / 2, y: p.y - h / 2)
    c.saveGState()
    c.translateBy(x: hinge.x, y: CH - hinge.y)
    c.rotate(by: -(1 - shut) * 1.5)
    c.setFillColor(body)
    c.addPath(CGPath(roundedRect: CGRect(x: 0, y: -h * 0.62, width: w, height: h * 0.62),
                     cornerWidth: 18, cornerHeight: 18, transform: nil))
    c.fillPath()
    lRectA(c, w / 2, -h * 0.31, w - 40, 14, 6, aTint(body, 0.22))
    lRectA(c, w * 0.28, -h * 0.55, 46, 20, 6, oRGB("#E8C15A"))
    lRectA(c, w * 0.72, -h * 0.55, 46, 20, 6, oRGB("#E8C15A"))
    c.restoreGState()
    // Handle sits on the closed lid.
    if shut > 0.6 {
        c.saveGState(); c.setAlpha((shut - 0.6) / 0.4)
        c.setStrokeColor(oRGB("#2A1B14")); c.setLineWidth(15); c.setLineCap(.round)
        c.addArc(center: CGPoint(x: p.x, y: CH - (p.y - h / 2)), radius: 46, startAngle: 0,
                 endAngle: .pi, clockwise: false)
        c.strokePath()
        c.restoreGState()
    }
}

func scenePatternDrain(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3F1215"), accent = c8(r, "accent", "#E51D29")
    ground(c, deep: deep, accent: accent, f: f, rays: false, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let field = CGRect(x: 16, y: 520, width: 1048, height: 880)
    // The institutional wall the jungle is hiding.
    sRect(c, field, 14, oRGB("#5E707C"))
    for i in 0..<5 {
        sRect(c, CGRect(x: field.minX + CGFloat(i) * 200, y: field.minY, width: 6,
                        height: field.height), 0, oRGB("#4C5C67"))
    }
    sRect(c, CGRect(x: field.minX, y: field.minY + 300, width: field.width, height: 6), 0,
          oRGB("#4C5C67"))
    sRect(c, CGRect(x: field.minX, y: field.maxY - 40, width: field.width, height: 40), 0,
          oRGB("#455360"))

    let adult = CGPoint(x: 470, y: 906), toddler = CGPoint(x: 762, y: 1146)
    let adultPts = pTeePtsA(adult, 400), todPts = pTeePtsA(toddler, 182)
    let leafCols = [oRGB("#5B6B2E"), oRGB("#7E8642"), oRGB("#3F4A24"), oRGB("#A08B52"),
                    oRGB("#6B5630")]

    // The dapple. Band by band from the top down it is taken away.
    let bandH: CGFloat = 68
    c.saveGState(); lClipA(c, field)
    for i in 0..<300 {
        let bx = field.minX + sRnd(i * 3) * field.width
        let by = field.minY + sRnd(i * 7) * field.height
        let band = Int((by - field.minY) / bandH)
        let start = 33 + band * 6 + Int(sRnd(i * 11) * 5)
        let k = 1 - ease(q(f, start, 14))
        let s = (34 + sRnd(i * 5) * 62) * k
        pLeafA(c, at: CGPoint(x: bx + sin(CGFloat(f) * 0.05 + CGFloat(i)) * 2, y: by), s: s,
               rot: sRnd(i * 13) * 6, col: leafCols[i % leafCols.count])
    }
    c.restoreGState()

    // The two garment patches: the same dapple, never removed, so they emerge by subtraction.
    let redFlip = ease(q(f, 120, 27))
    let fold1 = ease(q(f, 150, 26)), fold2 = ease(q(f, 158, 26))
    for (pts, centre, h, fold) in [(adultPts, adult, CGFloat(400), fold1),
                                   (todPts, toddler, CGFloat(182), fold2)] {
        guard fold < 0.02 else { continue }
        c.saveGState(); c.addPath(lPathA(pts)); c.clip()
        for i in 0..<300 {
            let bx = field.minX + sRnd(i * 3) * field.width
            let by = field.minY + sRnd(i * 7) * field.height
            guard abs(bx - centre.x) < h && abs(by - centre.y) < h else { continue }
            pLeafA(c, at: CGPoint(x: bx + sin(CGFloat(f) * 0.05 + CGFloat(i)) * 2, y: by),
                   s: 34 + sRnd(i * 5) * 62, rot: sRnd(i * 13) * 6,
                   col: leafCols[i % leafCols.count])
        }
        c.restoreGState()
        if redFlip > 0.01 {
            c.saveGState(); c.setAlpha(redFlip)
            sPoly(c, pts, accent)
            sEllipse(c, CGPoint(x: centre.x, y: centre.y - h * 0.42), h * 0.11, h * 0.045,
                     aShade(accent, 0.74))
            sRect(c, CGRect(x: centre.x - h * 0.30, y: centre.y + h * 0.44, width: h * 0.60,
                            height: h * 0.04), h * 0.02, aShade(accent, 0.8))
            c.restoreGState()
        }
    }

    // The suitcase slides in, both tees fold flat and drop into it, the lid shuts, it leaves.
    let arrive = easeIO(q(f, 141, 22))
    let leave = ease(q(f, 186, 14))
    let caseC = CGPoint(x: 540 - 620 * leave, y: 1520 - 254 * arrive)
    if arrive > 0.01 {
        pSuitcaseA(c, at: caseC, w: 440, h: 176, lid: 0, body: oRGB("#59707F"))
    }
    for (idx, fold) in [fold1, fold2].enumerated() {
        guard fold > 0.02 else { continue }
        let from = idx == 0 ? adult : toddler
        let sizeFrom: CGFloat = idx == 0 ? 400 : 182
        let to = CGPoint(x: caseC.x + (idx == 0 ? -84 : 92), y: caseC.y - 6)
        let p = CGPoint(x: from.x + (to.x - from.x) * fold, y: from.y + (to.y - from.y) * fold)
        let w = sizeFrom * 0.92 + (200 - sizeFrom * 0.92) * fold
        let h = sizeFrom * (1 - 0.72 * fold)
        c.saveGState(); c.setAlpha(1 - 0.9 * leave)
        sRect(c, CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: max(10, h)), 12, accent)
        sRect(c, CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: max(10, h) * 0.42), 12,
              aTint(accent, 0.12))
        c.restoreGState()
    }
    if arrive > 0.01 {
        pSuitcaseLidA(c, at: caseC, w: 440, h: 176, shut: ease(q(f, 174, 16)),
                      body: oRGB("#59707F"))
    }

    caption(c, s8(r, "line1"), f: f, at: 138)
}

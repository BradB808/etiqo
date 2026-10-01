// Set 9, batch C: scenes 41-50.
//
//   41 under-plate       Portugal      a charge printed on the table, hidden by the dish on top
//   42 bite-latch        Bangladesh    one mouthful physically propping a refill mechanism open
//   43 corner-split      Myanmar       a walker dividing at one station of a closed circuit
//   44 two-storeys       Libya         a flat section delaminating into two parallel networks
//   45 stack-telescope   Albania       ten note-bricks nesting down into one
//   46 brimming-room     Kyrgyzstan    the room is the bowl, and the brim floats you out
//   47 table-flex        Hong Kong     thanks travelling through the furniture, not the air
//   48 gift-plank        Fiji          a gift converted into the ground you walk in on
//   49 seam-spread       Bosnia        two cities accreting outward from one brass seam
//   50 bead-breaks       Türkiye       a shield consumed while the thing it guards is restored
//
// Everything here is local to this file. Shared helpers come from core.swift, scenes.swift,
// artkit.swift, ollie.swift and flags.swift, and none of them are edited.

import AppKit
import CoreGraphics
import CoreText

// MARK: - batch-local utilities

private func lerp9C(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    a + (b - a) * min(1, max(0, t))
}

/// Blend two colours in sRGB, for any fill that travels between two states.
private func mix9C(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let x = min(1, max(0, t))
    guard let ca = a.components, let cb = b.components, ca.count >= 3, cb.count >= 3 else { return b }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * x, green: ca[1] + (cb[1] - ca[1]) * x,
                   blue: ca[2] + (cb[2] - ca[2]) * x,
                   alpha: a.alpha + (b.alpha - a.alpha) * x)
}

/// Linear interpolation across a y-down keyframe table.
private func key9C(_ f: Int, _ keys: [(Int, CGFloat)]) -> CGFloat {
    guard let first = keys.first else { return 0 }
    if f <= first.0 { return first.1 }
    for i in 1..<keys.count where f <= keys[i].0 {
        let a = keys[i - 1], b = keys[i]
        let t = CGFloat(f - a.0) / CGFloat(max(1, b.0 - a.0))
        return a.1 + (b.1 - a.1) * t
    }
    return keys[keys.count - 1].1
}

/// Stroke a y-DOWN polyline. The flip happens here so no caller has to remember it.
private func stroke9C(_ c: CGContext, _ pts: [CGPoint], _ w: CGFloat, _ col: CGColor,
                      cap: CGLineCap = .round) {
    guard pts.count > 1 else { return }
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(cap); c.setLineJoin(.round)
    c.move(to: CGPoint(x: pts[0].x, y: CH - pts[0].y))
    for p in pts.dropFirst() { c.addLine(to: CGPoint(x: p.x, y: CH - p.y)) }
    c.strokePath()
    c.restoreGState()
}

/// A y-DOWN dashed rule, used for guide lines and unbuilt path.
private func dash9C(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor,
                    on: CGFloat = 22, off: CGFloat = 18) {
    let dx = b.x - a.x, dy = b.y - a.y
    let len = max(1, sqrt(dx * dx + dy * dy))
    var t: CGFloat = 0
    while t < len {
        let t2 = min(len, t + on)
        sLine(c, CGPoint(x: a.x + dx * t / len, y: a.y + dy * t / len),
              CGPoint(x: a.x + dx * t2 / len, y: a.y + dy * t2 / len), w, col)
        t += on + off
    }
}

/// A faceless dome-headed figure, shoulders up, used as background company.
private func pBustC(_ c: CGContext, at p: CGPoint, w: CGFloat, _ col: CGColor) {
    let head = aTint(col, 0.10)
    sRect(c, CGRect(x: p.x - w / 2, y: p.y, width: w, height: 260), w * 0.32, col)
    sEllipse(c, CGPoint(x: p.x, y: p.y - 12), w * 0.30, w * 0.33, head)
}

// MARK: - 41 under-plate (Portugal)

/// A printed price row: rule, label block, numeral block. `rev` wipes it on from the left.
private func pRowC(_ c: CGContext, _ p: CGPoint, ink: CGColor, num: CGColor, rev: CGFloat,
                   rot: CGFloat = 0) {
    guard rev > 0.02 else { return }
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    c.translateBy(x: -p.x, y: -(CH - p.y))
    let w = 200 * min(1, rev)
    sRect(c, CGRect(x: p.x - 100, y: p.y + 34, width: w, height: 9), 4, ink)
    sRect(c, CGRect(x: p.x - 100, y: p.y - 44, width: min(122, w), height: 26), 13, ink)
    sRect(c, CGRect(x: p.x - 100, y: p.y - 8, width: min(84, w), height: 22), 11, ink)
    if rev > 0.72 {
        sRect(c, CGRect(x: p.x + 24, y: p.y - 44, width: 76, height: 64), 14, num)
        sRect(c, CGRect(x: p.x + 36, y: p.y - 32, width: 17, height: 40), 7, oRGB("#F2E7D2", 0.9))
        sRect(c, CGRect(x: p.x + 62, y: p.y - 32, width: 28, height: 40), 7, oRGB("#F2E7D2", 0.9))
    }
    c.restoreGState()
}

/// Bread basket seen from above: woven rim, two loaf ovals, a wedge notch that opens.
private func pBasketC(_ c: CGContext, _ p: CGPoint, lift: CGFloat, notch: CGFloat) {
    let s = 1 + lift * 0.12
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.scaleBy(x: s, y: s)
    c.translateBy(x: -p.x, y: -(CH - p.y))
    sEllipse(c, CGPoint(x: p.x + 12, y: p.y + 26), 128, 100, oRGB("#000000", 0.26))
    sEllipse(c, p, 126, 98, oRGB("#8A5A2E"))
    sEllipse(c, p, 108, 82, oRGB("#C08B44"))
    for i in 0..<7 {
        let a = CGFloat(i) / 6 * .pi
        sLine(c, CGPoint(x: p.x - cos(a) * 112, y: p.y - sin(a) * 86),
              CGPoint(x: p.x + cos(a) * 112, y: p.y + sin(a) * 86), 5, oRGB("#8A5A2E", 0.55))
    }
    sEllipse(c, CGPoint(x: p.x - 36, y: p.y - 14), 58, 42, oRGB("#E8B65A"))
    sEllipse(c, CGPoint(x: p.x + 38, y: p.y + 20), 54, 40, oRGB("#F0C877"))
    if notch > 0.02 {
        sPoly(c, [CGPoint(x: p.x + 38, y: p.y + 20),
                  CGPoint(x: p.x + 38 + 64 * notch, y: p.y + 20 - 38 * notch),
                  CGPoint(x: p.x + 38 + 64 * notch, y: p.y + 20 + 38 * notch)],
              oRGB("#8A5A2E"))
    }
    c.restoreGState()
}

private func pOliveDishC(_ c: CGContext, _ p: CGPoint, rot: CGFloat) {
    sEllipse(c, CGPoint(x: p.x + 8, y: p.y + 18), 112, 112, oRGB("#000000", 0.26))
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    c.setFillColor(oRGB("#2E5AA8"))
    c.fillEllipse(in: CGRect(x: -112, y: -112, width: 224, height: 224))
    c.setFillColor(oRGB("#F4EFE3"))
    c.fillEllipse(in: CGRect(x: -92, y: -92, width: 184, height: 184))
    c.setFillColor(oRGB("#2E5AA8"))
    for i in 0..<10 {
        let a = CGFloat(i) * 0.628
        c.fillEllipse(in: CGRect(x: cos(a) * 100 - 11, y: sin(a) * 100 - 11, width: 22, height: 22))
    }
    c.setFillColor(oRGB("#4C6E2E"))
    for i in 0..<9 {
        let a = CGFloat(i) * 0.7, rr = 22 + sRnd(i * 5) * 46
        c.fillEllipse(in: CGRect(x: cos(a) * rr - 21, y: sin(a) * rr - 17, width: 42, height: 34))
    }
    c.setFillColor(oRGB("#8CA85E"))
    c.fillEllipse(in: CGRect(x: -15, y: -11, width: 30, height: 22))
    c.restoreGState()
}

private func pCheesePlateC(_ c: CGContext, _ p: CGPoint) {
    sEllipse(c, CGPoint(x: p.x + 8, y: p.y + 18), 112, 112, oRGB("#000000", 0.26))
    sEllipse(c, p, 112, 112, oRGB("#F7F2E6"))
    sEllipse(c, p, 90, 90, oRGB("#E7DFCC"))
    sPoly(c, [CGPoint(x: p.x - 62, y: p.y + 44), CGPoint(x: p.x + 8, y: p.y - 60),
              CGPoint(x: p.x + 62, y: p.y + 38)], oRGB("#E8B23C"))
    sPoly(c, [CGPoint(x: p.x - 62, y: p.y + 44), CGPoint(x: p.x + 8, y: p.y - 60),
              CGPoint(x: p.x - 6, y: p.y + 24)], oRGB("#F2C960"))
    sEllipse(c, CGPoint(x: p.x + 28, y: p.y + 8), 12, 10, oRGB("#D19B2C"))
}

/// An empty place setting seen from above, to furnish the far half of the table.
private func pSettingC(_ c: CGContext, _ p: CGPoint, _ cloth: CGColor) {
    sEllipse(c, CGPoint(x: p.x + 5, y: p.y + 10), 84, 84, oRGB("#000000", 0.16))
    sEllipse(c, p, 84, 84, oRGB("#F7F2E6"))
    sEllipse(c, p, 60, 60, cloth)
    sRect(c, CGRect(x: p.x - 128, y: p.y - 54, width: 13, height: 108), 7, oRGB("#B9BFC6"))
    sRect(c, CGRect(x: p.x - 108, y: p.y - 54, width: 13, height: 108), 7, oRGB("#B9BFC6"))
    sRect(c, CGRect(x: p.x + 100, y: p.y - 54, width: 15, height: 108), 8, oRGB("#B9BFC6"))
}

func sceneUnderPlate(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D200F"), accent = c8(r, "accent", "#DD472C")
    ground(c, deep: deep, accent: accent, f: f, pattern: .dots, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let cloth = oRGB("#F2E7D2"), blue = oRGB("#2E5AA8"), red = oRGB("#D8402C")
    let clothTop: CGFloat = 516, clothBot: CGFloat = 1374

    // --- the cloth, drawn on from the far edge so frame 0 is already moving
    let lay = ease(q(f, -10, 16))
    sRect(c, CGRect(x: 46, y: clothTop + 14, width: 988, height: (clothBot - clothTop) * lay), 26,
          oRGB("#000000", 0.30))
    sRect(c, CGRect(x: 36, y: clothTop, width: 988, height: (clothBot - clothTop) * lay), 26, cloth)
    c.saveGState()
    c.addPath(CGPath(roundedRect: CGRect(x: 36, y: CH - clothTop - (clothBot - clothTop) * lay,
                                         width: 988, height: (clothBot - clothTop) * lay),
                     cornerWidth: 26, cornerHeight: 26, transform: nil))
    c.clip()
    for i in 0..<11 {
        sRect(c, CGRect(x: 36, y: clothTop + 44 + CGFloat(i) * 84, width: 988, height: 11), 5,
              blue.copy(alpha: 0.20)!)
    }
    for i in 0..<10 {
        sRect(c, CGRect(x: 76 + CGFloat(i) * 100, y: clothTop, width: 11, height: 900), 5,
              blue.copy(alpha: 0.12)!)
    }
    c.restoreGState()

    // far half of the table: two laid places, so the cloth is never a blank field
    c.saveGState(); c.setAlpha(ease(q(f, 4, 14)))
    pSettingC(c, CGPoint(x: 290, y: 712), cloth)
    pSettingC(c, CGPoint(x: 790, y: 712), cloth)
    c.restoreGState()

    // --- three printed rows, present from frame one
    let xs: [CGFloat] = [300, 540, 780]
    let rowY: CGFloat = 1010
    let dropA = back(q(f, 26, 15)), dropB = back(q(f, 32, 15)), dropC = back(q(f, 38, 15))
    let lift = ease(q(f, 54, 26))
    let notch = ease(q(f, 62, 20))
    let nudge = easeIO(q(f, 84, 22))
    let slideB = ease(q(f, 108, 44)) * 1600
    let slideC = ease(q(f, 120, 40)) * 1600

    pRowC(c, CGPoint(x: xs[0], y: rowY), ink: blue, num: lift > 0.5 ? red : blue,
          rev: ease(q(f, -6, 14)))
    pRowC(c, CGPoint(x: xs[1] + nudge * 92, y: rowY - slideB), ink: blue, num: blue,
          rev: ease(q(f, 0, 14)), rot: nudge * 0.21)
    pRowC(c, CGPoint(x: xs[2], y: rowY - slideC), ink: blue, num: blue, rev: ease(q(f, 6, 14)))

    // --- the dishes. The basket is lifted clear of its row; the other two leave with theirs.
    if f >= 26 {
        pBasketC(c, CGPoint(x: xs[0] - lift * 34, y: rowY - (1 - dropA) * 420 - lift * 172),
                 lift: lift, notch: notch)
    }
    if f >= 32 {
        pOliveDishC(c, CGPoint(x: xs[1] + nudge * 92, y: rowY - (1 - dropB) * 420 - slideB),
                    rot: nudge * 0.21)
    }
    if f >= 38 { pCheesePlateC(c, CGPoint(x: xs[2], y: rowY - (1 - dropC) * 420 - slideC)) }

    // --- total slab at the near edge
    let slab = CGRect(x: 300, y: 1176, width: 480, height: 124)
    sRect(c, slab.offsetBy(dx: 7, dy: 11), 22, oRGB("#000000", 0.26))
    sRect(c, slab, 22, oRGB("#FBF6EA"))
    sRect(c, CGRect(x: slab.minX + 30, y: slab.minY + 34, width: 132, height: 24), 12,
          blue.copy(alpha: 0.75)!)
    sRect(c, CGRect(x: slab.minX + 30, y: slab.minY + 70, width: 82, height: 18), 9,
          blue.copy(alpha: 0.45)!)
    let resolve = back(q(f, 158, 22))
    if resolve < 0.04 {
        dash9C(c, CGPoint(x: slab.minX + 208, y: slab.midY), CGPoint(x: slab.maxX - 30, y: slab.midY),
               11, blue.copy(alpha: 0.32)!, on: 20, off: 15)
    } else {
        c.saveGState()
        let cx = slab.maxX - 104, cy = slab.midY
        c.translateBy(x: cx, y: CH - cy); c.scaleBy(x: resolve, y: resolve)
        c.translateBy(x: -cx, y: -(CH - cy))
        sRect(c, CGRect(x: cx - 70, y: cy - 40, width: 140, height: 80), 16, red)
        sRect(c, CGRect(x: cx - 48, y: cy - 24, width: 22, height: 48), 9, oRGB("#FBF6EA"))
        sRect(c, CGRect(x: cx - 14, y: cy - 24, width: 52, height: 48), 9, oRGB("#FBF6EA"))
        c.restoreGState()
        if f < 190 {
            let g = pulse(q(f, 158, 30))
            sEllipse(c, CGPoint(x: xs[0], y: rowY), 150 + g * 44, 88 + g * 26,
                     red.copy(alpha: 0.24 * (1 - g))!)
        }
    }

    caption(c, s8(r, "line1"), f: f, at: 122)
}

// MARK: - 42 bite-latch (Bangladesh)

private func pMoundC(_ c: CGContext, cx: CGFloat, base: CGFloat, level: CGFloat, lone: Bool) {
    guard level > 0.01 else { return }
    if lone {
        sEllipse(c, CGPoint(x: cx - 24, y: base - 22), 70, 30, oRGB("#F6E9CE"))
        sEllipse(c, CGPoint(x: cx - 24, y: base - 30), 50, 20, oRGB("#FFF7E6"))
        return
    }
    let w = 178 * (0.42 + 0.58 * level), h = 168 * level
    var pts: [CGPoint] = []
    for i in 0...26 {
        let t = CGFloat(i) / 26
        let x = cx - w + 2 * w * t
        pts.append(CGPoint(x: x, y: base - h * cos((t - 0.5) * .pi)))
    }
    pts.append(CGPoint(x: cx + w, y: base))
    pts.append(CGPoint(x: cx - w, y: base))
    sPoly(c, pts, oRGB("#F6E9CE"))
    for i in 0..<5 {
        let t = CGFloat(i) / 4
        let x = cx - w * 0.8 + 1.6 * w * t
        let y = base - h * cos((x - cx) / (2 * w) * .pi) * 0.55
        sEllipse(c, CGPoint(x: x, y: y), 16, 9, oRGB("#FFFBF0", 0.75))
    }
}

private func pPlate42C(_ c: CGContext, cx: CGFloat, top: CGFloat, scale s: CGFloat = 1) {
    sPoly(c, [CGPoint(x: cx - 210 * s, y: top), CGPoint(x: cx + 210 * s, y: top),
              CGPoint(x: cx + 150 * s, y: top + 56 * s), CGPoint(x: cx - 150 * s, y: top + 56 * s)],
          oRGB("#FBF7F0"))
    sRect(c, CGRect(x: cx - 212 * s, y: top - 13, width: 424 * s, height: 17), 8, oRGB("#1D7260"))
    sPoly(c, [CGPoint(x: cx - 150 * s, y: top + 56 * s), CGPoint(x: cx + 150 * s, y: top + 56 * s),
              CGPoint(x: cx + 128 * s, y: top + 76 * s), CGPoint(x: cx - 128 * s, y: top + 76 * s)],
          oRGB("#D8D2C6"))
}

private func pLadleC(_ c: CGContext, x: CGFloat, tip: CGFloat, _ col: CGColor) {
    let a = CGPoint(x: x - 430, y: 676), b = CGPoint(x: x, y: 782 + tip * 66)
    sLine(c, a, b, 32, col)
    sRect(c, CGRect(x: a.x - 46, y: a.y - 34, width: 92, height: 68), 22, aShade(col, 0.82))
    c.saveGState()
    c.translateBy(x: b.x, y: CH - b.y); c.rotate(by: -tip * 0.9)
    c.setFillColor(col)
    c.fillEllipse(in: CGRect(x: -78, y: -78, width: 156, height: 96))
    c.setFillColor(aShade(col, 0.72))
    c.fill(CGRect(x: -78, y: -8, width: 156, height: 16))
    c.restoreGState()
}

func sceneBiteLatch(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#0F3D2A"), accent = c8(r, "accent", "#2CDDB8")
    ground(c, deep: deep, accent: accent, f: f, pattern: .grid, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let scarlet = oRGB("#E8402F"), charcoal = oRGB("#5F6E6A"), bone = oRGB("#FBF7F0")
    let plateTop: CGFloat = 1234, cx: CGFloat = 460

    // machine frame: rail, hangers, the post that carries the pivot
    sRect(c, CGRect(x: 520, y: 566, width: 512, height: 24), 12, aShade(deep, 0.5))
    for x in [CGFloat(590), 760, 900, 1006] {
        sRect(c, CGRect(x: x - 10, y: 586, width: 20, height: 36), 9, aShade(deep, 0.5))
    }
    sRect(c, CGRect(x: 746, y: 590, width: 28, height: 312), 14, aShade(deep, 0.42))
    // the stop the withheld ladle strains against
    sRect(c, CGRect(x: 96, y: 596, width: 40, height: 220), 14, charcoal)
    sRect(c, CGRect(x: 96, y: 596, width: 40, height: 26), 10, aShade(charcoal, 0.7))

    // the table: surface band and front face
    sRect(c, CGRect(x: 0, y: 1290, width: CW, height: 62), 0, aShade(deep, 0.62))
    sRect(c, CGRect(x: 0, y: 1290, width: CW, height: 13), 0, aTint(deep, 0.20))
    sRect(c, CGRect(x: 0, y: 1352, width: CW, height: 92), 0, aShade(deep, 0.66))
    sRect(c, CGRect(x: 0, y: 1352, width: CW, height: 10), 0, aTint(deep, 0.10))
    for i in 0..<6 {
        sRect(c, CGRect(x: 30 + CGFloat(i) * 178, y: 1372, width: 148, height: 54), 12,
              aShade(deep, 0.50))
        sRect(c, CGRect(x: 30 + CGFloat(i) * 178, y: 1372, width: 148, height: 8), 4,
              aShade(deep, 0.40))
    }

    // --- mound level over time
    let level = key9C(f, [(0, 1.0), (8, 1.0), (10, 0.80), (18, 0.80), (20, 0.60), (28, 0.60),
                          (30, 0.40), (38, 0.40), (40, 0.20), (44, 0.20), (46, 0.0), (52, 0.0),
                          (57, 1.0), (62, 1.0), (64, 0.74), (70, 0.74), (72, 0.50), (76, 0.50),
                          (78, 0.26), (82, 0.26), (84, 0.0), (90, 0.0), (95, 1.0), (104, 1.0),
                          (106, 0.74), (112, 0.74), (114, 0.50), (120, 0.50), (122, 0.34),
                          (128, 0.34), (131, 0.19), (198, 0.19)])
    let lone = f >= 131
    let tipY = plateTop - 168 * level * (lone ? 0.30 : 0.94)
    let piv = CGPoint(x: 760, y: 902)
    let armL: CGFloat = 430, armR: CGFloat = 214
    let th = asin(min(0.93, max(0, (tipY - piv.y) / armL)))
    let tip = CGPoint(x: piv.x - armL * cos(th), y: piv.y + armL * sin(th))
    let far = CGPoint(x: piv.x + armR * cos(th), y: piv.y - armR * sin(th))
    let released = level < 0.03 && f > 20

    // a queue of clean plates waiting at the far end of the table
    for k in 0..<3 {
        pPlate42C(c, cx: 150 + CGFloat(k) * 7, top: 1268 - CGFloat(k) * 19, scale: 0.5)
    }

    pPlate42C(c, cx: cx, top: plateTop)
    pMoundC(c, cx: cx, base: plateTop, level: level, lone: lone)

    for (i, t) in [10, 20, 30, 40, 64, 72, 78, 106, 114, 122].enumerated() {
        let p = q(f, t, 14)
        if p > 0 && p < 1 {
            sEllipse(c, CGPoint(x: cx + 70 + p * 160, y: plateTop - 130 - p * 190 + sRnd(i) * 30),
                     28 * (1 - p * 0.5), 18 * (1 - p * 0.5), oRGB("#F6E9CE", 1 - p))
        }
    }
    for i in 0..<3 {
        let ph = CGFloat(f) * 0.05 + CGFloat(i) * 2.1
        var pts: [CGPoint] = []
        for k in 0...8 {
            let t = CGFloat(k) / 8
            pts.append(CGPoint(x: cx - 60 + CGFloat(i) * 62 + sin(ph + t * 3.4) * 22,
                               y: plateTop - 190 * level - 30 - t * 150))
        }
        stroke9C(c, pts, 9, oRGB("#FFFFFF", 0.18 + 0.12 * level))
    }

    // --- the lever
    sLine(c, tip, far, 24, scarlet)
    sEllipse(c, tip, 27, 27, scarlet)
    sEllipse(c, CGPoint(x: tip.x, y: tip.y + 6), 13, 13, aShade(scarlet, 0.6))
    sEllipse(c, piv, 32, 32, aShade(scarlet, 0.55))
    sEllipse(c, piv, 14, 14, bone)

    // --- the spring catch: a pawl over a notch on the long arm
    let hookB = CGPoint(x: far.x + 86, y: far.y - 6 + (released ? 54 : 0))
    sLine(c, CGPoint(x: hookB.x + 26, y: 600), CGPoint(x: hookB.x + 26, y: hookB.y - 22), 9,
          charcoal)
    for i in 0..<6 {
        let yy = 606 + CGFloat(i) * 17
        sLine(c, CGPoint(x: hookB.x + 6, y: yy), CGPoint(x: hookB.x + 46, y: yy + 9), 9,
              released ? charcoal : scarlet)
    }
    sLine(c, far, hookB, 18, released ? charcoal : scarlet)
    sEllipse(c, hookB, 23, 23, released ? charcoal : scarlet)
    if !released {
        sRect(c, CGRect(x: hookB.x - 14, y: hookB.y + 16, width: 28, height: 40), 10, scarlet)
    }

    // --- ladle: in on release, straining against the stop later
    let inA = ease(q(f, 46, 9)) - ease(q(f, 60, 10))
    let inB = ease(q(f, 84, 7)) - ease(q(f, 96, 9))
    let strain = (pulse(q(f, 146, 14)) + pulse(q(f, 162, 14))) * 0.30
        + wob(q(f, 150, 34), 0.05, 7)
    let ladX = 232 + (inA + inB) * 350 + strain * 250
    pLadleC(c, x: ladX, tip: max(inA, inB) > 0.6 ? ease(q(f, f < 70 ? 52 : 90, 6)) : 0, charcoal)
    for t in [52, 90] {
        let p = q(f, t, 8)
        if p > 0 && p < 1 {
            for i in 0..<7 {
                sEllipse(c, CGPoint(x: cx - 60 + CGFloat(i) * 22 + sRnd(i * 3) * 20,
                                    y: 860 + p * (340 + sRnd(i) * 40)), 21, 15, oRGB("#F6E9CE"))
            }
        }
    }

    // --- second plate in the corner, tripping on its own
    let p2 = ease(q(f, 174, 14))
    c.saveGState()
    c.translateBy(x: 1010, y: CH - 1286); c.scaleBy(x: 0.62, y: 0.62)
    c.translateBy(x: -1010, y: -(CH - 1286))
    pPlate42C(c, cx: 1010, top: plateTop, scale: 1)
    pMoundC(c, cx: 1010, base: plateTop, level: max(0, 1 - p2 * 1.7), lone: false)
    let t2 = plateTop - 158 * max(0, 1 - p2 * 1.7)
    sLine(c, CGPoint(x: 900, y: t2), CGPoint(x: 1180, y: t2 - 150), 22, scarlet)
    sEllipse(c, CGPoint(x: 900, y: t2), 25, 25, scarlet)
    if p2 > 0.6 {
        let sw = ease(q(f, 186, 10))
        sLine(c, CGPoint(x: 1240 - sw * 260, y: 1030), CGPoint(x: 1300, y: 960), 30, charcoal)
        sEllipse(c, CGPoint(x: 1240 - sw * 260, y: 1038), 62, 40, charcoal)
    }
    c.restoreGState()

    caption(c, s8(r, "line1"), f: f, at: 120)
}

// MARK: - 43 corner-split (Myanmar)

private func pPostC(_ c: CGContext, _ p: CGPoint, lit: CGFloat, _ red: CGColor) {
    if lit > 0.02 {
        sEllipse(c, p, 68 + lit * 30, 68 + lit * 30, red.copy(alpha: 0.24 * lit)!)
    }
    let body = mix9C(oRGB("#FBF5E4"), red, lit)
    sEllipse(c, CGPoint(x: p.x + 5, y: p.y + 12), 38, 38, oRGB("#000000", 0.22))
    sRect(c, CGRect(x: p.x - 29, y: p.y - 24, width: 58, height: 74), 16, body)
    sEllipse(c, CGPoint(x: p.x, y: p.y - 28), 35, 35, body)
    sPoly(c, [CGPoint(x: p.x, y: p.y - 82), CGPoint(x: p.x + 19, y: p.y - 36),
              CGPoint(x: p.x - 19, y: p.y - 36)], mix9C(oRGB("#E9C349"), red, lit * 0.6))
    sEllipse(c, CGPoint(x: p.x, y: p.y - 6), 13, 13, oRGB("#FFFFFF", 0.5))
}

/// The walker: a dark token with a pale collar, so it never merges with a post it stands beside.
private func pTokenC(_ c: CGContext, _ p: CGPoint, w: CGFloat, h: CGFloat) {
    sEllipse(c, CGPoint(x: p.x, y: p.y + h * 0.95), w * 0.9, w * 0.32, oRGB("#000000", 0.26))
    sRect(c, CGRect(x: p.x - w - 7, y: p.y - h - 7, width: w * 2 + 14, height: h * 2 + 14),
          min(w, h) + 7, oRGB("#FBF5E4"))
    sRect(c, CGRect(x: p.x - w, y: p.y - h, width: w * 2, height: h * 2), min(w, h),
          oRGB("#22301C"))
    sEllipse(c, CGPoint(x: p.x, y: p.y - h * 0.42), w * 0.5, w * 0.5, oRGB("#5E7A4A"))
}

func sceneCornerSplit(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D350F"), accent = c8(r, "accent", "#DDBE2C")
    ground(c, deep: deep, accent: accent, f: f, pattern: .arcs, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let red = oRGB("#EA2839"), cyan = oRGB("#9FE8F0"), gold = oRGB("#E9C349")
    let x0: CGFloat = 190, x1: CGFloat = 950, y0: CGFloat = 550, y1: CGFloat = 1310
    let build = ease(q(f, -8, 22))
    let mid = CGPoint(x: (x0 + x1) / 2, y: (y0 + y1) / 2)

    // platform in plan, stepped terrace, central stupa
    c.saveGState()
    c.translateBy(x: mid.x, y: CH - mid.y); c.scaleBy(x: build, y: build)
    c.translateBy(x: -mid.x, y: -(CH - mid.y))
    sRect(c, CGRect(x: x0 - 50, y: y0 - 44, width: x1 - x0 + 100, height: y1 - y0 + 100), 28,
          oRGB("#000000", 0.26))
    sRect(c, CGRect(x: x0 - 56, y: y0 - 56, width: x1 - x0 + 112, height: y1 - y0 + 112), 28,
          aShade(gold, 0.58))
    sRect(c, CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0), 20, oRGB("#F4E7C4"))
    sRect(c, CGRect(x: x0 + 74, y: y0 + 74, width: x1 - x0 - 148, height: y1 - y0 - 148), 16, gold)
    sRect(c, CGRect(x: x0 + 148, y: y0 + 148, width: x1 - x0 - 296, height: y1 - y0 - 296), 14,
          oRGB("#F7EFD8"))
    sEllipse(c, mid, 124, 124, aShade(gold, 0.9))
    sEllipse(c, mid, 104, 104, oRGB("#F7EFD8"))
    sPoly(c, [CGPoint(x: mid.x, y: mid.y - 140), CGPoint(x: mid.x + 80, y: mid.y + 78),
              CGPoint(x: mid.x - 80, y: mid.y + 78)], gold)
    sEllipse(c, mid, 42, 42, aShade(gold, 0.82))
    sEllipse(c, CGPoint(x: mid.x, y: mid.y), 16, 16, oRGB("#F7EFD8"))
    c.restoreGState()

    // eight posts, clockwise from east, plus the extra Wednesday post
    let ring: [CGPoint] = [CGPoint(x: x1, y: (y0 + y1) / 2), CGPoint(x: x1, y: y1),
                           CGPoint(x: (x0 + x1) / 2, y: y1), CGPoint(x: x0, y: y1),
                           CGPoint(x: x0, y: (y0 + y1) / 2), CGPoint(x: x0, y: y0),
                           CGPoint(x: (x0 + x1) / 2, y: y0), CGPoint(x: x1, y: y0)]
    let extra = CGPoint(x: x1 + 66, y: y0 + 54)
    /// the walker's lane, inset from the posts so it never hides behind one
    func lane(_ p: CGPoint) -> CGPoint {
        let dx = mid.x - p.x, dy = mid.y - p.y
        let d = max(1, sqrt(dx * dx + dy * dy))
        return CGPoint(x: p.x + dx / d * 78, y: p.y + dy / d * 78)
    }

    let legStart = 32, legLen = 8
    func legPos(_ i: Int, _ p: CGFloat) -> CGPoint {
        let a = lane(ring[i % 8]), b = lane(ring[(i + 1) % 8])
        let t = easeIO(p)
        return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
    var litAt: [Int] = [28]
    for i in 0..<7 { litAt.append(legStart + (i + 1) * legLen) }

    for (i, p) in ring.enumerated() {
        let lit = ease(q(f, litAt[i], 10))
        pPostC(c, p, lit: lit, red)
        // the water stroke that lights it
        let w = pulse(q(f, litAt[i] - 5, 12))
        if w > 0.02 {
            let l = lane(p)
            stroke9C(c, [CGPoint(x: l.x + (p.x - l.x) * 0.1, y: l.y - 40),
                         CGPoint(x: l.x + (p.x - l.x) * 0.6, y: l.y - 20 + (p.y - l.y) * 0.4),
                         CGPoint(x: p.x, y: p.y + 6)], 12, cyan.copy(alpha: w)!)
            sEllipse(c, CGPoint(x: p.x, y: p.y + 10), 20 * w, 8 * w, cyan.copy(alpha: w)!)
        }
    }
    let extraIn = back(q(f, 104, 14))
    if extraIn > 0.02 {
        c.saveGState()
        c.translateBy(x: extra.x, y: CH - extra.y); c.scaleBy(x: extraIn, y: extraIn)
        c.translateBy(x: -extra.x, y: -(CH - extra.y))
        pPostC(c, extra, lit: ease(q(f, 122, 10)), red)
        c.restoreGState()
    }

    // --- the walker: one body, dividing at the Wednesday corner and rejoining
    let splitStart = 88, hardSplit = 104, mergeStart = 128, mergeEnd = 144
    let corner = lane(ring[7])
    let exLane = CGPoint(x: (lane(extra).x + extra.x) / 2, y: extra.y + 74)
    if f < splitStart {
        let idx = max(0, min(6, (f - legStart) / legLen))
        let p = f < legStart ? 0 : CGFloat((f - legStart) % legLen) / CGFloat(legLen)
        let pos = f < legStart ? lane(ring[0]) : legPos(idx, p)
        let st = 1 + abs(sin(CGFloat(f) * 0.5)) * 0.14
        pTokenC(c, pos, w: 47 / st, h: 47 * st)
    } else if f < hardSplit {
        let t = q(f, splitStart, hardSplit - splitStart)
        pTokenC(c, CGPoint(x: corner.x, y: corner.y - t * 30), w: 47 * (1 - t * 0.44),
                h: 47 * (1 + t * 1.6))
        if t > 0.5 {
            sRect(c, CGRect(x: corner.x - 54, y: corner.y - 8, width: 108, height: 16), 8,
                  red.copy(alpha: (t - 0.5) * 2)!)
        }
    } else if f < mergeEnd {
        let step = ease(q(f, hardSplit, 14))
        let rejoin = f >= mergeStart ? ease(q(f, mergeStart, mergeEnd - mergeStart)) : 0
        let sx = step * (1 - rejoin)
        pTokenC(c, CGPoint(x: corner.x - sx * 26, y: corner.y + 40 - sx * 40), w: 35, h: 35)
        pTokenC(c, CGPoint(x: corner.x + sx * (exLane.x - corner.x),
                           y: corner.y - 40 + sx * (exLane.y - corner.y + 40)), w: 35, h: 35)
    } else {
        let t = q(f, 148, 16)
        pTokenC(c, legPos(7, t), w: 47, h: 47)
    }

    // --- seven ghost ticks against eight lit posts
    let tickIn = ease(q(f, 156, 22))
    if tickIn > 0.02 {
        for i in 0..<8 {
            let x = 306 + CGFloat(i) * 62 + (i == 7 ? 46 : 0)
            let ghost = i < 7
            if !ghost {
                sEllipse(c, CGPoint(x: x, y: 502), 40 * tickIn, 50 * tickIn,
                         red.copy(alpha: 0.22 * tickIn)!)
            }
            sRect(c, CGRect(x: x - 11, y: 470, width: 22, height: 66 * tickIn), 11,
                  ghost ? oRGB("#FBF5E4", 0.45 * tickIn) : red.copy(alpha: tickIn)!)
        }
    }

    caption(c, s8(r, "line1"), f: f, at: 124)
}

// MARK: - 44 two-storeys (Libya)

/// A band of packed cubes: one flat mass with slot lines, so the town reads as built, not drawn.
private func pCubeBandC(_ c: CGContext, _ rect: CGRect, _ base: CGColor, seed: Int) {
    sRect(c, rect, 10, base)
    var x = rect.minX
    var i = seed
    while x < rect.maxX {
        let w = min(72 + sRnd(i * 7) * 46, rect.maxX - x)
        let h = rect.height * (0.30 + sRnd(i * 3) * 0.46)
        sRect(c, CGRect(x: x + 4, y: rect.minY + 6, width: max(0, w - 8), height: h), 8,
              sRnd(i * 11) > 0.5 ? aTint(base, 0.12) : aShade(base, 0.90))
        sLine(c, CGPoint(x: x, y: rect.minY + 4), CGPoint(x: x, y: rect.maxY - 4), 4,
              aShade(base, 0.72))
        x += w; i += 1
    }
    sRect(c, CGRect(x: rect.minX, y: rect.maxY - 10, width: rect.width, height: 10), 5,
          aShade(base, 0.78))
}

func sceneTwoStoreys(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D1C0F"), accent = c8(r, "accent", "#DD372C")
    ground(c, deep: deep, accent: accent, f: f, pattern: .stripes, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let honey = oRGB("#D9A24E"), stone = oRGB("#E8D9B6"), night = oRGB("#160E0A")
    let chalk = oRGB("#F6F0E2"), green = oRGB("#239E46"), red = oRGB("#D8402C")
    let amber = oRGB("#FFC85A")
    let L: CGFloat = 60, R: CGFloat = 1020

    // sky furniture, so the frame above the town is never bare
    sEllipse(c, CGPoint(x: 880, y: 545), 74, 74, oRGB("#F6C860", 0.55))
    sEllipse(c, CGPoint(x: 880, y: 545), 54, 54, oRGB("#FBE3A0"))
    for i in 0..<3 {
        let ph = CGFloat(f) * 0.6 + CGFloat(i) * 40
        sLine(c, CGPoint(x: 120 + CGFloat(i) * 300, y: 620 + CGFloat(i % 2) * 34),
              CGPoint(x: 240 + CGFloat(i) * 300 + sin(ph * 0.02) * 20,
                      y: 620 + CGFloat(i % 2) * 34), 9, oRGB("#FFFFFF", 0.14))
    }
    var dune: [CGPoint] = []
    for i in 0...12 {
        let t = CGFloat(i) / 12
        dune.append(CGPoint(x: t * CW, y: 812 - sin(t * 3.1 + 0.6) * 44))
    }
    dune.append(CGPoint(x: CW, y: 1000)); dune.append(CGPoint(x: 0, y: 1000))
    sPoly(c, dune, aShade(honey, 0.58))
    for x in [CGFloat(150), 300, 980] {
        sLine(c, CGPoint(x: x, y: 810), CGPoint(x: x - 6, y: 700), 12, aShade(honey, 0.45))
        for k in 0..<5 {
            let a = -2.5 + CGFloat(k) * 0.62
            sLine(c, CGPoint(x: x - 6, y: 700), CGPoint(x: x - 6 + cos(a) * 62, y: 700 + sin(a) * 44),
                  10, aShade(green, 0.55))
        }
    }

    // the ground the town stands on, so the frame below it is not a hole
    sRect(c, CGRect(x: 0, y: 1330, width: CW, height: 150), 0, aShade(honey, 0.70))
    aTornEdge(c, y: 1338, colour: aShade(honey, 0.70), seed: 5, above: false, amp: 18)
    for i in 0..<16 {
        sEllipse(c, CGPoint(x: 40 + CGFloat(i) * 68 + sRnd(i * 3) * 30, y: 1390 + sRnd(i * 7) * 60),
                 22 + sRnd(i) * 16, 7, aShade(honey, 0.58))
    }
    sRect(c, CGRect(x: 0, y: 1466, width: CW, height: CH - 1466), 0, deep)

    // --- delamination
    let lift = back(q(f, 42, 18)) * 200
    let roofTop = 820 - lift
    let jn = ease(q(f, 60, 18))

    // lower storey: the packed mass and, inside it, the slots that become one alley
    pCubeBandC(c, CGRect(x: L, y: 960, width: R - L, height: 380), honey, seed: 3)
    let slotXs: [CGFloat] = [140, 300, 460, 620, 780, 940]
    for sx in slotXs {
        let w = lerp9C(30, 190, jn)
        sRect(c, CGRect(x: sx - w / 2, y: 1072, width: w, height: 108), 6, night)
    }
    if jn > 0.02 {
        sRect(c, CGRect(x: L, y: 1072, width: (R - L) * jn, height: 108), 6, night)
    }
    // palm-trunk beams over the alley, and lidded arcades between them
    let beams: [CGFloat] = [220, 380, 540, 700, 860]
    for (i, bx) in beams.enumerated() {
        sRect(c, CGRect(x: bx - 44, y: 1064, width: 88, height: 26), 12, aShade(honey, 0.52))
        for k in 0..<3 {
            sLine(c, CGPoint(x: bx - 30 + CGFloat(k) * 30, y: 1066),
                  CGPoint(x: bx - 30 + CGFloat(k) * 30, y: 1088), 4, aShade(honey, 0.36))
        }
        if i % 2 == 0 {
            sRect(c, CGRect(x: bx + 46, y: 1072, width: 70, height: 16), 8, aShade(honey, 0.62))
        }
    }

    // upper storey: roof slabs, parapets, stair boxes, and the pale linked ribbon.
    // Before the lift it shares the honey of the mass below, so the town reads as ONE block.
    pCubeBandC(c, CGRect(x: L, y: roofTop, width: R - L, height: 260),
               mix9C(honey, stone, ease(q(f, 40, 26))), seed: 21)
    for i in 0..<9 {
        let x = L + 40 + CGFloat(i) * 108
        sRect(c, CGRect(x: x, y: roofTop - 26, width: 66, height: 30), 8, aShade(stone, 0.86))
        if i % 3 == 1 {
            sRect(c, CGRect(x: x + 12, y: roofTop - 62, width: 44, height: 40), 8,
                  aShade(stone, 0.74))
        }
    }
    let gaps: [CGFloat] = [300, 480, 660, 840]
    sRect(c, CGRect(x: L, y: roofTop + 8, width: R - L, height: 30), 14, chalk)
    for gx in gaps {
        sRect(c, CGRect(x: gx - 30, y: roofTop + 8, width: 60, height: 30), 0,
              aShade(honey, 0.42))
        if jn > 0.3 {
            sRect(c, CGRect(x: gx - 34, y: roofTop + 12, width: 68, height: 22), 6,
                  aShade(honey, 0.72))
            for k in 0..<3 {
                sLine(c, CGPoint(x: gx - 22 + CGFloat(k) * 22, y: roofTop + 12),
                      CGPoint(x: gx - 22 + CGFloat(k) * 22, y: roofTop + 34), 4, aShade(honey, 0.5))
            }
        }
    }

    // house columns, left and right, spanning both storeys
    let glow = ease(q(f, 168, 18))
    for (hx, isRight) in [(CGFloat(140), false), (CGFloat(940), true)] {
        sRect(c, CGRect(x: hx - 52, y: roofTop, width: 104, height: 260), 10, aShade(stone, 0.92))
        sRect(c, CGRect(x: hx - 52, y: 960, width: 104, height: 380), 10, aShade(honey, 0.92))
        for k in 0..<2 {
            let wy = roofTop + 120 + CGFloat(k) * 84
            sRect(c, CGRect(x: hx - 24, y: wy, width: 48, height: 56), 10,
                  isRight ? mix9C(night, amber, glow) : aShade(night, 1.0))
        }
        sRect(c, CGRect(x: hx - 24, y: 1210, width: 48, height: 76), 10,
              isRight ? mix9C(night, amber, glow) : night)
    }

    // --- two routes, same speed, never meeting
    let tp = q(f, 78, 60)
    func lowerY(_ x: CGFloat) -> CGFloat {
        var y: CGFloat = 1112
        for b in beams { y += 42 * exp(-pow((x - b) / 48, 2)) }
        return y
    }
    func upperY(_ x: CGFloat) -> CGFloat {
        var y = roofTop + 22
        for g in gaps { y -= 58 * exp(-pow((x - g) / 42, 2)) }
        return y
    }
    if tp > 0 {
        let headX = 140 + (940 - 140) * tp
        var lo: [CGPoint] = [], up: [CGPoint] = []
        var x: CGFloat = 140
        while x <= headX {
            lo.append(CGPoint(x: x, y: lowerY(x))); up.append(CGPoint(x: x, y: upperY(x)))
            x += 8
        }
        lo.append(CGPoint(x: headX, y: lowerY(headX))); up.append(CGPoint(x: headX, y: upperY(headX)))
        stroke9C(c, lo, 12, red)
        stroke9C(c, up, 12, green)
        sEllipse(c, CGPoint(x: headX, y: lowerY(headX)), 21, 21, red)
        sEllipse(c, CGPoint(x: headX, y: lowerY(headX)), 9, 9, chalk)
        sEllipse(c, CGPoint(x: headX, y: upperY(headX)), 21, 21, green)
        sEllipse(c, CGPoint(x: headX, y: upperY(headX)), 9, 9, chalk)
    }
    // the gap that never closes, called out once both have arrived
    if glow > 0.02 {
        dash9C(c, CGPoint(x: 500, y: roofTop + 268), CGPoint(x: 500, y: 952), 8,
               chalk.copy(alpha: 0.5 * glow)!, on: 16, off: 14)
    }

    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 45 stack-telescope (Albania)

private func pNoteC(_ c: CGContext, _ rect: CGRect, _ body: CGColor, fresh: Bool) {
    sRect(c, rect.offsetBy(dx: 4, dy: 6), 12, oRGB("#000000", 0.22))
    sRect(c, rect, 12, body)
    sRect(c, rect.insetBy(dx: 10, dy: 8), 8, aShade(body, fresh ? 0.96 : 0.92))
    let nw = rect.height * 0.52
    sRect(c, CGRect(x: rect.minX + 16, y: rect.midY - nw / 2, width: nw * 0.62, height: nw), 6,
          fresh ? oRGB("#B4472F") : aShade(body, 0.72))
    sEllipse(c, CGPoint(x: rect.maxX - 40, y: rect.midY), 18, rect.height * 0.30,
             aShade(body, 0.80))
    for k in 0..<3 {
        sLine(c, CGPoint(x: rect.minX + 60, y: rect.midY - 10 + CGFloat(k) * 10),
              CGPoint(x: rect.maxX - 66, y: rect.midY - 10 + CGFloat(k) * 10), 4,
              aShade(body, 0.78))
    }
}

func sceneStackTelescope(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D0F12"), accent = c8(r, "accent", "#DD472C")
    ground(c, deep: deep, accent: accent, f: f, pattern: .grid, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let wall = oRGB("#E4D9C2"), frame = oRGB("#1B1614"), redA = oRGB("#C8332B")
    let olive = oRGB("#8C8A6E"), cream = oRGB("#F6EFDC"), wood = oRGB("#9A6A38")
    let draw = ease(q(f, -6, 22))

    // stone wall and stall frame
    sRect(c, CGRect(x: 60, y: 520, width: 960, height: 920 * draw), 16, wall)
    for i in 0..<7 {
        sLine(c, CGPoint(x: 60, y: 560 + CGFloat(i) * 122), CGPoint(x: 1020, y: 560 + CGFloat(i) * 122),
              5, oRGB("#CBBEA2", 0.7))
    }
    sRect(c, CGRect(x: 60, y: 556, width: 960, height: 88), 10, redA)
    for i in 0..<12 {
        sEllipse(c, CGPoint(x: 96 + CGFloat(i) * 82, y: 644), 42, 22, redA)
    }
    sRect(c, CGRect(x: 60, y: 556, width: 960, height: 18), 8, aShade(redA, 0.78))
    sRect(c, CGRect(x: 92, y: 640, width: 22, height: 780), 10, frame)
    sRect(c, CGRect(x: 966, y: 640, width: 22, height: 780), 10, frame)
    // hanging produce, so the middle of the stall stays furnished after the tower goes
    sRect(c, CGRect(x: 100, y: 672, width: 880, height: 12), 6, frame)
    for i in 0..<6 {
        let x = 150 + CGFloat(i) * 152
        let sw = sin(CGFloat(f) * 0.05 + CGFloat(i)) * 6
        sLine(c, CGPoint(x: x, y: 678), CGPoint(x: x + sw, y: 740), 6, frame)
        for k in 0..<4 {
            let cy = 758 + CGFloat(k) * 34
            sEllipse(c, CGPoint(x: x + sw * 1.4 + (sRnd(i * 7 + k) - 0.5) * 26, y: cy),
                     30, 26, k % 2 == 0 ? oRGB("#C0492E") : oRGB("#6E8C3A"))
        }
    }

    // crate
    sRect(c, CGRect(x: 340, y: 1160, width: 400, height: 212), 14, wood)
    sRect(c, CGRect(x: 340, y: 1160, width: 400, height: 22), 10, aTint(wood, 0.24))
    for i in 0..<3 {
        sRect(c, CGRect(x: 356, y: 1200 + CGFloat(i) * 56, width: 368, height: 36), 8,
              aShade(wood, 0.88))
    }

    // chalk board with the pinned note at reference height
    sRect(c, CGRect(x: 760, y: 1000, width: 250, height: 200), 14, oRGB("#2C3A33"))
    sRect(c, CGRect(x: 772, y: 1012, width: 226, height: 176), 10, oRGB("#37483F"))
    sRect(c, CGRect(x: 792, y: 1040, width: 150, height: 12), 6, oRGB("#EDE6D2", 0.75))
    let boardNote = CGRect(x: 780, y: 1100, width: 216, height: 60)
    pNoteC(c, boardNote, cream, fresh: true)
    sEllipse(c, CGPoint(x: boardNote.midX, y: boardNote.minY + 6), 12, 12, redA)

    // --- the tower
    let bw: CGFloat = 264, bh: CGFloat = 60, bx: CGFloat = 408
    func brickRect(_ i: Int) -> CGRect {
        CGRect(x: bx, y: 1100 - CGFloat(i) * bh, width: bw, height: bh)
    }
    for i in stride(from: 9, through: 0, by: -1) {
        let arrive = back(q(f, 30 + (9 - i) * 4, 12))
        guard arrive > 0.01 else { continue }
        var rect = brickRect(i)
        rect.origin.y -= (1 - arrive) * 420
        if i > 0 {
            let nest = ease(q(f, 96 + (9 - i) * 4, 9))
            if nest > 0 {
                let d = CGFloat(9 - i) * 2.4
                let tgt = CGRect(x: bx + d, y: 1100 + d * 0.4, width: bw - d * 2, height: bh - d * 0.8)
                rect = CGRect(x: lerp9C(rect.minX, tgt.minX, nest), y: lerp9C(rect.minY, tgt.minY, nest),
                              width: lerp9C(rect.width, tgt.width, nest),
                              height: lerp9C(rect.height, tgt.height, nest))
            }
        }
        pNoteC(c, rect, i == 0 ? cream : olive, fresh: i == 0)
    }

    // --- the wallet and its nine peeled notes
    let open = ease(q(f, 70, 10)) - ease(q(f, 186, 6))
    let wal = CGRect(x: 786, y: 1236, width: 226, height: 150)
    sRect(c, wal.offsetBy(dx: 5, dy: 8), 16, oRGB("#000000", 0.24))
    sRect(c, wal, 16, oRGB("#5A3A24"))
    c.saveGState()
    c.translateBy(x: wal.minX, y: CH - wal.minY); c.rotate(by: -open * 1.15)
    c.setFillColor(oRGB("#6E4A2E"))
    c.addPath(CGPath(roundedRect: CGRect(x: 0, y: -78, width: 226, height: 78),
                     cornerWidth: 16, cornerHeight: 16, transform: nil))
    c.fillPath()
    c.setFillColor(oRGB("#4A3020"))
    c.fill(CGRect(x: 20, y: -20, width: 186, height: 12))
    c.restoreGState()
    sRect(c, CGRect(x: wal.minX + 20, y: wal.minY + 44, width: 186, height: 46), 9, olive)
    sRect(c, CGRect(x: wal.minX + 20, y: wal.minY + 44, width: 186, height: 12), 6,
          aShade(olive, 0.82))
    sRect(c, CGRect(x: wal.minX, y: wal.midY + 6, width: wal.width, height: 14), 7,
          oRGB("#3E2818"))
    for j in 0..<9 {
        let out = ease(q(f, 74 + j * 2, 20)) - ease(q(f, 168 + j * 2, 20))
        guard out > 0.01 else { continue }
        let a = -0.9 + CGFloat(j) * 0.2
        let tx = 700 + cos(a) * 230, ty = 900 + sin(a) * 210
        let x = lerp9C(wal.midX, tx, out), y = lerp9C(wal.midY, ty, out)
        c.saveGState()
        c.translateBy(x: x, y: CH - y); c.rotate(by: a * 0.5 * out)
        c.translateBy(x: -x, y: -(CH - y))
        pNoteC(c, CGRect(x: x - 76, y: y - 24, width: 152, height: 48), olive, fresh: false)
        c.restoreGState()
    }

    // --- the guide line: surviving brick top against the pinned note top
    let gl = ease(q(f, 144, 16))
    if gl > 0.02 {
        dash9C(c, CGPoint(x: bx + bw, y: 1100), CGPoint(x: bx + bw + (boardNote.minX - bx - bw) * gl,
                                                        y: 1100), 11, redA, on: 22, off: 16)
        sLine(c, CGPoint(x: bx + bw - 5, y: 1068), CGPoint(x: bx + bw - 5, y: 1132), 11, redA)
        if gl > 0.85 {
            sLine(c, CGPoint(x: boardNote.minX + 5, y: 1068),
                  CGPoint(x: boardNote.minX + 5, y: 1132), 11, redA)
            dash9C(c, CGPoint(x: bx + bw, y: 1160), CGPoint(x: boardNote.minX, y: 1160), 9,
                   redA.copy(alpha: 0.7)!, on: 18, off: 14)
        }
    }

    caption(c, s8(r, "line1"), f: f, at: 122)
}

// MARK: - 46 brimming-room (Kyrgyzstan)

private func pBowlOuterC() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 60, y: CH - 612))
    p.addCurve(to: CGPoint(x: 260, y: CH - 1404), control1: CGPoint(x: 60, y: CH - 1150),
               control2: CGPoint(x: 150, y: CH - 1404))
    p.addLine(to: CGPoint(x: 840, y: CH - 1404))
    p.addCurve(to: CGPoint(x: 1020, y: CH - 612), control1: CGPoint(x: 950, y: CH - 1404),
               control2: CGPoint(x: 1020, y: CH - 1150))
    p.closeSubpath()
    return p
}

private func pBowlCavityC() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 150, y: CH - 652))
    p.addCurve(to: CGPoint(x: 320, y: CH - 1356), control1: CGPoint(x: 150, y: CH - 1120),
               control2: CGPoint(x: 215, y: CH - 1356))
    p.addLine(to: CGPoint(x: 780, y: CH - 1356))
    p.addCurve(to: CGPoint(x: 930, y: CH - 652), control1: CGPoint(x: 885, y: CH - 1356),
               control2: CGPoint(x: 930, y: CH - 1120))
    p.closeSubpath()
    return p
}

private func pGuestC(_ c: CGContext, at p: CGPoint, seated: Bool, arm: CGFloat, _ col: CGColor) {
    let skin = oRGB("#F1D6B4")
    if seated {
        sPoly(c, [CGPoint(x: p.x - 96, y: p.y), CGPoint(x: p.x + 96, y: p.y),
                  CGPoint(x: p.x + 58, y: p.y - 150), CGPoint(x: p.x - 58, y: p.y - 150)], col)
    } else {
        sRect(c, CGRect(x: p.x - 54, y: p.y - 152, width: 108, height: 152), 30, col)
    }
    sEllipse(c, CGPoint(x: p.x, y: p.y - 196), 50, 52, skin)
    sRect(c, CGRect(x: p.x - 56, y: p.y - 254, width: 112, height: 34), 14, aShade(col, 0.7))
    sPoly(c, [CGPoint(x: p.x, y: p.y - 294), CGPoint(x: p.x + 40, y: p.y - 226),
              CGPoint(x: p.x - 40, y: p.y - 226)], aShade(col, 0.7))
    if arm > 0.02 {
        sLine(c, CGPoint(x: p.x + 40, y: p.y - 130),
              CGPoint(x: p.x + 74 + arm * 20, y: p.y - 180 - arm * 110), 24, col)
    } else {
        sLine(c, CGPoint(x: p.x + 34, y: p.y - 124), CGPoint(x: p.x + 92, y: p.y - 86), 24, col)
        sEllipse(c, CGPoint(x: p.x + 108, y: p.y - 82), 34, 22, oRGB("#F6EFDC"))
    }
}

func sceneBrimmingRoom(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D160F"), accent = c8(r, "accent", "#DD472C")
    ground(c, deep: deep, accent: accent, f: f, pattern: .waves, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let wallR = oRGB("#C4302B"), gold = oRGB("#E8B23C"), tea = oRGB("#D98A21")
    let cream = oRGB("#F6EFDC"), sky = oRGB("#7FC3E8")
    let green = oRGB("#3FA463"), warn = oRGB("#E7A32C")
    let floorY: CGFloat = 1356

    // outside: daylight and the step he ends up on
    sRect(c, CGRect(x: 866, y: 1010, width: 214, height: 394), 40, sky)
    sRect(c, CGRect(x: 866, y: 1348, width: 214, height: 96), 0, oRGB("#B8A98C"))
    sRect(c, CGRect(x: 866, y: 1348, width: 214, height: 16), 0, oRGB("#D6C7A6"))
    sEllipse(c, CGPoint(x: 1010, y: 1096), 44, 44, oRGB("#FFE9A8", 0.8))

    let draw = ease(q(f, -8, 20))
    c.saveGState()
    c.translateBy(x: 540, y: CH - 1404); c.scaleBy(x: 1, y: draw)
    c.translateBy(x: -540, y: -(CH - 1404))
    c.setFillColor(wallR); c.addPath(pBowlOuterC()); c.fillPath()
    let cav = pBowlCavityC()
    c.setFillColor(aShade(wallR, 0.66)); c.addPath(cav); c.fillPath()
    sRect(c, CGRect(x: 300, y: floorY - 14, width: 500, height: 20), 8, oRGB("#8C3A2C"))
    sRect(c, CGRect(x: 430, y: 1404, width: 220, height: 46), 12, aShade(wallR, 0.86))

    // --- the level
    let lvl = key9C(f, [(0, 1190), (36, 1190), (46, 1146), (56, 1190), (64, 1150), (74, 1190),
                        (78, 1190), (110, 1060), (140, 860), (164, 622), (176, 616),
                        (182, 700), (194, 1190), (198, 1190)])
    let tickY: CGFloat = 1190

    struct Obj { var x: CGFloat; var rel: CGFloat; var w: CGFloat; var h: CGFloat
                 var col: CGColor; var round: CGFloat; var legs: Bool }
    let objs = [Obj(x: 430, rel: 1160, w: 210, h: 86, col: oRGB("#A0642E"), round: 14, legs: true),
                Obj(x: 268, rel: 1086, w: 150, h: 58, col: cream, round: 26, legs: false),
                Obj(x: 690, rel: 1012, w: 118, h: 50, col: oRGB("#4C3A2C"), round: 20, legs: false),
                Obj(x: 766, rel: 946, w: 96, h: 78, col: oRGB("#7E5C3A"), round: 16, legs: false)]
    func objPos(_ o: Obj) -> CGPoint {
        if lvl > o.rel { return CGPoint(x: o.x, y: floorY - o.h / 2) }
        let ride = min(1, (o.rel - lvl) / 90)
        let drift = min(1, (o.rel - lvl) / 240)
        return CGPoint(x: o.x + (station(o.x) - o.x) * drift,
                       y: lerp9C(floorY - o.h / 2, lvl - o.h * 0.30, ride))
    }
    func station(_ x: CGFloat) -> CGFloat { 812 }

    func drawObj(_ o: Obj) {
        let p = objPos(o)
        sRect(c, CGRect(x: p.x - o.w / 2, y: p.y - o.h / 2, width: o.w, height: o.h), o.round, o.col)
        if o.legs {
            sRect(c, CGRect(x: p.x - o.w / 2 + 14, y: p.y + o.h / 2, width: 20, height: 40), 8,
                  aShade(o.col, 0.8))
            sRect(c, CGRect(x: p.x + o.w / 2 - 34, y: p.y + o.h / 2, width: 20, height: 40), 8,
                  aShade(o.col, 0.8))
        } else {
            sRect(c, CGRect(x: p.x - o.w / 2 + 12, y: p.y - o.h / 2 + 10, width: o.w - 24,
                            height: 8), 4, aShade(o.col, 0.86))
        }
    }
    // the second cushion, sliding in while everything is still at rest
    let cush2 = ease(q(f, 40, 18))
    if cush2 > 0.02 {
        sRect(c, CGRect(x: lerp9C(120, 336, cush2) - 70, y: floorY - 56, width: 140, height: 56),
              26, cream)
    }
    let gRel: CGFloat = 900
    let afloat = lvl < gRel
    var gp = CGPoint(x: 470, y: floorY)
    var seated = true, arm: CGFloat = 0
    if afloat {
        let ride = min(1, (gRel - lvl) / 90)
        let drift = min(1, (gRel - lvl) / 230)
        gp = CGPoint(x: 470 + (790 - 470) * drift, y: lerp9C(floorY, lvl + 40, ride))
    }
    let outp = ease(q(f, 168, 16))
    if outp > 0.02 {
        gp = CGPoint(x: lerp9C(790, 986, outp), y: lerp9C(gp.y, 1348, outp))
        seated = false
        arm = ease(q(f, 186, 10))
    }
    // the tea, clipped to the room
    c.saveGState()
    c.addPath(cav); c.clip()
    sRect(c, CGRect(x: 80, y: lvl, width: 900, height: floorY + 60 - lvl), 0, tea.copy(alpha: 0.84)!)
    sRect(c, CGRect(x: 80, y: lvl, width: 900, height: 18), 9, aTint(tea, 0.32))
    for i in 0..<6 {
        let ph = sin(CGFloat(f) * 0.09 + CGFloat(i) * 1.3) * 8
        sEllipse(c, CGPoint(x: 210 + CGFloat(i) * 124, y: lvl + 30 + ph), 48, 10,
                 oRGB("#FFFFFF", 0.16))
    }
    c.restoreGState()
    c.restoreGState()

    // the room's contents read over the tea, afloat or not
    if draw > 0.7 {
        for o in objs {
            drawObj(o)
            if lvl <= o.rel {
                let p = objPos(o)
                sEllipse(c, CGPoint(x: p.x, y: p.y + o.h / 2), o.w * 0.56, 11,
                         oRGB("#B4701A", 0.5))
            }
        }
        if outp <= 0.02 { pGuestC(c, at: gp, seated: true, arm: 0, oRGB("#2F4C6B")) }
    }

    // the rim band, over the tea, so the brim reads as an edge
    sRect(c, CGRect(x: 40, y: 594, width: 1000, height: 64), 30, gold)
    for i in 0..<16 {
        sRect(c, CGRect(x: 74 + CGFloat(i) * 62, y: 610, width: 30, height: 32), 9,
              aShade(gold, 0.66))
    }

    // overflow: a bulge over the rim and a stream down the outside to the step
    let spill = ease(q(f, 152, 24)) * (1 - ease(q(f, 188, 8)))
    if spill > 0.02 {
        sEllipse(c, CGPoint(x: 700, y: 600), 260 * spill, 30 * spill, tea)
        stroke9C(c, [CGPoint(x: 930, y: 616), CGPoint(x: 1000, y: 800), CGPoint(x: 1024, y: 1100),
                     CGPoint(x: 1010, y: 1340)], 46 * spill, tea.copy(alpha: 0.92)!)
        sEllipse(c, CGPoint(x: 1010, y: 1344), 84 * spill, 20 * spill, tea.copy(alpha: 0.8)!)
    }
    if outp > 0.02 { pGuestC(c, at: gp, seated: seated, arm: arm, oRGB("#2F4C6B")) }

    // the archway through the right wall
    let arch = CGMutablePath()
    arch.move(to: CGPoint(x: 786, y: CH - 1356))
    arch.addLine(to: CGPoint(x: 786, y: CH - 1186))
    arch.addArc(center: CGPoint(x: 843, y: CH - 1186), radius: 57, startAngle: .pi, endAngle: 0,
                clockwise: true)
    arch.addLine(to: CGPoint(x: 900, y: CH - 1356))
    arch.closeSubpath()
    c.setFillColor(sky); c.addPath(arch); c.fillPath()
    c.setStrokeColor(gold); c.setLineWidth(12); c.addPath(arch); c.strokePath()

    // the half tick on the left wall
    let tcol = f < 78 ? green : (f < 188 ? warn : green)
    sRect(c, CGRect(x: 196, y: tickY - 8, width: 108, height: 16), 8, tcol)
    dash9C(c, CGPoint(x: 304, y: tickY), CGPoint(x: 470, y: tickY), 8, tcol.copy(alpha: 0.6)!,
           on: 18, off: 15)
    sEllipse(c, CGPoint(x: 196, y: tickY), 21, 21, tcol)

    caption(c, s8(r, "line1"), f: f, at: 124)
}

// MARK: - 47 table-flex (Hong Kong)

private func pCupC(_ c: CGContext, _ p: CGPoint, _ rim: CGColor, fill: CGFloat) {
    sEllipse(c, CGPoint(x: p.x, y: p.y + 56), 66, 16, oRGB("#000000", 0.22))
    sEllipse(c, CGPoint(x: p.x, y: p.y + 51), 72, 18, oRGB("#F4EFE4"))
    sPoly(c, [CGPoint(x: p.x - 52, y: p.y - 42), CGPoint(x: p.x + 52, y: p.y - 42),
              CGPoint(x: p.x + 40, y: p.y + 46), CGPoint(x: p.x - 40, y: p.y + 46)],
          oRGB("#FBF7EE"))
    if fill > 0.02 {
        let h = 76 * fill
        sPoly(c, [CGPoint(x: p.x - 50 + (1 - fill) * 6, y: p.y + 44 - h),
                  CGPoint(x: p.x + 50 - (1 - fill) * 6, y: p.y + 44 - h),
                  CGPoint(x: p.x + 39, y: p.y + 44), CGPoint(x: p.x - 39, y: p.y + 44)],
              oRGB("#C98B34"))
    }
    sRect(c, CGRect(x: p.x - 55, y: p.y - 49, width: 110, height: 15), 7, rim)
}

private func pTeapotC(_ c: CGContext, _ p: CGPoint, tip: CGFloat, _ col: CGColor) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: tip); c.scaleBy(x: 1.14, y: 1.14)
    c.setFillColor(aShade(col, 0.72))
    c.fillEllipse(in: CGRect(x: -86, y: -96, width: 172, height: 40))
    c.setFillColor(col)
    c.fillEllipse(in: CGRect(x: -86, y: -74, width: 172, height: 130))
    c.setFillColor(aShade(col, 0.78))
    c.fill(CGRect(x: -34, y: 42, width: 68, height: 20))
    c.setFillColor(aTint(col, 0.30))
    c.fillEllipse(in: CGRect(x: -20, y: 46, width: 40, height: 26))
    c.setStrokeColor(col); c.setLineWidth(22); c.setLineCap(.round)
    c.move(to: CGPoint(x: -78, y: 10)); c.addLine(to: CGPoint(x: -126, y: 34))
    c.addLine(to: CGPoint(x: -140, y: 62)); c.strokePath()
    c.setStrokeColor(col); c.setLineWidth(20)
    c.move(to: CGPoint(x: 80, y: 26)); c.addLine(to: CGPoint(x: 122, y: 6))
    c.addLine(to: CGPoint(x: 120, y: -34)); c.strokePath()
    c.restoreGState()
}

func sceneTableFlex(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D170F"), accent = c8(r, "accent", "#DD2C32")
    ground(c, deep: deep, accent: accent, f: f, pattern: .arcs, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let wood = oRGB("#A8702F"), grain = oRGB("#7C4D1C"), lacq = oRGB("#B32C2C")
    let ivory = oRGB("#F7EEDC"), redRim = oRGB("#C8332B")

    // the two figures, shoulders only
    for i in 0..<4 {
        let lx = 180 + CGFloat(i) * 240
        sLine(c, CGPoint(x: lx, y: 470), CGPoint(x: lx, y: 540), 6, oRGB("#000000", 0.35))
        sRect(c, CGRect(x: lx - 44, y: 540, width: 88, height: 116), 40, oRGB("#C8332B"))
        sRect(c, CGRect(x: lx - 30, y: 528, width: 60, height: 18), 8, oRGB("#E8B23C"))
        for k in 0..<4 {
            sLine(c, CGPoint(x: lx - 26 + CGFloat(k) * 17, y: 656),
                  CGPoint(x: lx - 26 + CGFloat(k) * 17, y: 656 + 26 + sin(CGFloat(f) * 0.06
                          + CGFloat(k)) * 5), 5, oRGB("#E8B23C"))
        }
    }
    pBustC(c, at: CGPoint(x: 300, y: 874), w: 236, oRGB("#160E0C"))
    pBustC(c, at: CGPoint(x: 762, y: 874), w: 236, oRGB("#160E0C"))
    pBustC(c, at: CGPoint(x: 300, y: 880), w: 220, oRGB("#B57A55"))
    pBustC(c, at: CGPoint(x: 762, y: 880), w: 220, oRGB("#7E96A8"))

    // --- the conversation ribbon: one continuous stroke at a constant rate, never reacting
    let headX = 120 + 1130 * CGFloat(f) / CGFloat(FRAMES8 - 1)
    var rib: [CGPoint] = []
    var x: CGFloat = 120
    while x <= headX {
        rib.append(CGPoint(x: x, y: 754 - (x - 120) * 0.05 + sin((x - 120) * 0.017) * 52))
        x += 9
    }
    rib.append(CGPoint(x: headX, y: 754 - (headX - 120) * 0.05 + sin((headX - 120) * 0.017) * 52))
    stroke9C(c, rib, 17, ivory)
    if let last = rib.last { sEllipse(c, last, 15, 15, ivory) }

    // --- travelling deformation
    func humps(_ xx: CGFloat) -> CGFloat {
        var d: CGFloat = 0
        let h1x = 340 + 11.2 * CGFloat(f - 72)
        if f >= 72 { d -= 30 * exp(-pow((xx - h1x) / 112, 2)) * (1 - ease(q(f, 138, 18))) }
        let h2x = 340 + 11.2 * CGFloat(f - 86)
        if f >= 86 { d -= 18 * exp(-pow((xx - h2x) / 96, 2)) * max(0, 1 - CGFloat(f - 86) / 34) }
        // the knuckle dimple, while the taps land
        for t in [58, 68] {
            let p = pulse(q(f, t, 8))
            if p > 0 { d += 14 * p * exp(-pow((xx - 350) / 70, 2)) }
        }
        return d
    }

    // table: top edge and front apron, both deformed
    var top: [CGPoint] = []
    var xx: CGFloat = -20
    while xx <= CW + 20 { top.append(CGPoint(x: xx, y: 1130 + humps(xx))); xx += 10 }
    var body = top
    body.append(CGPoint(x: CW + 20, y: 1436)); body.append(CGPoint(x: -20, y: 1436))
    sRect(c, CGRect(x: 0, y: 1400, width: CW, height: CH - 1400), 0, aShade(deep, 0.7))
    sPoly(c, body, wood)
    var edge = top.map { CGPoint(x: $0.x, y: $0.y + 34) }
    stroke9C(c, top.map { CGPoint(x: $0.x, y: $0.y + 4) }, 9, aTint(wood, 0.28))
    stroke9C(c, edge, 12, aShade(wood, 0.84))
    for i in 0..<5 {
        edge = top.map { CGPoint(x: $0.x, y: $0.y + 88 + CGFloat(i) * 54) }
        stroke9C(c, edge, 7, grain.copy(alpha: 0.55)!)
    }
    edge = top.map { CGPoint(x: $0.x, y: $0.y + 306) }
    stroke9C(c, edge, 14, aShade(wood, 0.72))

    // --- cups, nodding as the hump passes
    let cupXs: [CGFloat] = [400, 560, 700, 830]
    let pourP = q(f, 42, 12)
    for (i, cx) in cupXs.enumerated() {
        var liftY: CGFloat = 0
        if f >= 72 { liftY -= 22 * exp(-pow((cx - (340 + 11.2 * CGFloat(f - 72))) / 90, 2)) }
        if f >= 86 { liftY -= 13 * exp(-pow((cx - (340 + 11.2 * CGFloat(f - 86))) / 84, 2))
                     * max(0, 1 - CGFloat(f - 86) / 34) }
        pCupC(c, CGPoint(x: cx, y: 1078 + humps(cx) + liftY), redRim,
              fill: i == 0 ? min(1, pourP * 1.1) : 0.42)
    }

    // --- the pot travels over, pours, and returns; later it dips its spout in reply
    let go = easeIO(q(f, 30, 12)), back0 = easeIO(q(f, 54, 12))
    let px = lerp9C(950, 486, go - back0), py = lerp9C(1046, 990, go - back0)
    let dip = pulse(q(f, 126, 22)) * 0.26
    let tipA = -pulse(q(f, 42, 14)) * 0.5 - dip
    if pourP > 0 && pourP < 1 {
        stroke9C(c, [CGPoint(x: px - 150, y: py + 66), CGPoint(x: 412, y: py + 130),
                     CGPoint(x: 400, y: 1070)], 13, oRGB("#C98B34"))
    }
    pTeapotC(c, CGPoint(x: px, y: py + humps(px)), tip: tipA, lacq)

    // --- the two knuckles
    let kY = 1112 + humps(300)
    for (j, dx) in [CGFloat(-34), CGFloat(30)].enumerated() {
        var drop: CGFloat = 0
        for (n, t) in [58, 68].enumerated() { drop += pulse(q(f, t + j * 2 + n * 0, 8)) * 40 }
        let lifted = f > 150 ? ease(q(f, 150, 16)) * 110 : 0
        let bx = 292 + dx
        sRect(c, CGRect(x: bx - 36, y: kY - 124 + drop - lifted, width: 72, height: 126), 34,
              oRGB("#2A1B14"))
        sRect(c, CGRect(x: bx - 30, y: kY - 118 + drop - lifted, width: 60, height: 114), 30,
              oRGB("#E7BE96"))
        sRect(c, CGRect(x: bx - 30, y: kY - 54 + drop - lifted, width: 60, height: 17), 8,
              oRGB("#C99A72"))
    }

    caption(c, s8(r, "line1"), f: f, at: 126)
}

// MARK: - 48 gift-plank (Fiji)

private func pBundleC(_ c: CGContext, _ p: CGPoint, spread: CGFloat, rot: CGFloat, _ col: CGColor) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    c.setLineCap(.round)
    for i in 0..<5 {
        let a = (CGFloat(i) - 2) * 0.22 * spread
        c.setStrokeColor(aShade(col, 0.84 + CGFloat(i % 2) * 0.2))
        c.setLineWidth(24 - abs(CGFloat(i) - 2) * 3)
        c.move(to: CGPoint(x: -124, y: sin(a) * 16))
        c.addLine(to: CGPoint(x: 124, y: sin(a) * 88))
        c.strokePath()
    }
    c.setStrokeColor(oRGB("#E8C87A")); c.setLineWidth(12)
    for dx in [CGFloat(-46), CGFloat(34)] {
        c.move(to: CGPoint(x: dx, y: -40)); c.addLine(to: CGPoint(x: dx + 8, y: 74)); c.strokePath()
    }
    c.restoreGState()
}

func sceneGiftPlank(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#0F3B3D"), accent = c8(r, "accent", "#2CADDD")
    ground(c, deep: deep, accent: accent, f: f, pattern: .waves, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let sky = oRGB("#BFE4F2"), white = oRGB("#FBF7EE"), green = oRGB("#57A96A")
    let deepGreen = oRGB("#2E7D4F"), thatch = oRGB("#C08B44"), earth = oRGB("#8A5A2E")
    let sand = oRGB("#E9D9B4"), void0 = oRGB("#10262B")
    aTornEdge(c, y: 470, colour: sky, seed: 11, above: false, amp: 26)

    sEllipse(c, CGPoint(x: 900, y: 588), 70, 70, oRGB("#FFE9A8"))
    for (i, p) in [CGPoint(x: 210, y: 640), CGPoint(x: 500, y: 738), CGPoint(x: 760, y: 620)]
        .enumerated() {
        let dx = sin(CGFloat(f) * 0.012 + CGFloat(i)) * 18
        sEllipse(c, CGPoint(x: p.x + dx, y: p.y), 96, 38, oRGB("#FFFFFF", 0.85))
        sEllipse(c, CGPoint(x: p.x + dx - 60, y: p.y + 14), 58, 26, oRGB("#FFFFFF", 0.85))
        sEllipse(c, CGPoint(x: p.x + dx + 62, y: p.y + 16), 50, 24, oRGB("#FFFFFF", 0.85))
    }
    // sea, island, land
    sRect(c, CGRect(x: 0, y: 782, width: CW, height: 120), 0, oRGB("#66B7D6"))
    for i in 0..<9 {
        sLine(c, CGPoint(x: 40 + CGFloat(i) * 128 + sin(CGFloat(f) * 0.04 + CGFloat(i)) * 12, y: 826),
              CGPoint(x: 130 + CGFloat(i) * 128, y: 826), 7, oRGB("#8FCFE3"))
    }
    sEllipse(c, CGPoint(x: 620, y: 792), 112, 34, oRGB("#8FCFE3"))
    sEllipse(c, CGPoint(x: 620, y: 770), 54, 28, deepGreen)
    sRect(c, CGRect(x: 0, y: 894, width: CW, height: 364), 0, green)
    sRect(c, CGRect(x: 0, y: 894, width: CW, height: 16), 0, aTint(green, 0.2))
    for i in 0..<34 {
        let gx = CGFloat(i) * 33 + sRnd(i) * 22
        sLine(c, CGPoint(x: gx, y: 986 + sRnd(i * 3) * 220),
              CGPoint(x: gx + 9, y: 944 + sRnd(i * 3) * 220), 8, deepGreen)
    }

    // village edge: two thatch roofs, a fence, two palms
    for (vx, vs) in [(CGFloat(886), CGFloat(1.2)), (CGFloat(1046), CGFloat(0.95))] {
        sPoly(c, [CGPoint(x: vx, y: 786), CGPoint(x: vx + 126 * vs, y: 1130),
                  CGPoint(x: vx - 126 * vs, y: 1130)], thatch)
        sPoly(c, [CGPoint(x: vx, y: 786), CGPoint(x: vx + 26 * vs, y: 1130),
                  CGPoint(x: vx - 26 * vs, y: 1130)], aShade(thatch, 0.86))
        sRect(c, CGRect(x: vx - 76 * vs, y: 1130, width: 152 * vs, height: 96), 8, oRGB("#E4D2B0"))
        sRect(c, CGRect(x: vx - 26 * vs, y: 1156, width: 52 * vs, height: 70), 8, aShade(earth, 0.9))
    }
    for i in 0..<6 {
        sRect(c, CGRect(x: 852 + CGFloat(i) * 46, y: 1160, width: 13, height: 68), 6, earth)
    }
    sRect(c, CGRect(x: 846, y: 1176, width: 234, height: 13), 6, earth)
    for (x, h) in [(CGFloat(838), CGFloat(842)), (CGFloat(1058), CGFloat(906))] {
        sLine(c, CGPoint(x: x, y: 1226), CGPoint(x: x - 14, y: h), 20, earth)
        for k in 0..<6 {
            let a = -2.7 + CGFloat(k) * 0.54
            sLine(c, CGPoint(x: x - 14, y: h), CGPoint(x: x - 14 + cos(a) * 88, y: h + sin(a) * 60),
                  13, deepGreen)
        }
    }

    // --- the path, its gap and the plank
    let lipR: CGFloat = 820 + ease(q(f, 44, 6)) * 40
    let plank = ease(q(f, 98, 10))
    let seat = plank >= 1 ? wob(q(f, 108, 16), 0.05, 3) : 0
    sRect(c, CGRect(x: 0, y: 1258, width: CW, height: 84), 0, oRGB("#000000", 0.14))
    sRect(c, CGRect(x: 0, y: 1245, width: CW, height: 92), 0, aShade(green, 0.88))
    var seg: CGFloat = 8
    while seg < CW {
        let solidAhead = seg > lipR && f > 118 + Int((seg - lipR) / 114) * 13
        if seg + 92 < 560 || seg > lipR {
            let col = (seg > lipR && !solidAhead) ? white.copy(alpha: 0.32)! : white
            sRect(c, CGRect(x: seg, y: 1249, width: 92, height: 84), 12, col)
            if seg < 560 || solidAhead {
                sRect(c, CGRect(x: seg, y: 1249, width: 92, height: 14), 7, oRGB("#DCD4C2"))
            }
        }
        seg += 114
    }
    sRect(c, CGRect(x: 556, y: 1245, width: lipR - 552, height: 100), 0, void0)
    sRect(c, CGRect(x: 556, y: 1245, width: lipR - 552, height: 14), 0, oRGB("#000000", 0.5))
    // foreground sand, so the near edge of the frame has ground in it
    sRect(c, CGRect(x: 0, y: 1337, width: CW, height: 106), 0, sand)
    aTornEdge(c, y: 1345, colour: sand, seed: 7, above: false, amp: 14)
    for i in 0..<22 {
        sEllipse(c, CGPoint(x: 20 + CGFloat(i) * 52 + sRnd(i * 5) * 24, y: 1372 + sRnd(i) * 56),
                 13 + sRnd(i * 3) * 9, 6, aShade(sand, 0.9))
    }
    sRect(c, CGRect(x: 0, y: 1443, width: CW, height: CH - 1443), 0, deep)

    // market stall
    sPoly(c, [CGPoint(x: 18, y: 740), CGPoint(x: 336, y: 740), CGPoint(x: 314, y: 822),
              CGPoint(x: 40, y: 822)], oRGB("#D8452F"))
    for i in 0..<6 {
        sPoly(c, [CGPoint(x: 40 + CGFloat(i) * 47, y: 822), CGPoint(x: 87 + CGFloat(i) * 47, y: 822),
                  CGPoint(x: 63 + CGFloat(i) * 47, y: 852)], oRGB("#D8452F"))
    }
    sRect(c, CGRect(x: 32, y: 822, width: 17, height: 428), 8, earth)
    sRect(c, CGRect(x: 306, y: 822, width: 17, height: 428), 8, earth)
    sRect(c, CGRect(x: 16, y: 1060, width: 318, height: 42), 10, earth)
    sRect(c, CGRect(x: 16, y: 1102, width: 318, height: 17), 6, aShade(earth, 0.8))
    for i in 0..<6 {
        sEllipse(c, CGPoint(x: 50 + CGFloat(i) * 52, y: 1032), 28, 25,
                 i % 2 == 0 ? oRGB("#8A5A2E") : oRGB("#6E8C3A"))
    }
    pBundleC(c, CGPoint(x: 176, y: 980), spread: 1, rot: -0.1,
             f < 72 ? earth : oRGB("#8A5A2E", 0.20))

    for j in 0..<2 {
        let p = ease(q(f, 66 + j * 4, 10))
        if p > 0 && p < 1 {
            let cx = lerp9C(320, 150, p), cy = lerp9C(1016, 1000, p) - sin(p * .pi) * 110
            sEllipse(c, CGPoint(x: cx, y: cy), 29, 29, oRGB("#E8C87A"))
            sEllipse(c, CGPoint(x: cx, y: cy), 17, 17, oRGB("#C9A24E"))
        }
    }

    // --- Ollie's walk
    var ox: CGFloat = 300 + easeIO(q(f, -6, 34)) * 220
    var lean: CGFloat = 0.05
    var pose: OlliePose = .idle
    var expr: OllieExpr = .neutral
    if f >= 30 { lean = wob(q(f, 30, 14), 0.13, 3); expr = .shocked }
    if f >= 38 && f < 54 { lean = -0.09 * pulse(q(f, 38, 16)); expr = .worried }
    if f >= 54 && f < 72 { ox = lerp9C(520, 214, easeIO(q(f, 54, 14))); expr = .thinking }
    if f >= 72 && f < 96 { ox = lerp9C(214, 520, easeIO(q(f, 72, 16))); pose = .hold; expr = .happy }
    if f >= 96 && f < 114 { ox = 520; pose = .hold; expr = .happy }
    if f >= 114 { ox = lerp9C(520, 892, easeIO(q(f, 114, 44))); expr = .delighted }
    let bob = f < 30 || (f >= 54 && f < 96) || f >= 114 ? abs(sin(CGFloat(f) * 0.42)) * 10 : 0
    ollie(c, feet: CGPoint(x: ox, y: 1252 - bob), scale: 0.84, expr: expr, pose: pose,
          lean: lean, blink: blinkOf(f), rim: RIM_D, canvasHeight: CH)

    if f >= 72 && f < 98 {
        let ride = easeIO(q(f, 72, 16))
        let lower = ease(q(f, 88, 10))
        pBundleC(c, CGPoint(x: lerp9C(214, 690, ride), y: lerp9C(960, 1218, lower)),
                 spread: 1, rot: -0.5 * lower, oRGB("#8A5A2E"))
    }
    if plank > 0.02 {
        let w = lerp9C(260, lipR - 548, plank)
        let h = lerp9C(64, 92, plank)
        c.saveGState()
        c.translateBy(x: (556 + lipR) / 2, y: CH - (1291 + (1 - plank) * 34))
        c.rotate(by: seat)
        c.setFillColor(earth)
        c.addPath(CGPath(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h),
                         cornerWidth: 14, cornerHeight: 14, transform: nil))
        c.fillPath()
        c.setFillColor(aShade(earth, 0.8))
        c.fill(CGRect(x: -w / 2, y: h / 2 - 16, width: w, height: 16))
        c.setStrokeColor(oRGB("#E8C87A")); c.setLineWidth(12); c.setLineCap(.round)
        for dx in [CGFloat(-w / 3), CGFloat(w / 4)] {
            c.move(to: CGPoint(x: dx, y: -h / 2)); c.addLine(to: CGPoint(x: dx + 9, y: h / 2))
            c.strokePath()
        }
        c.restoreGState()
    }

    // the headman, receiving
    let dipA = pulse(q(f, 170, 26)) * 0.36
    sEllipse(c, CGPoint(x: 984, y: 1252), 66, 16, oRGB("#000000", 0.18))
    c.saveGState()
    c.translateBy(x: 984, y: CH - 1252); c.rotate(by: dipA)
    c.setFillColor(oRGB("#FBF7EE"))
    c.addPath(CGPath(roundedRect: CGRect(x: -68, y: 16, width: 136, height: 202),
                     cornerWidth: 42, cornerHeight: 42, transform: nil))
    c.fillPath()
    c.fillEllipse(in: CGRect(x: -60, y: 198, width: 120, height: 124))
    c.setFillColor(oRGB("#3A2A22"))
    c.addPath(CGPath(roundedRect: CGRect(x: -58, y: 26, width: 116, height: 190),
                     cornerWidth: 34, cornerHeight: 34, transform: nil))
    c.fillPath()
    c.setFillColor(oRGB("#7A5540"))
    c.fillEllipse(in: CGRect(x: -50, y: 208, width: 100, height: 104))
    c.setFillColor(oRGB("#D8452F"))
    c.fill(CGRect(x: -60, y: 30, width: 120, height: 30))
    c.setStrokeColor(oRGB("#3A2A22")); c.setLineWidth(26); c.setLineCap(.round)
    c.move(to: CGPoint(x: -44, y: 170)); c.addLine(to: CGPoint(x: -104, y: 106)); c.strokePath()
    c.restoreGState()

    caption(c, s8(r, "line1"), f: f, at: 128)
}

// MARK: - 49 seam-spread (Bosnia and Herzegovina)

/// One Ottoman bay: low, warm, irregular, with an overhanging eave and a shutter.
private func pBayLeftC(_ c: CGContext, x0: CGFloat, x1: CGFloat, top: CGFloat, base: CGFloat,
                       idx: Int) {
    let wall = mix9C(oRGB("#C97A4E"), oRGB("#E8CDA6"), CGFloat(idx) * 0.16)
    let timber = oRGB("#6B4526")
    sRect(c, CGRect(x: x0, y: top, width: x1 - x0, height: base - top), 6, wall)
    sRect(c, CGRect(x: x0, y: base - 18, width: x1 - x0, height: 18), 4, aShade(wall, 0.82))
    // overhanging eave, deeper the further out you go
    let ov = 10 + CGFloat(idx) * 5
    sRect(c, CGRect(x: x0 - ov, y: top - 20, width: x1 - x0 + ov * 2, height: 24), 8, timber)
    sRect(c, CGRect(x: x0 - ov, y: top + 4, width: x1 - x0 + ov * 2, height: 10), 4,
          oRGB("#000000", 0.18))
    // arcade opening
    let arch = CGRect(x: x0 + 18, y: base - 100, width: x1 - x0 - 36, height: 100)
    c.setFillColor(oRGB("#3A2416")); c.addPath(aArchPath(arch)); c.fillPath()
    // shutter
    sRect(c, CGRect(x: x0 + 22, y: top + 46, width: (x1 - x0) * 0.42, height: 62), 6, timber)
    for k in 0..<3 {
        sLine(c, CGPoint(x: x0 + 26, y: top + 60 + CGFloat(k) * 18),
              CGPoint(x: x0 + 22 + (x1 - x0) * 0.42 - 4, y: top + 60 + CGFloat(k) * 18), 5,
              aTint(timber, 0.2))
    }
    if idx == 0 {
        sEllipse(c, CGPoint(x: (x0 + x1) / 2, y: top - 12), (x1 - x0) * 0.42, 44, oRGB("#9FB0A6"))
        sLine(c, CGPoint(x: (x0 + x1) / 2, y: top - 56), CGPoint(x: (x0 + x1) / 2, y: top - 86), 8,
              oRGB("#E8C87A"))
    }
}

/// One Austro-Hungarian bay: taller, cooler, regimented, cornices thickening outward.
private func pBayRightC(_ c: CGContext, x0: CGFloat, x1: CGFloat, top: CGFloat, base: CGFloat,
                        idx: Int) {
    let wall = mix9C(oRGB("#8FA0B8"), oRGB("#D9C79E"), CGFloat(idx) * 0.14)
    let stone = oRGB("#F1EDE4")
    sRect(c, CGRect(x: x0, y: top, width: x1 - x0, height: base - top), 4, wall)
    let ch = 14 + CGFloat(idx) * 5
    sRect(c, CGRect(x: x0 - 6, y: top, width: x1 - x0 + 12, height: ch), 4, stone)
    sRect(c, CGRect(x: x0, y: base - 22, width: x1 - x0, height: 22), 4, aShade(wall, 0.82))
    for px in [x0 + 6, x1 - 18] {
        sRect(c, CGRect(x: px, y: top + ch, width: 12, height: base - top - ch - 22), 3, stone)
    }
    let rows = 2 + idx / 2
    for k in 0..<rows {
        let wy = top + ch + 26 + CGFloat(k) * ((base - top - ch - 60) / CGFloat(rows))
        let wr = CGRect(x: x0 + 28, y: wy, width: x1 - x0 - 56, height: 76)
        sRect(c, wr, 6, oRGB("#2C3B50"))
        sLine(c, CGPoint(x: wr.midX, y: wr.minY), CGPoint(x: wr.midX, y: wr.maxY), 5, stone)
        sLine(c, CGPoint(x: wr.minX, y: wr.midY), CGPoint(x: wr.maxX, y: wr.midY), 5, stone)
        sRect(c, CGRect(x: wr.minX - 6, y: wr.minY - 10, width: wr.width + 12, height: 10), 3, stone)
    }
    if idx == 4 {
        sPoly(c, [CGPoint(x: x0 - 16, y: top), CGPoint(x: (x0 + x1) / 2, y: top - 74),
                  CGPoint(x: x1 + 16, y: top)], stone)
        sPoly(c, [CGPoint(x: x0 - 2, y: top - 6), CGPoint(x: (x0 + x1) / 2, y: top - 58),
                  CGPoint(x: x1 + 2, y: top - 6)], aShade(stone, 0.88))
    }
}

func sceneSeamSpread(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#0F173D"), accent = c8(r, "accent", "#2C4ADD")
    ground(c, deep: deep, accent: accent, f: f, pattern: .dots, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let brass = oRGB("#E3B24A"), paving = oRGB("#9A958C"), slate = oRGB("#5C6470")
    let terra = oRGB("#C97A4E"), royal = oRGB("#8FA0B8")
    let base: CGFloat = 1240

    // the hills Sarajevo sits in, so the sky above the low side is not a hole
    var hill: [CGPoint] = []
    for i in 0...16 {
        let t = CGFloat(i) / 16
        hill.append(CGPoint(x: t * CW, y: 856 - sin(t * 5.2 + 1.1) * 62 - cos(t * 2.1) * 30))
    }
    hill.append(CGPoint(x: CW, y: base)); hill.append(CGPoint(x: 0, y: base))
    sPoly(c, hill, aShade(deep, 1.6))
    for i in 0..<22 {
        let hx = CGFloat(i) * 52 + 18
        sRect(c, CGRect(x: hx, y: 890 + sRnd(i * 5) * 150, width: 26, height: 22), 4,
              oRGB("#FFFFFF", 0.10))
    }

    // paving band and the seam
    sRect(c, CGRect(x: 0, y: base, width: CW, height: 62), 0, paving)
    for i in 0..<13 {
        sLine(c, CGPoint(x: CGFloat(i) * 88, y: base), CGPoint(x: CGFloat(i) * 88, y: base + 62), 5,
              aShade(paving, 0.86))
    }
    sRect(c, CGRect(x: 0, y: base + 56, width: CW, height: 10), 0, aShade(paving, 0.7))

    // ghost footprints of every bay, present from the first frame
    for i in 0..<5 {
        let ghost = 1 - ease(q(f, 30 + i * 18, 12))
        guard ghost > 0.02 else { continue }
        for sgn in [CGFloat(-1), CGFloat(1)] {
            let x0 = 540 + (sgn < 0 ? -96 * CGFloat(i + 1) : 96 * CGFloat(i))
            dash9C(c, CGPoint(x: x0 + 6, y: base - 8), CGPoint(x: x0 + 90, y: base - 8), 6,
                   oRGB("#FFFFFF", 0.30 * ghost), on: 16, off: 12)
            dash9C(c, CGPoint(x: x0 + 6, y: base - 8), CGPoint(x: x0 + 6, y: base - 130), 6,
                   oRGB("#FFFFFF", 0.18 * ghost), on: 14, off: 14)
        }
    }

    // --- five bays a side, stamping outward every 18 frames from f=30
    for i in 0..<5 {
        let t0 = 30 + i * 18
        let p = back(q(f, t0, 12))
        guard p > 0.01 else { continue }
        let sq = 1 - pulse(q(f, t0, 6)) * 0.14
        // left
        let lx1 = 540 - 96 * CGFloat(i), lx0 = lx1 - 96
        c.saveGState()
        c.translateBy(x: (lx0 + lx1) / 2, y: CH - base); c.scaleBy(x: p * (1 / sq), y: p * sq)
        c.translateBy(x: -(lx0 + lx1) / 2, y: -(CH - base))
        pBayLeftC(c, x0: lx0, x1: lx1, top: 880 + CGFloat(i) * 46, base: base, idx: i)
        c.restoreGState()
        // right
        let rx0 = 540 + 96 * CGFloat(i), rx1 = rx0 + 96
        c.saveGState()
        c.translateBy(x: (rx0 + rx1) / 2, y: CH - base); c.scaleBy(x: p * (1 / sq), y: p * sq)
        c.translateBy(x: -(rx0 + rx1) / 2, y: -(CH - base))
        pBayRightC(c, x0: rx0, x1: rx1, top: 858 - CGFloat(i) * 54, base: base, idx: i)
        c.restoreGState()
    }
    // the minaret needle, far left
    let mn = ease(q(f, 112, 20))
    if mn > 0.02 {
        let topY = lerp9C(1050, 596, mn)
        sRect(c, CGRect(x: 92, y: topY, width: 34, height: 1050 - topY + 60), 16, oRGB("#EFE6D2"))
        sPoly(c, [CGPoint(x: 109, y: topY - 66), CGPoint(x: 132, y: topY + 8),
                  CGPoint(x: 86, y: topY + 8)], oRGB("#C9C0AC"))
        sRect(c, CGRect(x: 80, y: topY + 96, width: 58, height: 14), 6, oRGB("#C9C0AC"))
        sEllipse(c, CGPoint(x: 109, y: topY - 84), 9, 9, brass)
    }

    // the seam itself, over everything, never moving
    let strip = ease(q(f, -4, 16))
    sRect(c, CGRect(x: 531, y: 600, width: 18, height: (1400 - 600) * strip), 8, brass)
    sRect(c, CGRect(x: 534, y: 600, width: 6, height: (1400 - 600) * strip), 3, aTint(brass, 0.45))
    sEllipse(c, CGPoint(x: 540, y: 600 + (1400 - 600) * strip), 15, 15, aTint(brass, 0.3))

    // --- century ruler, filling outward from the seam
    let ru = ease(q(f, 138, 20))
    sRect(c, CGRect(x: 540 - 480 * ru, y: 1308, width: 960 * ru, height: 44), 10,
          slate.copy(alpha: 0.92)!)
    for i in 0..<11 {
        let d = CGFloat(i) * 48
        if d <= 480 * ru {
            for sgn in [CGFloat(-1), CGFloat(1)] {
                sLine(c, CGPoint(x: 540 + sgn * d, y: 1308),
                      CGPoint(x: 540 + sgn * d, y: 1308 + (i % 2 == 0 ? 22 : 13)), 5,
                      oRGB("#F1EDE4", 0.85))
            }
        }
    }
    if ru > 0.85 {
        let lf = sFont(30, .bold)
        c.saveGState(); c.setAlpha((ru - 0.85) / 0.15)
        sText(c, "1500s", lf, terra, cx: 250, top: 1314, width: 220)
        sText(c, "1900s", lf, royal, cx: 830, top: 1314, width: 220)
        c.restoreGState()
    }

    // --- the figure astride the strip
    let walk = easeIO(q(f, 146, 24))
    let fx = lerp9C(190, 540, walk)
    let turn = cos(min(1, max(0, q(f, 168, 16))) * .pi)
    let pulseL = pulse(q(f, 184, 8)), pulseR = pulse(q(f, 190, 8))
    if pulseL > 0.02 {
        sRect(c, CGRect(x: 0, y: 600, width: 540, height: 800), 0, terra.copy(alpha: 0.16 * pulseL)!)
    }
    if pulseR > 0.02 {
        sRect(c, CGRect(x: 540, y: 600, width: 540, height: 800), 0,
              royal.copy(alpha: 0.18 * pulseR)!)
    }
    c.saveGState()
    c.translateBy(x: fx, y: CH - 1300); c.scaleBy(x: max(0.12, abs(turn)) * (turn < 0 ? -1 : 1), y: 1)
    c.setFillColor(oRGB("#20242C"))
    c.addPath(CGPath(roundedRect: CGRect(x: -26, y: 20, width: 52, height: 120),
                     cornerWidth: 22, cornerHeight: 22, transform: nil))
    c.fillPath()
    c.fill(CGRect(x: -44, y: 116, width: 88, height: 18))
    c.fillEllipse(in: CGRect(x: -28, y: 136, width: 56, height: 58))
    let sw = f < 170 ? sin(CGFloat(f) * 0.5) * 16 : 0
    c.setStrokeColor(oRGB("#20242C")); c.setLineWidth(18); c.setLineCap(.round)
    c.move(to: CGPoint(x: -14, y: 22)); c.addLine(to: CGPoint(x: -14 + sw, y: -40)); c.strokePath()
    c.move(to: CGPoint(x: 14, y: 22)); c.addLine(to: CGPoint(x: 14 - sw, y: -40)); c.strokePath()
    c.restoreGState()

    caption(c, s8(r, "line1"), f: f, at: 128)
}

// MARK: - 50 bead-breaks (Türkiye)

private func pPotC(_ c: CGContext, _ p: CGPoint, grey: CGFloat, spec: CGFloat) {
    let copper = mix9C(oRGB("#C4682C"), oRGB("#8E8E8A"), grey)
    sEllipse(c, CGPoint(x: p.x, y: p.y + 168), 132, 26, oRGB("#000000", 0.22))
    sEllipse(c, p, 168, 152, copper)
    sRect(c, CGRect(x: p.x - 96, y: p.y - 190, width: 192, height: 70), 18, aShade(copper, 0.88))
    sRect(c, CGRect(x: p.x - 112, y: p.y - 196, width: 224, height: 26), 12, aShade(copper, 0.78))
    sEllipse(c, CGPoint(x: p.x, y: p.y - 214), 26, 20, aTint(copper, 0.18))
    sRect(c, CGRect(x: p.x - 150, y: p.y + 108, width: 300, height: 22), 11, aShade(copper, 0.8))
    if spec > 0.02 {
        sRect(c, CGRect(x: p.x - 116 * spec, y: p.y - 62, width: 232 * spec, height: 34), 17,
              oRGB("#FFE2B4", 0.72))
        sRect(c, CGRect(x: p.x - 96 * spec, y: p.y + 18, width: 130 * spec, height: 16), 8,
              oRGB("#FFE2B4", 0.35))
    }
}

private func pNazarC(_ c: CGContext, _ p: CGPoint, r0: CGFloat, cracks: Int, dead: Bool) {
    let cobalt = oRGB("#1B4FA8"), pale = oRGB("#F2F5FA")
    sEllipse(c, CGPoint(x: p.x + 4, y: p.y + 8), r0, r0, oRGB("#000000", 0.22))
    sEllipse(c, p, r0, r0, cobalt)
    sEllipse(c, p, r0 * 0.74, r0 * 0.74, pale)
    sEllipse(c, p, r0 * 0.48, r0 * 0.48, cobalt)
    sEllipse(c, p, r0 * 0.21, r0 * 0.21, dead ? oRGB("#0A0A0C") : oRGB("#101828"))
    for k in 0..<min(4, cracks) {
        let rr = r0 * [1.0, 0.74, 0.48, 0.21][k]
        for j in 0..<3 {
            let a = CGFloat(j) * 2.1 + CGFloat(k)
            var pts: [CGPoint] = []
            for s in 0...4 {
                let t = CGFloat(s) / 4
                let ang = a + (sRnd(k * 7 + j * 3 + s) - 0.5) * 0.5
                pts.append(CGPoint(x: p.x + cos(ang) * rr * (0.42 + t * 0.58),
                                   y: p.y + sin(ang) * rr * (0.42 + t * 0.58)))
            }
            stroke9C(c, pts, 5, oRGB("#0A0A0C", 0.75))
        }
    }
}

func sceneBeadBreaks(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3D1C0F"), accent = c8(r, "accent", "#DD352C")
    ground(c, deep: deep, accent: accent, f: f, pattern: .chevron, rays: true, halftone: false)
    headline(c, s8(r, "headline"), f: f)

    let bone = oRGB("#EFE6D4"), sand = oRGB("#C9A063"), block = oRGB("#3A3630")
    let gold = oRGB("#D9A441")
    sRect(c, CGRect(x: 46, y: 470, width: 988, height: 1000), 26, bone)
    for i in 0..<9 {
        sLine(c, CGPoint(x: 46, y: 520 + CGFloat(i) * 108), CGPoint(x: 1034, y: 520 + CGFloat(i) * 108),
              5, oRGB("#DCD1BB"))
    }

    // stall frame: uprights, top rail, hanging beam
    sRect(c, CGRect(x: 68, y: 520, width: 46, height: 940), 12, sand)
    sRect(c, CGRect(x: 966, y: 520, width: 46, height: 940), 12, sand)
    sRect(c, CGRect(x: 68, y: 520, width: 944, height: 40), 12, aShade(sand, 0.84))
    sRect(c, CGRect(x: 100, y: 690, width: 880, height: 26), 12, aShade(sand, 0.72))
    sRect(c, CGRect(x: 900, y: 716, width: 92, height: 20), 8, aShade(sand, 0.6))
    for i in 0..<11 {
        sPoly(c, [CGPoint(x: 96 + CGFloat(i) * 82, y: 560), CGPoint(x: 178 + CGFloat(i) * 82, y: 560),
                  CGPoint(x: 137 + CGFloat(i) * 82, y: 606)], accent)
    }

    // --- load state
    let blockTimes = [30, 42, 54, 66, 78]
    let hitTimes = [104, 114, 124, 134, 144]
    var onPot = 0
    for t in blockTimes where f >= t + 8 { onPot += 1 }
    var hits = 0
    for t in hitTimes where f >= t + 6 { hits += 1 }
    let load = max(0, onPot - hits)
    let loadF = CGFloat(load) / 5
    let sink = 100 * loadF
    let sag = 60 * loadF

    // the plank, bowing under the load
    var pk: [CGPoint] = []
    var x: CGFloat = 140
    while x <= 940 { pk.append(CGPoint(x: x, y: 1210 + sag * sin(.pi * (x - 140) / 800))); x += 16 }
    var pkBody = pk
    pkBody.append(CGPoint(x: 940, y: 1300 + sag))
    for p in pk.reversed() { pkBody.append(CGPoint(x: p.x, y: p.y + 54)) }
    pkBody.append(CGPoint(x: 140, y: 1300))
    sPoly(c, pkBody, oRGB("#9A6A38"))
    stroke9C(c, pk, 8, aTint(oRGB("#9A6A38"), 0.24))

    // --- the pot
    let potC = CGPoint(x: 480, y: 1050 + sink)
    pPotC(c, potC, grey: loadF, spec: max(0, 1 - loadF))

    // blocks resting on the pot's shoulder
    for k in 0..<5 {
        let landed = f >= blockTimes[k] + 8
        let removed = hits > (4 - k)
        let bx = 480 + (CGFloat(k) - 2) * 112
        let by = 800 + sink + (k % 2 == 0 ? 0 : -10)
        if landed && !removed {
            sRect(c, CGRect(x: bx - 54, y: by - 22, width: 108, height: 46), 8, block)
            sRect(c, CGRect(x: bx - 54, y: by - 22, width: 108, height: 10), 5, gold)
        } else if !landed {
            let p = q(f, blockTimes[k], 8)
            if p > 0 {
                sRect(c, CGRect(x: bx - 54, y: lerp9C(430, by, ease(p)) - 22, width: 108,
                                height: 46), 8, block)
                sRect(c, CGRect(x: bx - 54, y: lerp9C(430, by, ease(p)) - 22, width: 108,
                                height: 10), 5, gold)
            }
        } else if removed {
            let rp = q(f, hitTimes[4 - k] + 6, 12)
            if rp < 1 {
                c.saveGState(); c.setAlpha(1 - rp)
                sRect(c, CGRect(x: bx - 54, y: by - 22 - rp * 150, width: 108, height: 46), 8, block)
                c.restoreGState()
            }
        }
    }

    // --- the nazar, hung in the falling line
    let hung = ease(q(f, 92, 10))
    let split = q(f, 150, 22)
    let discY = lerp9C(650, 670, hung)
    if hung > 0.02 && split <= 0 {
        sLine(c, CGPoint(x: 480, y: 716), CGPoint(x: 480, y: discY - 100), 7, oRGB("#4A3A2A"))
        pNazarC(c, CGPoint(x: 480, y: discY), r0: 100 * hung, cracks: hits, dead: hits >= 5)
    } else if split > 0 && split < 1 {
        sLine(c, CGPoint(x: 480, y: 716), CGPoint(x: 480, y: 742), 7, oRGB("#4A3A2A"))
        for sgn in [CGFloat(-1), CGFloat(1)] {
            c.saveGState()
            c.setAlpha(1 - max(0, (split - 0.6) / 0.4))
            c.translateBy(x: 480 + sgn * 150 * split, y: CH - (670 + 620 * split * split))
            c.rotate(by: sgn * split * 0.9)
            c.translateBy(x: -480, y: -(CH - 670))
            c.saveGState()
            c.addRect(CGRect(x: sgn < 0 ? 356 : 480, y: CH - 790, width: 124, height: 240))
            c.clip()
            pNazarC(c, CGPoint(x: 480, y: 670), r0: 100, cracks: 4, dead: true)
            c.restoreGState()
            c.restoreGState()
        }
    }
    // fresh disc on the same cord
    let fresh = ease(q(f, 178, 14))
    if fresh > 0.02 {
        let fy = lerp9C(680, 670, fresh) + sin(CGFloat(f) * 0.24) * 10 * fresh
        sLine(c, CGPoint(x: 480, y: 716), CGPoint(x: 480, y: fy - 100), 7, oRGB("#4A3A2A"))
        pNazarC(c, CGPoint(x: 480, y: fy), r0: 100 * fresh, cracks: 0, dead: false)
    }

    // --- blocks that strike the disc
    for (k, t) in hitTimes.enumerated() {
        let p = q(f, t, 6)
        if p > 0 && p < 1 {
            let by = lerp9C(430, 546, ease(p))
            sRect(c, CGRect(x: 480 - 54 + CGFloat(k % 2) * 8, y: by - 22, width: 108, height: 46), 8,
                  block)
            sRect(c, CGRect(x: 480 - 54 + CGFloat(k % 2) * 8, y: by - 22, width: 108, height: 10), 5,
                  gold)
        }
        let ab = pulse(q(f, t + 4, 8))
        if ab > 0.02 {
            sEllipse(c, CGPoint(x: 480, y: 592), 120 * ab, 34 * ab, oRGB("#FFE2B4", 0.5 * ab))
        }
    }

    // lower shelf: the rest of the stall's stock, so the frame has a floor
    sRect(c, CGRect(x: 120, y: 1352, width: 840, height: 26), 10, oRGB("#9A6A38"))
    for i in 0..<5 {
        let sx = 200 + CGFloat(i) * 170
        sEllipse(c, CGPoint(x: sx, y: 1316), 52, 44, aShade(oRGB("#C4682C"), 0.86 + CGFloat(i % 2) * 0.2))
        sRect(c, CGRect(x: sx - 28, y: 1252, width: 56, height: 28), 10, aShade(oRGB("#C4682C"), 0.7))
        sEllipse(c, CGPoint(x: sx, y: 1352), 54, 9, oRGB("#000000", 0.18))
    }

    // --- Ollie, hanging the bead and its replacement
    let reach = (f >= 86 && f < 112) || f >= 172
    ollie(c, feet: CGPoint(x: 830, y: 1214 + sag * 0.42), scale: 0.78,
          expr: reach ? .cheeky : (load >= 4 ? .worried : .happy),
          pose: reach ? .armsUp : .idle, lean: reach ? -0.05 : 0.02, blink: blinkOf(f),
          rim: RIM_D, canvasHeight: CH)
    if reach {
        stroke9C(c, [CGPoint(x: 760, y: 980), CGPoint(x: 640, y: 840), CGPoint(x: 486, y: 742)], 6,
                 oRGB("#4A3A2A", 0.55))
    }

    caption(c, s8(r, "line1"), f: f, at: 126)
}

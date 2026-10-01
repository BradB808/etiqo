// Set 8, batch C: scenes 25-31.
//
//   25 load-share       Sierra Leone   a load propagating down a row of bodies
//   26 receipt-zoom     Taiwan         one continuous macro-to-micro zoom onto a till receipt
//   27 path-bend        Cyprus         a route line rewritten mid-shot while the walker walks
//   28 empty-overlap    Namibia        set logic performed as physical subtraction
//   29 weightless-sorry Canada         mass that produces no torque, then loses collision
//   30 thread-pull      Kyrgyzstan     one gold outline spent out of the window and poured back
//   31 rain-coin        Botswana       one shape doing two jobs, morphing as it falls
//
// Everything here is local to this file. Shared helpers come from core.swift, scenes.swift,
// artkit.swift, ollie.swift and flags.swift, and none of them are edited.

import AppKit
import CoreGraphics
import CoreText

// MARK: - batch-local utilities

private func lerpC(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    a + (b - a) * min(1, max(0, t))
}

/// Blend two colours in sRGB. Used wherever a fill has to travel from one state to another.
private func mixC(_ a: CGColor, _ b: CGColor, _ t: CGFloat) -> CGColor {
    let x = min(1, max(0, t))
    guard let ca = a.components, let cb = b.components, ca.count >= 3, cb.count >= 3 else { return b }
    return CGColor(srgbRed: ca[0] + (cb[0] - ca[0]) * x, green: ca[1] + (cb[1] - ca[1]) * x,
                   blue: ca[2] + (cb[2] - ca[2]) * x,
                   alpha: a.alpha + (b.alpha - a.alpha) * x)
}

private func pRunC(_ a: CGPoint, _ b: CGPoint, _ n: Int) -> [CGPoint] {
    (1...max(1, n)).map { i in
        let t = CGFloat(i) / CGFloat(max(1, n))
        return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
}

private func pArcPtsC(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat,
                      _ a0: CGFloat, _ a1: CGFloat, _ n: Int) -> [CGPoint] {
    (0...n).map { i -> CGPoint in
        let a = a0 + (a1 - a0) * CGFloat(i) / CGFloat(n)
        return CGPoint(x: cx + cos(a) * rx, y: cy + sin(a) * ry)
    }
}

/// Stroke a y-DOWN polyline. The flip happens here so no caller has to remember it.
private func pStrokeC(_ c: CGContext, _ pts: ArraySlice<CGPoint>, _ w: CGFloat, _ col: CGColor) {
    guard pts.count > 1 else { return }
    c.saveGState()
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round); c.setLineJoin(.round)
    var first = true
    for p in pts {
        if first { c.move(to: CGPoint(x: p.x, y: CH - p.y)); first = false }
        else { c.addLine(to: CGPoint(x: p.x, y: CH - p.y)) }
    }
    c.strokePath()
    c.restoreGState()
}

// MARK: - 25 load-share (Sierra Leone)

/// A bundle: rounded rect, tie band, a highlight. Rotates about its own centre.
private func pBundleC(_ c: CGContext, _ p: CGPoint, _ w: CGFloat, _ h: CGFloat, _ rot: CGFloat,
                      _ body: CGColor, _ tie: CGColor) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    let path = CGPath(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h),
                      cornerWidth: 13, cornerHeight: 13, transform: nil)
    c.saveGState(); c.translateBy(x: 5, y: -7)
    c.setFillColor(oRGB("#000000", 0.18)); c.addPath(path); c.fillPath(); c.restoreGState()
    c.setFillColor(body); c.addPath(path); c.fillPath()
    c.setFillColor(tie); c.fill(CGRect(x: -w * 0.11, y: -h / 2, width: w * 0.22, height: h))
    c.setFillColor(oRGB("#FFFFFF", 0.32))
    c.fill(CGRect(x: -w / 2 + 12, y: h / 2 - 13, width: w - 24, height: 6))
    c.restoreGState()
}

/// A faceless carrier. Returns the head-pad point at the top of the spine.
@discardableResult
private func pFigureC(_ c: CGContext, hip: CGPoint, groundY: CGFloat, bend: CGFloat,
                      _ col: CGColor, pad: Bool) -> CGPoint {
    let dark = aShade(col, 0.72)
    let lean = sin(bend)
    sLine(c, CGPoint(x: hip.x - 24, y: hip.y - 10),
          CGPoint(x: hip.x - 30 + lean * 46, y: groundY), 36, dark)
    sLine(c, CGPoint(x: hip.x + 24, y: hip.y - 10),
          CGPoint(x: hip.x + 34 + lean * 46, y: groundY), 36, dark)
    sEllipse(c, CGPoint(x: hip.x + lean * 20, y: groundY + 4), 52, 13, oRGB("#0A2A44", 0.28))

    let L: CGFloat = 226
    let sx = hip.x + sin(bend) * L, sy = hip.y - cos(bend) * L
    sLine(c, hip, CGPoint(x: sx, y: sy), 96, col)
    let hr: CGFloat = 52
    let hx = sx + sin(bend) * (hr + 14), hy = sy - cos(bend) * (hr + 14)
    sEllipse(c, CGPoint(x: hx, y: hy), hr, hr, aTint(col, 0.14))
    let padP = CGPoint(x: hx + sin(bend) * (hr + 6), y: hy - cos(bend) * (hr + 6))
    if pad {
        sEllipse(c, padP, 62, 18, aShade(col, 0.6))
        sEllipse(c, padP, 40, 10, aTint(col, 0.35))
        // steadying arms, up along the spine
        sLine(c, CGPoint(x: sx - 34, y: sy + 24), CGPoint(x: padP.x - 42, y: padP.y + 8), 26, dark)
        sLine(c, CGPoint(x: sx + 34, y: sy + 24), CGPoint(x: padP.x + 42, y: padP.y + 8), 26, dark)
    } else {
        sLine(c, CGPoint(x: sx - 30, y: sy + 26), CGPoint(x: hip.x - 46 + lean * 30, y: hip.y + 18),
              26, dark)
        sLine(c, CGPoint(x: sx + 30, y: sy + 26), CGPoint(x: hip.x + 46 + lean * 30, y: hip.y + 18),
              26, dark)
    }
    return padP
}

func sceneLoadShare(_ c: CGContext, _ r: R8, _ f: Int) {
    let sky = oRGB("#0E3A5E")
    let green = c8(r, "accent", "#1EB53A")
    let grey = oRGB("#A8B2BE"), midBlue = oRGB("#86B7DE")
    let white = oRGB("#FFF6EC"), pale = oRGB("#BBD9F0")
    ground(c, deep: sky, accent: green, f: f, pattern: .dots, rays: true, halftone: false)
    aHalftone(c, CGRect(x: 0, y: 1310, width: CW, height: 610), colour: green.copy(alpha: 0.34)!,
              pitch: 30, angle: 0, from: 0.85, to: 0.05)

    let gy: CGFloat = 1300
    let xs: [CGFloat] = [300, 460, 620, 780, 940]
    let DUR = 12
    // (from, to, start). Four bundles relayed down the row, each one handed on after a short hold.
    let hops: [(Int, Int, Int)] = [(0, 1, 60), (1, 2, 77), (2, 3, 94), (3, 4, 111),
                                   (0, 1, 72), (1, 2, 89), (2, 3, 106),
                                   (0, 1, 84), (1, 2, 101),
                                   (0, 1, 96)]
    func held(_ i: Int, _ ff: Int) -> Int {
        var n = i == 0 ? 5 : 0
        for h in hops {
            if h.1 == i && ff >= h.2 + DUR { n += 1 }
            if h.0 == i && ff >= h.2 { n -= 1 }
        }
        return max(0, n)
    }
    func bendRaw(_ i: Int, _ ff: Int) -> CGFloat {
        let n = held(i, ff)
        if i == 0 { return n > 1 ? CGFloat(n - 1) / 4 * 0.907 : (ff < 132 ? 0.227 : 0) }
        return CGFloat(n) * 0.17
    }
    // Box filter over nine frames: posture is coupled to a step function, this makes it move.
    func bend(_ i: Int) -> CGFloat {
        var s: CGFloat = 0
        for k in 0..<9 { s += bendRaw(i, f - k) }
        var b = s / 9
        if i == 0 { b += wob(q(f, 132, 26), -0.11, 2.4) }
        return b
    }

    // Ground line and its shadow band.
    sRect(c, CGRect(x: 0, y: gy, width: CW, height: 10), 5, oRGB("#0E3A5C"))
    aPattern(c, CGRect(x: 0, y: gy + 10, width: CW, height: 90), .stripes,
             ink: oRGB("#0E3A5C", 0.35), scale: 0.7, phase: CGFloat(f) * 0.4)

    let step0 = 34 * ease(q(f, 168, 18))
    var pads: [CGPoint] = []
    for i in 0..<5 {
        let colour = i == 0 ? mixC(grey, green, ease(q(f, 132, 26))) : midBlue
        let x = xs[i] + (i == 0 ? step0 : 0)
        let hip = CGPoint(x: x, y: 1040)
        pads.append(pFigureC(c, hip: hip, groundY: gy, bend: bend(i), colour, pad: held(i, f) > 0))
    }
    // A hard shadow lands under the freed carrier.
    if f >= 162 {
        let s = back(q(f, 162, 16))
        sEllipse(c, CGPoint(x: xs[0] + step0 + 10, y: gy + 6), 96 * s, 22 * s, oRGB("#0A2A44", 0.55))
    }
    // Resting stacks.
    for i in 0..<5 {
        let n = held(i, f)
        guard n > 0 else { continue }
        for j in 0..<n {
            let p = CGPoint(x: pads[i].x, y: pads[i].y - 28 - CGFloat(j) * 50)
            pBundleC(c, p, 132, 46, 0, j % 2 == 0 ? white : pale, green)
        }
    }
    // Bundles in flight: an arc over the gap, peaking above head height.
    for h in hops where f >= h.2 && f < h.2 + DUR {
        let t = CGFloat(f - h.2) / CGFloat(DUR)
        let a = CGPoint(x: pads[h.0].x, y: pads[h.0].y - 28 - CGFloat(held(h.0, f)) * 50)
        let b = CGPoint(x: pads[h.1].x, y: pads[h.1].y - 28 - CGFloat(held(h.1, f)) * 50)
        let p = CGPoint(x: lerpC(a.x, b.x, t), y: lerpC(a.y, b.y, t) - sin(t * .pi) * 140)
        pBundleC(c, p, 132, 46, sin(t * .pi) * 0.42, white, green)
    }

    // Ollie walks in, knocks twice, then falls in beside the carrier he unloaded.
    let ox = lerpC(-60, 150, easeIO(q(f, 22, 32))) + step0 * (f > 168 ? 1 : 0)
    let knock = pulse(q(f, 44, 8)) + pulse(q(f, 54, 8))
    let pose: OlliePose = f < 40 ? .idle : (f < 66 ? .point : (f > 162 ? .wave : .idle))
    let expr: OllieExpr = f > 132 ? .delighted : (f < 60 ? .happy : .neutral)
    ollie(c, feet: CGPoint(x: ox + knock * 16, y: gy), scale: 0.7, expr: expr, pose: pose,
          lean: knock * 0.16 + sin(CGFloat(f) * 0.18) * 0.02, blink: blinkOf(f),
          rim: RIM_L, canvasHeight: CH)
    // The greeting itself, spoken while he knocks.
    let ph = s8(r, "phrase")
    if !ph.isEmpty && f >= 42 {
        let s = back(q(f, 42, 14)) * (1 - ease(q(f, 96, 20)))
        if s > 0.02 {
            let fo = sFont(46, .heavy)
            let w = wid(ph, fo, track: 2) + 64
            c.saveGState(); c.setAlpha(min(1, s))
            let box = CGRect(x: ox + 96, y: 840, width: w, height: 84)
            aSticker(c, CGPath(roundedRect: CGRect(x: box.minX, y: CH - box.maxY, width: box.width,
                                                   height: box.height), cornerWidth: 34,
                               cornerHeight: 34, transform: nil),
                     fill: white, rim: green, width: 8, drop: 8)
            sPoly(c, [CGPoint(x: ox + 104, y: 916), CGPoint(x: ox + 74, y: 950),
                      CGPoint(x: ox + 146, y: 924)], white)
            sText(c, ph, fo, oRGB("#123F12"), cx: box.midX, top: box.minY + 18, width: w, track: 2)
            c.restoreGState()
        }
    }
    // Knock rings.
    for k in 0..<2 where f >= 44 + k * 10 && f < 44 + k * 10 + 14 {
        let t = q(f, 44 + k * 10, 14)
        c.saveGState(); c.setAlpha(1 - t)
        c.setStrokeColor(white); c.setLineWidth(7)
        c.addPath(CGPath(ellipseIn: CGRect(x: ox + 92 - 20 - 60 * t, y: CH - 1080 - 20 - 60 * t,
                                           width: 40 + 120 * t, height: 40 + 120 * t),
                         transform: nil))
        c.strokePath(); c.restoreGState()
    }
    if f >= 132 { confetti(c, progress: q(f, 132, 40) * 0.9, at: CGPoint(x: xs[0] + 20, y: 760), n: 26) }

    headline(c, s8(r, "headline"), f: f)
    caption(c, s8(r, "line1"), f: f, at: 148)
}

// MARK: - 26 receipt-zoom (Taiwan)

private func pShopfrontC(_ c: CGContext, _ x: CGFloat, _ w: CGFloat, _ top: CGFloat,
                         _ base: CGFloat, _ seed: Int, _ ink: CGColor, _ awn: CGColor) {
    sRect(c, CGRect(x: x, y: top, width: w, height: base - top), 6, ink)
    let h = base - top
    sRect(c, CGRect(x: x + w * 0.08, y: top + h * 0.18, width: w * 0.84, height: h * 0.12), 4,
          aTint(ink, 0.42))
    // awning
    let ay = top + h * 0.42
    sPoly(c, [CGPoint(x: x + 2, y: ay), CGPoint(x: x + w - 2, y: ay),
              CGPoint(x: x + w - 12, y: ay + h * 0.17), CGPoint(x: x + 12, y: ay + h * 0.17)], awn)
    // door and window
    let dw = w * 0.34
    let dx = x + (seed % 2 == 0 ? w * 0.10 : w * 0.54)
    sRect(c, CGRect(x: dx, y: ay + h * 0.19, width: dw, height: h * 0.39), 3, aShade(ink, 0.72))
    sRect(c, CGRect(x: x + (seed % 2 == 0 ? w * 0.52 : w * 0.10), y: ay + h * 0.21,
                    width: w * 0.36, height: h * 0.26), 3, aTint(ink, 0.55))
}

private func pScooterC(_ c: CGContext, _ p: CGPoint, _ s: CGFloat, _ ink: CGColor) {
    sEllipse(c, CGPoint(x: p.x - 22 * s, y: p.y), 13 * s, 13 * s, aShade(ink, 0.6))
    sEllipse(c, CGPoint(x: p.x + 24 * s, y: p.y), 13 * s, 13 * s, aShade(ink, 0.6))
    sPoly(c, [CGPoint(x: p.x - 26 * s, y: p.y - 10 * s), CGPoint(x: p.x + 16 * s, y: p.y - 12 * s),
              CGPoint(x: p.x + 26 * s, y: p.y - 30 * s), CGPoint(x: p.x + 12 * s, y: p.y - 30 * s),
              CGPoint(x: p.x + 4 * s, y: p.y - 18 * s), CGPoint(x: p.x - 26 * s, y: p.y - 20 * s)],
          ink)
    sLine(c, CGPoint(x: p.x + 22 * s, y: p.y - 30 * s), CGPoint(x: p.x + 34 * s, y: p.y - 34 * s),
          4 * s, aShade(ink, 0.6))
}

func sceneReceiptZoom(_ c: CGContext, _ r: R8, _ f: Int) {
    let paper = oRGB("#EDEAE2"), red = c8(r, "accent", "#F52D0A")
    let navy = oRGB("#1B2A47"), cool = oRGB("#8496A8"), news = oRGB("#CFCCC4")
    let gold = oRGB("#D8A21F")
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, paper)
    aHalftone(c, CGRect(x: 0, y: 1180, width: CW, height: 740), colour: oRGB("#9BA9B8", 0.28),
              pitch: 30, angle: 0, from: 0.06, to: 0.85)

    // One exponential ramp, decelerating over the last fifth, then held.
    let raw = min(1, CGFloat(f) / 156)
    let uu = raw < 0.8 ? raw : 0.8 + 0.2 * (1 - pow(1 - (raw - 0.8) / 0.2, 3))
    let S = pow(150, uu)
    let fx: CGFloat = 540, fy: CGFloat = 1080
    func mx(_ x: CGFloat) -> CGFloat { fx + (x - fx) * S }
    func my(_ y: CGFloat) -> CGFloat { fy + (y - fy) * S }
    func mr(_ q0: CGRect) -> CGRect {
        CGRect(x: mx(q0.minX), y: my(q0.minY), width: q0.width * S, height: q0.height * S)
    }
    func onScreen(_ q0: CGRect) -> Bool {
        q0.maxX > -80 && q0.minX < CW + 80 && q0.maxY > -80 && q0.minY < CH + 80
    }

    // The street, in world units. It simply scales out of frame.
    // Shopfronts sit above the kerb; the pavement they stand on is what the frame ends up inside,
    // so its paving joints carry the middle of the zoom where nothing else is legible yet.
    if S < 400 {
        let pave = mr(CGRect(x: -900, y: 1030, width: 2880, height: 300))
        if onScreen(pave) {
            sRect(c, pave, 0, oRGB("#DEDAD1"))
            // paving joints, both ways
            for k in 0...4 {
                let bar = mr(CGRect(x: -900, y: 1030 + CGFloat(k) * 72, width: 2880, height: 4))
                if onScreen(bar) { sRect(c, bar, 0, oRGB("#C3BFB6")) }
            }
            for k in 0..<32 {
                let wx = -900 + CGFloat(k) * 96
                for row in 0..<4 {
                    let bar = mr(CGRect(x: wx + (row % 2 == 0 ? 0 : 48), y: 1030 + CGFloat(row) * 72,
                                        width: 4, height: 72))
                    if onScreen(bar) { sRect(c, bar, 0, oRGB("#C3BFB6")) }
                }
            }
            // grit, so there is something to pass at every magnification
            for k in 0..<60 {
                let g = mr(CGRect(x: -400 + sRnd(k * 3) * 1900, y: 1034 + sRnd(k * 7) * 280,
                                  width: 1.2 + sRnd(k * 11) * 3, height: 1.2 + sRnd(k * 5) * 2.4))
                if onScreen(g) { sRect(c, g, min(6, g.width / 2), oRGB("#B4AFA6")) }
            }
        }
        let kerb = mr(CGRect(x: -900, y: 1322, width: 2880, height: 22))
        if onScreen(kerb) { sRect(c, kerb, 0, cool) }
        let road = mr(CGRect(x: -900, y: 1344, width: 2880, height: 520))
        if onScreen(road) { sRect(c, road, 0, oRGB("#B9B6AF")) }
        for i in 0..<14 {
            let w: CGFloat = 132
            let x = -240 + CGFloat(i) * 142
            let top: CGFloat = 690 + sRnd(i * 5) * 40
            let rect = mr(CGRect(x: x, y: top, width: w, height: 1030 - top))
            guard onScreen(rect) else { continue }
            pShopfrontC(c, rect.minX, rect.width, rect.minY, rect.maxY, i,
                        mixC(cool, navy, sRnd(i * 3) * 0.5), i % 3 == 0 ? red : cool)
        }
        for i in 0..<5 {
            let drift = CGFloat(f) * (0.5 + sRnd(i * 9) * 0.4)
            let wx = -160 + CGFloat(i) * 300 + drift.truncatingRemainder(dividingBy: 1500)
            let p = CGPoint(x: mx(wx), y: my(1090 + sRnd(i * 13) * 40))
            if p.x > -400 && p.x < CW + 400 && p.y > -300 && p.y < CH + 300 && S < 90 {
                pScooterC(c, p, S, mixC(cool, navy, 0.4))
            }
        }
    }

    // The scrap. A seven-unit shape at the focal point that becomes the whole frame.
    let sheetW: CGFloat = 6.4, sheetH: CGFloat = 6.53
    let sheet = CGRect(x: fx - sheetW / 2, y: 1076.27, width: sheetW, height: sheetH)
    let R = mr(sheet)
    let tear = CGMutablePath()
    tear.move(to: CGPoint(x: R.minX, y: CH - R.maxY))
    tear.addLine(to: CGPoint(x: R.maxX, y: CH - R.maxY))
    tear.addLine(to: CGPoint(x: R.maxX, y: CH - R.minY))
    var i = 0
    var xw = R.maxX
    while xw > R.minX {
        let jag = (sRnd(i * 13 + 3) - 0.5) * R.height * 0.05
        tear.addLine(to: CGPoint(x: xw, y: CH - (R.minY + jag)))
        xw -= R.width / 15; i += 1
    }
    tear.addLine(to: CGPoint(x: R.minX, y: CH - R.minY))
    tear.closeSubpath()
    let flood = ease(q(f, 177, 21))
    c.saveGState()
    c.setFillColor(oRGB("#000000", 0.18))
    c.saveGState(); c.translateBy(x: min(14, R.width * 0.02), y: -min(14, R.width * 0.02))
    c.addPath(tear); c.fillPath(); c.restoreGState()
    c.setFillColor(mixC(news, oRGB("#F0CE83"), flood)); c.addPath(tear); c.fillPath()
    c.restoreGState()
    // The flood, rising inside the sheet, under the print so the print stays readable.
    if flood > 0.001 {
        c.saveGState(); c.addPath(tear); c.clip()
        sRect(c, CGRect(x: 0, y: 1920 - 1920 * flood - 40, width: CW, height: 1920 * flood + 60), 0,
              oRGB("#E9B944"))
        c.restoreGState()
    }

    // Printed rows, then the digits: each layer fades up as it becomes legible.
    let rows = min(1, max(0, (S - 16) / 24))
    if rows > 0.01 {
        c.saveGState(); c.setAlpha(rows * 0.85)
        for k in 0..<10 {
            let ry = sheet.minY + sheet.height * (0.10 + CGFloat(k) * 0.045)
            let w = sheet.width * (k == 0 ? 0.62 : (0.34 + sRnd(k * 7) * 0.44))
            let bar = mr(CGRect(x: sheet.minX + sheet.width * 0.09, y: ry, width: w,
                                height: sheet.height * (k == 0 ? 0.034 : 0.014)))
            sRect(c, bar, min(8, bar.height / 2), k == 0 ? navy : mixC(cool, navy, 0.2))
        }
        for k in 0..<6 {
            let ry = sheet.minY + sheet.height * (0.74 + CGFloat(k) * 0.036)
            let bar = mr(CGRect(x: sheet.minX + sheet.width * 0.09,
                                y: ry, width: sheet.width * (0.30 + sRnd(k * 11) * 0.5),
                                height: sheet.height * 0.013))
            sRect(c, bar, min(8, bar.height / 2), mixC(cool, navy, 0.15))
        }
        c.restoreGState()
    }
    let dig = min(1, max(0, (S - 42) / 42))
    if dig > 0.01 {
        // The row grows with the zoom but is never allowed past the sheet's own margins, so the
        // end of the push-in is the largest the digits can be and still be whole.
        let digits = "48 27 63 15"
        var size = min(230, 1.28 * S * 0.9)
        var fo = sFont(size, .heavy)
        while size > 40, wid(digits, fo, track: size * 0.06) > 880 {
            size -= 4; fo = sFont(size, .heavy)
        }
        c.saveGState(); c.setAlpha(dig)
        sText(c, digits, fo, mixC(navy, oRGB("#7A3410"), flood), cx: 540,
              top: my(1079.28), width: 960, track: size * 0.06)
        c.restoreGState()
    }
    // The gold rule, drawn left to right beneath the digits.
    if f >= 156 {
        let w = 880 * ease(q(f, 156, 21))
        sRect(c, CGRect(x: 100, y: 1236, width: w, height: 18), 9, gold)
    }
    if flood > 0.001 {
        for k in 0..<10 {
            let t = q(f, 178 + k, 18)
            guard t > 0, t < 1 else { continue }
            let a = CGFloat(k) / 10 * .pi * 2
            let rr = 60 + t * 190
            sEllipse(c, CGPoint(x: 540 + cos(a) * rr * 2.2, y: 1080 + sin(a) * rr),
                     10 * (1 - t), 10 * (1 - t), oRGB("#FFFFFF", 0.9 * (1 - t)))
        }
    }

    headline(c, s8(r, "headline"), f: f, ink: navy)
    caption(c, s8(r, "line1"), f: f, at: 150, rim: red)
}

// MARK: - 27 path-bend (Cyprus)

private func pDishC(_ c: CGContext, _ p: CGPoint, _ w: CGFloat, _ col: CGColor) {
    sEllipse(c, CGPoint(x: p.x, y: p.y - 4), w / 2, w / 5.4, aTint(col, 0.5))
    sPoly(c, [CGPoint(x: p.x - w / 2, y: p.y - 4), CGPoint(x: p.x + w / 2, y: p.y - 4),
              CGPoint(x: p.x + w / 2.8, y: p.y + w / 4), CGPoint(x: p.x - w / 2.8, y: p.y + w / 4)],
          col)
    sEllipse(c, CGPoint(x: p.x, y: p.y - 6), w / 3.2, w / 9, aShade(col, 0.72))
}

private func pTumblerC(_ c: CGContext, _ p: CGPoint, _ col: CGColor) {
    sPoly(c, [CGPoint(x: p.x - 17, y: p.y - 54), CGPoint(x: p.x + 17, y: p.y - 54),
              CGPoint(x: p.x + 14, y: p.y), CGPoint(x: p.x - 14, y: p.y)], col)
    sRect(c, CGRect(x: p.x - 15, y: p.y - 30, width: 30, height: 30), 4, aShade(col, 0.78))
}

private func pCarafeC(_ c: CGContext, _ p: CGPoint, _ col: CGColor) {
    sPoly(c, [CGPoint(x: p.x - 34, y: p.y), CGPoint(x: p.x + 34, y: p.y),
              CGPoint(x: p.x + 30, y: p.y - 58), CGPoint(x: p.x + 11, y: p.y - 84),
              CGPoint(x: p.x + 11, y: p.y - 118), CGPoint(x: p.x - 11, y: p.y - 118),
              CGPoint(x: p.x - 11, y: p.y - 84), CGPoint(x: p.x - 30, y: p.y - 58)], col)
    sRect(c, CGRect(x: p.x - 30, y: p.y - 52, width: 60, height: 30), 8, aShade(col, 0.7))
    sRect(c, CGRect(x: p.x - 13, y: p.y - 128, width: 26, height: 14), 6, aShade(col, 0.6))
}

private func pChairC(_ c: CGContext, _ x: CGFloat, _ seatY: CGFloat, _ col: CGColor) {
    // legs first, then the seat over them, so the joinery reads at thumbnail size
    sRect(c, CGRect(x: x - 84, y: seatY + 16, width: 26, height: 190), 12, aShade(col, 0.78))
    sRect(c, CGRect(x: x + 58, y: seatY + 16, width: 26, height: 190), 12, aShade(col, 0.78))
    sRect(c, CGRect(x: x - 74, y: seatY + 150, width: 148, height: 18), 9, aShade(col, 0.7))
    // back posts and rungs
    sRect(c, CGRect(x: x - 84, y: seatY - 196, width: 28, height: 220), 13, col)
    sRect(c, CGRect(x: x + 56, y: seatY - 196, width: 28, height: 220), 13, col)
    for k in 0..<3 {
        sRect(c, CGRect(x: x - 82, y: seatY - 186 + CGFloat(k) * 58, width: 164, height: 20), 10,
              aTint(col, 0.12))
    }
    sRect(c, CGRect(x: x - 96, y: seatY - 8, width: 192, height: 30), 12, aTint(col, 0.22))
    sRect(c, CGRect(x: x - 96, y: seatY - 8, width: 192, height: 11), 6, aTint(col, 0.45))
}

/// The taverna's pergola: a beam, its posts and what hangs off it. The scene's action all happens
/// low in the frame, so this is what keeps the top of it occupied.
private func pPergolaC(_ c: CGContext, _ f: Int, _ wood: CGColor, _ olive: CGColor,
                       _ gold: CGColor) {
    let beamY: CGFloat = 470
    // posts, behind everything, running to the floor
    for px in [CGFloat(30), CGFloat(986)] {
        sRect(c, CGRect(x: px, y: beamY, width: 46, height: 900), 8, aShade(wood, 0.82))
        sRect(c, CGRect(x: px, y: beamY, width: 16, height: 900), 8, aShade(wood, 0.66))
    }
    sRect(c, CGRect(x: 0, y: beamY, width: CW, height: 40), 10, wood)
    sRect(c, CGRect(x: 0, y: beamY, width: CW, height: 13), 6, aTint(wood, 0.3))
    sRect(c, CGRect(x: 0, y: beamY + 40, width: CW, height: 12), 0, aShade(wood, 0.6))
    // the vine along the beam
    var prev = CGPoint(x: -20, y: 522)
    for k in 0...27 {
        let x = -20 + CGFloat(k) * 42
        let p = CGPoint(x: x, y: 522 + sin(CGFloat(k) * 0.9) * 13)
        sLine(c, prev, p, 9, aShade(olive, 0.8))
        prev = p
        if k % 2 == 0 {
            let a = CGFloat(k) * 1.3 + sin(CGFloat(f) * 0.05 + CGFloat(k)) * 0.1
            sEllipse(c, CGPoint(x: p.x + cos(a) * 26, y: p.y + 22 + abs(sin(a)) * 12), 22, 15,
                     k % 4 == 0 ? olive : aTint(olive, 0.2))
        }
    }
    // what hangs from it: lamps and grapes, swaying out of step with each other
    for i in 0..<6 {
        let x0 = 116 + CGFloat(i) * 176
        let sway = sin(CGFloat(f) * 0.045 + CGFloat(i) * 1.1) * 9
        let drop: CGFloat = i % 2 == 0 ? 116 : 74
        let p = CGPoint(x: x0 + sway, y: 540 + drop)
        sLine(c, CGPoint(x: x0, y: 534), p, 5, aShade(wood, 0.6))
        if i % 2 == 0 {
            let lit = 0.55 + 0.45 * (0.5 + 0.5 * sin(CGFloat(f) * 0.09 + CGFloat(i)))
            sEllipse(c, p, 46, 46, oRGB("#FFF3CF", 0.16 * lit))
            sRect(c, CGRect(x: p.x - 26, y: p.y - 10, width: 52, height: 62), 22,
                  mixC(aShade(gold, 0.7), gold, lit))
            sRect(c, CGRect(x: p.x - 15, y: p.y - 20, width: 30, height: 16), 7, aShade(wood, 0.7))
            sRect(c, CGRect(x: p.x - 17, y: p.y + 3, width: 34, height: 9), 4,
                  oRGB("#FFF6EC", 0.5 * lit))
        } else {
            for g in 0..<7 {
                let row = g / 3, colm = g % 3
                let gx = p.x + (CGFloat(colm) - 1) * 30 + CGFloat(row) * 15
                let gy = p.y + CGFloat(row) * 28
                sEllipse(c, CGPoint(x: gx, y: gy), 18, 18,
                         g % 2 == 0 ? aShade(olive, 0.78) : olive)
            }
            sEllipse(c, CGPoint(x: p.x + 34, y: p.y - 4), 24, 16, aTint(olive, 0.22))
        }
    }
}

func scenePathBend(_ c: CGContext, _ r: R8, _ f: Int) {
    let cream = oRGB("#EFE5D2"), copper = oRGB("#B5652A"), olive = oRGB("#6E7A3A")
    let blue = oRGB("#2F6BA8"), ink = oRGB("#3B2A16")
    ground(c, deep: cream, accent: copper, f: f, pattern: .grid, rays: false, halftone: true)
    pPergolaC(c, f, oRGB("#7E4A22"), olive, oRGB("#E8B04B"))

    let anchorT: CGFloat = 0.60
    let seat = CGPoint(x: 928, y: 1008)
    func base(_ t: CGFloat) -> CGPoint {
        CGPoint(x: -70 + 1230 * t, y: 1286 - 74 * t + 24 * sin(t * 7))
    }
    let A = base(anchorT)
    func hook(_ t: CGFloat) -> CGPoint {
        let s = (t - anchorT) / (1 - anchorT), u = 1 - s
        let p1 = CGPoint(x: A.x + 330, y: 1320)
        return CGPoint(x: u * u * A.x + 2 * u * s * p1.x + s * s * seat.x,
                       y: u * u * A.y + 2 * u * s * p1.y + s * s * seat.y)
    }
    let m = ease(q(f, 84, 44))
    func pathPt(_ t: CGFloat) -> CGPoint {
        let b = base(t)
        guard t > anchorT else { return b }
        let h = hook(t)
        return CGPoint(x: lerpC(b.x, h.x, m), y: lerpC(b.y, h.y, m))
    }

    // The chair slides in to meet him, behind the table's right end.
    let chairX = lerpC(1140, seat.x, easeIO(q(f, 122, 30)))
    pChairC(c, chairX, seat.y, oRGB("#7E4A22"))

    // Table, cloth, dishes.
    let tx0: CGFloat = 96
    let tx1: CGFloat = 720 + 120 * ease(q(f, 162, 22))
    sRect(c, CGRect(x: tx0 + 40, y: 928, width: tx1 - tx0 - 80, height: 232), 0, oRGB("#E3D4B4"))
    aPattern(c, CGRect(x: tx0 + 40, y: 928, width: tx1 - tx0 - 80, height: 232), .stripes,
             ink: copper.copy(alpha: 0.16)!, scale: 0.9)
    for k in 0..<9 {
        let x = tx0 + 44 + CGFloat(k) * (tx1 - tx0 - 88) / 8
        sEllipse(c, CGPoint(x: x, y: 1160), 24, 16, oRGB("#E3D4B4"))
    }
    sRect(c, CGRect(x: tx0, y: 890, width: tx1 - tx0, height: 42), 12, copper)
    sRect(c, CGRect(x: tx0, y: 890, width: tx1 - tx0, height: 13), 6, aTint(copper, 0.35))
    let dishes: [(CGFloat, CGFloat, CGColor)] = [(186, 104, olive), (312, 88, copper),
                                                 (436, 112, oRGB("#C9A227")), (600, 96, olive),
                                                 (700, 84, copper)]
    for d in dishes { pDishC(c, CGPoint(x: d.0, y: 890), d.1, d.2) }
    pTumblerC(c, CGPoint(x: 262, y: 890), oRGB("#8FB3C9"))
    pTumblerC(c, CGPoint(x: 516, y: 890), oRGB("#8FB3C9"))
    pCarafeC(c, CGPoint(x: 548, y: 890), oRGB("#7E4A22"))
    sLine(c, CGPoint(x: 366, y: 886), CGPoint(x: 400, y: 886), 9, oRGB("#8B9199"))
    // The extra place setting.
    if f >= 162 {
        let s = back(q(f, 162, 20))
        c.saveGState(); c.setAlpha(min(1, s))
        sEllipse(c, CGPoint(x: 782, y: 884), 56 * s, 19 * s, oRGB("#FFF6EC"))
        sEllipse(c, CGPoint(x: 782, y: 882), 36 * s, 12 * s, oRGB("#E7DCC6"))
        sLine(c, CGPoint(x: 712, y: 886), CGPoint(x: 742, y: 886), 9, oRGB("#8B9199"))
        pTumblerC(c, CGPoint(x: 838, y: 890), oRGB("#8FB3C9"))
        c.restoreGState()
    }

    // The dashed route, drawn by arc length so the dash pattern is even round the curl.
    let drawT = ease(q(f, 4, 34))
    var acc: CGFloat = 0
    var prev = pathPt(0)
    let phase = CGFloat(f) * 1.6
    var t: CGFloat = 0
    let plateT: CGFloat = 0.50
    while t < drawT {
        t += 0.006
        let p = pathPt(min(1, t))
        let d = hypot(p.x - prev.x, p.y - prev.y)
        let on = (acc + phase).truncatingRemainder(dividingBy: 46) < 27
        let stut = f >= 84 && abs(t - plateT) < 0.03 ? (sRnd(f * 3 + Int(t * 300)) > 0.5) : true
        if on && stut {
            let warm = t > anchorT ? m : 0
            sLine(c, prev, p, 15, mixC(blue, copper, warm))
        }
        acc += d
        prev = p
    }

    // A plate slides off the table onto the path.
    if f >= 66 {
        let t2 = min(1, q(f, 66, 20))
        let px = lerpC(688, 600, t2)
        let py = lerpC(884, pathPt(plateT).y - 14, t2 * t2)
        let land = f >= 86 ? wob(q(f, 86, 18), 9, 3) : 0
        sEllipse(c, CGPoint(x: px, y: py + land), 62, 21, copper)
        sEllipse(c, CGPoint(x: px, y: py - 2 + land), 46, 15, oRGB("#FFF6EC"))
    }

    // Ollie, carried round whatever the line does.
    let u = min(1.0, q(f, 34, 112))
    let pos = pathPt(u)
    let stride = sin(CGFloat(f) * 0.55)
    let seated = f >= 146
    let bounce = f >= 132 ? abs(wob(q(f, 132, 26), 34, 2.2)) : 0
    let feet = seated ? CGPoint(x: chairX, y: seat.y + 14) : CGPoint(x: pos.x, y: pos.y - bounce)
    ollie(c, feet: feet, scale: 0.72,
          expr: f > 150 ? .delighted : (f > 96 ? .shocked : .happy),
          pose: seated ? .armsUp : (f > 96 ? .shrug : .idle),
          lean: seated ? 0 : (u > anchorT ? -0.2 * m : 0.06),
          blink: blinkOf(f), squash: seated ? wob(q(f, 146, 20), 0.16, 2.2) : abs(stride) * 0.05,
          rim: RIM_D, canvasHeight: CH)

    // "Kopiaste" called across from the table.
    let ph = s8(r, "phrase")
    if !ph.isEmpty && f >= 60 {
        let s = back(q(f, 60, 14)) * (1 - ease(q(f, 132, 20)))
        if s > 0.02 {
            let fo = sFont(50, .heavy)
            let w = wid(ph, fo, track: 2) + 66
            c.saveGState(); c.setAlpha(min(1, s))
            let box = CGRect(x: 300, y: 748, width: w, height: 90)
            aSticker(c, CGPath(roundedRect: CGRect(x: box.minX, y: CH - box.maxY, width: box.width,
                                                   height: box.height), cornerWidth: 36,
                               cornerHeight: 36, transform: nil),
                     fill: copper, rim: oRGB("#FFF6EC"), width: 8, drop: 9)
            sPoly(c, [CGPoint(x: 344, y: 834), CGPoint(x: 396, y: 834), CGPoint(x: 352, y: 890)],
                  copper)
            sText(c, ph, fo, oRGB("#FFF6EC"), cx: box.midX, top: box.minY + 18, width: w, track: 2)
            c.restoreGState()
        }
    }

    headline(c, s8(r, "headline"), f: f, ink: ink)
    caption(c, s8(r, "line1"), f: f, at: 150, rim: copper)
}

// MARK: - 28 empty-overlap (Namibia)

/// A non-lexical mark: a small cluster of dots standing in for a language.
private func pMarkC(_ c: CGContext, _ p: CGPoint, _ seed: Int, _ s: CGFloat, _ col: CGColor) {
    for k in 0..<4 {
        let a = CGFloat(seed * 3 + k) * 1.7
        let rr = (k == 0 ? 0 : 26 + sRnd(seed * 7 + k) * 20) * s
        sEllipse(c, CGPoint(x: p.x + cos(a) * rr, y: p.y + sin(a) * rr),
                 (10 + sRnd(seed + k) * 5) * s, (10 + sRnd(seed + k) * 5) * s, col)
    }
    sLine(c, CGPoint(x: p.x - 26 * s, y: p.y + 34 * s), CGPoint(x: p.x + 26 * s, y: p.y + 34 * s),
          7 * s, col)
}

func sceneEmptyOverlap(_ c: CGContext, _ r: R8, _ f: Int) {
    let deep = c8(r, "deep", "#3F1912")
    let cream = oRGB("#FFF6EC")
    ground(c, deep: deep, accent: c8(r, "accent", "#D82508"), f: f, pattern: .terrazzo,
           rays: true, halftone: true)

    let O = CGPoint(x: 540, y: 890)
    let cols = [oRGB("#1F4FA0"), oRGB("#D82508"), oRGB("#2C8C3E"), oRGB("#E0A821"), oRGB("#C89A63")]
    let radii: [CGFloat] = [258, 244, 236, 250, 262]
    let inSet = ease(q(f, 4, 44))
    let grow = ease(q(f, 126, 44))          // 4.2s -> 5.7s
    let k = 1 + grow * 3.1
    let push = grow * 40

    // A rosette squashed vertically so it fills the width without ever reaching the caption plate.
    func centreAt(_ i: Int, _ extra: CGFloat) -> CGPoint {
        let a = -CGFloat.pi / 2 + .pi / 5 + CGFloat(i) * .pi * 2 / 5
        let d = lerpC(820, 200, inSet) + extra
        return CGPoint(x: O.x + cos(a) * d, y: O.y + sin(a) * d * 0.86)
    }
    func centre(_ i: Int) -> CGPoint { centreAt(i, push) }
    func circleAt(_ p: CGPoint, _ rr: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: p.x - rr, y: CH - p.y - rr, width: rr * 2, height: rr * 2),
               transform: nil)
    }
    func circle(_ i: Int) -> CGPath { circleAt(centre(i), radii[i]) }
    // Ten pairs, punched on a stagger from 1.6s.
    var pairs: [(Int, Int)] = []
    for a in 0..<5 { for b in (a + 1)..<5 { pairs.append((a, b)) } }

    // The fields, and the holes where any two of them meet.
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    for i in 0..<5 {
        c.saveGState()
        c.setFillColor(cols[i].copy(alpha: 0.72)!); c.addPath(circle(i)); c.fillPath()
        c.restoreGState()
        let p = centre(i)
        let a = -CGFloat.pi / 2 + .pi / 5 + CGFloat(i) * .pi * 2 / 5
        pMarkC(c, CGPoint(x: p.x + cos(a) * radii[i] * 0.66, y: p.y + sin(a) * radii[i] * 0.62),
               i + 1, 1.15, oRGB("#FFF6EC", 0.94))
    }
    for (n, pr) in pairs.enumerated() {
        let at = 48 + n * 6
        guard f >= at else { continue }
        c.saveGState()
        c.addPath(circle(pr.0)); c.clip()
        if f < at + 2 {
            c.setFillColor(oRGB("#FFFFFF")); c.addPath(circle(pr.1)); c.fillPath()
        } else {
            c.setBlendMode(.destinationOut)
            c.setFillColor(oRGB("#000000")); c.addPath(circle(pr.1)); c.fillPath()
        }
        c.restoreGState()
    }
    c.endTransparencyLayer()

    // The outlines survive every punch, so the five never stop being five circles.
    c.saveGState()
    c.setLineWidth(11); c.setAlpha(min(1, inSet * 1.4))
    for i in 0..<5 {
        c.setStrokeColor(aTint(cols[i], 0.55).copy(alpha: 0.85)!)
        c.addPath(circle(i)); c.strokePath()
    }
    c.restoreGState()

    // Marks shaken loose by each punch, falling away as specks.
    for (n, pr) in pairs.enumerated() {
        let at = 48 + n * 6
        let t = q(f, at, 40)
        guard t > 0, t < 1 else { continue }
        let a = centre(pr.0), b = centre(pr.1)
        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        for s in 0..<3 {
            let dx = (sRnd(n * 13 + s) - 0.5) * 220 * t
            let dy = 340 * t * t + 60 * t
            sEllipse(c, CGPoint(x: mid.x + dx, y: mid.y + dy), 11 * (1 - t), 11 * (1 - t),
                     oRGB("#FFF6EC", 0.85 * (1 - t)))
        }
    }

    // The payoff: the region all five share owns no mark at all, so it is cut clean out of the
    // rosette and grown, as a deliberate white shape, into the middle of the frame.
    if grow > 0.001 {
        for (j, kk) in [k * 1.075, k].enumerated() {
            c.saveGState()
            c.translateBy(x: O.x, y: CH - O.y); c.scaleBy(x: kk, y: kk)
            c.translateBy(x: -O.x, y: -(CH - O.y))
            for i in 0..<5 { c.addPath(circleAt(centreAt(i, 0), radii[i])); c.clip() }
            c.setFillColor(j == 0 ? oRGB("#2A1B14") : cream)
            c.fill(CGRect(x: -CW, y: -CH, width: CW * 3, height: CH * 3))
            c.restoreGState()
        }
        // and it is labelled, because the shape is the answer to the headline
        let s = back(q(f, 150, 22))
        if s > 0.02 {
            let fo = sFont(74, .heavy)
            c.saveGState(); c.setAlpha(min(1, ease(q(f, 150, 12))))
            c.translateBy(x: O.x, y: CH - O.y - 52); c.scaleBy(x: s, y: s)
            c.translateBy(x: -O.x, y: -(CH - O.y - 52))
            sText(c, "English", fo, oRGB("#2A1B14"), cx: O.x, top: O.y + 6, width: 520, track: 1)
            c.restoreGState()
        }
    }

    // Two labelled circles, on thin leader lines. They stay up: the point is what is around the
    // white shape as much as the shape itself.
    let labels = [("Oshiwambo", CGPoint(x: 226, y: 546), 4), ("Afrikaans", CGPoint(x: 858, y: 1268), 1)]
    for (n, l) in labels.enumerated() {
        let t = ease(q(f, 26 + n * 8, 20))
        guard t > 0.02 else { continue }
        let anchor = centre(l.2)
        c.saveGState(); c.setAlpha(t)
        sLine(c, l.1, CGPoint(x: lerpC(l.1.x, anchor.x, 0.5), y: lerpC(l.1.y, anchor.y, 0.5)), 5,
              oRGB("#FFF6EC", 0.8))
        let fo = sFont(36, .bold)
        let w = wid(l.0, fo, track: 1) + 46
        sRect(c, CGRect(x: l.1.x - w / 2, y: l.1.y - 28, width: w, height: 60), 30,
              oRGB("#1A0D08", 0.9))
        sText(c, l.0, fo, oRGB("#FFF6EC"), cx: l.1.x, top: l.1.y - 16, width: w, track: 1)
        c.restoreGState()
    }

    headline(c, s8(r, "headline"), f: f)
    caption(c, s8(r, "line1"), f: f, at: 152)
}

// MARK: - 29 weightless-sorry (Canada)

private func pChipC(_ c: CGContext, _ p: CGPoint, _ rot: CGFloat, _ a: CGFloat, _ col: CGColor) {
    c.saveGState()
    c.setAlpha(a)
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    let path = CGPath(roundedRect: CGRect(x: -62, y: -25, width: 124, height: 50),
                      cornerWidth: 25, cornerHeight: 25, transform: nil)
    c.setFillColor(oRGB("#000000", 0.18))
    c.saveGState(); c.translateBy(x: 3, y: -5); c.addPath(path); c.fillPath(); c.restoreGState()
    c.setFillColor(col); c.addPath(path); c.fillPath()
    // a tiny quotation tick
    c.setFillColor(oRGB("#FFF6EC"))
    c.fill(CGRect(x: -22, y: -3, width: 9, height: 17))
    c.fill(CGRect(x: -6, y: -3, width: 9, height: 17))
    c.setFillColor(oRGB("#FFF6EC", 0.55))
    c.fill(CGRect(x: 12, y: 2, width: 32, height: 7))
    c.restoreGState()
}

private func pDocC(_ c: CGContext, _ p: CGPoint, _ col: CGColor) {
    sRect(c, CGRect(x: p.x - 66, y: p.y - 96, width: 132, height: 96), 8, oRGB("#FFF6EC"))
    for k in 0..<5 {
        sRect(c, CGRect(x: p.x - 48, y: p.y - 82 + CGFloat(k) * 15, width: k == 4 ? 52 : 96,
                        height: 7), 4, col)
    }
}

func sceneWeightlessSorry(_ c: CGContext, _ r: R8, _ f: Int) {
    let bone = oRGB("#E7E4DE"), char = oRGB("#33383F"), red = c8(r, "accent", "#EA391C")
    ground(c, deep: bone, accent: char, f: f, pattern: .grid, rays: false, halftone: false)
    aHalftone(c, CGRect(x: 0, y: 1160, width: CW, height: 230), colour: oRGB("#33383F", 0.28),
              pitch: 30, angle: 0, from: 0.05, to: 0.75)

    let pivot = CGPoint(x: 540, y: 962)
    let floorY: CGFloat = 1338
    let panY: CGFloat = 1136
    let lands = [46, 70, 90]
    let through = [94, 108, 122, 136, 150, 164]
    // Where each pass-through chip comes to rest: a mound of 3, then 2, then 1, under the left pan.
    let heapCol: [CGFloat] = [-92, 0, 92, -48, 48, 0]
    let heapRow: [CGFloat] = [0, 0, 0, 1, 1, 2]

    // Beam angle: a twitch per landing, each smaller, then nothing at all.
    var ang: CGFloat = 0
    let amps: [CGFloat] = [0.035, 0.017, 0.005]
    for (i, l) in lands.enumerated() { ang += wob(q(f, l, 30), amps[i], 1.6) }

    // Post and floor.
    sRect(c, CGRect(x: 0, y: floorY, width: CW, height: 14), 7, char)
    sPoly(c, [CGPoint(x: 540 - 130, y: floorY), CGPoint(x: 540 + 130, y: floorY),
              CGPoint(x: 540 + 46, y: floorY - 72), CGPoint(x: 540 - 46, y: floorY - 72)], char)
    sRect(c, CGRect(x: 518, y: pivot.y, width: 44, height: floorY - pivot.y - 60), 0, char)
    sEllipse(c, pivot, 38, 38, aTint(char, 0.22))

    // Beam and hangers.
    let ex = cos(ang) * 350, ey = sin(ang) * 350
    let L = CGPoint(x: pivot.x - ex, y: pivot.y - ey)
    let Rp = CGPoint(x: pivot.x + ex, y: pivot.y + ey)
    sLine(c, L, Rp, 26, char)
    sEllipse(c, L, 17, 17, char); sEllipse(c, Rp, 17, 17, char)
    let lPan = CGPoint(x: L.x, y: panY + ey * 0.2)
    let rPan = CGPoint(x: Rp.x, y: panY - ey * 0.2)
    for (anchor, pan) in [(L, lPan), (Rp, rPan)] {
        let up = CGPoint(x: anchor.x, y: anchor.y + 8)
        sLine(c, CGPoint(x: pan.x - 88, y: pan.y), up, 5, aTint(char, 0.28))
        sLine(c, CGPoint(x: pan.x + 88, y: pan.y), up, 5, aTint(char, 0.28))
        sLine(c, CGPoint(x: pan.x, y: pan.y), up, 5, aTint(char, 0.28))
    }

    func pan(_ p: CGPoint, _ ripple: CGFloat) {
        sPoly(c, [CGPoint(x: p.x - 112, y: p.y), CGPoint(x: p.x + 112, y: p.y),
                  CGPoint(x: p.x + 72, y: p.y + 54), CGPoint(x: p.x - 72, y: p.y + 54)],
              oRGB("#262B31"))
        sEllipse(c, p, 112, 22 + ripple * 8, aTint(char, 0.34))
        sEllipse(c, p, 92, 15, aTint(char, 0.5))
        if ripple > 0.01 {
            c.saveGState(); c.setAlpha(1 - ripple)
            c.setStrokeColor(oRGB("#FFF6EC")); c.setLineWidth(7)
            let rr = 46 + ripple * 96
            c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rr, y: CH - p.y - rr / 3.6,
                                               width: rr * 2, height: rr / 1.8), transform: nil))
            c.strokePath(); c.restoreGState()
        }
    }
    var ripL: CGFloat = 0
    for t in through { let s = q(f, t + 26, 12); if s > 0 && s < 1 { ripL = max(ripL, s) } }
    pan(lPan, ripL)
    pan(rPan, 0)
    pDocC(c, CGPoint(x: rPan.x, y: rPan.y - 2), aTint(char, 0.45))

    // Chips that land and stay.
    for (i, l) in lands.enumerated() {
        let start = l - 22
        if f < start { continue }
        let t = min(1, q(f, start, 22))
        let y = lerpC(520, panY - 34 - CGFloat(i) * 36, t * t)
        let settle = f > l ? wob(q(f, l, 20), 6, 2.4) : 0
        pChipC(c, CGPoint(x: lPan.x - 34 + CGFloat(i) * 34, y: y + settle),
               lerpC(0.5, -0.06 + CGFloat(i) * 0.05, ease(t)), 1, red)
    }
    // A soft shadow under the mound so it reads as a pile and not as chips floating on a line.
    let heapN = through.filter { f >= $0 + 24 }.count
    if heapN > 0 {
        sEllipse(c, CGPoint(x: lPan.x, y: floorY - 2), 40 + CGFloat(heapN) * 26, 15,
                 oRGB("#33383F", 0.3))
    }
    // Chips that fall straight through and heap on the floor. The heap is the payoff mass, so it
    // sits square under the left pan and finishes well clear of the caption plate.
    for (i, s) in through.enumerated() {
        guard f >= s else { continue }
        let t = q(f, s, 34)
        let restY = floorY - 30 - heapRow[i] * 40
        let restX = lPan.x + heapCol[i]
        let y = lerpC(520, restY, t * t)
        let landed = y >= restY - 1
        let passing = abs(y - panY) < 74
        let x = landed ? restX : lerpC(lPan.x - 20 + (sRnd(i * 7) - 0.5) * 40, restX, t * t)
        let rot = landed ? (sRnd(i * 3) - 0.5) * 0.6 : lerpC(0.7, -0.25, ease(t * 2))
        let bump = landed ? wob(q(f, s + 24, 18), 9, 2.2) : 0
        pChipC(c, CGPoint(x: x, y: min(y, restY) + bump), rot, passing ? 0.45 : 1, red)
    }

    // Ollie, on a bracketed shelf at frame-left, dropping one every beat and entirely unbothered.
    let feet = CGPoint(x: 172, y: 664)
    sRect(c, CGRect(x: 0, y: 664, width: 268, height: 30), 10, char)
    sPoly(c, [CGPoint(x: 0, y: 694), CGPoint(x: 132, y: 694), CGPoint(x: 0, y: 806)],
          aTint(char, 0.16))
    var drop: CGFloat = 0
    for s in lands.map({ $0 - 22 }) + through { drop += pulse(q(f, s - 6, 12)) }
    ollie(c, feet: feet, scale: 0.62, expr: f > 120 ? .cheeky : .neutral,
          pose: drop > 0.4 ? .presentRight : .idle,
          lean: 0.08 + drop * 0.06, blink: blinkOf(f), rim: RIM_D, canvasHeight: CH)

    headline(c, s8(r, "headline"), f: f, ink: oRGB("#23262B"))
    caption(c, s8(r, "line1"), f: f, at: 150, rim: red)
}

// MARK: - 30 thread-pull (Kyrgyzstan)

/// The whole room as one unbroken polyline, ordered so the sill end unravels the teapot first.
private func pRoomPathC() -> [CGPoint] {
    // Orthogonal connectors: the joins between objects read as skirting, rail and cord rather
    // than as diagonal scaffolding across the room.
    var p: [CGPoint] = [CGPoint(x: 96, y: 600)]
    func run(_ to: CGPoint, _ n: Int) { p += pRunC(p[p.count - 1], to, n) }
    run(CGPoint(x: 96, y: 1150), 12)          // down the far corner
    run(CGPoint(x: 250, y: 1150), 5)
    // rug
    run(CGPoint(x: 924, y: 1150), 18)
    run(CGPoint(x: 924, y: 1332), 6)
    run(CGPoint(x: 250, y: 1332), 18)
    run(CGPoint(x: 250, y: 1150), 6)
    for k in 0..<4 {
        let cx = 356 + CGFloat(k) * 172, cy: CGFloat = 1242
        run(CGPoint(x: cx - 64, y: cy), 4)
        run(CGPoint(x: cx, y: cy - 58), 4)
        run(CGPoint(x: cx + 64, y: cy), 4)
        run(CGPoint(x: cx, y: cy + 58), 4)
        run(CGPoint(x: cx - 64, y: cy), 4)
    }
    // up the wall to the shelf
    run(CGPoint(x: 176, y: 1150), 3)
    run(CGPoint(x: 176, y: 796), 12)
    run(CGPoint(x: 176, y: 758), 3)
    run(CGPoint(x: 396, y: 758), 8)
    run(CGPoint(x: 396, y: 796), 3)
    run(CGPoint(x: 176, y: 796), 8)
    run(CGPoint(x: 214, y: 850), 4)           // bracket
    run(CGPoint(x: 252, y: 796), 4)
    // along the rail, then down the lamp cord
    run(CGPoint(x: 252, y: 600), 8)
    run(CGPoint(x: 566, y: 600), 10)
    run(CGPoint(x: 566, y: 676), 5)
    run(CGPoint(x: 486, y: 748), 5)           // shade
    run(CGPoint(x: 646, y: 748), 9)
    run(CGPoint(x: 566, y: 676), 5)
    // down the wall to the chest
    run(CGPoint(x: 486, y: 748), 5)
    run(CGPoint(x: 380, y: 748), 5)
    run(CGPoint(x: 380, y: 986), 10)
    run(CGPoint(x: 800, y: 986), 13)
    run(CGPoint(x: 800, y: 1128), 6)
    run(CGPoint(x: 380, y: 1128), 13)
    run(CGPoint(x: 380, y: 986), 6)
    // two front panels
    run(CGPoint(x: 428, y: 1018), 3)
    run(CGPoint(x: 566, y: 1018), 5)
    run(CGPoint(x: 566, y: 1098), 4)
    run(CGPoint(x: 428, y: 1098), 5)
    run(CGPoint(x: 428, y: 1018), 4)
    run(CGPoint(x: 618, y: 1018), 5)
    run(CGPoint(x: 752, y: 1018), 5)
    run(CGPoint(x: 752, y: 1098), 4)
    run(CGPoint(x: 618, y: 1098), 5)
    run(CGPoint(x: 618, y: 1018), 4)
    // teapot on the chest: last thing in, first thing out
    run(CGPoint(x: 590, y: 986), 4)
    run(CGPoint(x: 590, y: 964), 3)
    p += pArcPtsC(590, 904, 86, 62, .pi / 2, .pi / 2 + .pi * 2, 28)
    run(CGPoint(x: 672, y: 888), 3)           // spout
    run(CGPoint(x: 744, y: 844), 4)
    run(CGPoint(x: 726, y: 902), 3)
    run(CGPoint(x: 590, y: 902), 6)
    run(CGPoint(x: 590, y: 842), 4)           // lid knob
    run(CGPoint(x: 618, y: 818), 3)
    run(CGPoint(x: 590, y: 818), 2)
    // out through the window
    run(CGPoint(x: 590, y: 800), 2)
    run(CGPoint(x: 1006, y: 800), 20)
    return p
}

func sceneThreadPull(_ c: CGContext, _ r: R8, _ f: Int) {
    let wall = oRGB("#9E2434"), clay = oRGB("#8A5232"), gold = oRGB("#E8B04B")
    ground(c, deep: wall, accent: c8(r, "accent", "#F52D0A"), f: f, pattern: .chevron,
           rays: true, halftone: false)
    sRect(c, CGRect(x: 0, y: 1150, width: CW, height: 430), 0, clay)
    aPattern(c, CGRect(x: 0, y: 1150, width: CW, height: 430), .stripes,
             ink: oRGB("#000000", 0.10), scale: 1.4)
    sRect(c, CGRect(x: 0, y: 1142, width: CW, height: 14), 0, aShade(clay, 0.7))

    // The window: the only cool thing in a red room.
    sRect(c, CGRect(x: 936, y: 660, width: 152, height: 290), 12, oRGB("#20323F"))
    sRect(c, CGRect(x: 948, y: 672, width: 140, height: 266), 8, oRGB("#BFD9E8"))
    sRect(c, CGRect(x: 948, y: 884, width: 140, height: 10), 0, oRGB("#8FB3C9"))
    sRect(c, CGRect(x: 916, y: 942, width: 172, height: 28), 8, oRGB("#E4D6BE"))

    let pts = pRoomPathC()
    let N = pts.count
    var n = 0
    if f < 42 { n = Int(ease(q(f, 4, 36)) * CGFloat(N)) }
    else if f < 54 { n = N }
    else if f < 126 { n = N - Int(CGFloat(N) * q(f, 54, 72)) }
    else { n = min(N, Int(CGFloat(N) * q(f, 126, 40))) }
    n = max(0, min(N, n))

    // What is still in the room.
    pStrokeC(c, pts[0..<n], 13, aShade(gold, 0.55))
    pStrokeC(c, pts[0..<n], 9, gold)
    if n > 2 { sEllipse(c, pts[n - 1], 11, 11, gold) }

    // What has left it: one straight taut thread and a growing coil outside the frame.
    let outCount = f >= 54 ? CGFloat(N - n) : 0
    if outCount > 2 {
        let sill = CGPoint(x: 1006, y: 800)
        let sag = f >= 126 ? 26 * ease(q(f, 126, 14)) : wob(q(f, 54, 90), 5, 9)
        sLine(c, sill, CGPoint(x: 1080, y: 800 + sag), 10, gold)
        let rr = min(96, outCount * 0.34)
        c.saveGState()
        c.setStrokeColor(gold); c.setLineWidth(9); c.setLineCap(.round)
        for k in 0..<4 {
            let kr = rr - CGFloat(k) * 18
            guard kr > 6 else { continue }
            c.addPath(CGPath(ellipseIn: CGRect(x: 1064 - kr, y: CH - 800 - kr, width: kr * 2,
                                               height: kr * 2), transform: nil))
            c.strokePath()
        }
        c.restoreGState()
    }

    // Ollie whistles, then clamps his mouth shut.
    let feet = CGPoint(x: 148, y: 1420)
    let clamped = f >= 126
    ollie(c, feet: feet, scale: 0.66,
          expr: clamped ? (f > 168 ? .happy : .shocked) : (f > 42 ? .cheeky : .neutral),
          pose: clamped ? .chin : (f > 42 ? .point : .idle),
          lean: clamped ? -0.1 : 0.1, blink: blinkOf(f),
          squash: clamped ? wob(q(f, 126, 20), 0.14, 3) : 0, rim: RIM_L, canvasHeight: CH)

    // The whistle: a thin ribbon that crosses to the sill and hooks the loose end.
    if f >= 42 {
        let reach = ease(q(f, 42, 12))
        let snap = q(f, 126, 12)
        let a = CGPoint(x: 214, y: 1268), b = CGPoint(x: 1006, y: 800)
        c.saveGState(); c.setAlpha(snap < 1 ? 1 : 0)
        var prev = a
        var t: CGFloat = 0
        while t < reach {
            t += 0.04
            let tt = min(1, t)
            let x = lerpC(a.x, b.x, tt)
            let y = lerpC(a.y, b.y, tt) + sin(tt * 11 - CGFloat(f) * 0.4) * 22 * (1 - tt * 0.4)
            let p = CGPoint(x: x + snap * 90 * (tt - 0.5), y: y + snap * 240 * tt)
            if tt > 0.02 { sLine(c, prev, p, 9, oRGB("#FFF6EC", 0.82 * (1 - snap))) }
            prev = p
        }
        c.restoreGState()
    }

    headline(c, s8(r, "headline"), f: f)
    caption(c, s8(r, "line1"), f: f, at: 152)
}

// MARK: - 31 rain-coin (Botswana)

/// One shape doing two jobs. `m` runs 0 (edge-on drop) to 1 (face-on struck coin).
private func pDropCoinC(_ c: CGContext, _ p: CGPoint, _ m: CGFloat, _ water: CGColor,
                        _ gold: CGColor) {
    let t = min(1, max(0, m))
    let rx = 30 + 26 * sin(t * .pi / 2)
    let ry: CGFloat = 54
    let tip = 52 * (1 - t)
    let col = mixC(water, gold, t)
    if tip > 1 {
        sPoly(c, [CGPoint(x: p.x, y: p.y - ry - tip), CGPoint(x: p.x + rx * 0.62, y: p.y - ry * 0.5),
                  CGPoint(x: p.x - rx * 0.62, y: p.y - ry * 0.5)], col)
    }
    sEllipse(c, p, rx, ry, col)
    if t > 0.45 {
        let a = (t - 0.45) / 0.55
        c.saveGState()
        c.setStrokeColor(aShade(gold, 0.72)); c.setLineWidth(7 * a)
        c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rx * 0.7, y: CH - p.y - ry * 0.7,
                                           width: rx * 1.4, height: ry * 1.4), transform: nil))
        c.strokePath(); c.restoreGState()
        sEllipse(c, CGPoint(x: p.x - rx * 0.25, y: p.y - ry * 0.28), rx * 0.16, ry * 0.16,
                 oRGB("#FFFFFF", 0.55 * a))
    } else {
        sEllipse(c, CGPoint(x: p.x - rx * 0.3, y: p.y - ry * 0.3), rx * 0.2, ry * 0.16,
                 oRGB("#FFFFFF", 0.45))
    }
}

private func pTuftC(_ c: CGContext, _ p: CGPoint, _ s: CGFloat, _ col: CGColor) {
    for k in 0..<5 {
        let a = -CGFloat.pi / 2 + (CGFloat(k) - 2) * 0.26
        sLine(c, p, CGPoint(x: p.x + cos(a) * 46 * s, y: p.y + sin(a) * 52 * s), 8 * s, col)
    }
}

func sceneRainCoin(_ c: CGContext, _ r: R8, _ f: Int) {
    let sky = oRGB("#2A7FB8"), gold = oRGB("#E8B04B"), water = oRGB("#BFE6F5")
    let tan = oRGB("#D8BE86"), green = oRGB("#3E9E52")
    ground(c, deep: sky, accent: c8(r, "accent", "#0ACDF5"), f: f, pattern: .waves,
           rays: true, halftone: false)

    let gy: CGFloat = 1246
    let bandH: CGFloat = 214
    let bounds: [CGFloat] = [-40, 190, 375, 545, 720, 900, 1120]
    let gapX: [CGFloat] = [190, 375, 545, 720, 900]

    // Drops. Those aimed at a gap close it as they land.
    struct DropC { var x: CGFloat; var start: Int; var v: CGFloat; var gap: Int }
    var drops: [DropC] = []
    for k in 0..<15 {
        let g = k % 5
        let x = k < 10 ? gapX[g] + (sRnd(k * 3) - 0.5) * 26
                       : 110 + sRnd(k * 11) * 860
        drops.append(DropC(x: x, start: -4 + k * 7 + Int(sRnd(k * 7) * 4),
                           v: 14 + sRnd(k * 5) * 3.4, gap: k < 10 ? g : -1))
    }
    func landFrame(_ d: DropC) -> Int { d.start + Int((gy - 300) / d.v) }

    // A low dune horizon, so the ground is met by land rather than sitting on open sky.
    let dune = oRGB("#9C8A5E")
    var duneP: [CGPoint] = [CGPoint(x: 0, y: gy)]
    for k in 0...12 {
        let x = CGFloat(k) / 12 * CW
        duneP.append(CGPoint(x: x, y: gy - 46 - sin(CGFloat(k) * 0.9) * 26 - sRnd(k * 5) * 18))
    }
    duneP.append(CGPoint(x: CW, y: gy))
    sPoly(c, duneP, dune)
    sRect(c, CGRect(x: 0, y: gy - 10, width: CW, height: 12), 0, aShade(dune, 0.8))

    // The under-ground runs to the bottom of the canvas: every gap must read as a crack in soil,
    // never as a hole back out to the sky, and the ground must not float above the caption.
    sRect(c, CGRect(x: 0, y: gy - 6, width: CW, height: CH - gy + 6), 0, oRGB("#2E2416"))
    aPattern(c, CGRect(x: 0, y: gy + bandH, width: CW, height: CH - gy - bandH), .stripes,
             ink: oRGB("#000000", 0.16), scale: 1.7, phase: 0.4)
    // Cracked ground: hard-edged plates, gaps closing and colour travelling plate by plate.
    for i in 0..<6 {
        var close: CGFloat = 0
        var greened: CGFloat = 0
        for d in drops where d.gap >= 0 {
            let lf = landFrame(d)
            if d.gap == i || d.gap == i - 1 {
                let t = ease(q(f, lf, 20))
                close = max(close, t); greened = max(greened, t)
            }
        }
        let gl = i == 0 ? 0 : lerpC(30, 3, close)
        let gr = i == 5 ? 0 : lerpC(30, 3, close)
        // The ground draws in plate by plate: each one widens out of its own crack, so the frame
        // opens on gaps that are visibly wide and dark before anything lands.
        let openT = ease(q(f, 2 + i * 3, 22))
        let seam = (1 - openT) * 52
        let x0 = bounds[i] + gl / 2 + seam, x1 = bounds[i + 1] - gr / 2 - seam
        let skew: CGFloat = i % 2 == 0 ? 9 : -7
        let ry = gy
        sPoly(c, [CGPoint(x: x0, y: ry), CGPoint(x: x1, y: ry),
                  CGPoint(x: x1 + skew, y: gy + bandH), CGPoint(x: x0 + skew, y: gy + bandH)],
              mixC(tan, green, greened))
        sPoly(c, [CGPoint(x: x0, y: ry), CGPoint(x: x1, y: ry),
                  CGPoint(x: x1 + skew * 0.13, y: ry + 20), CGPoint(x: x0 + skew * 0.13, y: ry + 20)],
              mixC(aTint(tan, 0.32), aTint(green, 0.28), greened))
        if greened > 0.35 {
            pTuftC(c, CGPoint(x: (x0 + x1) / 2, y: ry + 4), 0.85 * (greened - 0.35) / 0.65,
                   aShade(green, 0.72))
        }
    }
    sRect(c, CGRect(x: 0, y: gy + bandH, width: CW, height: 15), 0, oRGB("#1B1409"))

    // The column: drop, mid-morph and coin all visible at once.
    let burst = q(f, 156, 34)
    for (k, d) in drops.enumerated() {
        guard f >= d.start else { continue }
        let lf = landFrame(d)
        var y = 300 + CGFloat(f - d.start) * d.v
        var m: CGFloat = 0
        if f < lf {
            m = min(1, max(0, (y - 880) / 128))
        } else {
            y = gy - 30
            m = 1
            if f < lf + 10 { y -= abs(wob(q(f, lf, 10), 24, 1.6)) }
        }
        // Everything that has landed launches together and unmorphs at apex.
        if f >= 156 && f >= lf {
            let t = min(1, burst)
            // Apex is capped short of the headline: the burst has to hang in clear sky.
            y = gy - 30 - (430 + sRnd(k * 17) * 190) * sin(t * .pi * 0.55) + 40 * t
            m = 1 - ease(q(f, 168, 16))
        }
        guard y > 240, y < CH else { continue }
        let x = d.x + (f >= 156 && f >= lf ? (sRnd(k * 13) - 0.5) * 90 * burst : 0)
        pDropCoinC(c, CGPoint(x: x, y: y), m, water, gold)
        // A splash tick at the moment of landing.
        if f >= lf, f < lf + 8 {
            let t = q(f, lf, 8)
            c.saveGState(); c.setAlpha(1 - t)
            c.setStrokeColor(oRGB("#FFF6EC")); c.setLineWidth(6)
            let rr = 30 + t * 70
            c.addPath(CGPath(ellipseIn: CGRect(x: d.x - rr, y: CH - gy - 6 - rr / 4,
                                               width: rr * 2, height: rr / 2), transform: nil))
            c.strokePath(); c.restoreGState()
        }
    }

    // Ollie, small at frame-right and in front of the fall, arms up for the burst.
    ollie(c, feet: CGPoint(x: 952, y: gy + 6), scale: 0.62,
          expr: f > 150 ? .delighted : .happy, pose: f > 150 ? .armsUp : .idle,
          lean: sin(CGFloat(f) * 0.14) * 0.05, blink: blinkOf(f), rim: RIM_L, canvasHeight: CH)

    headline(c, s8(r, "headline"), f: f)
    caption(c, s8(r, "line1"), f: f, at: 150)
}

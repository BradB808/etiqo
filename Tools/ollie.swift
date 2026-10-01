// Ollie, the Etiqo globe. Drawn, not licensed, and orange rather than the obvious blue so the
// mascot sits inside the app's own palette instead of looking like every other travel product.
//
// This file has no main routine. Compile it alongside a renderer:
//     swiftc -O Tools/ollie.swift Tools/makereels3.swift -o /tmp/reels3
//
// Everything is positioned against a 300pt radius body and drawn from the FEET, so one call scales
// from a favicon to a full frame without a second set of numbers.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Small drawing helpers, shared with whatever renders Ollie

public func oRGB(_ hex: String, _ a: CGFloat = 1) -> CGColor {
    var s = hex
    if s.hasPrefix("#") { s.removeFirst() }
    let v = UInt32(s, radix: 16) ?? 0
    return CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                   blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

func oEll(_ c: CGContext, _ p: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rx, y: p.y - ry, width: rx * 2, height: ry * 2),
                     transform: nil))
    c.fillPath()
}

func oCap(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor) {
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round)
    c.move(to: a); c.addLine(to: b); c.strokePath()
}

// MARK: - Palette
//
// Fixed. Ollie has to stay recognisable on a terracotta card, a green card and a near-black one,
// and a mascot that restyles itself per background is not a mascot.

public let OLLIE_LIGHT = oRGB("#F5883F")   // lit side of the sphere
public let OLLIE_DARK  = oRGB("#C0512B")   // shaded side
public let OLLIE_LAND  = oRGB("#8E3113", 0.5)  // continents, texture rather than features
public let OLLIE_LIMB  = oRGB("#8E3417")   // arms and legs
public let OLLIE_INK   = oRGB("#2A1108")
public let OLLIE_WHITE = oRGB("#FFF6EC")
public let OLLIE_GOLD  = oRGB("#F5C77A")

public enum OllieExpr {
    case neutral, happy, delighted, shocked, worried, wink, thinking, sad, cheeky
}

public enum OlliePose {
    case idle, point, armsUp, hold, shrug, wave, chin, presentLeft, presentRight
}

// MARK: - Ollie

/// Draws Ollie centred on `feet` (a point on the ground) in a y-UP context.
///
/// - `spin`   rotates the land and graticule INSIDE the sphere while the face stays put. A globe
///            that can turn is the one thing this character can do that none of the alternatives
///            could, so it is a first class parameter rather than an afterthought.
/// - `squash` is classic squash and stretch: positive widens and flattens, negative stretches.
public func ollie(_ c: CGContext, feet: CGPoint, scale: CGFloat, expr: OllieExpr = .neutral,
                  pose: OlliePose = .idle, lean: CGFloat = 0, blink: CGFloat = 0,
                  look: CGPoint = .zero, spin: CGFloat = 0, squash: CGFloat = 0,
                  limbs showLimbs: Bool = true, shadow: Bool = true,
                  rim: CGColor? = nil, rimWidth: CGFloat = 13,
                  canvasHeight H: CGFloat) {
    let R: CGFloat = 150                    // sphere radius in local units
    let cy: CGFloat = R + 46                // sphere centre above the feet

    // Shadow sits in world space so a lean never tips the ground. Off for a cutout, where there
    // is no ground for it to fall on and it renders as a grey smear on transparency.
    if shadow {
        c.saveGState()
        c.translateBy(x: feet.x, y: H - feet.y)
        c.scaleBy(x: scale, y: scale)
        oEll(c, CGPoint(x: 0, y: 6), R * 0.86 * (1 + squash * 0.5), R * 0.2, oRGB("#000000", 0.22))
        c.restoreGState()
    }

    c.saveGState()
    c.translateBy(x: feet.x, y: H - feet.y)
    c.scaleBy(x: scale, y: scale)
    c.rotate(by: lean)
    c.scaleBy(x: 1 + squash, y: 1 - squash)

    // ---- legs ----
    // A head-and-shoulders portrait wants the sphere alone; arm and leg stubs entering a circular
    // avatar mask read as handles rather than limbs.
    //
    // The optional rim is not decoration. OLLIE_LIMB is #8E3417, and on any ground within a shade
    // or two of it the arms and legs disappear completely while the face stays put — which reads
    // as a mascot drawn without limbs. A die-cut edge makes the character legible on any colour.
    if showLimbs { for dx in [CGFloat(-52), CGFloat(52)] {
        if let rim {
            oCap(c, CGPoint(x: dx, y: cy - R + 26), CGPoint(x: dx, y: 22), 24 + rimWidth, rim)
            oEll(c, CGPoint(x: dx + (dx < 0 ? -6 : 6), y: 16), 28 + rimWidth, 14 + rimWidth, rim)
        }
        oCap(c, CGPoint(x: dx, y: cy - R + 26), CGPoint(x: dx, y: 22), 24, OLLIE_LIMB)
        oEll(c, CGPoint(x: dx + (dx < 0 ? -6 : 6), y: 16), 28, 14, OLLIE_INK)
    } }

    // ---- where the hands go ----
    var handL = CGPoint(x: -R - 62, y: cy - 30)
    var handR = CGPoint(x: R + 62, y: cy - 30)
    var inFront = false
    switch pose {
    case .idle: break
    case .point:
        handR = CGPoint(x: R + 128, y: cy + 40); inFront = true
    case .armsUp:
        handL = CGPoint(x: -R - 78, y: cy + 128); handR = CGPoint(x: R + 78, y: cy + 128)
    case .hold:
        handL = CGPoint(x: -R + 40, y: cy - R - 26); handR = CGPoint(x: R - 40, y: cy - R - 26)
        inFront = true
    case .shrug:
        handL = CGPoint(x: -R - 96, y: cy + 56); handR = CGPoint(x: R + 96, y: cy + 56)
    case .wave:
        handL = CGPoint(x: -R - 66, y: cy - 30); handR = CGPoint(x: R + 96, y: cy + 118)
    case .chin:
        handL = CGPoint(x: -R - 62, y: cy - 30); handR = CGPoint(x: 44, y: cy - 96); inFront = true
    case .presentLeft:
        handL = CGPoint(x: -R - 118, y: cy + 20); inFront = true
    case .presentRight:
        handR = CGPoint(x: R + 118, y: cy + 20); inFront = true
    }

    func limbs() {
        // Rim first, as a complete second pass: stroking each piece as it is drawn would let the
        // next piece's rim cut a pale notch across the arm it overlaps.
        if let rim {
            for (i, h) in [handL, handR].enumerated() {
                let shoulder = CGPoint(x: i == 0 ? -R + 16 : R - 16, y: cy - 16)
                oCap(c, shoulder, h, 26 + rimWidth, rim)
                oEll(c, h, 32 + rimWidth, 32 + rimWidth, rim)
                if pose == .point && i == 1 {
                    oCap(c, h, CGPoint(x: h.x + 48, y: h.y + 10), 19 + rimWidth, rim)
                }
                if pose == .presentLeft && i == 0 {
                    oCap(c, h, CGPoint(x: h.x - 44, y: h.y + 18), 19 + rimWidth, rim)
                }
                if pose == .presentRight && i == 1 {
                    oCap(c, h, CGPoint(x: h.x + 44, y: h.y + 18), 19 + rimWidth, rim)
                }
            }
        }
        for (i, h) in [handL, handR].enumerated() {
            let shoulder = CGPoint(x: i == 0 ? -R + 16 : R - 16, y: cy - 16)
            oCap(c, shoulder, h, 26, OLLIE_LIMB)
            oEll(c, h, 32, 32, OLLIE_LIMB)
            // A mitten aimed vaguely is not a point, so the pointing hand gets a finger.
            if pose == .point && i == 1 {
                oCap(c, h, CGPoint(x: h.x + 48, y: h.y + 10), 19, OLLIE_LIMB)
            }
            if pose == .presentLeft && i == 0 {
                oCap(c, h, CGPoint(x: h.x - 44, y: h.y + 18), 19, OLLIE_LIMB)
            }
            if pose == .presentRight && i == 1 {
                oCap(c, h, CGPoint(x: h.x + 44, y: h.y + 18), 19, OLLIE_LIMB)
            }
        }
    }
    if showLimbs && !inFront { limbs() }

    // ---- the sphere ----
    let centre = CGPoint(x: 0, y: cy)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    if let rim { oEll(c, centre, R + rimWidth, R + rimWidth, rim) }
    c.saveGState()
    c.addPath(CGPath(ellipseIn: CGRect(x: -R, y: cy - R, width: R * 2, height: R * 2),
                     transform: nil))
    c.clip()
    if let g = CGGradient(colorsSpace: space, colors: [OLLIE_LIGHT, OLLIE_DARK] as CFArray,
                          locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: -R * 0.7, y: cy + R),
                             end: CGPoint(x: R, y: cy - R), options: [])
    }

    // Continents ride the spin, and are kept OUT of the middle band where the face lives — the
    // first version put a green blob directly behind an eye and it read as a fringe.
    // The face occupies roughly the middle 65% of the sphere, so the land is pushed out past it
    // and drawn at half alpha. Solid blobs at mid latitude sat directly above an eye and read as
    // a fringe rather than as a continent.
    let land: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (-0.72, 0.76, 58, 26), (0.28, 0.92, 70, 22), (1.15, 0.68, 48, 22),
        (-0.30, -0.82, 78, 26), (0.86, -0.94, 54, 19), (1.80, -0.70, 42, 20),
        (2.35, 0.82, 52, 24), (3.05, -0.76, 46, 22),
    ]
    for (phase, ny, rx, ry) in land {
        let a = phase + spin
        let x = sin(a) * R * 0.92
        // Anything on the far side of the sphere is hidden, which is what makes it read as a globe
        // turning rather than shapes sliding across a disc.
        guard cos(a) > -0.15 else { continue }
        let squeeze = max(0.12, cos(a))
        oEll(c, CGPoint(x: x, y: cy + ny * R * 0.78), rx * squeeze, ry, OLLIE_LAND)
    }

    // Graticule: equator plus two meridians that also ride the spin.
    c.setStrokeColor(oRGB("#FFF6EC", 0.30)); c.setLineWidth(5)
    c.move(to: CGPoint(x: -R, y: cy)); c.addLine(to: CGPoint(x: R, y: cy)); c.strokePath()
    for k in 0..<3 {
        let a = spin + CGFloat(k) * .pi * 2 / 3
        let w = abs(cos(a)) * R
        guard w > 3 else { continue }
        c.addPath(CGPath(ellipseIn: CGRect(x: -w, y: cy - R, width: w * 2, height: R * 2),
                         transform: nil))
        c.strokePath()
    }

    // Rim light, so the sphere reads round rather than flat.
    c.setStrokeColor(oRGB("#FFD9B0", 0.35)); c.setLineWidth(9)
    c.addArc(center: centre, radius: R - 5, startAngle: .pi * 0.55, endAngle: .pi * 1.15,
             clockwise: false)
    c.strokePath()
    c.restoreGState()

    // ---- face ----
    let eyeY = cy + 22
    let sep: CGFloat = 62
    let openness = max(0.06, 1 - blink)

    for (i, dx) in [-sep, sep].enumerated() {
        let closedArc = (expr == .wink && i == 1) || expr == .happy || expr == .delighted
        if closedArc {
            c.setStrokeColor(OLLIE_INK); c.setLineWidth(13); c.setLineCap(.round)
            c.addArc(center: CGPoint(x: dx, y: eyeY - 8), radius: 32,
                     startAngle: .pi * 0.15, endAngle: .pi * 0.85, clockwise: false)
            c.strokePath()
            continue
        }
        let big = expr == .shocked
        let rx: CGFloat = big ? 46 : 40
        let ry: CGFloat = (big ? 54 : 42) * openness
        oEll(c, CGPoint(x: dx, y: eyeY), rx, ry, OLLIE_WHITE)
        let p = CGPoint(x: dx + look.x * 13, y: eyeY + look.y * 13)
        let pr: CGFloat = big ? 16 : 20
        oEll(c, p, pr, pr * openness, OLLIE_INK)
        if openness > 0.5 { oEll(c, CGPoint(x: p.x + 8, y: p.y + 10), 6.5, 6.5, OLLIE_WHITE) }
    }

    // Brows carry most of the feeling. Cheeks and mouth only confirm it.
    c.setStrokeColor(OLLIE_INK); c.setLineWidth(14); c.setLineCap(.round)
    for (i, dx) in [-sep, sep].enumerated() {
        let t: CGFloat = i == 0 ? 1 : -1
        var lift: CGFloat = 64
        var tilt: CGFloat = 0
        switch expr {
        case .neutral:   break
        case .happy:     lift = 70; tilt = 7 * t
        case .delighted: lift = 78; tilt = 10 * t
        case .shocked:   lift = 92
        case .worried:   lift = 68; tilt = -17 * t
        case .wink:      lift = 70; tilt = i == 0 ? 6 : -11
        case .thinking:  lift = i == 0 ? 58 : 86; tilt = i == 0 ? -8 : 10
        case .sad:       lift = 62; tilt = -20 * t
        case .cheeky:    lift = i == 0 ? 76 : 60; tilt = 9 * t
        }
        c.move(to: CGPoint(x: dx - 26, y: eyeY + lift - tilt))
        c.addLine(to: CGPoint(x: dx + 26, y: eyeY + lift + tilt))
        c.strokePath()
    }

    let my = eyeY - 76
    c.setStrokeColor(OLLIE_INK); c.setLineWidth(13); c.setLineCap(.round)
    switch expr {
    case .neutral:
        c.move(to: CGPoint(x: -24, y: my)); c.addLine(to: CGPoint(x: 24, y: my)); c.strokePath()
    case .happy, .wink:
        c.addArc(center: CGPoint(x: 0, y: my + 14), radius: 32,
                 startAngle: .pi * 1.14, endAngle: .pi * 1.86, clockwise: false); c.strokePath()
    case .delighted:
        // An open grin, drawn as a filled arc segment so it has weight at small sizes.
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -40, y: my + 10))
        p.addQuadCurve(to: CGPoint(x: 40, y: my + 10), control: CGPoint(x: 0, y: my - 52))
        p.closeSubpath()
        c.setFillColor(OLLIE_INK); c.addPath(p); c.fillPath()
    case .shocked:
        oEll(c, CGPoint(x: 0, y: my - 6), 23, 29, OLLIE_INK)
    case .worried, .sad:
        c.addArc(center: CGPoint(x: 0, y: my - 30), radius: 32,
                 startAngle: .pi * 0.2, endAngle: .pi * 0.8, clockwise: false); c.strokePath()
    case .thinking:
        c.move(to: CGPoint(x: -22, y: my)); c.addLine(to: CGPoint(x: 14, y: my + 11)); c.strokePath()
    case .cheeky:
        c.move(to: CGPoint(x: -28, y: my + 2))
        c.addQuadCurve(to: CGPoint(x: 30, y: my + 14), control: CGPoint(x: 0, y: my - 22))
        c.strokePath()
    }

    if expr == .delighted || expr == .happy || expr == .cheeky {
        for dx in [-sep - 34, sep + 34] {
            oEll(c, CGPoint(x: dx, y: eyeY - 42), 15, 10, oRGB("#E8622F", 0.55))
        }
    }

    if showLimbs && inFront { limbs() }
    c.restoreGState()
}

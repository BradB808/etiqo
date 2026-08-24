// Ten mascot concepts for Etiqo, on one sheet, so one can be chosen before fifty reels are built
// around it. Every one is flat vector, drawn here — nothing traced, nothing licensed.
import AppKit
import CoreGraphics
import UniformTypeIdentifiers

var H: CGFloat = 1300

func rgb(_ hex: String, _ a: CGFloat = 1) -> CGColor {
    var s = hex; if s.hasPrefix("#") { s.removeFirst() }
    let v = UInt32(s, radix: 16) ?? 0
    return CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                   blue: CGFloat(v & 0xFF) / 255, alpha: a)
}
func rr(_ c: CGContext, _ r: CGRect, _ rad: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil)); c.fillPath()
}
func ell(_ c: CGContext, _ p: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rx, y: p.y - ry, width: rx * 2, height: ry * 2),
                     transform: nil)); c.fillPath()
}
func cap(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor) {
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round)
    c.move(to: a); c.addLine(to: b); c.strokePath()
}
func tri(_ c: CGContext, _ pts: [CGPoint], _ col: CGColor) {
    let p = CGMutablePath(); p.move(to: pts[0])
    for q in pts.dropFirst() { p.addLine(to: q) }
    p.closeSubpath(); c.setFillColor(col); c.addPath(p); c.fillPath()
}

let INK = rgb("#2A1B14")
let WHITE = rgb("#FBF4EA")

/// One face routine for all ten, so the set reads as one family rather than ten sketches.
/// `w` is the eye separation; everything else scales off it.
func face(_ c: CGContext, at p: CGPoint, w: CGFloat, smile: Bool = true, wide: Bool = false,
          brows: Bool = true, ink: CGColor = INK) {
    let er = w * 0.34
    for dx in [-w / 2, w / 2] {
        ell(c, CGPoint(x: p.x + dx, y: p.y), er, er * (wide ? 1.22 : 1), WHITE)
        ell(c, CGPoint(x: p.x + dx, y: p.y), er * 0.48, er * 0.48 * (wide ? 1.22 : 1), ink)
        ell(c, CGPoint(x: p.x + dx + er * 0.22, y: p.y + er * 0.26), er * 0.16, er * 0.16, WHITE)
    }
    if brows {
        c.setStrokeColor(ink); c.setLineWidth(w * 0.1); c.setLineCap(.round)
        for (i, dx) in [-w / 2, w / 2].enumerated() {
            let t: CGFloat = i == 0 ? 1 : -1
            c.move(to: CGPoint(x: p.x + dx - w * 0.24, y: p.y + er * 1.5 - w * 0.05 * t))
            c.addLine(to: CGPoint(x: p.x + dx + w * 0.24, y: p.y + er * 1.5 + w * 0.05 * t))
            c.strokePath()
        }
    }
    c.setStrokeColor(ink); c.setLineWidth(w * 0.09); c.setLineCap(.round)
    if smile {
        c.addArc(center: CGPoint(x: p.x, y: p.y - w * 0.44), radius: w * 0.3,
                 startAngle: .pi * 1.15, endAngle: .pi * 1.85, clockwise: false)
    } else {
        c.move(to: CGPoint(x: p.x - w * 0.2, y: p.y - w * 0.6))
        c.addLine(to: CGPoint(x: p.x + w * 0.2, y: p.y - w * 0.6))
    }
    c.strokePath()
}

func shadow(_ c: CGContext, _ p: CGPoint, _ rx: CGFloat) {
    ell(c, CGPoint(x: p.x, y: p.y), rx, rx * 0.24, rgb("#000000", 0.22))
}

// Each draws centred on `o`, which is the character's FEET, in y-up context coordinates.

// 1 — Pip, the passport. The app's own progression is stamps in a passport.
func mPassport(_ c: CGContext, _ o: CGPoint) {
    let bw: CGFloat = 220, bh: CGFloat = 300
    shadow(c, CGPoint(x: o.x, y: o.y - 6), 96)
    for dx in [CGFloat(-52), CGFloat(52)] {
        cap(c, CGPoint(x: o.x + dx, y: o.y + 34), CGPoint(x: o.x + dx, y: o.y + 6), 20, rgb("#8E3417"))
        ell(c, CGPoint(x: o.x + dx + (dx < 0 ? -5 : 5), y: o.y + 4), 24, 12, INK)
    }
    for s in [CGFloat(-1), CGFloat(1)] {
        cap(c, CGPoint(x: o.x + s * (bw / 2 - 6), y: o.y + 150),
            CGPoint(x: o.x + s * (bw / 2 + 46), y: o.y + 120), 22, rgb("#8E3417"))
        ell(c, CGPoint(x: o.x + s * (bw / 2 + 46), y: o.y + 120), 26, 26, rgb("#8E3417"))
    }
    rr(c, CGRect(x: o.x - bw / 2 + 12, y: o.y + 36, width: bw, height: bh - 14), 24, WHITE)
    rr(c, CGRect(x: o.x - bw / 2, y: o.y + 30, width: bw, height: bh), 26, rgb("#B4482A"))
    rr(c, CGRect(x: o.x - bw / 2, y: o.y + 30, width: 22, height: bh), 11, rgb("#8E3417"))
    let em = CGPoint(x: o.x + 6, y: o.y + 30 + bh - 52)
    c.setStrokeColor(rgb("#E8C36A")); c.setLineWidth(7)
    c.addPath(CGPath(ellipseIn: CGRect(x: em.x - 26, y: em.y - 26, width: 52, height: 52), transform: nil))
    c.strokePath()
    c.setLineWidth(5)
    c.addPath(CGPath(ellipseIn: CGRect(x: em.x - 11, y: em.y - 26, width: 22, height: 52), transform: nil))
    c.strokePath()
    c.move(to: CGPoint(x: em.x - 26, y: em.y)); c.addLine(to: CGPoint(x: em.x + 26, y: em.y)); c.strokePath()
    face(c, at: CGPoint(x: o.x + 6, y: o.y + 168), w: 96)
}

// 2 — Thump, the rubber stamp. Lands on things to approve or reject them.
func mStamp(_ c: CGContext, _ o: CGPoint) {
    shadow(c, CGPoint(x: o.x, y: o.y - 6), 108)
    rr(c, CGRect(x: o.x - 118, y: o.y + 6, width: 236, height: 66), 16, rgb("#B4482A"))
    rr(c, CGRect(x: o.x - 108, y: o.y + 60, width: 216, height: 34), 12, rgb("#8E3417"))
    rr(c, CGRect(x: o.x - 34, y: o.y + 88, width: 68, height: 74), 18, rgb("#C98A4B"))
    ell(c, CGPoint(x: o.x, y: o.y + 214), 92, 74, rgb("#7A4A24"))
    ell(c, CGPoint(x: o.x, y: o.y + 222), 84, 66, rgb("#96602F"))
    for s in [CGFloat(-1), CGFloat(1)] {
        cap(c, CGPoint(x: o.x + s * 70, y: o.y + 210), CGPoint(x: o.x + s * 136, y: o.y + 150), 20,
            rgb("#7A4A24"))
        ell(c, CGPoint(x: o.x + s * 136, y: o.y + 150), 24, 24, rgb("#7A4A24"))
    }
    face(c, at: CGPoint(x: o.x, y: o.y + 236), w: 88)
}

// 3 — Ollie, the globe. The most direct reading of "two hundred countries".
func mGlobe(_ c: CGContext, _ o: CGPoint) {
    shadow(c, CGPoint(x: o.x, y: o.y - 6), 100)
    for dx in [CGFloat(-46), CGFloat(46)] {
        cap(c, CGPoint(x: o.x + dx, y: o.y + 40), CGPoint(x: o.x + dx, y: o.y + 8), 20, rgb("#1F5F4F"))
        ell(c, CGPoint(x: o.x + dx + (dx < 0 ? -5 : 5), y: o.y + 6), 24, 12, INK)
    }
    for s in [CGFloat(-1), CGFloat(1)] {
        cap(c, CGPoint(x: o.x + s * 110, y: o.y + 160), CGPoint(x: o.x + s * 168, y: o.y + 122), 20,
            rgb("#1F5F4F"))
        ell(c, CGPoint(x: o.x + s * 168, y: o.y + 122), 25, 25, rgb("#1F5F4F"))
    }
    ell(c, CGPoint(x: o.x, y: o.y + 176), 136, 136, rgb("#2F6EA8"))
    // Continents as soft blobs; recognisable geography at this size is a trap.
    ell(c, CGPoint(x: o.x - 62, y: o.y + 236), 46, 30, rgb("#3FA46B"))
    ell(c, CGPoint(x: o.x + 58, y: o.y + 214), 52, 38, rgb("#3FA46B"))
    ell(c, CGPoint(x: o.x - 36, y: o.y + 108), 40, 24, rgb("#3FA46B"))
    c.setStrokeColor(rgb("#FBF4EA", 0.5)); c.setLineWidth(5)
    c.addPath(CGPath(ellipseIn: CGRect(x: o.x - 60, y: o.y + 40, width: 120, height: 272), transform: nil))
    c.strokePath()
    face(c, at: CGPoint(x: o.x, y: o.y + 186), w: 96)
}

// 4 — Kit, the paper crane. Origami, and the only angular silhouette in the set.
func mCrane(_ c: CGContext, _ o: CGPoint) {
    shadow(c, CGPoint(x: o.x, y: o.y - 6), 108)
    tri(c, [CGPoint(x: o.x - 150, y: o.y + 176), CGPoint(x: o.x - 10, y: o.y + 96),
            CGPoint(x: o.x - 20, y: o.y + 250)], rgb("#E8DCC8"))
    tri(c, [CGPoint(x: o.x + 158, y: o.y + 196), CGPoint(x: o.x + 6, y: o.y + 92),
            CGPoint(x: o.x + 26, y: o.y + 258)], rgb("#FBF4EA"))
    tri(c, [CGPoint(x: o.x - 34, y: o.y + 116), CGPoint(x: o.x + 44, y: o.y + 116),
            CGPoint(x: o.x + 4, y: o.y + 8)], rgb("#D9CBB4"))
    ell(c, CGPoint(x: o.x + 6, y: o.y + 170), 74, 66, rgb("#FBF4EA"))
    tri(c, [CGPoint(x: o.x + 30, y: o.y + 244), CGPoint(x: o.x + 74, y: o.y + 232),
            CGPoint(x: o.x + 30, y: o.y + 206)], rgb("#E8DCC8"))
    cap(c, CGPoint(x: o.x + 8, y: o.y + 224), CGPoint(x: o.x + 22, y: o.y + 286), 30, rgb("#FBF4EA"))
    ell(c, CGPoint(x: o.x + 24, y: o.y + 296), 34, 30, rgb("#FBF4EA"))
    tri(c, [CGPoint(x: o.x + 50, y: o.y + 300), CGPoint(x: o.x + 96, y: o.y + 290),
            CGPoint(x: o.x + 52, y: o.y + 280)], rgb("#C0512B"))
    face(c, at: CGPoint(x: o.x + 20, y: o.y + 300), w: 40)
    ell(c, CGPoint(x: o.x + 6, y: o.y + 162), 26, 26, rgb("#C0512B", 0.9))
}

// 5 — Chai, the cup. Hospitality is the one ritual every culture in the app shares.
func mCup(_ c: CGContext, _ o: CGPoint) {
    shadow(c, CGPoint(x: o.x, y: o.y - 4), 118)
    c.setStrokeColor(rgb("#FBF4EA", 0.55)); c.setLineWidth(11); c.setLineCap(.round)
    for (i, dx) in [CGFloat(-44), CGFloat(4), CGFloat(52)].enumerated() {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: o.x + dx, y: o.y + 268))
        p.addCurve(to: CGPoint(x: o.x + dx, y: o.y + 356 + CGFloat(i) * 10),
                   control1: CGPoint(x: o.x + dx + 34, y: o.y + 300),
                   control2: CGPoint(x: o.x + dx - 34, y: o.y + 322))
        c.addPath(p); c.strokePath()
    }
    rr(c, CGRect(x: o.x - 132, y: o.y + 6, width: 264, height: 30), 15, rgb("#E4D9C6"))
    c.setStrokeColor(rgb("#E4D9C6")); c.setLineWidth(26); c.setLineCap(.round)
    c.addArc(center: CGPoint(x: o.x + 118, y: o.y + 150), radius: 54,
             startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
    c.strokePath()
    let cup = CGMutablePath()
    cup.move(to: CGPoint(x: o.x - 104, y: o.y + 250))
    cup.addLine(to: CGPoint(x: o.x + 104, y: o.y + 250))
    cup.addCurve(to: CGPoint(x: o.x - 104, y: o.y + 250),
                 control1: CGPoint(x: o.x + 86, y: o.y + 6),
                 control2: CGPoint(x: o.x - 86, y: o.y + 6))
    c.setFillColor(rgb("#FBF4EA")); c.addPath(cup); c.fillPath()
    ell(c, CGPoint(x: o.x, y: o.y + 250), 104, 26, rgb("#C0512B"))
    rr(c, CGRect(x: o.x - 96, y: o.y + 190, width: 192, height: 16), 8, rgb("#C0512B", 0.85))
    for s in [CGFloat(-1), CGFloat(1)] {
        cap(c, CGPoint(x: o.x + s * 86, y: o.y + 132), CGPoint(x: o.x + s * 140, y: o.y + 98), 18,
            rgb("#E4D9C6"))
        ell(c, CGPoint(x: o.x + s * 140, y: o.y + 98), 22, 22, rgb("#E4D9C6"))
    }
    face(c, at: CGPoint(x: o.x, y: o.y + 140), w: 88)
}

// 6 — Blip, the speech bubble. A language app whose mascot can literally hold the phrase.
func mBubble(_ c: CGContext, _ o: CGPoint) {
    shadow(c, CGPoint(x: o.x, y: o.y - 6), 100)
    for dx in [CGFloat(-48), CGFloat(48)] {
        cap(c, CGPoint(x: o.x + dx, y: o.y + 50), CGPoint(x: o.x + dx, y: o.y + 8), 20, rgb("#B4482A"))
        ell(c, CGPoint(x: o.x + dx + (dx < 0 ? -5 : 5), y: o.y + 6), 24, 12, INK)
    }
    for s in [CGFloat(-1), CGFloat(1)] {
        cap(c, CGPoint(x: o.x + s * 120, y: o.y + 190), CGPoint(x: o.x + s * 178, y: o.y + 150), 20,
            rgb("#B4482A"))
        ell(c, CGPoint(x: o.x + s * 178, y: o.y + 150), 25, 25, rgb("#B4482A"))
    }
    rr(c, CGRect(x: o.x - 148, y: o.y + 86, width: 296, height: 216), 62, rgb("#FBF4EA"))
    tri(c, [CGPoint(x: o.x - 72, y: o.y + 96), CGPoint(x: o.x - 6, y: o.y + 96),
            CGPoint(x: o.x - 78, y: o.y + 24)], rgb("#FBF4EA"))
    face(c, at: CGPoint(x: o.x, y: o.y + 206), w: 104)
    for (i, dx) in [CGFloat(-30), CGFloat(0), CGFloat(30)].enumerated() {
        ell(c, CGPoint(x: o.x + dx, y: o.y + 124), 9, 9, rgb("#C0512B", 0.35 + CGFloat(i) * 0.2))
    }
}

// 7 — Trunk, the suitcase. Carries things, and collects stickers the way the app collects stamps.
func mCase(_ c: CGContext, _ o: CGPoint) {
    shadow(c, CGPoint(x: o.x, y: o.y - 4), 128)
    for dx in [CGFloat(-84), CGFloat(84)] {
        ell(c, CGPoint(x: o.x + dx, y: o.y + 18), 24, 22, INK)
        ell(c, CGPoint(x: o.x + dx, y: o.y + 18), 9, 9, rgb("#8E8378"))
    }
    c.setStrokeColor(rgb("#7A4A24")); c.setLineWidth(18); c.setLineCap(.round)
    c.addArc(center: CGPoint(x: o.x, y: o.y + 268), radius: 52,
             startAngle: 0, endAngle: .pi, clockwise: false)
    c.strokePath()
    for s in [CGFloat(-1), CGFloat(1)] {
        cap(c, CGPoint(x: o.x + s * 140, y: o.y + 150), CGPoint(x: o.x + s * 196, y: o.y + 112), 20,
            rgb("#7A4A24"))
        ell(c, CGPoint(x: o.x + s * 196, y: o.y + 112), 24, 24, rgb("#7A4A24"))
    }
    rr(c, CGRect(x: o.x - 152, y: o.y + 34, width: 304, height: 236), 34, rgb("#9C5A2E"))
    rr(c, CGRect(x: o.x - 152, y: o.y + 132, width: 304, height: 22), 11, rgb("#7A4A24"))
    for dx in [CGFloat(-92), CGFloat(92)] {
        rr(c, CGRect(x: o.x + dx - 18, y: o.y + 126, width: 36, height: 34), 8, rgb("#E8C36A"))
    }
    ell(c, CGPoint(x: o.x + 104, y: o.y + 216), 26, 26, rgb("#E8C36A", 0.85))
    rr(c, CGRect(x: o.x - 138, y: o.y + 60, width: 54, height: 40), 10, rgb("#3FA46B", 0.8))
    face(c, at: CGPoint(x: o.x - 4, y: o.y + 200), w: 96)
}

// 8 — Glow, the paper lantern. Warm, and unmistakably about being somewhere else.
func mLantern(_ c: CGContext, _ o: CGPoint) {
    shadow(c, CGPoint(x: o.x, y: o.y - 6), 96)
    cap(c, CGPoint(x: o.x, y: o.y + 46), CGPoint(x: o.x, y: o.y + 8), 10, rgb("#C0512B"))
    for dx in [CGFloat(-22), CGFloat(0), CGFloat(22)] {
        cap(c, CGPoint(x: o.x + dx, y: o.y + 40), CGPoint(x: o.x + dx * 1.5, y: o.y + 4), 9,
            rgb("#E8C36A"))
    }
    for s in [CGFloat(-1), CGFloat(1)] {
        cap(c, CGPoint(x: o.x + s * 116, y: o.y + 176), CGPoint(x: o.x + s * 172, y: o.y + 138), 20,
            rgb("#C0512B"))
        ell(c, CGPoint(x: o.x + s * 172, y: o.y + 138), 24, 24, rgb("#C0512B"))
    }
    ell(c, CGPoint(x: o.x, y: o.y + 190), 132, 148, rgb("#E8622F"))
    c.setStrokeColor(rgb("#B4482A", 0.55)); c.setLineWidth(6)
    for dy in [CGFloat(-96), CGFloat(-48), CGFloat(0), CGFloat(48), CGFloat(96)] {
        let w = sqrt(max(0, 1 - pow(dy / 148, 2))) * 132
        c.move(to: CGPoint(x: o.x - w, y: o.y + 190 + dy))
        c.addLine(to: CGPoint(x: o.x + w, y: o.y + 190 + dy)); c.strokePath()
    }
    rr(c, CGRect(x: o.x - 52, y: o.y + 324, width: 104, height: 26), 12, rgb("#8E3417"))
    rr(c, CGRect(x: o.x - 52, y: o.y + 30, width: 104, height: 26), 12, rgb("#8E3417"))
    face(c, at: CGPoint(x: o.x, y: o.y + 200), w: 98, ink: rgb("#3A1408"))
}

// 9 — Spot, the map pin. Reads as "a place" at any size, including a favicon.
func mPin(_ c: CGContext, _ o: CGPoint) {
    shadow(c, CGPoint(x: o.x, y: o.y - 4), 74)
    for s in [CGFloat(-1), CGFloat(1)] {
        cap(c, CGPoint(x: o.x + s * 112, y: o.y + 214), CGPoint(x: o.x + s * 170, y: o.y + 176), 20,
            rgb("#8E3417"))
        ell(c, CGPoint(x: o.x + s * 170, y: o.y + 176), 24, 24, rgb("#8E3417"))
    }
    let p = CGMutablePath()
    p.move(to: CGPoint(x: o.x, y: o.y + 6))
    p.addCurve(to: CGPoint(x: o.x - 130, y: o.y + 230),
               control1: CGPoint(x: o.x - 62, y: o.y + 96), control2: CGPoint(x: o.x - 130, y: o.y + 150))
    p.addArc(center: CGPoint(x: o.x, y: o.y + 230), radius: 130,
             startAngle: .pi, endAngle: 0, clockwise: true)
    p.addCurve(to: CGPoint(x: o.x, y: o.y + 6),
               control1: CGPoint(x: o.x + 130, y: o.y + 150), control2: CGPoint(x: o.x + 62, y: o.y + 96))
    p.closeSubpath()
    c.setFillColor(rgb("#C0512B")); c.addPath(p); c.fillPath()
    ell(c, CGPoint(x: o.x, y: o.y + 236), 92, 92, rgb("#FBF4EA"))
    face(c, at: CGPoint(x: o.x, y: o.y + 250), w: 86)
}

// 10 — True, the compass. The needle can point at whatever the frame needs it to.
func mCompass(_ c: CGContext, _ o: CGPoint) {
    shadow(c, CGPoint(x: o.x, y: o.y - 6), 104)
    for dx in [CGFloat(-48), CGFloat(48)] {
        cap(c, CGPoint(x: o.x + dx, y: o.y + 44), CGPoint(x: o.x + dx, y: o.y + 8), 20, rgb("#8E6A22"))
        ell(c, CGPoint(x: o.x + dx + (dx < 0 ? -5 : 5), y: o.y + 6), 24, 12, INK)
    }
    for s in [CGFloat(-1), CGFloat(1)] {
        cap(c, CGPoint(x: o.x + s * 116, y: o.y + 170), CGPoint(x: o.x + s * 172, y: o.y + 132), 20,
            rgb("#8E6A22"))
        ell(c, CGPoint(x: o.x + s * 172, y: o.y + 132), 24, 24, rgb("#8E6A22"))
    }
    ell(c, CGPoint(x: o.x, y: o.y + 182), 140, 140, rgb("#C9A227"))
    ell(c, CGPoint(x: o.x, y: o.y + 182), 118, 118, rgb("#E8C36A"))
    ell(c, CGPoint(x: o.x, y: o.y + 182), 104, 104, rgb("#FBF4EA"))
    c.setStrokeColor(rgb("#C9A227")); c.setLineWidth(6); c.setLineCap(.round)
    for i in 0..<12 {
        let a = CGFloat(i) / 12 * .pi * 2
        c.move(to: CGPoint(x: o.x + cos(a) * 112, y: o.y + 182 + sin(a) * 112))
        c.addLine(to: CGPoint(x: o.x + cos(a) * 128, y: o.y + 182 + sin(a) * 128)); c.strokePath()
    }
    tri(c, [CGPoint(x: o.x - 20, y: o.y + 182), CGPoint(x: o.x + 20, y: o.y + 182),
            CGPoint(x: o.x + 46, y: o.y + 296)], rgb("#C0512B"))
    tri(c, [CGPoint(x: o.x - 20, y: o.y + 182), CGPoint(x: o.x + 20, y: o.y + 182),
            CGPoint(x: o.x - 46, y: o.y + 68)], rgb("#8E8378"))
    face(c, at: CGPoint(x: o.x, y: o.y + 176), w: 84)
    ell(c, CGPoint(x: o.x, y: o.y + 182), 13, 13, rgb("#C9A227"))
}

// ---- sheet ----
let cards: [(String, String, String, (CGContext, CGPoint) -> Void)] = [
    ("01", "PIP",   "the passport",      mPassport),
    ("02", "THUMP", "the stamp",         mStamp),
    ("03", "OLLIE", "the globe",         mGlobe),
    ("04", "KIT",   "the paper crane",   mCrane),
    ("05", "CHAI",  "the cup",           mCup),
    ("06", "BLIP",  "the speech bubble", mBubble),
    ("07", "TRUNK", "the suitcase",      mCase),
    ("08", "GLOW",  "the lantern",       mLantern),
    ("09", "SPOT",  "the map pin",       mPin),
    ("10", "TRUE",  "the compass",       mCompass),
]
let grounds = ["#1F5F4F", "#2A211C", "#7A3350", "#2F4A6B", "#8E3417",
               "#123A30", "#4E1E33", "#1A2B41", "#B07013", "#14120F"]

let cw = 420, ch = 640, cols = 5, pad = 40, gap = 22
let SW = pad * 2 + cols * cw + (cols - 1) * gap
let SH = pad * 2 + 2 * ch + gap
H = CGFloat(SH)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: SW, height: SH, bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.setFillColor(rgb("#0E0B09")); ctx.fill(CGRect(x: 0, y: 0, width: SW, height: SH))

func label(_ s: String, _ f: NSFont.Weight, _ size: CGFloat, _ col: CGColor,
           centreX: CGFloat, baselineY: CGFloat, tracking: CGFloat) {
    let base = NSFont.systemFont(ofSize: size, weight: f)
    let fnt = base.fontDescriptor.withDesign(.rounded)
        .map { CTFontCreateWithFontDescriptor($0 as CTFontDescriptor, size, nil) } ?? base as CTFont
    let a = NSAttributedString(string: s, attributes: [.font: fnt, .foregroundColor: col,
                                                       .kern: tracking])
    let line = CTLineCreateWithAttributedString(a)
    let b = CTLineGetBoundsWithOptions(line, [])
    ctx.textPosition = CGPoint(x: centreX - b.width / 2, y: baselineY)
    CTLineDraw(line, ctx)
}

for (i, card) in cards.enumerated() {
    let col = i % cols, row = i / cols
    let x = CGFloat(pad + col * (cw + gap))
    let yTop = CGFloat(pad + row * (ch + gap))
    let box = CGRect(x: x, y: CGFloat(SH) - yTop - CGFloat(ch), width: CGFloat(cw), height: CGFloat(ch))
    rr(ctx, box, 28, rgb(grounds[i]))
    card.3(ctx, CGPoint(x: box.midX, y: box.minY + 150))
    label(card.0, .bold, 26, rgb("#FFFFFF", 0.45), centreX: box.midX, baselineY: box.minY + 92,
          tracking: 4)
    label(card.1, .heavy, 46, rgb("#FFFFFF", 0.97), centreX: box.midX, baselineY: box.minY + 46,
          tracking: 2)
    label(card.2, .medium, 26, rgb("#FFFFFF", 0.6), centreX: box.midX, baselineY: box.minY + 12,
          tracking: 0.5)
}

let out = URL(fileURLWithPath: "/private/tmp/claude-501/-Users-bradb-Coding/04214f2e-61f2-4d94-be40-48d2a34f577d/scratchpad/pip/mascots.png")
if let img = ctx.makeImage(),
   let d = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) {
    CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d)
    print("wrote \(out.path)  \(SW)x\(SH)")
}

// A small cast of people for the Etiqo reels, and the oversized hands used for gesture posts.
//
// No main routine. Compile alongside a renderer.
//
// The earlier sets animated elements: a card slides in, a number counts, a mascot bobs. That reads
// as a coded animation because it IS one. What it was missing is people doing things to each other
// — a bow met with a bow, a bowl handed across with the wrong hand, a vendor and a customer. This
// file is the cast that makes those frames possible, drawn flat so it matches Ollie.

import AppKit
import CoreGraphics

// MARK: - Palette sets, so a crowd is never two of the same person

public let SKINS = ["#F2C9A0", "#E0A878", "#C98A5E", "#A2683F", "#6E4526"]
public let HAIRS = ["#2A1B14", "#4A2C1A", "#7A4A24", "#1B1B20", "#8E6A3A", "#B8B0A6"]
public let SHIRTS = ["#C0512B", "#1F5F4F", "#2F4A6B", "#7A3350", "#B07013", "#3E4A57", "#8E3417"]

public enum Pose {
    case idle, bow, wave, offerRight, offerLeft, palmsTogether, recoil, point, armsUp, handsHips
}

public enum Hair { case short, bun, long, curly, bald, cap }

/// One person, standing on `feet`, in a y-UP context. `h` is the canvas height.
///
/// Everything is proportioned off `unit`, which is roughly the head radius, so a figure scales
/// from a background extra to a close-up without a second set of numbers.
public func person(_ c: CGContext, feet: CGPoint, scale: CGFloat, skin: String, hair: Hair,
                   hairColour: String, shirt: String, pose: Pose = .idle, flip: Bool = false,
                   lean: CGFloat = 0, blink: CGFloat = 0, mouthOpen: Bool = false,
                   brow: CGFloat = 0, canvasHeight h: CGFloat) {
    let u: CGFloat = 60
    let skinC = oRGB(skin), hairC = oRGB(hairColour), shirtC = oRGB(shirt)
    let dark = oRGB("#2A1B14")

    c.saveGState()
    c.translateBy(x: feet.x, y: h - feet.y)
    c.scaleBy(x: scale * (flip ? -1 : 1), y: scale)
    c.rotate(by: lean)

    let hipY = u * 3.1
    let shoulderY = u * 5.6
    let headY = u * 6.9

    // Legs and shoes.
    for dx in [-u * 0.52, u * 0.52] {
        oCap(c, CGPoint(x: dx, y: hipY), CGPoint(x: dx, y: u * 0.30), u * 0.44, oRGB("#3A3730"))
        oEll(c, CGPoint(x: dx + (dx < 0 ? -u * 0.1 : u * 0.1), y: u * 0.18), u * 0.42, u * 0.2, dark)
    }

    // Torso: a soft trapezoid rather than a rectangle, which is the whole difference between a
    // person and a filing cabinet.
    let torso = CGMutablePath()
    torso.move(to: CGPoint(x: -u * 0.86, y: shoulderY))
    torso.addLine(to: CGPoint(x: u * 0.86, y: shoulderY))
    torso.addQuadCurve(to: CGPoint(x: u * 0.72, y: hipY - u * 0.2),
                       control: CGPoint(x: u * 1.02, y: hipY + u * 0.8))
    torso.addLine(to: CGPoint(x: -u * 0.72, y: hipY - u * 0.2))
    torso.addQuadCurve(to: CGPoint(x: -u * 0.86, y: shoulderY),
                       control: CGPoint(x: -u * 1.02, y: hipY + u * 0.8))
    torso.closeSubpath()
    c.setFillColor(shirtC); c.addPath(torso); c.fillPath()

    // Arms. The pose only decides where the hands are; the capsule does the rest.
    var hl = CGPoint(x: -u * 1.15, y: hipY + u * 0.5)
    var hr = CGPoint(x: u * 1.15, y: hipY + u * 0.5)
    switch pose {
    case .idle, .bow: break
    case .wave:            hr = CGPoint(x: u * 1.5, y: headY + u * 0.6)
    case .offerRight:      hr = CGPoint(x: u * 1.85, y: shoulderY - u * 0.35)
    case .offerLeft:       hl = CGPoint(x: -u * 1.85, y: shoulderY - u * 0.35)
    case .palmsTogether:   hl = CGPoint(x: -u * 0.16, y: shoulderY + u * 0.1)
                           hr = CGPoint(x: u * 0.16, y: shoulderY + u * 0.1)
    case .recoil:          hl = CGPoint(x: -u * 1.5, y: shoulderY + u * 0.3)
                           hr = CGPoint(x: u * 1.5, y: shoulderY + u * 0.3)
    case .point:           hr = CGPoint(x: u * 2.0, y: shoulderY - u * 0.1)
    case .armsUp:          hl = CGPoint(x: -u * 1.4, y: headY + u * 0.9)
                           hr = CGPoint(x: u * 1.4, y: headY + u * 0.9)
    case .handsHips:       hl = CGPoint(x: -u * 1.05, y: hipY + u * 0.7)
                           hr = CGPoint(x: u * 1.05, y: hipY + u * 0.7)
    }
    for (i, hp) in [hl, hr].enumerated() {
        let sh = CGPoint(x: i == 0 ? -u * 0.78 : u * 0.78, y: shoulderY - u * 0.2)
        oCap(c, sh, hp, u * 0.36, shirtC)
        oEll(c, hp, u * 0.3, u * 0.3, skinC)
    }

    // Neck and head. The bow is a rotation about the neck, so the body stays put.
    c.saveGState()
    if pose == .bow {
        // Pivot at the base of the neck, not the shoulder line, and a shallower angle — a deep
        // rotation about the shoulders swings the head clear of the body and reads as decapitation.
        c.translateBy(x: 0, y: shoulderY - u * 0.3); c.rotate(by: -0.3)
        c.translateBy(x: 0, y: -(shoulderY - u * 0.3))
    }
    oCap(c, CGPoint(x: 0, y: shoulderY - u * 0.1), CGPoint(x: 0, y: shoulderY + u * 0.45),
         u * 0.42, skinC)
    oEll(c, CGPoint(x: 0, y: headY), u * 0.95, u * 1.02, skinC)

    // Hair, drawn as a cap over the skull with a silhouette that differs per style.
    switch hair {
    case .bald: break
    case .short:
        c.saveGState()
        c.addPath(CGPath(ellipseIn: CGRect(x: -u * 0.95, y: headY - u * 1.02, width: u * 1.9,
                                           height: u * 2.04), transform: nil))
        c.clip()
        oEll(c, CGPoint(x: 0, y: headY + u * 0.42), u * 0.97, u * 0.78, hairC)
        c.restoreGState()
    case .cap:
        c.saveGState()
        c.addPath(CGPath(ellipseIn: CGRect(x: -u * 0.95, y: headY - u * 1.02, width: u * 1.9,
                                           height: u * 2.04), transform: nil))
        c.clip()
        oEll(c, CGPoint(x: 0, y: headY + u * 0.5), u * 0.99, u * 0.7, hairC)
        c.restoreGState()
        oEll(c, CGPoint(x: u * 0.5, y: headY + u * 0.26), u * 0.72, u * 0.16, hairC)
    case .bun:
        c.saveGState()
        c.addPath(CGPath(ellipseIn: CGRect(x: -u * 0.95, y: headY - u * 1.02, width: u * 1.9,
                                           height: u * 2.04), transform: nil))
        c.clip()
        oEll(c, CGPoint(x: 0, y: headY + u * 0.46), u * 0.97, u * 0.74, hairC)
        c.restoreGState()
        oEll(c, CGPoint(x: 0, y: headY + u * 1.18), u * 0.44, u * 0.4, hairC)
    case .long:
        oEll(c, CGPoint(x: 0, y: headY - u * 0.1), u * 1.12, u * 1.28, hairC)
        oEll(c, CGPoint(x: 0, y: headY + u * 0.06), u * 0.86, u * 0.92, skinC)
        c.saveGState()
        c.addPath(CGPath(ellipseIn: CGRect(x: -u * 0.95, y: headY - u * 1.02, width: u * 1.9,
                                           height: u * 2.04), transform: nil))
        c.clip()
        oEll(c, CGPoint(x: 0, y: headY + u * 0.62), u * 0.99, u * 0.62, hairC)
        c.restoreGState()
    case .curly:
        for a in stride(from: CGFloat(0.15), through: 2.99, by: 0.42) {
            oEll(c, CGPoint(x: cos(a) * u * 0.86, y: headY + u * 0.3 + sin(a) * u * 0.78),
                 u * 0.36, u * 0.34, hairC)
        }
        c.saveGState()
        c.addPath(CGPath(ellipseIn: CGRect(x: -u * 0.95, y: headY - u * 1.02, width: u * 1.9,
                                           height: u * 2.04), transform: nil))
        c.clip()
        oEll(c, CGPoint(x: 0, y: headY + u * 0.6), u * 0.99, u * 0.62, hairC)
        c.restoreGState()
    }

    // Face. Small and simple: at reel size, two dots and a brow carry everything.
    let open = max(0.1, 1 - blink)
    for dx in [-u * 0.32, u * 0.32] {
        oEll(c, CGPoint(x: dx, y: headY + u * 0.04), u * 0.115, u * 0.135 * open, dark)
    }
    if abs(brow) > 0.01 {
        c.setStrokeColor(dark); c.setLineWidth(u * 0.09); c.setLineCap(.round)
        for (i, dx) in [-u * 0.32, u * 0.32].enumerated() {
            let t: CGFloat = i == 0 ? 1 : -1
            c.move(to: CGPoint(x: dx - u * 0.2, y: headY + u * 0.36 - brow * u * 0.14 * t))
            c.addLine(to: CGPoint(x: dx + u * 0.2, y: headY + u * 0.36 + brow * u * 0.14 * t))
            c.strokePath()
        }
    }
    c.setStrokeColor(dark); c.setLineWidth(u * 0.09); c.setLineCap(.round)
    if mouthOpen {
        oEll(c, CGPoint(x: 0, y: headY - u * 0.38), u * 0.17, u * 0.21, dark)
    } else {
        c.addArc(center: CGPoint(x: 0, y: headY - u * 0.24), radius: u * 0.26,
                 startAngle: .pi * 1.18, endAngle: .pi * 1.82, clockwise: false)
        c.strokePath()
    }
    c.restoreGState()
    c.restoreGState()
}

// Oversized hands were prototyped here and removed. Two reasons, both fatal: `oRGB` takes six
// hex digits, so the "#00000018" used for fingertip shading parsed as dark blue and drew navy dots
// on every finger; and more seriously, the pointing shape read as an obscene gesture at frame size.
// A hand that reads wrong in marketing art is far worse than no hand, so gesture posts use the
// flags and the character instead.

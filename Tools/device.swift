// device: the phone mockup and the App Store badge, shared by every set that advertises the app.
//
// No main routine. Compile alongside a renderer.
//
// Lifted verbatim out of Tools/reels5/main.swift, which shipped twenty-one reels with it, rather
// than rewritten — the staging is settled and a second implementation would drift from the first.
// The one change is that these are public so a second renderer can link them.
//
// The Apple badge is Apple's own SVG used unaltered and scaled proportionally, which is the only
// thing their Identity Guidelines permit. Never redraw or restyle it.

import AppKit
import CoreGraphics
import ImageIO

public func loadImg(_ p: String) -> CGImage? {
    let u = URL(fileURLWithPath: p)
    if p.lowercased().hasSuffix(".svg") {
        guard let ns = NSImage(contentsOf: u) else { return nil }
        var rr = CGRect(x: 0, y: 0, width: ns.size.width * 10, height: ns.size.height * 10)
        return ns.cgImage(forProposedRect: &rr, context: nil, hints: nil)
    }
    guard let s = CGImageSourceCreateWithURL(u as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(s, 0, nil)
}

/// One device, staged. `turn` fakes depth by squashing the width and adding a visible side edge,
/// which sells a turned phone far better than rotation alone.
public func device(_ c: CGContext, _ shot: CGImage?, centre: CGPoint, width: CGFloat, rotation: CGFloat = 0,
            turn: CGFloat = 0, alpha: CGFloat = 1, cropTop: CGFloat = 0) {
    guard alpha > 0.01, let shot else { return }
    let bez: CGFloat = width * 0.031
    let sw = width - bez * 2
    let full = sw * CGFloat(shot.height) / CGFloat(shot.width)
    let sh = full * (1 - cropTop)
    let dh = sh + bez * 2
    let squash = 1 - abs(turn) * 0.26

    c.saveGState()
    c.setAlpha(alpha)
    c.translateBy(x: centre.x, y: CH - centre.y)
    c.rotate(by: rotation)
    c.scaleBy(x: squash, y: 1)

    // Side edge, on whichever side is turning away.
    if abs(turn) > 0.02 {
        let side = turn > 0 ? -1.0 : 1.0
        c.setFillColor(oRGB("#241E19"))
        c.addPath(CGPath(roundedRect: CGRect(x: CGFloat(side) * (width / 2 - 26) - 22,
                                             y: -dh / 2 + 14, width: 44, height: dh - 28),
                         cornerWidth: 20, cornerHeight: 20, transform: nil))
        c.fillPath()
    }

    c.setShadow(offset: CGSize(width: 0, height: -22), blur: 54,
                color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.52))
    c.setFillColor(oRGB("#3A322C"))
    c.addPath(CGPath(roundedRect: CGRect(x: -width / 2, y: -dh / 2, width: width, height: dh),
                     cornerWidth: width * 0.125, cornerHeight: width * 0.125, transform: nil))
    c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)

    c.saveGState()
    c.addPath(CGPath(roundedRect: CGRect(x: -sw / 2, y: -dh / 2 + bez, width: sw, height: sh),
                     cornerWidth: width * 0.10, cornerHeight: width * 0.10, transform: nil))
    c.clip()
    // Anchored to the TOP of the screenshot, so a crop trims the bottom rather than the status bar.
    c.draw(shot, in: CGRect(x: -sw / 2, y: -dh / 2 + bez - (full - sh), width: sw, height: full))
    c.restoreGState()

    // A soft screen sheen, so the glass reads as glass.
    c.saveGState()
    c.addPath(CGPath(roundedRect: CGRect(x: -sw / 2, y: -dh / 2 + bez, width: sw, height: sh),
                     cornerWidth: width * 0.10, cornerHeight: width * 0.10, transform: nil))
    c.clip()
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp,
                          colors: [oRGB("#FFFFFF", 0.16), oRGB("#FFFFFF", 0)] as CFArray,
                          locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: -sw / 2, y: dh / 2),
                             end: CGPoint(x: sw / 4, y: -dh / 2), options: [])
    }
    c.restoreGState()
    c.restoreGState()
}

/// The same device, but the SCREEN cycles through several captures.
///
/// Drawn as its own function rather than by threading options through `device` — the other twenty
/// reels are settled and there is no reason to put a second code path inside the thing they all
/// depend on.
public func deviceCycling(_ c: CGContext, _ shots: [CGImage], at t: CGFloat, hold: CGFloat,
                   centre: CGPoint, width: CGFloat, rotation: CGFloat, alpha: CGFloat) {
    guard alpha > 0.01, !shots.isEmpty else { return }
    let bez = width * 0.031
    let sw = width - bez * 2
    let sh = sw * CGFloat(shots[0].height) / CGFloat(shots[0].width)
    let dh = sh + bez * 2

    // Which two screens, and how far between them. The fade occupies the last 12% of each hold so
    // the screen sits still long enough to actually be read.
    let slot = t / hold
    let idx = Int(floor(slot)) % shots.count
    let nxt = (idx + 1) % shots.count
    let frac = slot - floor(slot)
    let blend = frac > 0.88 ? (frac - 0.88) / 0.12 : 0

    c.saveGState()
    c.setAlpha(alpha)
    c.translateBy(x: centre.x, y: CH - centre.y)
    c.rotate(by: rotation)

    c.setShadow(offset: CGSize(width: 0, height: -22), blur: 54,
                color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.52))
    c.setFillColor(oRGB("#3A322C"))
    c.addPath(CGPath(roundedRect: CGRect(x: -width / 2, y: -dh / 2, width: width, height: dh),
                     cornerWidth: width * 0.125, cornerHeight: width * 0.125, transform: nil))
    c.fillPath()
    c.setShadow(offset: .zero, blur: 0, color: nil)

    let screen = CGRect(x: -sw / 2, y: -dh / 2 + bez, width: sw, height: sh)
    let clip = CGPath(roundedRect: screen, cornerWidth: width * 0.10, cornerHeight: width * 0.10,
                      transform: nil)
    c.saveGState(); c.addPath(clip); c.clip()
    c.draw(shots[idx], in: screen)
    if blend > 0.001 {
        c.saveGState(); c.setAlpha(alpha * blend)
        c.draw(shots[nxt], in: screen)
        c.restoreGState()
    }
    c.restoreGState()

    c.saveGState(); c.addPath(clip); c.clip()
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp,
                          colors: [oRGB("#FFFFFF", 0.16), oRGB("#FFFFFF", 0)] as CFArray,
                          locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: -sw / 2, y: dh / 2),
                             end: CGPoint(x: sw / 4, y: -dh / 2), options: [])
    }
    c.restoreGState()
    c.restoreGState()
}

public func badge5(_ c: CGContext, _ img: CGImage?, cy: CGFloat, h: CGFloat, scale: CGFloat) {
    guard let img, scale > 0.02 else { return }
    let hh = h * scale, ww = hh * CGFloat(img.width) / CGFloat(img.height)
    c.draw(img, in: CGRect(x: CW / 2 - ww / 2, y: CH - cy - hh / 2, width: ww, height: hh))
}

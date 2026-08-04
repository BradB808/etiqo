// makeicon.swift draws the Etiqo app icon with Core Graphics and writes a 1024pt PNG.
// Usage: swift Tools/makeicon.swift <out.png>
import AppKit
import CoreGraphics
import UniformTypeIdentifiers

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png"
let S: CGFloat = 1024

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
// No alpha channel, deliberately. Apple rejects an App Store icon that merely *has* one:
// "ERROR ITMS-90717: Invalid App Store Icon. The App Store Icon in the asset catalog can't be
// transparent nor contain an alpha channel." Every pixel here is opaque anyway, since the
// background gradient covers the full tile, so the channel was carrying nothing but a rejection
// risk. noneSkipLast writes RGB and leaves the fourth byte unread, which is what makes the PNG
// come out as colour type 2 rather than 6.
guard let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8,
                          bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
    fatalError("no context")
}
// Work in a top-left origin coordinate system to match the SVG mental model.
ctx.translateBy(x: 0, y: S)
ctx.scaleBy(x: 1, y: -1)
ctx.setAllowsAntialiasing(true)
ctx.interpolationQuality = .high

// ---- background gradient --------------------------------------------------
// Warm off black rather than pure black: the app's own dark surface is #0D0B0A, and a true
// #000000 icon reads as a hole on a dark home screen and shows every compression artefact.
// The gradient is kept so the tile still has some depth under the globe.
let bg = CGGradient(colorsSpace: space,
                    colors: [rgb(0x2A211C), rgb(0x171210), rgb(0x0B0908)] as CFArray,
                    locations: [0, 0.45, 1])!
ctx.saveGState()
ctx.addRect(CGRect(x: 0, y: 0, width: S, height: S))
ctx.clip()
ctx.drawLinearGradient(bg, start: .zero, end: CGPoint(x: S, y: S), options: [])
ctx.restoreGState()

// ---- top-left sheen -------------------------------------------------------
// A white sheen at 0.32 was tuned against orange. On off black it turns the corner grey and
// muddy, so the highlight is now the brand colour at low alpha: it warms the tile without
// lifting it off black.
let sheen = CGGradient(colorsSpace: space,
                       colors: [rgb(0xE5763A, 0.20), rgb(0xE5763A, 0)] as CFArray,
                       locations: [0, 1])!
ctx.saveGState()
ctx.addRect(CGRect(x: 0, y: 0, width: S, height: S))
ctx.clip()
ctx.drawRadialGradient(sheen, startCenter: CGPoint(x: 268, y: 190), startRadius: 0,
                       endCenter: CGPoint(x: 268, y: 190), endRadius: 760, options: [])
ctx.restoreGState()

let c = CGPoint(x: S / 2, y: S / 2)

// ---- orbiting stamp ring (dashed, amber) ----------------------------------
ctx.saveGState()
ctx.setLineWidth(26)
ctx.setLineCap(.round)
ctx.setLineDash(phase: 0, lengths: [48, 42])
ctx.setStrokeColor(rgb(0xFFE3C4, 0.95))
ctx.addArc(center: c, radius: 392, startAngle: 0, endAngle: .pi * 2, clockwise: false)
ctx.strokePath()
ctx.restoreGState()

// ---- globe body -----------------------------------------------------------
let globeR: CGFloat = 286
let globeRect = CGRect(x: c.x - globeR, y: c.y - globeR, width: globeR * 2, height: globeR * 2)
let globeGrad = CGGradient(colorsSpace: space,
                           colors: [rgb(0xFFF7F0), rgb(0xFCE3CE)] as CFArray, locations: [0, 1])!
ctx.saveGState()
ctx.addEllipse(in: globeRect)
ctx.clip()
ctx.drawLinearGradient(globeGrad, start: CGPoint(x: c.x - globeR, y: c.y - globeR),
                       end: CGPoint(x: c.x + globeR, y: c.y + globeR), options: [])

// landmasses (inside the same clip)
ctx.setFillColor(rgb(0xBC521F, 0.16))
let land1 = CGMutablePath()
land1.move(to: CGPoint(x: 300, y: 384))
land1.addQuadCurve(to: CGPoint(x: 470, y: 372), control: CGPoint(x: 386, y: 336))
land1.addQuadCurve(to: CGPoint(x: 498, y: 456), control: CGPoint(x: 532, y: 404))
land1.addQuadCurve(to: CGPoint(x: 368, y: 498), control: CGPoint(x: 464, y: 520))
land1.addQuadCurve(to: CGPoint(x: 300, y: 384), control: CGPoint(x: 274, y: 476))
ctx.addPath(land1); ctx.fillPath()

let land2 = CGMutablePath()
land2.move(to: CGPoint(x: 566, y: 566))
land2.addQuadCurve(to: CGPoint(x: 714, y: 594), control: CGPoint(x: 672, y: 532))
land2.addQuadCurve(to: CGPoint(x: 694, y: 700), control: CGPoint(x: 756, y: 652))
land2.addQuadCurve(to: CGPoint(x: 554, y: 692), control: CGPoint(x: 618, y: 762))
land2.addQuadCurve(to: CGPoint(x: 566, y: 566), control: CGPoint(x: 506, y: 616))
ctx.addPath(land2); ctx.fillPath()

// meridians + latitudes (still clipped to the globe)
ctx.setStrokeColor(rgb(0xBC521F, 0.92))
ctx.setLineWidth(26)
ctx.setLineCap(.round)
ctx.addEllipse(in: CGRect(x: c.x - 120, y: c.y - globeR, width: 240, height: globeR * 2))
ctx.strokePath()
for y in [c.y - 84, c.y + 84] {
    ctx.move(to: CGPoint(x: c.x - globeR, y: y))
    ctx.addLine(to: CGPoint(x: c.x + globeR, y: y))
}
ctx.move(to: CGPoint(x: c.x, y: c.y - globeR))
ctx.addLine(to: CGPoint(x: c.x, y: c.y + globeR))
ctx.strokePath()
ctx.restoreGState()

// ---- location pin ---------------------------------------------------------
ctx.saveGState()
ctx.translateBy(x: 706, y: 258)
let pin = CGMutablePath()
pin.move(to: .zero)
pin.addCurve(to: CGPoint(x: 84, y: 84), control1: CGPoint(x: 46, y: 0), control2: CGPoint(x: 84, y: 38))
pin.addCurve(to: CGPoint(x: 0, y: 196), control1: CGPoint(x: 84, y: 140), control2: CGPoint(x: 12, y: 196))
pin.addCurve(to: CGPoint(x: -84, y: 84), control1: CGPoint(x: -12, y: 196), control2: CGPoint(x: -84, y: 140))
pin.addCurve(to: .zero, control1: CGPoint(x: -84, y: 38), control2: CGPoint(x: -46, y: 0))
pin.closeSubpath()

ctx.saveGState()
ctx.addPath(pin); ctx.clip()
let pinGrad = CGGradient(colorsSpace: space, colors: [rgb(0x53E3CA), rgb(0x0E9C89)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(pinGrad, start: CGPoint(x: -84, y: 0), end: CGPoint(x: 84, y: 196), options: [])
ctx.restoreGState()

ctx.addPath(pin)
ctx.setStrokeColor(rgb(0x6E2909))
ctx.setLineWidth(20)
ctx.setLineJoin(.round)
ctx.strokePath()

ctx.setFillColor(rgb(0x6E2909))
ctx.addEllipse(in: CGRect(x: -30, y: 54, width: 60, height: 60))
ctx.fillPath()
ctx.restoreGState()

// ---- write ----------------------------------------------------------------
guard let image = ctx.makeImage() else { fatalError("no image") }
let url = URL(fileURLWithPath: out)
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("no destination")
}
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("wrote \(out)")

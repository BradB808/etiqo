// Circular profile pictures for Etiqo's social accounts.
//
//   swiftc -O Tools/ollie.swift Tools/socialicon/main.swift -o /tmp/socialicon && /tmp/socialicon <outdir>
//
// Instagram, X and YouTube all mask an avatar to a circle and then show it at about 40pt in a
// feed. That is a different brief from an App Store tile: the corners are thrown away, so the
// artwork is zoomed to fill the circle instead of sitting politely inside a square, and anything
// that only reads at 1024pt is a waste of pixels.
//
// The app icon geometry below is the SAME geometry as Tools/makeicon.swift, drawn in its original
// 1024pt coordinate system and transformed as a whole. Copying the numbers rather than the file
// keeps the shipping icon untouched.

import AppKit
import CoreGraphics
import UniformTypeIdentifiers

let S: CGFloat = 1080
let ICON_ZOOM: CGFloat = 1.16     // the circle eats the corners, so the art can be bolder
let space = CGColorSpace(name: CGColorSpace.sRGB)!

/// `alpha: true` keeps a real alpha channel for the no-background variant. Everything else stays
/// opaque, because a channel carrying nothing is a rejection risk on the App Store side.
func newCtx(alpha: Bool = false) -> CGContext {
    CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0,
              space: space,
              bitmapInfo: (alpha ? CGImageAlphaInfo.premultipliedLast
                                 : CGImageAlphaInfo.noneSkipLast).rawValue)!
}

/// How the mark is coloured. On the dark tile the ring and globe are cream; lift that art onto a
/// pale or transparent ground and the cream vanishes, so the mark restates itself in terracotta
/// and the globe gains an outline to hold its edge.
enum Ground { case dark, light, clear }

func hex(_ v: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

/// The warm off-black ground both avatars share. Never pure black: on a white feed a true black
/// disc reads as a hole, and on a dark feed it disappears entirely.
func ground(_ ctx: CGContext) {
    let bg = CGGradient(colorsSpace: space,
                        colors: [hex(0x36291F), hex(0x1B1512), hex(0x0B0908)] as CFArray,
                        locations: [0, 0.45, 1])!
    ctx.drawLinearGradient(bg, start: .zero, end: CGPoint(x: S, y: S), options: [])
    let sheen = CGGradient(colorsSpace: space,
                           colors: [hex(0xE5763A, 0.26), hex(0xE5763A, 0)] as CFArray,
                           locations: [0, 1])!
    ctx.drawRadialGradient(sheen, startCenter: CGPoint(x: S * 0.3, y: S * 0.78), startRadius: 0,
                           endCenter: CGPoint(x: S * 0.3, y: S * 0.78), endRadius: S * 0.85,
                           options: [])
}

func drawAppIcon(_ ctx: CGContext, _ g: Ground = .dark) {
    if g == .dark { ground(ctx) }
    else if g == .light { ctx.setFillColor(hex(0xFBF4EA)); ctx.fill(CGRect(x: 0, y: 0, width: S, height: S)) }
    let onDark = (g == .dark)
    let ringCol = onDark ? hex(0xFFE3C4, 0.95) : hex(0xC0512B, 0.95)
    ctx.saveGState()
    // Into the original 1024pt, y-down space of makeicon.swift, zoomed about the centre.
    ctx.translateBy(x: S / 2, y: S / 2)
    ctx.scaleBy(x: (S / 1024) * ICON_ZOOM, y: -(S / 1024) * ICON_ZOOM)
    ctx.translateBy(x: -512, y: -512)
    let c = CGPoint(x: 512, y: 512)

    ctx.saveGState()
    ctx.setLineWidth(26); ctx.setLineCap(.round)
    ctx.setLineDash(phase: 0, lengths: [48, 42])
    ctx.setStrokeColor(ringCol)
    ctx.addArc(center: c, radius: 392, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    ctx.restoreGState()

    let globeR: CGFloat = 286
    let globeRect = CGRect(x: c.x - globeR, y: c.y - globeR, width: globeR * 2, height: globeR * 2)
    ctx.saveGState()
    ctx.addEllipse(in: globeRect); ctx.clip()
    let gg = CGGradient(colorsSpace: space, colors: [hex(0xFFF7F0), hex(0xFCE3CE)] as CFArray,
                        locations: [0, 1])!
    ctx.drawLinearGradient(gg, start: CGPoint(x: c.x - globeR, y: c.y - globeR),
                           end: CGPoint(x: c.x + globeR, y: c.y + globeR), options: [])
    ctx.setFillColor(hex(0xBC521F, 0.16))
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
    ctx.setStrokeColor(hex(0xBC521F, 0.92)); ctx.setLineWidth(26); ctx.setLineCap(.round)
    ctx.addEllipse(in: CGRect(x: c.x - 120, y: c.y - globeR, width: 240, height: globeR * 2))
    ctx.strokePath()
    for y in [c.y - 84, c.y + 84] {
        ctx.move(to: CGPoint(x: c.x - globeR, y: y)); ctx.addLine(to: CGPoint(x: c.x + globeR, y: y))
    }
    ctx.move(to: CGPoint(x: c.x, y: c.y - globeR)); ctx.addLine(to: CGPoint(x: c.x, y: c.y + globeR))
    ctx.strokePath()
    ctx.restoreGState()

    // On anything but the dark tile the cream sphere has no edge, so give it one.
    if !onDark {
        ctx.setStrokeColor(hex(0xBC521F, 0.92)); ctx.setLineWidth(22)
        ctx.addEllipse(in: globeRect); ctx.strokePath()
    }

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
    let pg = CGGradient(colorsSpace: space, colors: [hex(0x53E3CA), hex(0x0E9C89)] as CFArray,
                        locations: [0, 1])!
    ctx.drawLinearGradient(pg, start: CGPoint(x: -84, y: 0), end: CGPoint(x: 84, y: 196), options: [])
    ctx.restoreGState()
    ctx.addPath(pin); ctx.setStrokeColor(hex(0x6E2909)); ctx.setLineWidth(20)
    ctx.setLineJoin(.round); ctx.strokePath()
    ctx.setFillColor(hex(0x6E2909))
    ctx.addEllipse(in: CGRect(x: -30, y: 54, width: 60, height: 60)); ctx.fillPath()
    ctx.restoreGState()
    ctx.restoreGState()
}

/// Ollie, head only and filling the frame. A face beats a logo at 40pt, every time.
func drawOllie(_ ctx: CGContext) {
    ground(ctx)
    // Feet sit below the frame on purpose: this is a portrait, so only the sphere is in shot.
    // The scale is chosen so the sphere very nearly fills the circular mask, and the feet position
    // is then derived from it — eyeballing the offset left a crescent of dead ground at the top.
    let scale: CGFloat = 3.1
    let sphereCentreFromFeet: CGFloat = (150 + 46) * scale
    ollie(ctx, feet: CGPoint(x: S / 2, y: S / 2 + sphereCentreFromFeet), scale: scale,
          expr: .happy, pose: .idle, limbs: false, canvasHeight: S)
}

func write(_ ctx: CGContext, _ url: URL) {
    guard let img = ctx.makeImage(),
          let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString,
                                                  1, nil) else { return }
    CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d)
    print("wrote \(url.lastPathComponent)")
}

let outDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let a = newCtx(); drawAppIcon(a, .dark)
write(a, outDir.appendingPathComponent("pfp-app-icon-dark.png"))
let clear = newCtx(alpha: true); drawAppIcon(clear, .clear)
write(clear, outDir.appendingPathComponent("pfp-app-icon-TRANSPARENT.png"))
let light = newCtx(); drawAppIcon(light, .light)
write(light, outDir.appendingPathComponent("pfp-app-icon-cream.png"))
let b = newCtx(); drawOllie(b)
write(b, outDir.appendingPathComponent("pfp-ollie.png"))

// Ollie on nothing at all, full body, for slides, stickers and anywhere a background already
// exists. Drawn on its own canvas rather than cropped out of a square, so the limbs are not
// clipped and there is no matte fringe around the edges.
// Ollie on nothing at all, full body, for slides, stickers and anywhere a background already
// exists. Its own canvas rather than a crop of a square, sized so the arms are not clipped, and
// with the ground shadow off because there is no ground.
let MW = 1400, MH = 1020
func cutout(_ name: String, _ expr: OllieExpr, _ pose: OlliePose) {
    guard let m = CGContext(data: nil, width: MW, height: MH, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
    ollie(m, feet: CGPoint(x: CGFloat(MW) / 2, y: CGFloat(MH) - 60), scale: 2.4,
          expr: expr, pose: pose, shadow: false, canvasHeight: CGFloat(MH))
    guard let img = m.makeImage(),
          let d = CGImageDestinationCreateWithURL(outDir.appendingPathComponent(name) as CFURL,
                                                  UTType.png.identifier as CFString, 1, nil)
    else { return }
    CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d)
    print("wrote \(name)  \(MW)x\(MH)")
}
cutout("ollie-mascot.png", .happy, .idle)
cutout("ollie-mascot-cheer.png", .delighted, .armsUp)
cutout("ollie-mascot-point.png", .cheeky, .point)
cutout("ollie-mascot-shocked.png", .shocked, .shrug)

// A preview that applies the circular mask, because "it will be cropped to a circle" is worth
// seeing rather than imagining — including at the size it is actually used.
let PW = 1500, PH = 820
let p = CGContext(data: nil, width: PW, height: PH, bitsPerComponent: 8, bytesPerRow: 0,
                  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
// Half the preview is white and half is near-black, because the whole question with a transparent
// avatar is what happens behind it — and Instagram re-encodes to JPEG, where "nothing" becomes
// black rather than nothing.
p.setFillColor(hex(0xFFFFFF)); p.fill(CGRect(x: 0, y: 0, width: CGFloat(PW), height: CGFloat(PH)))
p.setFillColor(hex(0x111111)); p.fill(CGRect(x: 0, y: 0, width: CGFloat(PW), height: CGFloat(PH) / 2))
for (i, ctxSrc) in [clear, light, a].enumerated() {
    guard let img = ctxSrc.makeImage() else { continue }
    let cx = 300 + CGFloat(i) * 450
    for (r, cy) in [(CGFloat(230), CGFloat(530)), (CGFloat(78), CGFloat(200)),
                    (CGFloat(30), CGFloat(120))] {
        p.saveGState()
        p.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)); p.clip()
        p.draw(img, in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        p.restoreGState()
    }
    let base = NSFont.systemFont(ofSize: 34, weight: .bold)
    let f = base.fontDescriptor.withDesign(.rounded).map {
        CTFontCreateWithFontDescriptor($0 as CTFontDescriptor, 34, nil) } ?? base as CTFont
    let names = ["transparent", "on cream", "on dark"]
    let s = NSAttributedString(string: names[i],
                               attributes: [.font: f, .foregroundColor: hex(0x333333), .kern: 1])
    let line = CTLineCreateWithAttributedString(s)
    let bb = CTLineGetBoundsWithOptions(line, [])
    p.textPosition = CGPoint(x: cx - bb.width / 2, y: 24)
    CTLineDraw(line, p)
}
write(p, outDir.appendingPathComponent("pfp-preview.png"))

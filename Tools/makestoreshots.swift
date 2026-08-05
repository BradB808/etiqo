// makestoreshots.swift composites App Store marketing screenshots from raw simulator captures.
//
// Usage: swift Tools/makestoreshots.swift <indir> <outdir>
//
// A raw capture is not a store screenshot. The first three are the only ones most people see, they
// are seen at about 25% of this size in the install sheet, and at that size UI chrome reads as
// noise while a headline reads instantly. So each panel is a coloured field, a short headline, and
// the device angled in beneath it, running off the bottom edge.
//
// Core Graphics rather than HTML, for the same reason makeicon.swift uses it: exact output pixels,
// real system fonts, and a PNG with NO alpha channel. App Store Connect rejects any screenshot that
// merely HAS an alpha channel with ERROR ITMS-90717, and it rejects at upload rather than at review.
//
// Output is 1320x2868, read off the live media manager as an accepted 6.9" size. One 6.9" upload
// serves the 6.5", 6.7" and 6.9" slots, and Apple scales every smaller iPhone size down from it.

import AppKit
import CoreGraphics
import CoreText
import UniformTypeIdentifiers

// Both accepted portrait sizes are produced, because App Store Connect shows the 6.5" row expanded
// and the 6.9" row COLLAPSED, so the obvious place to drop a file is the one that rejects the
// larger size. Filling the 6.9" row is still the better move (one upload serves 6.5", 6.7" and
// 6.9"), but having both means picking the wrong row costs nothing.
//   6.9" accepts 1260x2736, 1320x2868, 1290x2796
//   6.5" accepts 1242x2688, 1284x2778
// Read off the live media manager on 5 August 2026, not from documentation.
let SIZES: [(name: String, w: Int, h: Int)] = [
    ("6.9-inch", 1320, 2868),
    ("6.5-inch", 1284, 2778),
]

var W = 1320, H = 2868

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

/// One panel. `top` and `bottom` make the background a gradient rather than a flat fill, which
/// stops a 1320px field of one colour banding on an OLED.
struct Panel {
    let file: String
    let headline: String
    let sub: String
    let top: UInt32
    let bottom: UInt32
    let ink: UInt32
}

// Warm, and deliberately all from the app's own world rather than a generic bright palette: Etiqo's
// surfaces are terracotta, espresso and cream, and a store listing that does not look like the app
// is a small broken promise before anybody has installed anything.
let panels: [Panel] = [
    Panel(file: "01-explore",   headline: "200 countries,\nbefore you land",
          sub: "The rules that actually matter", top: 0xC0512B, bottom: 0x8E3417, ink: 0xFFF3EA),
    Panel(file: "05-country",   headline: "Know how\nto behave",
          sub: "Greetings, the table, dress, gestures", top: 0x2A211C, bottom: 0x140F0C, ink: 0xF6EFE7),
    Panel(file: "02-learn",     headline: "A real course,\nnot a phrasebook",
          sub: "Vocabulary, sentences, grammar, script", top: 0x1F5F4F, bottom: 0x123A30, ink: 0xEAF7F1),
    Panel(file: "03-lesson",    headline: "Lessons that\nget harder",
          sub: "Spaced review that keeps it in", top: 0xB07013, bottom: 0x7C4B08, ink: 0xFFF6E6),
    Panel(file: "04-languages", headline: "119 languages,\nranked by use",
          sub: "By how many destinations each opens", top: 0x7A3350, bottom: 0x4E1E33, ink: 0xFCEDF4),
    Panel(file: "06-profile",   headline: "How things\nwork here",
          sub: "Formality, punctuality, directness", top: 0x2F4A6B, bottom: 0x1A2B41, ink: 0xEAF1FA),
]

func roundedFont(_ size: CGFloat, _ weight: NSFont.Weight) -> CTFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    // The app sets its own type in a rounded design, so the store panels match it. Falls back to
    // the plain system font rather than failing if the design is unavailable.
    if let d = base.fontDescriptor.withDesign(.rounded) {
        return CTFontCreateWithFontDescriptor(d as CTFontDescriptor, size, nil)
    }
    return base as CTFont
}

/// Draws centred, wrapped text and returns the height it consumed.
@discardableResult
func drawText(_ ctx: CGContext, _ text: String, font: CTFont, colour: CGColor,
              topY: CGFloat, lineGap: CGFloat, tracking: CGFloat) -> CGFloat {
    // NSMutableParagraphStyle rather than CTParagraphStyleSetting: the C API takes raw pointers to
    // the setting values, and building those from Swift locals hands CoreText pointers that do not
    // outlive the call. CoreText reads NSParagraphStyle out of an NSAttributedString perfectly well.
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    para.lineSpacing = lineGap

    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: colour,
        .paragraphStyle: para,
        .kern: tracking,
    ]
    let attributed = NSAttributedString(string: text, attributes: attrs)
    let setter = CTFramesetterCreateWithAttributedString(attributed)
    let bounds = CGSize(width: CGFloat(W) - 200 * (CGFloat(W) / 1320.0), height: 1400)
    let size = CTFramesetterSuggestFrameSizeWithConstraints(
        setter, CFRangeMake(0, 0), nil, bounds, nil)

    // The context is y-up, so a box positioned by its top edge has its origin at top minus height.
    let inset = 100 * (CGFloat(W) / 1320.0)
    let rect = CGRect(x: inset, y: CGFloat(H) - topY - size.height,
                      width: CGFloat(W) - inset * 2, height: size.height)
    let frame = CTFramesetterCreateFrame(setter, CFRangeMake(0, 0),
                                         CGPath(rect: rect, transform: nil), nil)
    CTFrameDraw(frame, ctx)
    return size.height
}

func loadImage(_ url: URL) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

let args = CommandLine.arguments
guard args.count > 2 else {
    FileHandle.standardError.write("usage: swift Tools/makestoreshots.swift <indir> <outdir>\n".data(using: .utf8)!)
    exit(2)
}
let inDir = URL(fileURLWithPath: args[1])
let outDir = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let space = CGColorSpace(name: CGColorSpace.sRGB)!
var made = 0, wanted = 0

for size in SIZES {
  W = size.w; H = size.h
  // Every measurement below is expressed against the canvas width, so one layout serves both sizes
  // instead of a second set of hand-tuned numbers that can drift from the first.
  let k = CGFloat(W) / 1320.0
  let sizeDir = outDir.appendingPathComponent(size.name)
  try? FileManager.default.createDirectory(at: sizeDir, withIntermediateDirectories: true)

  for (i, p) in panels.enumerated() {
    wanted += 1
    guard let shot = loadImage(inDir.appendingPathComponent("\(p.file).png")) else {
        print("SKIP  \(p.file): source not found")
        continue
    }

    // noneSkipLast writes RGB and leaves the fourth byte unread, so the PNG comes out colour type 2
    // rather than 6. That is the whole ITMS-90717 defence, and it is why this cannot be a flatten
    // step bolted on afterwards.
    guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8,
                              bytesPerRow: 0, space: space,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
        print("SKIP  \(p.file): no context")
        continue
    }
    ctx.setAllowsAntialiasing(true)
    ctx.interpolationQuality = .high

    // ---- background ------------------------------------------------------
    let grad = CGGradient(colorsSpace: space,
                          colors: [rgb(p.top), rgb(p.bottom)] as CFArray,
                          locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: CGFloat(H)),
                           end: CGPoint(x: 0, y: 0), options: [])

    // A single soft highlight behind the headline, so the type sits on something rather than
    // floating on a flat field.
    if let glow = CGGradient(colorsSpace: space,
                             colors: [rgb(p.ink, 0.13), rgb(p.ink, 0)] as CFArray,
                             locations: [0, 1]) {
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: CGFloat(W) / 2, y: CGFloat(H) - 560 * k),
                               startRadius: 0, endCenter: CGPoint(x: CGFloat(W) / 2, y: CGFloat(H) - 560 * k),
                               endRadius: 900 * k, options: [])
    }

    // ---- headline and subhead -------------------------------------------
    let hHeight = drawText(ctx, p.headline, font: roundedFont(132 * k, .heavy), colour: rgb(p.ink),
                           topY: 300 * k, lineGap: 8 * k, tracking: -3.5 * k)
    drawText(ctx, p.sub, font: roundedFont(50 * k, .medium), colour: rgb(p.ink, 0.72),
             topY: 300 * k + hHeight + 46 * k, lineGap: 0, tracking: -0.4 * k)

    // ---- device ----------------------------------------------------------
    // Deliberately runs off the bottom edge. A whole phone floating in the middle wastes the panel
    // and makes the screen smaller than the thing it is meant to show.
    let deviceW: CGFloat = CGFloat(W) * 0.765
    let bezel: CGFloat = CGFloat(W) / 66
    let innerW = deviceW - bezel * 2
    // From the SHOT's aspect, never the canvas's. They are close but not equal (1320x2868 is 0.4602,
    // 1284x2778 is 0.4622), and taking the canvas ratio would stretch the screen inside the frame by
    // a hair at one size and not the other — the exact bug this whole file exists to avoid.
    let innerH = innerW * CGFloat(shot.height) / CGFloat(shot.width)
    let deviceH = innerH + bezel * 2
    let deviceX = (CGFloat(W) - deviceW) / 2
    let deviceTopY: CGFloat = 300 * k + hHeight + (46 + 120 + 90) * k
    let deviceRect = CGRect(x: deviceX, y: CGFloat(H) - deviceTopY - deviceH,
                            width: deviceW, height: deviceH)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -34 * k), blur: 80 * k, color: rgb(0x000000, 0.45))
    let outer = CGPath(roundedRect: deviceRect, cornerWidth: 116 * k, cornerHeight: 116 * k, transform: nil)
    ctx.addPath(outer)
    ctx.setFillColor(rgb(0x2B2521))
    ctx.fillPath()
    ctx.restoreGState()

    let innerRect = deviceRect.insetBy(dx: bezel, dy: bezel)
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: innerRect, cornerWidth: 98 * k, cornerHeight: 98 * k, transform: nil))
    ctx.clip()
    ctx.draw(shot, in: innerRect)
    ctx.restoreGState()

    guard let out = ctx.makeImage() else { print("SKIP  \(p.file): no image"); continue }
    // Numbered by panel order, not by the source file's own number, because the order these are
    // uploaded in is the order they appear and only the first three reach the install sheet.
    let slug = String(p.file.dropFirst(3))
    let dst = sizeDir.appendingPathComponent(String(format: "%02d-%@.png", i + 1, slug))
    guard let sink = CGImageDestinationCreateWithURL(dst as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        print("SKIP  \(p.file): no destination"); continue
    }
    CGImageDestinationAddImage(sink, out, nil)
    if CGImageDestinationFinalize(sink) {
        print("OK    \(size.name)/\(dst.lastPathComponent)  \(W)x\(H)  \"\(p.headline.replacingOccurrences(of: "\n", with: " "))\"")
        made += 1
    } else {
        print("SKIP  \(p.file): write failed")
    }
  }
}

print("\n\(made) of \(wanted) store panels written to \(outDir.path)")
exit(made == wanted ? 0 : 1)

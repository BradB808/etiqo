// makesocialposts.swift renders the Instagram post set described by posts.json.
//
// Usage: swift Tools/makesocialposts.swift <posts.json> <outdir>
//
// Core Graphics rather than HTML for the same reason makestoreshots.swift uses it: the store panels
// are set in SF Pro Rounded, the app is set in SF Pro Rounded, and a browser on this machine cannot
// be relied on to resolve that face by name. Rendering here means the feed, the listing and the app
// are all literally the same typeface rather than three near-misses.
//
// Output is 1080x1080. Square is what tiles cleanly into a profile grid, which is the thing a new
// account is actually building; portrait gets marginally more reach on a single post and wrecks the
// grid, and the grid is what someone sees when they decide whether to follow.

import AppKit
import CoreGraphics
import CoreText
import UniformTypeIdentifiers

// MARK: - Canvas

var W: CGFloat = 1080
var H: CGFloat = 1080
let MARGIN: CGFloat = 84

func rgb(_ hex: String, _ a: CGFloat = 1) -> CGColor {
    var s = hex
    if s.hasPrefix("#") { s.removeFirst() }
    let v = UInt32(s, radix: 16) ?? 0
    return CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255,
                   green: CGFloat((v >> 8) & 0xFF) / 255,
                   blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

/// SF Pro Rounded, the app's own face. Falls back to the plain system font rather than failing.
func font(_ size: CGFloat, _ weight: NSFont.Weight) -> CTFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let d = base.fontDescriptor.withDesign(.rounded) {
        return CTFontCreateWithFontDescriptor(d as CTFontDescriptor, size, nil)
    }
    return base as CTFont
}

func attributed(_ text: String, _ f: CTFont, _ colour: CGColor,
                _ align: NSTextAlignment, _ lineGap: CGFloat, _ tracking: CGFloat) -> NSAttributedString {
    let para = NSMutableParagraphStyle()
    para.alignment = align
    para.lineSpacing = lineGap
    // Long body copy needs a real wrap mode or CoreText clips the last visible line mid-word.
    para.lineBreakMode = .byWordWrapping
    return NSAttributedString(string: text, attributes: [
        .font: f, .foregroundColor: colour, .paragraphStyle: para, .kern: tracking,
    ])
}

func measure(_ text: String, _ f: CTFont, width: CGFloat,
             align: NSTextAlignment = .left, lineGap: CGFloat = 0, tracking: CGFloat = 0) -> CGSize {
    let s = attributed(text, f, rgb("#000000"), align, lineGap, tracking)
    let setter = CTFramesetterCreateWithAttributedString(s)
    return CTFramesetterSuggestFrameSizeWithConstraints(
        setter, CFRangeMake(0, 0), nil, CGSize(width: width, height: 4000), nil)
}

/// Draws text into a box given in y-DOWN page coordinates, and returns the height it used.
@discardableResult
func draw(_ ctx: CGContext, _ text: String, _ f: CTFont, _ colour: CGColor,
          x: CGFloat, top: CGFloat, width: CGFloat,
          align: NSTextAlignment = .left, lineGap: CGFloat = 0, tracking: CGFloat = 0) -> CGFloat {
    let s = attributed(text, f, colour, align, lineGap, tracking)
    let setter = CTFramesetterCreateWithAttributedString(s)
    let size = CTFramesetterSuggestFrameSizeWithConstraints(
        setter, CFRangeMake(0, 0), nil, CGSize(width: width, height: 4000), nil)
    // Round the height up: a fractional frame height drops the final line on some strings.
    let h = ceil(size.height) + 2
    let rect = CGRect(x: x, y: H - top - h, width: width, height: h)
    let frame = CTFramesetterCreateFrame(setter, CFRangeMake(0, 0), CGPath(rect: rect, transform: nil), nil)
    CTFrameDraw(frame, ctx)
    return h
}

/// Largest size in [minSize, maxSize] whose rendered height fits `maxHeight`.
///
/// Fifty cards written as prose will not all be the same length, and hand-tuning a size per card is
/// how a set like this rots the first time a line is edited. The layout asks for a size instead.
func fit(_ text: String, weight: NSFont.Weight, width: CGFloat, maxHeight: CGFloat,
         maxSize: CGFloat, minSize: CGFloat, align: NSTextAlignment = .left,
         lineGapRatio: CGFloat = 0, tracking: CGFloat = 0) -> CTFont {
    var size = maxSize
    while size > minSize {
        let f = font(size, weight)
        let h = measure(text, f, width: width, align: align,
                        lineGap: size * lineGapRatio, tracking: tracking).height
        if h <= maxHeight { return f }
        size -= 2
    }
    return font(minSize, weight)
}

/// The height `draw` will consume for the same arguments. Kept beside it deliberately: a centred
/// block is measured with one function and drawn with another, and the two rounding the height
/// differently is exactly how a layout ends up a few pixels off centre.
func height(_ text: String, _ f: CTFont, width: CGFloat, align: NSTextAlignment = .left,
            lineGap: CGFloat = 0, tracking: CGFloat = 0) -> CGFloat {
    ceil(measure(text, f, width: width, align: align, lineGap: lineGap, tracking: tracking).height) + 2
}

func roundedRect(_ r: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// Vertical gradient over the whole canvas.
func fillBackground(_ ctx: CGContext, _ top: CGColor, _ bottom: CGColor) {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let g = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray,
                             locations: [0, 1]) else { return }
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: 0), options: [])
}

func loadImage(_ path: String) -> CGImage? {
    let url = URL(fileURLWithPath: path)
    if path.lowercased().hasSuffix(".svg") {
        // NSImage renders SVG on macOS 11+, so the App Store badge stays vector until the moment
        // it is rasterised at the size this layout wants.
        guard let ns = NSImage(contentsOf: url) else { return nil }
        var r = CGRect(x: 0, y: 0, width: ns.size.width * 10, height: ns.size.height * 10)
        return ns.cgImage(forProposedRect: &r, context: nil, hints: nil)
    }
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

/// Draws an image to fit a width, anchored by its top edge in y-down coordinates.
func drawImage(_ ctx: CGContext, _ img: CGImage, x: CGFloat, top: CGFloat, width: CGFloat) -> CGFloat {
    let h = width * CGFloat(img.height) / CGFloat(img.width)
    ctx.draw(img, in: CGRect(x: x, y: H - top - h, width: width, height: h))
    return h
}

// MARK: - Shared furniture

func wordmark(_ ctx: CGContext, _ ink: CGColor, _ accent: CGColor) {
    let y = H - MARGIN - 34
    draw(ctx, "ETIQO", font(27, .heavy), ink.copy(alpha: 0.92)!,
         x: MARGIN, top: y, width: 400, tracking: 5.5)
    // A short accent rule, so the mark reads as a lockup rather than a stray word.
    ctx.setFillColor(accent)
    ctx.fill(CGRect(x: MARGIN, y: H - y + 6, width: 46, height: 5))
}

func eyebrow(_ ctx: CGContext, _ text: String, _ ink: CGColor, top: CGFloat,
             align: NSTextAlignment = .left) -> CGFloat {
    let x = align == .center ? MARGIN : MARGIN
    return draw(ctx, text, font(31, .bold), ink.copy(alpha: 0.68)!,
                x: x, top: top, width: W - MARGIN * 2, align: align, tracking: 3.2)
}

func drawBadge(_ ctx: CGContext, _ img: CGImage, centreX: CGFloat, top: CGFloat, height: CGFloat) {
    let w = height * CGFloat(img.width) / CGFloat(img.height)
    ctx.draw(img, in: CGRect(x: centreX - w / 2, y: H - top - height, width: w, height: height))
}

// MARK: - Layouts

func layoutRule(_ ctx: CGContext, _ p: [String: Any], _ ink: CGColor, _ accent: CGColor) {
    let col = W - MARGIN * 2
    let eb = p["eyebrow"] as? String ?? ""
    let headline = p["headline"] as? String ?? ""
    let body = p["body"] as? String ?? ""

    let ebF = font(31, .bold)
    let hf = fit(headline, weight: .heavy, width: col, maxHeight: 400,
                 maxSize: 94, minSize: 56, lineGapRatio: 0.02, tracking: -1.4)
    let bf = fit(body, weight: .medium, width: col, maxHeight: 300,
                 maxSize: 38, minSize: 27, lineGapRatio: 0.24)

    let ebH = height(eb, ebF, width: col, tracking: 3.2)
    let hH = height(headline, hf, width: col, lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.4)
    let bH = height(body, bf, width: col, lineGap: CTFontGetSize(bf) * 0.24)

    // Centred as one block. Top-aligning eleven cards of different lengths leaves a different sized
    // hole under each, and in a grid that reads as sloppiness rather than as space.
    let total = ebH + 46 + hH + 40 + 6 + 44 + bH
    var y = max(MARGIN + 4, (H - total) / 2 - 34)

    y += draw(ctx, eb, ebF, ink.copy(alpha: 0.68)!, x: MARGIN, top: y, width: col, tracking: 3.2) + 46
    y += draw(ctx, headline, hf, ink, x: MARGIN, top: y, width: col,
              lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.4) + 40
    ctx.setFillColor(accent)
    ctx.fill(CGRect(x: MARGIN, y: H - y, width: 88, height: 6))
    y += 44
    draw(ctx, body, bf, ink.copy(alpha: 0.80)!, x: MARGIN, top: y, width: col,
         lineGap: CTFontGetSize(bf) * 0.24)

    wordmark(ctx, ink, accent)
}

func layoutFact(_ ctx: CGContext, _ p: [String: Any], _ ink: CGColor, _ accent: CGColor) {
    let col = W - MARGIN * 2
    let eb = p["eyebrow"] as? String ?? ""
    let headline = p["headline"] as? String ?? ""
    let body = p["body"] as? String ?? ""

    let ebF = font(31, .bold)
    let hf = fit(headline, weight: .heavy, width: col, maxHeight: 430,
                 maxSize: 96, minSize: 56, lineGapRatio: 0.02, tracking: -1.6)
    let bf = fit(body, weight: .medium, width: col, maxHeight: 300,
                 maxSize: 37, minSize: 26, lineGapRatio: 0.26)

    let ebH = height(eb, ebF, width: col, tracking: 3.2)
    let hH = height(headline, hf, width: col, lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.6)
    let bH = height(body, bf, width: col, lineGap: CTFontGetSize(bf) * 0.26)

    let total = ebH + 44 + hH + 42 + bH
    var y = max(MARGIN + 4, (H - total) / 2 - 34)

    y += draw(ctx, eb, ebF, accent, x: MARGIN, top: y, width: col, tracking: 3.2) + 44
    y += draw(ctx, headline, hf, ink, x: MARGIN, top: y, width: col,
              lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.6) + 42
    draw(ctx, body, bf, ink.copy(alpha: 0.66)!, x: MARGIN, top: y, width: col,
         lineGap: CTFontGetSize(bf) * 0.26)

    wordmark(ctx, ink, accent)
}

func layoutGesture(_ ctx: CGContext, _ p: [String: Any], _ ink: CGColor, _ accent: CGColor) {
    var y = MARGIN + 4
    y += draw(ctx, p["eyebrow"] as? String ?? "", font(38, .bold), ink,
              x: MARGIN, top: y, width: W - MARGIN * 2, tracking: 2) + 40

    let headline = p["headline"] as? String ?? ""
    let hf = fit(headline, weight: .heavy, width: W - MARGIN * 2, maxHeight: 320,
                 maxSize: 88, minSize: 54, lineGapRatio: 0.02, tracking: -1.4)
    y += draw(ctx, headline, hf, ink, x: MARGIN, top: y, width: W - MARGIN * 2,
              lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.4) + 52

    // Two stacked plates: the mistake, then the fix. The accent bar marks the one to copy.
    for (i, key) in ["body", "body2"].enumerated() {
        let text = p[key] as? String ?? ""
        if text.isEmpty { continue }
        let isFix = i == 1
        let plate = CGRect(x: MARGIN, y: 0, width: W - MARGIN * 2, height: 0)
        let tf = fit(text, weight: isFix ? .bold : .medium, width: plate.width - 108,
                     maxHeight: 200, maxSize: 34, minSize: 24, lineGapRatio: 0.22)
        let th = measure(text, tf, width: plate.width - 108, lineGap: CTFontGetSize(tf) * 0.22).height
        let boxH = ceil(th) + 60
        let box = CGRect(x: MARGIN, y: H - y - boxH, width: plate.width, height: boxH)
        ctx.setFillColor(isFix ? accent.copy(alpha: 0.20)! : ink.copy(alpha: 0.07)!)
        ctx.addPath(roundedRect(box, 22)); ctx.fillPath()
        if isFix {
            ctx.setFillColor(accent)
            ctx.addPath(roundedRect(CGRect(x: MARGIN, y: box.minY + 14, width: 7,
                                           height: boxH - 28), 3.5))
            ctx.fillPath()
        }
        draw(ctx, text, tf, ink.copy(alpha: isFix ? 0.97 : 0.72)!,
             x: MARGIN + 40, top: y + 30, width: plate.width - 80,
             lineGap: CTFontGetSize(tf) * 0.22)
        y += boxH + 20
    }

    if let kicker = p["kicker"] as? String, !kicker.isEmpty {
        draw(ctx, kicker.uppercased(), font(25, .bold), ink.copy(alpha: 0.5)!,
             x: MARGIN, top: y + 14, width: W - MARGIN * 2, tracking: 3)
    }
    wordmark(ctx, ink, accent)
}

func layoutPhrase(_ ctx: CGContext, _ p: [String: Any], _ ink: CGColor, _ accent: CGColor) {
    _ = eyebrow(ctx, p["eyebrow"] as? String ?? "", ink, top: MARGIN + 4, align: .center)

    let native = p["native"] as? String ?? ""
    let nf = fit(native, weight: .heavy, width: W - MARGIN * 2, maxHeight: 320,
                 maxSize: 200, minSize: 76, align: .center, tracking: -2)
    let nh = measure(native, nf, width: W - MARGIN * 2, align: .center, tracking: -2).height
    var y = (H - ceil(nh)) / 2 - 60
    y += draw(ctx, native, nf, ink, x: MARGIN, top: y, width: W - MARGIN * 2,
              align: .center, tracking: -2) + 34

    ctx.setFillColor(accent)
    ctx.fill(CGRect(x: W / 2 - 44, y: H - y, width: 88, height: 6))
    y += 40

    y += draw(ctx, p["headline"] as? String ?? "", font(52, .bold), ink.copy(alpha: 0.92)!,
              x: MARGIN, top: y, width: W - MARGIN * 2, align: .center, tracking: -0.5) + 18
    draw(ctx, p["body"] as? String ?? "", font(34, .medium), ink.copy(alpha: 0.62)!,
         x: MARGIN, top: y, width: W - MARGIN * 2, align: .center)

    wordmark(ctx, ink, accent)
}

func layoutShot(_ ctx: CGContext, _ p: [String: Any], _ ink: CGColor, _ accent: CGColor,
                _ badge: CGImage?) {
    var y = MARGIN - 6
    let headline = p["headline"] as? String ?? ""
    let hf = fit(headline, weight: .heavy, width: W - MARGIN * 2, maxHeight: 230,
                 maxSize: 78, minSize: 50, align: .center, lineGapRatio: 0.02, tracking: -1.2)
    y += draw(ctx, headline, hf, ink, x: MARGIN, top: y, width: W - MARGIN * 2,
              align: .center, lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.2) + 14
    y += draw(ctx, p["body"] as? String ?? "", font(31, .medium), ink.copy(alpha: 0.72)!,
              x: MARGIN, top: y, width: W - MARGIN * 2, align: .center) + 30

    // The badge goes ABOVE the device, not below it. Below, the device runs off the bottom edge the
    // way the store panels do, and the badge lands on top of the screenshot.
    if let badge {
        drawBadge(ctx, badge, centreX: W / 2, top: y, height: 58)
        y += 58 + 40
    }

    // The device, running off the bottom edge the way the store panels do.
    if let path = p["image"] as? String, let shot = loadImage(path) {
        let deviceW: CGFloat = 392
        let bezel: CGFloat = 11
        let x = (W - deviceW) / 2
        let screenW = deviceW - bezel * 2
        let screenH = screenW * CGFloat(shot.height) / CGFloat(shot.width)
        let deviceH = screenH + bezel * 2

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 46,
                      color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.45))
        ctx.setFillColor(rgb("#3A322C"))
        ctx.addPath(roundedRect(CGRect(x: x, y: H - y - deviceH, width: deviceW, height: deviceH), 46))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(roundedRect(CGRect(x: x + bezel, y: H - y - deviceH + bezel,
                                       width: screenW, height: screenH), 36))
        ctx.clip()
        ctx.draw(shot, in: CGRect(x: x + bezel, y: H - y - deviceH + bezel,
                                  width: screenW, height: screenH))
        ctx.restoreGState()
    }

}

func layoutBrand(_ ctx: CGContext, _ p: [String: Any], _ ink: CGColor, _ accent: CGColor,
                 _ badge: CGImage?) {
    let headline = p["headline"] as? String ?? ""
    let body = p["body"] as? String ?? ""
    let hf = fit(headline, weight: .heavy, width: W - MARGIN * 2, maxHeight: 460,
                 maxSize: 104, minSize: 58, align: .center, lineGapRatio: 0.04, tracking: -1.8)
    let hh = measure(headline, hf, width: W - MARGIN * 2, align: .center,
                     lineGap: CTFontGetSize(hf) * 0.04, tracking: -1.8).height
    let bf = font(34, .medium)
    let bh = measure(body, bf, width: W - MARGIN * 2 - 60, align: .center, lineGap: 9).height

    var y = (H - ceil(hh) - ceil(bh) - 44) / 2 - 50
    y += draw(ctx, headline, hf, ink, x: MARGIN, top: y, width: W - MARGIN * 2,
              align: .center, lineGap: CTFontGetSize(hf) * 0.04, tracking: -1.8) + 28

    ctx.setFillColor(ink.copy(alpha: 0.45)!)
    ctx.fill(CGRect(x: W / 2 - 40, y: H - y, width: 80, height: 5))
    y += 34

    draw(ctx, body, bf, ink.copy(alpha: 0.74)!, x: MARGIN + 30, top: y,
         width: W - MARGIN * 2 - 60, align: .center, lineGap: 9)

    if let badge {
        drawBadge(ctx, badge, centreX: W / 2, top: H - MARGIN - 62, height: 62)
    }
}

func layoutQuiz(_ ctx: CGContext, _ p: [String: Any], _ ink: CGColor, _ accent: CGColor) {
    var y = MARGIN + 4
    y += eyebrow(ctx, p["eyebrow"] as? String ?? "", ink, top: y) + 40

    let headline = p["headline"] as? String ?? ""
    let hf = fit(headline, weight: .heavy, width: W - MARGIN * 2, maxHeight: 250,
                 maxSize: 74, minSize: 46, lineGapRatio: 0.02, tracking: -1.2)
    y += draw(ctx, headline, hf, ink, x: MARGIN, top: y, width: W - MARGIN * 2,
              lineGap: CTFontGetSize(hf) * 0.02, tracking: -1.2) + 44

    // No answer is marked. The point of the card is the reply, not the information.
    let options = p["options"] as? [String] ?? []
    let letters = ["A", "B", "C", "D"]
    for (i, opt) in options.enumerated() {
        let boxH: CGFloat = 92
        let box = CGRect(x: MARGIN, y: H - y - boxH, width: W - MARGIN * 2, height: boxH)
        ctx.setFillColor(ink.copy(alpha: 0.09)!)
        ctx.addPath(roundedRect(box, 20)); ctx.fillPath()

        ctx.setFillColor(accent.copy(alpha: 0.9)!)
        ctx.addPath(CGPath(ellipseIn: CGRect(x: MARGIN + 26, y: box.midY - 21,
                                             width: 42, height: 42), transform: nil))
        ctx.fillPath()
        draw(ctx, letters[min(i, 3)], font(24, .heavy), rgb("#1A1210"),
             x: MARGIN + 26, top: y + boxH / 2 - 15, width: 42, align: .center)

        let of = fit(opt, weight: .semibold, width: W - MARGIN * 2 - 130, maxHeight: 70,
                     maxSize: 33, minSize: 23)
        let oh = measure(opt, of, width: W - MARGIN * 2 - 130).height
        draw(ctx, opt, of, ink.copy(alpha: 0.9)!, x: MARGIN + 90, top: y + (boxH - ceil(oh)) / 2,
             width: W - MARGIN * 2 - 130)
        y += boxH + 16
    }

    draw(ctx, "ANSWER IN THE COMMENTS", font(25, .bold), accent,
         x: MARGIN, top: y + 12, width: W - MARGIN * 2, tracking: 3)
    wordmark(ctx, ink, accent)
}

// MARK: - Drive

let args = CommandLine.arguments
guard args.count > 2 else {
    FileHandle.standardError.write("usage: swift Tools/makesocialposts.swift <posts.json> <outdir>\n"
        .data(using: .utf8)!)
    exit(2)
}
let specURL = URL(fileURLWithPath: args[1])
let outDir = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

guard let raw = try? Data(contentsOf: specURL),
      let spec = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
      let posts = spec["posts"] as? [[String: Any]] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!)
    exit(1)
}
W = CGFloat(spec["w"] as? Int ?? 1080)
H = CGFloat(spec["h"] as? Int ?? 1080)

let badgeWht = (spec["badgeWht"] as? String).flatMap(loadImage)
let badgeBlk = (spec["badgeBlk"] as? String).flatMap(loadImage)
if badgeWht == nil { FileHandle.standardError.write("WARNING: white badge missing\n".data(using: .utf8)!) }

let space = CGColorSpace(name: CGColorSpace.sRGB)!
var written: [URL] = []

for p in posts {
    guard let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8,
                              bytesPerRow: 0, space: space,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { continue }
    ctx.setShouldAntialias(true)
    ctx.setAllowsFontSmoothing(true)

    let bg = p["bg"] as? [String] ?? ["#222222", "#111111"]
    let ink = rgb(p["ink"] as? String ?? "#FFFFFF")
    let accent = rgb(p["accent"] as? String ?? "#C0512B")
    fillBackground(ctx, rgb(bg[0]), rgb(bg.count > 1 ? bg[1] : bg[0]))

    let badge: CGImage? = (p["badge"] as? String) == "blk" ? badgeBlk
                        : (p["badge"] as? String) == "wht" ? badgeWht : nil

    switch p["kind"] as? String ?? "" {
    case "rule":    layoutRule(ctx, p, ink, accent)
    case "fact":    layoutFact(ctx, p, ink, accent)
    case "gesture": layoutGesture(ctx, p, ink, accent)
    case "phrase":  layoutPhrase(ctx, p, ink, accent)
    case "shot":    layoutShot(ctx, p, ink, accent, badge)
    case "brand":   layoutBrand(ctx, p, ink, accent, badge)
    case "quiz":    layoutQuiz(ctx, p, ink, accent)
    default:        break
    }

    guard let img = ctx.makeImage() else { continue }
    let id = p["id"] as? String ?? "??"
    let kind = p["kind"] as? String ?? "post"
    let url = outDir.appendingPathComponent("\(id)-\(kind).png")
    if let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
        CGImageDestinationAddImage(dest, img, nil)
        CGImageDestinationFinalize(dest)
        written.append(url)
    }
}

print("rendered \(written.count) posts to \(outDir.path)")

// MARK: - Contact sheet
//
// Fifty files in a Finder window is not a review surface. One sheet is, and it is also the only way
// to see the thing that actually matters for a profile: whether the set has colour rhythm, or
// whether eleven dark cards happen to land in a row.

let cols = 5
let cell = 380
let gap = 18
let pad = 44
let labelH = 34
let rows = (written.count + cols - 1) / cols
let sheetW = pad * 2 + cols * cell + (cols - 1) * gap
let sheetH = pad * 2 + rows * (cell + labelH) + (rows - 1) * gap

if let sheet = CGContext(data: nil, width: sheetW, height: sheetH, bitsPerComponent: 8,
                         bytesPerRow: 0, space: space,
                         bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) {
    sheet.setFillColor(rgb("#0E0B09"))
    sheet.fill(CGRect(x: 0, y: 0, width: sheetW, height: sheetH))

    let savedW = W, savedH = H
    W = CGFloat(sheetW); H = CGFloat(sheetH)

    for (i, url) in written.enumerated() {
        guard let img = loadImage(url.path) else { continue }
        let c = i % cols, r = i / cols
        let x = CGFloat(pad + c * (cell + gap))
        let top = CGFloat(pad + r * (cell + labelH + gap))
        sheet.saveGState()
        sheet.addPath(roundedRect(CGRect(x: x, y: H - top - CGFloat(cell),
                                         width: CGFloat(cell), height: CGFloat(cell)), 16))
        sheet.clip()
        sheet.draw(img, in: CGRect(x: x, y: H - top - CGFloat(cell),
                                   width: CGFloat(cell), height: CGFloat(cell)))
        sheet.restoreGState()
        let name = url.deletingPathExtension().lastPathComponent
        draw(sheet, name, font(19, .medium), rgb("#8E8378"),
             x: x, top: top + CGFloat(cell) + 9, width: CGFloat(cell), align: .center)
    }

    W = savedW; H = savedH
    if let img = sheet.makeImage() {
        let url = outDir.appendingPathComponent("00-ALL-50-GRID.png")
        if let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, img, nil)
            CGImageDestinationFinalize(dest)
            print("contact sheet: \(url.path)  \(sheetW)x\(sheetH)")
        }
    }
}

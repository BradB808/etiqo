// makereels5 renders the device set described by reels5.json.
//
//   swiftc -O Tools/ollie.swift Tools/scenes.swift Tools/reels5/main.swift -o /tmp/reels5
//
// Twenty reels whose job is to show the app and carry the App Store badge. The risk with a set
// like this is twenty identical phones on twenty coloured fields, so the device is staged eight
// different ways — square on, tilted, turned in space, doubled, held, orbited by flags, dropped
// into a drawn scene, and cropped so close the screen fills the frame.

import AVFoundation
import AppKit
import CoreGraphics
import CoreText

let FPS: Int32 = 30
let FRAMES = 186
let TSAFE: CGFloat = 260
let BSAFE: CGFloat = 1560

typealias R5 = [String: Any]
func gs(_ r: R5, _ k: String) -> String { r[k] as? String ?? "" }
func cue5(_ f: Int, _ from: Int, _ len: Int) -> CGFloat { min(1, max(0, CGFloat(f - from) / CGFloat(max(1, len)))) }
func back5(_ t: CGFloat) -> CGFloat { let p = min(1, max(0, t)) - 1; return p * p * (2.9 * p + 1.9) + 1 }
func ease5(_ t: CGFloat) -> CGFloat { let p = 1 - min(1, max(0, t)); return 1 - p * p * p }

func fit5(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
          to: CGFloat, gapRatio: CGFloat = 0, track: CGFloat = 0) -> CTFont {
    var size = from
    while size > to {
        let f = sFont(size, w)
        let ps = NSMutableParagraphStyle(); ps.alignment = .center
        ps.lineSpacing = size * gapRatio; ps.lineBreakMode = .byWordWrapping
        let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps, .kern: track])
        let set = CTFramesetterCreateWithAttributedString(a)
        if ceil(CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
            CGSize(width: width, height: 5000), nil).height) <= maxH { return f }
        size -= 2
    }
    return sFont(to, w)
}
func h5(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0, track: CGFloat = 0) -> CGFloat {
    let ps = NSMutableParagraphStyle(); ps.alignment = .center
    ps.lineSpacing = gap; ps.lineBreakMode = .byWordWrapping
    let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps, .kern: track])
    let set = CTFramesetterCreateWithAttributedString(a)
    return ceil(CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
        CGSize(width: width, height: 5000), nil).height) + 2
}

func loadImg(_ p: String) -> CGImage? {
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
func device(_ c: CGContext, _ shot: CGImage?, centre: CGPoint, width: CGFloat, rotation: CGFloat = 0,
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

func badge5(_ c: CGContext, _ img: CGImage?, cy: CGFloat, h: CGFloat, scale: CGFloat) {
    guard let img, scale > 0.02 else { return }
    let hh = h * scale, ww = hh * CGFloat(img.width) / CGFloat(img.height)
    c.draw(img, in: CGRect(x: CW / 2 - ww / 2, y: CH - cy - hh / 2, width: ww, height: hh))
}

// MARK: - Backgrounds

func bgPlain(_ c: CGContext, _ a: CGColor, _ b: CGColor, f: Int) {
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp, colors: [a, b] as CFArray, locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: CH), end: CGPoint(x: 0, y: 0), options: [])
    }
}

func bgSpot(_ c: CGContext, _ a: CGColor, _ b: CGColor, f: Int) {
    bgPlain(c, a, b, f: f)
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    let t = CGFloat(f) / CGFloat(FRAMES)
    if let g = CGGradient(colorsSpace: sp,
                          colors: [oRGB("#FFFFFF", 0.20), oRGB("#FFFFFF", 0)] as CFArray,
                          locations: [0, 1]) {
        c.drawRadialGradient(g, startCenter: CGPoint(x: CW / 2 + sin(t * .pi * 2) * 90,
                                                     y: CH - 780), startRadius: 0,
                             endCenter: CGPoint(x: CW / 2, y: CH - 780), endRadius: 720, options: [])
    }
}

/// Soft out-of-focus discs, the closest a flat renderer gets to bokeh.
func bgBokeh(_ c: CGContext, _ a: CGColor, _ b: CGColor, f: Int) {
    bgPlain(c, a, b, f: f)
    for i in 0..<14 {
        let t = CGFloat(f) * 0.004 + CGFloat(i)
        let x = 90 + sRnd(i * 3) * (CW - 180) + sin(t) * 26
        let y = 200 + sRnd(i * 7) * (CH - 400) + cos(t * 0.8) * 22
        let r = 40 + sRnd(i * 11) * 120
        sEllipse(c, CGPoint(x: x, y: y), r, r, oRGB("#FFFFFF", 0.055))
    }
}

func bgFlags(_ c: CGContext, _ a: CGColor, _ b: CGColor, flags: [String], f: Int) {
    bgPlain(c, a, b, f: f)
    for (i, fl) in flags.enumerated() {
        let at = 6 + i * 4
        let p = back5(cue5(f, at, 22))
        guard p > 0.02 else { continue }
        let ang = CGFloat(i) / CGFloat(max(1, flags.count)) * .pi * 2 + CGFloat(f) * 0.006
        let rad: CGFloat = 430 + sRnd(i) * 120
        let x = CW / 2 + cos(ang) * rad
        let y = 880 + sin(ang) * rad * 0.72
        sGlyph(c, fl, at: CGPoint(x: x, y: y), size: 96 * p, alpha: 0.9,
               rot: sin(CGFloat(f) * 0.05 + CGFloat(i)) * 0.1)
    }
}

/// A simple hand holding the device from below: palm, four fingers behind, thumb over the edge.
func hand(_ c: CGContext, centre: CGPoint, width: CGFloat, alpha: CGFloat) {
    guard alpha > 0.01 else { return }
    c.saveGState(); c.setAlpha(alpha)
    let skin = oRGB("#C98A5E"), skinDk = oRGB("#A96F49")
    sEllipse(c, CGPoint(x: centre.x, y: centre.y + 150), width * 0.46, width * 0.34, skin)
    for i in 0..<4 {
        let fx = centre.x - width * 0.30 + CGFloat(i) * width * 0.20
        sRect(c, CGRect(x: fx - 26, y: centre.y - 40, width: 52, height: 230), 26, skinDk)
    }
    sRect(c, CGRect(x: centre.x + width * 0.34, y: centre.y - 10, width: 58, height: 190), 29, skin)
    c.restoreGState()
}

// MARK: - Templates

func stage(_ c: CGContext, _ r: R5, f: Int, ink: CGColor, accent: CGColor, _ badge: CGImage?) {
    let style = gs(r, "style")
    let shot = (r["image"] as? String).flatMap(loadImg)
    let shot2 = (r["image2"] as? String).flatMap(loadImg)
    let flags = (r["flags"] as? [String]) ?? []
    let bgA = oRGB((r["bg"] as? [String])?[0] ?? "#2A211C")
    let bgB = oRGB((r["bg"] as? [String])?[1] ?? "#14120F")

    switch style {
    case "flags":  bgFlags(c, bgA, bgB, flags: flags, f: f)
    case "spot", "closeup", "turn": bgSpot(c, bgA, bgB, f: f)
    case "bokeh", "duo", "hand": bgBokeh(c, bgA, bgB, f: f)
    // The cabin and the market are pale and busy, and a light headline drawn over either of them
    // disappears. Both start BELOW the type instead of behind it.
    case "plane":  bgPlain(c, bgA, bgB, f: f); scenePlane(c, frame: f, top: 640, height: 820)
    case "market": bgPlain(c, bgA, bgB, f: f); sceneMarket(c, frame: f, top: 640, height: 820)
    default:       bgPlain(c, bgA, bgB, f: f)
    }

    // Headline first, so the device can be placed against the space that is left.
    let head = gs(r, "headline")
    let hf = fit5(head, .heavy, width: 920, maxH: 250, from: 86, to: 46, gapRatio: 0.02, track: -1.3)
    let hh = h5(head, hf, width: 920, gap: CTFontGetSize(hf) * 0.02, track: -1.3)
    let hp = back5(cue5(f, 2, 20))
    let headTop = TSAFE - 40
    if hp > 0.02 {
        c.saveGState(); c.setAlpha(min(1, hp))
        sText(c, head, hf, ink, cx: CW / 2, top: headTop + (1 - ease5(cue5(f, 2, 20))) * 22,
              width: 920, gap: CTFontGetSize(hf) * 0.02, track: -1.3)
        c.restoreGState()
    }
    var y = headTop + hh + 16
    let sub = gs(r, "line1")
    if !sub.isEmpty {
        let p = ease5(cue5(f, 16, 20))
        c.saveGState(); c.setAlpha(p)
        sText(c, sub, sFont(37, .medium), ink.copy(alpha: 0.78)!, cx: CW / 2, top: y, width: 900)
        c.restoreGState()
        y += 60
    }

    let rise = ease5(cue5(f, 24, 34))
    let float = sin(CGFloat(f) * 0.05) * 9
    let devTop = y + 40
    let avail = BSAFE - 110 - devTop
    let dw: CGFloat = min(470, avail * 0.46)
    let cy = devTop + avail / 2 + (1 - rise) * 360 + float

    switch style {
    case "straight", "spot", "bokeh", "plain":
        device(c, shot, centre: CGPoint(x: CW / 2, y: cy), width: dw, alpha: rise)
    case "tilt":
        device(c, shot, centre: CGPoint(x: CW / 2, y: cy), width: dw,
               rotation: -0.13 + sin(CGFloat(f) * 0.03) * 0.012, alpha: rise)
    case "turn":
        device(c, shot, centre: CGPoint(x: CW / 2, y: cy), width: dw * 1.06,
               rotation: 0.07, turn: 0.85, alpha: rise)
    case "duo":
        device(c, shot2 ?? shot, centre: CGPoint(x: CW / 2 - 130, y: cy - 30), width: dw * 0.84,
               rotation: -0.19, turn: 0.5, alpha: rise * 0.92)
        device(c, shot, centre: CGPoint(x: CW / 2 + 120, y: cy + 40), width: dw * 0.9,
               rotation: 0.09, alpha: ease5(cue5(f, 40, 30)))
    case "hand":
        hand(c, centre: CGPoint(x: CW / 2, y: cy + dw * 1.02), width: dw, alpha: rise)
        device(c, shot, centre: CGPoint(x: CW / 2, y: cy), width: dw * 0.92,
               rotation: 0.05, alpha: rise)
    case "flags":
        device(c, shot, centre: CGPoint(x: CW / 2, y: cy), width: dw,
               rotation: sin(CGFloat(f) * 0.028) * 0.02, alpha: rise)
    case "closeup":
        // Cropped hard: the screen fills the frame and runs off the bottom edge.
        device(c, shot, centre: CGPoint(x: CW / 2, y: devTop + 520), width: 760,
               rotation: -0.05, alpha: rise, cropTop: 0.34)
    case "plane", "market":
        device(c, shot, centre: CGPoint(x: CW / 2, y: 1070), width: 340,
               rotation: 0.06, alpha: rise)
    default:
        device(c, shot, centre: CGPoint(x: CW / 2, y: cy), width: dw, alpha: rise)
    }

    if r["ollie"] != nil {
        ollie(c, feet: CGPoint(x: 176, y: BSAFE - 30), scale: 0.5 * back5(cue5(f, 56, 22)),
              expr: .delighted, pose: .presentRight, canvasHeight: CH)
    }
    badge5(c, badge, cy: BSAFE + 34, h: 84, scale: back5(cue5(f, 112, 24)))
}

// MARK: - Driver

let av = CommandLine.arguments
guard av.count > 2 else { FileHandle.standardError.write("usage: <spec> <outdir>\n".data(using: .utf8)!); exit(2) }
let outDir = URL(fileURLWithPath: av[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
guard let raw = try? Data(contentsOf: URL(fileURLWithPath: av[1])),
      let spec = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
      let reels = spec["reels"] as? [R5] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!); exit(1)
}
let badgeImg = (spec["badgeWht"] as? String).flatMap(loadImg)
let csp = CGColorSpace(name: CGColorSpace.sRGB)!
let only5: Set<String>? = ProcessInfo.processInfo.environment["ONLY"]
    .map { Set($0.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }) }

var n = 0
for r in reels {
    let id = gs(r, "id"), style = gs(r, "style")
    if let only5, !only5.contains(id) { continue }
    let url = outDir.appendingPathComponent("\(id)-\(style).mp4")
    try? FileManager.default.removeItem(at: url)
    guard let w = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { continue }
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(CW), AVVideoHeightKey: Int(CH),
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000,
                                          AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
    input.expectsMediaDataInRealTime = false
    let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input,
        sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                                      kCVPixelBufferWidthKey as String: Int(CW),
                                      kCVPixelBufferHeightKey as String: Int(CH)])
    w.add(input); w.startWriting(); w.startSession(atSourceTime: .zero)
    let ink = oRGB(gs(r, "ink").isEmpty ? "#FFF6EC" : gs(r, "ink"))
    let accent = oRGB(gs(r, "accent").isEmpty ? "#F5883F" : gs(r, "accent"))
    var frame = 0
    while frame < FRAMES {
        guard input.isReadyForMoreMediaData else { usleep(1200); continue }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
        guard let buf = pb else { break }
        CVPixelBufferLockBaseAddress(buf, [])
        guard let c = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(CW), height: Int(CH),
                                bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buf),
                                space: csp, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                                        CGBitmapInfo.byteOrder32Big.rawValue) else { break }
        c.setShouldAntialias(true)
        stage(c, r, f: frame, ink: ink, accent: accent, badgeImg)
        CVPixelBufferUnlockBaseAddress(buf, [])
        ad.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: FPS))
        frame += 1
    }
    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    w.finishWriting { sem.signal() }; sem.wait()
    if w.status == .completed { n += 1 }
    else { FileHandle.standardError.write("FAILED \(id): \(String(describing: w.error))\n".data(using: .utf8)!) }
}
print("rendered \(n) reels to \(outDir.path)")

// makereels4 renders the scene set described by reels4.json.
//
//   swiftc -O Tools/ollie.swift Tools/scenes.swift Tools/reels4/main.swift -o /tmp/reels4
//   /tmp/reels4 "<dir>/reels4.json" "<dir>"
//
// Set four is the variety pass. Ollie appears in a minority of these on purpose; the rest are
// carried by a drawn place — a cabin, a table, a departure board, a passport being stamped, an
// entryway, a market — or by the flags themselves, which are the one piece of artwork Etiqo
// already owns two hundred of.

import AVFoundation
import AppKit
import CoreGraphics
import CoreText

let FPS: Int32 = 30
let FRAMES = 198
let TOPSAFE: CGFloat = 250
let BOTSAFE: CGFloat = 1580

func mFit(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
          to: CGFloat, gapRatio: CGFloat = 0, track: CGFloat = 0) -> CTFont {
    var size = from
    while size > to {
        let f = sFont(size, w)
        let ps = NSMutableParagraphStyle(); ps.alignment = .center
        ps.lineSpacing = size * gapRatio; ps.lineBreakMode = .byWordWrapping
        let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps, .kern: track])
        let set = CTFramesetterCreateWithAttributedString(a)
        let z = CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
                                                             CGSize(width: width, height: 5000), nil)
        if ceil(z.height) <= maxH { return f }
        size -= 2
    }
    return sFont(to, w)
}

func mH(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0, track: CGFloat = 0) -> CGFloat {
    let ps = NSMutableParagraphStyle(); ps.alignment = .center
    ps.lineSpacing = gap; ps.lineBreakMode = .byWordWrapping
    let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps, .kern: track])
    let set = CTFramesetterCreateWithAttributedString(a)
    return ceil(CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
        CGSize(width: width, height: 5000), nil).height) + 2
}

func mCue(_ f: Int, _ from: Int, _ len: Int) -> CGFloat {
    min(1, max(0, CGFloat(f - from) / CGFloat(max(1, len))))
}
func mBack(_ t: CGFloat) -> CGFloat { let p = min(1, max(0, t)) - 1; return p * p * (2.9 * p + 1.9) + 1 }
func mEase(_ t: CGFloat) -> CGFloat { let p = 1 - min(1, max(0, t)); return 1 - p * p * p }

typealias R4 = [String: Any]
func g(_ r: R4, _ k: String) -> String { r[k] as? String ?? "" }

func chipTop(_ c: CGContext, _ s: String, _ ink: CGColor, f: Int) {
    guard !s.isEmpty else { return }
    let p = mBack(mCue(f, 2, 16))
    let font = sFont(34, .bold)
    let ps = NSMutableParagraphStyle(); ps.alignment = .center
    let a = NSAttributedString(string: s, attributes: [.font: font, .paragraphStyle: ps, .kern: 3])
    let wide = ceil(CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(a), []).width) + 70
    let box = CGRect(x: CW / 2 - wide / 2, y: TOPSAFE - 96, width: wide, height: 72)
    c.saveGState()
    c.translateBy(x: CW / 2, y: CH - box.midY); c.scaleBy(x: p, y: p)
    c.translateBy(x: -CW / 2, y: -(CH - box.midY))
    sRect(c, box, 36, oRGB("#000000", 0.42))
    sText(c, s, font, ink, cx: CW / 2, top: box.minY + 16, width: wide, track: 3)
    c.restoreGState()
}

func markBottom(_ c: CGContext, _ ink: CGColor, f: Int) {
    sText(c, "ETIQO", sFont(30, .heavy), ink.copy(alpha: mEase(mCue(f, 12, 22)) * 0.75)!,
          cx: CW / 2, top: BOTSAFE + 66, width: 600, track: 7)
}

/// Headline block that always sits above `bottomLimit`, so scene and copy never collide.
func headBlock(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor,
               top: CGFloat, at: Int, maxH: CGFloat = 300) -> CGFloat {
    let head = g(r, "headline")
    guard !head.isEmpty else { return top }
    let hf = mFit(head, .heavy, width: 920, maxH: maxH, from: 88, to: 44, gapRatio: 0.02, track: -1.3)
    let hh = mH(head, hf, width: 920, gap: CTFontGetSize(hf) * 0.02, track: -1.3)
    let p = mBack(mCue(f, at, 22))
    guard p > 0.02 else { return top + hh + 26 }
    c.saveGState(); c.setAlpha(min(1, p))
    sText(c, head, hf, ink, cx: CW / 2, top: top + (1 - mEase(mCue(f, at, 22))) * 22, width: 920,
          gap: CTFontGetSize(hf) * 0.02, track: -1.3)
    c.restoreGState()
    return top + hh + 26
}

func bodyBlock(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, top: CGFloat, at: Int,
               maxH: CGFloat = 200) {
    let body = g(r, "line1")
    guard !body.isEmpty else { return }
    let bf = mFit(body, .medium, width: 900, maxH: maxH, from: 41, to: 27, gapRatio: 0.24)
    let bh = mH(body, bf, width: 900, gap: CTFontGetSize(bf) * 0.24)
    let p = mEase(mCue(f, at, 26))
    guard p > 0.01 else { return }
    c.saveGState(); c.setAlpha(p)
    sText(c, body, bf, ink.copy(alpha: 0.86)!, cx: CW / 2,
          top: min(top, BOTSAFE - bh) + (1 - p) * 18, width: 900, gap: CTFontGetSize(bf) * 0.24)
    c.restoreGState()
}

func badgeDraw(_ c: CGContext, _ img: CGImage?, centreY: CGFloat, h: CGFloat, scale: CGFloat) {
    guard let img, scale > 0.02 else { return }
    let hh = h * scale, ww = hh * CGFloat(img.width) / CGFloat(img.height)
    c.draw(img, in: CGRect(x: CW / 2 - ww / 2, y: CH - centreY - hh / 2, width: ww, height: hh))
}

func loadPNG(_ p: String) -> CGImage? {
    let u = URL(fileURLWithPath: p)
    if p.lowercased().hasSuffix(".svg") {
        guard let ns = NSImage(contentsOf: u) else { return nil }
        var rr = CGRect(x: 0, y: 0, width: ns.size.width * 10, height: ns.size.height * 10)
        return ns.cgImage(forProposedRect: &rr, context: nil, hints: nil)
    }
    guard let s = CGImageSourceCreateWithURL(u as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(s, 0, nil)
}

// MARK: - Templates

func tPlane(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor, _ badge: CGImage?) {
    scenePlane(c, frame: f, top: TOPSAFE - 40, height: 900)
    var y = TOPSAFE + 900
    y = headBlock(c, r, f: f, ink: ink, accent: accent, top: y, at: 24)
    bodyBlock(c, r, f: f, ink: ink, top: y + 10, at: 66)
    if r["badge"] != nil { badgeDraw(c, badge, centreY: BOTSAFE + 10, h: 78, scale: mBack(mCue(f, 116, 22))) }
    if r["ollie"] != nil {
        ollie(c, feet: CGPoint(x: CW - 190, y: TOPSAFE + 880), scale: 0.5 * mBack(mCue(f, 40, 22)),
              expr: .happy, pose: .wave, canvasHeight: CH)
    }
}

func tTable(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor) {
    var y = headBlock(c, r, f: f, ink: ink, accent: accent, top: TOPSAFE - 30, at: 4, maxH: 250)
    let props = (r["props"] as? [String]) ?? ["plate", "cutlery", "glass"]
    sceneTable(c, frame: f, top: y + 20, height: 760, props: props, cue: mCue(f, 40, 30),
               cloth: oRGB(g(r, "cloth").isEmpty ? "#EDE3D2" : g(r, "cloth")))
    y += 20 + 760
    bodyBlock(c, r, f: f, ink: ink, top: y + 30, at: 104)
}

func tBoard(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor) {
    var y = sceneBoard(c, frame: f, top: TOPSAFE + 20, word: g(r, "word"), settleFrom: 54)
    y = headBlock(c, r, f: f, ink: ink, accent: accent, top: y + 60, at: 86)
    bodyBlock(c, r, f: f, ink: ink, top: y + 14, at: 118)
}

func tStamp(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor) {
    var y = headBlock(c, r, f: f, ink: ink, accent: accent, top: TOPSAFE - 30, at: 4, maxH: 240)
    y = sceneStamp(c, frame: f, top: y + 20, impactAt: 64, markText: g(r, "word"), accent: accent)
    bodyBlock(c, r, f: f, ink: ink, top: y + 60, at: 96)
}

func tDoor(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor) {
    var y = headBlock(c, r, f: f, ink: ink, accent: accent, top: TOPSAFE - 30, at: 4, maxH: 240)
    sceneDoorway(c, frame: f, top: y + 16, height: 880, shoesOff: f > 78)
    y += 16 + 880
    bodyBlock(c, r, f: f, ink: ink, top: y + 26, at: 100)
}

func tFlagWall(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor) {
    let flags = (r["flags"] as? [String]) ?? []
    let hi = (r["highlight"] as? NSNumber)?.intValue ?? -1
    var y = sceneFlagWall(c, frame: f, top: TOPSAFE + 30, flags: flags,
                          cols: (r["cols"] as? NSNumber)?.intValue ?? 5, highlight: hi,
                          revealFrom: 8)
    y = headBlock(c, r, f: f, ink: ink, accent: accent, top: y + 60, at: 70)
    bodyBlock(c, r, f: f, ink: ink, top: y + 16, at: 108)
}

func tMap(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor) {
    sceneMap(c, frame: f, top: TOPSAFE - 30, height: 780,
             flags: (r["flags"] as? [String]) ?? [], drawFrom: 14)
    var y = TOPSAFE - 30 + 780
    y = headBlock(c, r, f: f, ink: ink, accent: accent, top: y + 44, at: 86)
    bodyBlock(c, r, f: f, ink: ink, top: y + 14, at: 120)
}

func tMarket(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor) {
    sceneMarket(c, frame: f, top: TOPSAFE - 40, height: 820)
    var y = TOPSAFE - 40 + 820
    y = headBlock(c, r, f: f, ink: ink, accent: accent, top: y + 44, at: 22)
    bodyBlock(c, r, f: f, ink: ink, top: y + 14, at: 76)
}

func tPhone(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor, _ badge: CGImage?) {
    var y = headBlock(c, r, f: f, ink: ink, accent: accent, top: TOPSAFE - 60, at: 2, maxH: 230)
    let sub = g(r, "line1")
    if !sub.isEmpty {
        let p = mEase(mCue(f, 14, 20))
        c.saveGState(); c.setAlpha(p)
        sText(c, sub, sFont(37, .medium), ink.copy(alpha: 0.78)!, cx: CW / 2, top: y, width: 900)
        c.restoreGState()
        y += 62
    }
    if let path = r["image"] as? String, let shot = loadPNG(path) {
        let rise = mEase(mCue(f, 22, 34))
        let devW: CGFloat = 430, bez: CGFloat = 13
        let sw = devW - bez * 2, sh = sw * CGFloat(shot.height) / CGFloat(shot.width)
        let dh = sh + bez * 2
        let yy = y + 24 + (1 - rise) * 380 + sin(CGFloat(f) * 0.05) * 9
        let x = CW / 2 - devW / 2
        c.saveGState(); c.setAlpha(rise)
        c.setShadow(offset: CGSize(width: 0, height: -22), blur: 52,
                    color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.5))
        c.setFillColor(oRGB("#3A322C"))
        c.addPath(CGPath(roundedRect: CGRect(x: x, y: CH - yy - dh, width: devW, height: dh),
                         cornerWidth: 54, cornerHeight: 54, transform: nil))
        c.fillPath(); c.restoreGState()
        c.saveGState(); c.setAlpha(rise)
        c.addPath(CGPath(roundedRect: CGRect(x: x + bez, y: CH - yy - dh + bez, width: sw, height: sh),
                         cornerWidth: 43, cornerHeight: 43, transform: nil))
        c.clip()
        c.draw(shot, in: CGRect(x: x + bez, y: CH - yy - dh + bez, width: sw, height: sh))
        c.restoreGState()
    }
    if r["ollie"] != nil {
        ollie(c, feet: CGPoint(x: 180, y: BOTSAFE - 20), scale: 0.55 * mBack(mCue(f, 60, 22)),
              expr: .delighted, pose: .presentRight, canvasHeight: CH)
    }
    badgeDraw(c, badge, centreY: BOTSAFE + 20, h: 80, scale: mBack(mCue(f, 122, 22)))
}

func tOllie(_ c: CGContext, _ r: R4, f: Int, ink: CGColor, accent: CGColor) {
    let spinning = f < 76
    ollie(c, feet: CGPoint(x: CW / 2, y: TOPSAFE + 620), scale: 1.3,
          expr: spinning ? .neutral : .delighted, pose: spinning ? .idle : .armsUp,
          spin: mEase(mCue(f, 4, 72)) * .pi * 8, canvasHeight: CH)
    var y = headBlock(c, r, f: f, ink: ink, accent: accent, top: TOPSAFE + 690, at: 80)
    bodyBlock(c, r, f: f, ink: ink, top: y + 16, at: 112)
}

// MARK: - Driver

let argv = CommandLine.arguments
guard argv.count > 2 else { FileHandle.standardError.write("usage: <spec> <outdir>\n".data(using: .utf8)!); exit(2) }
let outDir = URL(fileURLWithPath: argv[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
guard let raw = try? Data(contentsOf: URL(fileURLWithPath: argv[1])),
      let spec = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
      let reels = spec["reels"] as? [R4] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!); exit(1)
}
let badgeImg = (spec["badgeWht"] as? String).flatMap(loadPNG)
let cspace = CGColorSpace(name: CGColorSpace.sRGB)!
let onlyIDs: Set<String>? = ProcessInfo.processInfo.environment["ONLY"]
    .map { Set($0.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }) }

var count = 0
for r in reels {
    let id = g(r, "id"), tpl = g(r, "tpl")
    if let onlyIDs, !onlyIDs.contains(id) { continue }
    let url = outDir.appendingPathComponent("\(id)-\(tpl).mp4")
    try? FileManager.default.removeItem(at: url)
    guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { continue }
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(CW), AVVideoHeightKey: Int(CH),
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000,
                                          AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
    input.expectsMediaDataInRealTime = false
    let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input,
        sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                                      kCVPixelBufferWidthKey as String: Int(CW),
                                      kCVPixelBufferHeightKey as String: Int(CH)])
    writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)

    let bg = r["bg"] as? [String] ?? ["#2A211C", "#14120F"]
    let ink = oRGB(g(r, "ink").isEmpty ? "#FFF6EC" : g(r, "ink"))
    let accent = oRGB(g(r, "accent").isEmpty ? "#F5883F" : g(r, "accent"))

    var frame = 0
    while frame < FRAMES {
        guard input.isReadyForMoreMediaData else { usleep(1200); continue }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
        guard let buf = pb else { break }
        CVPixelBufferLockBaseAddress(buf, [])
        guard let c = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(CW), height: Int(CH),
                                bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buf),
                                space: cspace, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                                           CGBitmapInfo.byteOrder32Big.rawValue) else { break }
        c.setShouldAntialias(true)
        if let gr = CGGradient(colorsSpace: cspace,
                               colors: [oRGB(bg[0]), oRGB(bg.count > 1 ? bg[1] : bg[0])] as CFArray,
                               locations: [0, 1]) {
            c.drawLinearGradient(gr, start: CGPoint(x: 0, y: CH), end: CGPoint(x: 0, y: 0), options: [])
        }
        switch tpl {
        case "plane":    tPlane(c, r, f: frame, ink: ink, accent: accent, badgeImg)
        case "table":    tTable(c, r, f: frame, ink: ink, accent: accent)
        case "board":    tBoard(c, r, f: frame, ink: ink, accent: accent)
        case "stamp":    tStamp(c, r, f: frame, ink: ink, accent: accent)
        case "door":     tDoor(c, r, f: frame, ink: ink, accent: accent)
        case "flagwall": tFlagWall(c, r, f: frame, ink: ink, accent: accent)
        case "map":      tMap(c, r, f: frame, ink: ink, accent: accent)
        case "market":   tMarket(c, r, f: frame, ink: ink, accent: accent)
        case "phone":    tPhone(c, r, f: frame, ink: ink, accent: accent, badgeImg)
        case "ollie":    tOllie(c, r, f: frame, ink: ink, accent: accent)
        default: break
        }
        // Country attribution is composited on afterwards by Tools/addcountrytags.py, which can
        // draw a vector flag and sits higher up the frame. Two chips is one too many.
        if tpl != "phone" && tpl != "plane" { markBottom(c, ink, f: frame) }
        CVPixelBufferUnlockBaseAddress(buf, [])
        ad.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: FPS))
        frame += 1
    }
    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }; sem.wait()
    if writer.status == .completed { count += 1 }
    else { FileHandle.standardError.write("FAILED \(id): \(String(describing: writer.error))\n".data(using: .utf8)!) }
}
print("rendered \(count) reels to \(outDir.path)")

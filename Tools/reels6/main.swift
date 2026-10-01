// makereels6: the art-first set.
//
//   swiftc -O Tools/ollie.swift Tools/people.swift Tools/scenes.swift Tools/reels6/main.swift -o /tmp/reels6
//
// The earlier sets are headline-first: big type at the top, a picture underneath, a caption below.
// That is a poster with a keyframe. This set inverts it — the artwork fills the frame and the words
// drop to a subtitle bar, which is how the reels the client pointed at are actually built. The
// consequence is that the FRAME has to carry the idea on its own, so every template here is two
// characters doing something to each other, or one face big enough to read across a room.

import AVFoundation
import AppKit
import CoreGraphics
import CoreText

let FPS: Int32 = 30
let FRAMES = 192

typealias R6 = [String: Any]
func g6(_ r: R6, _ k: String) -> String { r[k] as? String ?? "" }
func c6(_ f: Int, _ from: Int, _ len: Int) -> CGFloat { min(1, max(0, CGFloat(f - from) / CGFloat(max(1, len)))) }
func b6(_ t: CGFloat) -> CGFloat { let p = min(1, max(0, t)) - 1; return p * p * (2.9 * p + 1.9) + 1 }
func e6(_ t: CGFloat) -> CGFloat { let p = 1 - min(1, max(0, t)); return 1 - p * p * p }
func w6(_ t: CGFloat, _ a: CGFloat, _ cyc: CGFloat = 4) -> CGFloat {
    let x = min(1, max(0, t)); return sin(x * .pi * 2 * cyc) * a * (1 - x)
}
func blink6(_ f: Int) -> CGFloat { let m = f % 104; return m < 5 ? sin(CGFloat(m) / 5 * .pi) : 0 }

func fit6(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
          to: CGFloat, gapRatio: CGFloat = 0) -> CTFont {
    var size = from
    while size > to {
        let f = sFont(size, w)
        let ps = NSMutableParagraphStyle(); ps.alignment = .center
        ps.lineSpacing = size * gapRatio; ps.lineBreakMode = .byWordWrapping
        let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps])
        let set = CTFramesetterCreateWithAttributedString(a)
        if ceil(CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
            CGSize(width: width, height: 4000), nil).height) <= maxH { return f }
        size -= 2
    }
    return sFont(to, w)
}
func hh6(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0) -> CGFloat {
    let ps = NSMutableParagraphStyle(); ps.alignment = .center
    ps.lineSpacing = gap; ps.lineBreakMode = .byWordWrapping
    let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps])
    let set = CTFramesetterCreateWithAttributedString(a)
    return ceil(CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
        CGSize(width: width, height: 4000), nil).height) + 2
}

/// The subtitle bar. Small type on a dark plate at the bottom — the art is the post, this is the
/// caption on it, and it never grows past a third of the frame.
func subtitle(_ c: CGContext, _ line: String, _ sub: String, f: Int, accent: CGColor) {
    guard !line.isEmpty else { return }
    let p = e6(c6(f, 96, 22))
    guard p > 0.01 else { return }
    let lf = fit6(line, .heavy, width: 880, maxH: 220, from: 68, to: 40, gapRatio: 0.03)
    let lh = hh6(line, lf, width: 880, gap: CTFontGetSize(lf) * 0.03)
    var boxH = lh + 76
    var sh: CGFloat = 0
    var sf = sFont(34, .medium)
    if !sub.isEmpty {
        sf = fit6(sub, .medium, width: 840, maxH: 130, from: 34, to: 25, gapRatio: 0.22)
        sh = hh6(sub, sf, width: 840, gap: CTFontGetSize(sf) * 0.22)
        boxH += sh + 18
    }
    let top = CH - 300 - boxH
    c.saveGState(); c.setAlpha(p)
    sRect(c, CGRect(x: 60, y: top + (1 - p) * 26, width: CW - 120, height: boxH), 40,
          oRGB("#120E0B", 0.82))
    sRect(c, CGRect(x: 60, y: top + (1 - p) * 26, width: CW - 120, height: 10), 5, accent)
    sText(c, line, lf, oRGB("#FFF6EC"), cx: CW / 2, top: top + 44 + (1 - p) * 26, width: 880,
          gap: CTFontGetSize(lf) * 0.03)
    if !sub.isEmpty {
        sText(c, sub, sf, oRGB("#FFF6EC", 0.72), cx: CW / 2, top: top + 44 + lh + 18 + (1 - p) * 26,
              width: 840, gap: CTFontGetSize(sf) * 0.22)
    }
    c.restoreGState()
}

func chip6(_ c: CGContext, _ s: String, f: Int) {
    guard !s.isEmpty else { return }
    let p = b6(c6(f, 2, 16))
    let font = sFont(34, .bold)
    let a = NSAttributedString(string: s, attributes: [.font: font, .kern: 3])
    let wide = ceil(CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(a), []).width) + 70
    let box = CGRect(x: CW / 2 - wide / 2, y: 150, width: wide, height: 72)
    c.saveGState()
    c.translateBy(x: CW / 2, y: CH - box.midY); c.scaleBy(x: p, y: p)
    c.translateBy(x: -CW / 2, y: -(CH - box.midY))
    sRect(c, box, 36, oRGB("#000000", 0.5))
    sText(c, s, font, oRGB("#FFF6EC"), cx: CW / 2, top: box.minY + 16, width: wide, track: 3)
    c.restoreGState()
}

/// A ground plane, so the cast is standing on something rather than floating.
func ground(_ c: CGContext, y: CGFloat, near: CGColor, far: CGColor) {
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: y), 0, far)
    sRect(c, CGRect(x: 0, y: y, width: CW, height: CH - y), 0, near)
    sRect(c, CGRect(x: 0, y: y, width: CW, height: 12), 0, oRGB("#000000", 0.14))
}

func hairFor(_ s: String) -> Hair {
    switch s { case "bun": return .bun; case "long": return .long; case "curly": return .curly
    case "cap": return .cap; case "bald": return .bald; default: return .short }
}
func poseFor(_ s: String) -> Pose {
    switch s { case "bow": return .bow; case "wave": return .wave; case "offerRight": return .offerRight
    case "offerLeft": return .offerLeft; case "palms": return .palmsTogether; case "recoil": return .recoil
    case "point": return .point; case "armsUp": return .armsUp; case "hips": return .handsHips
    default: return .idle }
}

// MARK: - Templates

/// Ollie's face at close-crop size. The expression IS the post.
func tFace(_ c: CGContext, _ r: R6, f: Int, accent: CGColor) {
    let turn = f >= 84
    let e: OllieExpr = turn ? (g6(r, "end") == "shocked" ? .shocked
                              : g6(r, "end") == "worried" ? .worried : .delighted)
                            : (g6(r, "start") == "thinking" ? .thinking : .neutral)
    // Scaled and positioned so the sphere overfills the frame; this is a portrait crop, not a
    // character standing in a field.
    let pop = 1 + w6(c6(f, 84, 26), 0.05, 2)
    ollie(c, feet: CGPoint(x: CW / 2 + sin(CGFloat(f) * 0.02) * 12, y: 1560),
          scale: 3.5 * pop, expr: e, pose: .idle,
          lean: turn ? w6(c6(f, 84, 30), 0.05) : 0, blink: blink6(f),
          look: CGPoint(x: sin(CGFloat(f) * 0.03) * 0.3, y: 0),
          spin: CGFloat(f) * 0.004, limbs: false, shadow: false, canvasHeight: CH)
}

/// Two people greeting each other, the correct way, full width.
func tGreet(_ c: CGContext, _ r: R6, f: Int, accent: CGColor) {
    ground(c, y: 1180, near: oRGB(g6(r, "floor").isEmpty ? "#6B4B31" : g6(r, "floor")),
           far: oRGB("#00000000"))
    let a = r["a"] as? [String: Any] ?? [:]
    let b = r["b"] as? [String: Any] ?? [:]
    let inA = b6(c6(f, 6, 24)), inB = b6(c6(f, 18, 24))
    let act = c6(f, 62, 26)
    let poseA = f > 62 ? poseFor(g6(r, "greet")) : .idle
    let poseB = f > 70 ? poseFor(g6(r, "greet")) : .idle
    let dx = (1 - e6(c6(f, 6, 26))) * 300

    person(c, feet: CGPoint(x: 330 - dx, y: 1180 + (1 - inA) * 60), scale: 1.28,
           skin: a["skin"] as? String ?? SKINS[1], hair: hairFor(a["hair"] as? String ?? "short"),
           hairColour: a["hairC"] as? String ?? HAIRS[0], shirt: a["shirt"] as? String ?? SHIRTS[0],
           pose: poseA, blink: blink6(f), brow: 0, canvasHeight: CH)
    person(c, feet: CGPoint(x: CW - 330 + dx, y: 1180 + (1 - inB) * 60), scale: 1.28,
           skin: b["skin"] as? String ?? SKINS[3], hair: hairFor(b["hair"] as? String ?? "bun"),
           hairColour: b["hairC"] as? String ?? HAIRS[1], shirt: b["shirt"] as? String ?? SHIRTS[2],
           pose: poseB, flip: true, blink: blink6(f + 40), canvasHeight: CH)

    if let flag = r["flag"] as? String, act > 0.1 {
        sGlyph(c, flag, at: CGPoint(x: CW / 2, y: 560 - e6(act) * 40), size: 150 * b6(act))
    }
}

/// Two diners, one of whom gets it wrong and is quietly noticed.
func tTableTwo(_ c: CGContext, _ r: R6, f: Int, accent: CGColor) {
    let a = r["a"] as? [String: Any] ?? [:]
    let b = r["b"] as? [String: Any] ?? [:]
    let wrongAt = 66
    person(c, feet: CGPoint(x: 300, y: 1240), scale: 1.12,
           skin: a["skin"] as? String ?? SKINS[0], hair: hairFor(a["hair"] as? String ?? "short"),
           hairColour: a["hairC"] as? String ?? HAIRS[0], shirt: a["shirt"] as? String ?? SHIRTS[0],
           pose: f > wrongAt ? .offerRight : .idle, blink: blink6(f), canvasHeight: CH)
    person(c, feet: CGPoint(x: CW - 300, y: 1240), scale: 1.12,
           skin: b["skin"] as? String ?? SKINS[3], hair: hairFor(b["hair"] as? String ?? "long"),
           hairColour: b["hairC"] as? String ?? HAIRS[2], shirt: b["shirt"] as? String ?? SHIRTS[4],
           pose: f > wrongAt ? .recoil : .idle, flip: true,
           blink: blink6(f + 30), mouthOpen: f > wrongAt + 6,
           brow: f > wrongAt ? 1 : 0, canvasHeight: CH)
    // The table is drawn LAST and low, so the diners sit behind it rather than on it.
    sceneTable(c, frame: f, top: 1140, height: 620,
               props: (r["props"] as? [String]) ?? ["plate", "glass", "cutlery"],
               cue: c6(f, wrongAt, 24), cloth: oRGB(g6(r, "cloth").isEmpty ? "#EDE3D2" : g6(r, "cloth")))
}

/// One enormous flag. Nothing else.
func tBigFlag(_ c: CGContext, _ r: R6, f: Int, accent: CGColor) {
    let flag = g6(r, "flag")
    let p = b6(c6(f, 4, 30))
    let drift = sin(CGFloat(f) * 0.022) * 18
    sGlyph(c, flag, at: CGPoint(x: CW / 2 + drift, y: 760), size: 900 * p,
           rot: sin(CGFloat(f) * 0.018) * 0.03)
    if let more = r["flags"] as? [String] {
        for (i, fl) in more.enumerated() {
            let at = 40 + i * 8
            let q = b6(c6(f, at, 22))
            guard q > 0.02 else { continue }
            let ang = -0.9 + CGFloat(i) * 0.42
            sGlyph(c, fl, at: CGPoint(x: CW / 2 + cos(ang) * 470, y: 760 + sin(ang) * 470),
                   size: 120 * q, alpha: 0.95, rot: sin(CGFloat(f) * 0.05 + CGFloat(i)) * 0.08)
        }
    }
}

/// A vendor and a customer, under the awnings.
func tStreet(_ c: CGContext, _ r: R6, f: Int, accent: CGColor) {
    sceneMarket(c, frame: f, top: 120, height: 1080)
    let a = r["a"] as? [String: Any] ?? [:]
    let b = r["b"] as? [String: Any] ?? [:]
    person(c, feet: CGPoint(x: 290, y: 1290), scale: 1.16,
           skin: a["skin"] as? String ?? SKINS[2], hair: hairFor(a["hair"] as? String ?? "cap"),
           hairColour: a["hairC"] as? String ?? HAIRS[0], shirt: a["shirt"] as? String ?? SHIRTS[4],
           pose: f > 58 ? .offerRight : .idle, blink: blink6(f), canvasHeight: CH)
    person(c, feet: CGPoint(x: CW - 300, y: 1300), scale: 1.2,
           skin: b["skin"] as? String ?? SKINS[0], hair: hairFor(b["hair"] as? String ?? "long"),
           hairColour: b["hairC"] as? String ?? HAIRS[1], shirt: b["shirt"] as? String ?? SHIRTS[2],
           pose: f > 70 ? .offerLeft : .idle, flip: true, blink: blink6(f + 50), canvasHeight: CH)
}

/// Somebody at the door, taking their shoes off.
func tDoorstep(_ c: CGContext, _ r: R6, f: Int, accent: CGColor) {
    sceneDoorway(c, frame: f, top: 120, height: 1150, shoesOff: f > 74)
    let a = r["a"] as? [String: Any] ?? [:]
    person(c, feet: CGPoint(x: 300, y: 1300), scale: 1.2,
           skin: a["skin"] as? String ?? SKINS[1], hair: hairFor(a["hair"] as? String ?? "bun"),
           hairColour: a["hairC"] as? String ?? HAIRS[0], shirt: a["shirt"] as? String ?? SHIRTS[0],
           pose: f > 74 ? .wave : .idle, lean: f > 40 && f < 74 ? 0.16 : 0,
           blink: blink6(f), canvasHeight: CH)
}

// MARK: - Driver

let av6 = CommandLine.arguments
guard av6.count > 2 else { FileHandle.standardError.write("usage: <spec> <outdir>\n".data(using: .utf8)!); exit(2) }
let od = URL(fileURLWithPath: av6[2])
try? FileManager.default.createDirectory(at: od, withIntermediateDirectories: true)
guard let raw = try? Data(contentsOf: URL(fileURLWithPath: av6[1])),
      let spec = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
      let reels = spec["reels"] as? [R6] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!); exit(1)
}
let sp6 = CGColorSpace(name: CGColorSpace.sRGB)!
let only6: Set<String>? = ProcessInfo.processInfo.environment["ONLY"]
    .map { Set($0.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }) }

var made6 = 0
for r in reels {
    let id = g6(r, "id"), tpl = g6(r, "tpl")
    if let only6, !only6.contains(id) { continue }
    let url = od.appendingPathComponent("\(id)-\(tpl).mp4")
    try? FileManager.default.removeItem(at: url)
    guard let w = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { continue }
    let inp = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(CW), AVVideoHeightKey: Int(CH),
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000,
                                          AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
    inp.expectsMediaDataInRealTime = false
    let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: inp,
        sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                                      kCVPixelBufferWidthKey as String: Int(CW),
                                      kCVPixelBufferHeightKey as String: Int(CH)])
    w.add(inp); w.startWriting(); w.startSession(atSourceTime: .zero)
    let bg = r["bg"] as? [String] ?? ["#2A211C", "#14120F"]
    let accent = oRGB(g6(r, "accent").isEmpty ? "#F5883F" : g6(r, "accent"))
    var frame = 0
    while frame < FRAMES {
        guard inp.isReadyForMoreMediaData else { usleep(1200); continue }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
        guard let buf = pb else { break }
        CVPixelBufferLockBaseAddress(buf, [])
        guard let c = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(CW), height: Int(CH),
                                bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buf),
                                space: sp6, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                                        CGBitmapInfo.byteOrder32Big.rawValue) else { break }
        c.setShouldAntialias(true)
        if let gr = CGGradient(colorsSpace: sp6,
                               colors: [oRGB(bg[0]), oRGB(bg.count > 1 ? bg[1] : bg[0])] as CFArray,
                               locations: [0, 1]) {
            c.drawLinearGradient(gr, start: CGPoint(x: 0, y: CH), end: CGPoint(x: 0, y: 0), options: [])
        }
        switch tpl {
        case "face":     tFace(c, r, f: frame, accent: accent)
        case "greet":    tGreet(c, r, f: frame, accent: accent)
        case "tabletwo": tTableTwo(c, r, f: frame, accent: accent)
        case "bigflag":  tBigFlag(c, r, f: frame, accent: accent)
        case "street":   tStreet(c, r, f: frame, accent: accent)
        case "doorstep": tDoorstep(c, r, f: frame, accent: accent)
        default: break
        }
        // Country attribution is composited on afterwards by Tools/addcountrytags.py.
        subtitle(c, g6(r, "headline"), g6(r, "line1"), f: frame, accent: accent)
        CVPixelBufferUnlockBaseAddress(buf, [])
        ad.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: FPS))
        frame += 1
    }
    inp.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    w.finishWriting { sem.signal() }; sem.wait()
    if w.status == .completed { made6 += 1 }
    else { FileHandle.standardError.write("FAILED \(id): \(String(describing: w.error))\n".data(using: .utf8)!) }
}
print("rendered \(made6) reels to \(od.path)")

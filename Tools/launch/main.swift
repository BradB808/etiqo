// makelaunch: a thirty-second Etiqo launch film.
//
//   swiftc -O Tools/scenes.swift Tools/artkit.swift Tools/ollie.swift Tools/flags.swift \
//          Tools/device.swift Tools/launch/main.swift -o launch
//   launch <out.mp4> <badge.svg> <shotdir>
//
// Not a template and not a slideshow. Eight sections with an actual arc — the world arrives, it
// becomes the mascot, the problem is stated, three real rules fly past, the product appears, the
// promise lands, the brand signs off — cross-dissolved into one continuous piece.
//
// Everything is drawn: fifty vector flags, the mascot, the phone carrying real app captures, and
// Apple's own badge. Nothing is stock and nothing is generated, so it costs nothing to re-cut.

import AVFoundation
import AppKit
import CoreGraphics
import CoreText

let FPS: Int32 = 30
let DUR = 900                      // 30 seconds

// Section boundaries in frames. Kept in one table so the edit can be re-timed in one place.
let S1 = 0,   S2 = 96,  S3 = 168, S4 = 276, S5 = 420, S6 = 540, S7 = 702, S8 = 810

func q(_ f: Int, _ from: Int, _ len: Int) -> CGFloat {
    min(1, max(0, CGFloat(f - from) / CGFloat(max(1, len))))
}
func ease(_ t: CGFloat) -> CGFloat { let p = 1 - min(1, max(0, t)); return 1 - p * p * p }
func easeIO(_ t: CGFloat) -> CGFloat {
    let x = min(1, max(0, t)); return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
}
func back(_ t: CGFloat, _ o: CGFloat = 2.0) -> CGFloat {
    let p = min(1, max(0, t)) - 1; return p * p * ((o + 1) * p + o) + 1
}
func wob(_ t: CGFloat, _ a: CGFloat, _ c: CGFloat = 4) -> CGFloat {
    let x = min(1, max(0, t)); return sin(x * .pi * 2 * c) * a * (1 - x)
}

/// A section's own alpha, with a short dissolve at each end so nothing hard-cuts.
func band(_ f: Int, _ from: Int, _ to: Int, fade: Int = 14) -> CGFloat {
    if f < from - fade || f > to + fade { return 0 }
    let inA = q(f, from - fade, fade)
    let outA = 1 - q(f, to, fade)
    return min(inA, outA)
}

func fit(_ s: String, _ w: NSFont.Weight, width: CGFloat, maxH: CGFloat, from: CGFloat,
         to: CGFloat, gapRatio: CGFloat = 0) -> CTFont {
    var size = from
    while size > to {
        let f = sFont(size, w)
        if hgt(s, f, width: width, gap: size * gapRatio) <= maxH { return f }
        size -= 2
    }
    return sFont(to, w)
}
func hgt(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0) -> CGFloat {
    let ps = NSMutableParagraphStyle(); ps.alignment = .center
    ps.lineSpacing = gap; ps.lineBreakMode = .byWordWrapping
    let a = NSAttributedString(string: s, attributes: [.font: f, .paragraphStyle: ps])
    let set = CTFramesetterCreateWithAttributedString(a)
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 60_000), transform: nil)
    let fr = CTFramesetterCreateFrame(set, CFRangeMake(0, 0), path, nil)
    guard let lines = CTFrameGetLines(fr) as? [CTLine], !lines.isEmpty else { return 0 }
    var o = [CGPoint](repeating: .zero, count: lines.count)
    CTFrameGetLineOrigins(fr, CFRangeMake(0, 0), &o)
    var asc: CGFloat = 0, desc: CGFloat = 0
    CTLineGetTypographicBounds(lines[0], &asc, nil, nil)
    CTLineGetTypographicBounds(lines[lines.count - 1], nil, &desc, nil)
    return ceil((o[0].y + asc) - (o[lines.count - 1].y - desc)) + 2
}

/// Every country the vector flag table actually covers, so nothing falls back to theme bands.
let FILM_FLAGS = ["Switzerland", "Philippines", "Mongolia", "Bolivia", "Myanmar", "Armenia",
             "Sri Lanka", "Cuba", "Uruguay", "Latvia", "Paraguay", "Trinidad and Tobago",
             "Israel", "Mali", "Palau", "Croatia", "Congo", "Grenada", "Uzbekistan", "Sudan",
             "Marshall Islands", "Lithuania", "Lesotho", "Argentina", "Bahrain", "Sierra Leone",
             "Taiwan", "Cyprus", "Namibia", "Canada", "Kyrgyzstan", "Botswana", "Hong Kong",
             "Vatican City", "Seychelles", "Dominica", "Saudi Arabia", "Guinea", "Vanuatu",
             "Liechtenstein", "Eswatini", "Syria", "Benin", "Timor-Leste", "United Kingdom",
             "Zambia", "Haiti", "Afghanistan", "Cape Verde", "Pakistan"]

let DEEP = oRGB("#150D09")
let INK = oRGB("#FFF6EC")
let WARM = oRGB("#C0512B")

func ground(_ c: CGContext, _ f: Int, top: CGColor, deep: CGColor, spin: CGFloat = 0.0022) {
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp, colors: [top, deep] as CFArray, locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: CH), end: CGPoint(x: 0, y: 0), options: [])
    }
    aRays(c, at: CGPoint(x: CW / 2, y: 900), count: 26, radius: 1600,
          colour: oRGB("#FFFFFF", 0.038), spin: CGFloat(f) * spin)
}

@discardableResult
func title(_ c: CGContext, _ s: String, f: Int, at: Int, top: CGFloat, maxH: CGFloat = 480,
           from: CGFloat = 128, to: CGFloat = 58, alpha: CGFloat = 1) -> CGFloat {
    let ft = fit(s, .heavy, width: 920, maxH: maxH, from: from, to: to, gapRatio: 0.04)
    let gap = CTFontGetSize(ft) * 0.04
    let h = hgt(s, ft, width: 920, gap: gap)
    let p = ease(q(f, at, 20))
    c.saveGState(); c.setAlpha(alpha * p)
    c.translateBy(x: 0, y: (1 - p) * -30)
    sText(c, s, ft, INK, cx: CW / 2, top: top, width: 920, gap: gap, track: -2)
    c.restoreGState()
    return top + h
}

func sub(_ c: CGContext, _ s: String, f: Int, at: Int, top: CGFloat, alpha: CGFloat = 1) {
    let ft = fit(s, .semibold, width: 860, maxH: 200, from: 42, to: 30, gapRatio: 0.24)
    let gap = CTFontGetSize(ft) * 0.24
    c.saveGState(); c.setAlpha(alpha * ease(q(f, at, 22)))
    sText(c, s, ft, INK.copy(alpha: 0.86)!, cx: CW / 2, top: top, width: 860, gap: gap)
    c.restoreGState()
}

// MARK: - 1. The world arrives

func sec1(_ c: CGContext, _ f: Int, _ a: CGFloat) {
    c.saveGState(); c.setAlpha(a)
    // Rows of flags sweep in from alternating sides and decelerate — 200 countries, arriving.
    for row in 0..<7 {
        let y = 300 + CGFloat(row) * 210
        let dir: CGFloat = row % 2 == 0 ? 1 : -1
        let p = easeIO(q(f, 6 + row * 5, 62))
        for i in 0..<7 {
            let idx = (row * 7 + i) % FILM_FLAGS.count
            let x = CW / 2 + (CGFloat(i) - 3) * 175
            let ox = dir * (1 - p) * 1500
            vFlagAt(c, FILM_FLAGS[idx], centre: CGPoint(x: x + ox, y: y), height: 96, corner: 8)
        }
    }
    c.restoreGState()
}

// MARK: - 2. The world becomes the mascot

func sec2(_ c: CGContext, _ f: Int, _ a: CGFloat) {
    let p = easeIO(q(f, S2, 60))
    c.saveGState(); c.setAlpha(a)
    // The grid collapses toward the centre and shrinks away; the mascot rises through it.
    for row in 0..<7 {
        let y0 = 300 + CGFloat(row) * 210
        for i in 0..<7 {
            let idx = (row * 7 + i) % FILM_FLAGS.count
            let x0 = CW / 2 + (CGFloat(i) - 3) * 175
            let x = x0 + (CW / 2 - x0) * p
            let y = y0 + (940 - y0) * p
            let h = 96 * (1 - p * 0.94)
            guard h > 2 else { continue }
            c.saveGState(); c.setAlpha(a * (1 - p * 0.85))
            vFlagAt(c, FILM_FLAGS[idx], centre: CGPoint(x: x, y: y), height: h, corner: 4, border: false)
            c.restoreGState()
        }
    }
    let rise = back(q(f, S2 + 34, 40), 1.7)
    if rise > 0.01 {
        c.saveGState(); c.setAlpha(a)
        ollie(c, feet: CGPoint(x: CW / 2, y: 1180), scale: 1.5 * rise, expr: .happy, pose: .wave,
              blink: (f % 96) < 5 ? 1 : 0, rim: INK, canvasHeight: CH)
        c.restoreGState()
    }
    c.restoreGState()
}

// MARK: - 3. The premise

func sec3(_ c: CGContext, _ f: Int, _ a: CGFloat) {
    title(c, "You are going\nsomewhere you\nhave never been", f: f, at: S3, top: 480, alpha: a)
    c.saveGState(); c.setAlpha(a)
    ollie(c, feet: CGPoint(x: CW / 2, y: 1400), scale: 1.2 * ease(q(f, S3 + 10, 24)),
          expr: .happy, pose: .idle, blink: (f % 96) < 5 ? 1 : 0, rim: INK, canvasHeight: CH)
    c.restoreGState()
    sub(c, "Everything about how it goes is decided before you land.", f: f, at: S3 + 40, top: 1470,
        alpha: a)
}

// MARK: - 4. Three real rules, fast

struct Rule { let flag: String; let country: String; let text: String }
let RULES = [
    Rule(flag: "Japan", country: "JAPAN", text: "Never stand your\nchopsticks in rice"),
    Rule(flag: "Sri Lanka", country: "SRI LANKA", text: "A visible Buddha tattoo\ncan stop you at the border"),
    Rule(flag: "Switzerland", country: "SWITZERLAND", text: "Never ask what\nsomeone earns"),
]

func sec4(_ c: CGContext, _ f: Int, _ a: CGFloat) {
    let each = 48
    for (i, r) in RULES.enumerated() {
        let at = S4 + i * each
        let p = q(f, at, each)
        guard p > 0, p < 1.001 else { continue }
        // Each card rushes in from the right, holds, and is thrown left. Speed is the point:
        // these are three of five thousand.
        let inP = back(q(f, at, 16), 1.6)
        let outP = ease(q(f, at + 32, 16))
        let x = CW / 2 + (1 - inP) * 900 - outP * 1500
        let rot = (1 - inP) * 0.28 - outP * 0.34
        let alpha = a * min(1, inP * 2.4) * (1 - outP)
        guard alpha > 0.01 else { continue }

        let tf = fit(r.text, .heavy, width: 700, maxH: 260, from: 74, to: 44, gapRatio: 0.04)
        let gap = CTFontGetSize(tf) * 0.04
        let th = hgt(r.text, tf, width: 700, gap: gap)
        let boxH = 200 + th
        let box = CGRect(x: CW / 2 - 400, y: 700, width: 800, height: boxH)

        c.saveGState(); c.setAlpha(alpha)
        c.translateBy(x: x - CW / 2, y: 0)
        c.translateBy(x: CW / 2, y: CH - box.midY); c.rotate(by: rot)
        c.translateBy(x: -CW / 2, y: -(CH - box.midY))
        aSticker(c, CGPath(roundedRect: CGRect(x: box.minX, y: CH - box.maxY, width: box.width,
                                               height: box.height), cornerWidth: 40,
                           cornerHeight: 40, transform: nil),
                 fill: oRGB("#FFFDF4"), rim: oRGB("#FFFDF4"), width: 2, drop: 18)
        vFlagAt(c, r.flag, centre: CGPoint(x: box.minX + 118, y: box.minY + 86), height: 58,
                corner: 6)
        sText(c, r.country, sFont(28, .heavy), oRGB("#8E8270"), cx: box.minX + 330,
              top: box.minY + 68, width: 340, align: .left, track: 3)
        sText(c, r.text, tf, oRGB("#221913"), cx: CW / 2, top: box.minY + 148, width: 700, gap: gap)
        c.restoreGState()
    }
    // A running tally, so three cards read as a sample of thousands rather than as three facts.
    let n = Int(ease(q(f, S4 + 10, 110)) * 5520)
    c.saveGState(); c.setAlpha(a * ease(q(f, S4 + 10, 24)))
    sText(c, "\(n)", sFont(120, .heavy), INK.copy(alpha: 0.95)!, cx: CW / 2, top: 1180, width: 900,
          track: -3)
    sText(c, "RULES, ACROSS 200 COUNTRIES", sFont(30, .bold), INK.copy(alpha: 0.6)!, cx: CW / 2,
          top: 1330, width: 900, track: 5)
    c.restoreGState()
}

// MARK: - 5. The problem, stated

func sec5(_ c: CGContext, _ f: Int, _ a: CGFloat) {
    title(c, "and nobody\nsays them\nout loud", f: f, at: S5, top: 500, alpha: a)
    // A doorway: arriving somewhere and not knowing the form.
    let arch = CGRect(x: 360, y: 1060, width: 360, height: 440)
    c.saveGState(); c.setAlpha(a * ease(q(f, S5 + 26, 26)))
    aSticker(c, aArchPath(arch), fill: oRGB("#00000000", 0), rim: oRGB("#F0E2C8"), width: 20,
             drop: 10)
    sRect(c, CGRect(x: arch.midX - 8, y: 1290, width: 16, height: 100), 8, oRGB("#E8C36A"))
    c.restoreGState()
}

// MARK: - 6. The product

func sec6(_ c: CGContext, _ f: Int, _ a: CGFloat, _ shots: [CGImage]) {
    let p = back(q(f, S6, 34), 1.5)
    guard p > 0.01 else { return }
    c.saveGState(); c.setAlpha(a)
    // Flags orbit an ellipse behind the phone, back half first so the device sits inside the ring.
    let t = CGFloat(f - S6) * 0.014
    var pts: [(CGFloat, CGFloat, CGFloat, Int)] = []
    for i in 0..<12 {
        let ang = t + CGFloat(i) / 12 * .pi * 2
        pts.append((CW / 2 + cos(ang) * 470, 980 + sin(ang) * 190, sin(ang), i))
    }
    for pt in pts.sorted(by: { $0.2 < $1.2 }) where pt.2 < 0 {
        vFlagAt(c, FILM_FLAGS[(pt.3 * 4) % FILM_FLAGS.count], centre: CGPoint(x: pt.0, y: pt.1),
                height: 62 * (0.78 + 0.22 * (pt.2 + 1)), corner: 5)
    }
    if !shots.isEmpty {
        deviceCycling(c, shots, at: CGFloat(f - S6), hold: 42, centre: CGPoint(x: CW / 2, y: 980),
                      width: 470 * p, rotation: 0, alpha: 1)
    }
    for pt in pts.sorted(by: { $0.2 < $1.2 }) where pt.2 >= 0 {
        vFlagAt(c, FILM_FLAGS[(pt.3 * 4) % FILM_FLAGS.count], centre: CGPoint(x: pt.0, y: pt.1),
                height: 62 * (0.78 + 0.22 * (pt.2 + 1)), corner: 5)
    }
    c.restoreGState()
    title(c, "Every country,\nbefore you land", f: f, at: S6 + 20, top: 340, maxH: 240, from: 84,
          to: 50, alpha: a)
    sub(c, "The rules that matter, and enough of the language to be polite.", f: f, at: S6 + 44,
        top: 1370, alpha: a)
}

// MARK: - 7. The promise

func sec7(_ c: CGContext, _ f: Int, _ a: CGFloat) {
    title(c, "Learn them\nbefore you land", f: f, at: S7, top: 460, maxH: 340, alpha: a)
    c.saveGState(); c.setAlpha(a)
    ollie(c, feet: CGPoint(x: CW / 2, y: 1300), scale: 1.42 * back(q(f, S7 + 14, 26), 1.6),
          expr: .delighted, pose: .armsUp, blink: (f % 96) < 5 ? 1 : 0, rim: INK, canvasHeight: CH)
    c.restoreGState()
    sub(c, "And you stop being the person the room is working around.", f: f, at: S7 + 40,
        top: 1390, alpha: a)
}

// MARK: - 8. Sign off

func sec8(_ c: CGContext, _ f: Int, _ a: CGFloat, _ badge: CGImage?) {
    let p = back(q(f, S8, 24), 1.5)
    c.saveGState(); c.setAlpha(a * min(1, p))
    let wf = sFont(176, .heavy)
    sText(c, "Etiqo", wf, INK, cx: CW / 2, top: 560 + (1 - p) * 30, width: 900, track: -5)
    c.restoreGState()
    sub(c, "Travel etiquette and language for two hundred countries.", f: f, at: S8 + 16, top: 800,
        alpha: a)
    c.saveGState(); c.setAlpha(a)
    ollie(c, feet: CGPoint(x: CW / 2, y: 1290), scale: 1.2 * back(q(f, S8 + 10, 24), 1.6),
          expr: .cheeky, pose: .point, blink: (f % 96) < 5 ? 1 : 0, rim: INK, canvasHeight: CH)
    c.restoreGState()
    if let badge {
        let bp = back(q(f, S8 + 30, 22), 1.4)
        let bh: CGFloat = 132 * bp
        guard bh > 2 else { return }
        let bw = bh * CGFloat(badge.width) / CGFloat(badge.height)
        c.saveGState(); c.setAlpha(a)
        c.draw(badge, in: CGRect(x: CW / 2 - bw / 2, y: CH - 1490 - bh / 2, width: bw, height: bh))
        c.restoreGState()
    }
    // Confetti on the badge landing, not on the wordmark: the badge is the thing to look at.
    let cp = q(f, S8 + 34, 60) * 1.5
    if cp > 0, cp < 1.6 {
        let cols = [oRGB("#F5883F"), oRGB("#FFD166"), oRGB("#2FBF6B"), oRGB("#FFF6EC"),
                    oRGB("#E8622F"), oRGB("#7FC3E8")]
        let tt = cp * 1.5
        for i in 0..<80 {
            let ang = -CGFloat.pi / 2 + (sRnd(i * 3) - 0.5) * 2.8
            let sp = 460 + sRnd(i * 7) * 920
            let x = CW / 2 + cos(ang) * sp * tt
            let y = 1490 + sin(ang) * sp * tt + 1750 * tt * tt
            guard y < CH + 120 else { continue }
            let w = 14 + sRnd(i * 11) * 20
            c.saveGState(); c.setAlpha(a * min(1, (1.6 - cp) * 1.5))
            c.setFillColor(cols[i % cols.count])
            c.translateBy(x: x, y: CH - y); c.rotate(by: sRnd(i * 5) * 6 + tt * 7)
            c.scaleBy(x: 1, y: max(0.15, abs(cos(tt * 6 + sRnd(i * 17) * 6))))
            c.fill(CGRect(x: -w / 2, y: -w / 4, width: w, height: w / 2)); c.restoreGState()
        }
    }
}

// MARK: - Driver

let args = CommandLine.arguments
guard args.count > 3 else {
    FileHandle.standardError.write("usage: <out.mp4> <badge.svg> <shotdir>\n".data(using: .utf8)!)
    exit(2)
}
let outURL = URL(fileURLWithPath: args[1])
let badge = loadImg(args[2])
let shotDir = args[3]
let shots = ["01-explore", "07-brief", "02-learn", "03-lesson", "05-country"]
    .compactMap { loadImg("\(shotDir)/\($0).jpg") }

try? FileManager.default.removeItem(at: outURL)
guard let w = try? AVAssetWriter(outputURL: outURL, fileType: .mp4) else { exit(1) }
let inp = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(CW), AVVideoHeightKey: Int(CH),
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 14_000_000,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
inp.expectsMediaDataInRealTime = false
let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: inp,
    sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
        kCVPixelBufferWidthKey as String: Int(CW), kCVPixelBufferHeightKey as String: Int(CH)])
w.add(inp); w.startWriting(); w.startSession(atSourceTime: .zero)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

var frame = 0
while frame < DUR {
    guard inp.isReadyForMoreMediaData else { usleep(1200); continue }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
    guard let buf = pb else { break }
    CVPixelBufferLockBaseAddress(buf, [])
    guard let c = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(CW),
                            height: Int(CH), bitsPerComponent: 8,
                            bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: space,
                            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                        CGBitmapInfo.byteOrder32Big.rawValue) else { break }
    c.setShouldAntialias(true)

    // The ground warms across the film: near-black at the open, terracotta by the sign-off.
    let warmth = easeIO(q(frame, S3, DUR - S3))
    ground(c, frame, top: aTint(oRGB("#1B1410"), warmth * 0.42), deep: DEEP)
    aHalftone(c, CGRect(x: 0, y: 1250, width: CW, height: 670),
              colour: WARM.copy(alpha: 0.20 + 0.28 * warmth)!, pitch: 30, angle: 0,
              from: 0.05, to: 1.0)

    sec1(c, frame, band(frame, S1, S2 - 10))
    sec2(c, frame, band(frame, S2, S3 - 10))
    sec3(c, frame, band(frame, S3, S4 - 10))
    sec4(c, frame, band(frame, S4, S5 - 10))
    sec5(c, frame, band(frame, S5, S6 - 10))
    sec6(c, frame, band(frame, S6, S7 - 10), shots)
    sec7(c, frame, band(frame, S7, S8 - 10))
    sec8(c, frame, band(frame, S8, DUR), badge)

    CVPixelBufferUnlockBaseAddress(buf, [])
    ad.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: FPS))
    frame += 1
}
inp.markAsFinished()
let sem = DispatchSemaphore(value: 0)
w.finishWriting { sem.signal() }; sem.wait()
print(w.status == .completed ? "wrote \(outURL.path)" : "FAILED: \(String(describing: w.error))")

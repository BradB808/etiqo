// makelaunch2: the Etiqo launch film, cut for energy.
//
//   swiftc -O Tools/scenes.swift Tools/artkit.swift Tools/ollie.swift Tools/flags.swift \
//          Tools/device.swift Tools/launch2/main.swift -o launch2
//
// The first cut was a sequence of scenes that dissolved into one another, which reads as a
// slideshow however good the individual scenes are. This one is built the way a title sequence is:
//
//   - A VIRTUAL CAMERA over everything — constant slow drift, hard punch-ins on beats, and a
//     decaying shake on impacts. Nothing is ever perfectly still.
//   - HARD CUTS on the beat, never a cross-dissolve. Energy comes from the cut.
//   - WHIP transitions with real multi-sample motion blur, so a change of scene is a move rather
//     than a fade.
//   - FLASH frames on the hardest cuts.
//   - TYPE AT SCALE that arrives with overshoot and squash, not opacity.
//
// 24 seconds at 30fps. Every element is drawn — fifty vector flags, the mascot, the phone with
// real app captures, Apple's badge — so a re-cut costs nothing.

import AVFoundation
import AppKit
import CoreGraphics
import CoreText

let FPS: Int32 = 30
let DUR = 720

func q(_ f: Int, _ from: Int, _ len: Int) -> CGFloat {
    min(1, max(0, CGFloat(f - from) / CGFloat(max(1, len))))
}
func ease(_ t: CGFloat) -> CGFloat { let p = 1 - min(1, max(0, t)); return 1 - p * p * p }
func easeIn(_ t: CGFloat) -> CGFloat { let x = min(1, max(0, t)); return x * x * x }
func easeIO(_ t: CGFloat) -> CGFloat {
    let x = min(1, max(0, t)); return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
}
func back(_ t: CGFloat, _ o: CGFloat = 2.4) -> CGFloat {
    let p = min(1, max(0, t)) - 1; return p * p * ((o + 1) * p + o) + 1
}
/// Decaying oscillation — impacts, shakes, rubbery landings.
func spring(_ t: CGFloat, _ amp: CGFloat, _ cycles: CGFloat = 3) -> CGFloat {
    let x = min(1, max(0, t)); return sin(x * .pi * 2 * cycles) * amp * (1 - x) * (1 - x)
}

// MARK: - The cut
//
// Beats are frame numbers. Every visual change lands on one of these, which is what makes the film
// feel scored rather than assembled.

let B = [0, 26, 78, 112, 168, 216, 264, 312, 360, 414, 486, 540, 594, 720]
//       0   1   2    3    4    5    6    7    8    9    10   11   12   end

let INK = oRGB("#FFF6EC")
let WARM = oRGB("#C0512B")

let FILM_FLAGS = ["Switzerland", "Philippines", "Mongolia", "Bolivia", "Myanmar", "Armenia",
                  "Sri Lanka", "Cuba", "Uruguay", "Latvia", "Paraguay", "Trinidad and Tobago",
                  "Israel", "Mali", "Palau", "Croatia", "Congo", "Grenada", "Uzbekistan", "Sudan",
                  "Marshall Islands", "Lithuania", "Lesotho", "Argentina", "Bahrain",
                  "Sierra Leone", "Taiwan", "Cyprus", "Namibia", "Canada", "Kyrgyzstan",
                  "Botswana", "Hong Kong", "Vatican City", "Seychelles", "Dominica",
                  "Saudi Arabia", "Guinea", "Vanuatu", "Liechtenstein", "Eswatini", "Syria",
                  "Benin", "Timor-Leste", "United Kingdom", "Zambia", "Haiti", "Afghanistan",
                  "Cape Verde", "Pakistan"]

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
func wid(_ s: String, _ f: CTFont, track: CGFloat = 0) -> CGFloat {
    let a = NSAttributedString(string: s, attributes: [.font: f, .kern: track])
    return ceil(CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(a), []).width)
}

// MARK: - Virtual camera

struct Cam { var scale: CGFloat = 1; var dx: CGFloat = 0; var dy: CGFloat = 0; var rot: CGFloat = 0 }

/// The camera for a given frame: a slow constant drift so nothing is ever locked off, a punch-in
/// across each shot, and a decaying shake on the frames right after a hard cut.
func camera(_ f: Int) -> Cam {
    var c = Cam()
    // Which shot are we in, and how far through it.
    var shot = 0
    for (i, b) in B.enumerated() where f >= b { shot = i }
    let start = B[min(shot, B.count - 1)]
    let end = B[min(shot + 1, B.count - 1)]
    let p = q(f, start, max(1, end - start))

    // Alternate push-in and pull-back shot to shot so the film breathes.
    let pushes: [CGFloat] = [1.18, 1.10, 1.22, 1.06, 1.14, 1.08, 1.16, 1.16, 1.16, 1.10, 1.20, 1.07, 1.12]
    let zoomTo = pushes[min(shot, pushes.count - 1)]
    let outward = shot % 3 == 2
    c.scale = outward ? zoomTo - (zoomTo - 1) * easeIO(p) : 1 + (zoomTo - 1) * easeIO(p)

    // Constant drift, and a kick on the first frames of every shot.
    c.dx = sin(CGFloat(f) * 0.011) * 16 + spring(q(f, start, 18), 34, 1.5)
    c.dy = cos(CGFloat(f) * 0.009) * 12 + spring(q(f, start, 18), 26, 1.5)
    c.rot = sin(CGFloat(f) * 0.006) * 0.006 + spring(q(f, start, 16), 0.020, 1.5)
    return c
}

func withCamera(_ c: CGContext, _ cam: Cam, _ body: () -> Void) {
    c.saveGState()
    c.translateBy(x: CW / 2 + cam.dx, y: CH / 2 + cam.dy)
    c.rotate(by: cam.rot)
    c.scaleBy(x: cam.scale, y: cam.scale)
    c.translateBy(x: -CW / 2, y: -CH / 2)
    body()
    c.restoreGState()
}

/// Real motion blur: the same content drawn several times along the travel vector at reduced
/// alpha. Expensive, but only a handful of frames per whip actually use it.
func blurred(_ c: CGContext, dx: CGFloat, dy: CGFloat, samples: Int = 7, _ body: () -> Void) {
    guard abs(dx) + abs(dy) > 2 else { body(); return }
    for i in 0..<samples {
        let t = CGFloat(i) / CGFloat(samples - 1) - 0.5
        c.saveGState()
        c.setAlpha(1.0 / CGFloat(samples) * 1.6)
        c.translateBy(x: dx * t, y: dy * t)
        body()
        c.restoreGState()
    }
}

/// Type that arrives by moving, not by fading: overshoot scale plus a vertical squash that settles.
/// `width` is deliberately well inside the frame: the camera pushes in up to 1.22x, so anything
/// sized to the full 1080 is off-screen at the top of a push.
func slam(_ c: CGContext, _ s: String, f: Int, at: Int, cy: CGFloat, width: CGFloat = 840,
          maxH: CGFloat = 620, from: CGFloat = 180, to: CGFloat = 66, col: CGColor = INK,
          track: CGFloat = -4) {
    let p = q(f, at, 14)
    guard p > 0 else { return }
    let ft = fit(s, .heavy, width: width, maxH: maxH, from: from, to: to, gapRatio: 0.02)
    let gap = CTFontGetSize(ft) * 0.02
    let h = hgt(s, ft, width: width, gap: gap)
    let sc = 1 + (1 - ease(p)) * 1.6              // rushes in from oversize
    let sq = 1 + spring(p, 0.16, 2)               // squashes on landing
    c.saveGState()
    c.setAlpha(min(1, p * 4))
    c.translateBy(x: CW / 2, y: CH - cy)
    c.scaleBy(x: sc * sq, y: sc / sq)
    c.translateBy(x: -CW / 2, y: -(CH - cy))
    sText(c, s, ft, col, cx: CW / 2, top: cy - h / 2, width: width, gap: gap, track: track)
    c.restoreGState()
}

func flash(_ c: CGContext, _ f: Int, _ at: Int, _ len: Int = 4, _ col: CGColor = oRGB("#FFF6EC")) {
    let p = q(f, at, len)
    guard p > 0, p < 1 else { return }
    c.saveGState(); c.setAlpha((1 - p) * 0.92)
    c.setFillColor(col); c.fill(CGRect(x: 0, y: 0, width: CW, height: CH))
    c.restoreGState()
}

func ground(_ c: CGContext, _ f: Int, _ top: CGColor, _ deep: CGColor) {
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp, colors: [top, deep] as CFArray, locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: -200, y: CH + 200),
                             end: CGPoint(x: CW + 200, y: -200), options: [])
    }
    aRays(c, at: CGPoint(x: CW / 2, y: 900), count: 30, radius: 1900,
          colour: oRGB("#FFFFFF", 0.05), spin: CGFloat(f) * 0.004)
}

// MARK: - Shots

func shotFlagWall(_ c: CGContext, _ f: Int, _ at: Int) {
    // Flags punch in one at a time on a fast stagger, filling the frame.
    for row in 0..<8 {
        for i in 0..<7 {
            let idx = (row * 7 + i) % FILM_FLAGS.count
            let d = at + (row * 7 + i) / 3
            let p = back(q(f, d, 9), 2.6)
            guard p > 0.02 else { continue }
            let x = CW / 2 + (CGFloat(i) - 3) * 168
            let y = 240 + CGFloat(row) * 200
            c.saveGState()
            c.translateBy(x: x, y: CH - y); c.scaleBy(x: p, y: p); c.translateBy(x: -x, y: -(CH - y))
            vFlagAt(c, FILM_FLAGS[idx], centre: CGPoint(x: x, y: y), height: 92, corner: 7)
            c.restoreGState()
        }
    }
}

func shotCollapse(_ c: CGContext, _ f: Int, _ at: Int) {
    let p = easeIn(q(f, at, 30))
    for row in 0..<8 {
        for i in 0..<7 {
            let idx = (row * 7 + i) % FILM_FLAGS.count
            let x0 = CW / 2 + (CGFloat(i) - 3) * 168
            let y0 = 240 + CGFloat(row) * 200
            let x = x0 + (CW / 2 - x0) * p
            let y = y0 + (900 - y0) * p
            let h = 92 * (1 - p * 0.96)
            guard h > 2 else { continue }
            c.saveGState(); c.setAlpha(1 - p * 0.7)
            vFlagAt(c, FILM_FLAGS[idx], centre: CGPoint(x: x, y: y), height: h, corner: 3,
                    border: false)
            c.restoreGState()
        }
    }
    let rise = back(q(f, at + 22, 22), 2.2)
    if rise > 0.02 {
        ollie(c, feet: CGPoint(x: CW / 2, y: 1240), scale: 1.7 * rise, expr: .delighted,
              pose: .armsUp, blink: (f % 84) < 5 ? 1 : 0, rim: INK, canvasHeight: CH)
    }
}

struct Rule { let flag: String; let country: String; let text: String }
let RULES = [
    Rule(flag: "Japan", country: "JAPAN", text: "Never stand your\nchopsticks in rice"),
    Rule(flag: "Sri Lanka", country: "SRI LANKA", text: "Cover the Buddha tattoo\nbefore you land"),
    Rule(flag: "Switzerland", country: "SWITZERLAND", text: "Never ask what\nsomeone earns"),
]

func shotRule(_ c: CGContext, _ f: Int, _ at: Int, _ r: Rule, _ len: Int) {
    let inP = back(q(f, at, 11), 2.2)
    let outP = easeIn(q(f, at + len - 8, 8))
    guard inP > 0.02, outP < 1 else { return }
    let tf = fit(r.text, .heavy, width: 720, maxH: 280, from: 82, to: 46, gapRatio: 0.04)
    let gap = CTFontGetSize(tf) * 0.04
    let th = hgt(r.text, tf, width: 720, gap: gap)
    let box = CGRect(x: CW / 2 - 420, y: 720, width: 840, height: 210 + th)
    // Rushes in from the right with blur, holds, then whips left with blur.
    let dx = (1 - inP) * 1200 - outP * 1600
    let blur = abs(spring(q(f, at, 11), 90, 0.8)) + outP * 260
    c.saveGState()
    c.setAlpha(min(1, inP * 3) * (1 - outP))
    blurred(c, dx: blur, dy: 0) {
        c.saveGState()
        c.translateBy(x: dx, y: 0)
        c.translateBy(x: CW / 2, y: CH - box.midY)
        c.rotate(by: (1 - inP) * 0.22 - outP * 0.3)
        c.translateBy(x: -CW / 2, y: -(CH - box.midY))
        aSticker(c, CGPath(roundedRect: CGRect(x: box.minX, y: CH - box.maxY, width: box.width,
                                               height: box.height), cornerWidth: 42,
                           cornerHeight: 42, transform: nil),
                 fill: oRGB("#FFFDF4"), rim: oRGB("#FFFDF4"), width: 2, drop: 20)
        vFlagAt(c, r.flag, centre: CGPoint(x: box.minX + 122, y: box.minY + 92), height: 62,
                corner: 6)
        sText(c, r.country, sFont(30, .heavy), oRGB("#8E8270"), cx: box.minX + 397,
              top: box.minY + 72, width: 360, align: .left, track: 3)
        sText(c, r.text, tf, oRGB("#221913"), cx: CW / 2, top: box.minY + 156, width: 720, gap: gap)
        c.restoreGState()
    }
    c.restoreGState()
}

func shotPhone(_ c: CGContext, _ f: Int, _ at: Int, _ shots: [CGImage]) {
    let p = back(q(f, at, 18), 1.9)
    guard p > 0.02, !shots.isEmpty else { return }
    let t = CGFloat(f - at) * 0.03
    var pts: [(CGFloat, CGFloat, CGFloat, Int)] = []
    for i in 0..<14 {
        let ang = t + CGFloat(i) / 14 * .pi * 2
        pts.append((CW / 2 + cos(ang) * 500, 960 + sin(ang) * 210, sin(ang), i))
    }
    for pt in pts.sorted(by: { $0.2 < $1.2 }) where pt.2 < 0 {
        vFlagAt(c, FILM_FLAGS[(pt.3 * 3) % FILM_FLAGS.count], centre: CGPoint(x: pt.0, y: pt.1),
                height: 66 * (0.8 + 0.2 * (pt.2 + 1)), corner: 5)
    }
    deviceCycling(c, shots, at: CGFloat(f - at), hold: 26, centre: CGPoint(x: CW / 2, y: 960),
                  width: 500 * p, rotation: spring(q(f, at, 26), 0.05, 1.5), alpha: 1)
    for pt in pts.sorted(by: { $0.2 < $1.2 }) where pt.2 >= 0 {
        vFlagAt(c, FILM_FLAGS[(pt.3 * 3) % FILM_FLAGS.count], centre: CGPoint(x: pt.0, y: pt.1),
                height: 66 * (0.8 + 0.2 * (pt.2 + 1)), corner: 5)
    }
}

/// The logo jump: overshoot in, then two decaying hops with squash on each landing.
func logoJump(_ c: CGContext, _ f: Int, _ at: Int) {
    let p = q(f, at, 20)
    guard p > 0 else { return }
    let land = back(p, 2.6)
    let hop = f > at + 20 ? abs(spring(q(f, at + 20, 46), 1.0, 2.2)) : 0
    let sq = 1 + spring(p, 0.22, 2) - hop * 0.10
    let ft = sFont(200, .heavy)
    let cy: CGFloat = 560 - hop * 120
    c.saveGState()
    c.setAlpha(min(1, p * 5))
    c.translateBy(x: CW / 2, y: CH - cy)
    c.scaleBy(x: land * sq, y: land / sq)
    c.translateBy(x: -CW / 2, y: -(CH - cy))
    sText(c, "Etiqo", ft, INK, cx: CW / 2, top: cy - 130, width: 1000, track: -6)
    c.restoreGState()
}

func confetti(_ c: CGContext, _ p: CGFloat, at o: CGPoint) {
    guard p > 0, p < 1.7 else { return }
    let cols = [oRGB("#F5883F"), oRGB("#FFD166"), oRGB("#2FBF6B"), INK, oRGB("#E8622F"),
                oRGB("#7FC3E8")]
    let t = p * 1.5
    for i in 0..<110 {
        let ang = -CGFloat.pi / 2 + (sRnd(i * 3) - 0.5) * 3.0
        let sp = 500 + sRnd(i * 7) * 1000
        let x = o.x + cos(ang) * sp * t
        let y = o.y + sin(ang) * sp * t + 1800 * t * t
        guard y < CH + 140 else { continue }
        let w = 15 + sRnd(i * 11) * 22
        c.saveGState(); c.setAlpha(min(1, (1.7 - p) * 1.5))
        c.setFillColor(cols[i % cols.count])
        c.translateBy(x: x, y: CH - y); c.rotate(by: sRnd(i * 5) * 6 + t * 8)
        c.scaleBy(x: 1, y: max(0.15, abs(cos(t * 7 + sRnd(i * 17) * 6))))
        c.fill(CGRect(x: -w / 2, y: -w / 4, width: w, height: w / 2)); c.restoreGState()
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
let appShots = ["01-explore", "07-brief", "02-learn", "03-lesson", "05-country"]
    .compactMap { loadImg("\(shotDir)/\($0).jpg") }

try? FileManager.default.removeItem(at: outURL)
guard let w = try? AVAssetWriter(outputURL: outURL, fileType: .mp4) else { exit(1) }
let inp = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(CW), AVVideoHeightKey: Int(CH),
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 16_000_000,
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
    let f = frame

    // Ground warms across the film and is drawn OUTSIDE the camera, so the frame never shows edges.
    let warmth = easeIO(q(f, 0, DUR))
    ground(c, f, aTint(oRGB("#1A120D"), 0.10 + warmth * 0.34), oRGB("#0E0805"))
    aHalftone(c, CGRect(x: 0, y: 1200, width: CW, height: 720),
              colour: WARM.copy(alpha: 0.18 + 0.30 * warmth)!, pitch: 30, angle: 0,
              from: 0.04, to: 1.0)

    withCamera(c, camera(f)) {
        switch f {
        case B[0]..<B[1]:                                   // 0.0-0.9  logo stab
            logoJump(c, f, B[0] + 2)
        case B[1]..<B[2]:                                   // 0.9-2.6  the world punches in
            shotFlagWall(c, f, B[1])
        case B[2]..<B[3]:                                   // 2.6-3.7  it collapses into the mascot
            shotCollapse(c, f, B[2])
        case B[3]..<B[4]:                                   // 3.7-5.6  200 COUNTRIES
            slam(c, "TWO HUNDRED\nCOUNTRIES", f: f, at: B[3], cy: 880, maxH: 560)
        case B[4]..<B[5]:                                   // 5.6-7.2  5,520 RULES
            let n = Int(ease(q(f, B[4], 34)) * 5520)
            let fmt = NumberFormatter(); fmt.numberStyle = .decimal
            let shown = fmt.string(from: NSNumber(value: n)) ?? "\(n)"
            slam(c, "\(shown)\nRULES", f: f, at: B[4], cy: 880, maxH: 560, col: oRGB("#FFD166"))
        case B[5]..<B[6]:  shotRule(c, f, B[5], RULES[0], B[6] - B[5])
        case B[6]..<B[7]:  shotRule(c, f, B[6], RULES[1], B[7] - B[6])
        case B[7]..<B[8]:  shotRule(c, f, B[7], RULES[2], B[8] - B[7])
        case B[8]..<B[9]:                                   // 12.0-13.8  the problem
            slam(c, "AND NOBODY\nTELLS YOU", f: f, at: B[8], cy: 880, maxH: 560,
                 col: oRGB("#FF8A6B"))
        case B[9]..<B[10]:                                  // 13.8-16.2  the product
            shotPhone(c, f, B[9], appShots)
        case B[10]..<B[11]:                                 // 16.2-18.0  the promise
            slam(c, "LEARN IT\nBEFORE\nYOU LAND", f: f, at: B[10], cy: 860, maxH: 620)
        case B[11]..<B[12]:                                 // 18.0-19.8  the mascot lands it
            let p = back(q(f, B[11], 18), 2.4)
            ollie(c, feet: CGPoint(x: CW / 2, y: 1300), scale: 1.75 * p, expr: .cheeky,
                  pose: .armsUp, blink: (f % 84) < 5 ? 1 : 0, rim: INK, canvasHeight: CH)
            confetti(c, q(f, B[11] + 8, 44) * 1.6, at: CGPoint(x: CW / 2, y: 900))
        default:                                            // 19.8-24.0  sign off
            logoJump(c, f, B[12] + 2)
            let sf = fit("Travel etiquette and language for two hundred countries.", .semibold,
                         width: 800, maxH: 150, from: 40, to: 29, gapRatio: 0.22)
            c.saveGState(); c.setAlpha(ease(q(f, B[12] + 24, 20)))
            sText(c, "Travel etiquette and language for two hundred countries.", sf,
                  INK.copy(alpha: 0.9)!, cx: CW / 2, top: 790, width: 800,
                  gap: CTFontGetSize(sf) * 0.22)
            c.restoreGState()
            ollie(c, feet: CGPoint(x: CW / 2, y: 1300), scale: 0.95 * back(q(f, B[12] + 18, 20), 2.0),
                  expr: .delighted, pose: .point, blink: (f % 84) < 5 ? 1 : 0, rim: INK,
                  canvasHeight: CH)
            if let badge {
                let bp = back(q(f, B[12] + 40, 18), 2.2)
                let bh: CGFloat = 132 * bp
                if bh > 2 {
                    let bw = bh * CGFloat(badge.width) / CGFloat(badge.height)
                    c.draw(badge, in: CGRect(x: CW / 2 - bw / 2, y: CH - 1470 - bh / 2,
                                             width: bw, height: bh))
                }
            }
            confetti(c, q(f, B[12] + 44, 50) * 1.6, at: CGPoint(x: CW / 2, y: 1470))
        }
    }

    // Flash on every hard cut — the frame the eye reads as an edit.
    for b in B.dropFirst().dropLast() { flash(c, f, b, 4) }

    CVPixelBufferUnlockBaseAddress(buf, [])
    ad.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: FPS))
    frame += 1
}
inp.markAsFinished()
let sem = DispatchSemaphore(value: 0)
w.finishWriting { sem.signal() }; sem.wait()
print(w.status == .completed ? "wrote \(outURL.path)" : "FAILED: \(String(describing: w.error))")

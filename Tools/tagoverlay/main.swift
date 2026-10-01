// Renders a transparent country-attribution tag as a full-frame PNG, for compositing onto a
// finished reel with ffmpeg.
//
// Why an overlay rather than a re-render: the reels in the brand folder have been reviewed and
// kept. Re-rendering them from source would also pull in every unrelated change made to the scene
// code since, which is not what was asked for. Compositing changes exactly one thing.
//
//   swiftc -O Tools/scenes.swift Tools/artkit.swift Tools/ollie.swift Tools/flags.swift \
//          Tools/tagoverlay/main.swift -o tagoverlay
//   tagoverlay <out.png> <mode:single|multi> <label> [country-for-vector-flag]

import AppKit
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

func wid(_ s: String, _ f: CTFont, track: CGFloat = 0) -> CGFloat {
    let a = NSAttributedString(string: s, attributes: [.font: f, .kern: track])
    return ceil(CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(a), []).width)
}

let a = CommandLine.arguments
guard a.count >= 4 else {
    FileHandle.standardError.write("usage: <out.png> <single|multi> <label> [country]\n"
                                   .data(using: .utf8)!)
    exit(2)
}
let outURL = URL(fileURLWithPath: a[1])
let mode = a[2]
let label = a[3].uppercased()
let country = a.count > 4 ? a[4] : ""
// Sets built before this tool put their eyebrow chip at different heights. The pill has to land ON
// the old chip to replace it, otherwise the reel ends up with two country labels stacked.
let yTop: CGFloat = a.count > 5 ? CGFloat(Double(a[5]) ?? 112) : 112
// The vector flag table only covers the countries that needed a LARGE flag. In a tag the flag is
// 48px, far below Apple Color Emoji's 160px bitmap strike, so the emoji is perfectly sharp here and
// is a correct fallback. Falling through to a grey rectangle, which is what the first cut did, is
// not — it shipped blank flags for South Korea, Austria, Norway and Bhutan.
let emoji: String = a.count > 6 ? a[6] : ""

let sp = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(data: nil, width: Int(CW), height: Int(CH), bitsPerComponent: 8,
                          bytesPerRow: 0, space: sp,
                          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue |
                                      CGBitmapInfo.byteOrder32Big.rawValue) else { exit(1) }
ctx.setShouldAntialias(true)
ctx.clear(CGRect(x: 0, y: 0, width: CW, height: CH))

// The tag sits where the earlier sets already put their eyebrow chip, so on a reel that has one it
// lands on top of it and replaces it rather than fighting it.
let top: CGFloat = yTop
let h: CGFloat = 80

if mode == "single" {
    let flagH: CGFloat = 52
    let flagW: CGFloat = 60
    var size: CGFloat = 36
    var font = sFont(size, .bold)
    while wid(label, font, track: 3) > 760 && size > 22 {
        size -= 2; font = sFont(size, .bold)
    }
    let tw = wid(label, font, track: 3)
    let padL: CGFloat = 30, gap: CGFloat = 22, padR: CGFloat = 34
    let boxW = padL + flagW + gap + tw + padR
    let box = CGRect(x: CW / 2 - boxW / 2, y: top, width: boxW, height: h)

    sRect(ctx, box, h / 2, oRGB("#000000", 0.58))
    let flagRect = CGRect(x: box.minX + padL, y: box.midY - flagH / 2, width: flagW, height: flagH)
    if !emoji.isEmpty {
        sGlyph(ctx, emoji, at: CGPoint(x: flagRect.midX, y: flagRect.midY - 2), size: 50)
    } else if hasVectorFlag(country) {
        vFlag(ctx, country, in: flagRect, corner: 5)
    }
    let asc = CTFontGetAscent(font)
    sText(ctx, label, font, oRGB("#FFF6EC"), cx: box.minX + padL + flagW + gap + tw / 2,
          top: box.midY - asc * 0.62, width: tw + 40, track: 3)
} else {
    // A rule that spans several countries: name them all rather than pick one.
    var size: CGFloat = 30
    var font = sFont(size, .bold)
    while wid(label, font, track: 2) > 900 && size > 17 {
        size -= 1; font = sFont(size, .bold)
    }
    let tw = wid(label, font, track: 2)
    let boxW = tw + 72
    let box = CGRect(x: CW / 2 - boxW / 2, y: top + 6, width: boxW, height: h - 12)
    sRect(ctx, box, (h - 12) / 2, oRGB("#000000", 0.58))
    let asc = CTFontGetAscent(font)
    sText(ctx, label, font, oRGB("#FFF6EC"), cx: CW / 2, top: box.midY - asc * 0.62,
          width: tw + 40, track: 2)
}

guard let img = ctx.makeImage(),
      let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString,
                                                 1, nil) else { exit(1) }
CGImageDestinationAddImage(dest, img, nil)
CGImageDestinationFinalize(dest)

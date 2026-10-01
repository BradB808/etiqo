// Renders every vector flag onto one sheet so they can be checked by eye.
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let names = ["Switzerland","Philippines","Mongolia","Bolivia","Myanmar","Armenia","Sri Lanka",
             "Cuba","Uruguay","Latvia","Paraguay","Trinidad and Tobago","Israel","Mali","Palau",
             "Croatia","Congo","Grenada","Uzbekistan","Sudan","Marshall Islands","Lithuania",
             "Lesotho","Argentina","Bahrain","Sierra Leone","Taiwan","Cyprus","Namibia","Canada",
             "Kyrgyzstan","Botswana","Hong Kong","Vatican City","Seychelles","Dominica",
             "Saudi Arabia","Guinea","Vanuatu","Liechtenstein","Eswatini","Syria","Benin",
             "Timor-Leste","United Kingdom","Zambia","Haiti","Afghanistan","Cape Verde","Pakistan"]

let cols = 5, cellW: CGFloat = 380, cellH: CGFloat = 300
let rows = (names.count + cols - 1) / cols
let W = Int(cellW * CGFloat(cols)), H = Int(cellH * CGFloat(rows))
let sp = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                    space: sp, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
ctx.setShouldAntialias(true)
ctx.setFillColor(oRGB("#2A2A30")); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

for (i, n) in names.enumerated() {
    let cx = CGFloat(i % cols) * cellW, cy = CGFloat(i / cols) * cellH
    // vFlag works in page coordinates against the global CH, so shift the context per cell.
    ctx.saveGState()
    ctx.translateBy(x: cx, y: CGFloat(H) - cy - CH)
    vFlag(ctx, n, in: CGRect(x: 30, y: 30, width: 300, height: 200), corner: 10)
    sText(ctx, n, sFont(21, .semibold), oRGB("#FFFFFF"), cx: 180, top: 244, width: 340)
    ctx.restoreGState()
}
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
print("wrote \(url.path)")

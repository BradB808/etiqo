// flattenshots.swift strips the alpha channel from simulator screenshots so App Store Connect
// will accept them.
//
// Usage: swift Tools/flattenshots.swift <indir> <outdir>
//
// `xcrun simctl io screenshot` writes RGBA (PNG colour type 6). App Store Connect rejects any
// screenshot that merely HAS an alpha channel with "ERROR ITMS-90717", and it rejects at upload
// rather than at review, so a set that looks perfect on disk fails at the last step of a long day.
// This is the same fix already applied to the app icon in makeicon.swift, and for the same reason.
//
// noneSkipLast writes RGB and leaves the fourth byte unread, which is what makes the output come
// out as colour type 2. Every screenshot pixel is opaque already, so nothing is lost; the channel
// was carrying a rejection risk and no information. The white fill underneath is belt and braces
// for any pixel that turns out not to be.

import AppKit
import CoreGraphics
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count > 2 else {
    FileHandle.standardError.write("usage: swift Tools/flattenshots.swift <indir> <outdir>\n".data(using: .utf8)!)
    exit(2)
}
let inDir = URL(fileURLWithPath: args[1])
let outDir = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let space = CGColorSpace(name: CGColorSpace.sRGB)!
var converted = 0, failed = 0

let files = (try? FileManager.default.contentsOfDirectory(at: inDir, includingPropertiesForKeys: nil))?
    .filter { $0.pathExtension.lowercased() == "png" }
    .sorted { $0.lastPathComponent < $1.lastPathComponent } ?? []

for url in files {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        print("SKIP  \(url.lastPathComponent): unreadable")
        failed += 1
        continue
    }
    let w = image.width, h = image.height
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                              bytesPerRow: 0, space: space,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
        print("SKIP  \(url.lastPathComponent): no context")
        failed += 1
        continue
    }
    ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    ctx.interpolationQuality = .high
    // Drawn at native size, so this is a copy rather than a resample. Rescaling a screenshot is
    // how text goes soft, and soft text in the first three screenshots is what people actually see.
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

    guard let flat = ctx.makeImage() else {
        print("SKIP  \(url.lastPathComponent): no image")
        failed += 1
        continue
    }
    let dst = outDir.appendingPathComponent(url.lastPathComponent)
    guard let sink = CGImageDestinationCreateWithURL(dst as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        print("SKIP  \(url.lastPathComponent): no destination")
        failed += 1
        continue
    }
    CGImageDestinationAddImage(sink, flat, nil)
    if CGImageDestinationFinalize(sink) {
        print("OK    \(url.lastPathComponent)  \(w)x\(h)")
        converted += 1
    } else {
        print("SKIP  \(url.lastPathComponent): write failed")
        failed += 1
    }
}

print("\n\(converted) flattened, \(failed) failed")
exit(failed == 0 ? 0 : 1)

// makeads: ten Instagram adverts.
//
//   swiftc -O Tools/scenes.swift Tools/artkit.swift Tools/ollie.swift Tools/flags.swift \
//          Tools/device.swift Tools/adreels/core.swift Tools/adreels/scenes_*.swift \
//          Tools/adreels/registry.swift Tools/adreels/main.swift -o ads
//
// One scene function per advert, dispatched by name. Shared headline / CTA / badge furniture keeps
// the ten reading as one campaign.

import AVFoundation
import AppKit
import CoreGraphics
import ImageIO

let adArgs = CommandLine.arguments
guard adArgs.count > 2 else {
    FileHandle.standardError.write("usage: <spec.json> <outdir>\n".data(using: .utf8)!); exit(2)
}
let adOut = URL(fileURLWithPath: adArgs[2])
try? FileManager.default.createDirectory(at: adOut, withIntermediateDirectories: true)
guard let raw = try? Data(contentsOf: URL(fileURLWithPath: adArgs[1])),
      let spec = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
      let ads = spec["ads"] as? [AD] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!); exit(1)
}

let adTable = adRegistry()
let adOnly: Set<String>? = ProcessInfo.processInfo.environment["ONLY"]
    .map { Set($0.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }) }
let adSpace = CGColorSpace(name: CGColorSpace.sRGB)!

var adMade = 0, adMissing: [String] = []
for r in ads {
    let id = a8(r, "id"), scene = a8(r, "scene")
    if let adOnly, !adOnly.contains(id) { continue }
    guard let draw = adTable[scene] else { adMissing.append("\(id):\(scene)"); continue }

    // Assets are loaded once per advert, not per frame — a 198-frame reel that decodes a JPEG each
    // frame spends most of its time in ImageIO.
    let shot = loadImg(a8(r, "image"))
    let badge = loadImg(a8(r, "badge"))
    var screens: [CGImage] = []
    if let paths = r["screens"] as? [String] { screens = paths.compactMap { loadImg($0) } }

    let url = adOut.appendingPathComponent("\(id)-\(scene).mp4")
    try? FileManager.default.removeItem(at: url)
    guard let w = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { continue }
    let inp = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(CW), AVVideoHeightKey: Int(CH),
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
    inp.expectsMediaDataInRealTime = false
    let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: inp,
        sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: Int(CW), kCVPixelBufferHeightKey as String: Int(CH)])
    w.add(inp); w.startWriting(); w.startSession(atSourceTime: .zero)

    var frame = 0
    while frame < AD_FRAMES {
        guard inp.isReadyForMoreMediaData else { usleep(1200); continue }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
        guard let buf = pb else { break }
        CVPixelBufferLockBaseAddress(buf, [])
        guard let c = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(CW),
                                height: Int(CH), bitsPerComponent: 8,
                                bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: adSpace,
                                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                            CGBitmapInfo.byteOrder32Big.rawValue) else { break }
        c.setShouldAntialias(true)
        draw(c, r, frame, AdAssets(shot: shot, badge: badge, screens: screens))
        CVPixelBufferUnlockBaseAddress(buf, [])
        ad.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: AD_FPS))
        frame += 1
    }
    inp.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    w.finishWriting { sem.signal() }; sem.wait()
    if w.status == .completed { adMade += 1 }
    else { FileHandle.standardError.write("FAILED \(id): \(String(describing: w.error))\n"
                                          .data(using: .utf8)!) }
}
if !adMissing.isEmpty {
    FileHandle.standardError.write("no scene function for: \(adMissing.joined(separator: ", "))\n"
                                   .data(using: .utf8)!)
}
print("rendered \(adMade) adverts to \(adOut.path)")

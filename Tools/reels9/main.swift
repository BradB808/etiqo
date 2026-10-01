// makereels9: forty one-off scenes, one per country.
//
//   swiftc -O Tools/scenes.swift Tools/artkit.swift Tools/ollie.swift Tools/flags.swift \
//          Tools/reels9/core.swift Tools/reels9/scenes*.swift Tools/reels9/main.swift -o reels9
//
// Set 7 was eleven templates. This set has no templates: every reel is its own scene function,
// because the same mechanic with a different country reads as the same post twice.

import AVFoundation
import AppKit
import CoreGraphics

let args8 = CommandLine.arguments
guard args8.count > 2 else {
    FileHandle.standardError.write("usage: <spec.json> <outdir>\n".data(using: .utf8)!); exit(2)
}
let outDir = URL(fileURLWithPath: args8[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
guard let blob = try? Data(contentsOf: URL(fileURLWithPath: args8[1])),
      let spec = try? JSONSerialization.jsonObject(with: blob) as? [String: Any],
      let reels = spec["reels"] as? [R8] else {
    FileHandle.standardError.write("cannot read spec\n".data(using: .utf8)!); exit(1)
}

let table = sceneRegistry9()
let only: Set<String>? = ProcessInfo.processInfo.environment["ONLY"]
    .map { Set($0.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }) }
let space8 = CGColorSpace(name: CGColorSpace.sRGB)!

var made = 0, missing: [String] = []
for r in reels {
    let id = s8(r, "id"), name = s8(r, "scene")
    if let only, !only.contains(id) { continue }
    guard let draw = table[name] else { missing.append("\(id):\(name)"); continue }

    let url = outDir.appendingPathComponent("\(id)-\(name).mp4")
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
    while frame < FRAMES8 {
        guard inp.isReadyForMoreMediaData else { usleep(1200); continue }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
        guard let buf = pb else { break }
        CVPixelBufferLockBaseAddress(buf, [])
        guard let c = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(CW),
                                height: Int(CH), bitsPerComponent: 8,
                                bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: space8,
                                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue |
                                            CGBitmapInfo.byteOrder32Big.rawValue) else { break }
        c.setShouldAntialias(true)
        draw(c, r, frame)
        CVPixelBufferUnlockBaseAddress(buf, [])
        ad.append(buf, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: FPS8))
        frame += 1
    }
    inp.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    w.finishWriting { sem.signal() }; sem.wait()
    if w.status == .completed { made += 1 }
    else { FileHandle.standardError.write("FAILED \(id): \(String(describing: w.error))\n"
                                          .data(using: .utf8)!) }
}
if !missing.isEmpty {
    FileHandle.standardError.write("no scene function for: \(missing.joined(separator: ", "))\n"
                                   .data(using: .utf8)!)
}
print("rendered \(made) reels to \(outDir.path)")

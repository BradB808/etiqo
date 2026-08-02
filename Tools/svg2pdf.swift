// svg2pdf.swift — renders flag SVGs to vector PDFs and extracts each flag's real color palette.
// Usage: swift Tools/svg2pdf.swift <svgDir> <pdfOutDir> <paletteOutJSON> <id1,id2,...>
import AppKit
import WebKit

let argv = CommandLine.arguments
guard argv.count >= 5 else {
    FileHandle.standardError.write("usage: svg2pdf <svgDir> <pdfOut> <paletteJson> <ids>\n".data(using: .utf8)!)
    exit(2)
}
let svgDir = argv[1]
let pdfDir = argv[2]
let paletteOut = argv[3]
let ids = argv[4].split(separator: ",").map(String.init)

let W: CGFloat = argv.count > 5 ? CGFloat(Double(argv[5]) ?? 640) : 640
let H: CGFloat = argv.count > 6 ? CGFloat(Double(argv[6]) ?? 480) : 480
let fm = FileManager.default
try? fm.createDirectory(atPath: pdfDir, withIntermediateDirectories: true)

struct Swatch { let hex: String; let fraction: Double }

final class Driver: NSObject, WKNavigationDelegate {
    let webView: WKWebView
    var queue: [String]
    var palettes: [String: [Swatch]] = [:]
    var failures: [String] = []
    var current: String = ""
    let total: Int

    init(ids: [String]) {
        let cfg = WKWebViewConfiguration()
        cfg.suppressesIncrementalRendering = true
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: W, height: H), configuration: cfg)
        queue = ids
        total = ids.count
        super.init()
        webView.navigationDelegate = self
        if #available(macOS 12.0, *) { webView.underPageBackgroundColor = .clear }
    }

    func start() { next() }

    func next() {
        guard !queue.isEmpty else { finish(); return }
        current = queue.removeFirst()
        let path = "\(svgDir)/\(current).svg"
        guard let svg = try? String(contentsOfFile: path, encoding: .utf8) else {
            failures.append(current); next(); return
        }
        // Wrap the SVG so it fills exactly 640x480 with no page margin and a transparent page.
        let html = """
        <!doctype html><html><head><meta charset="utf-8">
        <style>
          html,body{margin:0;padding:0;background:transparent;width:\(Int(W))px;height:\(Int(H))px;overflow:hidden}
          svg{display:block;width:\(Int(W))px;height:\(Int(H))px}
        </style></head><body>\(svg)</body></html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }

    func webView(_ wv: WKWebView, didFinish nav: WKNavigation!) {
        // Give the compositor a beat to rasterize complex coats of arms.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in self?.capture() }
    }
    func webView(_ wv: WKWebView, didFail nav: WKNavigation!, withError e: Error) { fail() }
    func webView(_ wv: WKWebView, didFailProvisionalNavigation nav: WKNavigation!, withError e: Error) { fail() }

    func fail() { failures.append(current); next() }

    func capture() {
        let pdfCfg = WKPDFConfiguration()
        pdfCfg.rect = CGRect(x: 0, y: 0, width: W, height: H)
        webView.createPDF(configuration: pdfCfg) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let data):
                try? data.write(to: URL(fileURLWithPath: "\(pdfDir)/\(self.current).pdf"))
                self.snapshotPalette()
            case .failure:
                self.fail()
            }
        }
    }

    func snapshotPalette() {
        let snapCfg = WKSnapshotConfiguration()
        snapCfg.rect = CGRect(x: 0, y: 0, width: W, height: H)
        snapCfg.snapshotWidth = 240
        webView.takeSnapshot(with: snapCfg) { [weak self] image, _ in
            guard let self else { return }
            if let img = image, let sw = Driver.palette(from: img) {
                self.palettes[self.current] = sw
            }
            if (self.total - self.queue.count) % 25 == 0 {
                FileHandle.standardError.write("… \(self.total - self.queue.count)/\(self.total)\n".data(using: .utf8)!)
            }
            self.next()
        }
    }

    /// Buckets pixels into a coarse 3D color grid, returns the dominant swatches by area.
    static func palette(from image: NSImage) -> [Swatch]? {
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
        let w = rep.pixelsWide, h = rep.pixelsHigh
        guard w > 0, h > 0 else { return nil }
        var buckets: [Int: (r: Double, g: Double, b: Double, n: Double)] = [:]
        var counted = 0.0
        for y in 0..<h {
            for x in 0..<w {
                guard let c = rep.colorAt(x: x, y: y) else { continue }
                let rgb = c.usingColorSpace(.sRGB) ?? c
                if rgb.alphaComponent < 0.35 { continue }
                let r = Double(rgb.redComponent) * 255
                let g = Double(rgb.greenComponent) * 255
                let b = Double(rgb.blueComponent) * 255
                // 5 bits per channel of quantization -> 32^3 grid
                let key = (Int(r) >> 3) << 10 | (Int(g) >> 3) << 5 | (Int(b) >> 3)
                var e = buckets[key] ?? (0, 0, 0, 0)
                e.r += r; e.g += g; e.b += b; e.n += 1
                buckets[key] = e
                counted += 1
            }
        }
        guard counted > 0 else { return nil }
        return buckets.values
            .sorted { $0.n > $1.n }
            .prefix(6)
            .map { e in
                let r = Int((e.r / e.n).rounded()), g = Int((e.g / e.n).rounded()), b = Int((e.b / e.n).rounded())
                return Swatch(hex: String(format: "#%02X%02X%02X", r, g, b), fraction: e.n / counted)
            }
    }

    func finish() {
        var out: [String: Any] = [:]
        for (id, sw) in palettes {
            out[id] = sw.map { ["hex": $0.hex, "fraction": (($0.fraction * 10000).rounded() / 10000)] }
        }
        let payload: [String: Any] = ["palettes": out, "failures": failures]
        if let d = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]) {
            try? d.write(to: URL(fileURLWithPath: paletteOut))
        }
        print("done: \(palettes.count) palettes, \(failures.count) failures\(failures.isEmpty ? "" : ": \(failures.joined(separator: ","))")")
        CFRunLoopStop(CFRunLoopGetMain())
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let driver = Driver(ids: ids)
DispatchQueue.main.async { driver.start() }
CFRunLoopRun()
exit(0)

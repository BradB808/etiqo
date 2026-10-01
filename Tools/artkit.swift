// artkit: design vocabulary the earlier reel sets did not have.
//
// No main routine. Compile alongside a renderer.
//
// The first two hundred reels share a look as well as a rhythm: flat vector shapes, a flat ground,
// type over the top. That is a house style, and repeated six times it is a rut. Everything here
// exists to break the FLATNESS rather than the layout — print texture, halftone, isometric depth,
// die-cut sticker edges, postal furniture. A template can pick two or three of these and stop
// looking like the set before it without leaving the brand.
//
// Every routine takes y-DOWN page coordinates and flips internally, matching scenes.swift.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Riso grain
//
// Three noise tiles, generated once and cycled per frame. A single static tile reads as a dirty
// lens; cycling three reads as film. Generating noise per frame would cost two million fills a
// frame, which is why these are cached.

private var _grainCache: [CGImage] = []

/// Set NOGRAIN=1 to render the same reels without print texture, for an A/B against the grained cut.
private let _grainOff = ProcessInfo.processInfo.environment["NOGRAIN"] == "1"

private func makeGrain(_ seed: Int) -> CGImage? {
    let w = 360, h = 640
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                              bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue |
                                          CGBitmapInfo.byteOrder32Big.rawValue),
          let buf = ctx.data else { return nil }
    let p = buf.bindMemory(to: UInt8.self, capacity: w * h * 4)
    var state = UInt64(seed &* 7919 &+ 104729)
    for i in 0..<(w * h) {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let v = UInt8((state >> 33) & 0xFF)
        // Premultiplied: a mid-grey speck at low alpha, so it darkens and lifts in equal measure.
        let a: UInt8 = v < 96 ? 40 : (v > 190 ? 34 : 0)
        let l: UInt8 = v < 96 ? 0 : 34
        p[i * 4 + 0] = a; p[i * 4 + 1] = l; p[i * 4 + 2] = l; p[i * 4 + 3] = l
    }
    return ctx.makeImage()
}

/// Print grain over the whole frame. `f` cycles the tile so the texture boils like film stock.
public func aGrain(_ c: CGContext, _ f: Int, alpha: CGFloat = 0.5) {
    if _grainOff { return }
    if _grainCache.isEmpty { _grainCache = (0..<3).compactMap { makeGrain($0) } }
    guard !_grainCache.isEmpty else { return }
    let img = _grainCache[abs(f / 2) % _grainCache.count]
    c.saveGState()
    c.setAlpha(alpha)
    // Drawn oversized and offset, so the tile seam never sits in the same place twice.
    let ox = (sRnd(f * 13) - 0.5) * 60, oy = (sRnd(f * 29) - 0.5) * 60
    c.draw(img, in: CGRect(x: -40 + ox, y: -40 + oy, width: CW + 80, height: CH + 80))
    c.restoreGState()
}

// MARK: - Halftone
//
// A dot field whose radius falls off across the rect. This is what makes a flat colour block read
// as printed ink rather than as a rectangle, and it costs one fill per dot.

public func aHalftone(_ c: CGContext, _ rect: CGRect, colour: CGColor, pitch: CGFloat = 26,
                      angle: CGFloat = 0.4, from: CGFloat = 1.0, to: CGFloat = 0.0) {
    c.saveGState()
    c.addRect(CGRect(x: rect.minX, y: CH - rect.maxY, width: rect.width, height: rect.height))
    c.clip()
    c.setFillColor(colour)
    let d = max(rect.width, rect.height) * 1.6
    let cx = rect.midX, cy = rect.midY
    let cs = cos(angle), sn = sin(angle)
    var v = -d / 2
    while v < d / 2 {
        var u = -d / 2
        while u < d / 2 {
            let x = cx + u * cs - v * sn
            let y = cy + u * sn + v * cs
            let t = min(1, max(0, (y - rect.minY) / max(1, rect.height)))
            let r = pitch * 0.48 * (from + (to - from) * t)
            if r > 0.4 {
                c.fillEllipse(in: CGRect(x: x - r, y: CH - y - r, width: r * 2, height: r * 2))
            }
            u += pitch
        }
        v += pitch
    }
    c.restoreGState()
}

// MARK: - Patterns
//
// Cheap repeating grounds. A patterned field photographs far better at thumbnail size than a solid
// one, because the eye gets something to catch on before it finds the type.

public enum APat { case dots, chevron, grid, waves, terrazzo, stripes, arcs }

public func aPattern(_ c: CGContext, _ rect: CGRect, _ kind: APat, ink: CGColor, scale: CGFloat = 1,
                     phase: CGFloat = 0) {
    c.saveGState()
    c.addRect(CGRect(x: rect.minX, y: CH - rect.maxY, width: rect.width, height: rect.height))
    c.clip()
    c.setFillColor(ink); c.setStrokeColor(ink)
    switch kind {
    case .dots:
        let p = 70 * scale
        var y = rect.minY - p
        while y < rect.maxY + p {
            var x = rect.minX - p
            while x < rect.maxX + p {
                let off = (Int((y - rect.minY) / p) % 2 == 0) ? 0 : p / 2
                let r = 7 * scale
                c.fillEllipse(in: CGRect(x: x + off + phase - r, y: CH - y - r, width: r * 2, height: r * 2))
                x += p
            }
            y += p
        }
    case .chevron:
        let p = 90 * scale
        c.setLineWidth(10 * scale); c.setLineCap(.round); c.setLineJoin(.round)
        var y = rect.minY - p
        while y < rect.maxY + p * 2 {
            var x = rect.minX - p
            while x < rect.maxX + p {
                c.move(to: CGPoint(x: x, y: CH - y))
                c.addLine(to: CGPoint(x: x + p / 2, y: CH - (y - p / 2.6)))
                c.addLine(to: CGPoint(x: x + p, y: CH - y))
                x += p
            }
            c.strokePath()
            y += p
        }
    case .grid:
        let p = 84 * scale
        c.setLineWidth(4 * scale)
        var x = rect.minX
        while x < rect.maxX { c.move(to: CGPoint(x: x, y: CH - rect.minY))
                             c.addLine(to: CGPoint(x: x, y: CH - rect.maxY)); x += p }
        var y = rect.minY
        while y < rect.maxY { c.move(to: CGPoint(x: rect.minX, y: CH - y))
                              c.addLine(to: CGPoint(x: rect.maxX, y: CH - y)); y += p }
        c.strokePath()
    case .waves:
        let p = 74 * scale
        c.setLineWidth(9 * scale); c.setLineCap(.round)
        var y = rect.minY
        while y < rect.maxY + p {
            c.move(to: CGPoint(x: rect.minX, y: CH - y))
            var x = rect.minX
            while x < rect.maxX {
                c.addCurve(to: CGPoint(x: x + p, y: CH - y),
                           control1: CGPoint(x: x + p * 0.3, y: CH - (y - p * 0.34 + phase.truncatingRemainder(dividingBy: 1))),
                           control2: CGPoint(x: x + p * 0.7, y: CH - (y + p * 0.34)))
                x += p
            }
            c.strokePath()
            y += p
        }
    case .terrazzo:
        for i in 0..<120 {
            let x = rect.minX + sRnd(i * 7) * rect.width
            let y = rect.minY + sRnd(i * 13) * rect.height
            let w = 10 * scale + sRnd(i * 3) * 22 * scale
            c.saveGState(); c.translateBy(x: x, y: CH - y); c.rotate(by: sRnd(i * 11) * 6)
            c.fill(CGRect(x: -w / 2, y: -w / 3.4, width: w, height: w / 1.7)); c.restoreGState()
        }
    case .stripes:
        let p = 58 * scale
        var x = rect.minX - rect.height
        while x < rect.maxX + rect.height {
            c.saveGState(); c.translateBy(x: x + phase, y: 0)
            c.fill(CGRect(x: 0, y: CH - rect.maxY, width: p / 2, height: rect.height))
            c.restoreGState(); x += p
        }
    case .arcs:
        c.setLineWidth(11 * scale); c.setLineCap(.round)
        for i in 0..<9 {
            let r = 90 * scale + CGFloat(i) * 96 * scale
            c.addArc(center: CGPoint(x: rect.midX, y: CH - rect.maxY), radius: r,
                     startAngle: 0.2, endAngle: .pi - 0.2, clockwise: false)
            c.strokePath()
        }
    }
    c.restoreGState()
}

// MARK: - Sunburst

public func aRays(_ c: CGContext, at p: CGPoint, count: Int, radius: CGFloat, colour: CGColor,
                  spin: CGFloat = 0) {
    c.saveGState()
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: spin)
    c.setFillColor(colour)
    let step = CGFloat.pi * 2 / CGFloat(count)
    for i in 0..<count {
        let a = CGFloat(i) * step
        c.move(to: .zero)
        c.addLine(to: CGPoint(x: cos(a) * radius, y: sin(a) * radius))
        c.addLine(to: CGPoint(x: cos(a + step * 0.5) * radius, y: sin(a + step * 0.5) * radius))
        c.closePath(); c.fillPath()
    }
    c.restoreGState()
}

// MARK: - Die-cut sticker
//
// A thick outline plus a soft drop, applied to any path. This is the single cheapest way to make a
// flat shape look like a physical object stuck onto the frame.

public func aSticker(_ c: CGContext, _ path: CGPath, fill: CGColor, rim: CGColor = oRGB("#FFFDF7"),
                     width: CGFloat = 18, drop: CGFloat = 10) {
    c.saveGState()
    if drop > 0 {
        c.saveGState()
        c.translateBy(x: drop * 0.5, y: -drop)
        c.setFillColor(oRGB("#000000", 0.24)); c.addPath(path); c.fillPath()
        c.setStrokeColor(oRGB("#000000", 0.24)); c.setLineWidth(width)
        c.setLineJoin(.round); c.addPath(path); c.strokePath()
        c.restoreGState()
    }
    c.setStrokeColor(rim); c.setLineWidth(width); c.setLineJoin(.round); c.setLineCap(.round)
    c.addPath(path); c.strokePath()
    c.setFillColor(fill); c.addPath(path); c.fillPath()
    c.restoreGState()
}

// MARK: - Isometric
//
// Three faces off one origin. Depth without perspective maths, and it gives the mascot something to
// stand ON rather than in front of.

public func aIsoBlock(_ c: CGContext, top p: CGPoint, w: CGFloat, h: CGFloat, colour: CGColor) {
    let hw = w / 2, hh = w / 4
    func f(_ pts: [CGPoint], _ col: CGColor) {
        c.setFillColor(col); c.move(to: CGPoint(x: pts[0].x, y: CH - pts[0].y))
        for q in pts.dropFirst() { c.addLine(to: CGPoint(x: q.x, y: CH - q.y)) }
        c.closePath(); c.fillPath()
    }
    // Left and right walls shade off the top colour, so one input drives the whole block.
    f([CGPoint(x: p.x - hw, y: p.y + hh), CGPoint(x: p.x - hw, y: p.y + hh + h),
       CGPoint(x: p.x, y: p.y + hh * 2 + h), CGPoint(x: p.x, y: p.y + hh * 2)],
      aShade(colour, 0.62))
    f([CGPoint(x: p.x + hw, y: p.y + hh), CGPoint(x: p.x + hw, y: p.y + hh + h),
       CGPoint(x: p.x, y: p.y + hh * 2 + h), CGPoint(x: p.x, y: p.y + hh * 2)],
      aShade(colour, 0.80))
    f([p, CGPoint(x: p.x + hw, y: p.y + hh), CGPoint(x: p.x, y: p.y + hh * 2),
       CGPoint(x: p.x - hw, y: p.y + hh)], colour)
}

/// Multiply a colour toward black. Used for isometric side faces and pressed states.
public func aShade(_ col: CGColor, _ k: CGFloat) -> CGColor {
    let comp = col.components ?? [0, 0, 0, 1]
    guard comp.count >= 3 else { return col }
    return CGColor(srgbRed: comp[0] * k, green: comp[1] * k, blue: comp[2] * k,
                   alpha: col.alpha)
}

/// Lighten a colour toward white.
public func aTint(_ col: CGColor, _ k: CGFloat) -> CGColor {
    let comp = col.components ?? [0, 0, 0, 1]
    guard comp.count >= 3 else { return col }
    return CGColor(srgbRed: comp[0] + (1 - comp[0]) * k, green: comp[1] + (1 - comp[1]) * k,
                   blue: comp[2] + (1 - comp[2]) * k, alpha: col.alpha)
}

// MARK: - Text on a circle
//
// Per-glyph placement round a radius. Needed for the rubber-stamp and passport-seal designs, which
// are the most recognisably "travel" graphic there is and were missing from every earlier set.

public func aRingText(_ c: CGContext, _ s: String, centre: CGPoint, radius: CGFloat,
                      font: CTFont, colour: CGColor, start: CGFloat = 0,
                      spread: CGFloat = .pi, flip: Bool = false) {
    let chars = Array(s)
    guard !chars.isEmpty else { return }
    c.saveGState()
    c.textMatrix = .identity
    c.translateBy(x: centre.x, y: CH - centre.y)
    // `start` is measured from twelve o'clock, so 0 is a top arc and .pi a bottom one. A NEGATIVE
    // spread runs the glyphs the other way round, which is how a bottom arc reads left-to-right.
    let step = spread / CGFloat(max(1, chars.count - 1))
    for (i, ch) in chars.enumerated() {
        let a = start + CGFloat(i) * step - spread / 2
        let attr = NSAttributedString(string: String(ch), attributes: [.font: font,
                                                                       .foregroundColor: NSColor(cgColor: colour) ?? .white])
        let line = CTLineCreateWithAttributedString(attr)
        let w = CTLineGetTypographicBounds(line, nil, nil, nil)
        c.saveGState()
        // Rotate so the glyph's baseline is tangent to the circle.
        // `flip` turns the glyph on the spot; it must NOT move it to the opposite radius. Negating
        // the translate put the bottom arc's characters on the top of the circle, back to front.
        c.rotate(by: -a)
        c.translateBy(x: 0, y: radius)
        if flip { c.rotate(by: .pi) }
        c.textPosition = CGPoint(x: -CGFloat(w) / 2,
                                 y: flip ? -CTFontGetAscent(font) * 0.86 : -CTFontGetAscent(font) * 0.86)
        CTLineDraw(line, c)
        c.restoreGState()
    }
    c.restoreGState()
}

// MARK: - Postal furniture

/// A postage stamp with a real perforated edge, punched by drawing the ground colour back over it.
public func aStamp(_ c: CGContext, _ rect: CGRect, paper: CGColor, ground: CGColor,
                   teeth: CGFloat = 26) {
    let r = CGRect(x: rect.minX, y: CH - rect.maxY, width: rect.width, height: rect.height)
    c.setFillColor(paper); c.fill(r)
    c.setFillColor(ground)
    var x = rect.minX
    while x <= rect.maxX {
        c.fillEllipse(in: CGRect(x: x - teeth / 2, y: r.minY - teeth / 2, width: teeth, height: teeth))
        c.fillEllipse(in: CGRect(x: x - teeth / 2, y: r.maxY - teeth / 2, width: teeth, height: teeth))
        x += teeth * 1.5
    }
    var y = rect.minY
    while y <= rect.maxY {
        c.fillEllipse(in: CGRect(x: r.minX - teeth / 2, y: CH - y - teeth / 2, width: teeth, height: teeth))
        c.fillEllipse(in: CGRect(x: r.maxX - teeth / 2, y: CH - y - teeth / 2, width: teeth, height: teeth))
        y += teeth * 1.5
    }
}

/// A scalloped rubber-stamp ring, drawn as an outline so it can sit over anything.
public func aStampRing(_ c: CGContext, at p: CGPoint, radius: CGFloat, colour: CGColor,
                       width: CGFloat = 9) {
    c.saveGState()
    c.setStrokeColor(colour); c.setLineWidth(width)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - radius, y: CH - p.y - radius,
                                       width: radius * 2, height: radius * 2), transform: nil))
    c.strokePath()
    let inner = radius - width * 2.6
    c.setLineWidth(width * 0.6)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - inner, y: CH - p.y - inner,
                                       width: inner * 2, height: inner * 2), transform: nil))
    c.strokePath()
    c.restoreGState()
}

// MARK: - Architectural

/// A rounded arch — a doorway, a window, a frame for a reveal.
public func aArchPath(_ rect: CGRect) -> CGPath {
    let p = CGMutablePath()
    let r = rect.width / 2
    let baseY = CH - rect.maxY, topY = CH - rect.minY
    p.move(to: CGPoint(x: rect.minX, y: baseY))
    p.addLine(to: CGPoint(x: rect.minX, y: topY - r))
    p.addArc(center: CGPoint(x: rect.midX, y: topY - r), radius: r, startAngle: .pi,
             endAngle: 0, clockwise: true)
    p.addLine(to: CGPoint(x: rect.maxX, y: baseY))
    p.closeSubpath()
    return p
}

/// A banner with notched ends, for eyebrows and callouts.
public func aRibbon(_ c: CGContext, _ rect: CGRect, colour: CGColor, notch: CGFloat = 34) {
    let p = CGMutablePath()
    let y0 = CH - rect.maxY, y1 = CH - rect.minY
    p.move(to: CGPoint(x: rect.minX, y: y1))
    p.addLine(to: CGPoint(x: rect.maxX, y: y1))
    p.addLine(to: CGPoint(x: rect.maxX - notch, y: (y0 + y1) / 2))
    p.addLine(to: CGPoint(x: rect.maxX, y: y0))
    p.addLine(to: CGPoint(x: rect.minX, y: y0))
    p.addLine(to: CGPoint(x: rect.minX + notch, y: (y0 + y1) / 2))
    p.closeSubpath()
    c.setFillColor(colour); c.addPath(p); c.fillPath()
}

/// A torn paper edge across the frame — the seam that makes cut-paper collage read as collage.
public func aTornEdge(_ c: CGContext, y: CGFloat, colour: CGColor, seed: Int, above: Bool = true,
                      amp: CGFloat = 24) {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 0, y: CH - y))
    var i = 0
    var x: CGFloat = 0
    while x <= CW {
        p.addLine(to: CGPoint(x: x, y: CH - (y + (sRnd(seed &* 31 &+ i &* 17) - 0.5) * amp)))
        x += CW / 16; i += 1
    }
    p.addLine(to: CGPoint(x: CW, y: above ? CH : 0))
    p.addLine(to: CGPoint(x: 0, y: above ? CH : 0))
    p.closeSubpath()
    c.setFillColor(colour); c.addPath(p); c.fillPath()
}

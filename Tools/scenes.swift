// Drawn scenes for the Etiqo reels: a plane cabin, a dinner table, a departure board, a passport
// being stamped, an entryway, a flag wall, a route across a map, a street market.
//
// No main routine. Compile alongside a renderer:
//     swiftc -O Tools/ollie.swift Tools/scenes.swift Tools/reels4/main.swift -o /tmp/reels4
//
// The point of this file is that a reel can have somewhere to BE. A rule about a dinner table
// lands harder when there is a table, and a character standing on a colour field is a caption with
// legs. Everything here is flat vector built from rectangles, ellipses and a few curves, so it
// scales, it never 404s, and none of it belongs to anybody else.

import AppKit
import CoreGraphics
import CoreText

public let CW: CGFloat = 1080
public let CH: CGFloat = 1920

// MARK: - Primitives (y-DOWN page coordinates, converted on the way in)

public func sRect(_ c: CGContext, _ r: CGRect, _ rad: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(roundedRect: CGRect(x: r.minX, y: CH - r.maxY, width: r.width, height: r.height),
                     cornerWidth: rad, cornerHeight: rad, transform: nil))
    c.fillPath()
}

public func sEllipse(_ c: CGContext, _ p: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(ellipseIn: CGRect(x: p.x - rx, y: CH - p.y - ry, width: rx * 2, height: ry * 2),
                     transform: nil))
    c.fillPath()
}

public func sLine(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor) {
    c.setStrokeColor(col); c.setLineWidth(w); c.setLineCap(.round)
    c.move(to: CGPoint(x: a.x, y: CH - a.y)); c.addLine(to: CGPoint(x: b.x, y: CH - b.y))
    c.strokePath()
}

public func sPoly(_ c: CGContext, _ pts: [CGPoint], _ col: CGColor) {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: pts[0].x, y: CH - pts[0].y))
    for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.x, y: CH - q.y)) }
    p.closeSubpath(); c.setFillColor(col); c.addPath(p); c.fillPath()
}

public func sGlyph(_ c: CGContext, _ s: String, at p: CGPoint, size: CGFloat, alpha: CGFloat = 1,
                   rot: CGFloat = 0) {
    guard alpha > 0.01, size > 1 else { return }
    let a = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size)])
    let line = CTLineCreateWithAttributedString(a)
    let b = CTLineGetBoundsWithOptions(line, [])
    c.saveGState(); c.setAlpha(alpha)
    c.translateBy(x: p.x, y: CH - p.y); c.rotate(by: rot)
    c.textPosition = CGPoint(x: -b.width / 2, y: -b.height / 2 - b.minY)
    CTLineDraw(line, c); c.restoreGState()
}

public func sFont(_ size: CGFloat, _ w: NSFont.Weight) -> CTFont {
    let base = NSFont.systemFont(ofSize: size, weight: w)
    if let d = base.fontDescriptor.withDesign(.rounded) {
        return CTFontCreateWithFontDescriptor(d as CTFontDescriptor, size, nil)
    }
    return base as CTFont
}

public func sText(_ c: CGContext, _ s: String, _ f: CTFont, _ col: CGColor, cx: CGFloat,
                  top: CGFloat, width: CGFloat, align: NSTextAlignment = .center,
                  gap: CGFloat = 0, track: CGFloat = 0) {
    let ps = NSMutableParagraphStyle()
    ps.alignment = align; ps.lineSpacing = gap; ps.lineBreakMode = .byWordWrapping
    let a = NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: col,
                                                       .paragraphStyle: ps, .kern: track])
    let set = CTFramesetterCreateWithAttributedString(a)
    let z = CTFramesetterSuggestFrameSizeWithConstraints(set, CFRangeMake(0, 0), nil,
                                                         CGSize(width: width, height: 4000), nil)
    let h = ceil(z.height) + 2
    let r = CGRect(x: cx - width / 2, y: CH - top - h, width: width, height: h)
    CTFrameDraw(CTFramesetterCreateFrame(set, CFRangeMake(0, 0), CGPath(rect: r, transform: nil), nil), c)
}

func sEase(_ t: CGFloat) -> CGFloat { let p = 1 - min(1, max(0, t)); return 1 - p * p * p }
func sBack(_ t: CGFloat, _ o: CGFloat = 1.9) -> CGFloat {
    let p = min(1, max(0, t)) - 1; return p * p * ((o + 1) * p + o) + 1
}
func sRnd(_ n: Int) -> CGFloat { let x = sin(Double(n) * 12.9898) * 43758.5453; return CGFloat(x - x.rounded(.down)) }

// MARK: - Scenes
//
// Each returns the y at which the scene stops, so a template can lay copy underneath it without
// a second set of hand-tuned numbers.

/// An aircraft cabin: window with clouds crossing it, seat back, tray table.
@discardableResult
public func scenePlane(_ c: CGContext, frame: Int, top: CGFloat, height: CGFloat) -> CGFloat {
    let panel = CGRect(x: 0, y: top, width: CW, height: height)
    sRect(c, panel, 0, oRGB("#D9D3CB"))
    sRect(c, CGRect(x: 0, y: top, width: CW, height: 18), 0, oRGB("#EDE8E1"))

    // Window: rounded capsule, sky inside, clouds looping across.
    let win = CGRect(x: CW / 2 - 190, y: top + 90, width: 380, height: 430)
    sRect(c, win.insetBy(dx: -26, dy: -26), 130, oRGB("#C4BDB3"))
    c.saveGState()
    c.addPath(CGPath(roundedRect: CGRect(x: win.minX, y: CH - win.maxY, width: win.width,
                                         height: win.height),
                     cornerWidth: 118, cornerHeight: 118, transform: nil))
    c.clip()
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    if let g = CGGradient(colorsSpace: sp, colors: [oRGB("#7FC3E8"), oRGB("#DCEEF7")] as CFArray,
                          locations: [0, 1]) {
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: CH - win.minY),
                             end: CGPoint(x: 0, y: CH - win.maxY), options: [])
    }
    // Clouds drift right to left and wrap, so a six second hold never stalls.
    for i in 0..<5 {
        let speed = 0.9 + sRnd(i) * 0.7
        let span = win.width + 460
        let x = win.maxX + 200 - CGFloat(frame) * speed * 2.4
        let wrapped = win.minX - 230 + (x - (win.minX - 230)).truncatingRemainder(dividingBy: span)
        let cx = wrapped < win.minX - 230 ? wrapped + span : wrapped
        let cy = win.minY + 70 + sRnd(i * 5) * (win.height - 150)
        let s = 44 + sRnd(i * 3) * 40
        sEllipse(c, CGPoint(x: cx, y: cy), s * 1.5, s * 0.62, oRGB("#FFFFFF", 0.92))
        sEllipse(c, CGPoint(x: cx - s * 0.7, y: cy + s * 0.16), s * 0.8, s * 0.5, oRGB("#FFFFFF", 0.92))
        sEllipse(c, CGPoint(x: cx + s * 0.7, y: cy + s * 0.2), s * 0.7, s * 0.44, oRGB("#FFFFFF", 0.92))
    }
    // A wing, just visible, to place the viewer.
    sPoly(c, [CGPoint(x: win.minX - 40, y: win.maxY - 40),
              CGPoint(x: win.maxX + 40, y: win.maxY + 60),
              CGPoint(x: win.minX - 40, y: win.maxY + 90)], oRGB("#E7E2DA"))
    c.restoreGState()
    sRect(c, CGRect(x: win.minX - 12, y: win.minY - 40, width: win.width + 24, height: 20), 10,
          oRGB("#B7AEA3"))

    // Seat back and tray table below the window.
    let seatTop = top + height - 250
    sRect(c, CGRect(x: 60, y: seatTop, width: CW - 120, height: 250), 46, oRGB("#3E4A57"))
    sRect(c, CGRect(x: 110, y: seatTop + 26, width: CW - 220, height: 92), 30, oRGB("#4C5A69"))
    sRect(c, CGRect(x: 150, y: seatTop + 150, width: CW - 300, height: 20), 10, oRGB("#8E9AA6"))
    return top + height
}

/// A laid table. `props` picks what is on it, so one scene serves a dozen different rules.
@discardableResult
public func sceneTable(_ c: CGContext, frame: Int, top: CGFloat, height: CGFloat,
                       props: [String], cue: CGFloat, cloth: CGColor? = nil) -> CGFloat {
    let surfaceY = top + height * 0.42
    sRect(c, CGRect(x: 0, y: surfaceY, width: CW, height: top + height - surfaceY), 0, oRGB("#8A5A38"))
    sRect(c, CGRect(x: 0, y: surfaceY, width: CW, height: 14), 0, oRGB("#A97148"))
    // Cloth runner, so the surface is not one flat plank — and tinted per country, because eight
    // table reels sharing one scene read as one repeated reel at thumbnail size.
    let clothCol = cloth ?? oRGB("#EDE3D2")
    sRect(c, CGRect(x: 70, y: surfaceY + 40, width: CW - 140, height: height * 0.4), 12, clothCol)
    sRect(c, CGRect(x: 70, y: surfaceY + 40, width: CW - 140, height: 12), 6,
          oRGB("#000000", 0.12))
    // A woven stripe, so the tint reads as cloth rather than as a coloured rectangle.
    for i in 0..<7 {
        sRect(c, CGRect(x: 70, y: surfaceY + 70 + CGFloat(i) * 46, width: CW - 140, height: 6), 3,
              oRGB("#FFFFFF", 0.16))
    }

    let mid = CGPoint(x: CW / 2, y: surfaceY + 120)

    if props.contains("plate") {
        sEllipse(c, mid, 190, 66, oRGB("#00000022"))
        sEllipse(c, CGPoint(x: mid.x, y: mid.y - 6), 186, 64, oRGB("#FFFFFF"))
        sEllipse(c, CGPoint(x: mid.x, y: mid.y - 8), 132, 44, oRGB("#F2ECE2"))
    }
    if props.contains("bowl") {
        sEllipse(c, CGPoint(x: mid.x, y: mid.y - 28), 128, 46, oRGB("#FFFFFF"))
        let bowl = CGMutablePath()
        bowl.move(to: CGPoint(x: mid.x - 150, y: CH - mid.y))
        bowl.addCurve(to: CGPoint(x: mid.x + 150, y: CH - mid.y),
                      control1: CGPoint(x: mid.x - 128, y: CH - mid.y - 180),
                      control2: CGPoint(x: mid.x + 128, y: CH - mid.y - 180))
        bowl.closeSubpath()
        c.setFillColor(oRGB("#34537F")); c.addPath(bowl); c.fillPath()
        sRect(c, CGRect(x: mid.x - 156, y: mid.y - 12, width: 312, height: 24), 12, oRGB("#22374F"))
    }
    if props.contains("chopsticksUp") {
        // Driven into the bowl, on cue.
        let drop = sEase(cue)
        let restY = mid.y + 4
        let y = restY - (1 - drop) * 560
        for dx in [CGFloat(-22), CGFloat(18)] {
            c.saveGState()
            c.translateBy(x: mid.x + dx, y: CH - y)
            c.rotate(by: dx < 0 ? 0.05 : -0.035)
            c.setFillColor(oRGB("#D8AE3A"))
            c.addPath(CGPath(roundedRect: CGRect(x: -10, y: -18, width: 20, height: 300),
                             cornerWidth: 10, cornerHeight: 10, transform: nil))
            c.fillPath(); c.restoreGState()
        }
    }
    if props.contains("chopsticksRest") {
        for dy in [CGFloat(-10), CGFloat(12)] {
            sLine(c, CGPoint(x: mid.x - 170, y: mid.y + dy - 40),
                  CGPoint(x: mid.x + 170, y: mid.y + dy - 52), 16, oRGB("#D8AE3A"))
        }
    }
    if props.contains("cutlery") {
        sLine(c, CGPoint(x: mid.x - 250, y: mid.y - 70), CGPoint(x: mid.x - 250, y: mid.y + 30), 15,
              oRGB("#C9CDD2"))
        for i in 0..<3 {
            sLine(c, CGPoint(x: mid.x - 262 + CGFloat(i) * 12, y: mid.y - 118),
                  CGPoint(x: mid.x - 262 + CGFloat(i) * 12, y: mid.y - 74), 7, oRGB("#C9CDD2"))
        }
        sLine(c, CGPoint(x: mid.x + 250, y: mid.y - 110), CGPoint(x: mid.x + 250, y: mid.y + 30), 15,
              oRGB("#C9CDD2"))
    }
    if props.contains("glass") {
        let gx = mid.x + 210
        sPoly(c, [CGPoint(x: gx - 46, y: mid.y - 200), CGPoint(x: gx + 46, y: mid.y - 200),
                  CGPoint(x: gx + 34, y: mid.y - 40), CGPoint(x: gx - 34, y: mid.y - 40)],
              oRGB("#DCEAF2", 0.55))
        sPoly(c, [CGPoint(x: gx - 40, y: mid.y - 120), CGPoint(x: gx + 40, y: mid.y - 120),
                  CGPoint(x: gx + 34, y: mid.y - 40), CGPoint(x: gx - 34, y: mid.y - 40)],
              oRGB("#C0512B", 0.75))
    }
    if props.contains("cup") {
        let gx = mid.x - 230
        sEllipse(c, CGPoint(x: gx, y: mid.y - 46), 66, 22, oRGB("#FFFFFF"))
        sPoly(c, [CGPoint(x: gx - 66, y: mid.y - 46), CGPoint(x: gx + 66, y: mid.y - 46),
                  CGPoint(x: gx + 48, y: mid.y + 34), CGPoint(x: gx - 48, y: mid.y + 34)],
              oRGB("#FFFFFF"))
        sEllipse(c, CGPoint(x: gx, y: mid.y - 48), 54, 17, oRGB("#6B4326"))
        c.setStrokeColor(oRGB("#FFFFFF")); c.setLineWidth(16); c.setLineCap(.round)
        c.addArc(center: CGPoint(x: gx + 78, y: CH - mid.y + 10), radius: 32,
                 startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
        c.strokePath()
        for (i, dx) in [CGFloat(-24), CGFloat(4), CGFloat(30)].enumerated() {
            let ph = CGFloat(frame) * 0.05 + CGFloat(i)
            c.setStrokeColor(oRGB("#FFFFFF", 0.45)); c.setLineWidth(8)
            let p = CGMutablePath()
            p.move(to: CGPoint(x: gx + dx, y: CH - mid.y + 76))
            p.addCurve(to: CGPoint(x: gx + dx + sin(ph) * 14, y: CH - mid.y + 168),
                       control1: CGPoint(x: gx + dx + 26, y: CH - mid.y + 108),
                       control2: CGPoint(x: gx + dx - 26, y: CH - mid.y + 138))
            c.addPath(p); c.strokePath()
        }
    }
    if props.contains("bread") {
        sEllipse(c, CGPoint(x: mid.x - 220, y: mid.y + 6), 84, 42, oRGB("#C98A4B"))
        sEllipse(c, CGPoint(x: mid.x - 220, y: mid.y - 4), 78, 36, oRGB("#E0A868"))
        for i in 0..<3 {
            sLine(c, CGPoint(x: mid.x - 262 + CGFloat(i) * 42, y: mid.y - 26),
                  CGPoint(x: mid.x - 248 + CGFloat(i) * 42, y: mid.y + 6), 7, oRGB("#B9793C"))
        }
    }
    return top + height
}

/// A split-flap departure board. Tiles clatter through characters and settle on the word.
@discardableResult
public func sceneBoard(_ c: CGContext, frame: Int, top: CGFloat, word: String,
                       settleFrom: Int) -> CGFloat {
    let chars = Array(word.uppercased())
    let n = max(1, chars.count)
    let tileW = min(CGFloat(96), (CW - 160) / CGFloat(n))
    let tileH = tileW * 1.34
    let boardW = tileW * CGFloat(n) + 34
    let boardH = tileH + 190

    sRect(c, CGRect(x: CW / 2 - boardW / 2, y: top, width: boardW, height: boardH), 26,
          oRGB("#15181C"))
    sRect(c, CGRect(x: CW / 2 - boardW / 2 + 14, y: top + 16, width: boardW - 28, height: 44), 10,
          oRGB("#1F252B"))
    sText(c, "DEPARTURES", sFont(26, .bold), oRGB("#E8C36A"), cx: CW / 2, top: top + 26,
          width: boardW, track: 5)

    let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ ")
    let startX = CW / 2 - (tileW * CGFloat(n)) / 2
    for (i, target) in chars.enumerated() {
        let settle = settleFrom + i * 5
        let spinning = frame < settle
        let ch: Character = spinning
            ? alphabet[(frame * 3 + i * 7) % alphabet.count]
            : target
        let x = startX + CGFloat(i) * tileW
        let box = CGRect(x: x + 4, y: top + 80, width: tileW - 8, height: tileH)
        sRect(c, box, 10, oRGB("#0C0E11"))
        sRect(c, CGRect(x: box.minX, y: box.minY, width: box.width, height: box.height / 2 - 2), 10,
              oRGB("#23292F"))
        sRect(c, CGRect(x: box.minX, y: box.midY + 2, width: box.width, height: box.height / 2 - 2), 10,
              oRGB("#1A1F24"))
        // A tile that has just landed flashes, which is what sells the clatter.
        let justLanded = !spinning && frame < settle + 6
        sText(c, String(ch), sFont(tileW * 0.72, .heavy),
              justLanded ? oRGB("#FFFFFF") : oRGB("#F2E4C8"),
              cx: box.midX, top: box.minY + tileH * 0.16, width: tileW + 20)
    }
    return top + boardH
}

/// An open passport, and a stamp that swings down and hits it.
@discardableResult
public func sceneStamp(_ c: CGContext, frame: Int, top: CGFloat, impactAt: Int,
                       markText: String, accent: CGColor) -> CGFloat {
    let pageW: CGFloat = 800, pageH: CGFloat = 560
    let x = CW / 2 - pageW / 2
    let hit = min(1, max(0, CGFloat(frame - impactAt) / 10))
    let bounce = frame >= impactAt ? sin(min(1, CGFloat(frame - impactAt) / 14) * .pi) * 8 : 0

    sRect(c, CGRect(x: x - 10, y: top + 10 + bounce, width: pageW + 20, height: pageH), 20,
          oRGB("#00000033"))
    sRect(c, CGRect(x: x, y: top + bounce, width: pageW, height: pageH), 18, oRGB("#F7EFE1"))
    sRect(c, CGRect(x: CW / 2 - 5, y: top + bounce, width: 10, height: pageH), 0, oRGB("#E2D5C0"))
    for i in 0..<7 {
        sLine(c, CGPoint(x: x + 44, y: top + 110 + CGFloat(i) * 56 + bounce),
              CGPoint(x: CW / 2 - 40, y: top + 110 + CGFloat(i) * 56 + bounce), 5, oRGB("#DFD2BC"))
        sLine(c, CGPoint(x: CW / 2 + 40, y: top + 110 + CGFloat(i) * 56 + bounce),
              CGPoint(x: x + pageW - 44, y: top + 110 + CGFloat(i) * 56 + bounce), 5, oRGB("#DFD2BC"))
    }

    // The inked mark: a ring and a word, landing slightly rotated the way a real one would.
    if frame >= impactAt {
        let mc = CGPoint(x: CW / 2 + 130, y: top + pageH / 2 + bounce)
        c.saveGState()
        c.setAlpha(0.86 * hit)
        c.translateBy(x: mc.x, y: CH - mc.y); c.rotate(by: -0.19); c.translateBy(x: -mc.x, y: -(CH - mc.y))
        c.setStrokeColor(accent); c.setLineWidth(11)
        c.addPath(CGPath(ellipseIn: CGRect(x: mc.x - 128, y: CH - mc.y - 128, width: 256, height: 256),
                         transform: nil))
        c.strokePath()
        c.setLineWidth(5)
        c.addPath(CGPath(ellipseIn: CGRect(x: mc.x - 106, y: CH - mc.y - 106, width: 212, height: 212),
                         transform: nil))
        c.strokePath()
        sText(c, markText.uppercased(), sFont(52, .heavy), accent, cx: mc.x, top: mc.y - 34,
              width: 300, track: 2)
        c.restoreGState()
    }

    // The stamp itself, swinging down and lifting away again.
    let approach = frame < impactAt ? sEase(CGFloat(frame) / CGFloat(max(1, impactAt))) : 1
    let lift = frame > impactAt + 16 ? sEase(CGFloat(frame - impactAt - 16) / 26) : 0
    let sy = top + pageH / 2 - 300 + approach * 250 - lift * 320
    let sx = CW / 2 + 130
    if lift < 0.98 {
        c.saveGState()
        c.translateBy(x: sx, y: CH - sy); c.rotate(by: -0.19 + (1 - approach) * 0.3)
        c.setFillColor(oRGB("#7A4A24"))
        c.addPath(CGPath(roundedRect: CGRect(x: -120, y: -46, width: 240, height: 62),
                         cornerWidth: 14, cornerHeight: 14, transform: nil)); c.fillPath()
        c.setFillColor(oRGB("#96602F"))
        c.addPath(CGPath(roundedRect: CGRect(x: -38, y: 8, width: 76, height: 76),
                         cornerWidth: 16, cornerHeight: 16, transform: nil)); c.fillPath()
        c.setFillColor(oRGB("#5E3518"))
        c.addPath(CGPath(ellipseIn: CGRect(x: -96, y: 66, width: 192, height: 112), transform: nil))
        c.fillPath()
        c.restoreGState()
    }
    return top + pageH
}

/// An entryway: door ajar with warm light, mat, and shoes lined up.
@discardableResult
public func sceneDoorway(_ c: CGContext, frame: Int, top: CGFloat, height: CGFloat,
                         shoesOff: Bool) -> CGFloat {
    sRect(c, CGRect(x: 0, y: top, width: CW, height: height), 0, oRGB("#3A3730"))
    let floorY = top + height - 230
    sRect(c, CGRect(x: 0, y: floorY, width: CW, height: height - (floorY - top)), 0, oRGB("#6B4B31"))
    sRect(c, CGRect(x: 0, y: floorY, width: CW, height: 12), 0, oRGB("#835C3C"))

    let dw: CGFloat = 460, dh: CGFloat = 620
    let dx = CW / 2 - dw / 2
    sRect(c, CGRect(x: dx - 26, y: floorY - dh - 26, width: dw + 52, height: dh + 26), 14,
          oRGB("#2B2822"))
    // The gap of warm light is what makes it read as a home rather than a wall.
    sRect(c, CGRect(x: dx, y: floorY - dh, width: dw * 0.34, height: dh), 6, oRGB("#F0C177"))
    sRect(c, CGRect(x: dx + dw * 0.34, y: floorY - dh, width: dw * 0.66, height: dh), 10,
          oRGB("#B8452A"))
    sRect(c, CGRect(x: dx + dw * 0.34 + 30, y: floorY - dh + 44, width: dw * 0.66 - 60,
                    height: dh * 0.4), 8, oRGB("#A03B22"))
    sEllipse(c, CGPoint(x: dx + dw - 54, y: floorY - dh / 2), 16, 16, oRGB("#E8C36A"))

    sRect(c, CGRect(x: CW / 2 - 190, y: floorY + 40, width: 380, height: 92), 14, oRGB("#4E4433"))
    sRect(c, CGRect(x: CW / 2 - 170, y: floorY + 56, width: 340, height: 60), 10, oRGB("#5D5240"))

    // Shoes, either neatly off to the side or standing on the mat.
    let pairs: [(CGFloat, CGColor)] = [(-250, oRGB("#2A2A30")), (-120, oRGB("#8A3B22")),
                                       (250, oRGB("#37414E"))]
    for (i, (px, col)) in pairs.enumerated() {
        let onMat = !shoesOff && i == 1
        let baseX = onMat ? CW / 2 - 40 : CW / 2 + px
        let baseY = onMat ? floorY + 86 : floorY + 168
        for s in [CGFloat(-1), CGFloat(1)] {
            let sx = baseX + s * 34
            sEllipse(c, CGPoint(x: sx, y: baseY), 30, 15, oRGB("#00000033"))
            sRect(c, CGRect(x: sx - 28, y: baseY - 30, width: 56, height: 32), 14, col)
            sRect(c, CGRect(x: sx - 28, y: baseY - 10, width: 56, height: 12), 6,
                  oRGB("#FFFFFF", 0.22))
        }
    }
    return top + height
}

/// A wall of flags, with one lifted out of the crowd.
@discardableResult
public func sceneFlagWall(_ c: CGContext, frame: Int, top: CGFloat, flags: [String],
                          cols: Int, highlight: Int, revealFrom: Int) -> CGFloat {
    let cell: CGFloat = 150
    let rows = (flags.count + cols - 1) / cols
    let gridW = CGFloat(cols) * cell
    for (i, f) in flags.enumerated() {
        let cc = i % cols, rr = i / cols
        let x = CW / 2 - gridW / 2 + cell / 2 + CGFloat(cc) * cell
        let y = top + cell / 2 + CGFloat(rr) * cell
        let at = revealFrom + i * 3
        let p = sBack(min(1, max(0, CGFloat(frame - at) / 18)))
        guard p > 0.02 else { continue }
        let isHero = i == highlight
        let heroP = isHero ? sBack(min(1, max(0, CGFloat(frame - revealFrom - flags.count * 3 - 6) / 22))) : 0
        let scale = p * (1 + heroP * 0.55)
        let bob = sin(CGFloat(frame) * 0.06 + CGFloat(i)) * 4
        sGlyph(c, f, at: CGPoint(x: x, y: y + bob), size: 104 * scale,
               alpha: isHero ? 1 : (heroP > 0.2 ? 0.34 : 1),
               rot: sin(CGFloat(frame) * 0.05 + CGFloat(i)) * 0.06)
    }
    return top + CGFloat(rows) * cell
}

/// A dotted route drawing itself across an abstract map, with flags landing on the stops.
@discardableResult
public func sceneMap(_ c: CGContext, frame: Int, top: CGFloat, height: CGFloat, flags: [String],
                     drawFrom: Int) -> CGFloat {
    sRect(c, CGRect(x: 0, y: top, width: CW, height: height), 0, oRGB("#12222B"))
    // Landmasses: soft blobs, because recognisable geography at this size is a trap.
    let blobs: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (180, 0.24, 210, 120), (720, 0.18, 260, 130), (420, 0.6, 300, 150),
        (880, 0.66, 200, 110), (140, 0.82, 180, 90),
    ]
    for (bx, by, rx, ry) in blobs {
        sEllipse(c, CGPoint(x: bx, y: top + height * by), rx, ry, oRGB("#1D3A44"))
    }

    let stops: [CGPoint] = flags.enumerated().map { i, _ in
        let t = CGFloat(i) / CGFloat(max(1, flags.count - 1))
        return CGPoint(x: 150 + t * (CW - 300), y: top + height * (0.30 + sin(t * 3.1) * 0.22))
    }
    // Dashes appear in order, so the line reads as a journey rather than a decoration.
    c.setStrokeColor(oRGB("#F5883F", 0.9)); c.setLineWidth(9); c.setLineCap(.round)
    c.setLineDash(phase: 0, lengths: [22, 20])
    for i in 0..<max(0, stops.count - 1) {
        let at = drawFrom + i * 16
        let p = sEase(min(1, max(0, CGFloat(frame - at) / 16)))
        guard p > 0.01 else { break }
        let a = stops[i], b = stops[i + 1]
        c.move(to: CGPoint(x: a.x, y: CH - a.y))
        c.addLine(to: CGPoint(x: a.x + (b.x - a.x) * p, y: CH - (a.y + (b.y - a.y) * p)))
        c.strokePath()
    }
    c.setLineDash(phase: 0, lengths: [])

    for (i, f) in flags.enumerated() {
        let at = drawFrom + i * 16
        let p = sBack(min(1, max(0, CGFloat(frame - at) / 18)))
        guard p > 0.02 else { continue }
        let s = stops[i]
        sEllipse(c, CGPoint(x: s.x, y: s.y + 8), 26 * p, 10 * p, oRGB("#00000044"))
        sGlyph(c, f, at: CGPoint(x: s.x, y: s.y - 34 * p), size: 84 * p)
    }
    return top + height
}

/// A street of stalls under awnings and lanterns.
@discardableResult
public func sceneMarket(_ c: CGContext, frame: Int, top: CGFloat, height: CGFloat) -> CGFloat {
    sRect(c, CGRect(x: 0, y: top, width: CW, height: height), 0, oRGB("#2A2119"))
    // Building fronts.
    let fronts: [(CGFloat, CGFloat, String)] = [(-40, 430, "#3A2E22"), (330, 500, "#453629"),
                                                (700, 450, "#332A20")]
    for (fx, fh, col) in fronts {
        sRect(c, CGRect(x: fx, y: top + 40, width: 400, height: fh), 12, oRGB(col))
        for r in 0..<2 {
            for k in 0..<3 {
                sRect(c, CGRect(x: fx + 40 + CGFloat(k) * 116, y: top + 90 + CGFloat(r) * 150,
                                width: 74, height: 94), 10, oRGB("#E8C36A", r == 0 ? 0.7 : 0.35))
            }
        }
    }
    // Striped awnings.
    let awningY = top + height * 0.52
    for (i, ax) in [CGFloat(60), CGFloat(430), CGFloat(800)].enumerated() {
        for k in 0..<5 {
            let col = k % 2 == 0 ? oRGB("#C0512B") : oRGB("#EDE3D2")
            sPoly(c, [CGPoint(x: ax + CGFloat(k) * 44, y: awningY),
                      CGPoint(x: ax + CGFloat(k) * 44 + 44, y: awningY),
                      CGPoint(x: ax + CGFloat(k) * 44 + 30, y: awningY + 96),
                      CGPoint(x: ax + CGFloat(k) * 44 - 14, y: awningY + 96)], col)
        }
        // Stall counter and crates.
        sRect(c, CGRect(x: ax - 20, y: awningY + 150, width: 240, height: 30), 8, oRGB("#7A4A24"))
        for k in 0..<2 {
            sRect(c, CGRect(x: ax + 10 + CGFloat(k) * 100, y: awningY + 108,
                            width: 84, height: 44), 8, oRGB("#96602F"))
            sEllipse(c, CGPoint(x: ax + 52 + CGFloat(k) * 100, y: awningY + 108),
                     34, 16, oRGB(i == 1 ? "#D8452B" : "#E0A868"))
        }
    }
    // Lanterns strung across, swinging gently.
    let ly = top + 120
    sLine(c, CGPoint(x: 0, y: ly), CGPoint(x: CW, y: ly + 24), 5, oRGB("#6A5B47"))
    for i in 0..<6 {
        let lx = 90 + CGFloat(i) * 190
        let sw = sin(CGFloat(frame) * 0.045 + CGFloat(i) * 0.7) * 10
        let cy = ly + 100 + CGFloat(i) * 4
        sLine(c, CGPoint(x: lx, y: ly + CGFloat(i) * 4), CGPoint(x: lx + sw, y: cy - 46), 4,
              oRGB("#6A5B47"))
        sEllipse(c, CGPoint(x: lx + sw, y: cy), 44, 52, oRGB("#E8622F"))
        sEllipse(c, CGPoint(x: lx + sw, y: cy), 44, 52, oRGB("#FFB37A", 0.35))
        sRect(c, CGRect(x: lx + sw - 16, y: cy - 58, width: 32, height: 12), 6, oRGB("#8E3417"))
        sRect(c, CGRect(x: lx + sw - 16, y: cy + 46, width: 32, height: 12), 6, oRGB("#8E3417"))
    }
    return top + height
}

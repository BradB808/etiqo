// Two more templates for set 8, in the same design language as reels7/main.swift.
//
// No main routine. Compile alongside the renderer.
//
// Forty more reels over nine templates is four passes of each, which is close enough to repetition
// that a follower would notice. These two are the most recognisably TRAVEL mechanics that the set
// did not already have: a departure board resolving, and a boarding pass being torn.

import AppKit
import CoreGraphics
import CoreText

// MARK: - Split-flap departure board
//
// Each cell resolves independently, staggered left to right, and keeps rattling until its own
// settle time. That stagger is the entire effect: flip every cell on the same frame and it reads
// as a crossfade of two words rather than as a mechanical board.

private let FLAP_CHARS = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ·")

func tSplitFlap(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, oRGB("#0F1319"))
    aPattern(c, CGRect(x: 0, y: 0, width: CW, height: CH), .grid, ink: oRGB("#FFFFFF", 0.04), scale: 1)
    aHalftone(c, CGRect(x: 0, y: 1150, width: CW, height: 770), colour: accent.copy(alpha: 0.4)!,
              pitch: 30, angle: 0, from: 0.08, to: 1.0)

    // Board header, the way every airport board is laid out.
    let hdr = CGRect(x: 90, y: 470, width: CW - 180, height: 92)
    sRect(c, hdr, 14, oRGB("#1B222C"))
    sText(c, "DEPARTURES", sFont(38, .heavy), oRGB("#F5C93F"), cx: 300, top: hdr.minY + 24,
          width: 380, track: 6)
    sGlyph(c, s7(r, "flag"), at: CGPoint(x: CW - 190, y: hdr.midY), size: 62)

    let word = s7(r, "board").isEmpty ? s7(r, "country").uppercased() : s7(r, "board").uppercased()
    let chars = Array(word.prefix(13))
    guard !chars.isEmpty else { return }
    let gap: CGFloat = 8
    let cw = min(CGFloat(96), (CW - 140 - gap * CGFloat(chars.count - 1)) / CGFloat(chars.count))
    let ch = cw * 1.34
    let total = cw * CGFloat(chars.count) + gap * CGFloat(chars.count - 1)
    let x0 = CW / 2 - total / 2
    let top: CGFloat = 610

    for (i, target) in chars.enumerated() {
        let settle = 22 + i * 5
        let cell = CGRect(x: x0 + CGFloat(i) * (cw + gap), y: top, width: cw, height: ch)
        // Still rattling: a new character every other frame, seeded off cell and frame.
        var glyph = target
        var flip: CGFloat = 0
        if f < settle {
            let tick = f / 2
            glyph = FLAP_CHARS[Int(sRnd(i * 31 + tick * 7) * CGFloat(FLAP_CHARS.count - 1))]
            flip = abs(sin(CGFloat(f) * 1.1 + CGFloat(i)))
        } else if f < settle + 5 {
            flip = 1 - CGFloat(f - settle) / 5      // one last fold as it locks
        }

        sRect(c, cell, 10, oRGB("#20262F"))
        sRect(c, CGRect(x: cell.minX, y: cell.minY, width: cell.width, height: cell.height / 2 - 2),
              10, oRGB("#2A313C"))
        let fo = sFont(cw * 0.82, .heavy)
        c.saveGState()
        // A vertical squash on the half that is "turning" is enough to read as a physical flap.
        if flip > 0.01 {
            c.translateBy(x: cell.midX, y: CH - cell.midY)
            c.scaleBy(x: 1, y: max(0.12, 1 - flip * 0.85))
            c.translateBy(x: -cell.midX, y: -(CH - cell.midY))
        }
        sText(c, String(glyph), fo, f < settle ? oRGB("#9BA6B4") : oRGB("#F7F3EA"),
              cx: cell.midX, top: cell.midY - cw * 0.56, width: cw + 20)
        c.restoreGState()
        // The hinge line, drawn last so nothing overlaps it.
        sRect(c, CGRect(x: cell.minX, y: cell.midY - 2, width: cell.width, height: 4), 2,
              oRGB("#12161C"))
    }

    let done = 22 + chars.count * 5 + 6
    if f == done + 1 || (f > done && f < done + 40) {
        burst7(c, progress: q7(f, done, 44) * 1.4, at: CGPoint(x: CW / 2, y: top + ch / 2), n: 40)
    }

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 940, maxH: 190, from: 80, to: 44, gapRatio: 0.02)
    c.saveGState(); c.setAlpha(ease7(q7(f, done, 22)))
    sText(c, head, hf, ink, cx: CW / 2, top: 800, width: 940, gap: CTFontGetSize(hf) * 0.02)
    c.restoreGState()

    // armsUp reaches roughly 90px above the sphere, which is what put the hands through the last
    // line of a three-line headline. The gap has to clear the HANDS, not the head.
    ollie(c, feet: CGPoint(x: CW / 2, y: 1436), scale: 1.02 * back7(q7(f, done + 8, 22)),
          expr: .delighted, pose: .armsUp, blink: blink7(f), rim: RIM_LIGHT, canvasHeight: CH)

    caption7(c, s7(r, "line1"), f: f, at: done + 20, bottom: 1660, rim: oRGB("#F5C93F"))
}

// MARK: - Boarding pass
//
// A pass that tears along its perforation. The stub has to rotate about the tear and fall under
// gravity — sliding it sideways reads as two rectangles moving apart, not as paper giving way.

func tTicket(_ c: CGContext, _ r: R7, f: Int, ink: CGColor, accent: CGColor) {
    let deep = oRGB(s7(r, "deep").isEmpty ? "#12223A" : s7(r, "deep"))
    sRect(c, CGRect(x: 0, y: 0, width: CW, height: CH), 0, deep)
    aRays(c, at: CGPoint(x: CW / 2, y: 930), count: 22, radius: 1400,
          colour: oRGB("#FFFFFF", 0.05), spin: CGFloat(f) * 0.003)
    aHalftone(c, CGRect(x: 0, y: 1150, width: CW, height: 770), colour: accent.copy(alpha: 0.45)!,
              pitch: 30, angle: 0, from: 0.08, to: 1.0)

    let head = s7(r, "headline")
    let hf = fit7(head, .heavy, width: 920, maxH: 200, from: 76, to: 44, gapRatio: 0.02)
    c.saveGState(); c.setAlpha(ease7(q7(f, 4, 16)))
    sText(c, head, hf, ink, cx: CW / 2, top: 220, width: 920, gap: CTFontGetSize(hf) * 0.02)
    c.restoreGState()

    let arrive = back7(q7(f, 14, 26), 1.7)
    guard arrive > 0.001 else { return }
    let pass = CGRect(x: 90, y: 620, width: CW - 180, height: 470)
    let tearX = pass.maxX - 270
    let tear = ease7(q7(f, 84, 34))

    func body(_ stub: Bool) {
        c.saveGState()
        // Clip to one side of the perforation so each half is drawn from the same artwork.
        c.addRect(stub ? CGRect(x: tearX, y: CH - pass.maxY, width: pass.maxX - tearX, height: pass.height)
                       : CGRect(x: pass.minX, y: CH - pass.maxY, width: tearX - pass.minX, height: pass.height))
        c.clip()
        aSticker(c, CGPath(roundedRect: CGRect(x: pass.minX, y: CH - pass.maxY, width: pass.width,
                                               height: pass.height), cornerWidth: 22,
                           cornerHeight: 22, transform: nil),
                 fill: oRGB("#FFFDF4"), rim: oRGB("#FFFDF4"), width: 2, drop: 18)
        sRect(c, CGRect(x: pass.minX, y: pass.minY, width: pass.width, height: 74), 0, accent)
        sText(c, "BOARDING PASS", sFont(30, .heavy), oRGB("#FFFDF4"), cx: pass.minX + 210,
              top: pass.minY + 22, width: 360, track: 4)
        sGlyph(c, s7(r, "flag"), at: CGPoint(x: pass.maxX - 150, y: pass.minY + 37), size: 52)
        // Left: where you are going, and the phrase you should already know.
        sText(c, "DESTINATION", sFont(22, .bold), oRGB("#8E8270"), cx: pass.minX + 190,
              top: pass.minY + 118, width: 320, track: 3)
        let cf = fit7(s7(r, "country").uppercased(), .heavy, width: 460, maxH: 90, from: 66, to: 34)
        sText(c, s7(r, "country").uppercased(), cf, oRGB("#221913"), cx: pass.minX + 250,
              top: pass.minY + 152, width: 480, track: -1)
        let ph = s7(r, "phrase")
        if !ph.isEmpty {
            sText(c, "SAY ON ARRIVAL", sFont(22, .bold), oRGB("#8E8270"), cx: pass.minX + 200,
                  top: pass.minY + 258, width: 340, track: 3)
            let pf = fit7(ph, .heavy, width: 500, maxH: 66, from: 48, to: 26)
            sText(c, ph, pf, aShade(accent, 0.75), cx: pass.minX + 250, top: pass.minY + 296,
                  width: 520)
        }
        // Barcode, because a pass without one reads as a business card.
        for i in 0..<34 {
            let w: CGFloat = sRnd(i * 9) > 0.5 ? 7 : 3
            sRect(c, CGRect(x: pass.minX + 60 + CGFloat(i) * 13, y: pass.maxY - 66,
                            width: w, height: 40), 0, oRGB("#221913", 0.8))
        }
        // Stub side.
        sText(c, "SEAT", sFont(22, .bold), oRGB("#8E8270"), cx: tearX + 130,
              top: pass.minY + 130, width: 200, track: 3)
        sText(c, "1A", sFont(72, .heavy), oRGB("#221913"), cx: tearX + 130, top: pass.minY + 168,
              width: 220)
        sText(c, "ETIQO", sFont(26, .heavy), aShade(accent, 0.8), cx: tearX + 130,
              top: pass.maxY - 92, width: 220, track: 3)
        c.restoreGState()
    }

    c.saveGState()
    c.translateBy(x: CW / 2, y: CH - pass.midY)
    c.rotate(by: (1 - ease7(q7(f, 14, 26))) * -0.55)
    c.scaleBy(x: arrive, y: arrive)
    c.translateBy(x: -CW / 2, y: -(CH - pass.midY))

    body(false)
    // The stub pivots about the top of the tear and falls away.
    c.saveGState()
    c.translateBy(x: tearX, y: CH - pass.minY)
    c.rotate(by: -tear * 0.5)
    c.translateBy(x: tear * 340, y: -tear * 1420)
    c.translateBy(x: -tearX, y: -(CH - pass.minY))
    body(true)
    c.restoreGState()

    // Perforation, punched in the ground colour of the pass so it reads as holes in paper.
    if tear < 0.02 {
        var y = pass.minY + 84
        while y < pass.maxY - 12 {
            sEllipse(c, CGPoint(x: tearX, y: y), 7, 7, oRGB("#E6DCC8"))
            y += 26
        }
    }
    c.restoreGState()

    if tear > 0.5 { burst7(c, progress: q7(f, 104, 44) * 1.4, at: CGPoint(x: tearX, y: 760), n: 34) }

    // On the side the stub came off, so once it tears he is standing in the space it left.
    ollie(c, feet: CGPoint(x: 846, y: 1356), scale: 1.0 * back7(q7(f, 44, 22)),
          expr: tear > 0.4 ? .delighted : .happy, pose: tear > 0.4 ? .armsUp : .presentLeft,
          blink: blink7(f), rim: RIM_LIGHT, canvasHeight: CH)

    caption7(c, s7(r, "line1"), f: f, at: 108, bottom: 1660, rim: accent)
}

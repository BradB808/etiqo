// flags: vector national flags, crisp at any size.
//
// No main routine. Compile alongside a renderer.
//
// Apple Color Emoji is a BITMAP font. Its largest strike is 160 ppem, so a flag glyph drawn at 230
// or 640 points is a 160px bitmap scaled up, and it looks it. Every large flag in the earlier reels
// was doing exactly that. These are paths instead, so they are sharp at 900px and cost less to draw.
//
// Emblems are handled honestly rather than badly. Where the emblem is geometric — a cross, a disc,
// a crescent, a star, a sun, a checkerboard — it is drawn. Where it is an engraved lion, a coat of
// arms or an Arabic inscription, it is left out and the field is drawn clean; a wobbly traced lion
// would look worse than none, and the colour field is what identifies a flag at a glance anyway.
//
// Takes y-DOWN page coordinates, matching scenes.swift and artkit.swift.

import AppKit
import CoreGraphics

private enum FP {
    case bands(Bool, [String], [CGFloat]?)     // horizontal?, colours, optional weights
    case rect(String, CGFloat, CGFloat, CGFloat, CGFloat)
    case poly(String, [(CGFloat, CGFloat)])
    case disc(String, CGFloat, CGFloat, CGFloat)
    case ring(String, CGFloat, CGFloat, CGFloat, CGFloat)
    case star(String, CGFloat, CGFloat, CGFloat, Int, CGFloat)     // colour, cx, cy, r, points, rot
    case crescent(String, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)  // c, cx, cy, rOut, rIn, dx
    case cross(String, CGFloat, CGFloat)        // colour, vertical-bar centre x, thickness
    case saltire(String, CGFloat)
    case sun(String, CGFloat, CGFloat, CGFloat, CGFloat, Int)      // c, cx, cy, rCore, rRay, rays
    case checker(String, String, Int, Int, CGFloat, CGFloat, CGFloat, CGFloat)
    case starRing(String, CGFloat, CGFloat, CGFloat, CGFloat, Int)
}

// Standard flag colours, kept as one table so a shade is never invented twice.
private let RED = "#D52B1E", DKRED = "#C8102E", CRIM = "#A2001D", MAROON = "#9D2235"
private let BLU = "#0033A0", SKY = "#4B92DB", NAVY = "#002664", CYAN = "#00A3DD"
private let GRN = "#009639", DKGRN = "#006233", EMER = "#00A551", OLIVE = "#5A7C1E"
private let YEL = "#FFD100", GOLD = "#F9C300", ORNG = "#EF7D00"
private let WHT = "#FFFFFF", BLK = "#111111", BLACK = "#000000"

/// One entry per country actually used in the reels. Everything else falls back to theme bands.
private let FLAGS: [String: [FP]] = [
    // ---- set 7, kept ----
    "Switzerland": [.rect(RED, 0, 0, 1, 1), .cross(WHT, 0.5, 0.2)],
    "Japan": [.rect(WHT, 0, 0, 1, 1), .disc("#BC002D", 0.5, 0.5, 0.3)],
    "Philippines": [.bands(true, [BLU, RED], nil),
                    .poly(WHT, [(0, 0), (0.42, 0.5), (0, 1)]),
                    .sun(GOLD, 0.14, 0.5, 0.075, 0.135, 8)],
    // Soyombo, reduced to its geometric core: flame, sun, moon and the stacked bars.
    "Mongolia": [.bands(false, [RED, BLU, RED], nil),
                 .poly(GOLD, [(0.166, 0.13), (0.196, 0.22), (0.136, 0.22)]),
                 .disc(GOLD, 0.166, 0.275, 0.038),
                 .crescent(GOLD, 0.166, 0.365, 0.045, 0.036, 0.0),
                 .rect(GOLD, 0.116, 0.43, 0.10, 0.035),
                 .rect(GOLD, 0.116, 0.50, 0.10, 0.035),
                 .rect(GOLD, 0.116, 0.57, 0.10, 0.035),
                 .rect(GOLD, 0.128, 0.64, 0.017, 0.20),
                 .rect(GOLD, 0.187, 0.64, 0.017, 0.20)],
    "Bolivia": [.bands(true, [RED, YEL, GRN], nil)],
    "Myanmar": [.bands(true, [GOLD, GRN, RED], nil), .star(WHT, 0.5, 0.5, 0.26, 5, 0)],
    "Armenia": [.bands(true, [RED, BLU, ORNG], nil)],
    // Gold field, two hoist stripes, maroon panel. The lion is deliberately absent — see the note
    // at the top of this file; a traced lion at reel size would read as a smudge.
    "Sri Lanka": [.rect(GOLD, 0, 0, 1, 1), .rect(GRN, 0.055, 0.07, 0.10, 0.86),
                  .rect(ORNG, 0.165, 0.07, 0.10, 0.86),
                  .rect(MAROON, 0.30, 0.07, 0.645, 0.86)],
    "Cuba": [.bands(true, [BLU, WHT, BLU, WHT, BLU], nil),
             .poly(RED, [(0, 0), (0.42, 0.5), (0, 1)]), .star(WHT, 0.135, 0.5, 0.13, 5, 0)],
    "Uruguay": [.bands(true, [WHT, BLU, WHT, BLU, WHT, BLU, WHT, BLU, WHT], nil),
                .rect(WHT, 0, 0, 0.44, 0.555), .sun(GOLD, 0.22, 0.28, 0.075, 0.15, 16)],
    "Latvia": [.bands(true, [MAROON, WHT, MAROON], [0.4, 0.2, 0.4])],
    "Paraguay": [.bands(true, [RED, WHT, BLU], nil), .ring(GRN, 0.5, 0.5, 0.15, 0.03),
                 .star(GOLD, 0.5, 0.5, 0.07, 5, 0)],

    // ---- set 8 ----
    "Trinidad and Tobago": [.rect(RED, 0, 0, 1, 1),
                            .poly(WHT, [(0, 0), (0.30, 0), (1, 1), (0.70, 1)]),
                            .poly(BLK, [(0.055, 0), (0.245, 0), (0.945, 1), (0.755, 1)])],
    "Israel": [.rect(WHT, 0, 0, 1, 1), .rect("#0038B8", 0, 0.12, 1, 0.13),
               .rect("#0038B8", 0, 0.75, 1, 0.13),
               .star("#0038B8", 0.5, 0.5, 0.20, 6, 0)],
    "Mali": [.bands(false, [GRN, GOLD, RED], nil)],
    "Palau": [.rect("#4AADD6", 0, 0, 1, 1), .disc("#FFDE00", 0.42, 0.5, 0.24)],
    "Croatia": [.bands(true, [RED, WHT, BLU], nil),
                .checker(RED, WHT, 5, 5, 0.415, 0.14, 0.17, 0.42)],
    "Congo": [.rect(GRN, 0, 0, 1, 1), .poly(RED, [(1, 0), (1, 1), (0, 1)]),
              .poly(YEL, [(1, 0), (0.42, 1), (0, 1), (0.58, 0)])],
    "Grenada": [.rect(RED, 0, 0, 1, 1), .poly(YEL, [(0.1, 0.14), (0.9, 0.14), (0.5, 0.5)]),
                .poly(GRN, [(0.1, 0.86), (0.9, 0.86), (0.5, 0.5)]),
                .poly(YEL, [(0.1, 0.14), (0.1, 0.86), (0.5, 0.5)]),
                .poly(GRN, [(0.9, 0.14), (0.9, 0.86), (0.5, 0.5)]),
                .disc(RED, 0.5, 0.5, 0.115), .star(YEL, 0.5, 0.5, 0.09, 5, 0)],
    "Uzbekistan": [.bands(true, [CYAN, WHT, GRN], nil),
                   .rect(RED, 0, 0.315, 1, 0.022), .rect(RED, 0, 0.663, 1, 0.022),
                   .crescent(WHT, 0.125, 0.16, 0.105, 0.088, 0.042),
                   .star(WHT, 0.245, 0.085, 0.034, 5, 0), .star(WHT, 0.245, 0.175, 0.034, 5, 0),
                   .star(WHT, 0.245, 0.265, 0.034, 5, 0), .star(WHT, 0.325, 0.130, 0.034, 5, 0),
                   .star(WHT, 0.325, 0.220, 0.034, 5, 0), .star(WHT, 0.405, 0.175, 0.034, 5, 0)],
    "Sudan": [.bands(true, [RED, WHT, BLK], nil), .poly(GRN, [(0, 0), (0.33, 0.5), (0, 1)])],
    "Marshall Islands": [.rect("#003893", 0, 0, 1, 1),
                         .poly(WHT, [(0, 1), (1, 0.06), (1, 0.30), (0, 1)]),
                         .poly(ORNG, [(0, 1), (1, 0.30), (1, 0.50), (0.30, 1)]),
                         .star(WHT, 0.24, 0.27, 0.17, 4, 0.39)],
    "Lithuania": [.bands(true, [GOLD, GRN, RED], nil)],
    "Lesotho": [.bands(true, [BLU, WHT, GRN], [0.36, 0.28, 0.36]),
                .poly(BLK, [(0.42, 0.56), (0.58, 0.56), (0.53, 0.44), (0.47, 0.44)])],
    "Argentina": [.bands(true, [SKY, WHT, SKY], nil), .sun(GOLD, 0.5, 0.5, 0.075, 0.135, 16)],
    "Bahrain": [.rect(WHT, 0, 0, 1, 1),
                .poly(RED, [(1, 0), (1, 1), (0.32, 1), (0.44, 0.888), (0.32, 0.777),
                            (0.44, 0.666), (0.32, 0.555), (0.44, 0.444), (0.32, 0.333),
                            (0.44, 0.222), (0.32, 0.111), (0.44, 0)])],
    "Sierra Leone": [.bands(true, [GRN, WHT, "#0072C6"], nil)],
    "Taiwan": [.rect(RED, 0, 0, 1, 1), .rect("#000095", 0, 0, 0.5, 0.5),
               .sun(WHT, 0.25, 0.25, 0.075, 0.155, 12)],
    "Cyprus": [.rect(WHT, 0, 0, 1, 1), .disc("#D57800", 0.47, 0.42, 0.15),
               .poly(OLIVE, [(0.38, 0.62), (0.5, 0.72), (0.62, 0.62), (0.5, 0.66)])],
    "Namibia": [.rect("#003580", 0, 0, 1, 1), .poly(GRN, [(1, 1), (1, 0.34), (0.30, 1)]),
                .poly(WHT, [(0, 0), (0.36, 0), (1, 1), (0.64, 1)]),
                .poly(RED, [(0.10, 0), (0.30, 0), (0.90, 1), (0.70, 1)]),
                .sun(GOLD, 0.26, 0.27, 0.062, 0.125, 12)],
    "Canada": [.bands(false, [RED, WHT, RED], [0.25, 0.5, 0.25]),
               .poly(RED, [(0.5, 0.10), (0.545, 0.28), (0.63, 0.245), (0.60, 0.42),
                           (0.72, 0.40), (0.70, 0.47), (0.79, 0.55), (0.60, 0.60),
                           (0.62, 0.68), (0.53, 0.66), (0.53, 0.90), (0.47, 0.90),
                           (0.47, 0.66), (0.38, 0.68), (0.40, 0.60), (0.21, 0.55),
                           (0.30, 0.47), (0.28, 0.40), (0.40, 0.42), (0.37, 0.245),
                           (0.455, 0.28)])],
    "Kyrgyzstan": [.rect(RED, 0, 0, 1, 1), .sun(GOLD, 0.5, 0.5, 0.135, 0.225, 40),
                   .ring(RED, 0.5, 0.5, 0.09, 0.022)],
    "Botswana": [.bands(true, [SKY, WHT, BLK, WHT, SKY], [0.34, 0.055, 0.21, 0.055, 0.34])],
    "Hong Kong": [.rect(RED, 0, 0, 1, 1), .starRing(WHT, 0.5, 0.5, 0.20, 0.075, 5)],
    "Vatican City": [.bands(false, [GOLD, WHT], nil), .disc("#C8A200", 0.75, 0.5, 0.14),
                     .ring("#8E7500", 0.75, 0.5, 0.14, 0.02)],
    "Seychelles": [.poly("#003F87", [(0, 0), (0, 1), (0.34, 1)]),
                   .poly(GOLD, [(0, 0), (0.34, 1), (0.66, 1)]),
                   .poly(RED, [(0, 0), (0.66, 1), (1, 1), (1, 0.66)]),
                   .poly(WHT, [(0, 0), (1, 0.66), (1, 0.84)]),
                   .poly(GRN, [(0, 0), (1, 0.84), (1, 1)])],
    "Dominica": [.bands(true, [GRN, YEL, BLK, WHT, GRN], [0.36, 0.06, 0.06, 0.06, 0.46]),
                 .bands(false, [GRN, YEL, BLK, WHT, GRN], [0.36, 0.06, 0.06, 0.06, 0.46]),
                 .disc(RED, 0.5, 0.5, 0.19), .starRing(GRN, 0.5, 0.5, 0.155, 0.035, 10)],
    "Saudi Arabia": [.rect("#006C35", 0, 0, 1, 1),
                     .rect(WHT, 0.16, 0.70, 0.68, 0.035)],
    "Guinea": [.bands(false, [RED, GOLD, GRN], nil)],
    "Vanuatu": [.bands(true, [RED, BLK, GRN], [0.46, 0.08, 0.46]),
                .poly(BLK, [(0, 0), (0.42, 0.5), (0, 1)]),
                .poly(GOLD, [(0, 0.06), (0.34, 0.5), (0, 0.94), (0, 0.84),
                             (0.24, 0.5), (0, 0.16)])],
    "Liechtenstein": [.bands(true, ["#002B7F", RED], nil),
                      .disc(GOLD, 0.25, 0.24, 0.095)],
    "Eswatini": [.bands(true, [SKY, GOLD, CRIM, GOLD, SKY], [0.29, 0.055, 0.31, 0.055, 0.29]),
                 .rect(BLK, 0.30, 0.44, 0.40, 0.045),
                 .rect(WHT, 0.30, 0.50, 0.40, 0.045)],
    "Syria": [.bands(true, [GRN, WHT, BLK], nil),
              .star(RED, 0.36, 0.5, 0.115, 5, 0), .star(RED, 0.64, 0.5, 0.115, 5, 0)],
    "Benin": [.rect(GOLD, 0, 0, 1, 1), .rect(GRN, 0, 0, 0.36, 1),
              .rect(RED, 0.36, 0.5, 0.64, 0.5)],
    "Timor-Leste": [.rect(RED, 0, 0, 1, 1), .poly(GOLD, [(0, 0), (0.52, 0.5), (0, 1)]),
                    .poly(BLK, [(0, 0), (0.32, 0.5), (0, 1)]),
                    .star(WHT, 0.135, 0.5, 0.115, 5, 0.62)],
    "United Kingdom": [.rect("#012169", 0, 0, 1, 1), .saltire(WHT, 0.20),
                       .saltire("#C8102E", 0.10), .cross(WHT, 0.5, 0.30),
                       .cross("#C8102E", 0.5, 0.18)],
    // Three fly stripes plus the eagle, simplified to a clean swept silhouette rather than the
    // crude quadrilateral the first pass produced.
    "Zambia": [.rect("#198A00", 0, 0, 1, 1), .rect(RED, 0.655, 0.42, 0.105, 0.58),
               .rect(BLK, 0.775, 0.42, 0.105, 0.58), .rect(ORNG, 0.895, 0.42, 0.105, 0.58),
               .poly(ORNG, [(0.83, 0.10), (0.95, 0.20), (0.86, 0.24), (0.90, 0.34),
                            (0.80, 0.27), (0.70, 0.33), (0.755, 0.22), (0.695, 0.16),
                            (0.79, 0.18)])],
    "Haiti": [.bands(true, ["#00209F", RED], nil), .rect(WHT, 0.38, 0.36, 0.24, 0.28)],
    "Afghanistan": [.bands(false, [BLK, RED, GRN], nil), .disc(WHT, 0.5, 0.5, 0.17),
                    .ring("#DDDDDD", 0.5, 0.5, 0.17, 0.018)],
    "Cape Verde": [.bands(true, ["#003893", WHT, RED, WHT, "#003893"],
                          [0.50, 0.083, 0.083, 0.083, 0.251]),
                   .starRing(GOLD, 0.375, 0.62, 0.19, 0.042, 10)],
    "Pakistan": [.rect("#01411C", 0, 0, 1, 1), .rect(WHT, 0, 0, 0.25, 1),
                 .crescent(WHT, 0.60, 0.55, 0.22, 0.185, 0.085),
                 .star(WHT, 0.775, 0.325, 0.095, 5, 0.32)],
]

// MARK: - Drawing

private func fPath(_ c: CGContext, _ pts: [(CGFloat, CGFloat)], _ r: CGRect, _ col: String) {
    guard pts.count > 2 else { return }
    c.setFillColor(oRGB(col))
    c.move(to: CGPoint(x: r.minX + pts[0].0 * r.width, y: CH - (r.minY + pts[0].1 * r.height)))
    for p in pts.dropFirst() {
        c.addLine(to: CGPoint(x: r.minX + p.0 * r.width, y: CH - (r.minY + p.1 * r.height)))
    }
    c.closePath(); c.fillPath()
}

private func fStar(_ c: CGContext, _ col: String, _ cx: CGFloat, _ cy: CGFloat, _ rad: CGFloat,
                   _ points: Int, _ rot: CGFloat, _ r: CGRect) {
    // Radius is expressed against the flag's HEIGHT so a star stays circular in a 3:2 rect.
    let R = rad * r.height
    let inner = points == 6 ? R * 0.577 : (points == 4 ? R * 0.34 : R * 0.382)
    var pts: [(CGFloat, CGFloat)] = []
    let x0 = r.minX + cx * r.width, y0 = r.minY + cy * r.height
    for i in 0..<(points * 2) {
        let a = -CGFloat.pi / 2 + rot + CGFloat(i) * .pi / CGFloat(points)
        let rr = i % 2 == 0 ? R : inner
        pts.append(((x0 + cos(a) * rr - r.minX) / r.width,
                    (y0 + sin(a) * rr - r.minY) / r.height))
    }
    fPath(c, pts, r, col)
}

private func fDisc(_ c: CGContext, _ col: String, _ cx: CGFloat, _ cy: CGFloat, _ rad: CGFloat,
                   _ r: CGRect) {
    let R = rad * r.height
    let x = r.minX + cx * r.width, y = CH - (r.minY + cy * r.height)
    c.setFillColor(oRGB(col))
    c.fillEllipse(in: CGRect(x: x - R, y: y - R, width: R * 2, height: R * 2))
}

private func drawPart(_ c: CGContext, _ p: FP, _ r: CGRect) {
    switch p {
    case let .bands(horizontal, cols, weights):
        let w = weights ?? Array(repeating: 1 / CGFloat(cols.count), count: cols.count)
        let total = w.reduce(0, +)
        var acc: CGFloat = 0
        for (i, col) in cols.enumerated() {
            let frac = w[i] / total
            if horizontal {
                sRect(c, CGRect(x: r.minX, y: r.minY + acc * r.height,
                                width: r.width, height: frac * r.height + 0.7), 0, oRGB(col))
            } else {
                sRect(c, CGRect(x: r.minX + acc * r.width, y: r.minY,
                                width: frac * r.width + 0.7, height: r.height), 0, oRGB(col))
            }
            acc += frac
        }
    case let .rect(col, x, y, w, h):
        sRect(c, CGRect(x: r.minX + x * r.width, y: r.minY + y * r.height,
                        width: w * r.width, height: h * r.height), 0, oRGB(col))
    case let .poly(col, pts):
        fPath(c, pts, r, col)
    case let .disc(col, cx, cy, rad):
        fDisc(c, col, cx, cy, rad, r)
    case let .ring(col, cx, cy, rad, width):
        let R = rad * r.height
        c.setStrokeColor(oRGB(col)); c.setLineWidth(width * r.height)
        c.addPath(CGPath(ellipseIn: CGRect(x: r.minX + cx * r.width - R,
                                           y: CH - (r.minY + cy * r.height) - R,
                                           width: R * 2, height: R * 2), transform: nil))
        c.strokePath()
    case let .star(col, cx, cy, rad, points, rot):
        fStar(c, col, cx, cy, rad, points, rot, r)
    case let .crescent(col, cx, cy, rOut, rIn, dx):
        // Punched with an even-odd fill so the bite is a real hole, not a second-colour disc that
        // only works when the field behind it happens to be flat.
        let RO = rOut * r.height, RI = rIn * r.height
        let x = r.minX + cx * r.width, y = CH - (r.minY + cy * r.height)
        let p = CGMutablePath()
        p.addEllipse(in: CGRect(x: x - RO, y: y - RO, width: RO * 2, height: RO * 2))
        p.addEllipse(in: CGRect(x: x - RI + dx * r.height, y: y - RI,
                                width: RI * 2, height: RI * 2))
        c.saveGState(); c.setFillColor(oRGB(col)); c.addPath(p); c.fillPath(using: .evenOdd)
        c.restoreGState()
    case let .cross(col, xPos, thick):
        let tw = thick * r.height
        sRect(c, CGRect(x: r.minX + xPos * r.width - tw / 2, y: r.minY, width: tw,
                        height: r.height), 0, oRGB(col))
        sRect(c, CGRect(x: r.minX, y: r.minY + r.height / 2 - tw / 2, width: r.width,
                        height: tw), 0, oRGB(col))
    case let .saltire(col, thick):
        let t = thick * r.height
        c.saveGState()
        c.addRect(CGRect(x: r.minX, y: CH - r.maxY, width: r.width, height: r.height)); c.clip()
        c.setStrokeColor(oRGB(col)); c.setLineWidth(t)
        c.move(to: CGPoint(x: r.minX, y: CH - r.minY)); c.addLine(to: CGPoint(x: r.maxX, y: CH - r.maxY))
        c.move(to: CGPoint(x: r.minX, y: CH - r.maxY)); c.addLine(to: CGPoint(x: r.maxX, y: CH - r.minY))
        c.strokePath(); c.restoreGState()
    case let .sun(col, cx, cy, rCore, rRay, rays):
        let x = r.minX + cx * r.width, y = CH - (r.minY + cy * r.height)
        c.setFillColor(oRGB(col))
        let RC = rCore * r.height, RR = rRay * r.height
        let step = CGFloat.pi * 2 / CGFloat(rays)
        for i in 0..<rays {
            let a = CGFloat(i) * step
            c.move(to: CGPoint(x: x + cos(a - step * 0.22) * RC, y: y + sin(a - step * 0.22) * RC))
            c.addLine(to: CGPoint(x: x + cos(a) * RR, y: y + sin(a) * RR))
            c.addLine(to: CGPoint(x: x + cos(a + step * 0.22) * RC, y: y + sin(a + step * 0.22) * RC))
            c.closePath()
        }
        c.fillPath()
        c.fillEllipse(in: CGRect(x: x - RC, y: y - RC, width: RC * 2, height: RC * 2))
    case let .checker(a, b, cols, rows, x, y, w, h):
        for i in 0..<cols {
            for j in 0..<rows {
                let col = (i + j) % 2 == 0 ? a : b
                sRect(c, CGRect(x: r.minX + (x + CGFloat(i) * w / CGFloat(cols)) * r.width,
                                y: r.minY + (y + CGFloat(j) * h / CGFloat(rows)) * r.height,
                                width: w / CGFloat(cols) * r.width + 0.6,
                                height: h / CGFloat(rows) * r.height + 0.6), 0, oRGB(col))
            }
        }
    case let .starRing(col, cx, cy, rad, starR, n):
        for i in 0..<n {
            let a = -CGFloat.pi / 2 + CGFloat(i) * .pi * 2 / CGFloat(n)
            fStar(c, col, cx + cos(a) * rad * r.height / r.width, cy + sin(a) * rad, starR, 5, 0, r)
        }
    }
}

/// True when a real vector flag exists for this country.
public func hasVectorFlag(_ country: String) -> Bool { FLAGS[country] != nil }

/// Draw a country's flag into `rect` (y-DOWN page coordinates), crisp at any size.
///
/// `fallback` is used when there is no vector definition: the country's own two theme colours as
/// simple bands, which is honest — it does not pretend to be the flag, and it still carries the
/// country's colour identity.
public func vFlag(_ c: CGContext, _ country: String, in rect: CGRect, corner: CGFloat = 10,
                  fallback: (String, String)? = nil, border: Bool = true) {
    c.saveGState()
    if corner > 0 {
        c.addPath(CGPath(roundedRect: CGRect(x: rect.minX, y: CH - rect.maxY, width: rect.width,
                                             height: rect.height), cornerWidth: corner,
                         cornerHeight: corner, transform: nil))
        c.clip()
    }
    if let parts = FLAGS[country] {
        sRect(c, rect, 0, oRGB("#FFFFFF"))
        for p in parts { drawPart(c, p, rect) }
    } else if let fb = fallback {
        drawPart(c, .bands(true, [fb.0, fb.1, fb.0], [0.36, 0.28, 0.36]), rect)
    } else {
        sRect(c, rect, 0, oRGB("#CCCCCC"))
    }
    c.restoreGState()
    if border {
        c.setStrokeColor(oRGB("#000000", 0.16)); c.setLineWidth(max(1.5, rect.height * 0.012))
        c.addPath(CGPath(roundedRect: CGRect(x: rect.minX, y: CH - rect.maxY, width: rect.width,
                                             height: rect.height), cornerWidth: corner,
                         cornerHeight: corner, transform: nil))
        c.strokePath()
    }
}

/// Convenience: a flag of the given HEIGHT centred on a point, at the usual 3:2 ratio.
public func vFlagAt(_ c: CGContext, _ country: String, centre: CGPoint, height: CGFloat,
                    corner: CGFloat = 10, fallback: (String, String)? = nil, border: Bool = true) {
    let w = height * 1.5
    vFlag(c, country, in: CGRect(x: centre.x - w / 2, y: centre.y - height / 2,
                                 width: w, height: height),
          corner: corner, fallback: fallback, border: border)
}

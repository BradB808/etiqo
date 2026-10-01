# Drawing API for the ADVERT set

Everything below already exists and compiles. Do not edit any shared file; write only your own
`scenes_*.swift`. Every scene is one function, self-contained, no shared state.

## Coordinates — read this first

The CGContext is **y-UP** (origin bottom-left, 1080 x 1920). Every helper below takes **y-DOWN page
coordinates** (origin top-left) and flips internally. So `sRect(c, CGRect(x:0,y:100,...))` draws
100px from the **top**. When you drop to raw CGContext calls (`c.fill`, `c.addPath`, `c.move(to:)`)
you must convert yourself with `CH - y`. Mixing the two up is the single most common bug here.

## Canvas

```swift
let CW: CGFloat = 1080      // width
let CH: CGFloat = 1920      // height
let SAFE_TOP: CGFloat = 200 // nothing meaningful above this
let SAFE_BOTTOM: CGFloat = 1670  // nothing below this: Instagram's caption UI covers it
```

## Shape primitives (y-down)

```swift
oRGB(_ hex: String, _ alpha: CGFloat = 1) -> CGColor      // "#RRGGBB" ONLY, 6 digits, never 8
sRect(_ c: CGContext, _ r: CGRect, _ cornerRadius: CGFloat, _ col: CGColor)
sEllipse(_ c: CGContext, _ centre: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ col: CGColor)
sLine(_ c: CGContext, _ a: CGPoint, _ b: CGPoint, _ width: CGFloat, _ col: CGColor)   // round caps
sPoly(_ c: CGContext, _ pts: [CGPoint], _ col: CGColor)   // closed, filled
sGlyph(_ c: CGContext, _ s: String, at: CGPoint, size: CGFloat, alpha: CGFloat = 1, rot: CGFloat = 0)
sRnd(_ n: Int) -> CGFloat                                  // deterministic 0..1 hash, NOT random
```

`sGlyph` renders emoji. **Never call it with size > 150** — Apple Color Emoji is a bitmap font whose
largest strike is 160px, so anything bigger is visibly pixelated. For a flag at any size use
`vFlag`.

## Type

```swift
sFont(_ size: CGFloat, _ w: NSFont.Weight) -> CTFont       // SF Pro Rounded. .heavy .bold .semibold .medium
sText(_ c: CGContext, _ s: String, _ f: CTFont, _ col: CGColor, cx: CGFloat, top: CGFloat,
      width: CGFloat, align: NSTextAlignment = .center, gap: CGFloat = 0, track: CGFloat = 0)
fit(_ s: String, _ w: NSFont.Weight, width:, maxH:, from:, to:, gapRatio: CGFloat = 0) -> CTFont
hgt(_ s: String, _ f: CTFont, width: CGFloat, gap: CGFloat = 0) -> CGFloat
wid(_ s: String, _ f: CTFont, track: CGFloat = 0) -> CGFloat
```

Always size body text with `fit`, then measure with `hgt`, then position. Never hard-code a font
size for text whose length you do not control.

## Timing

```swift
q(_ f: Int, _ from: Int, _ len: Int) -> CGFloat   // 0..1 progress of a window, clamped
ease(_ t)      // easeOutCubic — decelerate into place
easeIO(_ t)    // ease in and out — for travel between two rests
back(_ t, _ overshoot: CGFloat = 2.2)  // overshoot and settle; use for anything that lands
wob(_ t, _ amplitude, _ cycles = 4)    // decaying sine, for shake / wobble / settle
pulse(_ t)     // 0 -> 1 -> 0
blinkOf(_ f: Int) -> CGFloat           // pass straight to ollie(blink:)
```

198 frames at 30fps = 6.6s. `f` is the frame number, 0..197. A beat listed as "2.4-3.8s" is
frames 72 to 114.

## Shared furniture — use these, do not reinvent

```swift
ground(_ c, deep: CGColor, accent: CGColor, f: Int, pattern: APat? = nil,
       rays: Bool = true, halftone: Bool = true)
headline(_ c, _ text: String, f: Int, at: Int = 4, top: CGFloat = 230, maxH: CGFloat = 230,
         ink: CGColor = INK, width: CGFloat = 920) -> CGFloat    // returns y where it ends
caption(_ c, _ text: String, f: Int, at: Int, bottom: CGFloat = SAFE_BOTTOM,
        width: CGFloat = 940, rim: CGColor = oRGB("#F0E2C8")) -> CGFloat  // returns y of its top
chip(_ c, _ s: String, f: Int, ink: CGColor = INK, y: CGFloat = 150)
confetti(_ c, progress: CGFloat, at: CGPoint, n: Int = 60, cols: [CGColor] = [...])
let INK = oRGB("#FFF6EC"); let RIM_L = oRGB("#FFF6EC"); let RIM_D = oRGB("#2A1B14")
```

**Every scene must call `headline(...)` and `caption(...)`.** The caption is the payoff line and it
must appear late, typically `at: 100`-`130`.

## Texture and design

```swift
enum APat { case dots, chevron, grid, waves, terrazzo, stripes, arcs }
aPattern(_ c, _ rect: CGRect, _ kind: APat, ink: CGColor, scale: CGFloat = 1, phase: CGFloat = 0)
aHalftone(_ c, _ rect: CGRect, colour: CGColor, pitch: CGFloat = 26, angle: CGFloat = 0.4,
          from: CGFloat = 1.0, to: CGFloat = 0.0)
aRays(_ c, at: CGPoint, count: Int, radius: CGFloat, colour: CGColor, spin: CGFloat = 0)
aSticker(_ c, _ path: CGPath, fill: CGColor, rim: CGColor = oRGB("#FFFDF7"),
         width: CGFloat = 18, drop: CGFloat = 10)   // die-cut outline + drop. path is y-UP already.
aShade(_ col: CGColor, _ k: CGFloat) -> CGColor     // k<1 darkens
aTint(_ col: CGColor, _ k: CGFloat) -> CGColor      // k>0 lightens toward white
aIsoBlock(_ c, top: CGPoint, w: CGFloat, h: CGFloat, colour: CGColor)
aTornEdge(_ c, y: CGFloat, colour: CGColor, seed: Int, above: Bool = true, amp: CGFloat = 24)
aRibbon(_ c, _ rect: CGRect, colour: CGColor, notch: CGFloat = 34)
aStampRing(_ c, at: CGPoint, radius: CGFloat, colour: CGColor, width: CGFloat = 9)
aRingText(_ c, _ s: String, centre: CGPoint, radius: CGFloat, font: CTFont, colour: CGColor,
          start: CGFloat = 0, spread: CGFloat = .pi, flip: Bool = false)
```

`aSticker` takes a path already in **y-UP** context space — build it with `CH - y`.

## Flags — vector, sharp at any size

```swift
vFlag(_ c, _ country: String, in rect: CGRect, corner: CGFloat = 10,
      fallback: (String, String)? = nil, border: Bool = true)     // rect is y-DOWN
vFlagAt(_ c, _ country: String, centre: CGPoint, height: CGFloat, corner: CGFloat = 10,
        fallback: (String, String)? = nil, border: Bool = true)   // 3:2, centred
hasVectorFlag(_ country: String) -> Bool
```

Use the country name exactly as it appears in the spec. Pass
`fallback: (s8(r,"deep"), s8(r,"accent"))` so an unknown country still gets its own colours.

## The mascot

```swift
ollie(_ c, feet: CGPoint, scale: CGFloat, expr: OllieExpr = .neutral, pose: OlliePose = .idle,
      lean: CGFloat = 0, blink: CGFloat = 0, look: CGPoint = .zero, spin: CGFloat = 0,
      squash: CGFloat = 0, limbs: Bool = true, shadow: Bool = true,
      rim: CGColor? = nil, rimWidth: CGFloat = 13, canvasHeight: CGFloat)

enum OllieExpr { case neutral, happy, delighted, shocked, worried, wink, thinking, sad, cheeky }
enum OlliePose { case idle, point, armsUp, hold, shrug, wave, chin, presentLeft, presentRight }
```

- `feet` is y-DOWN. `canvasHeight: CH` always.
- At `scale: 1.0` he is about 310px tall. Use 0.8–1.4 for a hero, 0.5–0.7 for a bit-part.
- **Always pass `rim:`** — `RIM_L` on a dark or saturated ground, `RIM_D` on cream or paper.
  Without it his limbs vanish on any ground near `#8E3417`.
- Argument order is fixed: `blink:` comes before `spin:` and `squash:`.
- He is optional. Many scenes are better without him.

## THESE ARE ADVERTS, not editorial posts

Read this before anything else. It changes what "good" means here.

- **The hook must land by ~1.2s.** A paid impression is skippable and most are skipped. Open on
  movement, never on a static title card.
- **The app must be visibly on screen.** An advert that never shows the product is a poster. Use
  `device(...)` with `assets.shot`.
- **The badge is the call to action** and `adCTA` holds it to the end of the reel. Do not draw your
  own badge, do not restyle Apple's, do not scale it non-proportionally.
- **All ten are one campaign.** Headline at the top, hero in the middle, CTA at the bottom, same
  positions every time. Only the hero differs. Do not move the furniture.

## The scene function

```swift
func adMistakeMontage(_ c: CGContext, _ r: AD, _ f: Int, _ assets: AdAssets) {
    adGround(c, top: aCol(r, "top", "#2A211C"), deep: aCol(r, "deep", "#140F0C"), f: f)
    adHeadline(c, a8(r, "headline"), f: f)
    // ... the hero, between AD_HERO_TOP (470) and AD_HERO_BOTTOM (1330) ...
    device(c, assets.shot, centre: CGPoint(x: CW/2, y: 900), width: 460)
    adCTA(c, sub: a8(r, "sub"), cta: a8(r, "cta"), badge: assets.badge, f: f)
}
```

`r` keys: `id`, `scene`, `top`, `deep`, `ink`, `headline`, `sub`, `cta`, and per-advert extras
(`flags`, `land`, `native`, `roman`, `gloss`, `flag`). Read strings with `a8(r, "key")`, colours
with `aCol(r, "key", "#fallback")`, arrays with `r["flags"] as? [String]`.

`assets` carries the decoded images: `assets.shot` (the app screenshot), `assets.badge` (Apple's
badge) and `assets.screens` (extra captures, for the scene that cycles them).

## Advert furniture — use these, never reinvent

```swift
adGround(_ c, top: CGColor, deep: CGColor, f: Int)
adHeadline(_ c, _ text: String, f: Int, at: Int = 2, top: CGFloat = 210, maxH: CGFloat = 230,
           ink: CGColor = AD_INK) -> CGFloat
adCTA(_ c, sub: String, cta: String, badge: CGImage?, f: Int, at: Int = 118)
let AD_HERO_TOP: CGFloat = 470     // the hero lives between these two
let AD_HERO_BOTTOM: CGFloat = 1330
```

Timing helpers are `aq` `aEase` `aIO` `aBack` `aWob` `aPulse` `aBlink`; type helpers are `aFit`
`aHgt` `aWid`. Same semantics as the reel set, `a`-prefixed so they cannot clash.

## The phone

```swift
device(_ c, _ shot: CGImage?, centre: CGPoint, width: CGFloat, rotation: CGFloat = 0,
       turn: CGFloat = 0, alpha: CGFloat = 1, cropTop: CGFloat = 0)
deviceCycling(_ c, _ shots: [CGImage], at t: CGFloat, hold: CGFloat, centre: CGPoint,
              width: CGFloat, rotation: CGFloat, alpha: CGFloat)
```

`turn` fakes depth by squashing the width and adding a visible side edge — it sells a turned phone
far better than rotation alone. A width of 420–520 reads well inside the hero band.

## Rules

1. **The hero stays between y=470 and y=1330.** Above that is the headline, below is the CTA and
   Apple's badge — never draw over either.
2. Save and restore around every transform: `c.saveGState()` / `c.restoreGState()`, balanced.
3. No `Date()`, no `Math.random`, no file or network access. `sRnd(i)` for anything pseudo-random.
4. `oRGB` takes **six** hex digits. `oRGB("#00000018")` silently parses as dark blue — pass alpha
   as the second argument instead.
5. Prefer many small flat shapes over one clever path. This is a flat vector style.
6. The frame must never be empty or static for more than ~15 frames.
7. Read at thumbnail size: big shapes, high contrast, one clear focal point.

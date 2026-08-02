# Cultra — Design Specification v1.0

**Status:** Authoritative. This document supersedes all research briefs and the current
`Cultra/Design/Theme.swift`. Where it conflicts with existing code, this document wins and the code
is migrated (see §11 Migration).

**Audience:** the engineer building the app. Every number here is final. There are no options to
choose between. If something is not specified here, it is not in v1.

**Platform:** SwiftUI, Xcode 26.6, **deployment target iOS 18.0**, designed for iOS 26.
Rationale: every iOS 26 API is behind one wrapper file (§10), which costs ~150 lines and keeps the
app installable on the iOS 18 install base that still exists in 2026. Screens never contain
`#available`.

---

## 1. Product concept & tone

### 1.1 Pitch

> **Cultra** — the reference book you'd actually read, in your pocket, with no signal.
> Learn how to behave in 200 countries before you land, and look it up in five seconds when you're
> already there.

### 1.2 What it is structurally

- **200 countries.** 155 `core` (3 rules/module, 10 quiz Q), 45 `deep` (5 rules/module, 16 quiz Q).
- **8 fixed modules per country**, always this order: `greetings`, `dining`, `giftsHospitality`,
  `communication`, `dressAppearance`, `businessWork`, `publicLife`, `beliefsTaboos`.
- **Everything is bundled locally.** No network. No account. No spinners.
- **Two modes that share one corpus:** *learning* (engagement) and *reference* (rescue). Reference is
  never gated behind learning progress. Not ever. A traveller at a dinner table has five seconds.

### 1.3 Personality

Cultra is a well-travelled friend who has been to the place, knows the rules, tells you exactly what
to do, and never makes you feel stupid for not knowing. Warm, specific, curious, faintly amused,
never smug. Confident about facts, honest about variance.

Three feelings, in priority order:
1. **Prepared** — "I know what to do when I land."
2. **Respected** — the app never scolds, never guilts, never manufactures anxiety.
3. **Delighted** — the passport metaphor, the stamp, the surprising fun fact.

### 1.4 Voice rules (enforce in a CI lint over all user-facing strings)

| Rule | Do | Never |
|---|---|---|
| Second person about **situations** | "When you're handed a business card…" | "The Japanese are formal" |
| Ban the bare national plural | "In most of the country, the expectation is…" | "Germans are…", "Brazilians love…" |
| Always give the *why* | "…because the step up is the boundary between outside and inside." | A bare rule with no reason |
| Lead with consequence severity | "This one genuinely offends." / "Get this wrong and nothing happens." | A flat list of equal-weight taboos |
| Name variance specifically | "In Casablanca this is relaxed; in smaller towns it isn't." | "Of course, individuals differ." |
| No accusation on progress surfaces | "New week. Your 41-day best is still yours." | "You lost your streak", "Don't break it!" |
| No exoticising register | "Shoes come off at the raised step." | "They still believe…", "charmingly traditional" |
| Errors are corrections, not failures | "Actually…" | "Wrong!", "Incorrect" |
| Uncertainty lives in the copy, not a footer | "This varies a lot by region." | A legal disclaimer nobody reads |

**Lint rules to ship (`Tools/lint_copy.mjs`, run in CI):**
1. Regex-fail on `\b(the )?(Japanese|Germans|Brazilians|Americans|…)\s+(are|do|don't|love|hate)\b`
   built from the 200 demonyms in `manifest.json`.
2. Regex-fail on `lost|losing|broke|don't lose|about to lose|failed|failure` in any string keyed
   under `streak.*`, `empty.*`, `result.incorrect.*`.
3. Regex-fail on `Wrong|Incorrect|❌` in quiz result strings.
4. Warn on any string >`maxLen` for its schema field (titles ≤48, do/dont ≤90, checklist ≤80).

### 1.5 The three content tiers, styled differently

The failure every competitor makes is flattening these into one undifferentiated list of "facts".
Cultra styles them distinctly, and the styling is load-bearing.

| Tier | What it is | Where it comes from | UI treatment |
|---|---|---|---|
| **Rules** | High confidence, low variance, actionable | `modules[].rules` with `severity: essential`/`important` | Rule Card, unhedged, severity chip, New York prose |
| **Norms** | Typical but variable | `severity: good-to-know`, `tipping`, `etiquetteChecklist` | Rule Card with a "varies" note line under the body |
| **Tendencies** | Framework-level, contested | `cultureProfile` (6 axes) | **Never a number to memorise.** Dumbbell dot plot vs the user's home country, with an overlap band. Tapping a row opens a *scenario*, not a score. |

---

## 2. Design tokens

Namespace: `enum CU` (already exists in `Cultra/Design/Theme.swift`). Keep the namespace, replace
the values. All colours ship as light/dark pairs via `Color.adaptive(light:dark:)`, which already
exists and is correct.

### 2.1 Palette — "Passport" (violet-indigo / jade / coral). FINAL.

**Why this one:** the app puts 200 maximum-chroma national flags on screen. Violet-indigo is
effectively absent from national flags, so the brand can be loud without ever colliding with
content. And `#5540DC` on white is **6.7:1** — it clears AA as *body text*, so the brand colour can
carry links and labels rather than being confined to fills. Neither of the alternatives (persimmon,
cobalt/lime) can do both.

#### Brand ramp

| Token | Hex | Use |
|---|---|---|
| `brand50` | `#F1EEFF` | light-mode tint fill |
| `brand100` | `#E2DCFF` | light-mode tint fill, pressed |
| `brand300` | `#A99BFF` | disabled brand text on dark |
| `brand400` | `#8B7BFF` | **dark-mode primary** |
| `brand500` | `#6B57F5` | gradient mid-stop only |
| `brand600` | `#5540DC` | **light-mode primary** |
| `brand700` | `#4432B0` | light-mode pressed |
| `brand900` | `#241B60` | dark-mode deep gradient stop |

#### Semantic colours

| Token | Light | Dark | Light tint | Dark tint |
|---|---|---|---|---|
| `primary` | `#5540DC` | `#8B7BFF` | `#F1EEFF` | `#1C1640` |
| `secondary` (jade) | `#0E9C89` | `#35D6BE` | `#E3F7F3` | `#0C2E2A` |
| `accent` (coral) | `#E0356A` | `#FF6E92` | `#FDE9EF` | `#33111E` |
| `success` | `#0E9F5C` | `#3ADE8F` | `#E4F8EE` | `#0C2A1C` |
| `warning` | `#B8730A` text / `#F5A524` fill | `#FFC24D` | `#FEF3DC` | `#2E2208` |
| `danger` | `#B42318` | `#FF8A7E` | `#FDECEA` | `#2E1210` |
| `gold` (seal/rank only) | `#A9752B` | `#E3B25C` | `#FBF1DF` | `#2B2008` |

`accent` (coral) is reserved for **streak / weekly-ring / trip countdown** and nothing else.
`gold` is reserved for **Sealed countries and Traveller Rank** and nothing else. One tint per
control, never two coloured controls adjacent (HIG Color).

#### Severity (content classification — always icon + word + colour, never colour alone)

| Severity | Fg light | Fg dark | Tint light | Tint dark | SF Symbol |
|---|---|---|---|---|---|
| `essential` | `#B42318` | `#FF8A7E` | `#FDECEA` | `#2E1210` | `exclamationmark.triangle.fill` |
| `important` | `#B8730A` | `#FFC24D` | `#FEF3DC` | `#2E2208` | `exclamationmark.circle.fill` |
| `good-to-know` | `#5540DC` | `#8B7BFF` | `#F1EEFF` | `#1C1640` | `lightbulb.fill` |

#### Quiz feedback (deliberately not the severity colours)

| State | Fg light | Fg dark | Tint light | Tint dark | Symbol |
|---|---|---|---|---|---|
| correct | `#0E9F5C` | `#3ADE8F` | `#E4F8EE` | `#0C2A1C` | `checkmark.circle.fill` |
| incorrect | `#B8730A` | `#FFC24D` | `#FEF3DC` | `#2E2208` | `arrow.uturn.left.circle.fill` |

**Incorrect is amber, never red.** Red reads as danger and failure; Cultra's premise is "here's what
you didn't know yet". The haptic is `.warning`, never `.error`.

#### Surface ramp — 5 steps

Light mode (violet-tinted ~2% chroma):

| Token | Hex | Use |
|---|---|---|
| `surface0` | `#FAF9FE` | app canvas |
| `surface1` | `#FFFFFF` | card, list row |
| `surface2` | `#F2F1F9` | inset fill, grouped section, search field, progress track |
| `surface3` | `#E8E6F2` | pressed state, segmented control track |
| `surface4` | `#D8D5E8` | disabled fill, strong divider |

Dark mode:

| Token | Hex | Use |
|---|---|---|
| `surface0` | `#0A0912` | app canvas |
| `surface1` | `#13111D` | card, list row |
| `surface2` | `#1B1929` | inset fill, grouped section |
| `surface3` | `#252235` | pressed, elevated sheet |
| `surface4` | `#322E45` | menu, popover, disabled fill |

**Note the inversion.** Light: canvas is *tinted*, card is *white*. Dark: canvas is *darkest*, card
is *lighter*. In dark mode elevation is expressed by climbing the ramp, **not by shadow**.

#### Text ramp

| Token | Light | Dark | Use |
|---|---|---|---|
| `text` | `#14112A` | `#F6F4FF` | headings, body |
| `textSoft` | `#514C6B` | `#B4AFCE` | secondary, captions |
| `textFaint` | `#837E9E` | `#7F7A9B` | eyebrows, metadata, disabled |
| `onBrand` | `#FFFFFF` | `#0A0912` | text on a filled brand surface |

#### Strokes

| Token | Light | Dark |
|---|---|---|
| `hairline` | `#171430` @ 8% | `#FFFFFF` @ 10% |
| `hairlineStrong` | `#171430` @ 16% | `#FFFFFF` @ 18% |
| `focusRing` | `primary` | `primary` |

### 2.2 Swift

```swift
enum CU {
  enum C {
    // brand ramp
    static let brand50  = Color.adaptive(light: "#F1EEFF", dark: "#F1EEFF")
    static let brand400 = Color(hex: "#8B7BFF")
    static let brand600 = Color(hex: "#5540DC")
    static let brand900 = Color(hex: "#241B60")

    // semantic
    static let primary      = Color.adaptive(light: "#5540DC", dark: "#8B7BFF")
    static let primaryTint  = Color.adaptive(light: "#F1EEFF", dark: "#1C1640")
    static let secondary    = Color.adaptive(light: "#0E9C89", dark: "#35D6BE")
    static let secondaryTint = Color.adaptive(light: "#E3F7F3", dark: "#0C2E2A")
    static let accent       = Color.adaptive(light: "#E0356A", dark: "#FF6E92")
    static let accentTint   = Color.adaptive(light: "#FDE9EF", dark: "#33111E")
    static let success      = Color.adaptive(light: "#0E9F5C", dark: "#3ADE8F")
    static let successTint  = Color.adaptive(light: "#E4F8EE", dark: "#0C2A1C")
    static let warning      = Color.adaptive(light: "#B8730A", dark: "#FFC24D")
    static let warningFill  = Color.adaptive(light: "#F5A524", dark: "#FFC24D")
    static let warningTint  = Color.adaptive(light: "#FEF3DC", dark: "#2E2208")
    static let danger       = Color.adaptive(light: "#B42318", dark: "#FF8A7E")
    static let dangerTint   = Color.adaptive(light: "#FDECEA", dark: "#2E1210")
    static let gold         = Color.adaptive(light: "#A9752B", dark: "#E3B25C")
    static let goldTint     = Color.adaptive(light: "#FBF1DF", dark: "#2B2008")

    // surfaces
    static let surface0 = Color.adaptive(light: "#FAF9FE", dark: "#0A0912")
    static let surface1 = Color.adaptive(light: "#FFFFFF", dark: "#13111D")
    static let surface2 = Color.adaptive(light: "#F2F1F9", dark: "#1B1929")
    static let surface3 = Color.adaptive(light: "#E8E6F2", dark: "#252235")
    static let surface4 = Color.adaptive(light: "#D8D5E8", dark: "#322E45")

    // text
    static let text      = Color.adaptive(light: "#14112A", dark: "#F6F4FF")
    static let textSoft  = Color.adaptive(light: "#514C6B", dark: "#B4AFCE")
    static let textFaint = Color.adaptive(light: "#837E9E", dark: "#7F7A9B")
    static let onBrand   = Color.adaptive(light: "#FFFFFF", dark: "#0A0912")

    // strokes
    static let hairline       = Color.adaptive(light: "#17143014", dark: "#FFFFFF1A")
    static let hairlineStrong = Color.adaptive(light: "#17143029", dark: "#FFFFFF2E")
  }
}
```

`Color.adaptive` and `Color(hex:)` (which already handles 8-digit `#RRGGBBAA`) are unchanged from the
existing `Theme.swift`.

### 2.3 Spacing scale

Ten steps. Never use a value that isn't on this scale.

| Token | pt | Typical use |
|---|---|---|
| `s2` | 2 | icon-to-text optical nudge |
| `s4` | 4 | inside a chip |
| `s8` | 8 | icon–label gap, chip padding |
| `s12` | 12 | tight stack, list row internal |
| `s16` | 16 | card padding (compact), standard stack |
| `s20` | 20 | **gutter** — every screen's horizontal inset |
| `s24` | 24 | card padding (standard), section internal |
| `s32` | 32 | between sections |
| `s40` | 40 | above a section header after a hero |
| `s56` | 56 | hero top padding, empty-state vertical rhythm |

```swift
enum S { static let s2:CGFloat=2, s4=4, s8=8, s12=12, s16=16,
                    s20=20, s24=24, s32=32, s40=40, s56=56
         static let gutter: CGFloat = 20 }
```

### 2.4 Corner radii

**Always `style: .continuous`. Never `.circular`.**
**Nesting rule (non-negotiable): inner radius = outer radius − padding.** A 24pt card with 16pt
padding holds 8pt inner elements.

| Token | pt | Use |
|---|---|---|
| `r8` | 8 | inline tag, flag mask at 26pt |
| `r10` | 10 | nested inside a 20pt card with 10pt padding |
| `r14` | 14 | list row, chip, quiz option row, flag mask at 40pt |
| `r20` | 20 | **standard card** |
| `r28` | 28 | hero card, country card, feature card |
| `r36` | 36 | sheet / full-screen modal top corners |
| `pill` | 999 | buttons, pills, XP bar, progress track |

### 2.5 Elevation

**Hairline first, shadow second.** The border defines the card. The shadow only says "this is
floating above other content." Most cards in Cultra have **no shadow at all**.

| Level | Where | Light | Dark |
|---|---|---|---|
| `e0` | standard card, list row | hairline 0.75pt, no shadow | hairline 0.75pt, no shadow, surface1 |
| `e1` | hero card, floating pill, toast | `.black 0.05 / r1 / y1` + `.black 0.10 / r24 / y12` | no ambient; surface2 + specular stroke |
| `e2` | sheet, menu, popover, stamp mid-flight | `.black 0.06 / r2 / y1` + `.black 0.14 / r36 / y18` | `.black 0.5 / r2 / y1` only; surface3 |
| `e3` | passport stamp landing (transient) | `.black 0.20 / r30 / y16`, animates to e1 over 180ms | same |

**Specular top-edge stroke.** Applied to every `e1` and `e2` surface. This is the single biggest
upgrade in dark mode — a stroke brighter at the top than the bottom simulates a light source above
and makes flat surfaces read as physical objects.

```swift
struct SpecularStroke: ViewModifier {
    var radius: CGFloat
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.overlay {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: scheme == .dark
                          ? [.white.opacity(0.14), .white.opacity(0.03)]
                          : [.white.opacity(0.90), .white.opacity(0.00)],
                        startPoint: .top, endPoint: .bottom),
                    lineWidth: 0.75)
        }
    }
}
```

### 2.6 Stroke rules

- Hairlines are **0.75pt**, not 1pt. 0.75 renders as a true hairline at 3x and reads more expensive.
- Emphasis is a **higher-opacity hairline** (`hairlineStrong`), never an added shadow.
- Selection is a **2pt** `primary` stroke *inset* by 1pt, plus a `primaryTint` fill. Never a glow.
- Every flag gets a **1pt inner hairline** (see §8) — mandatory, no exceptions.
- Focus ring (keyboard/Switch Control): 2pt `primary`, 3pt outside offset.

### 2.7 Gradients & texture

- Surface gradients are **6–10% lightness deltas at ~160°**. Never rainbows.
- The country hero uses a `MeshGradient` (iOS 18+) built from the clamped derived country colours,
  blurred `radius: 40`, `opacity(0.55)`, behind the flag. **Mesh gradients are for hero surfaces
  only** — never behind body content.
- **Noise: a tiled 128px monochrome grain PNG at `opacity(0.04)`, `.blendMode(.overlay)`, applied
  only over gradients.** Gradients band visibly on OLED; this kills it. Above 6% it looks like a
  texture, which is dated. Asset: `Assets.xcassets/grain128`.
- **Liquid Glass never appears in the content layer.** See §10.3 for the exact allocation.

---

## 3. Typography scale

**Split: SF Pro 70% / SF Rounded 20% / New York 10%.**
Rounded carries numerals, buttons, badges and tab labels — enough to have a voice, not enough to
infantilise. New York carries *cultural content prose only*, which creates a real distinction
between "app chrome" (SF) and "knowledge" (NY). New York never appears on a control.

All recipes below are Dynamic Type–scaling. Never use a fixed `.font(.system(size:))` without
`relativeTo:` on anything containing user-readable content.

| Style | Family / design | Size | Weight | Tracking | Line spacing | Scales rel. to |
|---|---|---|---|---|---|---|
| **display** | SF Rounded | 40 | `.bold` | −0.9 | −4 (≈1.06 lh) | `.largeTitle` |
| **displaySm** | SF Rounded | 30 | `.bold` | −0.7 | −2 | `.title` |
| **title** | SF Pro | 22 | `.semibold` | −0.4 | 0 | `.title2` |
| **titleLg** | SF Pro | 28 | `.semibold` | −0.5 | 0 | `.title` |
| **heading** | SF Pro | 17 | `.semibold` | −0.41 | 0 | `.headline` |
| **body** | SF Pro | 17 | `.regular` | −0.41 | 7 (≈24 lh) | `.body` |
| **prose** | **New York** | 19 | `.regular` | −0.2 | 10 (≈29 lh) | `.body` |
| **proseQuote** | **New York** italic | 22 | `.medium` | −0.3 | 8 | `.title3` |
| **label** | SF Rounded | 15 | `.semibold` | −0.2 | 0 | `.subheadline` |
| **eyebrow** | SF Pro | 12 | `.semibold` | **+0.8**, uppercase | 0 | `.caption` |
| **caption** | SF Pro | 13 | `.medium` | 0 | 0 | `.footnote` |
| **numeric** | SF Rounded, `monospacedDigit` | 32 | `.bold` | −0.5 | 0 | `.title` |
| **numericSm** | SF Rounded, `monospacedDigit` | 17 | `.semibold` | −0.2 | 0 | `.headline` |
| **native** | SF Pro (system fallback picks the script font) | 28 | `.regular` | 0 | 6 | `.title` — **never clamped** |

Two rules that carry most of the "2026, not stock" difference:

1. **Negative tracking above 24pt.** Apple's large Dynamic Type styles ship with *positive* tracking
   (Large Title +0.37). Overriding to negative is most of what separates a designed app from a
   default one.
2. **Positive tracking on small uppercase semibold** (`eyebrow`, +0.8). Cheapest premium signal in
   the system.

### 3.1 Swift

```swift
extension Font {
    static var cuDisplay:   Font { .system(size: 40, weight: .bold,     design: .rounded) }
    static var cuDisplaySm: Font { .system(size: 30, weight: .bold,     design: .rounded) }
    static var cuTitleLg:   Font { .system(size: 28, weight: .semibold) }
    static var cuTitle:     Font { .system(size: 22, weight: .semibold) }
    static var cuHeading:   Font { .system(size: 17, weight: .semibold) }
    static var cuBody:      Font { .system(size: 17, weight: .regular) }
    static var cuLabel:     Font { .system(size: 15, weight: .semibold, design: .rounded) }
    static var cuEyebrow:   Font { .system(size: 12, weight: .semibold) }
    static var cuCaption:   Font { .system(size: 13, weight: .medium) }
    static var cuNumeric:   Font { .system(size: 32, weight: .bold, design: .rounded).monospacedDigit() }
    static var cuNumericSm: Font { .system(size: 17, weight: .semibold, design: .rounded).monospacedDigit() }
    static var cuNative:    Font { .system(size: 28, weight: .regular) }
    static func cuProse(_ size: CGFloat = 19) -> Font {
        .system(size: size, design: .serif)          // resolves to New York
    }
}

// Applied as one modifier so tracking/leading never get forgotten:
extension View {
    func cuType(_ style: CUTextStyle) -> some View { modifier(CUTypeModifier(style)) }
}
```

`CUTypeModifier` applies `.font`, `.tracking`, `.lineSpacing`, `.textCase` and
`.dynamicTypeSize(...DynamicTypeSize.accessibility5)` in one place. **Only `display`, `numeric` and
decorative labels may be clamped** (to `.accessibility3`). Body, prose and native are never clamped.

`.contentTransition(.numericText(value:))` is mandatory on every `numeric` label that animates.
`.monospacedDigit()` is mandatory on every counter — without it numbers jitter as they tick.

---

## 4. Motion spec

Nine named curves. Nothing outside this list.

```swift
extension Animation {
    /// DEFAULT. ~80% of state changes.
    static let cuUI       = Animation.spring(response: 0.38, dampingFraction: 0.86)
    /// Button / tap feedback — must beat the finger up.
    static let cuPress    = Animation.spring(response: 0.24, dampingFraction: 0.72)
    /// Card → detail, zoom transitions, matched geometry.
    static let cuHero     = Animation.spring(response: 0.46, dampingFraction: 0.88)
    /// Sheets, drawers, anything >40% of screen area. Zero bounce — big things don't bounce.
    static let cuSurface  = Animation.spring(response: 0.50, dampingFraction: 1.00)
    /// Toast / banner entrance.
    static let cuToastIn  = Animation.spring(response: 0.35, dampingFraction: 0.80)
    static let cuToastOut = Animation.easeIn(duration: 0.18)
    /// REWARD ONLY. Budget: ~3 uses per session.
    static let cuCelebrate = Animation.spring(duration: 0.60, bounce: 0.35)
    /// Gesture tracking (card drag, swipe).
    static let cuTrack    = Animation.interactiveSpring(response: 0.15, dampingFraction: 0.86,
                                                        blendDuration: 0.25)
    /// Bounded 0…1 values. Springs overshoot; progress bars must not.
    static let cuProgress = Animation.easeOut(duration: 0.35)
}
```

### 4.1 Curve → use case map

| Curve | Use for |
|---|---|
| `cuUI` | chip selection, disclosure, list insert/remove, filter change, tab content swap, module row expand |
| `cuPress` | every `ButtonStyle` press scale, quiz option select, card tap-down |
| `cuHero` | country card → country detail (`.zoom` nav transition), flag scale into header, module card → lesson player |
| `cuSurface` | sheets, full-screen covers, the quiz result sheet, the country switcher |
| `cuToastIn` / `cuToastOut` | XP toast, badge toast, "saved" confirmation |
| `cuCelebrate` | correct answer checkmark pop, ring segment fill on module complete, XP number count-up, badge unlock |
| `cuTrack` | lesson card horizontal paging while the finger is down |
| `cuProgress` | XP bar fill, progress ring sweep, mastery ring segments, quiz segmented bar |

### 4.2 Hard motion rules

- **Bounce is a currency. Spend it about three times per session.** `cuCelebrate` fires on: a
  correct answer, a module ring segment completing, a country stamp. Everything else is `cuUI`.
- **Press scale is `0.96`.** Not 0.90 — that reads rubbery. Paired with `.sensoryFeedback(.impact(weight: .light), trigger:)`.
- **Stagger: 45ms per item, capped at 6 items, total < 350ms.** Beyond that it's a loading screen.
- **No per-row entrance animation on scroll.** The Explore list is 200 rows; animating rows on
  appear makes scrolling feel broken.
- **Tab switching: crossfade 0.15s or nothing.** Never slide, never spring.
- **No fade-in on prose the user is about to read.** Ever.
- **No animation on anything that fires >10× per session.**
- **Nothing oscillates near 0.2 Hz** (one cycle / 5s) — Apple flags this as a vestibular trigger.
- **No timed multipliers, no countdown timers.** Etiquette recall under a clock trains panic.

### 4.3 The one hero moment

The **passport stamp press** is the app's single production number. Reserve it for reaching
**Stamped** and **Sealed** only — never for a correct answer.

Sequence (`keyframeAnimator`, total 720ms):

| t (ms) | Track | From → To | Curve |
|---|---|---|---|
| 0–180 | `stampScale` | 2.6 → 1.0 | `SpringKeyframe(1.0, duration: 0.18, spring: .snappy)` |
| 0–180 | `stampRotation` | −14° → seeded ±8° | `CubicKeyframe` |
| 0–180 | `stampOpacity` | 0 → 1 | `LinearKeyframe` |
| 180 | — | **`.impact(.heavy)` haptic**, page recoil `pageY` 0 → 6 → 0 over 140ms | `SpringKeyframe` |
| 180–360 | `inkBleed` (blur radius on a duplicate layer) | 0 → 7 → 3 | `CubicKeyframe` |
| 360–560 | `dateOpacity` + `dateY` | 0 → 1, +8 → 0 | `SpringKeyframe .bouncy` |
| 560–720 | shadow `e3 → e1` | settle | `cuUI` |

Confetti fires **once per country stamp and nowhere else in the app.** Capped at 200 lifetime
occurrences. Reduce Motion removes confetti entirely and replaces the stamp with a 220ms crossfade —
the haptic and the sound stay.

### 4.4 Reduce Motion contract

When `\.accessibilityReduceMotion` is true: **keep the duration and the state change; drop
translation, scale, parallax, rotation and 3D.** Replace slides with crossfades. Never make the
animation instant — that reads as a bug.

```swift
@Environment(\.accessibilityReduceMotion) private var reduceMotion

var cardTransition: AnyTransition {
    reduceMotion
      ? .opacity
      : .asymmetric(insertion: .scale(scale: 0.94).combined(with: .opacity), removal: .opacity)
}
```

### 4.5 Haptic budget — the complete list

If you cannot explain in one sentence what a haptic confirms, it does not fire.

| Event | Feedback |
|---|---|
| Lesson card page turn | `.impact(.soft)` |
| Quiz option selected | `.selection` |
| Answer correct | `.notification(.success)` |
| Answer incorrect | `.notification(.warning)` — **never `.error`** |
| Module complete | `.impact(.medium)` |
| Passport stamp / Seal | `.impact(.heavy)`, once |
| Badge unlocked | `.impact(.medium)` |
| Pull-to-refresh–style commit (filter apply) | `.selection` |

Nothing else. All calls route through the existing `Haptics` enum so the Settings toggle mutes them.

### 4.6 Sound

Off by default. Exactly three sounds ship: `correct.caf`, `incorrect.caf`, `stamp.caf`.
`AVAudioSession.Category.ambient` — Cultra **never** ducks a traveller's podcast.

---

## 5. Component library

Every component below is a concrete file under `Cultra/Components/`. Sizes are at Dynamic Type
`.large` (default); everything reflows upward.

---

### 5.1 `CountryCard`

Used on Explore grid, Today's "Country of the Day", trip cards.

**Anatomy (top → bottom):**
1. **Header block, 96pt tall.** `MeshGradient` from the country's clamped derived colours (§8.3),
   blurred `radius: 40`, `opacity(0.55)`; grain overlay at 4%. Flag squircle 56pt, bottom-leading,
   inset 16pt, overhanging the header/body boundary by 16pt.
2. **Body**, padding 16pt (so inner radius = 28 − 16 = 12).
   - Country name — `title`, `text`, 1 line, `.minimumScaleFactor(0.85)`.
   - `tagline` — `caption`, `textSoft`, 2 lines max, truncating tail.
   - Footer row: mastery ring 22pt (§5.9) + `numericSm` percent, spacer, region eyebrow.

**Geometry:** radius `r28`, min height 188pt, elevation `e0` (hairline only) at rest,
`e1` while pressed. Grid: 2 columns, spacing 12pt, gutter 20pt.

**States:**

| State | Treatment |
|---|---|
| default | as above |
| pressed | `scaleEffect(0.96)`, `cuPress`, elevation → `e1` |
| unvisited | mastery ring absent; footer shows `funFacts[0]` truncated to 1 line instead |
| stamped | 20pt `seal.fill` in `gold` at top-trailing of the header, inset 12pt |
| sealed | same, plus a 1pt `gold` hairline replacing the default hairline |
| decaying (< 60% mastery, previously stamped) | mastery ring stroke switches to `warning`; footer prefixes "Faded · " |

**Accessibility:** one element. Label: `"Japan. Harmony first — read the room before you speak. 78 percent ready. Stamped."`
Trait `.isButton`. `.matchedTransitionSource(id: country.id, in: ns)`.

---

### 5.2 `ModuleCard`

The 8 module rows on Country Detail. A **row**, not a tile — 8 tiles in a grid at AX5 is unusable.

**Anatomy (leading → trailing):**
1. Icon container 36×36, radius `r10`, fill = module tint at 12% opacity, symbol 17pt
   `.symbolRenderingMode(.palette)` with `(primary, accent.opacity(0.45))`.
2. VStack: module `title` in `heading`; `subtitle` in `caption`/`textSoft`, 1 line.
3. Severity dots — up to 5 dots 5pt diameter, 3pt gap, coloured by the severity of each rule in
   that module (essential/important/good-to-know colours). Hidden at AX sizes.
4. Mastery: `numericSm` percent + a 3pt-tall, 32pt-wide capsule track (`surface2`) with a
   `primary` fill.
5. `chevron.right` 13pt `textFaint`.

**Geometry:** height 64pt (min), radius `r14`, padding 12pt leading / 16pt trailing, fill `surface1`,
hairline. In a `LazyVStack` with 8pt spacing.

**States:** default · pressed (`surface3` fill, no scale — rows don't scale) · complete (checkmark
`circle.fill` in `success` replaces the percent) · locked — **does not exist. Modules are never locked.**

At `dynamicTypeSize.isAccessibilitySize`: icon and chevron stay, severity dots and the mini bar drop,
the percent moves to its own line under the subtitle.

---

### 5.3 `RuleCard`

The core learning surface. One rule, one card, inside the paged lesson player.

**Anatomy (top → bottom):**
1. **Severity chip** (§5.7 `Chip`, `.severity` variant) — icon + WORD. Never colour alone.
2. **Title** — `titleLg` (28/semibold/−0.5), `text`, ≤48 chars so it never exceeds 2 lines.
   Spacing below: 12pt.
3. **Body** — `prose` (New York 19, leading 29). This is the one place New York earns its keep.
   **Never truncates. Scrolls vertically inside the page if Dynamic Type overflows.** The truncated
   half is the half that gets someone in trouble.
4. **Do / Don't pair** — inside a `ViewThatFits`: side-by-side `HStack` at standard sizes, stacked
   `VStack` at AX. Each is a 12pt-radius `surface2` block, 12pt padding:
   - DO: `checkmark.circle.fill` in `success`, eyebrow "DO", then `body` text.
   - DON'T: `xmark.circle.fill` in `danger`, eyebrow "DON'T", then `body` text.
5. **Footer row** — `bookmark` toggle button (see `TertiaryButton`), trailing.

**Geometry:** the card fills the page: gutter 20pt, radius `r28`, fill `surface1`, hairline,
elevation `e1`, specular stroke. Vertical padding 24pt.

**States:** default · saved (bookmark filled, `primary`) · read (no visual change on the card itself;
the segmented bar above records it).

**Accessibility:** the card is *not* one element — the title, body and do/don't are separately
navigable. Severity is in the container's `accessibilityLabel` prefix: `"Essential rule."`

---

### 5.4 `QuizOptionRow`

**Anatomy:** leading letter badge (A/B/C/D) 24pt circle, then option text `body`, 2-line max,
then trailing state icon (20pt) which is empty until reveal.

**Geometry:** **minimum height 56pt**, full width minus gutter, radius `r14`, padding 16pt.
Stacked with 10pt spacing in the bottom 40% of the screen — thumbs handle 80–90% of interaction and
the answers must live in the thumb zone, not the question.

**States:**

| State | Fill | Stroke | Letter badge | Icon |
|---|---|---|---|---|
| idle | `surface1` | hairline 0.75 | `surface2` fill, `textSoft` | — |
| selected (pre-check) | `primaryTint` | `primary` 2pt inset 1 | `primary` fill, `onBrand` | — |
| correct (revealed) | `successTint` | `success` 2pt | `success` fill, white | `checkmark.circle.fill` |
| incorrect (revealed, user's pick) | `warningTint` | `warningFill` 2pt | `warningFill` fill, `#14112A` | `arrow.uturn.left.circle.fill` |
| correct-but-not-picked (revealed) | `successTint` | `success` 2pt, dashed 4/3 | `success` fill | `checkmark.circle.fill` |
| disabled (post-reveal, unrelated) | `surface1` @ 55% | hairline | — | — |

**On reveal the correct option is ALWAYS highlighted, simultaneously with the user's wrong one.**
Never leave someone knowing only that they were wrong.

**Accessibility:** `.accessibilityAddTraits(.isSelected)` when selected. Label includes the letter
and the state word: `"B. Take it with both hands and read it. Selected."`

At `isAccessibilitySize`, options stay a single column (they already are) and the letter badge moves
inline before the text rather than in a fixed leading column.

---

### 5.5 Buttons

All three use a shared 0.96 press scale on `cuPress` and `.sensoryFeedback(.impact(weight: .light), trigger: isPressed)`.

#### `PrimaryButton`
The one filled action per screen. There is never more than one.

| Size | Height | H-padding | Font | Radius |
|---|---|---|---|---|
| `.large` (default, bottom-anchored CTAs) | 54 | 24 | `label` 17pt semibold rounded | `pill` |
| `.medium` (inline) | 44 | 20 | `label` 15pt | `pill` |

Fill `primary`, text `onBrand`. Disabled: fill `surface4`, text `textFaint`, no press animation.
On iOS 26 the bottom-anchored `.large` variant renders as `.buttonStyle(.glassProminent)` with
`.tint(CU.C.primary)`; pre-26 it renders as the solid fill above. Both are wired through
`Surfaces.primaryActionStyle()` (§10.4) — the call site never branches.

#### `SecondaryButton`
Same geometry. Fill `primaryTint`, text `primary`, hairline `primary` at 24% opacity.
On iOS 26 it may use `.buttonStyle(.glass)` **only when floating over content** (e.g. the "Continue
lesson" pill over the country hero). In a normal content stack it stays the solid tint version —
glass in the content layer is forbidden.

#### `TertiaryButton`
Text-only. `label` 15pt in `primary`, 44×44 minimum hit target, no fill, no stroke.
Pressed: `opacity(0.6)`, no scale. Used for "Skip", "Not now", bookmark, "Search all 200 countries".

**Destructive** variant of Tertiary only: text `danger`. There is no filled destructive button in
Cultra — the app deletes nothing except via Settings → Reset, which is a confirmation dialog.

---

### 5.6 `Chip`

Four variants. All: height 30pt (compact 26pt), radius `pill`, h-padding 12pt (compact 10pt),
`caption` 13/medium, optional leading symbol 12pt.

| Variant | Idle | Selected |
|---|---|---|
| `.filter` (region, difficulty) | `surface2` fill, `textSoft` | `primaryTint` fill, `primary` text, `primary` 1pt stroke |
| `.severity` | severity tint fill, severity fg text, **icon + WORD always** | n/a |
| `.meta` (region, tier, "Deep") | `surface2` fill, `textFaint` | n/a |
| `.count` (numeric badge on filters) | `surface3` fill, `text`, `numericSm` 13pt monospaced | `primary` fill, `onBrand` |

Chips scroll horizontally in a `ScrollView(.horizontal)` with `.contentMargins(.horizontal, 20, for: .scrollContent)`
and `.scrollIndicators(.hidden)`. Selection animates `cuUI`. Haptic `.selection`.

---

### 5.7 `XPBar`

**Anatomy:** eyebrow "LEVEL 7" leading · `numericSm` "1,180 / 1,400" trailing · below, a
capsule track.

**Geometry:** track height 10pt, radius `pill`, fill `surface2`. Fill layer is a
`LinearGradient([brand500, brand600])` at 160°, radius `pill`, animated with `cuProgress`
(never a spring — bounded values must not overshoot). A 1pt inner hairline on the track.

**States:** normal · gaining (the fill animates and the number uses
`.contentTransition(.numericText(value:))`) · level-up (the fill runs to 100%, holds 200ms, resets
to 0 and continues; the level eyebrow does a `.symbolEffect(.bounce)` on its adjacent chevron).

XP is **never** shown in a persistent HUD. The XPBar appears on Profile and on the Lesson Complete
summary only. A number you stare at all day becomes the goal.

---

### 5.8 `ProgressRing`

Single-value ring. Used for quiz progress and generic percentages.

Sizes: 22 (inline, in `CountryCard`), 44 (list), 88 (Lesson Complete), 132 (Country Detail hero).
Stroke width = `size × 0.11`, rounded line caps. Track = `surface2`. Fill = `primary`, or
`warning` when the value represents decayed mastery below 60%.
Sweep animates `cuProgress`. Centre content is a `numeric`/`numericSm` label with `monospacedDigit`.

### 5.9 `MasteryRing` (8-segment)

The differentiator. One arc per module, so at a glance you see *which* of the eight is weak.

**Anatomy:** a 132pt ring composed of 8 arcs, each spanning 45° minus a 4° gap (so 41° of visible
arc). Each arc has a track at `surface2` and a fill at 0–100% of its own span.
Fill colour is a single-hue ramp on `primary`: `opacity = 0.35 + 0.65 × mastery`. Segment order is
clockwise from 12 o'clock, matching module order.
Centre: the flag squircle at 56pt with its hairline, or — when stamped — the passport stamp glyph.

**States:** each segment independently: empty (track only) · partial · full · **decaying**
(segment < 40%: stroke switches to `warning` at 60% opacity).

**Accessibility:** the ring is `.accessibilityElement(children: .ignore)` with a summarised label —
`"Readiness ring. Japan, 78 percent ready. Weakest: Business, 40 percent."` — and an
`accessibilityValue` of the overall percent. The full per-module breakdown is available as the
module list directly beneath, which is the real navigable content.

**Reduce Motion:** segments fill without the sweep — they cross-fade from track to fill over 300ms.

---

### 5.10 `StreakIndicator` (the weekly ring)

**Not a flame.** Seven dots arranged in a horizontal row, plus a label.

**Anatomy:** row of 7 dots, each 12pt, 8pt gap. A completed day is a filled `accent` dot; today is
an `accent` 2pt ring, unfilled; a future day is a `surface3` dot; a frozen day is a `surface3` dot
with a 10pt `snowflake` symbol in `secondary` centred on it.
Below: `label` — `"6 weeks running"` — and `caption` `textSoft` — `"3 of 5 days this week"`.

**States:** in progress · target met (all target dots filled; the row does one `cuCelebrate` scale
pulse to 1.06 and back, once) · paused/Travel Mode (dots render at 40% opacity, label reads
`"Paused — you're in Japan"`, an `airplane` symbol replaces the count) · repairable
(`"Two sessions in the next 7 days brings your 41-week run back"` — never red, never a countdown).

**Absolute rules:** no red on this component ever. No countdown timer. No accusatory copy.
No badge count on the app icon derived from it.

---

### 5.11 `BadgeTile`

Grid: 3 columns, 12pt spacing. Rendered as a **luggage-tag / suitcase-sticker** — not a trophy.

**Anatomy:** a 100×120 tile, radius `r20`. Top: 44pt symbol,
`.symbolRenderingMode(.palette)` with `(rarity tint, rarity tint @ 0.4)`. Below: title `label`
13pt, 2 lines. Below that: criterion `caption` 11pt `textFaint`, 2 lines.

| State | Treatment |
|---|---|
| earned | fill = rarity tint @ 10%, 1pt rarity stroke, symbol full colour, date under the title |
| locked | fill `surface2`, hairline, symbol `textFaint` at 35% opacity, **criterion always visible in plain text** |
| in progress | locked styling plus a 3pt capsule progress bar across the bottom inset 12pt |
| just unlocked | `cuCelebrate` scale 0.8 → 1.06 → 1.0 plus `.symbolEffect(.bounce)` |

**Unearned badges always show their criterion.** A mystery badge motivates nobody.

Rarity tints: `common #7C8AA5` · `rare #3B9EFF` · `epic #A05CF7` · `legendary` = `gold`.

---

### 5.12 `StatTile`

Grid: 2 columns on Profile, 12pt spacing.

**Anatomy:** eyebrow label top-leading · `numeric` value (32pt rounded bold monospaced) ·
`caption` sublabel · optional 20pt symbol top-trailing in `textFaint`.
**Geometry:** height 104pt, radius `r20`, padding 16pt, fill `surface1`, hairline, no shadow.
Value uses `.contentTransition(.numericText(value:))`.

**Accessibility:** one element, label `"Countries stamped, 37."` — never "37" alone.

---

### 5.13 `PassportStamp`

**Anatomy:** a circular or scalloped ink stamp, 128pt in the passport grid.
- Outer ring: 2.5pt stroke in the region ink colour.
- Inner ring: 1pt stroke, inset 8pt.
- Centre: the country's 3-letter code (`cca3`) in `display` 26pt rounded bold, tracked +1.2,
  uppercase, in the region ink.
- Arc text: country name along the top arc, date along the bottom arc, `eyebrow` 9pt tracked +1.4.
- Texture: the stamp is drawn with a 6% grain mask and a 0.9pt irregular edge so it reads as rubber,
  not vector.

**Region ink palette — 4 inks assigned by region, not 200 bespoke colours.** Flag colours live on
the country page, not the passport grid.

| Region | Ink |
|---|---|
| Africa | oxblood `#8C2B33` |
| Asia | aubergine `#5A2A6B` |
| Europe | navy `#22356F` |
| Americas | deep teal `#1D5E63` |
| Oceania | aubergine `#5A2A6B` (shares Asia's ink; 14 countries doesn't justify a fifth) |

**States:**

| State | Treatment |
|---|---|
| **Unvisited** | ghost outline: the stamp silhouette at 8% `text` opacity, flag greyscale at 20%. Visible from day one — the gaps are the mechanic. |
| **Briefed** (all 8 modules opened) | outline inks in at 35% opacity; a thin dotted arc closes around it |
| **Stamped** | full-colour rubber stamp with date. **Permanent — never removed by decay.** |
| **Sealed** | plus an embossed `gold` foil seal, 40pt, overlapping the stamp's bottom-trailing corner at −18° |

**Rotation:** each stamp is rotated by a seeded random ±8° and may overhang its grid cell by up to
6pt. The seed is `country.id.hashValue` stored once so it never changes between launches. Regularity
kills the metaphor.

---

### 5.14 `SectionHeader`

**Anatomy:** eyebrow (12pt semibold, +0.8 tracking, uppercase, `textFaint`) on the leading side;
optional `TertiaryButton` trailing ("See all"). Below, 12pt of space, then the content.
Padding above: `s32` (or `s40` immediately after a hero). No divider line — spacing does the work.
Hierarchy comes from layout and grouping, not from background decoration.

---

### 5.15 `EmptyStateView`

Wraps `ContentUnavailableView` (iOS 17+) so the four empty-state types are visually distinct.
**A no-results state must never look like a first-use state.**

| Type | Symbol | Title | Description | Action |
|---|---|---|---|---|
| `.firstUse` (Saved) | `bookmark` @ 44pt, `.symbolEffect(.drawOn)` once | "Nothing saved yet" | "Tap the bookmark on any rule to keep it here." | none — show a greyed *sample* card beneath |
| `.cleared` (Review queue) | `checkmark.circle` in `success` | "Nothing to review" | "You've got it all. Come back tomorrow." | none — **never manufacture work** |
| `.noResults` (Search) | `magnifyingglass` | "No match in Japan" | — | `PrimaryButton` "Search all 200 countries" — **never dead-end** |
| `.noTrip` (Today) | `calendar` | "No trip set" | "Add your dates and we'll pace the modules for you." | `TertiaryButton` "Add dates" — inline row, dismissible, never a modal |

Geometry: centred, max width 320pt, symbol 44pt with `.symbolRenderingMode(.hierarchical)` in
`primary`, title `title`, description `body` `textSoft`, 20pt gaps.

---

### 5.16 `Toast`

**Anatomy:** an `HStack` — 20pt symbol · `label` message · optional `numericSm` value.
**Geometry:** height 48pt, radius `pill`, h-padding 20pt, elevation `e1` + specular stroke.
Fill: on iOS 26, `.glassEffect(.regular.tint(tintColor.opacity(0.18)), in: .capsule)`;
pre-26, `surface3` fill with hairline. Routed via `Surfaces.glassPill()`.

**Placement:** anchored to the **bottom safe area, 12pt above the tab bar** — never the top, which
collides with the nav bar and the Dynamic Island. Uses `safeAreaBar(edge: .bottom)` on iOS 26.

**Timing:** in on `cuToastIn`, hold 2.2s, out on `cuToastOut`. Max **one toast on screen**; a new
one replaces the current with a 120ms crossfade. Toasts are never interactive except a single
optional trailing tap target.

**Variants:** `.xp` (symbol `plus.circle.fill`, tint `primary`) · `.badge` (`rosette`, tint gold) ·
`.saved` (`bookmark.fill`, tint `primary`) · `.info` (`info.circle`, tint `textSoft`).

**Accessibility:** `.accessibilityAddTraits(.updatesFrequently)` on the container and
`AccessibilityNotification.Announcement` posted on appear. Toasts never carry information that
exists nowhere else.

---

## 6. Screen inventory

### 6.0 Navigation architecture

**Five tabs.** `TabView` with `Tab(role: .search)` for the fifth.

```
┌────────┬─────────┬────────┬──────────┬────────┐
│ Today  │ Explore │ Brief  │ Passport │ Search │
│ sun.max│  globe  │ list.  │ book.    │ magnify│
│ .fill  │ .europe │ clip   │ closed   │ glass  │
└────────┴─────────┴────────┴──────────┴────────┘
```

Two non-obvious calls, each in one line:

- **Brief is a top-level tab**, even though it's contextual to the active country, because it is the
  "I am standing in the restaurant right now" surface and must be one tap from anywhere including a
  dismissed lesson.
- **Profile is not a tab** — it lives behind the avatar/rank button in Today's nav bar, which frees
  the fifth slot for the system search tab and matches how 2026 apps place identity.

Modifiers on the `TabView`: `.tabBarMinimizeBehavior(.onScrollDown)` and a
`.tabViewBottomAccessory` carrying the **Continue Lesson pill** when a lesson is in progress — both
through the iOS 26 wrappers (§10).

The **active country** is switched via a flag chip in the nav bar of Today and Brief, opening a
compact sheet (recents + search). Presentation detents `[.medium, .large]`.

---

### 6.1 Onboarding — 4 screens, ~35 seconds, zero signup, zero permission prompts

**O1 · Welcome**
Full-bleed `MeshGradient` in brand hues with grain. Centred: wordmark, then `display`
*"Know the rules before you land."*, then `body` `textSoft` *"200 countries. Works offline. No account."*
Bottom: `PrimaryButton` "Get started" (54pt, gutter, 32pt above safe area). No feature tour.
→ pushes O2.

**O2 · Where are you going?**
Nav title "Where are you going?" (`titleLg`). A search field (`surface2`, radius `r14`, 48pt) pinned
under it, then a 3-column grid of 12 `deep` countries as flag squircles (56pt) with names beneath in
`caption`. Typing filters across all 200. Tapping selects and pushes O3. Tertiary "I'm just browsing"
at the bottom skips to Today with no active country.

**O3 · Why?**
"What's the trip?" then a 2×2 grid of 160pt tiles: Holiday · Business · Living there · Just curious.
Each tile: 28pt symbol, `heading` label, `caption` one-liner.
**This must actually do something:** it reorders the 8 modules.
- Holiday → `greetings, beliefsTaboos, dining, publicLife, giftsHospitality, dressAppearance, communication, businessWork`
- Business → `businessWork, beliefsTaboos, greetings, communication, dining, dressAppearance, publicLife, giftsHospitality`
- Living there → `publicLife, beliefsTaboos, greetings, communication, dining, giftsHospitality, dressAppearance, businessWork`
- Curious → schema order
**`beliefsTaboos` is always pinned to position 2** regardless of answer — it is the highest-consequence module.

**O4 · When?**
Three large rows: "In a few days" · "Pick a date" (inline `DatePicker`, `.graphical`) · "Not sure".
Skippable via a Tertiary "Skip". Sets the trip countdown.
→ **Straight into `greetings`, rule card 1, as a full-screen cover.** No tutorial, no coach mark —
the segmented bar and the peeking next card teach the gesture implicitly.

**Deferred, in this order:** notification permission after module 1 completes, in context
(*"Want a nudge the week before you fly?"*) · paywall after the first country's first 3 modules or on
selecting a second country, whichever comes first · account never, unless the user wants sync.

---

### 6.2 Today

The home surface. `NavigationStack` + `ScrollView`, gutter 20pt, `.scrollEdgeEffectStyle(.soft, for: .top)`.

Top → bottom:
1. **Nav bar** — leading: active-country flag chip (28pt flag + name + `chevron.down`), opens the
   switcher sheet. Trailing: rank avatar button → Profile. Large title is the greeting in the
   country's language (`greeting.native`, `native` style) with `greeting.roman` as the subtitle.
2. **Trip strip** (only if a date is set) — a 64pt row, `accentTint` fill, radius `r20`:
   `airplane.departure` symbol, `"Japan in 12 days"` in `heading`, mastery percent trailing.
   This is the goal gradient applied to the user's *real* goal, and it self-destructs after the trip.
3. **Today's 5 — the boarding pass.** The hero card, radius `r28`, 168pt tall, `e1`, specular stroke.
   Left stub separated by a dashed perforation line (1pt, dash 4/4) with two 10pt semicircular
   notches cut from the card edges. Stub carries 5 seat-dots that fill as questions are answered.
   Main panel: eyebrow "TODAY'S 5", `title` "Five questions, ninety seconds", `PrimaryButton` "Start".
   Completed state: the stub tears off (the whole stub translates 8pt and fades over 300ms — Reduce
   Motion: crossfade), and the panel flips to *"Done for today. See you tomorrow."*
   **There is no "keep going" button.** That absence is a deliberate product statement.
4. **Continue** — a `ModuleCard`-shaped row for the next module in the reordered sequence:
   `"Continue: Dining · 3 rules · 2 min"`.
5. **Review** — appears only when the Leitner queue is non-empty: `"5 cards to review"` row.
6. **Country of the Day** — a full-bleed `CountryCard` for a country the user has never opened, with
   one `funFact` in `prose` and `greeting.native` large. This is the discovery engine; with 200
   countries and no path map, something has to introduce country #147.
7. **Faded** — appears only when a previously stamped country drops below 60% mastery:
   *"Japan has faded to 58%. Two minutes to bring it back."* Neutral copy, `warning` ring, **never red**.
8. **Weekly ring** (`StreakIndicator`) — bottom of the scroll, not the top. It is not the headline.

---

### 6.3 Explore (Countries)

200 items. **A list, not a carousel** — beyond ~4 items, direct access beats swiping.

Top → bottom:
1. Nav large title "Explore". Toolbar trailing: a view-mode `Menu` (List / Grid / Map) using
   `DefaultToolbarItem` + `ToolbarSpacer(.fixed)`.
2. **Filter chip rail** — All · Africa · Asia · Europe · Americas · Oceania · Deep · Started ·
   Stamped. Horizontal scroll, `.contentMargins(.horizontal, 20)`.
3. **Popular** — a horizontally paged carousel of the 45 `deep` countries as `CountryCard`s, using
   `containerRelativeFrame(.horizontal, count: 1, span: 1, spacing: 16)` +
   `.scrollTargetBehavior(.viewAligned)` + a `.scrollTransition(.interactive)` that scales
   non-focused cards to 0.88 / opacity 0.4 / blur 4.
4. **All countries** — a `LazyVStack` of 56pt rows grouped A–Z with pinned `SectionHeader`s and an
   A–Z index rail on the trailing edge (18pt wide, `caption` 11pt, `textFaint`). Each row: 32pt
   circular flag · name `heading` · region `caption` `textFaint` · mastery ring 22pt or nothing.
5. **Map mode** — `Map` with 200 annotations from `manifest.latlng`, clustered; tapping opens the
   country detail sheet.

Navigation: row → `CountryDetail` via `NavigationLink`, with
`.matchedTransitionSource(id:in:)` on the row and `.navigationTransition(.zoom(sourceID:in:))` on
the destination (iOS 18+, no guard needed).

**No entrance animation on rows.** 200 rows animating in makes scrolling feel broken.

---

### 6.4 Country Detail

Top → bottom:
1. **Hero, 320pt.** `MeshGradient` from the clamped derived colours + 4% grain, with
   `.backgroundExtensionEffect()` (iOS 26) so it reads as extending under the nav bar. Overlay text
   is layered *after* the modifier so only the gradient extends.
   Centre: the `MasteryRing` (132pt, 8 segments) with the flag squircle at its centre.
   Below: country name `display`, `tagline` `title` in `textSoft`.
2. **Best phrase card** — radius `r20`, `surface1`. `bestPhrase` native script in `native` (28pt,
   never clamped), romanisation `body` `textSoft`, English `caption`. Trailing: a 44pt
   "hand the phone over" button that presents the phrase full-screen at 64pt.
3. **Overview** — `overview` in `prose` (New York 19/29), 20pt gutter.
4. **`SectionHeader` "MODULES"** then the 8 `ModuleCard` rows in the user's reordered sequence.
5. **`SectionHeader` "HOW IT COMPARES"** then the **culture comparison** — a paired/dumbbell dot
   plot, one row per axis, **sorted by gap size descending**, recentred on the user's home country
   (inferred from device locale, overridable in Settings).
   Each row: axis name `caption`, a 1pt `surface3` track, the home dot (`textSoft`, 10pt) and the
   country dot (`primary`, 12pt) joined by a 2pt connector, with a translucent `primary` @ 12%
   overlap band behind both.
   Under the two biggest gaps, one line of plain-language interpretation:
   *"About two steps more formal than home — matters most at first meetings."*
   Tapping a row opens a **scenario**, not a number.
   **No radar chart. No overall "culture distance" or match percentage** — that invites ranking
   countries by foreignness and is the most reputationally dangerous thing in the design space.
6. **`SectionHeader` "QUIZ"** — a single card: quiz length, best score, `PrimaryButton` "Take the quiz".
7. Toolbar: bookmark toggle, share (exports the Before You Fly card).

---

### 6.5 Lesson Player (module)

**Presented as a `.fullScreenCover`, not a pushed stack.** Horizontal swipe near the iOS left edge
collides with the interactive-pop back gesture; a modal removes the conflict entirely. Do not try to
solve this with padding.

Top → bottom:
1. **Header, 44pt.** Leading: a segmented progress bar — one segment per rule (3 or 5), each 4pt
   tall, radius `pill`, 4pt gap, `surface3` track / `primary` fill. Centre: literal `"2 of 5"` in
   `caption` — text survives VoiceOver and AX sizes; dots don't. Trailing: `xmark` 28pt circle.
2. **Paged `TabView(.page(indexDisplayMode: .never))`** of `RuleCard`s, gutter 20pt, with the next
   card peeking **8pt** at the trailing edge as a swipe affordance. Three signifiers layered —
   segmented bar, literal count, peeking sliver — because dots alone are a known-weak signifier.
3. **Bottom bar** — `PrimaryButton` on the last card reads "Take the quiz →"; on earlier cards it
   reads "Next" and advances the pager (so the gesture is optional, never required).

Page turn: `cuTrack` while dragging, `cuUI` on settle, `.impact(.soft)` haptic on commit.
The next card's flag and the next quiz question are preloaded while the current card is on screen —
the loop never renders a placeholder.

**Accessibility:** the pager gets `.accessibilityElement(children: .contain)`, `.isAdjustable`, an
`accessibilityScrollAction`, and posts `.pageScrolled` with `"Rule 2 of 5"` on every change.

---

### 6.6 Quiz

**Immediate feedback, two-step commit, bottom-anchored, no fail state.**

Layout, top → bottom:
1. Header identical to the lesson player, segments = question count (10 or 16), plus a small
   `combo` chip in the trailing corner when combo ≥ 3.
2. **Question**, upper 45%: scenario stem in `title` (22pt), centred vertically, gutter 20pt,
   max 4 lines. If the question is category-tagged, a `.meta` chip above it.
3. **Options**, bottom 40%: 4 `QuizOptionRow`s, 10pt spacing.
4. **Bottom bar, fixed 54pt + 16pt insets:** `PrimaryButton` "Check" — **disabled until an option is
   selected**. Tap selects (haptic `.selection`); it does not submit. That one extra tap kills
   mis-tap scoring and the moment of commitment strengthens the memory trace.

**Reveal:** a bottom sheet slides up on `cuSurface` (`.presentationDetents([.height(280)])`,
`.presentationDragIndicator(.hidden)`, `.interactiveDismissDisabled()`).
Contents: state icon + word ("Nice." / "Actually…") · the `explain` text in `prose` ·
`PrimaryButton` "Continue" **rendered at exactly the same coordinates the Check button occupied.**
The thumb never moves across the whole quiz.

- Correct: `successTint` sheet, `checkmark.circle.fill` with `.symbolEffect(.bounce)`, `.success` haptic.
- Incorrect: `warningTint` sheet, `arrow.uturn.left.circle.fill`, `.warning` haptic, **amber not red**,
  and the correct option is highlighted in the list behind the sheet simultaneously.

**No hearts, no lives, no lose state.** A wrong answer is **requeued** to the back of the current
quiz queue and asked again before the module can complete. The loop terminates when everything is
right, so every session ends in success — but only after the correction has landed.

**VoiceOver:** on sheet appear, move focus with `.accessibilityFocused` so the verdict *and* the
explanation are read immediately. Do not make a screen-reader user hunt for the explanation.

---

### 6.7 Quiz Results (Lesson / Country Complete)

Four elements. Nothing more.

1. **The ring.** The module's segment on the 8-segment `MasteryRing` animates from its old value to
   its new one on `cuCelebrate`. For a whole-country completion this is the **passport stamp
   sequence** (§4.3) instead, with confetti.
2. **Score, stated honestly and softly:** `"8 of 10 first time"` in `numeric`. Never a percentage
   grade. Never a letter. Never red.
3. **The one rule they got wrong, restated as a full `RuleCard`.** The takeaway is the payload, not
   the score. If they got everything right, this slot shows a `funFact` instead.
4. **A single primary CTA:** `"Next: Dining →"`. Continuous forward motion; make stopping the
   deliberate act. Secondary, tertiary-styled: "Back to Japan".

Below the fold, quiet: an `XPBar` showing the session's XP with a count-up
(`.contentTransition(.numericText)`), and any badges unlocked as `BadgeTile`s.

---

### 6.8 Passport

The spine of the app.

1. **Header** — off-white paper (`#FAF9FE` light / `#13111D` dark) with a 3% guilloché line-work
   overlay and a page-edge inner shadow on the leading edge.
   `numeric` `"37 / 200"` with a thin horizontal rule filling beneath it.
   Below: five region pips as `.count` chips — `Africa 4/54 · Asia 9/50 · Europe 18/46 · Americas 5/36 · Oceania 1/14`.
2. **Segmented control** — Stamps · Sets · Badges. `surface2` track, `primary` selection.
3. **Filter chip rail** — All · Region · Sealed · **Decaying** · My trips.
4. **Stamps grid** — 2 columns, cell 168pt, spacing 8pt (stamps may overhang). Each cell renders a
   `PassportStamp` in one of the four states, seeded-rotated.
   Long-press a ghost stamp → a peek card with the country's `tagline` and `bestPhrase`. Curiosity
   is the hook; make it cheap to satisfy.
5. **Sets tab** — Collection Sets as passport *pages*: Nordics · ASEAN · Gulf States · Sahel Circuit ·
   Southern Cone · Balkans · East Africa · Pacific Island Nations · Central Asia · The Silk Road ·
   Island Nations · Monarchies. Each shows its member stamps in a mini grid with `n/m` complete.
6. **Badges tab** — the `BadgeTile` grid (§6.9).
7. Toolbar: share → renders the passport page as a typeset image.

**Empty state (first use):** render all 200 ghost stamps immediately. The gaps *are* the mechanic —
this is endowed progress plus the Zeigarnik effect, and it is why the passport must never start blank.

---

### 6.9 Badges / Achievements

Inside Passport's third segment. 3-column `BadgeTile` grid, grouped by `SectionHeader`s:
**Earned** · **Close** (progress ≥ 50%) · **Thematic** · **Sets** · **Rare**.
Every locked tile shows its criterion in plain text. Tapping opens a sheet with the criterion,
current progress, and — for thematic badges — a direct link to the countries that would advance it.

---

### 6.10 Profile / Stats

Reached from Today's nav-bar avatar. `NavigationStack`.

1. **The passport data page** — a 220pt card styled as the inside cover of a passport: photo area
   (rank insignia symbol, 72pt, in `gold`), `"CLASS: NAVIGATOR"` in `eyebrow` +1.4 tracking,
   member-since date, countries count, and a machine-readable strip along the bottom rendered as
   `eyebrow` 10pt monospaced chevrons. Rank changes get a full-screen ceremony (page turn + letterpress);
   ranks change rarely, so they can be loud.
2. **`XPBar`** with level and rank title.
3. **`StatTile` grid**, 2 columns: Countries stamped · Countries sealed · Regions covered ·
   First-time accuracy · Weeks running · Longest run (a *record*, not a live liability) ·
   Rules learned · Badges earned.
4. **Weekly chart** — a 7-bar `Chart` of XP per day, `primary` bars, `surface2` track, no axis
   decoration beyond day initials.
5. Rows: Saved · Review queue · Trips · Settings.

---

### 6.11 Brief (reference tab)

Scoped to the active country. **Never gated behind lesson progress.** Entirely offline.

1. Nav bar: flag chip switcher (same as Today).
2. **Pinned block** — `greeting.native` at 34pt and `bestPhrase` at 28pt, both tappable to enlarge
   full-screen for handing the phone over.
3. **Before You Fly** — the flagship. A card that opens a screen containing `etiquetteChecklist`
   (6–8 tickable rows), `taboos`, and `tipping.summary`. **One screen, no scroll at default text
   size, screenshot-able**, with a share button that exports it as a typeset image. This is the
   acquisition surface and it is free for all 200 countries.
4. **Phrasebook** — `phrases` grouped by context; native script at 28pt, romanisation beneath in
   `body`, English in `caption`. Big rows, 72pt.
5. **Tipping** — the five `tipping` fields as one glanceable card. The single most-searched travel
   question deserves a dedicated destination.
6. **Taboos & Gestures** — `gestures` with `warning: true` visually separated (severity `essential`
   chip) and sorted first.
7. **Discover / Shuffle** entry — a vertical `funFacts` feed across all 200 countries, deliberately
   outside the learning path. This is the "I'm bored on the plane" mode.

---

### 6.12 Search

`Tab(role: .search)` — the system pulls it to the trailing end automatically (iOS 18+, no guard).

Indexes `rule.title`, `rule.body`, `phrases`, `taboos`, `gestures`, country names across all 200
countries. Default scope = **active country**, with a persistent "All 200" toggle in the scope bar.
Recents above the fold. Results grouped by country with a `SectionHeader` each; every result
deep-links to the underlying card, **and reading it via search still marks it as seen.**
Zero results → `EmptyStateView(.noResults)` with a live "Search all 200 countries" button.
On stack-based sub-screens use `.searchToolbarBehavior(.minimize)` (iOS 26, wrapped).

---

### 6.13 Settings

A `Form` with `.listStyle(.insetGrouped)`.

- **Learning** — home country (for the comparison), module order, daily target (3/5/7 days),
  Travel Mode date ranges.
- **Accessibility & Sound** — text size preview row, Reduce Motion override, sound toggle
  (default **off**), haptics toggle, "always show culture comparison as bars" toggle.
- **Notifications** — trip-proximity nudges only. Explicit copy: *"We only notify you about a trip
  you've told us about. We will never send you a guilt notification."*
- **Data** — export progress, reset everything (destructive confirmation dialog).
- **About** — content last-reviewed dates, sources, the epistemics statement (see §1.5), a
  "this isn't right where I live" correction route per country.

---

## 7. Gamification system

**The one-line model:** a collection game with an honest memory model underneath it.
Pokédex spine, Oura-style scoring, Duolingo's freeze generosity without its flame, Headspace's tone,
and none of its hearts, leagues, gems or guilt.

**The structural fact everything follows from:** Cultra's content is finite and completable, and
usage is trip-shaped (intense for two weeks before Vietnam, dormant for four months). Duolingo's
playbook is mis-specified for this. Collection is the spine; retention over time is the score.

### 7.1 XP — user-facing name: **Miles**

Demoted, capped, and **structurally unfarmable**.

| Action | Miles |
|---|---|
| Rule card read, first time | **4** |
| Module completed (all rules read) | **20** |
| Quiz question correct, first attempt | **8** |
| Quiz question correct after requeue | **2** |
| Due review answered correctly (Leitner) | **8** |
| Perfect quiz, first pass | **+40** bonus |
| Today's 5 completed | **30** |
| Weekly ring target met | **60** |
| Country **Stamped** | **120** |
| Country **Sealed** | **250** |
| Phrase marked learned | **3** |
| **Any repeat of content already at ≥80% mastery** | **0** |

That last row is the whole anti-farming design. Rather than policing grinding, the exploit is
removed: repeating mastered content pays nothing. Duolingo has never closed this hole; Cultra closes
it structurally.

**Combo multiplier** (applies to the question's Miles only; no timer, ever):

| Correct in a row | Multiplier |
|---|---|
| 1–2 | ×1.00 |
| 3–4 | ×1.15 |
| 5–7 | ×1.30 |
| 8+ | ×1.50 (hard cap) |

Breaking a combo is **silent** — the chip fades, nothing shatters, nothing turns red. The `explain`
text appears instead; a wrong answer is the highest-value teaching moment in the app and must not
compete with a failure animation.

Miles are shown on the **session summary and Profile only**. Never a persistent HUD.

### 7.2 Levels

`cumulativeXP(level n) = 25 × (n − 1) × n`. Cap at level 60.

| Level | Cumulative Miles | Level | Cumulative Miles |
|---|---|---|---|
| 1 | 0 | 12 | 3,300 |
| 2 | 50 | 15 | 5,250 |
| 3 | 150 | 20 | 9,500 |
| 4 | 300 | 25 | 15,000 |
| 5 | 500 | 30 | 21,750 |
| 7 | 1,050 | 40 | 39,000 |
| 10 | 2,250 | 50 | 61,250 |
| | | 60 | 88,500 |

Level is **secondary** — a lightweight session-feedback ladder on Profile. Identity comes from rank.

### 7.3 Traveller Rank — the identity ladder

Driven by **countries stamped + region breadth**, never by Miles. Breadth requirements stop a user
Europe-farming to Ambassador and enforce the mission.

| Rank | Requirement | Insignia symbol |
|---|---|---|
| Tourist | 1 stamp | `figure.walk` |
| Sightseer | 3 | `binoculars.fill` |
| Traveller | 8, ≥2 regions | `suitcase.fill` |
| Voyager | 20, ≥3 regions | `airplane` |
| Navigator | 40, ≥4 regions | `location.north.circle.fill` |
| Envoy | 70, all 5 regions | `globe.europe.africa.fill` |
| Consul | 110 | `building.columns.fill` |
| Diplomat | 160 | `person.crop.circle.badge.checkmark` |
| Ambassador | 200 stamped | `crown.fill` |
| **Ambassador, Gold Seal** | **200 sealed** | `crown.fill` in `gold` |

Rank insignia is also the only **cosmetic unlock currency**: passport cover materials, foil colours,
endpaper patterns. Cosmetics are the only correct place for unlocks.

### 7.4 Country states — four, strictly ordered

| State | Requirement |
|---|---|
| **Unvisited** | — |
| **Briefed** | all 8 modules opened |
| **Stamped** | 8 modules read **and** quiz ≥ **70%** (7/10 core, 12/16 deep) |
| **Sealed** | quiz ≥ **90%** **and** all 8 modules ≥ 80 mastery **and** a passed recall check ≥ **14 days** after Stamped |

**Sealed is the important one.** The delayed recall check makes it un-crammable, and it is the only
tier that certifies what the app actually promises. It should be genuinely hard and genuinely rare.

**Non-negotiable guardrail:** decay never removes a stamp or a seal.
Stamp = *"I learned this"* (permanent, identity). Ring = *"I'd remember this today"* (current,
readiness). Conflating them is how you build a guilt machine.

### 7.5 Mastery formula

Each of the 8 modules per country stores `strength` (a review interval, in days) and `lastReviewed`.

```
recall   = exp( -daysSince(lastReviewed) / strength )
mastery% = round(100 × recall)
countryMastery = mean(module masteries)          // all 8
```

Strength ladder on each **successful** review: **10 → 20 → 45 → 90 → 180** days, capped at 180.
A **failed** recall drops it exactly one rung, **never to zero**.
New module, first completion: `strength = 10`.

Derived thresholds:
- Country mastery **< 60%** → the "Faded" refresh prompt appears on Today. Neutral copy, never red,
  never an app-icon badge.
- Module mastery **< 40%** → that ring segment strokes in `warning`.
- Module mastery **≥ 80%** → Miles for that module's content go to zero.

```swift
struct ModuleMemory: Codable {
    var strength: Double = 10          // days
    var lastReviewed: Date
    func mastery(at now: Date = .now) -> Double {
        let days = max(0, now.timeIntervalSince(lastReviewed) / 86_400)
        return min(1, exp(-days / max(1, strength)))
    }
    mutating func review(passed: Bool, at now: Date = .now) {
        let ladder: [Double] = [10, 20, 45, 90, 180]
        let i = ladder.firstIndex(where: { $0 >= strength }) ?? 0
        strength = passed ? ladder[min(i + 1, ladder.count - 1)] : ladder[max(i - 1, 0)]
        lastReviewed = now
    }
}
```

### 7.6 Leitner review queue

Missed quiz questions enter a **3-box** queue: box 1 → +1 day, box 2 → +3 days, box 3 → +7 days.
A correct answer promotes a box; a miss demotes to box 1. **Capped at 5 cards surfaced per day** on
Today. Do not build a full Anki scheduler — the trip horizon is two weeks, not two years.

### 7.7 Today's 5 — the daily challenge

Five questions, about 90 seconds. Composition is deliberate:

- **3 × spaced repetition** — drawn from the modules whose modelled recall has decayed furthest
  across countries the user has already stamped. This is what makes decay *actionable* rather than
  discouraging.
- **1 × Country of the Day** — one question from a country the user has never opened. The discovery
  engine.
- **1 × next trip**, if a trip is set; otherwise a second discovery question.

Reward: 30 Miles, the seat-dots fill, the stub tears off, and the card reads *"Done for today."*
**No "keep going" button.** If the user wants more they navigate to a country themselves.

### 7.8 Streak — included, heavily de-fanged

*(The two research briefs disagreed here. Verdict: include it, in weekly form. The retention effect
is too large to discard — 17.2 vs 11.6 average days with freeze protection — but Duolingo's daily
all-or-nothing framing is genuinely mis-specified for trip-shaped usage. The weekly ring plus Travel
Mode keeps the mechanic and removes the mis-specification.)*

- **Primary display is a weekly ring, not a flame.** Seven dots; the user picks a target of
  **3, 5 or 7 days**. Hitting the target completes the week. **Weeks completed** is the headline
  number: *"6 weeks running."* A weekly frame absorbs the ordinary chaos of life that a daily frame
  punishes.
- **The floor is trivial:** any single question counts as a day. The aspiration (a full module) is
  displayed separately. Never let the aspirational goal and the habit-preserving floor be the same
  number.
- **2 free freezes per calendar month**, auto-applied, **never purchasable at any price.** This is
  the ethical line and it should be stated in the App Store description.
- **Travel Mode:** the user sets date ranges and the streak pauses. Surface it proactively when a
  trip is added. A travel app that penalises you for travelling is broken.
- **Repair by doing:** a broken run is restored within 7 days by completing 2 sessions. Effort,
  never money.
- **Longest run is a record, not a live liability** — displayed on Profile as a personal best, so
  the number keeps its meaning after a break.

Copy rules (CI-linted): no second-person accusation · no red on any streak surface, ever · no
countdown timer · post-break message is exactly one forward-facing sentence
(*"New week. Your 41-week best is still yours."*) · no mascot expressing disappointment.

### 7.9 Badges — 40, curated hard

Difficulty correlates strongly with retention (74% for the hardest tier vs 32% for the easiest), so
the set is weighted toward hard and thematic. Every badge is diegetic — it reads like something a
seasoned traveller would say. **Locked badges always display their criterion.**

**Thematic — exploit the 8-module structure (the strongest category)**

| # | Badge | Criterion | Rarity |
|---|---|---|---|
| 1 | Shoes Off | `giftsHospitality` ≥ 80 mastery in 12 countries | epic |
| 2 | Table Manners | `dining` mastered in 15 countries | epic |
| 3 | Mind Your Hands | `beliefsTaboos` mastered in 20 countries | legendary |
| 4 | Reading the Room | `communication` mastered in 15 countries | epic |
| 5 | Dressed for It | `dressAppearance` mastered in 10 countries with strict religious dress norms | epic |
| 6 | The Business End | `businessWork` mastered in 10 countries | rare |
| 7 | First Impressions | `greetings` mastered in 20 countries | epic |
| 8 | Getting Around | `publicLife` mastered in 15 countries | rare |

**Collection Sets — each earns a passport page, not points**

| # | Badge | Criterion | Rarity |
|---|---|---|---|
| 9 | The Nordics | all 5 stamped | rare |
| 10 | ASEAN | all 10 stamped | epic |
| 11 | Gulf States | all 6 stamped | rare |
| 12 | Sahel Circuit | all 6 stamped | epic |
| 13 | Southern Cone | all 4 stamped | rare |
| 14 | The Balkans | all 9 stamped | epic |
| 15 | East Africa | all 7 stamped | epic |
| 16 | Pacific Island Nations | all 11 stamped | legendary |
| 17 | Central Asia | all 5 stamped | rare |
| 18 | The Silk Road | 8 curated countries stamped | epic |
| 19 | Island Nations | 20 island countries stamped | epic |
| 20 | Monarchies | 12 curated countries stamped | rare |
| 21 | The Ones Nobody Studies | the 10 least-opened countries, stamped | legendary |

**Breadth & rank**

| # | Badge | Criterion | Rarity |
|---|---|---|---|
| 22 | Two Regions | stamps in 2 regions | common |
| 23 | Four Regions | stamps in 4 regions | rare |
| 24 | All Five Regions | stamps in all 5 | epic |
| 25 | Ten Stamps | 10 stamped | common |
| 26 | Fifty Stamps | 50 stamped | epic |
| 27 | Century | 100 stamped | legendary |
| 28 | The Whole Book | 200 stamped | legendary |

**Depth & memory (the ones that certify the app worked)**

| # | Badge | Criterion | Rarity |
|---|---|---|---|
| 29 | First Seal | 1 country Sealed | rare |
| 30 | Gold Seal ×10 | 10 countries Sealed | legendary |
| 31 | The Long Memory | 10 countries still ≥ 80% mastery six months after stamping | legendary |
| 32 | Nothing Faded | zero stamped countries below 60% for 30 consecutive days | epic |
| 33 | Deep Cut | all 8 modules ≥ 90 mastery in one `deep` country | epic |
| 34 | Straight Through | a 16-question `deep` quiz at 100% first pass | epic |

**Practice**

| # | Badge | Criterion | Rarity |
|---|---|---|---|
| 35 | Twelve Weeks | 12 weekly rings completed | rare |
| 36 | Fifty Weeks | 50 weekly rings completed | legendary |
| 37 | Hundred Briefs | 100 Today's 5 completed | epic |
| 38 | The Repair | recovered a broken run by doing the work | rare |
| 39 | Packed | exported a Before You Fly card for 10 countries | common |
| 40 | Ahead of the Plane | reached ≥ 80% mastery on a trip country before its departure date | rare |

**Explicitly not shipped:** "Opened the app", "First lesson", "Followed 3 friends", or anything for
a social action. That entire class is participation noise and drags the average badge value down.

### 7.10 Rejected dark patterns — do not build these

| Rejected | Why |
|---|---|
| **Hearts / lives / energy** | A paywall mid-lesson on "which laws will get you arrested" is not a monetisation experiment, it's a safety failure. Also a public reputational liability post-2025. |
| **Leagues / global or friend leaderboards** | Punish the user who is actually travelling; drive XP farming; ranking people on cultural respect is tonally indefensible. |
| **Locked or unlockable countries** | Gating safety content behind progress is a real-world harm. Cosmetics may be unlocked; knowledge may not. |
| **Gems / spend-to-progress currency** | Subscription by feature is fine. A currency you spend to keep learning is not. |
| **Purchasable streak freezes** | The moment protection costs money you have monetised anxiety you deliberately manufactured. |
| **Countdown-timer FOMO events** | Real calendar events (Ramadan, Lunar New Year, Diwali, Golden Week, Songkran, Obon) are genuinely useful timing. Manufactured urgency is not. |
| **Loot boxes / random stamp drops** | Gambling-adjacent; corrupts a collection whose entire value is that it was earned. |
| **Guilt notifications / disappointed mascot** | Trip-proximity notifications are strictly better and don't cost the user's peace of mind. |
| **Timed quizzes / timed multipliers** | Etiquette recall under a clock conditions panic — exactly wrong for the real-world moment. |
| **Red on any progress surface** | Reserved for genuine content severity only. |
| **An overall "culture distance" or match %** | Invites ranking countries by foreignness. The single most dangerous number in the design space. |
| **Confetti on module completion** | Fires ~1,600 times across the catalogue and cheapens instantly. Confetti is country-stamp only. |
| **App-icon badge counts** | Cultra never puts a number on its own icon. |

### 7.11 Metrics — measure the right thing

**North star: 14-day delayed recall pass rate** — of users who stamped a country, what share pass a
recall check two weeks later without re-reading. That is the only metric that measures whether
Cultra works. **Do not A/B test any of this on DAU or session length alone.**

Supporting: countries Sealed per user · share of users with ≥3 regions · trip conversion (did users
who set a trip stamp that country before departure) · **streak-break churn** (if users who break a
run don't return within 7 days, the streak is net-negative and must be softened further) ·
Miles-per-new-concept (if it drifts upward, farming has appeared and the zero-pay rule has a hole).

Ship a **guilt audit** each release: every push notification, empty state and post-failure string
reviewed against §1.4.

---

## 8. Flag & imagery treatment

### 8.1 Assets

200 vector flags already exist as PDFs at `Cultra/Assets.xcassets/Flags/<id>.imageset/<id>.pdf`,
generated by `Tools/svg2pdf.swift` from `build/flag-icons/flags/4x3/`. Preserve vector data;
render as template-free originals.

### 8.2 Shape, size and the mandatory hairline

**Never render a raw 4:3 rectangle inline with SF Symbols.** The aspect mismatch is the loudest
visual error the app can make.

| Context | Shape | Size | Radius |
|---|---|---|---|
| List row, chip, search result | circle | 26 / 32 | — |
| Module header, quiz stem | squircle | 32 | `r8` |
| Country card, passport peek | squircle | 40 / 56 | `r14` |
| Country detail hero (inside `MasteryRing`) | squircle | 56 | `r14` |
| Hand-the-phone-over full screen | squircle | 160 | 36 |

**Every flag carries a 1pt inner hairline** — `rgba(0,0,0,0.14)` in light,
`rgba(255,255,255,0.16)` in dark — drawn as an inset `strokeBorder`. Without it Japan, Poland,
Finland and Nigeria's white halves dissolve into the card. No exceptions, no "it looks fine here".

```swift
struct FlagView: View {
    let id: String
    var size: CGFloat = 32
    var shape: FlagShape = .squircle          // .circle | .squircle
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Image(id)
            .resizable().scaledToFill()
            .frame(width: size, height: size)
            .clipShape(clip)
            .overlay { clip.strokeBorder(scheme == .dark
                        ? Color.white.opacity(0.16)
                        : Color.black.opacity(0.14), lineWidth: 1) }
            .accessibilityLabel("\(countryName) flag")
    }
}
```

Flags are decorative wherever the country name is already adjacent — in that case
`.accessibilityHidden(true)` and let the row's label carry the name.

### 8.3 Per-country derived colour — clamp, then validate

`Research/flag_palettes.json` already holds dominant swatches with area fractions per country.
`Research/flag_themes.json` holds derived themes — **but its current values are unclamped**
(e.g. `af.accent = #0AFF6C`, chroma far too high). Regenerate it through
`Tools/generate_assets.mjs` with the clamp below.

**The rule: never use a flag's raw dominant colour.** You'll get 40 near-identical reds and a screen
that vibrates. Derive it, then clamp in OKLCH so all 200 sit at the same visual weight:

```
1. Take the swatches with fraction ≥ 0.08.
2. Drop pure white (L > 0.92) and near-black (L < 0.12) UNLESS the flag has nothing else.
3. Convert to OKLCH. Keep HUE only; discard chroma and lightness.
4. Re-render at fixed values:
     primary   light: L 0.58, C 0.13   dark: L 0.74, C 0.11
     secondary light: L 0.52, C 0.11   dark: L 0.68, C 0.09    (second distinct hue, ≥30° apart)
     accent    light: L 0.66, C 0.14   dark: L 0.80, C 0.10    (primary hue + 25°)
     deep      light: L 0.24, C 0.08   dark: L 0.18, C 0.07
5. onPrimary = whichever of #FFFFFF / #14112A clears 4.5:1 against `primary`. Store it.
6. VALIDATION GATE: if any derived pair fails 4.5:1 with its declared `onColor`,
   or if fewer than 2 distinct hues survive step 2, emit the NEUTRAL theme instead
   (primary #5A6B85, secondary #3D4A5E, accent #8A97AC, deep #161B26, onPrimary #FFFFFF)
   and log the country id. The build fails if >10 countries fall back.
```

*(The two research briefs disagreed on this — one wanted derived colour, one banned it outright for
contrast reasons. Clamping plus a build-time contrast gate gets the recognisability of derived
colour with none of the silent contrast breakage, because the pipeline proves every pair before it
ships.)*

**Where derived colour may be used — exhaustive list:**
- Country hero `MeshGradient` (behind the flag, blurred, ≤ 55% opacity)
- The country's `MasteryRing` **accent stroke only** — the main ring stays `primary`
- The `CountryCard` header block
- The country's chip in the switcher sheet

**Where it may NEVER be used:** any text colour · any surface a body text sits directly on ·
severity indicators · quiz feedback · the passport grid (which uses the 4 region inks) ·
any control state.

### 8.4 Passport stamps

Stamps use the **region ink palette** (§5.13), not per-country colour. Four inks across 200 stamps
is what makes the passport read as one object rather than a sticker sheet. Flag colours live on the
country page.

The stamp's centre glyph is the `cca3` code, not the flag — a flag inside a rubber stamp reads as a
sticker and destroys the metaphor. The flag appears only in the ghost (unvisited) state, greyscaled
to 20%, as a hint of what's missing.

### 8.5 Quiz

Flags appear in the quiz only when the *question* is about a flag or when the stem needs to identify
the country. Never as decoration behind options — a saturated flag behind four text rows destroys
their contrast.

### 8.6 Mesh gradient recipe

```swift
MeshGradient(width: 3, height: 3,
  points: [[0,0],[0.5,0],[1,0],
           [0,0.5],[0.5,0.5],[1,0.5],
           [0,1],[0.5,1],[1,1]],
  colors: [t.primary, t.accent,  t.secondary,
           t.accent,  t.deep,    t.primary,
           t.secondary, t.primary, t.accent])
.blur(radius: 40)
.opacity(0.55)
.overlay(Image("grain128").resizable(resizingMode: .tile).opacity(0.04).blendMode(.overlay))
.allowsHitTesting(false)
```

`MeshGradient` is iOS 18+, so no guard is needed at our deployment target. Hero surfaces only —
using a mesh gradient behind body content is the 2026 equivalent of a 2013 skeuomorphic texture.

---

## 9. Accessibility rules

These are requirements, not aspirations. An app whose users are frequently older travellers reading
in bad light does not treat AX5 as an edge case.

### 9.1 Dynamic Type

- Support **xSmall → AX5** (12 sizes) throughout. Body text reaches ~310% at AX5, where the Body
  style is *larger than Title 1* — design for it explicitly.
- **Rule body scrolls; it never truncates.** The truncated half is the half that gets someone in
  trouble.
- `ViewThatFits` for the do/don't pair: side-by-side at standard sizes, stacked at AX.
- `dynamicTypeSize.isAccessibilitySize` switches: `ModuleCard` to a 2-line layout · the culture
  comparison to a plain bar list · the `CountryCard` grid to a single column · the passport grid to
  a single column.
- **Only decorative numerals and display type may be clamped** (to `.accessibility3`). Body, prose,
  native script and quiz options are never clamped, never size-restricted.

### 9.2 Contrast minimums

| Element | Minimum |
|---|---|
| Body text | 4.5:1 |
| Large text (≥ 24pt, or ≥ 19pt bold) | 3:1 |
| Icons, severity indicators, ring segments, chart marks | **3:1 against adjacent colour** |
| Focus ring | 3:1 against both the control and its background |

Every custom colour ships **light, dark and increased-contrast variants** — required for Liquid
Glass adaptivity even in a single-appearance app. Test with **Reduce Transparency**, **Increase
Contrast**, **Reduce Motion**, and the user's Liquid Glass appearance preference; system components
adapt automatically but every custom one must be checked by hand.

**WCAG 1.4.1 (Level A) — colour is never the sole carrier of meaning.** Severity is always
icon + WORD + colour. Quiz feedback is always icon + word + colour. This is the canonical violation
in learning apps and Cultra does not commit it.

### 9.3 VoiceOver labelling conventions

| Element | Convention |
|---|---|
| Country row/card | `"Japan. Harmony first — read the room before you speak. 78 percent ready. Stamped."` — one element, `.isButton` |
| Rule card | Container label prefixes severity: `"Essential rule."` Title, body and do/don't are separately navigable. |
| Lesson pager | `.isAdjustable` + `accessibilityScrollAction`; posts `.pageScrolled` with `"Rule 2 of 5"` on every change |
| Quiz option | `"B. Take it with both hands and read it."` + `.isSelected` trait when selected |
| Quiz result sheet | Focus moves to the sheet via `.accessibilityFocused` on appear so verdict **and** explanation are read automatically |
| `MasteryRing` | `children: .ignore`, label summarises: `"Readiness ring. 78 percent ready. Weakest: Business, 40 percent."` |
| `StatTile` | `"Countries stamped, 37."` — never a bare number |
| Culture comparison row | `"Formality. Japan is about two steps more formal than the United Kingdom. Distributions overlap substantially."` |
| Passport stamp | Earned: `"Japan, stamped 14 March 2026."` Ghost: `"Japan, not yet stamped. Double tap to preview."` |
| Icon-only toolbar buttons | Always an explicit `.accessibilityLabel` — required by HIG for shared-background toolbar items |
| Native script | Set `.accessibilityLanguage(_:)` (or `AttributedString` `.languageIdentifier`) so VoiceOver switches voice rather than mangling it in English |
| Decorative flags | `.accessibilityHidden(true)` when the country name is adjacent |
| Toasts | `.updatesFrequently` + posted announcement; never the sole carrier of information |

### 9.4 Reduce Motion fallbacks

| Normally | With Reduce Motion |
|---|---|
| Lesson card horizontal slide | crossfade, same duration |
| Passport stamp rotate + scale + ink bleed | 220ms crossfade; **haptic and sound stay** |
| Confetti | **removed entirely** (purely decorative, classic vestibular trigger) |
| Ring segment sweep | segments crossfade track → fill over 300ms |
| Zoom navigation transition | system handles it; also crossfade the hero mesh |
| Scroll transition scale/blur on the Popular carousel | opacity only |
| Toast slide-up | fade |
| Stub tear-off on Today's 5 | crossfade |

**Never remove feedback — only motion.** Haptics, colour state, sound and the state change itself
all survive.

### 9.5 Other

- **Minimum hit target 44×44** everywhere, including the bookmark toggle and the A–Z index rail
  (which uses an expanded `contentShape`).
- **The culture comparison always has a non-visual equivalent** — a list of labelled bars, auto-selected
  at AX sizes and always available via a Settings toggle. Never a chart with a bare
  `accessibilityLabel` of "chart".
- **`.accessibilityRespondsToUserInteraction`** and logical focus order verified on the quiz and the
  lesson player — the two screens where a screen-reader user could get lost.
- Support **Switch Control** and full-keyboard access: every custom control declares
  `.focusable()` and a visible focus ring.

---

## 10. iOS 26 API usage guide

**Deployment target iOS 18.0.** All iOS 26 APIs go through one file, `Cultra/Design/Surfaces.swift`.
**No screen file contains `#available`.** Prefer the `ViewModifier` form over bare `@ViewBuilder`
branches on hot paths — an `if #available` inside a `@ViewBuilder` produces `_ConditionalContent`,
which changes view identity and can drop state; the modifier form keeps the type stable.

### 10.1 Liquid Glass — what it is and where it goes

Liquid Glass is a **layer, not a texture**. Apple's model is two layers:
- **Content layer** — your data. Standard materials, solid colours, images.
- **Functional layer** — controls and navigation floating *above* content. This is where glass lives.

**Cultra's complete glass allocation — four places, and no others:**
1. The tab bar (system-provided; do not touch its background).
2. The nav toolbar (system-provided).
3. The floating **Continue Lesson** pill in `tabViewBottomAccessory`.
4. The **Toast**.

**Never** on a `CountryCard`, `RuleCard`, `ModuleCard`, quiz option, or any content surface.
Glass over a flag turns the flag into mush, and a screen of glass cards is the fastest way to look
like a 2021 Dribbble shot.

Hard rules, all from Apple's own guidance:
- Don't put glass in the content layer.
- Don't stack or layer glass on glass. Wrap two or more adjacent glass elements in a
  `GlassEffectContainer` or you get seams and per-element blur artifacts.
- **Don't add custom backgrounds to bars** — they interfere with the system's glass and scroll-edge
  effects. Remove any `.toolbarBackground` you're tempted to add.
- Don't colour multiple controls. One tint, for one primary action.
- Don't use scroll edge effects where there's no floating UI.

### 10.2 API table

| API | Availability | Cultra uses it for | Fallback |
|---|---|---|---|
| `glassEffect(_:in:)` | **26.0** | Continue pill, Toast | `.ultraThinMaterial` + specular stroke + `e1` shadow |
| `Glass.regular/.clear/.tint(_:)/.interactive(_:)` | **26.0** | `.regular.tint(primary.opacity(0.18)).interactive()` | n/a |
| `GlassEffectContainer(spacing:)` | **26.0** | wraps the pill + toast when both visible | container disappears; children render plain |
| `.buttonStyle(.glassProminent)` | **26.0** | bottom-anchored `PrimaryButton` | `.borderedProminent` |
| `.buttonStyle(.glass)` | **26.0** | `SecondaryButton` **only when floating over content** | solid `primaryTint` fill |
| `tabBarMinimizeBehavior(.onScrollDown)` | **26.0** (iOS-only value) | root `TabView` | no-op |
| `tabViewBottomAccessory { }` | **26.0** | Continue Lesson pill | render the pill in a `safeAreaInset(edge: .bottom)` |
| `\.tabViewBottomAccessoryPlacement` | **26.0** | compact vs expanded pill | assume `.inline` |
| `scrollEdgeEffectStyle(.soft, for: .top)` | **26.0** | Today, Explore, Country Detail | no-op |
| `backgroundExtensionEffect()` | **26.0** | country hero mesh under the nav bar | `.ignoresSafeArea(edges: .top)` |
| `safeAreaBar(edge:)` | **26.0** | Toast host, quiz bottom bar | `safeAreaInset(edge:)` |
| `ToolbarSpacer(_:placement:)` | **26.0** | splits the shared toolbar glass on Explore/Country | omit |
| `DefaultToolbarItem(kind:placement:)` | **26.0** | search + title items | explicit `ToolbarItem` |
| `sharedBackgroundVisibility(.hidden)` | **26.0** | float the info button free of the toolbar group | omit |
| `searchToolbarBehavior(.minimize)` | **26.0** | stack-based search screens | omit |
| `ConcentricRectangle` / `.rect(corners: .concentric)` | **26.0** | nested containers on the boarding pass, module rows | `RoundedRectangle(cornerRadius:style:.continuous)` with the manual nesting rule |
| `.symbolEffect(.drawOn)` | **26.0** | empty-state hero symbol, first appearance only | `.symbolEffect(.appear)` |
| `SensoryFeedback.selection(_:)/.press(_:)/.release(_:)` | **26.0** | *optional* refinement of press feedback | existing `.selection` / `.impact` |
| `symbolColorRenderingMode(.gradient)` | **26.0** | *optional* sheen on ≥28pt symbols | plain hierarchical |
| `navigationTransition(.zoom(sourceID:in:))` | **18.0** | card → detail, sheet → detail | none needed |
| `matchedTransitionSource(id:in:)` | **18.0** | source side of the above | none needed |
| `Tab(role: .search)` | **18.0** | the fifth tab | none needed |
| `MeshGradient` | **18.0** | country hero | none needed |
| `.wiggle`, `.rotate`, `.breathe` symbol effects | **18.0** | — | none needed |
| `@Observable`, `visualEffect`, `scrollTransition`, `containerRelativeFrame`, `phaseAnimator`, `keyframeAnimator`, `ContentUnavailableView`, `scrollTargetBehavior(.viewAligned)`, `sensoryFeedback`, `symbolEffect` | **17.0** | throughout | none needed |

### 10.3 Two API forms that do NOT exist — do not write them

Both appear in circulated third-party write-ups and neither is in the iOS 26 SDK:

- ❌ `glassEffect(_:in:isEnabled:)` — **there is exactly one `glassEffect` overload.** For
  conditional glass, branch in a `@ViewBuilder`.
- ❌ `.rect(cornerRadius: .containerConcentric)` — `containerConcentric` is not a symbol.
  The correct API is `.rect(corners: .concentric)`.

Also: `.drawOn` / `.drawOff` conform to `TransitionSymbolEffect` and `IndefiniteSymbolEffect` but
**not** `DiscreteSymbolEffect`. `symbolEffect(.drawOn, isActive:)` compiles;
`symbolEffect(.drawOn, value:)` does not.

### 10.4 `Surfaces.swift` — the complete wrapper (compile-verified at `-target arm64-apple-ios18.0`)

```swift
import SwiftUI

// MARK: - Glass that degrades to a material
struct GlassPill: ViewModifier {
    var cornerRadius: CGFloat = 999
    var tint: Color? = nil
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(
                tint.map { Glass.regular.tint($0.opacity(0.18)).interactive() }
                    ?? Glass.regular.interactive(),
                in: .rect(cornerRadius: cornerRadius))
        } else {
            content
                .background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius))
                .modifier(SpecularStroke(radius: cornerRadius))
                .shadow(color: .black.opacity(0.05), radius: 1,  y: 1)
                .shadow(color: .black.opacity(0.10), radius: 24, y: 12)
        }
    }
}

// MARK: - Container that vanishes pre-26
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 24
    @ViewBuilder var content: Content
    var body: some View {
        if #available(iOS 26.0, *) { GlassEffectContainer(spacing: spacing) { content } }
        else { content }
    }
}

// MARK: - Chainable no-ops
extension View {
    func glassPill(cornerRadius: CGFloat = 999, tint: Color? = nil) -> some View {
        modifier(GlassPill(cornerRadius: cornerRadius, tint: tint))
    }
    @ViewBuilder func cuTabMinimize() -> some View {
        if #available(iOS 26.0, *) { self.tabBarMinimizeBehavior(.onScrollDown) } else { self }
    }
    @ViewBuilder func cuSoftTopEdge() -> some View {
        if #available(iOS 26.0, *) { self.scrollEdgeEffectStyle(.soft, for: .top) } else { self }
    }
    @ViewBuilder func cuExtendBackground() -> some View {
        if #available(iOS 26.0, *) { self.backgroundExtensionEffect() }
        else { self.ignoresSafeArea(edges: .top) }
    }
    @ViewBuilder func cuPrimaryActionStyle() -> some View {
        if #available(iOS 26.0, *) { self.buttonStyle(.glassProminent).tint(CU.C.primary) }
        else { self.buttonStyle(.borderedProminent).tint(CU.C.primary) }
    }
    @ViewBuilder func cuMinimizedSearch() -> some View {
        if #available(iOS 26.0, *) { self.searchToolbarBehavior(.minimize) } else { self }
    }
}

// MARK: - Concentric corners with a manual fallback
@ViewBuilder
func CUContainerShape(radius: CGFloat) -> some Shape {
    RoundedRectangle(cornerRadius: radius, style: .continuous)
}
```

Use `.cuTabMinimize()`, `.cuSoftTopEdge()`, `.glassPill()`, `.cuPrimaryActionStyle()` at call sites.
Never `#available` in a screen.

### 10.5 Flagged as OPTIONAL — treat as nice-to-have, ship without if they fight you

The research was explicitly less confident about these. None is load-bearing; all are cosmetic
refinements. If any produces a compile error, a runtime surprise, or a visual regression, **delete
the call and move on** — no design decision depends on it.

| API | Why it's flagged |
|---|---|
| `PrimitiveButtonStyle.glass(_:)` | The underlying `GlassButtonStyle.init(_ glass:)` is marked **iOS 26.1**, though the static factory type-checks at a 26.0 target. **Use `.buttonStyle(.glass)` + `.tint(_:)` instead** — zero risk, same result. |
| `SensoryFeedback.selection(_:)` / `.press(_:)` / `.release(_:)` | New in 26.0, unverified at runtime. The existing `Haptics` enum covers every case in §4.5. |
| `symbolColorRenderingMode(.gradient)` | New in 26.0. Invisible below 20pt anyway; only worth it on the ≥28pt empty-state symbols. |
| `.symbolEffect(.drawOn)` | Compile-verified but not runtime-verified. Fall back to `.appear`. |
| `glassEffectID` / `glassEffectUnion` / `glassEffectTransition` morphing | Only meaningful during hierarchy transitions, and Cultra has no FAB-expands-into-cluster moment. **Do not build a morph just to use the API.** |
| `ConcentricRectangle` | Verified to exist, but the manual nesting rule (inner = outer − padding) produces the same result and works on 18. Use concentric only if it demonstrably looks better. |
| `UIDesignRequiresCompatibility` in Info.plist | Opts the whole app out of the Liquid Glass redesign. **Do not use.** It is app-wide, a temporary migration aid, and slated for removal. |

**All verification behind this section was compile-time only** (`swiftc -typecheck` against the
Xcode 26.6 / iOS 26 SDK interfaces). Runtime layout and appearance still need a visual pass on
device with Reduce Transparency and Increase Contrast enabled before ship.

---

## 11. Migration from the current code

`Cultra/Design/Theme.swift` and `Cultra/Core/{Progress,Badges}.swift` already exist and partially
conflict. The migration, in order:

1. **`Theme.swift`** — keep `Color(hex:)`, `Color.adaptive`, the `CU` namespace, `PressableStyle`
   (change its scale from 0.965 to 0.96 and its animation to `cuPress`). Replace all colour values
   with §2.1. Replace the spacing/radius scales with §2.3/§2.4. Replace `CU.A` with §4's nine curves.
   Replace the `Font.cu*` recipes with §3. Delete `CardBackground`'s unconditional shadow — cards are
   `e0` (hairline only) by default; add `SpecularStroke` and an opt-in elevation parameter.
2. **`CountryPalette`** — keep the struct, regenerate `flag_themes.json` with the §8.3 clamp and
   validation gate, and add the `heroMesh` accessor (§8.6). Remove `heroRich` and `glow` — a radial
   glow behind a flag is the 2019 signature.
3. **`Progress.swift`** — replace `CountryProgress.mastery(of:)` with the decay model (§7.5); add
   `ModuleMemory` per module. Replace `XP` values with §7.1 and cap the combo multiplier at 1.5.
   Replace the daily `currentStreak`/`streakFreezes` model with the weekly ring, monthly free
   freezes, Travel Mode ranges and the repair window (§7.8). Add `sealedCountryIds` and the
   Traveller Rank ladder (§7.3) alongside the existing XP `Levels`.
   Change `hasStamp` from `bestQuizPercent >= 80` to the four-state model in §7.4 (**Stamped is 70%,
   not 80%** — 80 was too punitive for a 10-question core quiz where two misses are normal).
4. **`Badges.swift`** — replace the catalogue with the 40 in §7.9. Delete every participation badge
   (`first-steps`, `first-quiz`, `daily-1`, `night-owl`, all `level-*`, all `streak-*` day-based).
   Keep the `Badge` struct, `Rarity`, and the `continentIndex`/`languageIndex` mechanism; retint
   `legendary` to `gold` (`#A9752B`/`#E3B25C`).
5. **`Haptics.swift`** — unchanged, correct as written. Delete `Haptics.error()`; nothing in Cultra
   may fire an error haptic.
6. **New files:** `Design/Surfaces.swift` (§10.4), `Design/CUType.swift` (§3.1),
   `Components/*` (§5), `Tools/lint_copy.mjs` (§1.4).

---

## 12. Build order

**V1 — the spine.** Onboarding · Today with Today's 5 · Explore · Country Detail with the 8-segment
mastery ring and decay · Lesson Player · Quiz · Lesson Complete · Brief with Before You Fly ·
Passport with ghost stamps, the four country states and the stamp press · weekly ring with freezes
and Travel Mode · Search · Settings. *Ship this and nothing else — it is a complete, coherent,
defensible product.*

**V2 — depth.** Collection Sets and passport pages · the 40 badges · Traveller Rank and the data
page · share cards · trip-proximity notifications · the culture comparison with overlap bands.

**V3 — breadth.** Trip Groups (co-operative, never ranked) · real calendar cultural events ·
cosmetic unlocks · The Long Memory six-month retention badge.

---

## 13. The ten decisions this document makes, in one line each

1. **Palette A "Passport" (violet-indigo).** The only brand hue that cannot collide with a national
   flag, and `#5540DC` clears AA as body text so it can carry links, not just fills.
2. **Streaks ship, as a weekly ring with Travel Mode.** The retention effect is too large to discard;
   the weekly frame and the pause remove the trip-shaped mis-specification.
3. **Per-country colour is derived from flags, clamped in OKLCH, and contrast-gated at build time.**
   Recognisability without silent contrast breakage.
4. **Wrong answers are amber and requeue; there is no fail state.** The register is a knowledgeable
   friend, not a proctor.
5. **The lesson player is a full-screen modal, not a pushed stack.** Removes the collision between
   horizontal paging and the interactive-pop gesture rather than papering over it.
6. **Reference (Brief) is a top-level tab and is never gated.** A traveller at a dinner table has
   five seconds.
7. **Culture comparison is a dumbbell dot plot with overlap bands, never a radar chart, and there is
   no "culture distance" score.** ~80% of cultural variation is *within* countries; the rendering has
   to say so.
8. **Miles pay zero for repeating mastered content.** Closes the XP-farming exploit structurally
   instead of policing it.
9. **Glass lives in exactly four places, all in the functional layer.** Content cards never get it.
10. **Confetti fires once per country stamp and nowhere else.** If everything celebrates, nothing does.

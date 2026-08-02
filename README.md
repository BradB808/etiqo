# Etiqo

**Know how to behave, anywhere.** An offline iOS app that teaches the cultural rules, etiquette,
language and writing systems of 200 destinations, the ones you actually need on the ground rather
than the ones that make a good listicle.

Built with SwiftUI. No account, no network calls, no analytics. Everything ships in the bundle and
everything you do stays on the device.

---

## What it looks like

| Today | Explore | Country |
|---|---|---|
| ![Today](docs/screenshots/today.png) | ![Explore](docs/screenshots/explore.png) | ![Country](docs/screenshots/country.png) |
| Daily challenge, streak, and wherever you left off | 200 destinations, live search, flag-derived theming | Every country themed from its own flag's real colours |

| Lesson | Quiz | Passport |
|---|---|---|
| ![Lesson](docs/screenshots/lesson.png) | ![Quiz](docs/screenshots/quiz.png) | ![Passport](docs/screenshots/passport.png) |
| One rule per card, with an explicit do and don't | Wrong answers explain themselves | A real book you turn, not a scroll of cards |

| Entries | | |
|---|---|---|
| ![Passport entries](docs/screenshots/passport-entries.png) | | |
| Each country inks its own stamp in its flag's primary colour. Gold means sealed | | |

| Alphabet | Words | Profile |
|---|---|---|
| ![Alphabet](docs/screenshots/alphabet.png) | ![Words](docs/screenshots/words.png) | ![Profile](docs/screenshots/profile.png) |
| Full writing systems, laid out the way they're taught | 50 words per language with pronunciation | Every number explains what it means |

---

## What's in it

**Cultural content.** Each destination has eight modules in a fixed order: greetings, dining,
gifts and hospitality, communication, dress, business, public life, and beliefs and taboos.
Depth is tiered, so a country people actually travel to gets 40 rules and 16 quiz questions
while a micro-state gets 24 and 12.

**Language.** 21 non-Latin writing systems (hiragana, katakana, kanji, hangul, hanzi, Cyrillic,
Greek, Arabic, Hebrew, Thai, Devanagari, Georgian, Armenian, Amharic, Khmer, Lao, Burmese,
Sinhala, Tamil, Bengali, Mongolian) plus 32 Latin variants, hand-authored rather than generated,
because a hallucinated character table is worse than no character table. On top of that, 119
lexicons of 50 essential words each with native script, transliteration and phonetic respelling.

**The passport is an object, not a dashboard.** It is a book: hard cover, data page with a real
machine-readable zone, endorsements, then one leaf of inked entries per continent. Pages turn
about the spine with perspective, darken as they lift, and cast a moving shadow on the page
beneath. Drag to turn, or use the chevrons and the contents menu. Reduce Motion collapses the
3D turn to a cross-fade.

**Gamification that doesn't insult you.** Mastery is modelled as memory decay
(`recall = exp(-days / strength)`) with a strength ladder from 10 to 180 days, so a country you
learned in March genuinely fades. Countries move unvisited to briefed to stamped to sealed, and
sealing requires passing a recall check *two weeks later* so it can't be crammed. Content you've
already mastered pays no miles, which removes the grind exploit rather than policing it. Rank
comes from breadth (stamps across continents), not raw points.

### By the numbers

| | |
|---|---|
| Destinations bundled | **200 of 200** |
| Cultural rules | 5,520 |
| Quiz questions | 2,270 |
| Writing systems | 21 non-Latin + 32 Latin variants |
| Lexicons | 119 languages, 5,950 words |
| Flags | 201 vector PDFs, sharp at any size |
| Badges | 38 |
| Traveller ranks | 10, Newcomer through Ambassador |
| Swift | 28 files, ~9,100 lines |
| Bundle | 5.8 MB of content JSON |

---

## How it's built

```
Etiqo/
  Core/       Models, ContentStore (with a prebuilt search index), Progress, Badges,
              Navigation, Language, Haptics
  Design/     Theme (off-orange palette), Components, Surfaces (Liquid Glass, iOS 26+),
              Celebration
  Features/   Onboarding, Today, Explore, Country, Lesson, Quiz, Passport, Profile,
              Brief, Language, Legal
  Resources/  countries.json, scripts.json, lexicons.json, and the three legal documents
Research/     Per-country source JSON, the schema, the design spec, the legal analysis
Tools/        SVG to PDF conversion, flag palette extraction, content validation and merge
```

**No XcodeGen.** `project.pbxproj` is hand-written against `PBXFileSystemSynchronizedRootGroup`
(objectVersion 77), so adding a Swift file needs no project edit at all.

**Flag-derived theming.** Every country's colour scheme is extracted from its actual flag by
rasterising the SVG and quantising to a 32×32×32 colour grid, then scoring swatches on area ×
colourfulness. Absolute chroma is used rather than HSL saturation, because HSL reports a
near-black band as fully saturated and would theme Egypt in vivid blue.

**Content validation.** `Tools/validate_and_merge.mjs` enforces eight modules in exact order,
per-tier rule and question counts, valid answer indices and no duplicate options, before anything
reaches the bundle. Current state: **200 of 200 present, 200 clean, 0 warnings, 0 errors**.

### Build

```bash
xcodebuild -project Etiqo.xcodeproj -scheme Etiqo -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
```

Deployment target iOS 18; iOS 26 features (Liquid Glass) are isolated behind availability checks
in `Design/Surfaces.swift`.

---

## Privacy

There is no backend. Grep the source: zero `URLSession`, zero analytics SDKs, zero third-party
packages. Progress lives in one JSON file in Application Support, and Settings has a
**Delete all my data** control that removes it. `PrivacyInfo.xcprivacy` ships with the app and
declares no tracking and no collected data.

## Licensing and credits

- **Flags** from [flag-icons](https://github.com/lipis/flag-icons) by Panayiotis Lipiridis, MIT.
- **Country reference data** (names, capitals, regions, languages, currencies, calling codes,
  coordinates) from [mledoze/countries](https://github.com/mledoze/countries), used under the
  **Open Database License v1.0**. An app is a Produced Work under ODbL 4.5(b), so share-alike does
  not reach the editorial content, but attribution is required and is shipped in-app.
- **Cultural content, quizzes, phrases and word lists** were written for this app and are not
  covered by the ODbL.

Full text in [`Etiqo/Resources/acknowledgements.md`](Etiqo/Resources/acknowledgements.md).

## Status

Content complete, feature complete, building clean with zero warnings.

Done:

- [x] All 200 destinations, 200 clean, zero validation warnings
- [x] Privacy policy, terms and acknowledgements filled in and bundled
- [x] Age rating decided: **13+**, answers written up in
      [`Research/SUBMISSION.md`](Research/SUBMISSION.md)

Before submission:

- [ ] Host the privacy policy at a public URL for App Store Connect (Guideline 5.1.1(i))
- [ ] Have a qualified lawyer review the two legal documents
- [ ] Choose territory availability

The one judgement call worth knowing about: the "Alcohol, Tobacco, or Drug Use or References"
descriptor has no 16+ rung, so Infrequent gives 13+ and Frequent gives 18+. Etiqo answers
Infrequent on the basis that every reference is cautionary and legal rather than a depiction of
use. `Research/SUBMISSION.md` sets out the measured content, the reasoning, and what to do if a
reviewer disagrees.

> The legal documents in this repository are drafts prepared with research assistance, not legal
> advice. The cultural content describes common expectations, not rules that apply to every person
> in a country, and is not legal or safety advice.

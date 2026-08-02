# Etiqo — Language Game Specification v1.0

**Codename:** The Route
**Status:** design complete, ready to build
**Audience:** the three agents who will implement this (Engine, UI, Integration)
**Owner brief:** "a Duolingo for learning languages… a full game… fun… start as a beginner or
intermediate… take the time and test it, build it right."

This document is the contract. If something here disagrees with your instinct, follow this document
or raise it — do not silently diverge, because three agents are building against it in parallel.

---

## 0. Ground truth — the data audit this design is built on

Everything below was measured against the shipped bundle, not assumed. These numbers are load-bearing.

**`lexicons.json` — 119 languages.**
Every single lexicon has *exactly* the same shape:

| category | words | category | words |
|---|---|---|---|
| greetings | 7 | food | 7 |
| survival | 8 | shopping | 5 |
| numbers | 10 | time | 4 |
| directions | 6 | emergency | 3 |

**50 words, identical distribution, in all 119 languages.** No exceptions. This is the single most
useful fact in the whole dataset: it means the course skeleton can be *fixed and identical* for
every language, and the builder never has to handle a ragged lexicon.

Further verified:
- All 119 have exactly **4** `pronunciationTips` and a non-empty `note`.
- **Zero** duplicate English glosses within a lexicon. **Zero** duplicate `native` values. So
  multiple-choice distractors drawn from the same lexicon are never accidentally ambiguous.
- All 119 have numbers glossed exactly `one … ten`, in order. A numeral drill works for every course.
- `roman` is syllable-hyphenated (`kei-sa-tsu`, `mi-chi ni ma-yoy-ma-shta`) in **107 of 119**
  lexicons — free syllable tiles for assembly exercises.
- Words yielding ≥3 assembly tiles (≥3 roman syllables or ≥4 native characters): median **43 of 50**
  per language; worst case Chinese at 9, then Korean 21, Japanese 23. Gate per word, not per language.
- 7–14 words per lexicon are multi-token (`I'm lost`, `how much`), usable for word-order assembly.

**`scripts.json` — 21 non-Latin systems, 32 Latin variants.**
- Character counts per script: 19 (Sinhala) to 51 (Devanagari); median 30. Rows: 1 to 10.
- `latinExtras` `r` is a *pronunciation description*, not a transliteration
  (`"Ñ ñ" → "enye, \"ny\" as in canyon"`). Latin drills must be worded differently from script drills.
- 4 Latin variants have **zero** extra characters (`eng`, `ind`, `msa`, `swa`).
- `scriptIds` and `latinKey` are **globally consistent per language code** across all 200 countries.
  Verified: zero conflicts. So a course can be keyed on the language code alone.

**`countries.json` — 200 countries.**
- `phrases`: **6 per country for 155 countries, 8 for the 45 `deep`-tier countries.** (The brief said
  8 for all — it is 6 for most.) Every phrase carries a `context` line, which is the cultural gold.
- 123 distinct language codes are referenced; **119 have lexicons**. The 4 without
  (`aramaic`, `new-zealand-sign-language`, `hiri-motu`, `kalanga`) are not offered as courses.
- 120 countries have 1 language, 53 have 2, 27 have 3.
- Only **26 of 119** languages span more than one country. English 61, French 31, Arabic 25,
  Spanish 22, Portuguese 10, Russian 8, German/Chinese 5, Swahili/Italian 4.
- `gestures` 3–5, `taboos` 4–6, `etiquetteChecklist` 6–8, `funFacts` 4–6, `greeting.note` always
  present and always physical/behavioural ("Bow from the waist… 15 degrees for a casual hello").
- **In multilingual countries, phrases mix languages.** Belgium's list is literally
  `"Goedendag / Bonjour"`; South Africa's has Zulu, English and Afrikaans in one list; Sri Lanka's
  Sinhala list ends with a Tamil phrase. Naive "country's phrases belong to the country's first
  language" is wrong and would teach people the wrong language. See §8.2 for the attribution rules.

**Project mechanics that constrain us**
- `Etiqo.xcodeproj` uses `PBXFileSystemSynchronizedRootGroup`. **New `.swift` files under `Etiqo/`
  are picked up automatically — nobody edits the pbxproj.** There is no test target.
- Deployment target iOS 18, with iOS 26 APIs wrapped in `Design/Surfaces.swift`.
- There is **no audio, no TTS, no recordings**. Nothing in this spec listens or speaks.

---

## 1. Where it lives

### 1.1 The tab

The owner said "where the passport is in the bottom home row bar". Taken literally: **the 4th tab
slot becomes `Learn`, and Passport moves behind the rank insignia on Today, alongside Profile.**

```
Today · Explore · Brief · Learn · Search
```

Rationale: Passport is a *collection* surface — you visit it to admire what you've earned, maybe
weekly. Learn is a *habit* surface — the whole point is that you open it daily. Tab-bar slots should
go to frequency, not to sentiment. Passport keeps a permanent entry point in two places (the rank
insignia toolbar item on Today, which already routes to Profile, and a dedicated row in Profile), so
nothing becomes hard to find.

**Implement this as one constant so it is a one-line reversal:**

```swift
enum EtiqoTab: Hashable { case today, explore, brief, learn, passport, search }
enum TabLayout {
    /// Flip to `false` to keep Passport in the tab bar and drop Search instead.
    static let learnReplacesPassport = true
}
```

Tab label `Learn`, symbol `character.bubble.fill` — distinct from Brief's clipboard, Today's sun and
Explore's globe, and it reads as "language" rather than "school".

*This is open question #1 for the owner (§13).*

### 1.2 Routes

Add to `Route`:

```swift
case course(String)        // language code — the path for one course
case coursePicker          // the 119-language chooser
case passport              // only used when learnReplacesPassport == true
case visa(String)          // the language visa page, pushed from Passport
```

The player is **not** a route. It is a `fullScreenCover` presented from the path, matching
`DailyChallengeView`'s existing pattern — it must own the whole screen and hide the tab bar.

### 1.3 Cross-links

- `LanguageView` (country → Language) gains a **"Learn \<language\>"** button per language tab that
  deep-links to `Route.course(code)`. This is the single highest-value discovery path in the app:
  the user is already looking at Thai words for their Thailand trip.
- `TodayView` gains one card in the "Pick up where you left off" region when a course is active:
  the course flag, the next stop's name, and the warm-up if it is due. One card, not a section.
- Onboarding is **not** changed. Nobody is asked to pick a language before they have seen the app.

---

## 2. Choosing a language, and placement

### 2.1 The picker (119 languages)

`CoursePickerView`. Three bands, top to bottom:

1. **"For your trip"** — languages of `focusCountryId`, then of any country with a Stamp or recent
   `lastStudied`. Usually 1–4 rows. Missing when the user has no history; the band is simply absent,
   never an empty state.
2. **"Most useful"** — the 12 languages that open the most countries, with the honest number:
   *English · opens 61 countries*, *French · 31*, *Arabic · 25*, *Spanish · 22*. This number is
   computed from `languageRefs`, and it is the strongest reason-to-choose the app can give.
3. **"All languages"** — the remaining 107, grouped by the continent of their primary country,
   with a search field at the top that matches language name, country name and demonym.

Each row: representative flag (see below), language name, native name where we have one from
`scripts.json` `nativeName` or the lexicon, a script chip (`ARABIC SCRIPT`, `NEW ALPHABET`,
`LATIN`), the country count, and — if the course is started — a thin progress bar.

**Representative country** (for the flag): the country where this language is `languageRefs[0]`,
preferring `tier == "deep"`, ties broken by name. 93 of 119 languages have such a country. For the
26 that never appear first (Zulu, Tamil, Maori, Irish, Uzbek, …), fall back to the first country that
lists them at all. Every language has at least one country — verified.

The course's accent colour is that country's `CountryPalette`. A Japanese course is Japan's red; a
Brazilian Portuguese course is Brazil's green. Free theming, already in the codebase.

**Multiple courses are allowed.** The user can have several in flight; the Learn tab shows the active
one with a compact switcher (flag chips) at the top. `activeCourseId` persists.

### 2.2 Placement — beginner / intermediate / returning

After picking a language, one screen, three buttons, no scoring anxiety:

| Choice | Copy | What happens |
|---|---|---|
| **New to it** | "Start from hello." | Cursor at stop 1. No test. |
| **I know a few words** | "We'll check what sticks — 8 quick questions." | 8-item placement |
| **I can get by** | "Let's find the right place to start — 12 questions." | 12-item placement |

**The placement test** is built by `CourseBuilder.placement(for:depth:)`:
- One `wordToMeaning` per word leg, drawn from that leg's *last* stop (its hardest words), in leg
  order: greetings → survival → numbers → directions → food → shopping → time → emergency.
- Plus, for a 12-item test, one `glyphDrill` from the script's first row and one from a late row,
  and two `transliterationRead` items.
- **No timer, no lives, and you can tap "Skip — just start me at the beginning" on any question.**

**Scoring:** a leg is *credited* if its placement item was answered correctly. Credited legs are
marked `learned` and unlocked; the cursor lands on the **first uncredited leg**. Two hard limits:

- **You can never skip more than 5 of the 8 word legs.** Even a perfect run leaves the last three
  legs (shopping, time, emergency) and every checkpoint to play. Otherwise the "expert" user opens a
  finished-looking course and has nothing to do, which is the worst possible first session.
- **Credited legs are unlocked, not completed.** Their stops show as *available*, not *done*, and
  their words are seeded into memory at `ModuleMemory(strength: 20, lastReviewed: now)` — so they
  decay on the normal curve and reappear in warm-ups within ~9 days. Placement buys you a head start,
  not a hollow trophy.

**Returning users** (course exists, `lastPlayed` more than 14 days ago): no placement, no guilt. The
path opens with a "Welcome back" band offering a **warm-up built from the most-decayed items** and a
plain sentence: *"Twelve words have faded since March. Five minutes puts them back."* Per the app's
voice rules (§1.4 of `DESIGN.md`) there is no "you lost", no "don't break it".

### 2.3 Latin-script languages — the "no alphabet to learn" case

40+ of the 119 courses have no new writing system. They do **not** get an empty Letters track. They
get a short **"Sounds & spelling"** leg in its place, built in this order of availability:

1. **`latinExtras` characters exist** (28 of the 32 variants): 1–2 stops drilling the special letters.
   Because `r` is a description rather than a transliteration, the exercise is inverted: show `Ñ ñ`,
   choose *"enye, 'ny' as in canyon"* from four descriptions (distractors are other real descriptions,
   preferring ones from the same variant so they're plausibly confusable). Plus a **spelling-choice**
   item: `café / cafe / cafè / caffé` — which is right? — built from real lexicon words that contain
   the variant's characters.
2. **No extra characters** (`eng`, `ind`, `msa`, `swa`) or **no `latinKey` at all** (Dzongkha,
   Maldivian, Berber): the leg becomes **"How it sounds"** — the 4 `pronunciationTips` presented as
   cards, followed by 4 *tip-recall* items ("Which is true of Afrikaans `g`?"), distractors drawn
   from other languages' tips. It is short and it is honest.
3. If a course somehow has neither (it cannot, all 119 have 4 tips — but code defensively), the leg
   is **omitted entirely**. The path never renders a leg with zero stops.

For Latin languages the difficulty ramp that non-Latin courses get for free (hiding the
romanisation) is replaced by: **hiding the English gloss** in later tiers, and by typing recall,
which is genuinely harder for a Latin language than reading is.

---

## 3. The Route — course structure

### 3.1 Vocabulary of the design

| Term | Means | Duolingo analogue |
|---|---|---|
| **Course** | one language | course |
| **Leg** | a themed group of stops | unit |
| **Stop** | one playable session, 2–4 min | lesson |
| **Checkpoint** | the test that closes a leg | unit review |
| **Departure** | the final run over everything | — |
| **Language visa** | the permanent reward in the passport | — |
| **Warm-up** | the daily 5-item review | practice |
| **Read the room** | the culture stop (§8) | *nothing — this is ours* |
| **Miles** | XP. **We reuse the app's existing currency.** | XP |

Legs, stops, checkpoints, departures. It's a journey, not a school. That is the app's existing
metaphor and we do not introduce a second one.

### 3.2 The eight word legs — fixed for all 119 languages

Because every lexicon has the same category counts, the word spine is identical everywhere:

| # | Leg | Category | Words | Teaching stops (new words each) |
|---|---|---|---|---|
| 1 | Arrival | greetings | 7 | 2 (4, 3) |
| 2 | Getting by | survival | 8 | 2 (4, 4) |
| 3 | Numbers | numbers | 10 | 3 (4, 3, 3) |
| 4 | Finding your way | directions | 6 | 2 (3, 3) |
| 5 | Eating | food | 7 | 2 (4, 3) |
| 6 | Money and shops | shopping | 5 | 2 (3, 2) |
| 7 | Time | time | 4 | 1 (4) |
| 8 | If something goes wrong | emergency | 3 | 1 (3) |

**15 teaching stops** covering all 50 words. Splitting rule: chunks of 4; a trailing chunk of 1 is
merged into the previous chunk (never a 1-word stop).

### 3.3 What else goes on the path

- **Script stops** (`.script`): the script's characters chunked into runs of ≤6, never splitting a
  `ScriptRow` that has ≤6 characters (the Japanese gojūon is learned in rows of five — the existing
  `LanguageView.charGrid` comment makes exactly this point, and we honour it). A row of 23 (Khmer,
  Lao, Burmese) splits into runs of 6/6/6/5.
- **Read the room stops** (`.situation`): one per leg, where the phrase pool supports it (§8).
- **Borders stops** (`.borders`): only for the 26 multi-country languages. One late-course stop
  showing how the same greeting behaves across the countries that share the language (§8.4).
- **Checkpoints** (`.checkpoint`): one closing every leg. 12 mixed items from that leg only.
- **Departure** (`.departure`): one per course, 20 items across everything, unlocked when all eight
  leg checkpoints are done.

**Script stops are distributed, not front-loaded.** Japanese has 46 + 46 + 22 = 114 characters,
which is 20 script stops. Making a beginner grind 20 hiragana stops before learning "hello" would
kill the course. Instead: **the first two script stops sit before leg 1** (so the user meets the
writing system immediately, and the script's `learnFirst` line — *"Learn hiragana first. It unlocks
pronunciation of everything else."* — is the first thing they read), and the remainder are dealt
round-robin between the word legs. Scripts are consumed in `scriptIds` order, so Japanese does all
of hiragana, then katakana, then kanji.

### 3.4 Concrete path sizes — the honest ceiling

| Course | Script stops | Teaching | Situation | Borders | Checkpoints | Departure | **Total stops** | First pass |
|---|---|---|---|---|---|---|---|---|
| Spanish | 2 (sounds) | 15 | 6 | 1 | 8 | 1 | **33** | ~1h 45m |
| Thai | 6 | 15 | 5 | — | 8 | 1 | **35** | ~1h 50m |
| Japanese | 20 | 15 | 6 | — | 8 | 1 | **50** | ~2h 40m |
| Zulu | 1 (sounds) | 15 | 3 | — | 8 | 1 | **28** | ~1h 30m |

**Be honest with the owner: 50 words is 1.5–2.5 hours of first-pass content.** A game that pretends
otherwise runs out and looks broken. The design answers this in three ways, in order of importance:

1. **The path visibly ends, on purpose.** There is a Departure gate and a visa in the passport. A
   course you can *finish* is a feature; an infinite path you abandon at 4% is the actual failure
   mode of every language app. Finishing is the promise.
2. **Three tiers per leg** (§5.3) — Learned, Polished, Fluent. Replaying a leg is a different game,
   not the same game: romanisation disappears, typing and assembly replace multiple choice,
   distractors get closer. Full Fluent completion is roughly **5–7 hours**.
3. **Then it becomes a maintenance app forever**, which is what a traveller actually needs: the
   memory model decays, stops fade on the path, the warm-up refills. Nobody is pretending you will
   be conversational. The promise is *"you will land knowing your fifty words cold"*, and that
   promise is deliverable.

Copy must never imply more. The course header says **"50 words · 8 legs · the essentials"**, not
"become fluent".

### 3.5 Unlocking

- Stop *n* unlocks when stop *n−1* has `completions > 0`. Linear, one path, no branching. (Duolingo's
  "you can do any of the three" is noise at this scale.)
- A leg's stops unlock as a block once the previous leg's **checkpoint** is complete.
- Departure unlocks when all eight checkpoints are complete.
- Placement can pre-unlock up to 5 legs (§2.2).
- **Nothing is ever re-locked.** Decay changes how a stop *looks*, never whether you can play it.

---

## 4. Exercise types

Ten kinds. All work without audio. Each specifies interaction, data, scoring and — the part that
actually matters at 119-language scale — **what happens when the data isn't there**.

Every exercise resolves to one of three outcomes: `.correctFirstTry`, `.correctAfterRetry`,
`.incorrect`. Feedback is always **icon + word + colour**, never colour alone (`DESIGN.md` §1.5),
and the incorrect state uses `CU.C.warning` amber with "Actually…" — never red, never "Wrong".

---

#### E1 · Glyph drill — `.glyphRecognition`

**Interaction.** One large character. Four romanisations. Tap one. Also runs in reverse
(`.glyphRecall`: show the romanisation, pick the character from four) — the factory alternates so a
row is met both ways.

**Data.** `WritingScript.rows[].chars` → `{ c, r }`.

**Distractors.** Three other characters, preferring the **same row** (visually and phonetically
confusable — か/が, ま/も), topped up from adjacent rows. Never from a different script.

**Scoring.** Standard. Item key `c:<scriptId>:<char>`.

**Fails gracefully.** No script → the exercise kind is simply absent from the course's capability set
and the factory never emits it. Latin variant → replaced by E1-L below.

#### E1-L · Letter and sound (Latin variants)

Show `Ñ ñ`; choose *"enye, 'ny' as in canyon"* from four descriptions. Distractors: other
`latinExtras` entries from the same variant first, then from other variants, filtered to avoid
descriptions that are string-identical (several variants share "stressed a"). Also emits the
**spelling-choice** variant: a real lexicon word rendered four ways with the diacritic moved or
dropped. Fails gracefully: variant has 0 chars → not emitted; the course uses E10 tip-recall instead.

---

#### E2 · Word → meaning — `.wordToMeaning`

**Interaction.** Native word large (plus `roman` beneath, *only* while the leg is at the Learned
tier and only when `LexWord.showsRoman`). Four English glosses. Tap.

**Data.** `LexWord`.

**Distractors.** Three glosses from the **same category** first (all categories have ≥3 other words),
falling back to any word in the lexicon. Verified: no duplicate glosses exist, so this is always
unambiguous.

**Scoring.** Standard. Item key `w:<native>|<english>` — which is already `LexWord.id`.

**Fails gracefully.** Cannot fail. Every course has 50 words. This is the floor exercise the factory
falls back to when anything else is unavailable.

#### E3 · Meaning → word — `.meaningToWord`

The reverse, and materially harder for non-Latin scripts because the four options are all native
text. **The options show romanisation at Learned tier and hide it at Polished and above.** That one
rule is most of the difficulty ramp in the game and costs nothing to build.

Distractors: same-category words, preferring ones that **start with the same character** in the
native script (real confusion, not noise).

---

#### E4 · Build the word — `.tileAssembly(.word)`

**Interaction.** English gloss at the top, a shuffled row of syllable/character tiles below, empty
slots above them. Tap a tile to place it, tap a placed tile to take it back. Check button enables
when all slots are filled.

**Data.** In priority order:
1. `roman` split on `-` and whitespace → syllable tiles (**107 of 119 lexicons**, median 43 of the
   50 words qualify).
2. If the roman has <3 chunks but the `native` has ≥4 characters, split `native` by grapheme cluster
   → character tiles. This is the *good* variant for scripts: it drills spelling, not just reading.
3. If the native is multi-token (7–14 words per lexicon), split on spaces → word-order tiles.

**Distractor tiles.** Add exactly **2 decoy tiles** taken from other words' syllables in the same
lexicon (never random letters). Slot count equals the true tile count, so decoys are visible as
leftovers — that's the puzzle.

**Scoring.** All-or-nothing on Check. On failure the wrong tiles shake once (Reduce Motion: they
recolour), the correct assembly is shown, and the item requeues.

**Fails gracefully.** A word producing <3 tiles is never selected. Chinese only has 9 qualifying
words — the factory notices the shortfall via the capability set and shifts that stop's budget to E5
and E6. No course is ever short of exercises; the mix just differs.

#### E4-P · Build the phrase — `.tileAssembly(.phrase)`

Same interaction over a whole phrase's tokens. **Only 29 of 114 languages** have ≥2 phrases with ≥3
tokens (CJK and Thai don't use spaces), so this is strictly a bonus kind, gated by the capability
set, and it appears inside Read the room stops rather than teaching stops.

---

#### E5 · Match up — `.matchPairs`

**Interaction.** A 5×2 grid: five native words on the left, five English on the right, shuffled. Tap
one, tap its partner. Correct pairs snap together and fade to a settled state; a wrong pair flashes
amber and both deselect. Continues until all five are matched — **it cannot be failed**.

**Data.** Any five words already introduced in this leg or earlier.

**Scoring.** Miles for the set, reduced by the number of mis-taps (floor: half). Each word's memory
is updated `passed: true` only if it was matched with no mis-tap.

**The timer question.** `DESIGN.md` §4.2 is unambiguous: *"No timed multipliers, no countdown timers.
Etiquette recall under a clock trains panic."* We honour that. Match up shows an **elapsed
stopwatch**, not a countdown; it can only earn a small "new best" bonus, never take anything away,
and there is no fail state at any duration. `hideTimers` in settings removes the readout entirely.
This is the one place the brief's "against a timer" is deliberately softened, and it is the right
call for this app.

**Fails gracefully.** Needs 5 known words; before that many exist (stop 1), the factory emits a
3-pair version. Never fewer than 3.

---

#### E6 · Transliteration read — `.transliterationRead`

**Interaction.** Native word, no gloss. Four romanisations, all plausible. Pick the one that says it.

**Data.** `LexWord.native` / `.roman`.

**Distractors.** The three romanisations in the lexicon with the **smallest Levenshtein distance** to
the true answer — so they differ by a vowel or a doubled consonant, not by being obviously another
word. This is the exercise that actually teaches a script, because it forces character-level reading
rather than word-shape recognition.

**Fails gracefully.** Meaningless when `native == roman` (Latin languages — `LexWord.showsRoman`
already models this). For those courses it is replaced by the **spelling-choice** variant of E1-L, or
by E8 typing.

---

#### E7 · Odd one out — `.oddOneOut`

**Interaction.** Four words. One doesn't belong. Tap it. Framed **situationally, not taxonomically**:
*"Three of these you'd say at a market. One you wouldn't."* — never "which is not in the shopping
category", which teaches the app's taxonomy rather than the language.

**Data.** `LexCategory` on `LexWord`, plus `LexCategory.title` for the framing copy.

**Construction.** Three from one category + one from a category with a *distant* meaning (emergency
vs food is a good pair; time vs numbers is a bad one — they'd argue). Ship an explicit
`confusablePairs` deny-list in the factory: numbers↔time, directions↔survival never oppose each other.

**Scoring.** Standard, but this one grades *four* item keys at once with a light touch: on a correct
answer all four words get a `passed: true` review; on a wrong answer nothing is demoted (the mistake
is about categories, not about the words).

**Fails gracefully.** Cannot fail — every course has 8 populated categories.

---

#### E8 · Type it — `.typedRecall`

**Interaction.** English gloss, a text field, a hint chip that reveals the first character (costs the
first-try bonus but not correctness). Keyboard is the system keyboard; the field is
`.autocorrectionDisabled()`, `.textInputAutocapitalization(.never)`.

**Data.** For Latin-script languages: type the `native`. For non-Latin: type the `roman` — we never
demand a Devanagari keyboard.

**Matching (be generous, this is recall not spelling):** compare after
`folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)`,
stripping `-`, `'`, `’` and all whitespace runs. Exact match → correct. Levenshtein ≤1 on a string
of ≥4 characters → **correct, with an "Almost — it's *dziękuję*" note**. Levenshtein ≥2 → incorrect.

**Fails gracefully.** Only emitted at Polished tier and above, and never for a word whose roman is
under 3 characters (typing "go" proves nothing). If a stop's word set has no qualifying word, the
slot becomes E3.

---

#### E9 · Read the room — `.situation`

The signature exercise. Full design in §8. Two beats: *what do you say* → *what do you do while you
say it*. Data: `Phrase.context`, `Country.greeting.note`, `gestures`, `taboos`,
`etiquetteChecklist`, `tipping`.

---

#### E10 · Numbers pad — `.numeralDrill` (and tip-recall)

**Interaction.** A numeral — `7` — in a large plate. Four native number words. Tap. The reverse mode
shows the native word and offers a keypad of digits 0–9 to tap.

**Data.** The numbers category, verified to be exactly `one…ten` in all 119 lexicons.

**Why it earns a slot.** Numbers are 20% of every lexicon and the single most useful thing a
traveller can actually *use* on day one (prices, platforms, room numbers, "two, please"). A dedicated
numeral drill is measurably better than treating "seven" as just another vocabulary word, and it is
the only exercise where the prompt needs no language at all.

**Extension for the Money leg:** a **price tag** variant — a market stall, a written price in the
country's `currencySymbol`, and the question "what do you say to ask for two?" using the numbers plus
the shopping words. Only where the shopping category has a "how much" word (most lexicons do); gated.

**Tip-recall** shares this kind's slot for Latin-only courses: the 4 `pronunciationTips` become
true/false or 4-way items. Distractor tips come from *other* languages, which is fair because they
are specific and contradictory ("v sounds like f" vs "v sounds like w").

---

### 4.1 The capability set — how the factory never emits an impossible exercise

`CourseBuilder` computes this **once per course**, at build time, and every stop's exercise budget is
allocated against it:

```swift
struct CourseCapabilities: Hashable {
    var scripts: [WritingScript]        // may be empty
    var latinVariant: LatinVariant?     // may have zero chars
    var tileableWords: Set<String>      // LexWord.id with >= 3 tiles
    var typeableWords: Set<String>      // roman length >= 3
    var phrasePool: [AttributedPhrase]  // see §8.2
    var countryIds: [String]            // for Borders + situation settings
    var kinds: Set<ExerciseKind>        // the derived truth
}
```

Rule for the engine agent: **`ExerciseFactory` must never construct an exercise whose kind is absent
from `capabilities.kinds`.** Every stop template is expressed as an ordered list of *preferences*, and
the factory walks it, skipping unavailable kinds, until the slot count is filled. E2 (word→meaning)
is the guaranteed backstop and is always last in every preference list. This is what makes 119
courses work without 119 special cases.

### 4.2 Stop templates

A **teaching stop** with 4 new words — 4 present cards, 11 graded slots, ~3 minutes:

| # | Kind | Content |
|---|---|---|
| — | present | word 1 (native, roman, gloss, category icon, matching pronunciation tip if any) |
| 1 | E2 | word 1 |
| — | present | word 2 |
| 2 | E2 | word 2 |
| 3 | E5 | match up: words 1–2 + 3 known |
| — | present | words 3, 4 |
| 4 | E3 | word 3 |
| 5 | E2 | word 4 |
| 6 | E6 / E4 | word 1 or 2 |
| 7 | E4 | word 3 |
| 8 | E3 | word 2 |
| 9 | E7 | this leg's category vs a distant one |
| 10 | E2 | **a word already answered correctly this session** |
| 11 | E2 / E10 | **a word at mastery ≥ 0.6** |

Slots 10 and 11 are the *end on a high* rule (§5.5) and are non-negotiable.

**Script stop** (6 characters): present the row (label, note, and the script's `learnFirst` on the
first stop only) → E1 ×4 → E1-reverse ×2 → E5 pair-match of the 6 → "spot the character" (which of
these four characters appears in *ありがとう*?) ×2 → 2 closers.

**Checkpoint** (12 items, no new material): 4 × E2/E3 spread over the leg, 2 × E6, 2 × E4, 1 × E5,
1 × E7, 2 closers. At Polished tier the E2s become E3s and the E4s become E8s.

**Departure** (20 items): 2 from every leg, weighted toward the lowest-mastery items, ending with the
five words the user has got right most often — you finish your course by getting everything right.

---

## 5. Progression and feel

### 5.1 What we take from Duolingo, and what we refuse

**Taken, because it works:**
- A visible path with a cursor on it. You always know where you are and what's next.
- Short sessions that end with a summary and a number going up.
- Wrong answers requeue inside the session, so you leave having got it right.
- A daily habit hook and a streak.
- Progressive difficulty on the same content instead of endless new content.
- Match-up and tile assembly as interaction types. They're good; they're also not owned by anyone.

**Refused, explicitly:**
- **Hearts / lives.** Gating learning behind a resource you have to wait for or pay for is the
  purest dark pattern in the category, and it is incompatible with an app whose stated personality
  "never scolds, never guilts, never manufactures anxiety". **There are no hearts, no energy, no
  currency to run out of.** A stop cannot be failed. Wrong answers make a stop *longer*, not lost.
- **Countdown timers and timed multipliers.** Already banned by `DESIGN.md` §4.2. See E5.
- **Streak-loss guilt.** The existing streak, with its two freezes and its deliberately de-fanged
  copy, is reused unchanged. No "your streak is in danger", no flame going grey with a sad face.
- **Push notifications.** Onboarding is specified as "zero permission prompts" and we are not
  breaking that for a nag. An opt-in reminder, buried in Settings, off by default, prompted *never* —
  is a future option, not v1.
- **Leaderboards and leagues.** The app has no accounts, no network and no social graph. Good.
- **A second XP currency.** The game awards **Miles**, the currency already in the app. Playing the
  language game levels up the same traveller, feeds the same rank, unlocks the same badge families.
  One economy.
- **Fake urgency of any kind** — no "double XP for the next 15 minutes", no chests, no gems.

### 5.2 Miles

Add to `Miles` (in the game's own file, as an extension — do not restructure the existing enum):

```swift
extension Miles {
    static let wordCorrectFirstTry  = 6
    static let wordCorrectRequeued  = 2
    static let stopComplete         = 15
    static let stopPerfectBonus     = 10   // every graded item right first try
    static let checkpointPass       = 30
    static let situationPass        = 25
    static let legLearned           = 60
    static let legPolished          = 40
    static let legFluent            = 60
    static let departure            = 250  // deliberately equal to Miles.sealed
    static let warmUpDone           = 20
    static let matchNewBest         = 5
}
```

`Miles.comboMultiplier` is reused as-is for per-answer awards. Combo breaks silently; the chip fades.
Nothing shatters.

**Anti-grind, reusing the pattern already in `ProgressStore.milesAreFree`:** replaying a stop whose
items are all at mastery ≥ 0.8 pays **25%**. The exploit is removed rather than policed, exactly as
the existing code comment says.

### 5.3 The three tiers per leg

| Tier | Earned by | What changes |
|---|---|---|
| **Learned** | every stop in the leg completed + checkpoint passed | — |
| **Polished** | replay the checkpoint in Polish mode at ≥90% first-try | romanisation hidden in options; E2→E3; E4→E8 |
| **Fluent** | replay in Fluent mode at 100% first-try | English gloss hidden where a native prompt exists; nearest-neighbour distractors only; typing required |

**Tiers, once earned, are permanent.** This is not a whim — `CountryProgress` already states the
principle in a comment: *"A stamp, once earned, is permanent — it records 'I learned this', not 'I'd
pass right now'."* We follow the house rule. Live memory decay is shown *separately*, as a soft
"worth a look" dot on the stop node, and it drives what the warm-up offers. It never takes a tier
away and it never re-locks anything.

Path visual: leg header shows a small three-pip tier indicator. Fluent legs get the gold token
(`CU.C.gold`) — gold is reserved for Sealed and Rank in this app, and a Fluent leg is exactly that
class of achievement, so the reservation holds.

### 5.4 Session shape

- **Teaching stop:** 11 graded items + 4 present cards ≈ **2.5–3.5 min**.
- **Checkpoint:** 12 items ≈ 3 min. **Departure:** 20 items ≈ 5 min.
- **Warm-up:** 5 items ≈ 90 seconds. Deliberately short — it must be doable in a queue.
- Hard cap: no session exceeds 20 graded items. If requeues push the queue past 24 total, the engine
  stops requeueing and lets the remaining misses go to the review pool instead. A stop that won't end
  is worse than a stop you didn't ace.

### 5.5 The end-on-a-high rule

Three mechanisms, all in `SessionEngine`:

1. **The last two graded slots** of every stop are filled from items the user already answered
   correctly *in this session*, or failing that, from items at mastery ≥ 0.6. You always leave on a
   correct answer.
2. **Requeued items are never last.** A requeue is inserted 3 positions ahead, or immediately before
   the reserved closers if fewer than 3 remain — never after them.
3. **The summary leads with what was earned**, not with what was missed. Missed items appear under a
   heading that promises a return ("These come back in the warm-up"), mirroring the existing quiz
   results screen, which already gets this right.

### 5.6 End-of-stop summary

One screen, on the course's accent gradient, matching `QuizRunner.resultsView` structure so it feels
like the same app:

- Accuracy ring (first-try percentage), the single bounce this screen is allowed to spend.
- `+N miles`, and `+M` if a level-up happened (routed through the existing `Celebration` layer).
- **Words strengthened: 4** — with the four word chips, each showing a small strength bar. This is
  the screen's best idea: it makes the invisible memory model visible and it is *true*.
- **"Worth remembering"** — one line, drawn in priority order: the pronunciation tip matching a word
  in this stop → the `context` of a phrase seen → the script's `learnFirst` → the lexicon `note`.
  Never generic praise.
- Next-stop preview: name and kind, with the leg's progress arc.
- Two buttons: **Continue** (primary) and **Done** (secondary). Continue starts the next stop
  immediately without going back to the path — this is the single biggest driver of a second session
  and costs nothing.

### 5.7 What "finished" looks like

Passing Departure fires the app's existing hero moment. Per `DESIGN.md` §4.3 the passport-stamp press
is reserved for Stamped and Sealed — a completed language course is precisely that weight of event,
so it reuses the same sequence with a **visa** rather than a round stamp:

- A **Language visa** page is added to the passport book: the language's native name in its own
  script, large; the English name; the date; and a row of every flag the language opens
  ("This visa is good in 22 countries"). Sealed-gold border if every leg reached Fluent.
- A `ProgressStore.Celebration.Kind.visa(String)` case is added and the existing `CelebrationLayer`
  handles it. Confetti fires **once per language visa**, consistent with the existing "once per
  country stamp" rule.
- New badges (Integration agent owns `Badges.swift`):
  `first-words` (finish any leg), `new-alphabet` (finish a full script track), `visa` (one course
  finished), `polyglot` (three courses finished), `native-hand` (any leg to Fluent),
  `still-there` (complete a warm-up 30 days after a course's last stop — the badge that rewards
  actually remembering, which no competitor gives you).

### 5.8 The reason to come back tomorrow

Pinned at the top of the path, above the cursor:

- **Warm-up · 5 items** — available once per day, built by `WordScheduler` from the most-decayed
  items across *all* of the user's courses (not just the active one), 70% due / 30% recent. Awards
  `Miles.warmUpDone`, touches the existing streak, and refreshes at local midnight via the existing
  `DayIndex.today()`.
- When nothing has decayed yet (day 1–3), the warm-up card instead offers **"Yesterday's stop, harder"**
  — the previous stop replayed one tier up. Never an empty card, never a fake-due item.
- The path itself carries the second hook: decayed stops grow a small hollow dot. Three or more and
  the course header reads *"A few stops have faded"* with a one-tap **Refresh** that builds a
  10-item session across them. Stating a fact, not applying pressure.

---

## 6. Spaced repetition — reusing what's already there

**We do not build a second memory system.** `ModuleMemory` in `Progress.swift` already models exactly
what we need and is already tuned, tested and understood by the rest of the app:

```swift
recall = exp(-days / strength)          // strength ladder [10, 20, 45, 90, 180] days
review(passed:) → one rung up, or exactly one rung down. Never to zero.
```

### 6.1 How it applies to language items

- `typealias ItemMemory = ModuleMemory` — the same type, verbatim. No copy, no fork.
- One dictionary per course: `memory: [String: ItemMemory]`.
- **Item keys**, stable and human-debuggable:

| Item | Key |
|---|---|
| word | `w:<LexWord.id>` → `w:ありがとう\|thank you` |
| character | `c:<scriptId>:<char>` → `c:hiragana:あ` |
| phrase | `p:<countryId>:<native>` |
| tip | `t:<code>:<index>` |

- A word gets **one** `review(passed:)` per session, on its **first** grading in that session.
  Requeues do not double-demote, and a match-up that touches five words does not inflate five rungs
  in a stop that also drilled two of them. `SessionEngine` holds a `graded: Set<String>` for this.
- Placement seeds at `strength: 20, lastReviewed: now` (§2.2).

### 6.2 Due-ness

A single derived rule, no second scheduler:

```swift
func isDue(_ m: ItemMemory, at now: Date = Date()) -> Bool { m.mastery(at: now) < 0.65 }
```

Because `mastery = exp(-days/strength)`, `0.65` means **days > 0.43 × strength**:

| strength | 10 | 20 | 45 | 90 | 180 |
|---|---|---|---|---|---|
| due after | 4.3 d | 8.6 d | 19 d | 39 d | 77 d |

That is the right shape for a trip-horizon app: a word you just met returns within the week; a word
you've hit five times returns in a season.

### 6.3 What it drives

1. **Warm-up composition** — sort due items by mastery ascending, take 3–4, plus 1–2 random items at
   mastery ≥ 0.7 (so the warm-up isn't purely a list of your weaknesses; this is the same 3-review /
   2-fresh instinct as the existing `DailyChallengeView`, which the daily challenge already gets right).
2. **The faded dot** on a stop node: shown when the mean mastery of that stop's items < 0.5.
3. **Leg strength arc** on the leg header: mean mastery across the leg's items.
4. **Course strength** in the header: mean across all items *that have a memory entry* — never
   counting unmet words as zero, because a 4%-strength readout on a course you're 3 stops into is a
   lie that makes people quit.

### 6.4 What stays separate

The existing 3-box `ReviewCard` queue stays exactly as it is and remains the culture quiz's
mechanism. Language items never enter `reviewQueue`. Two systems, two domains, zero interaction —
stated here so nobody "helpfully" merges them.

---

## 7. Persistence

### 7.1 The decoder problem, stated precisely

Swift's **synthesized** `init(from:)` calls `decode(_:forKey:)` for every non-optional property. A
property default value is **not** consulted; a missing key throws `.keyNotFound`. And
`ProgressStore.init` does:

```swift
if let d = try? Data(contentsOf: url), let p = try? JSONDecoder().decode(UserProgress.self, from: d) {
    data = p
} else {
    data = UserProgress()          // ← silently wipes everything
}
```

So **adding one non-optional field to `UserProgress` would erase every existing user's progress on
next launch, with no error shown.** This is the single highest-risk change in the whole feature.

### 7.2 The rule we follow instead

**Exactly one key is added to `UserProgress`, and it is Optional:**

```swift
// UserProgress — the ONLY change to this struct.
var language: LanguageProgress? = nil
```

Optional properties are decoded with `decodeIfPresent` by the synthesized decoder, so a missing key
yields `nil` and **every existing save file still decodes, unchanged**. No other field is added,
removed, renamed or reordered.

**Everything else nests inside `LanguageProgress`, which hand-writes its decoder** so that adding
fields *later* is also free:

```swift
struct LanguageProgress: Codable, Hashable {
    var courses: [String: CourseProgress] = [:]   // language code → progress
    var activeCourseId: String? = nil
    var lastWarmUpDay: Int? = nil
    var warmUpsDone: Int = 0
    var hideTimers: Bool = false
    var schemaVersion: Int = 1

    init() {}

    // Hand-written on purpose: every key is optional-with-default, so a file written by
    // any past or future version decodes into a valid value. Never make this synthesized.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        courses        = try c.decodeIfPresent([String: CourseProgress].self, forKey: .courses) ?? [:]
        activeCourseId = try c.decodeIfPresent(String.self, forKey: .activeCourseId)
        lastWarmUpDay  = try c.decodeIfPresent(Int.self,    forKey: .lastWarmUpDay)
        warmUpsDone    = try c.decodeIfPresent(Int.self,    forKey: .warmUpsDone) ?? 0
        hideTimers     = try c.decodeIfPresent(Bool.self,   forKey: .hideTimers) ?? false
        schemaVersion  = try c.decodeIfPresent(Int.self,    forKey: .schemaVersion) ?? 1
    }
}

struct CourseProgress: Codable, Hashable {
    var code: String = ""
    var startedAt: Date = Date()
    var lastPlayed: Date? = nil
    var memory: [String: ItemMemory] = [:]      // ItemMemory == ModuleMemory
    var stops: [String: StopRecord] = [:]       // stop id → record
    var legTier: [String: Int] = [:]            // leg id → 0 learned / 1 polished / 2 fluent
    var unlockedLegs: Int = 1                   // placement can raise this
    var departureAt: Date? = nil
    var fluentAt: Date? = nil
    var totalAnswered: Int = 0
    var totalCorrect: Int = 0
    var bestCombo: Int = 0
    var bestMatchSeconds: Double? = nil
    // + the same hand-written init(from:) pattern, every key decodeIfPresent-with-default.
}

struct StopRecord: Codable, Hashable {
    var completions: Int = 0
    var bestFirstTryPercent: Int = 0
    var lastCompleted: Date? = nil
    var tierPlayed: Int = 0
    // + hand-written init(from:)
}
```

`ModuleMemory` is already `Codable` and is reused untouched.

### 7.3 Two extra safety requirements

1. **Stop silently wiping progress.** `ProgressStore.init` must, on decode failure, copy the
   unreadable file to `etiqo-progress.corrupt-<timestamp>.json` before falling back to a fresh
   `UserProgress`. Three lines, and it converts a catastrophic silent bug into a recoverable one.
   (Integration agent, in `Progress.swift`, coordinated with the Engine agent's one-line addition.)
2. **A fixture round-trip check.** Commit `Etiqo/Resources/Fixtures/progress-v0.json` — a real
   pre-game save with countries, badges, streak and review queue. The DEBUG self-check (§10.3) must
   decode it and assert: every pre-existing field survives, `language == nil`, and re-encoding then
   re-decoding is stable. **If this check fails, the build is broken, regardless of what else works.**

### 7.4 Size

Worst case per course: 50 words + 114 characters + ~12 phrases ≈ 176 memory entries ≈ 25 KB of JSON,
plus ~50 stop records. Ten courses ≈ 250 KB. Fine for a single atomic write, which is what the store
already does. No change to the persistence mechanism.

---

## 8. The culture mechanic — "Read the room"

This is the one thing no other language app can build, because no other language app is sitting on
200 countries of etiquette rules keyed to the same languages.

### 8.1 The idea

Duolingo grades *translation*. Read the room grades **pragmatics**: the right words, at the right
moment, with the right body. Every beat of it comes from data Etiqo already ships.

**Beat one — what do you say.**

> **A bakery in Lyon, just after eight.**
> The woman behind the counter looks up as you come in.
>
> ○ Bonjour  ○ Bonne nuit  ○ Salut  ○ Au revoir

Correct: `Bonjour`. The teaching line on reveal is the phrase's own `context` field, verbatim:
*"Your first word in any French shop — going in without it is the classic tourist mistake."*

**Beat two — and what do you do while you say it.**

> ○ Meet her eye and nod, hands out of your pockets
> ○ Wave from the door
> ○ Reach across the counter to shake her hand
> ○ Nothing — just point at what you want

Options are built from the country's real `gestures` and `greeting.note`; wrong options are *real
gestures with real meanings*, so the reveal teaches something either way ("Beckoning with a single
crooked finger reads as summoning an animal — avoid it entirely").

That two-beat structure is the mechanic. It is unmistakably a game — four options, tap, instant
feedback, miles — and it is unmistakably *this app*.

### 8.2 Phrase attribution — how a phrase is assigned to a language

This is the hard engineering problem behind the mechanic, and it must be right: Belgium's phrase
list is `"Goedendag / Bonjour"`, South Africa's mixes three languages, Sri Lanka's Sinhala list ends
with a Tamil phrase. Teaching a Dutch learner a French phrase would be worse than shipping nothing.

**`PhraseAttribution.pool(for languageCode:)`, three rules in order — measured, not guessed:**

1. **Monolingual country** — the country has exactly one `languageRef`. Every phrase belongs to it.
   (120 of 200 countries.)
2. **Script match** — the language has `scriptIds`, and the phrase's `native` contains at least one
   scalar in that script's Unicode block. Cleanly separates Sinhala from Tamil, Hindi from English.
3. **Lexicon token overlap** — Latin-script language in a multilingual country: the phrase belongs if
   any token (≥3 characters, case-folded, punctuation-stripped) of its `native` **or** `roman`
   appears in that language's 50-word lexicon token set.

Rule 3 is precise in practice, not fuzzy. Measured on South Africa: it correctly claims *Sawubona,
Ngiyabonga, Ngiyacela, Uxolo, Hamba kahle* for Zulu, and correctly rejects *Howzit, Lekker,
Sharp sharp*.

**Measured coverage across all 123 codes:**

| phrases attributed | 20+ | 8–19 | 4–7 | 1–3 | 0 |
|---|---|---|---|---|---|
| languages | 7 | 21 | 78 | 8 | 9 |

Only 9 codes get nothing — `aramaic`, `berber`, `chibarwe`, `fiji-hindi`, `hiri-motu`, `kalanga`,
`latin`, `new-zealand-sign-language`, `quechua` — and 4 of those have no lexicon and are not courses
at all. So **110 of 119 courses get real Read the room content**, and 106 get four or more.

**The Unicode block table** (rule 2) — implement exactly this, do not try to derive it from the
sampled `chars`, which cover only 19–51 characters and would miss most real text:

| scriptId | ranges |
|---|---|
| hiragana | 3040–309F |
| katakana | 30A0–30FF |
| kanji, hanzi | 4E00–9FFF, 3400–4DBF |
| hangul | AC00–D7AF, 1100–11FF, 3130–318F |
| cyrillic_ru, mongolian_cyr | 0400–04FF |
| greek | 0370–03FF |
| arabic | 0600–06FF, 0750–077F, FB50–FDFF |
| hebrew | 0590–05FF |
| thai | 0E00–0E7F |
| lao | 0E80–0EFF |
| devanagari | 0900–097F |
| bengali | 0980–09FF |
| tamil | 0B80–0BFF |
| sinhala | 0D80–0DFF |
| khmer | 1780–17FF |
| burmese | 1000–109F |
| amharic | 1200–137F |
| georgian | 10A0–10FF, 1C90–1CBF |
| armenian | 0530–058F |

### 8.3 Building a Read the room stop

Three scenes + a recap + a closer. Per scene:

- **Setting** — generated from the phrase's own country: `capital` or a named setting from the
  phrase's `context` if it contains one, plus the leg's theme. A food-leg scene is a restaurant, a
  shopping-leg scene is a market. Copy is written by the builder from a small set of templates
  keyed on `LexCategory` and the phrase's context — **never** a bare "Situation 1".
- **Beat one options** — the correct phrase plus 3 other **real phrases from the same language**,
  chosen for being right in a *different* situation (a farewell as a distractor for a greeting).
  This is why the mechanic teaches: every wrong answer is a real thing you'd say somewhere else.
- **Beat two options** — the correct behaviour drawn from, in order: the country's `greeting.note`
  (always present, always physical), a matching `etiquetteChecklist` line, or the `tipping` line for
  money scenes. Distractors: the country's `gestures`, preferring `warning: true` ones, plus
  behaviours drawn from a **different** country in the same continent — never invented.
- **Reveal** — the `context` line, attributed with the country's flag and name. When the phrase came
  from a country the user has a Stamp for, add a small "you've been briefed on this" tick. Nice
  cross-feature moment that costs one lookup.

Scoring: each beat is a normal graded item. Beat two is worth the same as beat one — the behaviour
matters as much as the word, and the app should say so with its economy.

**Fails gracefully.** Pool < 3 phrases → build 2 scenes, or 1. Pool = 0 → the situation stop is not
generated at all, and its slot in the leg is replaced by an extra checkpoint-style mixed stop; the
path is shorter and nothing looks broken. Pool has phrases but the country has no usable gesture data
(never happens — all 200 have 3+) → beat two falls back to a `etiquetteChecklist` 4-way.

### 8.4 "One language, many borders" — the second unique stop

For the 26 languages spoken in more than one country. One stop, late in the course (after leg 6):

> **You know how to say hello. Now: where are you?**
> `Merci` lands the same everywhere. The rest doesn't.
>
> *Which of these is true in Morocco but not in France?*

Built from the same phrase across countries plus each country's `greeting.note`, `cultureProfile`
deltas (the app already computes contrast in `ContentStore.mostContrasting`) and one `rules` entry
per country. For Spanish that's Spain vs Mexico vs Argentina; for Arabic, 25 countries; for English,
61. This is content nobody else has, generated free from data already in the bundle.

Gated to `countryIds.count >= 2`; simply absent for the other 93 languages, where the Read the room
stops are all from the single country anyway — which is correct, not a limitation.

### 8.5 The collectible

Every scene cleared adds a **custom card** to the course's *Customs* deck, shown on the path and on
the language visa: the phrase, the context line, and the flag. Twelve to eighteen cards per course.
It's a small thing that makes the culture content feel like something you're accumulating rather than
something you're being quizzed on — and it reuses the passport/collection instinct the app is
already built around.

---

## 9. Visual and interaction design notes

The UI agent owns the pixels, but these are constraints, not suggestions.

**The path.** A vertical scroll with a hand-drawn-feeling route line (a `Path` with a gentle sine
offset, ±28pt, 5 stops per full period), stop nodes alternating left and right of centre. Leg headers
are full-width "station" bands in the course's accent gradient with the leg name, tier pips and
strength arc. The cursor stop is larger (72pt vs 56pt), has the accent ring and a single
`START` pill. Locked stops are `CU.C.surface3` with a hairline, no padlock iconography shouting at
you. **No per-node entrance animation on scroll** — `DESIGN.md` §4.2 bans it and a 50-node path is
exactly the case it bans it for.

**Motion budget.** Bounce is spent three times per session: correct answer, stop-complete ring, and
the summary's miles counter. The visa press is the hero moment and reuses the existing stamp
keyframe sequence. Everything else is `CU.A.snappy` or `CU.A.smooth`. Reduce Motion: keep durations,
drop translation/scale/rotation, replace the tile "shake" with a colour change.

**Haptics.** Strictly the existing budget: `.select` on option tap, `.success` on correct,
`.warning` (never `.error`) on incorrect, `.soft` on tile place, `.impact(.medium)` on stop complete,
`.celebrate` once on visa. Nothing else. All through `Haptics` so the settings toggle works.

**Typography for native text.** The app's `Font.cuDisplay` family uses `design: .rounded`, which has
**no coverage for Devanagari, Khmer, Amharic, Thai and most non-Latin scripts** — SwiftUI will fall
back and the result is inconsistent weight and vertical rhythm. Rule: **native-script text uses
`.system(size:weight:)` with the default design**; only Latin UI chrome uses `.rounded`. Provide one
helper and use it everywhere native text is rendered:

```swift
extension Font { static func nativeText(_ size: CGFloat, _ w: Font.Weight = .semibold) -> Font {
    .system(size: size, weight: w)   // NOT .rounded — no non-Latin coverage
} }
```

**Right-to-left.** Arabic and Hebrew (`WritingScript.isRightToLeft`, 30 countries reference Arabic).
Apply `.environment(\.layoutDirection, .rightToLeft)` **only to the native-text container** — the
character grid, the tile tray and the assembled slots. The player chrome, the progress bar and the
buttons never flip. Tile assembly in RTL fills right-to-left; get this wrong and Arabic is unplayable.

**Dynamic Type.** Native glyphs are the content, so they scale, but with a floor: character tiles
never render below 22pt and the grid drops from 5 columns to 3 at accessibility sizes. Option rows
already handle multi-line via `QuizOptionRow` — reuse that component's approach rather than
re-inventing it.

**VoiceOver.** Every native string gets `accessibilityLabel("\(native), \(roman)")` — the existing
`charGrid` already does this, follow it. Tiles announce position ("tile 3 of 5, ka"). The match grid
is a single accessibility container with a "select then select" hint. The path announces node state
("Stop 4, Eating, completed, worth reviewing").

**Colour.** Course accent = the representative country's palette. Correct = `CU.C.success`,
incorrect = `CU.C.warning`. Gold is only for Fluent legs and the sealed visa. Coral is only for
streak. These reservations are already stated in `Theme.swift` and the design spec; do not spend them.

---

## 10. File plan

Three agents, disjoint file sets. **The only files touched by more than one agent are listed under
Integration, and only the Integration agent may edit them.**

New files land under `Etiqo/` and are picked up automatically by the synchronized root group — **no
`project.pbxproj` edits, by anyone.**

### 10.1 Engine agent — `Etiqo/Core/Game/`

| File | Owns |
|---|---|
| `LanguageGameModels.swift` | **The contract.** `CourseKey`, `Course`, `Leg`, `Stop`, `StopKind`, `Exercise` (enum with associated payloads), `ExerciseKind`, `ExerciseTier`, `AnswerOutcome`, `SessionResult`, `ItemKey` helpers, `CourseCapabilities`. Pure value types. No SwiftUI beyond `Color`. **The UI agent reads this file and never edits it.** |
| `LanguageCatalog.swift` | Builds the 119 `CourseSummary` rows from `ContentStore`: name, native name, script chips, country list, representative country, "opens N countries". Sorting and search for the picker. |
| `PhraseAttribution.swift` | §8.2 — the three rules, the Unicode block table, `AttributedPhrase` (phrase + country + confidence). Pure, deterministic, unit-testable. |
| `CourseBuilder.swift` | §3 — builds the whole `Course` (legs, stops, order, distribution of script stops) from `Lexicon` + `[WritingScript]` + `LatinVariant?` + phrase pool. Deterministic, seeded by language code. Also `placement(for:depth:)`. |
| `ExerciseFactory.swift` | §4 — fills a stop's slots with concrete `Exercise` values: distractor selection, Levenshtein, tile splitting, capability gating, tier-driven variants. Seeded per stop so a replay reshuffles rather than becoming a different lesson. |
| `SessionEngine.swift` | `@Observable` runtime for one session: queue, current index, answer(), requeue rules, combo, miles tally, the end-on-a-high reservation, `SessionResult`. Knows nothing about views. |
| `WordScheduler.swift` | §6 — due-ness, warm-up composition, decay summaries per stop/leg/course. |
| `LanguageProgress.swift` | §7 — `LanguageProgress`, `CourseProgress`, `StopRecord`, hand-written decoders, `Miles` extension, and **all** mutating APIs as a `ProgressStore` extension: `startCourse`, `setActiveCourse`, `applyPlacement`, `finishSession`, `claimTier`, `completeWarmUp`, `recordVisa`. UI calls these; UI never writes `progress.data` directly. |

**Engine agent also makes exactly one edit outside its folder:** adding
`var language: LanguageProgress? = nil` to `UserProgress` in `Core/Progress.swift`. One line. Nothing
else in that file. Do it first and commit it, so the Integration agent can build on it.

### 10.2 UI agent — `Etiqo/Features/Learn/`

| File | Owns |
|---|---|
| `LearnHomeView.swift` | The tab root: course switcher chips, course header (flag, strength, tier pips), the warm-up card, the path scroll, the no-course empty state. |
| `CoursePathView.swift` | The route line, leg station headers, stop nodes, cursor, faded dots, scroll-to-cursor on appear. |
| `CoursePickerView.swift` | The 119-language picker, three bands, search — plus `PlacementView` (the three-button screen and the placement run's host). |
| `StopPlayerView.swift` | The `fullScreenCover` player: chrome, `StepBar`, close confirmation, combo chip, the feedback banner, the Continue button, and the switch that routes an `Exercise` to its view. |
| `ExerciseViews.swift` | The choice-family views: glyph, letter-and-sound, word→meaning, meaning→word, transliteration, odd-one-out, numeral, tip-recall. All share one `ChoiceGrid` built on the existing `QuizOptionRow` idiom. |
| `InteractiveExerciseViews.swift` | Match up (the 5×2 grid + stopwatch), tile assembly (tray, slots, RTL), typed recall (field, hint chip, lenient-match feedback). |
| `SituationView.swift` | Read the room: the scene card, beat one, beat two, the context reveal, the customs card add. Also the Borders stop. |
| `StopSummaryView.swift` | End-of-stop screen (§5.6) and the leg-complete / tier-claimed variants. |
| `LanguageVisaView.swift` | The Departure ceremony and the visa page itself (also rendered inside the passport book). |
| `LearnComponents.swift` | Shared small views: `StopNode`, `LegStationHeader`, `RouteLine`, `TierPips`, `StrengthBar`, `WordChip`, `TileButton`, `CustomsCard`, `CourseFlagChip`. |

### 10.3 Integration agent — existing files only

| File | Change |
|---|---|
| `EtiqoApp.swift` | The `Learn` tab and `TabLayout.learnReplacesPassport`. |
| `Core/Navigation.swift` | New routes (§1.2). |
| `Core/Progress.swift` | Corrupt-file backup in `init` (§7.3), and the `Celebration.Kind.visa` case. **Not** the `language` field — the Engine agent adds that. |
| `Core/Badges.swift` | The six new badges (§5.7). |
| `Design/Celebration.swift` | Rendering for `.visa`. |
| `Features/Passport/PassportView.swift` | A `VisaLeaf` page in the book, and — if `learnReplacesPassport` — the `Route.passport` entry. |
| `Features/Language/LanguageView.swift` | The "Learn \<language\>" button. |
| `Features/Today/TodayView.swift` | The one continue-your-course card. |
| `Features/Profile/SettingsView.swift` | Course reset (per course, with confirmation), `hideTimers` toggle. |
| `Core/Game/GameSelfTest.swift` *(new)* | §11. |

### 10.4 Sequencing

1. Engine agent adds the `UserProgress.language` line and lands `LanguageGameModels.swift` **first**.
   Both other agents are blocked on that file existing, and on nothing else.
2. UI agent builds against the models with a `Course.preview` fixture the Engine agent ships in the
   same file, so the two can run genuinely in parallel from hour one.
3. Integration agent goes last, but can do `Navigation.swift` and `Badges.swift` immediately.

---

## 11. Testing

There is **no test target**, and the `project.pbxproj` is hand-written — adding one is a real risk
for a first pass. So the primary mechanism is a DEBUG self-check, with a proper target as a stretch.

**`Core/Game/GameSelfTest.swift`**, run at launch in `#if DEBUG` and from a hidden Settings row,
printing a single pass/fail summary. It must assert:

1. **All 119 courses build.** For every lexicon code: `CourseBuilder.build` returns a course with
   ≥ 20 stops, every leg has ≥ 1 stop, no stop has 0 exercises, and stop ids are unique.
2. **Every exercise is fillable.** For every stop of every course, at every tier, the factory
   produces exactly the requested slot count, no exercise has fewer than 4 distinct options where
   4 are required, and **no option list contains the correct answer twice**.
3. **No kind escapes its capability set.** Assert `capabilities.kinds.contains(exercise.kind)` for
   every generated exercise across all 119 courses. This is the check that catches the whole class
   of "Chinese has 9 tileable words" bugs.
4. **Attribution sanity.** For every course, every attributed phrase either comes from a monolingual
   country, matches the script, or shares a lexicon token. Print the 9 zero-pool languages so the
   list stays honest as data changes.
5. **Persistence.** Decode `progress-v0.json`; assert all legacy fields survive and `language == nil`.
   Then round-trip a fully populated `LanguageProgress` and assert equality.
6. **Determinism.** Building the same course twice yields identical stop ids and ordering.
7. **Memory model.** 20 simulated sessions over 200 simulated days: no strength escapes
   `[10, 180]`, no mastery outside `[0, 1]`, no NaN.

**Manual test pass before calling it done** — five courses chosen to cover the shape of the data:

| Course | Exercises the hard case |
|---|---|
| **Japanese** | three scripts, 20 script stops, 23 tileable words, no spaces in phrases |
| **Arabic** | RTL layout, 25 countries, 130-phrase pool, the Borders stop |
| **Spanish** | Latin, sounds leg from `latinExtras`, 22 countries, largest Latin phrase pool |
| **Chinese** | the tile-assembly floor (9 qualifying words) — the capability set must absorb it |
| **Zulu** | attributed by token overlap only, 3 phrases, single country, no script |

And one behavioural check that matters more than any of the above: **start a course, play four
stops, force-quit mid-stop, relaunch.** No progress lost, no half-written session, path cursor
correct.

---

## 12. Deliberate non-goals

- **No audio, no TTS.** Not in v1. If it is ever added, the right shape is `AVSpeechSynthesizer` on
  the `native` string with the language's BCP-47 code, as an *optional* speaker button on present
  cards and reveals only — never as the prompt of an exercise, because voice coverage is uneven
  across these 119 languages and an exercise you can't hear is an exercise you can't answer. The
  entire game as specified works with the device on mute, and must keep doing so.
- **No grammar, no conjugation, no sentence construction.** We have 50 words and 6–8 phrases. An app
  that pretends to teach syntax off that would be lying.
- **No user-generated content, no accounts, no sync, no network.** The app is offline; this feature
  is offline.
- **No new content files.** Everything in this spec is generated from the three JSON files already in
  the bundle. If a later phase wants more words, the course structure absorbs a bigger lexicon
  without redesign (chunking is by count, not by hard-coded stops).

---

## 13. Open questions for the owner

1. **The tab.** Does Passport leave the tab bar (recommended, §1.1), or should Search go instead?
   One constant either way — but it changes what the app feels like it's *for*, so it's the owner's
   call, not ours.
2. **Naming.** "The Route", legs, stops, checkpoints, Departure, Language visa. Consistent with
   passport/stamps/miles. Confirm before the UI agent writes 60 strings against it.
3. **How many courses at once?** Spec allows several with a switcher. A stricter "one active course"
   is simpler and arguably kinder. Recommend allowing several; confirm.
4. **Fluent gold.** Gold is currently reserved for Sealed countries and Traveller Rank. This spec
   spends it on Fluent legs and the sealed visa. Acceptable, or should Fluent get its own colour?
5. **Reminders.** Confirmed out for v1 (no permission prompts). Worth revisiting only as an opt-in
   Settings row later.

---

## 14. Summary for the three agents

- 119 courses, all identically shaped, because all 119 lexicons are identically shaped.
- One path per course: 8 word legs, a script or sounds track woven through it, a Read the room stop
  per leg, a checkpoint closing each, one Departure at the end. 28–50 stops, 1.5–2.5 hours first pass,
  5–7 hours to Fluent, then a maintenance app forever.
- Ten exercise kinds, every one playable in silence, every one gated by a capability set computed
  once per course so no course ever tries to build an exercise its data can't support.
- No hearts, no countdowns, no guilt, no second currency. Miles, the existing streak, the existing
  memory model, the existing celebration layer.
- One optional new key on `UserProgress`, hand-written decoders underneath it, a corrupt-file backup,
  and a fixture test — because the one unrecoverable way to fail this feature is to wipe someone's
  200-country progress on launch day.
- And the thing that makes it Etiqo rather than a flashcard app: it grades what you *do* while you
  say the word, using 200 countries of etiquette the app already knows.

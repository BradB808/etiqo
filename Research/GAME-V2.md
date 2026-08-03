# Etiqo, Language Game v2 Specification

> **ADDED AFTER THIS SPEC WAS WRITTEN, READ IT BEFORE YOU BUILD ANY SCREEN.**
> The design phase could not reach Mobbin, which is behind a login. It has since been opened
> through the owner's own authenticated browser session and the reference screens were observed
> directly. The findings are in **`Research/REFERENCE-LANGUAGE-APPS.md`**.
>
> It is short and concrete: the exact anatomy of a graded exercise screen, the two grammar
> exercises this project is being asked to add captured in all three of their states, how
> difficulty is made *visible* in the chrome rather than hidden, the five-rung placement ladder,
> and an explicit list of what not to copy. Anywhere it contradicts the guesses made in this
> document about how a mature language app handles these problems, **the observed reference wins**,
> because this document was written without being able to see them.

> ## OWNER REQUIREMENT, ADDED LATE. THIS IS A HARD INVARIANT.
>
> > "Make sure the learning is an actual learning path, ie if it's not been taught yet you don't
> > get the question. Look at how fun the design for the Duolingo game is and make ours fun, but
> > also make sure it actually teaches you as well, in the right order."
>
> ### The invariant: nothing is graded before it is taught
>
> Every gradeable item, meaning every **word**, every **glyph**, every **grammar pattern** and
> every **phrase**, has exactly one **teaching moment**: a present card, a script row card, or a
> grammar teaching card. The rule is absolute:
>
> **An item may not appear as the correct answer to a graded exercise until its teaching moment
> has been shown, either earlier in the same stop or in a strictly earlier stop on the route.**
>
> This is not a preference and it is not a difficulty setting. A question about something never
> taught is not a hard question, it is an unanswerable one, and it teaches the learner that the
> app is guessing at them.
>
> ### Distractors are covered by it too
>
> A wrong option must also be drawn from **taught** items wherever the pool allows. An untaught
> distractor is worse than useless: it is either eliminated for free because the learner has never
> seen it, or it is picked in good faith and punished for something never covered. Where a pool is
> too thin to fill four options from taught items, prefer fewer options over untaught ones, and
> record why. The existing "odd one out" bug, where the odd word came from an untaught category,
> is exactly this failure and must not survive.
>
> ### The order has to be defensible
>
> "In the right order" means the route teaches in an order a teacher would defend:
>
> - **Script before the words that need it.** A learner cannot be asked to read a glyph in a word
>   before that glyph's row has been taught.
> - **Utility first.** The words a traveller needs in their first hour come before the ones they
>   need in their first week. Greetings and survival before shopping and time.
> - **A grammar pattern is taught immediately before the stop that uses it**, never after, and
>   never in a stop that also introduces six new words. One new idea at a time.
> - **Recognition before recall before production**, per item, spread across stops rather than
>   crammed into one.
>
> ### How this gets enforced, not just promised
>
> The self-test phase must add a **curriculum check** that walks every one of the 119 routes in
> order, maintains the set of items taught so far, and **fails the course** if any graded exercise
> anywhere references an untaught item as its answer, or uses an untaught distractor where a
> taught one was available. Report the count per language. This check is the acceptance criterion
> for the whole workflow: a course that fails it is not shippable.
>
> ### SECOND OWNER REPORT, AND IT ADDS A REQUIREMENT THE FIRST ONE DID NOT
>
> > "In the Japanese 'I'm sorry' card it tells me about I'm sorry then gives me the game, but then
> > next it gives me how to say no then asks me 'what's the next word missing' when we never
> > learned that. In Duolingo they teach you everything before they ask you a question on it, and
> > they do it with repetition as a way to learn."
>
> Same exercise as the Hello case: `clozeToken`. It is now confirmed twice, in two different stops,
> in the same course. Treat it as systemic rather than a one-off.
>
> **PRIORITY, STATED BY THE OWNER DIRECTLY: the linear rule is the important one.** Never asking
> about something the game has not taught comes first. Repetition below is the second-order
> improvement. If an implementation has to choose, or if time runs short, **enforce the linear
> rule completely and land repetition partially**, never the reverse. A course that repeats
> beautifully but still asks one unanswerable question has failed the actual requirement.
>
> **The secondary requirement is repetition.** "Taught before tested" is necessary and not sufficient. An
> item shown once on a card and then immediately made the answer to a production exercise has not
> been learned, it has been glimpsed. The reference app's actual sequence is:
>
> 1. The word appears in a prompt you are **not graded on**, meaning visible.
> 2. It appears in a **recognition** question, where the meaning is still supported.
> 3. Only later does it become something you must **produce**, meaning type it, assemble it, or
>    supply it into a gap.
>
> That is three or more encounters, spread out, before the demanding form arrives.
>
> ### The exposure rule, which the self-test must enforce
>
> Classify every exercise kind as **teach**, **recognise** or **produce**:
>
> - **teach**: present cards, script row cards, grammar teaching cards. Not graded.
> - **recognise**: pick from options where the answer is visible among them. Glyph drill, word to
>   meaning, meaning to word, match up, odd one out, register choice.
> - **produce**: the learner supplies the item rather than picking it from a supported set. Typed
>   recall, tile assembly, sentence build, and **cloze**.
>
> Then:
>
> 1. An item may not appear in a **recognise** exercise until its **teach** moment has been shown.
> 2. An item may not appear in a **produce** exercise until it has been **correctly answered in at
>    least two recognise exercises**, and at least one of those must be in an earlier stop, not the
>    same one. Repetition that all happens inside sixty seconds is not repetition.
> 3. A **cloze** removes a specific token. That **token** must satisfy rule 2 in its own right, not
>    merely the sentence it sits in. This is the precise reason both reported failures happened:
>    the sentence had been taught, the particle inside it never had.
>
> Where a course is too thin to satisfy this, the exercise does not appear. A shorter, honest stop
> beats a longer one containing a question nobody could answer.
>
> ### The confirmed instance, found by the owner and traced in the code
>
> Japanese, Arrival leg, the **Hello** stop. The last exercise is `clozeToken`, whose prompt is
> **"Which word is missing?"**. It is a real violation on two counts, and the source comment says
> so out loud:
>
> ```swift
> /// Fill the gap. One token removed, four real tokens offered, all of them from other strings
> /// this language actually ships. This is where particles are learned without anyone claiming
> /// to teach particles.
> ```
> `Etiqo/Core/GameExerciseFactory.swift:1912`
>
> 1. **The answer has no teaching moment.** The removed token is usually a particle. "Learned
>    without anyone claiming to teach particles" is a decision to teach by exposure, and it is the
>    exact thing the owner noticed. Either the pattern gets a teaching card before this exercise
>    can run, or the exercise does not run.
> 2. **The distractors come from the whole language.** `clozeDistractors` is handed
>    `course.capabilities.strings`, every string the language ships, and picks tokens from any of
>    them (`GameStrings.swift:175`). In the first stop of a course the learner has met four words,
>    so three of the four options are guaranteed to be things they have never seen.
>
> **The fix is not to delete the exercise.** Cloze is a good exercise and particles genuinely do
> need it. It has to be moved behind a teaching moment, and its distractor pool restricted to
> tokens already introduced. If that leaves too few options in an early stop, the exercise simply
> does not appear that early, which is the correct outcome.
>
> Use this as the first case in the curriculum check.
>
> ### SECOND LATE ADDITION: the route itself is visually flat, fix it in the screens phase
>
> The owner asked whether the design is "in the fun Duolingo style". Looking at the built route on
> device against `REFERENCE-LANGUAGE-APPS.md`, the **structure** is right (winding path, pulsing
> current node, green checks, locked outlines, alternating labels, unit banners with progress) and
> the **personality** is missing. Four specific problems, all in the screens phase's scope:
>
> 1. **Everything is one colour.** Every node, banner and glow is the same brand red-orange, so a
>    long route reads as one undifferentiated list. The reference changes colour by section, which
>    is what makes scrolling feel like progress through chapters.
>    **Etiqo has a better source of colour than the reference does:** every country already carries
>    a flag-derived `CountryPalette`. Colour each leg from the palette of a country that speaks the
>    language, so the Japanese route moves through Japan's reds and the Vietnamese route through
>    its own. That is a mechanic no other language app can copy, and it costs nothing because the
>    palettes already exist.
> 2. **The trail is a thin grey hairline.** It should read as an inked route across a map, which is
>    the app's own metaphor and already established by the passport. Weight it, ink it, and let the
>    completed portion be visibly darker than the portion still ahead.
> 3. **No reward beats.** Node, node, node, with nothing breaking the rhythm. Add milestone nodes
>    at leg boundaries: something earned, opened or stamped. The passport's stamp vocabulary is
>    right here and unused.
> 4. **The column beside the path is empty.** The reference fills it with characters and scenery.
>    **Do not add a mascot**, it would fight the passport and read as derivative. Fill it with what
>    this app actually has: the flag, a stamp impression, a glyph from the script being learned, a
>    faint map contour. Quiet, but not blank.
>
> Do not treat this as polish to do if there is time. A route that looks like a list of identical
> circles is the first thing a new user sees in the Learn tab.
>
> ### Fun and teaching are not in tension here
>
> The reference in `REFERENCE-LANGUAGE-APPS.md` is instructive precisely because its exercises are
> pedagogically conservative: it never asks about a word it has not just introduced, and it makes
> the *presentation* carry the fun rather than the difficulty. Fun comes from pace, motion,
> feedback and visible progress. It does not come from surprising the learner with something they
> were never shown.

**Codename:** The Route, second pass
**Supersedes:** parts of `Research/GAME.md`. Everything in GAME.md that is not contradicted here still
stands. Where the two disagree, this document wins.
**Status:** design complete, no code written in this phase.
**Owner feedback this answers:**

> "The games a bit too easy though ie like for japanese say please then right after the next question
> asks them what it means which is too easy because they just saw it."

> "The learning language games are good but they are still small like they should make sure to give
> grammar, sentence forming etc, more extensive. See Duolingo for ideas and animation."

Both are correct. The first is a real bug in the session generator and section 1 diagnoses it line by
line. The second runs straight into a content wall, and section 3 says exactly where the wall is
rather than building a fake door through it.

**On the Mobbin reference.** The link was tried once. It returned HTTP 403 to automated access, the
same as earlier in this project. **No Duolingo screens were viewed.** Nothing in section 6 is a
description of a screenshot, and nothing claims to be. The motion design there is derived from
Etiqo's own identity plus publicly readable material about how the category handles motion, cited in
section 6.0.

---

## 0. Ground truth, remeasured

Every number below was measured against the shipped bundle during this pass, not carried over.

**Course size today.** Replaying `CourseBuilder.build` over all 119 lexicons:

| | stops |
|---|---|
| median course | **28** |
| mean | 29.7 |
| smallest | 25 |
| largest (Japanese) | 51 |
| courses under 30 stops | **72 of 119** |
| courses under 35 stops | 109 of 119 |

The owner is right that it is small. Seventy two courses are under thirty stops, and roughly half of
those stops are the same fifty words seen a second and third time.

**Sentence raw material, which is the thing v2 needs.** A "usable multi-word string" is any lexicon
entry or attributed phrase whose `native` **or** `roman` has two or more space separated tokens.
Allowing the romanisation is what rescues the languages that do not put spaces between words.

| | languages |
|---|---|
| have at least 4 usable strings | **118 of 119** |
| have at least 6 | 117 |
| have at least 9 | 110 |
| have at least 12 | 80 |
| median per language | **13** |
| richest | French 83, Spanish 89, Chinese 52 |
| poorest | Comorian **2**, Japanese 9, Korean 9, Zulu 10 |

Only **Comorian** cannot support sentence work at all. One language out of 119, and it is handled by
name in section 3.5.

**Register and agreement facts already in the bundle.**

- `Lexicon.note` is present and non-empty for all 119. Classifying those 119 lines by hand:
  **41 state a register rule** ("Use usted with strangers, tú with friends"; "siz is the polite you";
  "Default to the polite -yo endings"), **30 state a gender or agreement rule** ("Say obrigado if you
  are male, obrigada if female"; "Verbs carry gender: a woman says kho gayi hoon where a man says kho
  gaya hoon"; "Say min fadlik, not min fadlak, to a woman"), 22 state a regional variant rule.
  Overlapping, **73 of 119 notes contain a grammar fact stated in words a learner can act on.**
- 350 of the 1,290 country phrases have a `context` line that names a register ("polite", "formal",
  "casual", "with friends", "with elders"). Per language, after attribution: **74 languages have at
  least one register cued context line, 46 have two or more.**

This matters more than anything else in section 3: the bundle already contains authored, reviewed
grammar statements. It does not contain them in a *structured* form, and structuring them is the job.
That is a different and far safer job than inventing conjugation tables.

**What is still true from GAME.md and is not remeasured here:** 119 lexicons of exactly 50 words in
the same 8 categories, 21 non Latin scripts plus 32 Latin variants, phrase attribution coverage
(110 of 119 courses get real Read the room content), the memory model, and the persistence rules.
Those are unchanged and load bearing.

---

## 1. The difficulty leak

### 1.1 The owner's example, traced through the code

Japanese, first teaching stop of leg 1. `ExerciseFactory.teaching` at
`Etiqo/Core/GameExerciseFactory.swift:155`:

```swift
for (i, word) in newWords.enumerated() {
    out.append(present(word: word, course: ctx.course))
    let first = i.isMultiple(of: 2)
    if let ex = first
        ? wordToMeaning(word: word, ...)
        : meaningToWord(word: word, ...) {
        out.append(ex)
        graded += 1
    }
```

The present card for a word is `PresentCard(native:roman:english:)`, all three faces of the word on
one screen. The very next element in the queue is a four option question about that same word, and at
`.learned` tier `wordToMeaning` sets `displaySecondary` to the romanisation
(`GameExerciseFactory.swift:593`), so the question repeats two of the three faces the card just
showed. The gap is **zero items**. The owner's description is exact.

This is not the only instance. There are seven, and they compound.

### 1.2 The seven leaks, each with its line

| # | Where | What is free |
|---|---|---|
| L1 | `GameExerciseFactory.swift:155-165` | Present card, then a graded question on the same word with zero items between them, sharing the romanisation. |
| L2 | `GameEngine.swift:290-300` (`requeue`) | A missed item is re-inserted as **the identical `Exercise` value**: same prompt, same four options, **same shuffled order**. The learner has just been shown the correct answer text by `AnswerFeedback.correctText`. Three items later they tap the same position. The requeue teaches position, not language. |
| L3 | `GameEngine.swift:333-342` (`prepareClosersIfNeeded`) | The reserved tail is filled by copying `source.content` **verbatim** from an exercise answered correctly earlier in the same session. Same options, same order. It is a memory test of the last two minutes, not of the word. |
| L4 | `GameExerciseFactory.swift:514-529` (`closers`) | Candidates are sorted by mastery **descending** and then given the **easiest** kind in the game (`.wordToMeaning`). The strongest word in the stop gets the beginner question. Strength aware difficulty is inverted. |
| L5 | `GameExerciseFactory.swift:457-462` (`mixed` tail) and `470-497` (`departure` tail) | `ordered[graded % ordered.count]` cycles the word list. The Time leg has 4 words and the Emergency leg has 3, so a checkpoint there re-asks the same word every 3 or 4 slots with the same two kind preferences. |
| L6 | `GameExerciseFactory.swift:229-245` | A script stop drills six characters with `glyph`, then immediately runs `matchChars` over five of those same six. The readings were on screen one item earlier. |
| L7 | `GameExerciseFactory.swift:1282-1299` (`assemble`) | Options are shuffled with no memory of where the correct answer landed last time. Over a 12 slot stop a run of three or four consecutive "it is the second one" is a normal outcome of a fair shuffle, and learners find that pattern faster than they find the vocabulary. |

There is also a structural one that is not a bug but is the reason the leaks are invisible:
**nothing in the factory tracks what has already been asked.** `Context` at
`GameExerciseFactory.swift:124-142` carries the course, the stop, the tier, memory, countries, tips,
an rng and a counter. It has no record of which item keys have been emitted, at which position, or
with which kind. Every template loop is free to re-emit anything at any distance. The fix has to add
that record, not patch seven loops.

### 1.3 What is being fixed, stated as five rules

**R1. Minimum gap.** No two graded exercises that share **any** item key may sit closer than
`minGap = 4` slots apart (three other graded items in between). Ungraded present cards count as slots
for gap purposes, so "present then question" is a gap of 1 and is illegal.

**R2. Escalating demand.** Within one session, the nth graded touch of an item is at a strictly
higher demand level than the (n-1)th, until the ceiling the course's capabilities allow. A word met
three times in one stop is met three different ways, each harder.

**R3. Interference.** Distractors are chosen by a confusion score, not by category membership alone,
and at least one distractor per question must be genuinely close where the data allows one.

**R4. Strength aware entry.** The demand level an item enters a session at is a function of its
current mastery, not of its position in a template.

**R5. End on a high means high probability, not low demand.** The tail reservation stays. What fills
it changes: strong items at their proper demand with far distractors, freshly generated, never
copied.

### 1.4 The demand ladder

One ordered scale, used by R2, R4 and R5. Every exercise kind sits at exactly one level.

| Level | Name | Kinds |
|---|---|---|
| **D0** | meet | `present`, `scriptRow` (ungraded) |
| **D1** | recognise | `wordToMeaning`, `glyphRecognition`, `numeralRecall`, `spotTheCharacter`, `matchPairs`, `tipRecall`, `letterSound` |
| **D2** | recall | `meaningToWord`, `glyphRecall`, `numeralDrill`, `transliterationRead`, `oddOneOut`, `spellingChoice`, `clozeToken` |
| **D3** | produce | `tileWord`, `tilePhrase`, `typedRecall`, `sentenceBuild`, `formChoice`, `orderFix` |
| **D4** | apply | `situationSay`, `situationDo`, `borders`, `registerChoice`, `patternSwap` |

Notes the engineer needs:

- D4 is not "harder than D3" in the recall sense. It is a different axis: it asks you to use the
  thing in a situation. It satisfies R2 as a step above D3, and an item that has reached D4 in a
  session is not touched again in that session.
- `matchPairs` sits at D1 but grades up to five keys at once. For gap purposes it counts as a touch
  of **every** key it carries. That single change alone removes a large share of the current
  redundancy, because a match up placed next to a drill on the same word currently costs nothing.
- `oddOneOut` grades four keys but, per the existing engine comment at `GameEngine.swift:229-236`,
  promotes none of them. It still counts as a **touch for gap purposes** on all four. It cannot be
  used as an escalation step, because it does not test the word, it tests the category.

**Demand floor from mastery** (R4):

```
demandFloor(m) = m < 0.35 ? .d1
               : m < 0.70 ? .d2
               :            .d3
```

**Demand for the nth touch:**

```
demand(n) = max(demandFloor(mastery), previousTouchDemand + 1)   // n > 1
demand(1) = demandFloor(mastery)                                  // n == 1
```

clamped to the highest level the course's `capabilities.kinds` can actually build for that item. A
Chinese word with no tile split and a two character romanisation cannot reach D3 by
`tileWord` or `typedRecall`; it reaches D3 through `sentenceBuild` if it appears in a usable string,
and otherwise its ceiling is D2 and the planner spends the freed slot on a different item rather than
repeating the D2 question. **The ceiling is per item, never per language.**

### 1.5 The session planner

A new pure type, `SessionPlanner`, sits between `CourseBuilder`'s `Stop` and `ExerciseFactory`'s
individual builders. The stop templates stop being ad hoc `while graded < target` loops and become
**declarations of intent** that the planner schedules.

```swift
/// One graded slot, before the factory turns it into a concrete Exercise.
struct Slot: Hashable {
    enum Target: Hashable {
        case word(String)               // LexWord.id
        case character(String, String)  // scriptId, char
        case string(String)             // usable multi-word string id (section 3.2)
        case grammarPoint(String)       // grammar pack point id (section 4)
        case phrase(String)             // AttributedPhrase.id
        case set([Target])              // matchPairs, oddOneOut
    }
    var target: Target
    var demand: Demand
    /// Ordered preferences inside the demand level. The factory walks these and falls back
    /// within the same level, never to an easier level, which is what `build(prefs:)` does today.
    var prefs: [ExerciseKind]
    /// Set for the reserved tail. Distractors are chosen far rather than near.
    var isCloser: Bool = false
}

struct SessionPlan: Hashable {
    var presents: [Slot.Target]     // D0 cards, placed by the planner
    var slots: [Slot]               // graded, already gap-legal and demand-ordered
}
```

**The scheduling algorithm**, which is the whole of R1 and R2 and must be implemented exactly:

1. Build a **demand bill**: for each target, how many touches it gets and at which demand levels.
   Teaching stops, checkpoints and the departure each declare their own bill (section 1.7).
2. **Feasibility test.** With `S` graded slots, gap `G`, and `m` = the largest touch count of any one
   target, a legal ordering exists if and only if

   ```
   (m - 1) * G + 1 <= S
   ```

   This is exact, not a heuristic. If it fails, drop touches (never shrink `G`) in this order:
   (a) drop the highest demand touch of the target with the most touches, (b) repeat until feasible,
   (c) if a stop still cannot honour the gap with one touch per target, the stop is **shortened**, not
   padded. A short stop is fine. A stop that asks the same thing twice in a row is not.
3. **Greedy placement.** Repeatedly choose, among targets whose last placement is at least `G` slots
   back, the one with the most remaining touches; break ties by lowest mastery, then by target id so
   the result is deterministic. This is the standard task scheduler with cooldown and it is provably
   optimal for this constraint, which is why the feasibility test above is exact.
4. **Assign demands** in placement order, per R2.
5. **Place the presents.** Each new word's D0 card goes immediately before the *earliest slot of any
   other target* that precedes its own first touch, in pairs: card A, card B, first touch of A, first
   touch of B. The minimum distance from a card to its own first graded touch is therefore 2 slots,
   and the item in between is about a different word.
6. **Reserve the tail** (section 1.8).

### 1.6 The first touch after a card

R1 makes the gap 2. That alone is not enough for a four option recognition question, so two further
rules apply to the first graded touch of a just presented word.

**Face rule.** The present card shows all three faces (native, romanisation, gloss). The first graded
touch may show **at most one** of them in the prompt. So a Japanese word presented as
`ありがとう / a-ri-ga-toh / thank you` is first asked as native only, four glosses. The romanisation
is suppressed even though the tier is `.learned`. Implementation: `Context` gains
`recentlyPresented: [String: Int]` (item key to slot index), and `wordToMeaning`, `meaningToWord` and
`numeral*` set `displaySecondary` to `nil` when the word was presented within the last 6 slots. This
is a two line change in each builder and it closes the exact case the owner named.

**Contrast rule.** The first graded touch of a newly presented word must include, among its
distractors, **the other word presented in the same pair block**. Having seen both cards, the learner
still has to tell them apart. This is free to build (the pair is already in `newWordIds`) and it
converts the weakest question in the game into a discrimination task.

### 1.7 Demand bills per stop kind

Replaces the templates in GAME.md section 4.2.

**Teaching stop, `n` new words.** Slot count becomes `2n + 4` (so 12 for the usual 4 word stop, 10
for 3, 8 for 2), replacing `CourseBuilder.teachingSlots` at `GameCourseBuilder.swift:562`.

| Bill | Detail |
|---|---|
| each new word | D1, then D2 |
| 1 slot | `matchPairs` over the new words plus up to 3 known ones, D1, counts as a touch of every key |
| 1 slot | `oddOneOut` or, where the leg has a usable string, `clozeToken` at D2 |
| 2 slots | closers, D3 where reachable, over the strongest items in the stop |

For n = 4 that is 8 + 1 + 1 + 2 = 12. Feasibility: max touch count is 3 (a word met at D1, in the
match up, and again at D2), `(3-1)*4+1 = 9 <= 12`. Legal.

**Script stop, 6 characters, 11 slots.** Each character D1, then three of the six at D2
(`glyphRecall`), one `matchChars` at D1 (touches all six), one `spotTheCharacter` at D2, two closers.
`matchChars` may not sit within `G` of any glyph drill on a character it contains, which is exactly
leak L6 and the planner now refuses it.

**Sounds stop.** Unchanged in shape, but `letterSound` items on letters that reduce to the same sound
skeleton are already refused at `GameExerciseFactory.swift:785-790` and stay refused.

**Checkpoint, 12 slots, no new material.** Every target enters at `demandFloor(mastery)`, so a
checkpoint on a leg you know cold is genuinely a harder session than the same checkpoint on a leg you
crammed. Bill: 6 word targets at their floor, 1 `matchPairs`, 1 `oddOneOut`, 1 sentence item where
the leg has a usable string, 1 situation recall where the leg had a Read the room stop, 2 closers.
The fixed `plan:` arrays at `GameExerciseFactory.swift:426-433` are deleted; kinds now come from
demand level plus capability.

**Departure, 20 slots.** Two targets per leg at their floor, weighted to the lowest mastery, plus
two sentence items, plus five closers at D2 or D3. The existing five slot tail reservation stays.

**Warm up, 5 slots.** Every item at `demandFloor(mastery)`. Since warm up items are by definition
decayed, most land at D1, which is right: this is the ninety second card in a queue.

### 1.8 End on a high, kept but repaired

The rule is good and the owner has not complained about it. It is currently implemented in a way that
fights R2 and R4 (leaks L3 and L4). Replacement:

1. Closer targets are chosen from items with mastery >= 0.6 **or** answered correctly earlier in this
   session. Unchanged in spirit.
2. A closer is asked at `demandFloor(mastery)`, **not** at D1. A word you have hit five times is
   asked in the way a person who knows it can answer, which is production, not multiple choice.
3. **Closers are generated, never copied.** `prepareClosersIfNeeded` at `GameEngine.swift:333-342`
   currently reuses `source.content`. It must instead call the factory again with the same target, a
   different kind from the one already used for that target in this session, and a fresh rng salt
   (`"\(stop.id)|closer|\(offset)"`). Same word, different question.
4. Closer distractors use the **far** end of the confusion score (section 1.9), so success stays
   likely without the question being trivial. This is the one place in the game where distractors are
   deliberately easy, and it is deliberate.
5. Requeues still never land after the closers, and `requeueGap` rises from 3 to `minGap` (4), with
   the insertion point being the first slot at least 4 ahead **that does not already touch this item
   key**.
6. A requeued item is **regenerated too**, not re-inserted, for the same reason as (3). It comes back
   at the same demand on the first miss and one level lower on the second, and after two misses it
   stops requeueing and goes to the review pool, which is the existing `requeueCounts` cap at
   `GameEngine.swift:293`.

### 1.9 Interference: the confusion score

Replaces `sameCategoryWords` (`GameExerciseFactory.swift:1301`) and the ad hoc sorting inside
`meaningToWord` (`:612-621`).

```swift
/// How easily `b` could be mistaken for `a`. Higher is more confusable.
static func confusion(_ a: LexWord, _ b: LexWord) -> Int {
    var s = 0
    if a.category == b.category { s += 3 }
    if a.native.first == b.native.first { s += 2 }
    if a.native.count == b.native.count { s += 1 }
    let ra = normalise(a.roman), rb = normalise(b.roman)
    switch levenshtein(ra, rb) {
    case 0...1: s += 4
    case 2:     s += 3
    case 3:     s += 1
    default:    break
    }
    if syllableCount(a) == syllableCount(b) { s += 1 }
    if a.english.first == b.english.first { s += 1 }   // gloss options only
    return s
}
```

**Selection rule.** Rank the pool by score descending, deterministic tie break on id.

- **Near set** (normal questions): take the top scorer, then sample the remaining two from ranks 2 to
  8 so a stop does not always show the same three distractors for the same word. Require the top
  scorer to have score >= 4 where any candidate reaches it; if none does, the question is still
  emitted, because refusing it would cost a slot for no gain.
- **Far set** (closers only): sample three from the bottom half of the ranking.
- **Never** a distractor that was the correct answer of either of the two preceding graded items.
  Recency makes it feel wrong and the learner learns the rhythm rather than the word.

For characters, the equivalent score is: same row +4, same reading initial +2, same stroke bucket
(character length in grapheme clusters) +1. The existing same row preference at
`GameExerciseFactory.swift:692-702` already does most of this and its duplicate reading guard stays.

For glosses in `wordToMeaning`, score on the **gloss**, not the native form: same category +3, same
part of speech shape (both single words, both phrases) +2, same first letter +1. Today the gloss
distractors are category only, so "left / right / straight on / where is" is as likely as
"left / water / seven / sorry", and only the first of those is a real question.

### 1.10 Position bias

`assemble` (`GameExerciseFactory.swift:1282`) gains a `lastCorrectIndices: [Int]` parameter carried
on `Context`. After shuffling, if the correct answer would land on an index that equals the last two
correct indices, reshuffle (up to 4 attempts, then accept, so it can never fail to build). Over a
12 slot stop this removes the "it has been B three times" tell without making the sequence
predictable in the other direction.

### 1.11 What the learner actually notices

The first Japanese teaching stop, before and after.

| Slot | Today | v2 |
|---|---|---|
| 1 | card: ありがとう / a-ri-ga-toh / thank you | card: ありがとう / a-ri-ga-toh / thank you |
| 2 | **ありがとう (a-ri-ga-toh) means?** four glosses | card: すみません / su-mi-ma-sen / excuse me |
| 3 | card: すみません | **ありがとう means?** four glosses, one of which is "excuse me", no romanisation |
| 4 | **すみません (su-mi-ma-sen) means?** | **すみません means?** same treatment |
| 5 | match up over 1-2 plus 3 known | card, card |
| 6 | card: おねがいします | two more first touches |
| 7 | rotation item on word 1 | match up over all four plus known |
| ... | | |
| 9 | | **how do you say "thank you"?** four native forms, nearest neighbours |
| 12 | closer: **ありがとう means?** again | closer: **build ありがとう from syllable tiles** |

Same length, same words, no question answerable from the previous screen.

---

## 2. Grammar, the honest position

Before any design: what we have, what we do not, and what we will not do.

**We have,** for all 119 languages: 50 words, 4 pronunciation tips, one authored `note` that in 73
cases states a register or agreement rule in plain English, an attributed pool of real phrases
(median 6) each with a written `context` line, and a median of 13 multi-word strings whose correct
form we know because we ship it.

**We do not have,** for any language: verb paradigms, case tables, agreement rules expressed as
rules, tense, aspect, plural morphology, or any grammatical annotation on the 50 words. Not one
lexicon entry carries a part of speech.

**We will not** generate any of it. A hallucinated conjugation shipped to someone about to speak to a
stranger is worse than teaching nothing, and it is worse in a way the user cannot detect. The rule
for this feature, which the self test enforces mechanically in section 8:

> **Every native language string the app displays as correct must either already exist in the bundle,
> or exist in a grammar pack entry that carries a `source` and a human `verifiedBy`. There is no
> third case, and no code path may concatenate, inflect, or otherwise construct a native string.**

That rule is what makes the rest of this section safe. Note what it permits: **rearranging** a string
we ship is safe (we know the right order because we shipped it), **removing a token** from a string we
ship is safe (we know what goes back in), **choosing between two strings we ship** is safe. Building
a new string is not.

### 2.1 The three tiers

| Tier | Needs | Languages | What it teaches |
|---|---|---|---|
| **A. Sentences** | nothing new | **118 of 119** | Word order, function words, chunk boundaries, register where a shipped context line states it |
| **B. Grammar pack** | authored JSON, human verified | **12 in phase 1**, ranked in 4.3 | Register and address forms, agreement, classifiers, particles, patterns with slots |
| **C. Scoped** | nothing | the rest | Tier A plus one honest "how it is put together" stop built from the lexicon note |

Tier C is not a degraded Tier B. It is a smaller promise, stated. Section 3.5 covers how it reads.

---

## 3. Tier A, sentences for 118 languages

### 3.1 The claim, and why it is honest

Tier A never asserts a grammar rule. It asserts, four ways, that **this string is written like this**,
which is true because the string is in the bundle and was authored and reviewed as part of the
existing content. The learner induces the grammar. We do not state it.

That is a real and defensible pedagogy, not a workaround. Chunk learning is how phrasebook Spanish
becomes usable Spanish, and it is exactly the register a traveller needs: "por favor" as one object,
"¿dónde está el baño?" as a shape with a hole in it.

### 3.2 The string pool

A new value built once per course, alongside `CourseCapabilities`:

```swift
struct UsableString: Identifiable, Hashable {
    enum Source: Hashable { case lexicon(String), phrase(String) }  // LexWord.id / AttributedPhrase.id
    let id: String                 // "s:<source id>"
    let source: Source
    let tokens: [String]           // the display tokens, in the shipped order
    let display: String            // the shipped string, verbatim
    let gloss: String              // the shipped English
    let isRomanised: Bool          // true when tokens came from `roman` rather than `native`
    let context: String?           // phrase context line, verbatim, or nil
    let category: LexCategory?     // for placing it on the right leg
}
```

**Construction, in priority order per candidate:**

1. Split `native` on whitespace. Accept if it yields 2 to 6 tokens and no token repeats.
2. Otherwise split `roman` on whitespace. Accept on the same terms, set `isRomanised = true`.
3. Otherwise reject.

The 2 to 6 token window is deliberate. Below 2 there is no order to learn. Above 6 the number of
orderings that are also grammatical rises fast and marking one of them wrong becomes a lie. The "no
repeated token" test exists because a repeated token makes tile assembly ambiguous and makes the
cloze answer non unique.

Measured output: 118 of 119 languages produce at least 4 strings, median 13. Comorian produces 2.

**The romanised case matters and must be surfaced.** For Japanese, Thai, Chinese, Khmer, Lao, Burmese
and Dzongkha the tokens are romanisation, not script. The exercise must say so: the instruction reads
"Put it in order, as it sounds" and the reveal shows the native script beneath the assembled
romanisation. It would be dishonest to imply Japanese puts spaces there.

### 3.3 What Tier A teaches, concretely

| Thing | How | Data |
|---|---|---|
| Word order | `sentenceBuild`: tiles of a shipped string, in the shipped order | `UsableString.tokens` |
| Function words and particles | `clozeToken`: one token removed, four candidates, all real tokens from other strings in the same language | `UsableString` plus the language's token inventory |
| Chunk boundaries | The tile count itself. Seeing "s'il vous plaît" as three tiles and "por favor" as two is the lesson | tokens |
| Register | `registerChoice`, only where a shipped `context` line states the register | 74 languages have at least one, 46 have two or more |
| Agreement, where visible | The lexicon note, presented as a card in the sentences stop and asked back as a `tipRecall` style item | 73 of 119 notes |

`clozeToken` is where particles are learned without anyone claiming to teach particles. Remove `vous`
from `s'il vous plaît`, offer `vous / tu / je / nous` drawn from other French strings we ship, and the
learner has met the polite object pronoun without the app asserting a single rule about it. Same
mechanism gives Turkish its suffixed forms, Swahili its `kwa`, Spanish its `está` versus `es` where
both appear in the pool.

### 3.4 Where Tier A lives on the path

A new `StopKind.sentences`, titled **"Putting it together"**, placed at the end of legs 2, 4 and 6,
and at the end of legs 1, 3, 5, 7 as well when the pool is rich enough. Sizing rule:

```
sentencesStops = min(6, max(0, floor(usableStrings / 3)))
```

Median course (13 strings): **4 stops**. Japanese, Korean, Zulu (9 to 10 strings): 3.
French, Spanish, Chinese: 6, capped. Comorian: 0, handled in 3.5.

Each sentences stop is 9 slots: 3 strings, each getting `sentenceBuild` at D3 then `clozeToken` at D2
(gap enforced as everywhere else), 1 `registerChoice` where available or a lexicon note card plus its
question where not, and 2 closers over vocabulary from the leg.

Strings are assigned to legs by `UsableString.category` where the source is a lexicon word, and by
`PhraseIntent` mapped through the existing `CourseBuilder.matches` (`GameCourseBuilder.swift:422`)
where it is a phrase. Unassignable strings go to the last sentences stop.

**Sentence items also appear outside sentences stops:** one per checkpoint from leg 2 onward, two in
the departure. That is where the "courses feel small" gain is felt, because the checkpoint stops
being a vocabulary quiz.

### 3.5 Comorian, and the general zero pool case

Comorian yields 2 usable strings, below the 3 needed for even one sentences stop. The rule is the same
rule GAME.md already uses for a zero phrase pool: **the stop is not generated, and nothing announces
its absence.** The course has 8 legs, its checkpoints, its Read the room stops where it has phrases,
and its scope chip (section 5.4) reads "50 words · 8 legs · the essentials" with no sentence claim.
There is no empty state, no "coming soon", no greyed leg.

Same rule for any language whose pool later drops below threshold as data changes. The path is a
function of the data, and the data is allowed to be thin.

---

## 4. Tier B, the grammar pack

### 4.1 What a pack is, and what it is not

A pack is a hand authored, human verified JSON file per language that lets the game ask a small number
of grammar questions **whose answers are stated in the pack, not derived by code**. It is not a
grammar of the language. It is the three or four things a traveller gets wrong in the first hour.

Each pack declares its own scope. The app shows that scope. A Spanish pack that covers address forms,
gender on the nouns we ship, and question word order is complete **as declared** even though it says
nothing about the subjunctive, and the UI never implies otherwise.

### 4.2 Schema

New file, `Etiqo/Resources/grammar.json`, sitting alongside `lexicons.json`, `scripts.json` and
`countries.json`, loaded by `ContentStore` the same way, decoded into value types in a new
`Core/Grammar.swift`. It is optional at every level: a missing file, a missing language, or a missing
section all degrade to Tier A with no code path change.

```jsonc
{
  "version": 1,
  "packs": {
    "spanish": {
      "code": "spanish",
      "language": "Spanish",
      "covers": ["address", "gender", "wordOrder"],
      "headline": "Who you are talking to, and where the words go.",
      "reviewedBy": "name or contract id",
      "reviewedAt": "2026-08-01",

      // A grammar fact, stated once, in the app's voice. This is what the teaching card shows.
      "points": [
        {
          "id": "es.address.ustedtu",
          "dimension": "register",
          "title": "usted and tú",
          "teach": "Use usted with anyone you have just met. tú is for friends, children and people much younger than you.",
          "source": "lexicons.json:spanish.note",
          "verifiedBy": "reviewer id",
          "legHint": "greetings"
        }
      ],

      // A pair or set of real forms that differ on one dimension. Every `form` string must be
      // attested: either it appears in the bundle already, or `source` says where it came from.
      "forms": [
        {
          "id": "es.form.howareyou",
          "pointId": "es.address.ustedtu",
          "dimension": "register",
          "gloss": "how are you",
          "variants": [
            { "native": "¿Cómo está?",  "roman": "KOH-mo es-TA",  "label": "with a stranger", "correctWhen": ["stranger", "older", "official"] },
            { "native": "¿Cómo estás?", "roman": "KOH-mo es-TAS", "label": "with a friend",   "correctWhen": ["friend", "child"] }
          ],
          "source": "authored, reviewed 2026-08-01",
          "verifiedBy": "reviewer id"
        }
      ],

      // A frame with slots. The frame is authored once. The fillers come from THIS language's own
      // lexicon, by word id, so no new native text is invented by the app.
      "patterns": [
        {
          "id": "es.pattern.dondeesta",
          "pointId": "es.order.question",
          "frame": "¿Dónde está {slot}?",
          "gloss": "Where is {slot}?",
          "slot": {
            "label": "place",
            "wordIds": ["el baño|bathroom", "la estación|station", "el mercado|market"]
          },
          "roman": "DON-de es-TA {slot}",
          "source": "authored, reviewed 2026-08-01",
          "verifiedBy": "reviewer id"
        }
      ],

      // Strings whose token order is genuinely fixed, which is what makes orderFix safe to ask.
      "orderFixed": ["p:es:¿Dónde está el baño?", "s:por favor|please"],

      // Function words worth naming, with the strings that show them. Never a rule, just a job.
      "particles": [
        {
          "id": "es.particle.el",
          "token": "el",
          "job": "the, in front of a masculine noun",
          "seenIn": ["s:el baño|bathroom", "s:el mercado|market"],
          "source": "attested in bundle",
          "verifiedBy": "reviewer id"
        }
      ]
    }
  }
}
```

**Hard schema rules, all asserted by the self test:**

1. Every `variants[].native`, `patterns[].frame` with slots filled, and `particles[].token` must
   either appear verbatim in `lexicons.json` or `countries.json` for that language, or carry a
   non-empty `source` **and** `verifiedBy`. No exceptions, no defaults.
2. `patterns[].slot.wordIds` must all resolve to real `LexWord.id` values in that language's lexicon.
   A pattern that references a word we do not ship does not load.
3. `orderFixed` ids must resolve to real `UsableString` ids.
4. `covers` is a closed vocabulary: `address`, `gender`, `number`, `classifier`, `particle`,
   `wordOrder`, `politeness`, `negation`. Anything else fails to load.
5. A pack with zero loadable points is treated as absent. Partial packs load their valid sections and
   drop invalid ones, and the DEBUG self test prints what was dropped.

**Why patterns are the answer to "the courses feel small."** One authored frame with a three word slot
is three verified sentences. Eight frames per pack, averaging four fillers, is **32 correct sentences
from eight authored lines**, all of them built from words the course already teaches, all of them
usable by a traveller on day one. That is a real content multiplier and it is not padding, because
every one of the 32 is a different thing to say.

### 4.3 Which languages get a pack, and in what order

Ranked by traveller value, which is reach times likelihood a visitor actually attempts the language,
then adjusted for how cheaply the pack can be made **correct**.

**Phase 1, six packs.** These are the languages where a traveller speaks a sentence in the first hour
and where getting the address form wrong is socially visible.

| Rank | Language | Countries | Why first | Pack covers |
|---|---|---|---|---|
| 1 | **Spanish** | 22 | Largest learner base, `usted`/`tú` is the classic visitor error, gendered articles on nouns we already ship | address, gender, wordOrder |
| 2 | **French** | 31 | Widest reach in the bundle after English, `vous`/`tu` is unforgiving, and the note already states it | address, gender, wordOrder |
| 3 | **Japanese** | 1 | Highest grammar payoff per line: `desu`/`masu` politeness and three particles change every sentence, and the lexicon note already states the politeness default | politeness, particle, wordOrder |
| 4 | **Italian** | 4 | `Lei`/`tu`, gendered past forms already named in the note ("a woman says mi sono persa") | address, gender |
| 5 | **Portuguese** | 10 | `obrigado`/`obrigada` is stated in the note and is the single most common visitor mistake in the language | gender, address |
| 6 | **German** | 5 | `Sie`/`du`, and noun gender on the nouns we ship. **Scope excludes cases**, deliberately, because a partial case table is worse than none | address, gender |

**Phase 2, six more.**

| Rank | Language | Countries | Why | Pack covers |
|---|---|---|---|---|
| 7 | **Mandarin Chinese** | 5 | Cheapest accurate pack in the set: no conjugation, no gender, no case. Measure words are the whole lesson and they are enumerable | classifier, wordOrder, number |
| 8 | **Arabic** | 25 | Biggest reach of any non European language here, and the note already states the gendered address (`min fadlik`/`min fadlak`). Scope limited to MSA address forms and greetings, not verb morphology | address, gender |
| 9 | **Korean** | 1 | `-yo` politeness plus the two number sets, both already named in the lexicon note | politeness, number |
| 10 | **Thai** | 1 | `khrap`/`kha` is a single particle rule that changes every utterance, already stated in the note | politeness, particle |
| 11 | **Turkish** | 2 | `siz`/`sen` stated in the note, and agglutination makes cloze unusually informative | address, particle |
| 12 | **Indonesian / Malay** | 3 | Very low morphology, so a correct pack is cheap, and reduplication for plurals is a single clean rule | number, wordOrder |

**Phase 3 candidates, in order:** Hindi (gendered verbs, already stated in the note), Vietnamese
(pronoun by age), Greek, Russian (scope: address and question order only, never cases), Dutch,
Swahili (scope: greetings register and `kwa`, never the full noun class system), Polish, Swedish.

**The ceiling, stated plainly.** Twelve packs in the first two phases. Roughly twenty five is a
realistic two year ceiling at a quality bar of "a native speaker reviewed every string". **We should
never claim more than we have reviewed**, and the number of packs should be visible in the app rather
than implied by the language count. A hundred and nineteen courses with twelve grammar packs is an
honest product. A hundred and nineteen grammar packs would be a lie.

### 4.4 Authoring and verification process

Not optional, and it is the reason the packs are trustworthy.

1. Draft is assembled from what the bundle already states: the lexicon note, the country phrase
   contexts, the `LanguageRef.note`. Every draft line cites its source line.
2. Anything not already in the bundle is written by a person with the language, not generated.
3. A second person with the language reviews every `native` string and every `teach` line, and signs
   the `verifiedBy` field. Unreviewed entries do not ship, and the loader refuses them.
4. The DEBUG self test prints the pack coverage table on launch, so drift is visible.
5. Packs are versioned per language, and `CourseProgress` records the pack version it was played
   against, so a later correction can invalidate the affected memory keys rather than silently
   contradicting what the learner was taught.

---

## 5. New exercise kinds

Same rigour as GAME.md section 4: interaction, data, distractors, scoring, and what happens when the
data is not there. All are silent, all honour Reduce Motion and Dynamic Type, all add to
`ExerciseKind` and to the capability set.

### E11 · Build the sentence, `.sentenceBuild` (D3)

**Interaction.** The English gloss at the top. A tray of shuffled word tiles, slots above. Tap to
place, tap a placed tile to take it back. Check enables when every slot is full. Reuses the existing
`TileExercise` payload and `InteractiveExerciseViews` tile view with `mode: .word`, so this is mostly
new content into an existing view, not a new screen.

**Data.** `UsableString`. Tiles are `tokens`, solution is the shipped order.

**Distractor tiles.** Exactly two decoys, taken from tokens of **other strings in the same language**,
scored for confusability (a decoy that is a different form of a token in the answer is the best decoy
there is). Never invented text, never a token that is already in the answer.

**Scoring.** All or nothing on Check, like `tileWord`. Item keys: the string's own key `s:<id>` plus
the `LexWord` key when the source is a lexicon entry, so sentence practice feeds word memory.

**Honesty rules, which are not optional.**
- Only the shipped order is accepted, but the feedback never says another order is wrong. Copy on a
  miss is **"Here it is the way it is written:"**, not "Actually...". This is the one exercise where
  the standard incorrect copy is replaced, because we cannot know that the learner's ordering is
  ungrammatical unless the pack says so (`orderFixed`).
- Where `isRomanised`, the instruction reads "Put it in order, as it sounds" and the reveal shows the
  native script under the assembled romanisation.
- Maximum 6 tokens, minimum 2. Above 6 we cannot be confident there is one right answer.

**Fails gracefully.** Course has fewer than 3 usable strings: kind absent from the capability set,
the sentences stop is not built, nothing announces it.

### E12 · Fill the gap, `.clozeToken` (D2)

**Interaction.** The string with one token replaced by a ruled blank drawn as a dotted underline (ink
and paper, not a grey box). Four candidate tokens below. Tap one. The blank fills in place, which is
the whole satisfaction of the exercise.

**Data.** `UsableString`, one token removed. Which token: prefer the shortest token in the string
(function words are short in most of these languages and are the ones worth drilling), else the token
that occurs in the most other strings in the language, else the first.

**Distractors.** Three tokens drawn from other strings in the same language, ranked by: same length
+2, same first character +2, appears in a string of the same category +1. Never a token from the same
string. Never a token that would also produce a shipped string when substituted (checked against the
full string pool, which is cheap and prevents the case where two answers are both real).

**Scoring.** Standard. Item keys: the string key, plus the source word key when applicable.

**Fails gracefully.** Needs a string of at least 3 tokens (removing one of two leaves nothing to read
around) and at least 3 candidate tokens elsewhere in the language. Otherwise not emitted; the slot
falls back to `oddOneOut` at the same demand.

### E13 · Which form, `.formChoice` (D3)

**Interaction.** A one line situation ("You are asking the man at the ticket window."). The gloss.
Four native forms. Tap. The reveal is the pack's `teach` line, verbatim.

**Data.** Grammar pack `forms`. **Tier B only.** The four options are the real variants plus, when a
form has fewer than four variants, near forms drawn from other `forms` entries of the same
`dimension` in the same pack, never from another language and never constructed.

**Scoring.** Standard, item key `g:<pointId>` so grammar points enter the same memory model and decay
the same way. A `formChoice` also touches the `LexWord` keys of any lexicon word inside the chosen
variant.

**Fails gracefully.** No pack, or a pack without a `forms` entry with 2 or more variants: the kind is
absent. The slot becomes `registerChoice` (E14) if the language has a register cued context line, else
`clozeToken`, else `meaningToWord`. This chain is what stops a Tier C course from looking like a Tier
B course with holes.

### E14 · Who are you talking to, `.registerChoice` (D4)

The Tier A version of E13, and the reason 74 languages get something rather than nothing.

**Interaction.** Two beats, sharing one scene card, mirroring Read the room so the game has one idiom
rather than two. Beat one: a situation drawn from the phrase's own country and the leg's theme.
Two or four options, being phrases from the language's own pool whose context lines put them in
different registers. Beat two, only where the pack exists or the note states it: "and what changes if
it is a friend?".

**Data.** `AttributedPhrase.context` where it contains a register cue, plus `Lexicon.note` where it
states one. **The reveal quotes the context line verbatim.** We never paraphrase a register rule.

**Distractors.** The other real phrase, plus two phrases of a different intent, exactly as
`situationSay` does today (`GameExerciseFactory.swift:1196-1212`).

**Scoring.** Standard, both beats worth the same, consistent with Read the room.

**Fails gracefully.** No register cued context line and no register stating note: not emitted. 45 of
119 languages land here and their sentences stops run on E11 and E12 alone.

### E15 · What is out of place, `.orderFix` (D3)

**Interaction.** A string is shown with exactly two **adjacent** tokens swapped. Tap the pair that is
wrong. Correct taps snap the pair back into place, which is a satisfying and very cheap animation.

**Data.** Grammar pack `orderFixed` only. **Tier B only, and this is the reason the pack exists.**
Asking a Russian or Turkish learner to "fix" an order that is in fact grammatical would be teaching a
falsehood, and only a human reviewer can say which strings are order fixed.

**Scoring.** Standard. Item key: the string key plus `g:<pointId>` where the pack links one.

**Fails gracefully.** No pack, or no `orderFixed` entries: absent. Slot becomes `sentenceBuild` over
the same string.

### E16 · Say it about something else, `.patternSwap` (D4)

The pattern multiplier, and the most valuable new kind for a traveller.

**Interaction.** The frame is shown solved for one filler ("¿Dónde está el baño?"). Then: "Now ask for
the station." A tray of tiles with the frame's fixed tokens plus the new filler plus two decoys. Build
it. Because the frame is fixed and the filler is a word the course teaches, the assembled sentence is
verified by construction.

**Data.** Grammar pack `patterns`. The filler is a `LexWord` by id, so the native text is the
lexicon's own text.

**Distractors.** Two decoy tiles: one other slot filler for this pattern, one token from a different
pattern in the same pack.

**Scoring.** All or nothing. Item keys: `g:<pointId>`, the pattern id, and the filler's word key. A
pattern practised with three different fillers is three separate item keys against the same point, so
the memory model treats the point as strong only when several fillers are strong. That is the correct
behaviour and it comes for free.

**Fails gracefully.** No pack: absent. There is no Tier A substitute, because generating a frame from
data would mean constructing native text, which rule 2.0 forbids.

### E17 · Hear it and build it, `.heardBuild` (D3, bonus)

Included because the infrastructure already exists and it is the single biggest realism gain
available for free.

**Interaction.** A speaker button, no text. Tap to hear the string. Build it from tiles. The text
appears only on reveal. Replay is unlimited and free.

**Data.** `UsableString` plus `Speech.canSpeak(_:in:)` (`Core/Speech.swift:264`) and the verified voice
table in `SpeechVoices.swift`. Roughly 42 of the 119 languages have a real voice, and
`deliberatelySilent` already lists the languages where the nearest voice would be a different
language reading the text, which is worse than silence.

**Scoring.** Standard, as `sentenceBuild`.

**Fails gracefully.** No verified voice for the language, or the device is muted, or the user has
speech off in Settings: **the kind is absent from the capability set**, not shown greyed. The rule
from GAME.md section 12 stands: an exercise you cannot hear is an exercise you cannot answer, so audio
is never the only channel. `heardBuild` never appears in a checkpoint or the departure, so no gated
progress ever depends on audio.

### E18 · The note card, `.grammarNote` (D0, ungraded) and `.noteRecall` (D1)

Not really new, it is `tipRecall` pointed at a different string, but it is what makes a Tier C course
feel scoped rather than empty.

**Interaction.** A card in the sentences stop showing the lexicon `note` verbatim, with the language's
flag. Later in the same stop, a four option question over it. Distractors are **other languages'
notes**, which is fair because they are specific and mutually contradictory ("Use usted with
strangers" cannot be true of Japanese), exactly the argument the existing `tipRecall` makes at
`GameExerciseFactory.swift:1130-1134`.

**Data.** `Lexicon.note`, present for all 119.

**Fails gracefully.** Cannot fail. This is the floor of the grammar track the way `wordToMeaning` is
the floor of the vocabulary track.

### 5.1 Capability additions

```swift
// CourseCapabilities gains:
var strings: [UsableString] = []
var pack: GrammarPack? = nil
var speakableCode: String? = nil     // nil when no verified voice

// kinds gains, under these gates:
.sentenceBuild   if strings.count >= 3
.clozeToken      if strings.contains { $0.tokens.count >= 3 } && tokenInventory.count >= 6
.registerChoice  if registerCuedPhrases.count >= 1 || noteStatesRegister
.formChoice      if pack?.forms.contains { $0.variants.count >= 2 } == true
.orderFix        if pack?.orderFixed.isEmpty == false
.patternSwap     if pack?.patterns.isEmpty == false
.heardBuild      if speakableCode != nil && strings.count >= 3
.noteRecall      always
```

The existing rule stands and is now more important than ever: **the factory may never construct an
exercise whose kind is absent from `capabilities.kinds`**, and the self test asserts it across all
119 courses at all three tiers.

---

## 6. Animation and feel

### 6.0 Sources, and what we are not doing

Mobbin was blocked (403), so no Duolingo screens were viewed for this pass. What is publicly readable
about the category's approach is that motion there is **state driven rather than decorative**: the
animation is part of the feedback loop alongside colour and haptics rather than ornament layered on
top, and the app leans heavily on character performance to carry emotional feedback. That principle,
motion as feedback, is worth taking. The character performance is not, and neither is the specific
motion vocabulary.

Sources consulted, all publicly accessible:
[Duolingo style animation, how it works](https://dev.to/uianimation/duolingo-style-animation-in-mobile-apps-how-it-works-and-what-a-rive-animator-brings-to-developers-3n38),
[Duolingo acquires Hobbes, on motion design intent](https://markets.financialcontent.com/clarkebroadcasting.mymotherlode/article/gnwcq-2024-7-9-duolingo-doubles-down-on-design-and-animation-with-acquisition-of-hobbes),
[Gamification as design language](https://blakecrosley.com/guides/design/duolingo),
[Micro-interactions in Duolingo](https://medium.com/@Bundu/little-touches-big-impact-the-micro-interactions-on-duolingo-d8377876f682).

**Explicitly refused:** a character or mascot of any kind, idle loops, anything that animates while
the learner is reading, confetti outside the existing once per visa rule, a shaking or wobbling
"wrong" gesture, and any motion that implies scolding.

### 6.1 Etiqo's motion vocabulary

Etiqo is passport stamps, ink, paper and travel. Four primitives, and every animation in the game is
built from them. Naming them is the point: it stops the next agent inventing a fifth.

| Primitive | What it is | Where it comes from |
|---|---|---|
| **Ink** | Colour floods outward from a point, like ink hitting paper. Never a uniform fade. | The correct answer |
| **Press** | Lift, small rotation, then a firm downward settle. Existing stamp keyframes. | Stop complete, visa |
| **Draw** | A line reveals along its own length, with a slight taper. `Path.trim`. | The route, correction marks |
| **Settle** | Something moves a short distance into its final place and stops without overshoot. | Tiles, gap fills |

Bounce stays rationed exactly as GAME.md set it: **three per session**, spent on the correct answer
tick, the stop complete press, and the summary miles counter. Everything else is `CU.A.snappy`,
`CU.A.smooth` or `CU.A.quick` (`Design/Theme.swift:161-166`).

### 6.2 The moments

Every one of these has a Reduce Motion answer in the same row, and the codebase already has the tool
for it: `cuAnimation(_:value:)` in `Design/Surfaces.swift:73-87` swaps to a 0.15s ease when Reduce
Motion is on, so most rows are one call.

| Moment | Motion | Reduce Motion |
|---|---|---|
| **Correct** | Ink. `CU.C.successTint` floods the tapped row from the touch point, 220ms ease out, then the row border darkens to `CU.C.success` over 120ms. The tick glyph is the one `CU.A.bouncy` in the interaction. Haptic `.success`. | Row fills instantly with a 150ms crossfade, tick fades in, no flood origin, no scale. Haptic unchanged. |
| **Incorrect** | No shake. The tapped row lifts 2pt and dims. A hand drawn underline **draws** left to right beneath the correct row over 260ms, like a correction in a margin, in `CU.C.warning`. Copy "Actually..." unchanged. Haptic `.warning`. | Underline appears at full length with a 150ms crossfade. No lift. |
| **Correct streak** | At 3 in a row, a small ink stamp bearing the count presses into the corner of the step bar at -4°, 300ms, once. At 5, one gold sheen sweep across the step bar fill, 600ms, **not looping**. Nothing at 4, 6, 7: the moments are rare so they mean something. | Stamp fades in upright. Sheen becomes a static tint step. |
| **Tile placed** | Settle. The tile travels a short arc to its slot in 180ms with `.soft` haptic. | Straight line, 120ms, or instant if the distance is under 40pt. |
| **Sentence assembled correctly** | The slots close: inter token gaps collapse to normal word spacing over 220ms so the tiles visibly become one sentence. This is the signature moment of the new content and it is worth the frame budget. | Gaps close instantly on reveal, with the sentence crossfading from tiles to text. |
| **Cloze filled** | The dotted blank inks in from the left as the chosen token settles into it, 200ms. | Token appears in place, blank underline turns solid. |
| **Between exercises** | Page turn: current card leaves left by 24pt with opacity, next enters from right by 24pt, 260ms `CU.A.snappy`. Height changes use the existing `cuAnimation(CU.A.smooth, value: stageHeight)` at `StopPlayerView.swift:156`. No 3D curl, ever. | Crossfade, 150ms, no translation. |
| **Stop complete** | Press, at half the scale of the country stamp because a stop is not a country. Card lifts 6pt, rotates -3°, presses to 1.0 from 0.86 over 260ms, ink bleeds outward 140ms. Haptic `.impact(.medium)` on the press frame. Reuses the existing sequence in `Design/Celebration.swift`. | Scale and rotation dropped, ink bleed becomes a 200ms tint. Haptic unchanged. |
| **Leg unlocking** | Draw. The route line extends from the completed checkpoint node to the first node of the next leg, `trim(from:to:)` over 700ms ease out, and the new leg's station header fades up behind it as the line passes. One `.impact(.light)` when the line reaches the node. | Line is already complete on appear, header crossfades 200ms, haptic unchanged. |
| **The route drawing itself** | **Once per course, ever.** On the first open after starting a course, the whole path draws from the top over 900ms and nodes fade in (opacity only) as the line passes them. Recorded in `CourseProgress.routeDrawnAt`. Afterwards the path is simply there. Per node entrance on scroll stays banned (`DESIGN.md` section 4.2), which is exactly why this is once and not on every appear. | Skipped entirely. The path appears complete. |
| **Tier claimed** | The leg header's three pips fill left to right, 120ms apart, and a Fluent leg's token inks to `CU.C.gold`. | Pips fill together, no stagger. |
| **Visa** | Unchanged. The existing hero press, one confetti per language, as GAME.md section 5.7 specifies. | Unchanged, already handled at `LanguageVisaView.swift:106-162`. |

### 6.3 Rules the implementer must not break

- **Nothing animates while the learner is reading.** Present cards, scene cards and reveals are
  static once they have arrived.
- **No animation gates input.** Every one of the above is interruptible; tapping the next control
  during a transition takes effect immediately.
- **One motion per event.** If a stop completes on a 5 streak, the stop press plays and the streak
  sheen does not.
- **Reduce Motion keeps duration, drops travel.** Timing and pacing stay so the app feels the same,
  translation, scale and rotation go. That is the existing house rule in `Surfaces.swift` and no new
  animation may bypass it by reading the environment itself.
- **Haptics stay inside the existing budget** from GAME.md section 9: `.select`, `.success`,
  `.warning`, `.soft`, `.impact(.medium)`, `.celebrate` once on the visa. `heardBuild` adds no haptic.

---

## 7. Length and depth

### 7.1 Where the extra material comes from

Four sources, in order of how much they add, with an honest label on each.

| Source | Nature | Adds |
|---|---|---|
| Sentences stops (Tier A) | **New material.** Real strings never previously drilled. | 3 to 6 stops per course, 118 of 119 courses |
| Grammar stops (Tier B) | **New authored material.** | 3 to 5 stops, 12 courses in phases 1 and 2 |
| Patterns (Tier B) | **New material, multiplied.** 8 frames times ~4 fillers | ~32 sentences per pack course, spread across sentences stops and checkpoints |
| Escalation (section 1) | **Not new material.** Same items, harder questions. | 0 stops. It makes the existing stops worth playing, which is a different fix to a different complaint |

**What we are explicitly not doing:** re-chunking the 50 words into smaller teaching stops to inflate
the count. Dropping `wordsPerStop` from 4 to 3 would take a course from 15 teaching stops to 20, and
it would be five more sessions of exactly the same content. If the owner wants shorter sessions that
is a fine reason to do it, but it is not more content and it must not be presented as more content.

### 7.2 The numbers

Stops per course, measured today, projected for v2.

| Course | Today | + sentences | + grammar pack | **v2 total** | First pass |
|---|---|---|---|---|---|
| Spanish | 35 | +6 | +4 | **45** | ~2h 20m |
| French | 35 | +6 | +4 | **45** | ~2h 20m |
| Japanese | 51 | +3 | +4 | **58** | ~3h 00m |
| Chinese | 38 | +6 | +3 | **47** | ~2h 25m |
| Thai | 34 | +6 | +3 | **43** | ~2h 15m |
| Korean | 36 | +3 | +3 | **42** | ~2h 10m |
| Zulu | 27 | +3 | none | **30** | ~1h 35m |
| Swahili | 30 | +4 | none | **34** | ~1h 45m |
| Comorian | 27 | none | none | **27** | ~1h 25m |
| **median course** | **28** | **+4** | none | **32** | ~1h 40m |

Honest reading of that table: **a Tier A course gains about 14%. A pack course gains about 25 to 30%,
and gains the only genuinely new *kind* of learning in the game.** Nobody should expect the median
course to feel twice as big, because it is not twice as big.

The larger part of the answer to "the courses feel small" is not the stop count. It is that the three
tiers now genuinely differ. In v1 the difference between Learned, Polished and Fluent was mostly the
romanisation disappearing. In v2 a Polished replay is a different game: recognition becomes
production, sentences become cloze, distractors close in, and the strength aware entry rule means a
leg you know cold opens at D3. Full Fluent completion moves from roughly 5 to 7 hours to roughly
**8 to 11 hours** for a pack course, and every one of those hours is asking something different.

### 7.3 The promise, restated for the header

The course header copy changes from `50 words · 8 legs · the essentials` to one of two lines,
depending on the tier the course reached:

- Tier A: `50 words · 13 sentences · 8 legs`
- Tier B: `50 words · 13 sentences · grammar pack · 8 legs`

with a tappable scope chip on Tier B courses that lists exactly what the pack covers, from
`pack.covers`. Neither line says fluent, and neither says grammar without a pack behind it.

---

## 8. Persistence, self test, and file plan

### 8.1 Persistence

**No change to `UserProgress`.** The one optional key added in v1 is still the only one. New state
nests inside the existing hand written decoders, every field optional with a default, exactly as
`GameProgress.swift` already does:

```swift
// CourseProgress gains, all decodeIfPresent with defaults:
var routeDrawnAt: Date? = nil          // the once-per-course route draw
var packVersion: Int? = nil            // which grammar pack version this progress was played against
```

New item key namespaces slot into the existing flat key space and need no schema change at all,
because `memory` is already `[String: ItemMemory]`:

| Item | Key |
|---|---|
| usable string | `s:<UsableString.id>` |
| grammar point | `g:<pointId>` |
| pattern instance | `g:<pointId>:<wordId>` |

`ItemKey.Kind` gains `.string = "s"` and `.grammar = "g"`. `WordScheduler.exercise(for:)`
(`GameScheduler.swift:185-210`) gains cases for both, so decayed sentences and grammar points appear
in the warm up rather than being silently unreviewable, which is what would happen if the switch fell
through to `nil`.

### 8.2 Self test additions

Added to the existing DEBUG self check. Each of these catches a class of failure this design
introduces.

1. **Gap.** For every stop of every course at every tier, assert no two graded exercises sharing an
   item key sit closer than `minGap`, and no present card sits within 2 slots of its own word's first
   graded touch. This is the regression test for the owner's complaint and it must fail the build.
2. **Escalation.** For every stop, assert each item's touch demands are strictly increasing.
3. **No verbatim repeat.** Assert no two exercises in one session share both an item key and an
   identical option ordering. Catches L2, L3 and any future reintroduction.
4. **Position bias.** Over all stops of all courses, assert the correct index distribution is within
   10% of uniform, and no run of 3 identical indices.
5. **String pool.** Assert every `UsableString` has 2 to 6 tokens, no repeated token, and that its
   `display` appears verbatim in the bundle.
6. **No constructed native text.** For every generated exercise across all 119 courses, assert every
   native string shown as correct is either verbatim in the bundle or resolves to a pack entry with a
   non empty `source` and `verifiedBy`. **This is the rule from section 2 and it is the single most
   important assertion in the suite.**
7. **Pack integrity.** Every pattern `wordId` resolves, every `orderFixed` id resolves, every `covers`
   value is in the closed vocabulary, and every point has a source. Print a coverage table.
8. **Capability containment.** Unchanged from v1, extended to the new kinds.
9. **Feasibility.** For every stop, assert `(maxTouches - 1) * minGap + 1 <= slotCount`, so a stop
   that cannot be scheduled is caught at build time rather than producing a silently degraded session.
10. **Audio never gates.** Assert `heardBuild` never appears in a checkpoint or departure, and never
    appears at all when `speakableCode == nil`.

### 8.3 File plan

New files under `Etiqo/`, picked up automatically by the synchronized root group. **Nobody edits
`project.pbxproj`.**

| File | Owns |
|---|---|
| `Core/Grammar.swift` | `GrammarPack`, `GrammarPoint`, `GrammarForm`, `GrammarPattern`, decoding, the loader rules from 4.2, and the "absent degrades to Tier A" behaviour |
| `Core/GameStrings.swift` | `UsableString`, the pool builder, the token inventory, the cloze token chooser |
| `Core/GameSessionPlanner.swift` | `Slot`, `SessionPlan`, the demand ladder, the feasibility test, the greedy scheduler, present placement, the tail reservation |
| `Core/GameConfusion.swift` | The confusion score, near and far distractor selection, position bias |
| `Features/Learn/SentenceExerciseViews.swift` | `sentenceBuild`, `clozeToken`, `orderFix`, `patternSwap`, `heardBuild` views |

Existing files that change, and how much:

| File | Change |
|---|---|
| `Core/GameExerciseFactory.swift` | Templates become bill declarations; the `while graded <` loops go. New builders for E11 to E18. `assemble` gains the position bias guard. Distractor selection moves to `GameConfusion`. This is the biggest edit in the feature. |
| `Core/GameEngine.swift` | Requeue and closers regenerate instead of copying (1.8 items 3, 5, 6). `requeueGap` 3 to 4. |
| `Core/GameCourseBuilder.swift` | `teachingSlots` becomes `2n + 4`. New `.sentences` and `.grammar` stop placement. Capability additions. |
| `Core/GameModels.swift` | New `ExerciseKind` cases, `StopKind.sentences` and `.grammar`, `Demand`, the new payload for cloze and orderFix, `ItemKey` namespaces. |
| `Core/GameScheduler.swift` | New key kinds in `exercise(for:)`. |
| `Core/GameProgress.swift` | Two optional fields, hand written decoder pattern unchanged. |
| `Core/ContentStore.swift` | Load `grammar.json`, optionally. |
| `Resources/grammar.json` | New, phase 1 packs only. |

**Off limits this pass, another agent owns them:** `EtiqoApp.swift`,
`Features/Profile/SettingsView.swift`, and any new `Core/Notifications*.swift`.

### 8.4 Build order

1. `GameSessionPlanner.swift` plus `GameConfusion.swift`, and rewire the existing ten kinds through
   them. **Ship this alone.** It fixes the owner's first complaint with zero new content and zero new
   views, and it is the change most likely to be felt.
2. `GameStrings.swift`, E11 and E12, the `.sentences` stop. Tier A lands for 118 languages.
3. E14 `registerChoice` and E18 note cards. Tier A complete.
4. `Grammar.swift`, `grammar.json` with Spanish only, E13, E15, E16. Prove the pipeline on one
   language end to end before authoring five more.
5. The remaining phase 1 packs.
6. E17 `heardBuild`, last, because it is the only optional one.

Animation (section 6) lands alongside step 1, because the correct and incorrect moments are the ones
the learner sees hundreds of times and they should change on the same build the difficulty does.

---

## 9. Open questions for the owner

1. **Grammar pack count.** Twelve languages get real grammar in phases 1 and 2, out of 119. Is that
   acceptable, or does the honest scoping need to be more visible than a chip on the course header?
   The alternative, generating grammar for all 119, is off the table for the reason in section 2, so
   the real question is only how loudly we say so.
2. **Which six first.** The phase 1 list (Spanish, French, Japanese, Italian, Portuguese, German) is
   ranked on reach plus how visible the mistake is. If the audience skews toward one region, the list
   should follow the audience rather than the country count.
3. **Session length.** The teaching stop grows from 11 graded items to 12, and gains a real production
   item at the end. Is roughly 3 minutes still the target, or is 2 minutes the number to protect?
4. **Sentence stops as their own stop, or folded in.** They are specified as their own stop kind
   because that makes the new material visible on the path. Folding them into teaching stops would
   make courses feel denser rather than longer. Recommend as specified, confirm.
5. **Audio.** `heardBuild` uses the existing verified voice table and works for about 42 of the 119
   languages. It is the biggest realism gain available for free, and it is also the first exercise
   that behaves differently depending on the device. In or out for this pass?
6. **Wrong answer copy on sentence building.** Section 5 E11 replaces "Actually..." with "Here it is
   the way it is written:" because we cannot prove the learner's ordering is ungrammatical. That is
   the honest wording and it is also softer than everywhere else in the game. Confirm the
   inconsistency is intended.

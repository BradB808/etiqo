# The authored course format

The content source for the Learn tab. Written 3 August 2026, when the deep-course rebuild started.

Read `Research/LEARN-ROADMAP.md` first for why this exists. The short version is the owner's own
line: Explore is the phrasebook, Learn is learning the language, and the two must stop sharing a
content source.

This document is the contract. A course file that satisfies it can be dropped in and the app will
teach it. Nothing here may be relaxed by an authoring agent to make a language fit.

---

## 1. Where the files live, and why the names look like that

```
Etiqo/Resources/courses-manifest.json     loaded at launch, small
Etiqo/Resources/course-spanish.json       loaded only when that course is opened
Etiqo/Resources/course-japanese.json
...
```

**Flat names, not a folder.** This project's `project.pbxproj` uses a
`PBXFileSystemSynchronizedRootGroup`, which copies every non-Swift file under `Etiqo/` into the
bundle **root**. The folder is not a namespace. `Etiqo/Resources/Fixtures/progress-v0.json` already
ships as `Etiqo.app/progress-v0.json`, which is why `GameSelfTest` finds it with no `subdirectory:`
argument. A course loader that asks for `subdirectory: "courses"` gets nil.

Two consequences that are not negotiable:

- Every course file is `course-<code>.json`. The prefix keeps them distinguishable from
  `countries.json`, `lexicons.json`, `grammar.json` and `scripts.json`, which share the same flat
  namespace.
- **Duplicate basenames anywhere under `Etiqo/` are a build failure**, not a warning. Nothing may
  be named `course-grammar.json` or collide with an existing resource.

**One file per course, loaded lazily.** `ContentStore.load()` decodes everything before the UI
unblocks. String heavy JSON costs roughly 2 to 5 times its byte size once it is an object graph, so
decoding every course at launch would add 50 to 120 MB resident. The manifest is what launch reads.
A course file is read the first time its course is opened and may be dropped when it closes.

---

## 2. The manifest

```json
{
  "schemaVersion": 1,
  "courses": [
    {
      "code": "spanish",
      "file": "course-spanish",
      "language": "Spanish",
      "depth": "full",
      "cefrCeiling": "A2",
      "unitCount": 24,
      "vocabCount": 812,
      "grammarCount": 71,
      "sentenceCount": 1604,
      "verification": "cross-checked"
    }
  ]
}
```

`depth` is `full`, `standard` or `core`, and it is shown to the learner. A course that only reaches
A1 says so on its card. This is the honest-labelling rule from the roadmap: everything else stays at
traveller depth, clearly labelled as essentials rather than pretending to be a course.

`verification` is `native-reviewed`, `cross-checked` or `single-pass`, and it is the provenance the
app can defend. Nothing claims `native-reviewed` until a native speaker has actually reviewed it.

---

## 3. The course file

```json
{
  "schemaVersion": 1,
  "code": "spanish",
  "language": "Spanish",
  "nativeName": "Español",
  "depth": "full",
  "cefrCeiling": "A2",
  "direction": "ltr",
  "scriptIds": [],
  "latinKey": "es",
  "provenance": { … },
  "vocab": [ … ],
  "grammar": [ … ],
  "sentences": [ … ],
  "units": [ … ]
}
```

`scriptIds` and `latinKey` are repeated here **only so the loader can assert they match
`countries.json`**. The real source stays `Country.languageRefs`. A mismatch is an error, because a
course whose script ids disagree with the country data loses its alphabet prologue silently.

`direction` is `ltr` or `rtl`. It drives tile layout and cloze rendering.

### 3.1 Vocabulary

```json
{
  "native": "hola",
  "nativeAlt": null,
  "roman": "OH-lah",
  "english": "hello",
  "topic": "greetings",
  "pos": "interjection",
  "gender": null,
  "inflectionClass": null,
  "register": null,
  "cefr": "A1",
  "unit": "u01",
  "forms": null,
  "note": null
}
```

**There is no `id` field, deliberately.** `LexWord.id` is `"\(native)|\(english)"` and that string is
the spaced repetition key (`ItemKey.word` makes it `w:hola|hello`). If an author could write the id
by hand it would eventually drift from the two fields it is supposed to be built from, and the drift
would show up as a learner's progress silently detaching from a word. The loader derives it. Authors
cannot get it wrong because they cannot write it.

The same reasoning says: **changing `native` or `english` on a shipped word resets that word's
memory for every existing learner.** Treat both as immutable once a course ships. Fix a typo in
`roman`, `note` or `topic` freely.

- `roman` is a pronunciation respelling for a Latin-script language and a transliteration for a
  non-Latin one. Never empty. When the native form is already read as spelled, repeat it, which is
  what the phrasebook does and what `LexWord.showsRoman` tests for.
- **`nativeAlt` is a second correct spelling of the same word**, and it is deliberately outside the
  id. Japanese needs it because わたし and 私 are one word, and choosing either as `native` is a trap:
  kanji is unreadable before a kanji leg teaches it, and kana means every word gets rewritten later,
  which mints a new id and detaches every learner's memory from it. The same field serves Serbian in
  Cyrillic and Latin, Hindi against Urdu, and simplified against traditional Chinese. It is shown,
  never used as a key, and never the answer to a graded question until a leg has taught its script.
- `pos` is one of `noun verb adj adv pron prep conj det num interjection particle classifier
  copula suffix`. `copula` exists because です is not a verb: it carries politeness and tense but no
  person, and a conjugation drill that treats it as a verb will eventually ask a nonsense question.
  `suffix` exists for bound honorifics like さん.
- `gender` is `m`, `f`, `n`, `c`, a Bantu class such as `class1`, or null. It is a free string so
  that noun-class languages are expressible; it is displayed, never parsed.
- **`inflectionClass` is the separate thing `gender` kept being asked to carry.** It is the
  language-specific class that decides a paradigm: `godan`, `ichidan`, `irregular` for Japanese
  verbs, `adj-i` against `adj-na` for Japanese adjectives, a conjugation number for Latin. Two words
  with the same ending and different classes take different endings, so a drill that cannot read the
  class cannot group correctly. Null where the language has no such distinction.
- `register` is optional here and uses the same values as a sentence's. Most languages do not need
  it, because register is a property of the utterance. Japanese does, because politeness is
  lexicalised in pairs that are not inflectionally related: ありがとう against ありがとうございます.
- `forms` is the inflection paradigm and is what conjugation drills read. Null when the word does
  not inflect or when the paradigm cannot be vouched for. **An unverifiable paradigm is omitted,
  never guessed.** Its keys are not free text: see §3.5.
- `topic` is one of the widened `LexCategory` cases in §6.2.

### 3.2 Grammar points

```json
{
  "id": "es.g.a1.noun-gender",
  "title": "Nouns carry a gender",
  "cefr": "A1",
  "unit": "u03",
  "dimension": "morphology",
  "teach": "Every Spanish noun is masculine or feminine …",
  "examples": [
    {"native": "el libro", "roman": "el LEE-bro", "english": "the book",
     "literal": null, "note": "masculine"}
  ],
  "requiresVocab": ["libro|book", "casa|house"],
  "requiresGrammar": [],
  "forms": null,
  "contrasts": null,
  "source": "…",
  "verifiedBy": "…"
}
```

Ids are dotted and hand-written here, because unlike a word a grammar point has no natural key.
Format: `<lang>.g.<cefr>.<slug>`. **Never reuse or renumber an id**, for the same persistence reason
as words: `ItemKey.grammar` turns it into `g:es.g.a1.noun-gender`.

`teach` is shown verbatim, in the app's voice, never paraphrased at runtime. This matches the
existing `GrammarPoint.teach` contract.

`contrasts` carries minimal pairs for a "which form" question:

```json
"contrasts": [
  {"prompt": "talking to your boss", "correct": "¿Cómo está?", "wrong": ["¿Cómo estás?"]}
]
```

`forms` carries a paradigm table for a conjugation drill, in the same shape as a vocab `forms`.

`literal` on an example is the word-by-word reading, same meaning and same null-when-identical rule
as a sentence's. A word-order point is the whole game in an SOV language and its examples are
exactly where a literal gloss earns its keep. Without the field it ends up inside `note`, where the
app cannot style it differently from an aside.

`dimension` is one of `morphology syntax register orthography phonology pragmatics`. It was free
text and would have fragmented within a dozen languages.

`requiresVocab` and `requiresGrammar` are what the curriculum gate reads. See §5.

### 3.5 Form axes

`forms` is a string-to-string map with no constraint on its keys, which is right structurally and
useless in practice: Spanish inflects for person and number, Japanese for politeness, tense,
polarity and form, and those are orthogonal axes rather than a list. A drill written against
`{"1sg": …}` will render `te` as a person label and ask a question that does not exist.

So the course file declares its own key vocabulary once, at the top level:

```json
"formAxes": {
  "verb": ["1sg", "2sg", "3sg", "1pl", "2pl", "3pl"],
  "noun": ["plural"]
}
```

Japanese declares something else entirely:

```json
"formAxes": {
  "verb": ["dictionary", "masu", "masu-negative", "masu-past", "te", "ta", "nai"],
  "copula": ["polite", "polite-negative", "polite-past", "plain"]
}
```

Keyed by `pos`. The linter checks every `forms` map against the axes its part of speech declares, so
a typo is an error rather than a key nobody reads. The drill reads the axes to label its prompts.

### 3.3 Sentences

```json
{
  "id": "es.s.a1.0042",
  "native": "¿Dónde está el baño?",
  "roman": "DON-de es-TA el BA-nyo",
  "tokens": ["¿Dónde", "está", "el", "baño?"],
  "tokensAreRomanised": false,
  "english": "Where is the bathroom?",
  "literal": "Where is the bathroom?",
  "cefr": "A1",
  "unit": "u05",
  "usesVocab": ["dónde|where", "baño|bathroom"],
  "usesGrammar": ["es.g.a1.estar-location"],
  "register": "neutral",
  "clozeTargets": ["está"],
  "source": "…",
  "verifiedBy": "…"
}
```

**`tokens` is authored, never split at runtime.** Japanese, Thai, Chinese, Khmer, Lao, Burmese and
Dzongkha do not put spaces between words, so splitting on whitespace produces one tile containing
the whole sentence. Where the tokens come from the romanisation rather than the native script, set
`tokensAreRomanised: true`, exactly as `UsableString.isRomanised` already does. The exercise says so
on screen, because implying that Japanese puts spaces there would be dishonest.

`literal` is the word-by-word reading and is what makes a word-order lesson teachable. Null when it
would be identical to `english`.

`clozeTargets` lists which tokens may be blanked. It is authored because the interesting gap is
rarely the first content word, and because blanking the wrong token can produce a sentence with more
than one correct answer.

### 3.4 Units

```json
{
  "id": "u05",
  "title": "Finding your way",
  "cefr": "A1",
  "goal": "Ask where something is and understand the answer.",
  "topic": "directions",
  "teachesVocab": ["dónde|where", "baño|bathroom", "…"],
  "teachesGrammar": ["es.g.a1.estar-location"],
  "teachesScriptRows": [],
  "sentences": ["es.s.a1.0042", "…"]
}
```

`teachesScriptRows` is how a writing system gets taught in stages, and it exists because the
alternative is unusable. `scripts.json` shipped only the 92 base kana, so the honest fix is to add
the voiced series, the small ya/yu/yo, the small tsu and the long vowel bar. Putting all of them in
the alphabet prologue would give Japanese roughly twenty five stops before its first word, and ten
was already the number the owner noticed.

So the prologue teaches the base inventory, alphabet first as promised, and a unit that needs more
declares the rows it opens:

```json
"teachesScriptRows": ["hiragana.dakuten"]
```

The builder inserts a script stop at the head of that unit's leg, and from that point the gate lets
those characters be shown. Characters arrive when the words that need them arrive, which is both
shorter and better teaching than a wall of kana up front.

Every row in `scripts.json` therefore needs a stable `id`. Existing rows keep their contents byte
identical and gain one.

Units are ordered. Order is the whole curriculum. `teachesVocab` is in teaching order, and the
builder chunks it into stops.

---

## 4. How this maps onto the existing engine

The engine is content-agnostic below `Course`, so almost nothing downstream changes.

| Authored | Becomes | Notes |
|---|---|---|
| a vocab entry | `LexWord` | id derived as `native\|english`, so SRS keys stay in the existing space |
| the whole vocab list | a synthesised `Lexicon` | keeps `Course.lexicon` populated, so every existing call site compiles |
| a sentence | `UsableString` with a new `.authored(id)` source case | `tokens` map straight across |
| a grammar point | `GrammarPoint` | the existing type, unchanged |
| a unit | a `Leg` | one leg per unit, plus the alphabet prologue in front |
| a run of a unit's vocab | a `Stop` | `newWordIds` and `reviewWordIds` exactly as today |

The alphabet prologue is unchanged and still comes from `scripts.json`. Alphabet first, every
language, including Latin-script ones. That rule was fixed in build 2 and is not being revisited.

**Stop ids are minted by one helper and are content-addressed**, not ordinal:

```
<code>.<unitId>.<kind>.<n>        spanish.u05.words.2
```

Today the format is interpolated at about ten sites in `GameCourseBuilder`, and a stop id is a
persistence key: `ProgressStore` records completion against it. An ordinal id means inserting a unit
renumbers every stop after it and silently voids a learner's ticks. Content-addressed ids survive
insertion. The v2 to v3 route migration maps the old ids onto the new ones.

---

## 5. The curriculum gate, restated for authored content

The rule the owner cares about most, and the one he has caught failing twice by playing:

> No graded exercise may reference a word, character, grammar point or sentence not already taught,
> as answer **or** distractor.

For authored content this becomes a property of the file itself, checkable before the app ever runs:

1. A sentence may sit in unit *U* only if every id in `usesVocab` and `usesGrammar` is taught in a
   unit whose index is **&le; U**.
2. A grammar point may sit in unit *U* only if every id in `requiresVocab` and `requiresGrammar` is
   taught in a unit whose index is **&le; U**.
3. Every id in `usesVocab`, `usesGrammar`, `requiresVocab`, `requiresGrammar` and `sentences` must
   resolve. A dangling id is an error.
4. For a non-Latin course, every character in a sentence's `native` must be taught by a script stop
   at or before that unit, or the sentence may only be shown in its romanised form. **The linter
   checks this against `scripts.json` rather than deferring it to runtime**, because the Japanese
   probe proved it is the rule most likely to be silently violated: `scripts.json` shipped only the
   92 base kana, so です, ありがとう and じゅう were all unshowable and nothing said so.

   The romanised fallback is real behaviour, not a loophole. A course whose script legs have not yet
   reached a character shows the romanisation, says it is a romanisation, and reveals the native
   form. What is forbidden is showing a character the course has not taught as if the learner should
   be able to read it. Preferring the fallback over fixing the script is still wrong: a Japanese
   course that shows no Japanese for three units is not a Japanese course.

   A course file opts into that fallback with the top level boolean `"romanisedUntilTaught": true`,
   which downgrades every untaught-character finding from a linter error to a warning and tells the
   app to show the romanisation in place of the native form until the row is taught.
5. No sentence's `english` may equal its `native` after normalisation. That is the circular rule,
   and it is why English is not offered as a course at all.

This is enforced twice on purpose. A **linter** rejects a course file at authoring time, and
**`GameSelfTest`** asserts the same properties against the built `Course`. The linter catches the
content, the self-test catches the builder.

---

## 6. Decisions that ripple, recorded so they are not re-litigated

### 6.1 One leg per unit, not the eight-category spine

`GameCourseBuilder` is built on "exactly 50 words in 8 fixed categories" and says so in its own
header comment. A twenty-four unit A1-to-A2 route does not fit inside eight legs. The authored path
therefore builds one leg per unit and reuses the existing chunking arithmetic for stops within a
leg. `GameSelfTest.Limits.minLegs = 8` still passes, because an authored course has more legs, not
fewer.

### 6.2 `LexCategory` gains cases

The closed eight-case enum cannot express an A1 syllabus. It gains `family`, `people`, `home`,
`work`, `travel`, `health`, `weather`, `colours`, `verbs`, `describing`, `smalltalk`, `function`.

`function` is for particles, articles and other grammatical words. It exists because Japanese は, か,
の, を, に and で are among the highest-frequency A1 items in the language and filing them under
`survival` puts は next to はい in a topic-filtered drill, which is the one pairing a beginner must
not see together.

This is safe, and the reason is worth writing down: `LexCategory` is decoded **only** from
`lexicons.json`, and it is **not** persisted in any save file. Adding cases cannot break an existing
learner's progress, and cannot break `lexicons.json`, which never contains the new values. Removing
or renaming an existing case would break both, so nothing existing is touched.

### 6.3 Loading failures must be loud

`ContentStore.load()` currently uses `try?` twice and `?? [:]`. A schema mistake in a new loader
would present as an empty Learn tab with no error and no log. The authored loader reports failures
explicitly and asserts in DEBUG.

### 6.4 A language still needs a country

`GameCatalog` drops any language code that no country in `countries.json` lists, and scripts come
only from `Country.languageRefs`. Authored courses are keyed to codes that already exist there, so
this is a constraint to respect rather than a change to make.

---

## 6.5 The five open questions, decided

The engine map raised these. They are settled here so they are not reopened per language.

**One course per language, not one per level.** `Course.id == code == Lexicon.code ==
CourseProgress.code`, and there is no level dimension anywhere in the save format. `spanish` and
`spanish-A2` cannot both exist without changing the id scheme and the save file. So a course spans
A1 upward and levels are an axis *inside* it. The visa ceremony, `unlockedLegs`, `departureAt` and
`fluentAt` stay per language, which is also what the passport metaphor wants.

**`LexCategory` survives as a display taxonomy.** It stays the thing a stop shows on its card. The
CEFR unit is a second, orthogonal axis carried by the authored file. Replacing the enum would touch
`Leg.category`, `Stop.categories`, `spine`, `situationPlan`, `grammarPlan`, `oddOneOut`'s framing,
`confusablePairs`, `placement` and `GameSelfTest.Limits`, for no gain a new axis does not already
give.

**Two senses of one word are two items.** They differ in `english`, so they differ in the derived
id, so they get separate memory. This falls out of §3.1 rather than needing a rule.

**Migration, not reset, and `unlockedLegs` is recomputed rather than trusted.** Word memory carries
over for free wherever the authored course teaches the same `native|english` pair, and A1 vocabulary
overlaps the phrasebook fifty heavily. Stops and legs get new ids, so `routeSchemaVersion` goes to 3
and their records are rebuilt. The critical detail: `unlockedLegs` is a bare `Int` frontier that
survives any content change, so an existing learner sitting at leg 5 of an eight leg phrasebook
course would silently unlock five legs of a twenty four leg authored course. It has to be
re-derived from what the learner actually knows, not carried across.

**The path has to scale past 58 stops.** A twelve unit A1 course is several times longer than
anything `CoursePathView` renders today. That is a UI task, not a content one, but it is a blocker
for playing the pilot and it is tracked as such.

## 6.6 Consequences found late, recorded so they are not rediscovered

- **`AnswerChecker.normalise` strips all whitespace.** That is right for a single word and wrong for
  a typed sentence: it accepts `dondeestaelbano`. Sentence grading needs its own policy before
  typed translation ships.
- **An unrecognised `ItemKey` prefix used to pass the gate audit silently.** `GameSelfTest` now
  reports it instead. Anything added to `ItemKey.Kind` must be given a rule before it can be graded.
- **An authored sentence has no owning word.** `taughtStrings` finds phrasebook strings through
  their `wordId` or `phraseId`, which an authored sentence does not have, so `curriculum(reviewed:)`
  now records `s:` keys directly. Without that, an authored sentence is graded once in its stop and
  is then invisible to every warm-up afterwards.
- **Already built, do not rebuild:** word bank sentence construction is `sentenceBuild` and gap fill
  is `clozeToken`. Genuinely new are the inflect-the-given-lemma cloze, the conjugation paradigm
  table, and a richer grammar explainer card.

## 7. What an authoring agent must never do

- Invent a paradigm, a gender, or a noun class it cannot support. **Omit instead.** The project has
  refused generated content twice already, once for writing systems and once for low-resource
  lexicons, and the rule both times was verify or omit.
- Write a sentence that uses a word or grammar point the course has not yet taught.
- Write a sentence whose English gloss equals its native form after normalisation.
- Split tokens on whitespace for a language that does not use whitespace.
- Claim `native-reviewed` provenance.
- Touch `lexicons.json`, `scripts.json`, `countries.json`, or anything under `Etiqo/Features/Explore/`.
  Explore is finished. It is a separate product from Learn and it is not part of this work.

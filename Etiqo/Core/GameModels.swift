import SwiftUI

// MARK: - Deterministic randomness
//
// Everything the course builder and the exercise factory do is seeded from strings so that
// the same course, rebuilt on a later launch, is byte-identical. That is what lets a replayed
// stop reshuffle rather than quietly become a different lesson.

enum GameSeed {
    /// FNV-1a. Swift's `Hasher` is seeded per process, so `hashValue` would make "deterministic"
    /// mean "deterministic until the app restarts", which is not the same thing.
    static func hash(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in s.utf8 {
            h ^= UInt64(b)
            h = h &* 0x0000_0100_0000_01b3
        }
        return h
    }

    static func combine(_ parts: String...) -> UInt64 { hash(parts.joined(separator: "|")) }
}

/// SplitMix64. Small, stable across OS versions, and reproducible, which
/// `SystemRandomNumberGenerator` deliberately is not.
struct GameRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }
    init(_ seed: String) { self.init(seed: GameSeed.hash(seed)) }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension Array {
    /// Deterministic pick of `n` elements, order preserved from the shuffle.
    func sampled(_ n: Int, using rng: inout GameRandom) -> [Element] {
        guard n > 0 else { return [] }
        guard count > n else { return shuffled(using: &rng) }
        return shuffled(using: &rng).prefix(n).map { $0 }
    }
}

// MARK: - Item keys
//
// One flat key space per course, shared by the memory model, the scheduler and the summary.
// Human readable on purpose: a key you can read in a JSON dump is a key you can debug.

enum ItemKey {
    static func word(_ id: String) -> String { "w:\(id)" }
    static func word(_ w: LexWord) -> String { "w:\(w.id)" }
    static func character(script: String, char: String) -> String { "c:\(script):\(char)" }
    static func phrase(country: String, native: String) -> String { "p:\(country):\(native)" }
    static func tip(code: String, index: Int) -> String { "t:\(code):\(index)" }
    /// `UsableString.id` already carries its own `s:` prefix, so the string's id *is* its memory
    /// key. Prefixing again would give `s:s:por favor|please`, and the grammar packs already
    /// reference strings in the single-prefix form, so the two have to agree.
    static func string(_ id: String) -> String { id.hasPrefix("s:") ? id : "s:\(id)" }
    static func grammar(_ pointId: String) -> String { "g:\(pointId)" }
    static func grammar(_ pointId: String, filler: String) -> String { "g:\(pointId):\(filler)" }

    enum Kind: String {
        case word = "w", character = "c", phrase = "p", tip = "t"
        case string = "s", grammar = "g", unknown = "?"
    }

    static func kind(of key: String) -> Kind {
        guard let head = key.split(separator: ":", maxSplits: 1).first else { return .unknown }
        return Kind(rawValue: String(head)) ?? .unknown
    }

    /// The `LexWord.id` inside a word key, for looking the word back up in the lexicon.
    static func wordId(from key: String) -> String? {
        key.hasPrefix("w:") ? String(key.dropFirst(2)) : nil
    }

    /// The grammar point behind a `g:` key, with any pattern filler stripped back off.
    static func pointId(from key: String) -> String? {
        guard key.hasPrefix("g:") else { return nil }
        let body = key.dropFirst(2)
        // Point ids are dotted, never colon separated, so the first colon can only be the filler.
        return body.split(separator: ":", maxSplits: 1).first.map(String.init)
    }
}

// MARK: - Demand
//
// One ordered scale for how hard a question is, used by the session planner for three separate
// rules: an item's second touch in a session must sit above its first, the level an item enters
// at comes from its mastery rather than from its position in a template, and a closer is asked
// at the level a person who knows the word can answer rather than at the beginner level.

enum Demand: Int, Hashable, Comparable, CaseIterable {
    /// Meet it. Present cards and script rows, ungraded.
    case d0 = 0
    /// Recognise it. Four options, the answer is on screen.
    case d1
    /// Recall it. The answer is not on screen in the prompt's own language.
    case d2
    /// Produce it. Tiles, typing, building a sentence.
    case d3
    /// Apply it. Use it in a situation, or choose the right register.
    case d4

    static func < (a: Demand, b: Demand) -> Bool { a.rawValue < b.rawValue }

    var next: Demand { Demand(rawValue: rawValue + 1) ?? .d4 }

    /// Where an item enters a session, from its current mastery.
    static func floor(mastery m: Double) -> Demand {
        m < 0.35 ? .d1 : (m < 0.70 ? .d2 : .d3)
    }
}

// MARK: - Tiers

/// The same content, three times, harder each pass. This enum carries the whole difficulty ramp:
/// the factory reads it, the UI never has to.
enum ExerciseTier: Int, Codable, Hashable, CaseIterable, Comparable {
    case learned = 0, polished = 1, fluent = 2

    static func < (a: ExerciseTier, b: ExerciseTier) -> Bool { a.rawValue < b.rawValue }

    var title: String {
        switch self {
        case .learned:  return "Learned"
        case .polished: return "Polished"
        case .fluent:   return "Fluent"
        }
    }

    var blurb: String {
        switch self {
        case .learned:  return "You have met every word here."
        case .polished: return "No romanisation to lean on."
        case .fluent:   return "Recall it cold, in the script, typed."
        }
    }

    /// Romanisation under native options. Hiding it is most of the difficulty ramp.
    var showsRoman: Bool { self == .learned }
    /// At Fluent the English gloss goes away wherever a native prompt can carry the question.
    var hidesGloss: Bool { self == .fluent }
    /// Typing replaces tapping from Polished up.
    var prefersTyping: Bool { self != .learned }
}

// MARK: - Exercise kinds

enum ExerciseKind: String, Codable, Hashable, CaseIterable {
    // Not graded, shown before the drill that uses them.
    case present
    case scriptRow

    // Script and alphabet.
    case glyphRecognition        // character  -> romanisation
    case glyphRecall             // romanisation -> character
    case spotTheCharacter        // which of these appears in this word
    case letterSound             // Latin variant: character -> description
    case spellingChoice          // which spelling is right

    // Vocabulary.
    case wordToMeaning
    case meaningToWord
    case transliterationRead
    case tileWord
    case tilePhrase
    case matchPairs
    case oddOneOut
    case typedRecall
    case numeralDrill            // numeral -> native number word
    case numeralRecall           // native number word -> numeral
    case tipRecall

    // Culture.
    case situationSay
    case situationDo
    case borders

    // Sentences and grammar. Every one of these either rearranges, removes a token from, or
    // chooses between strings the bundle already ships, or reads a grammar pack entry verbatim.
    // No code path here builds a native string that was not authored.
    case grammarNote             // ungraded card: the lexicon note, or a pack's teach line
    case noteRecall              // that note, asked back against other languages' notes
    case sentenceBuild           // tiles of a shipped multi-word string, in the shipped order
    case clozeToken              // one token removed, four real tokens offered
    case registerChoice          // who are you talking to, from a shipped context line
    case formChoice              // which form, from a grammar pack's variants
    case orderFix                // which adjacent pair is the wrong way round
    case patternSwap             // same authored frame, a different filler from the lexicon

    var isGraded: Bool { self != .present && self != .scriptRow && self != .grammarNote }

    /// The rung this kind sits on. Exactly one per kind: the planner reads it both ways, to pick
    /// a kind for a demand and to check that a second touch really is harder than the first.
    var demand: Demand {
        switch self {
        case .present, .scriptRow, .grammarNote:
            return .d0
        case .wordToMeaning, .glyphRecognition, .numeralRecall, .spotTheCharacter,
             .matchPairs, .tipRecall, .letterSound, .noteRecall:
            return .d1
        case .meaningToWord, .glyphRecall, .numeralDrill, .transliterationRead,
             .oddOneOut, .spellingChoice, .clozeToken:
            return .d2
        case .tileWord, .tilePhrase, .typedRecall, .sentenceBuild, .formChoice, .orderFix:
            return .d3
        case .situationSay, .situationDo, .borders, .registerChoice, .patternSwap:
            return .d4
        }
    }

    /// `matchPairs` and `oddOneOut` grade several keys at once. They hold the gap ledger for
    /// every key they carry, but they never count as an escalation step: a match up does not
    /// test a word harder than the drill before it, and odd one out tests the category rather
    /// than the word (which is also why the engine promotes nothing for it).
    var isSetItem: Bool { self == .matchPairs || self == .oddOneOut }

    /// Some prompts are the very thing being asked about. A speaker on か in "how is it read?"
    /// reads the four options out loud for you, and the same goes for picking a romanisation, so
    /// those two prompts stay silent. Hearing them is offered everywhere else.
    var promptCanBeSpoken: Bool {
        switch self {
        case .glyphRecognition, .transliterationRead, .letterSound, .spellingChoice: return false
        // The cloze prompt has a hole in it, and reading the hole aloud either says nothing or
        // gives the answer away depending on how the synthesiser handles the blank.
        case .clozeToken, .orderFix: return false
        default: return true
        }
    }

    var label: String {
        switch self {
        case .present, .scriptRow:  return "New"
        case .grammarNote:          return "Worth knowing"
        case .noteRecall:           return "How it works"
        case .sentenceBuild:        return "Put it together"
        case .clozeToken:           return "Fill the gap"
        case .registerChoice:       return "Who are you talking to"
        case .formChoice:           return "Which form"
        case .orderFix:             return "Out of place"
        case .patternSwap:          return "Say it about something else"
        case .glyphRecognition:     return "Read the character"
        case .glyphRecall:          return "Find the character"
        case .spotTheCharacter:     return "Spot it"
        case .letterSound:          return "Letter and sound"
        case .spellingChoice:       return "Spelling"
        case .wordToMeaning:        return "What does it mean"
        case .meaningToWord:        return "Say it"
        case .transliterationRead:  return "Read it aloud"
        case .tileWord, .tilePhrase: return "Build it"
        case .matchPairs:           return "Match up"
        case .oddOneOut:            return "Odd one out"
        case .typedRecall:          return "Type it"
        case .numeralDrill, .numeralRecall: return "Numbers"
        case .tipRecall:            return "How it sounds"
        case .situationSay, .situationDo: return "Read the room"
        case .borders:              return "One language, many borders"
        }
    }
}

// MARK: - Exercise payloads

struct ChoiceOption: Identifiable, Hashable {
    let id: String
    let text: String
    /// Romanisation or gloss under the main line. Nil when the tier hides it.
    let secondary: String?
    /// Native script, so the UI knows to use `Font.nativeText` and to honour RTL.
    let isNative: Bool

    init(id: String, text: String, secondary: String? = nil, isNative: Bool = false) {
        self.id = id
        self.text = text
        self.secondary = secondary
        self.isNative = isNative
    }
}

struct ChoicePrompt: Hashable {
    var instruction: String
    var display: String
    var displaySecondary: String?
    var isNativeDisplay: Bool = false
    /// Set for numeral drills, where the prompt is a digit in a plate rather than text.
    var isNumeral: Bool = false
}

struct ChoiceExercise: Hashable {
    var prompt: ChoicePrompt
    var options: [ChoiceOption]
    var correctIndex: Int
    var teachingLine: String?
    var isRightToLeft: Bool = false

    var correct: ChoiceOption { options[min(max(0, correctIndex), options.count - 1)] }
}

enum TileMode: String, Hashable, Codable {
    case syllable, character, word

    var instruction: String {
        switch self {
        case .syllable:  return "Build the word, syllable by syllable"
        case .character: return "Spell it out"
        case .word:      return "Put it in order"
        }
    }
}

struct Tile: Identifiable, Hashable {
    let id: String
    let text: String
    let isDecoy: Bool
}

struct TileExercise: Hashable {
    var instruction: String
    var gloss: String
    /// The assembled answer, shown on reveal.
    var answer: String
    var tiles: [Tile]
    var solution: [String]        // tile ids, in order
    var mode: TileMode
    var isRightToLeft: Bool = false
    var teachingLine: String?

    var slotCount: Int { solution.count }
}

struct MatchPair: Identifiable, Hashable {
    let id: String
    let native: String
    let roman: String?
    let english: String
    let itemKey: String
}

struct MatchExercise: Hashable {
    var instruction: String
    var pairs: [MatchPair]
    var leftOrder: [String]       // pair ids down the native column
    var rightOrder: [String]      // pair ids down the English column
    var isRightToLeft: Bool = false
}

struct TypedExercise: Hashable {
    var instruction: String
    var gloss: String
    /// What we compare against. Romanisation for non-Latin courses, never a script keyboard.
    var answer: String
    var alternatives: [String] = []
    /// Other words this course teaches that sit within one character of `answer`. Typing one of
    /// them is a different word, not a typo, and the near-miss credit must not swallow it.
    var confusables: [String] = []
    /// Revealing the first character costs the first-try bonus, not correctness.
    var hint: String
    var native: String
    var teachingLine: String?
}

struct PresentCard: Hashable {
    var native: String
    var roman: String?
    var english: String
    var categoryTitle: String?
    var symbol: String
    var note: String?
    var isRightToLeft: Bool = false
}

struct ScriptRowCard: Hashable {
    var scriptId: String
    var scriptName: String
    var label: String
    var note: String
    var chars: [ScriptChar]
    /// Only on the first script stop of a course, where it is the first thing the user reads.
    var learnFirst: String?
    var isRightToLeft: Bool = false
}

/// One scene of Read the room. Two graded beats share it, so the UI can keep the same card up.
struct SituationScene: Identifiable, Hashable {
    let id: String
    let setting: String
    let moment: String
    let countryId: String
    let countryName: String
    let emojiFlag: String
    /// The phrase's own `context` line, verbatim. It is the teaching, and it is already written.
    let reveal: String
    let card: CustomsCard
}

/// The collectible. One per cleared scene, shown on the path and on the language visa.
struct CustomsCard: Identifiable, Hashable, Codable {
    let id: String
    let native: String
    let roman: String
    let english: String
    let context: String
    let countryId: String
    let emojiFlag: String
}

enum ExerciseContent: Hashable {
    case choice(ChoiceExercise)
    case tiles(TileExercise)
    case match(MatchExercise)
    case typed(TypedExercise)
    case present(PresentCard)
    case scriptRow(ScriptRowCard)
}

// MARK: - Sentence and grammar side-car
//
// The new kinds all answer through one of the six payloads above, so every one of them is
// playable on the views that already exist. A seventh `ExerciseContent` case would break the
// exhaustive switch in the player and leave the game unrunnable until the UI caught up, which is
// the wrong order to land an engine change in. `detail` carries the extra structure a dedicated
// view will want (which token is blank, which pair is swapped, the native script under a
// romanised sentence) and is nil for everything else, so nothing has to read it.

/// Where the blank is, so a view can draw a ruled gap in place rather than four dashes.
struct ClozeDetail: Hashable {
    var tokens: [String]
    var blankIndex: Int
    var answer: String
    var display: String
    /// Native script beneath a romanised assembly, for the languages that do not use spaces.
    var nativeReveal: String?
    var isRomanised: Bool
}

/// The pair that is the wrong way round, by index into `tokens`.
struct OrderFixDetail: Hashable {
    var tokens: [String]
    var swappedIndex: Int
    var correctTokens: [String]
    var display: String
}

/// A built sentence, for the "slots close into one line" reveal.
struct SentenceDetail: Hashable {
    var tokens: [String]
    var display: String
    var gloss: String
    var nativeReveal: String?
    var isRomanised: Bool
    var context: String?
}

enum ExerciseDetail: Hashable {
    case cloze(ClozeDetail)
    case orderFix(OrderFixDetail)
    case sentence(SentenceDetail)
}

struct Exercise: Identifiable, Hashable {
    let id: String
    let kind: ExerciseKind
    let tier: ExerciseTier
    /// Memory keys this item grades. `oddOneOut` and `matchPairs` carry several.
    let itemKeys: [String]
    let content: ExerciseContent
    let scene: SituationScene?
    /// Extra structure for the sentence and grammar kinds. Nil everywhere else.
    let detail: ExerciseDetail?

    init(id: String,
         kind: ExerciseKind,
         tier: ExerciseTier,
         itemKeys: [String],
         content: ExerciseContent,
         scene: SituationScene? = nil,
         detail: ExerciseDetail? = nil) {
        self.id = id
        self.kind = kind
        self.tier = tier
        self.itemKeys = itemKeys
        self.content = content
        self.scene = scene
        self.detail = detail
    }

    var isGraded: Bool { kind.isGraded }

    var choice: ChoiceExercise? { if case .choice(let c) = content { return c }; return nil }
    var tiles: TileExercise? { if case .tiles(let t) = content { return t }; return nil }
    var match: MatchExercise? { if case .match(let m) = content { return m }; return nil }
    var typed: TypedExercise? { if case .typed(let t) = content { return t }; return nil }
    var presentCard: PresentCard? { if case .present(let p) = content { return p }; return nil }
    var rowCard: ScriptRowCard? { if case .scriptRow(let r) = content { return r }; return nil }

    var cloze: ClozeDetail? { if case .cloze(let c)? = detail { return c }; return nil }
    var orderFix: OrderFixDetail? { if case .orderFix(let o)? = detail { return o }; return nil }
    var sentence: SentenceDetail? { if case .sentence(let s)? = detail { return s }; return nil }
}

// MARK: - Outcomes

enum AnswerOutcome: String, Hashable {
    case correctFirstTry, correctAfterRetry, incorrect

    var isCorrect: Bool { self != .incorrect }
}

/// What the player screen shows after a tap. Never colour alone: icon, word and colour.
struct AnswerFeedback: Hashable {
    var outcome: AnswerOutcome
    var headline: String
    var detail: String?
    var correctText: String?
    var miles: Int
    var combo: Int
    var willRequeue: Bool

    var isCorrect: Bool { outcome.isCorrect }
    var symbol: String { outcome.isCorrect ? "checkmark.circle.fill" : "info.circle.fill" }
    /// Amber, never red. A wrong answer is information, not a telling off.
    var tint: Color { outcome.isCorrect ? CU.C.success : CU.C.warning }
}

// MARK: - Answer checking

enum AnswerChecker {

    /// Leading articles are noise in recall. "the bill" and "bill" are the same knowledge.
    private static let leadingArticles = ["the ", "a ", "an ", "to ", "el ", "la ", "le ", "les ", "der ", "die ", "das "]

    /// Case, accents, width, hyphens, apostrophes and every run of whitespace go away.
    /// Recall is the thing being graded here, not typography.
    static func normalise(_ raw: String) -> String {
        var s = raw.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
                            locale: nil)
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        for article in leadingArticles where s.hasPrefix(article) {
            s = String(s.dropFirst(article.count))
            break
        }
        let dropped: Set<Character> = ["-", "'", "\u{2019}", "\u{2018}", "`", ".", ",", "!", "?", "/"]
        s = String(s.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) }
            .map(Character.init)
            .filter { !dropped.contains($0) })
        return s
    }

    static func levenshtein(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var prev = Array(0...y.count)
        var cur = [Int](repeating: 0, count: y.count + 1)
        for i in 1...x.count {
            cur[0] = i
            for j in 1...y.count {
                let cost = x[i - 1] == y[j - 1] ? 0 : 1
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
            }
            swap(&prev, &cur)
        }
        return prev[y.count]
    }

    enum TypedVerdict: Hashable {
        case exact
        /// One character out on a word long enough for that to be a slip, not a guess.
        case close
        case wrong
    }

    static func check(typed: String,
                      against answer: String,
                      alternatives: [String] = [],
                      confusables: [String] = []) -> TypedVerdict {
        let t = normalise(typed)
        guard !t.isEmpty else { return .wrong }
        let targets = ([answer] + alternatives).map(normalise).filter { !$0.isEmpty }
        guard !targets.isEmpty else { return .wrong }
        if targets.contains(t) { return .exact }
        // "devet" is one character from "deset", and it is also the Bulgarian for nine. A slip is
        // only a slip when what was typed is not itself a word this course teaches.
        guard !confusables.map(normalise).contains(t) else { return .wrong }
        for target in targets where target.count >= 4 && levenshtein(t, target) <= 1 { return .close }
        return .wrong
    }

    /// Tile assembly is graded on what the tiles say, not on which of them was tapped. "Bitte"
    /// splits into two identical `t` tiles and the tray is shuffled, so an id comparison rejects
    /// half of the correctly spelled answers.
    static func tilesMatch(_ placed: [String], solution: [String], tiles: [Tile]) -> Bool {
        guard placed.count == solution.count else { return false }
        if placed == solution { return true }
        let text = Dictionary(tiles.map { ($0.id, $0.text) }, uniquingKeysWith: { a, _ in a })
        return placed.map { text[$0] ?? $0 } == solution.map { text[$0] ?? $0 }
    }
}

// MARK: - Sentence answers
//
// A word and a sentence are not the same kind of answer, and one rule cannot grade both.
//
// `normalise` above throws every space away, which is right for a word: "por favor" and
// "porfavor" are the same two-word answer to "how do you say please", and nobody typing on a
// phone should lose a word to a missing space. Applied to a sentence the same rule accepts
// "dondeestaelbano" for "Donde esta el bano", and it accepts any run-together mash of the right
// letters, which is the opposite of what a sentence exercise is for. Word order and word
// boundaries ARE the lesson here.
//
// So sentences get their own policy, and the word policy is untouched: `check(typed:against:)`
// and `tilesMatch` still behave exactly as they did, because 110 courses grade words through
// them and they are correct for what they do.
//
// The rule, stated once:
//
//   A sentence is graded on its words, in order. Each word is compared after its own
//   normalisation, so how the learner typed a word is forgiving; whether they wrote it, and
//   where, is not.
//
// What is forgiven, and why:
//
//   Case and width.        Never carried meaning in any of these courses, and the phone keyboard
//                          capitalises the first word on its own.
//   Punctuation.           Dropped from both sides, and a token that is nothing but punctuation
//                          (the slash in "alstublieft / alsjeblieft") is neither required nor
//                          penalised. Spanish opens a question with an inverted mark that lives
//                          behind three taps on an English keyboard, Japanese ends one with 。,
//                          and no exercise in this app teaches punctuation. Grading it would
//                          test the keyboard.
//   Accents.               Folded, so "esta" passes for "está". This is the one that is genuinely
//                          arguable: the accent is what separates "esta" (this) from "está" (is),
//                          so the two are different Spanish words. It is forgiven anyway, for
//                          three reasons. The word checker has folded diacritics since the first
//                          course and a sentence marked harder than its own words would be
//                          incoherent. Nothing in the app ever teaches where the accent goes, so
//                          failing it tests something we never taught. And typing á needs a long
//                          press, which measures patience rather than Spanish. It is not silently
//                          forgiven, though: the word is marked `.accentSlip` and `note` carries
//                          the written form, so the learner is told how it is spelled while still
//                          being told they were right.
//   One typo, once.        A single character out on a word of four or more, on at most one word
//                          of the sentence, is a slip and is credited as `.close`, the same shape
//                          the word checker already uses. Two of them is a guess, not a slip.
//                          A word that is itself a word this course teaches is never a typo, the
//                          same guard `confusables` gives the word checker.
//
// What is not forgiven, and why:
//
//   A missing word.        Reported at the position it should have been. Leaving out the particle
//                          is exactly the mistake the sentence track exists to catch.
//   An extra word.         Reported with the position it was inserted at.
//   Wrong order.           Falls out of comparing in order: a swapped pair reads as two wrong
//                          words, which is what the learner needs pointed at.
//   A missing space.       In a language that writes spaces. This is the whole bug.
//
// And the seven languages that write no spaces at all:
//
//   Japanese, Thai, Chinese, Khmer, Lao, Burmese and Dzongkha cannot be split on whitespace, which
//   is why the authored sentence ships its own `tokens` array. Grading happens against those
//   tokens either way. Where a spaced language requires the learner's spaces to fall on the token
//   boundaries, an unspaced one cannot: writing 私はパンを食べます with no spaces is not a slip,
//   it is how Japanese is written, and demanding spaces would teach a falsehood. So for those
//   sentences a fully run-together answer is read back by consuming the authored tokens off the
//   front of it in order, and it passes. The same allowance covers a romanised sentence, whose
//   spaces we invented for the tiles: "korewapandesu" and "kore wa pan desu" are both accepted.
//   What is still refused there is a wrong or missing token, because consumption stops dead when
//   the next authored token is not what comes next. The cost of the allowance is stated honestly
//   in `spacing`: a run-together answer gets no typo credit and no accent note, because with no
//   boundaries to hold on to there is no way to tell a slipped character from a different word.

extension AnswerChecker {

    /// Whether the learner's spaces have to land on the word boundaries. Derived from the shipped
    /// string rather than from a list of language codes, because the data already knows: a display
    /// with no whitespace in it is a language that writes none, and a romanised display's spaces
    /// are ours rather than the language's.
    enum SentenceSpacing: Hashable {
        /// Whitespace marks the word boundaries, so it is part of the answer.
        case wordsAreSpaced
        /// The language writes no spaces, or the spaces on screen are a romanisation's. Both a
        /// spaced and a run-together answer are accepted.
        case wordsRunTogether
    }

    /// What the sentence check is graded against. Everything it needs, and nothing that ties it
    /// to one payload, so a typed sentence and an assembled one go through the same rule.
    struct SentenceAnswer: Hashable {
        /// The authored tokens, in the shipped order, verbatim.
        var tokens: [String]
        /// The shipped string, for the reveal and for the accent note.
        var display: String
        var spacing: SentenceSpacing
        /// Other words this course teaches. A near miss that is one of them is a different word,
        /// not a typo, exactly as `confusables` does for a single word.
        var knownTokens: Set<String>

        init(tokens: [String],
             display: String,
             spacing: SentenceSpacing,
             knownTokens: Set<String> = []) {
            self.tokens = tokens
            self.display = display
            self.spacing = spacing
            self.knownTokens = knownTokens
        }

        init(_ detail: SentenceDetail, knownTokens: Set<String> = []) {
            self.init(tokens: detail.tokens,
                      display: detail.display,
                      spacing: SentenceSpacing.of(display: detail.display,
                                                  isRomanised: detail.isRomanised),
                      knownTokens: knownTokens)
        }

        init(_ string: UsableString, knownTokens: Set<String> = []) {
            self.init(tokens: string.tokens,
                      display: string.display,
                      spacing: SentenceSpacing.of(display: string.display,
                                                  isRomanised: string.isRomanised),
                      knownTokens: knownTokens)
        }
    }

    /// One word of the answer, judged.
    enum TokenVerdict: Hashable {
        case correct
        /// Right word, accents missing or wrong. Credited, and worth saying out loud.
        case accentSlip
        /// One character out on a word long enough for that to be a slip.
        case typo
        case wrong
        /// The learner did not write this word at all.
        case missing

        /// Both of these are passes. The view should not put a mark against them.
        var isRight: Bool { self == .correct || self == .accentSlip }
    }

    /// A word of the authored answer with what the learner put in its place. `index` is the
    /// position in the authored sentence, which is also the slot index in a build exercise.
    struct TokenMark: Identifiable, Hashable {
        let index: Int
        /// The authored token, verbatim, for the reveal.
        let expected: String
        /// What the learner wrote there, verbatim. Nil when they wrote nothing.
        let given: String?
        let verdict: TokenVerdict

        var id: Int { index }
        var isRight: Bool { verdict.isRight }
    }

    /// A word the learner added. `before` is the position in the authored answer it arrived in
    /// front of, and equals the token count when it was tacked on the end.
    struct ExtraWord: Identifiable, Hashable {
        let text: String
        let before: Int

        var id: String { "\(before):\(text)" }
    }

    /// The whole judgement. `verdict` is the grade, the rest is what the view needs to point at
    /// the word that went wrong rather than saying "not quite" about six words at once.
    struct SentenceMark: Hashable {
        /// One entry per authored token, in order.
        var tokens: [TokenMark]
        var extras: [ExtraWord]
        /// The same three-way grade the word checker returns, so a caller can switch on one type.
        var verdict: TypedVerdict
        /// The shipped string, carried through for the reveal.
        var display: String

        var isCorrect: Bool { verdict != .wrong }

        /// Where to draw the learner's eye. The first word that is not a pass, or the position of
        /// the first added word when every authored word was right.
        var firstProblemIndex: Int? {
            if let i = tokens.first(where: { !$0.isRight })?.index { return i }
            return extras.first?.before
        }

        var hasAccentSlips: Bool { tokens.contains { $0.verdict == .accentSlip } }

        /// One line the player screen can show under a pass. Nil when there is nothing to add,
        /// because a correct answer with nothing to say should say nothing.
        var note: String? {
            guard verdict != .wrong, hasAccentSlips, !display.isEmpty else { return nil }
            return "Right. It is written \(display)"
        }
    }

    // MARK: Token normalisation

    /// A single word, folded for comparison. Case and width go, punctuation and whitespace go,
    /// accents stay so the caller can tell an accent slip from a match.
    ///
    /// Deliberately not `normalise`. That one also strips a leading article, which is right for a
    /// whole word answer ("the bill" and "bill" are the same knowledge) and wrong inside a
    /// sentence, where dropping "el" from "el baño" would delete a word the learner has to write.
    /// The two agree on every token today, because the article list is written with trailing
    /// spaces and a token has none. This exists so that adding "el" without its space to that list
    /// cannot quietly change how sentences are graded.
    static func normaliseToken(_ raw: String) -> String {
        let folded = raw.folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
        var out = String.UnicodeScalarView()
        for u in folded.unicodeScalars
        where !CharacterSet.whitespacesAndNewlines.contains(u)
            && !CharacterSet.punctuationCharacters.contains(u) {
            out.append(u)
        }
        return String(out)
    }

    /// The accent-blind form of an already normalised token. The comparison that actually decides
    /// right and wrong; `normaliseToken` on its own only decides whether to mention the accents.
    static func foldAccents(_ token: String) -> String {
        token.folding(options: [.diacriticInsensitive], locale: nil)
    }

    // MARK: The check

    /// Grade a typed sentence.
    static func check(sentence typed: String, against answer: SentenceAnswer) -> SentenceMark {
        let expected = pieces(ofAuthored: answer.tokens)
        // Nothing to grade against means nothing to be wrong about, and refusing the answer would
        // punish the learner for a content gap. The lint and the self test both catch that upstream.
        guard !expected.isEmpty else {
            return SentenceMark(tokens: [], extras: [], verdict: .exact, display: answer.display)
        }
        let given = pieces(ofTyped: typed)
        let known = Set(answer.knownTokens.map { foldAccents(normaliseToken($0)) })

        let spaced = aligned(given: given, expected: expected, known: known, display: answer.display)
        guard answer.spacing == .wordsRunTogether, spaced.verdict != .exact else { return spaced }

        // Only now, and only for a language whose sentences carry no spaces of their own.
        let joined = consumed(given: given, expected: expected, display: answer.display)
        return better(spaced, joined)
    }

    /// Grade an assembled sentence, for the sake of showing which slot is wrong. `tilesMatch`
    /// stays the grading rule for a build exercise: two answers to the same question cannot both
    /// be the truth, and the engine already asks that one.
    ///
    /// Always graded as spaced, whatever the language does, because every tile holds a whole
    /// authored token and the only thing a build can get wrong is which token went where.
    static func check(placed: [String], tiles: [Tile], against answer: SentenceAnswer) -> SentenceMark {
        let text = Dictionary(tiles.map { ($0.id, $0.text) }, uniquingKeysWith: { a, _ in a })
        var spacedAnswer = answer
        spacedAnswer.spacing = .wordsAreSpaced
        return check(sentence: placed.map { text[$0] ?? $0 }.joined(separator: " "),
                     against: spacedAnswer)
    }

    // MARK: Pieces

    /// A word with both forms kept: the verbatim one to show, the folded one to compare.
    private struct Piece: Hashable {
        let raw: String
        let key: String
        let bare: String
    }

    private static func piece(_ raw: String) -> Piece {
        let key = normaliseToken(raw)
        return Piece(raw: raw, key: key, bare: foldAccents(key))
    }

    /// The authored tokens, with pure punctuation dropped and any token that carries its own space
    /// split at it. An authored "por favor" is two words to anyone typing it, and grading it as
    /// one would mark a correctly typed answer as a wrong word plus an extra.
    private static func pieces(ofAuthored tokens: [String]) -> [Piece] {
        tokens
            .flatMap { $0.split(whereSeparator: \.isWhitespace).map(String.init) }
            .map(piece)
            .filter { !$0.key.isEmpty }
    }

    private static func pieces(ofTyped raw: String) -> [Piece] {
        raw.split(whereSeparator: \.isWhitespace)
            .map { piece(String($0)) }
            .filter { !$0.key.isEmpty }
    }

    // MARK: Word by word

    private enum Op {
        case pair(given: Int, expected: Int)
        case extra(given: Int)
        case missing(expected: Int)
    }

    /// Word by word, in order, with a Levenshtein alignment over the tokens so that one dropped
    /// word does not report every word after it as wrong.
    private static func aligned(given: [Piece],
                                expected: [Piece],
                                known: Set<String>,
                                display: String) -> SentenceMark {
        var marks: [TokenMark] = []
        var extras: [ExtraWord] = []

        for op in operations(given: given, expected: expected) {
            switch op {
            case .pair(let g, let e):
                marks.append(TokenMark(index: e,
                                       expected: expected[e].raw,
                                       given: given[g].raw,
                                       verdict: judge(given: given[g],
                                                      expected: expected[e],
                                                      known: known)))
            case .missing(let e):
                marks.append(TokenMark(index: e,
                                       expected: expected[e].raw,
                                       given: nil,
                                       verdict: .missing))
            case .extra(let g):
                extras.append(ExtraWord(text: given[g].raw, before: marks.count))
            }
        }

        let typos = marks.filter { $0.verdict == .typo }.count
        let verdict: TypedVerdict
        if marks.allSatisfy(\.isRight), extras.isEmpty {
            verdict = .exact
        } else if typos == 1, extras.isEmpty, marks.allSatisfy({ $0.isRight || $0.verdict == .typo }) {
            // The same allowance the word checker makes, spent once per sentence. Two slips in one
            // sentence is a guess wearing a slip's clothes.
            verdict = .close
        } else {
            verdict = .wrong
        }
        return SentenceMark(tokens: marks, extras: extras, verdict: verdict, display: display)
    }

    private static func judge(given: Piece, expected: Piece, known: Set<String>) -> TokenVerdict {
        if given.key == expected.key { return .correct }
        if given.bare == expected.bare { return .accentSlip }
        // Long enough that a single character out is a finger, not a different word, and not
        // itself something this course teaches.
        if expected.bare.count >= 4,
           !known.contains(given.bare),
           levenshtein(given.bare, expected.bare) <= 1 { return .typo }
        return .wrong
    }

    /// Standard edit distance over whole tokens, walked back into a list of operations. Diagonal
    /// wins a tie so that a mistyped word reads as one wrong word rather than as a missing word
    /// next to an added one.
    private static func operations(given: [Piece], expected: [Piece]) -> [Op] {
        let n = given.count, m = expected.count
        var cost = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        for i in 0...n { cost[i][0] = i }
        for j in 0...m { cost[0][j] = j }
        if n > 0 && m > 0 {
            for i in 1...n {
                for j in 1...m {
                    let same = given[i - 1].bare == expected[j - 1].bare ? 0 : 1
                    cost[i][j] = min(cost[i - 1][j - 1] + same,
                                     cost[i - 1][j] + 1,
                                     cost[i][j - 1] + 1)
                }
            }
        }

        var ops: [Op] = []
        var i = n, j = m
        while i > 0 || j > 0 {
            if i > 0, j > 0 {
                let same = given[i - 1].bare == expected[j - 1].bare ? 0 : 1
                if cost[i][j] == cost[i - 1][j - 1] + same {
                    ops.append(.pair(given: i - 1, expected: j - 1))
                    i -= 1; j -= 1
                    continue
                }
            }
            if i > 0, cost[i][j] == cost[i - 1][j] + 1 {
                ops.append(.extra(given: i - 1))
                i -= 1
                continue
            }
            ops.append(.missing(expected: j - 1))
            j -= 1
        }
        return ops.reversed()
    }

    // MARK: Written without spaces

    /// Read the authored tokens off the front of a run-together answer, in order.
    ///
    /// Every token must be there and be next, so a wrong or dropped word still fails. When a token
    /// turns up later than expected, whatever sat in front of it is reported as an added word and
    /// reading carries on, which is the only way to say where the sentence went wrong once the
    /// boundaries are gone.
    private static func consumed(given: [Piece], expected: [Piece], display: String) -> SentenceMark {
        var remainder = given.map(\.bare).joined()[...]
        var marks: [TokenMark] = []
        var extras: [ExtraWord] = []

        for (j, want) in expected.enumerated() {
            if remainder.hasPrefix(want.bare) {
                remainder = remainder.dropFirst(want.bare.count)
                marks.append(TokenMark(index: j, expected: want.raw, given: want.raw, verdict: .correct))
            } else if let found = remainder.range(of: want.bare) {
                extras.append(ExtraWord(text: String(remainder[remainder.startIndex..<found.lowerBound]),
                                        before: j))
                remainder = remainder[found.upperBound...]
                marks.append(TokenMark(index: j, expected: want.raw, given: want.raw, verdict: .correct))
            } else {
                marks.append(TokenMark(index: j, expected: want.raw, given: nil, verdict: .missing))
            }
        }
        if !remainder.isEmpty {
            extras.append(ExtraWord(text: String(remainder), before: expected.count))
        }

        // No `.close` here on purpose. Without boundaries a single character out could be a slip or
        // could be a different word, and there is no honest way to tell which.
        let verdict: TypedVerdict = marks.allSatisfy(\.isRight) && extras.isEmpty ? .exact : .wrong
        return SentenceMark(tokens: marks, extras: extras, verdict: verdict, display: display)
    }

    /// The kinder of two readings of the same answer. A sentence the learner got right should not
    /// fail because we guessed wrong about how they would space it.
    private static func better(_ a: SentenceMark, _ b: SentenceMark) -> SentenceMark {
        func rank(_ v: TypedVerdict) -> Int {
            switch v {
            case .exact: return 2
            case .close: return 1
            case .wrong: return 0
            }
        }
        if rank(a.verdict) != rank(b.verdict) { return rank(a.verdict) > rank(b.verdict) ? a : b }
        let faultsA = a.tokens.filter { !$0.isRight }.count + a.extras.count
        let faultsB = b.tokens.filter { !$0.isRight }.count + b.extras.count
        return faultsA <= faultsB ? a : b
    }
}

extension AnswerChecker.SentenceSpacing {

    /// Read off the shipped string. A display with no whitespace in it is a language that writes
    /// none, and a romanised display's spaces were put there by the romanisation rather than by
    /// the language, so neither may be demanded of the learner.
    static func of(display: String, isRomanised: Bool) -> Self {
        if isRomanised { return .wordsRunTogether }
        return display.contains(where: \.isWhitespace) ? .wordsAreSpaced : .wordsRunTogether
    }
}

extension SentenceDetail {

    /// What this sentence is graded against. The views already hold the detail, so this is the
    /// whole path from an exercise on screen to a word by word judgement.
    ///
    /// `knownTokens` is empty here because the detail does not carry the course. A caller holding
    /// one should build the answer itself and pass `course.capabilities.tokenInventory.keys`, which
    /// is what stops a near miss being credited when it is another word this course teaches.
    var answer: AnswerChecker.SentenceAnswer { AnswerChecker.SentenceAnswer(self) }
}

// MARK: - Course structure

enum StopKind: String, Codable, Hashable, CaseIterable {
    case teaching, script, sounds, situation, borders, checkpoint, departure
    case sentences, grammar

    var symbol: String {
        switch self {
        case .teaching:   return "text.book.closed.fill"
        case .script:     return "character.textbox"
        case .sounds:     return "waveform"
        case .situation:  return "person.2.wave.2.fill"
        case .borders:    return "map.fill"
        case .checkpoint: return "flag.checkered"
        case .departure:  return "airplane.departure"
        case .sentences:  return "text.alignleft"
        case .grammar:    return "puzzlepiece.fill"
        }
    }

    var label: String {
        switch self {
        case .teaching:   return "New words"
        case .script:     return "Characters"
        case .sounds:     return "Sounds"
        case .situation:  return "Read the room"
        case .borders:    return "Many borders"
        case .checkpoint: return "Checkpoint"
        case .departure:  return "Departure"
        case .sentences:  return "Putting it together"
        case .grammar:    return "How it works"
        }
    }

    /// Checkpoints and the departure gate the path, so they get the heavier node treatment.
    var isGate: Bool { self == .checkpoint || self == .departure }
}

struct Stop: Identifiable, Hashable {
    let id: String
    let legId: String
    let kind: StopKind
    let title: String
    let subtitle: String
    /// Ordinal across the whole course, used for linear unlocking.
    let index: Int
    let slotCount: Int

    /// New words this stop teaches, as `LexWord.id`.
    let newWordIds: [String]
    /// Words available for review here, as `LexWord.id`. Everything taught up to this point.
    let reviewWordIds: [String]

    let scriptId: String?
    let rowLabel: String?
    let characters: [ScriptChar]
    let isFirstScriptStop: Bool

    let phraseIds: [String]
    let categories: [LexCategory]

    /// Sentence stops carry `UsableString.id`s, grammar stops carry `GrammarPoint.id`s. Both
    /// default to empty, so every existing call site still compiles and every existing stop
    /// behaves exactly as it did.
    let stringIds: [String]
    let pointIds: [String]

    init(id: String,
         legId: String,
         kind: StopKind,
         title: String,
         subtitle: String,
         index: Int,
         slotCount: Int,
         newWordIds: [String] = [],
         reviewWordIds: [String] = [],
         scriptId: String? = nil,
         rowLabel: String? = nil,
         characters: [ScriptChar] = [],
         isFirstScriptStop: Bool = false,
         phraseIds: [String] = [],
         categories: [LexCategory] = [],
         stringIds: [String] = [],
         pointIds: [String] = []) {
        self.id = id
        self.legId = legId
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.index = index
        self.slotCount = slotCount
        self.newWordIds = newWordIds
        self.reviewWordIds = reviewWordIds
        self.scriptId = scriptId
        self.rowLabel = rowLabel
        self.characters = characters
        self.isFirstScriptStop = isFirstScriptStop
        self.phraseIds = phraseIds
        self.categories = categories
        self.stringIds = stringIds
        self.pointIds = pointIds
    }

    /// Every memory key this stop touches. Drives the faded dot and the leg strength arc.
    var itemKeys: [String] {
        var keys = newWordIds.map { ItemKey.word($0) }
        if let scriptId {
            keys += characters.map { ItemKey.character(script: scriptId, char: $0.c) }
        }
        keys += phraseIds
        keys += stringIds.map { ItemKey.string($0) }
        keys += pointIds.map { ItemKey.grammar($0) }
        return keys
    }
}

struct Leg: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let symbol: String
    let category: LexCategory?
    let stops: [Stop]
    /// The sounds and script prologue is not a word leg, so it has no checkpoint and no tier.
    let isPrologue: Bool

    var checkpointStop: Stop? { stops.first { $0.kind == .checkpoint } }
    var itemKeys: [String] { stops.flatMap(\.itemKeys) }
    var wordIds: [String] { stops.flatMap(\.newWordIds) }
}

/// Computed once per course. The single rule that makes 119 courses work without 119 special
/// cases: the factory may never build an exercise whose kind is absent from `kinds`.
struct CourseCapabilities: Hashable {
    var scripts: [WritingScript] = []
    var latinVariant: LatinVariant? = nil
    var tileableWords: Set<String> = []
    var typeableWords: Set<String> = []
    var phrasePool: [AttributedPhrase] = []
    var countryIds: [String] = []
    var kinds: Set<ExerciseKind> = []

    /// Multi-word strings the bundle already ships, in the order it ships them. Tier A runs on
    /// these and on nothing else.
    var strings: [UsableString] = []
    /// Every distinct token across `strings`, with how many strings it appears in. The cloze
    /// distractor pool, and the reason a token that is rare in the language is not offered.
    var tokenInventory: [String: Int] = [:]
    /// Nil for 105 of the 119 courses, and that is the normal case rather than a gap.
    var pack: GrammarPack? = nil
    /// Phrases whose shipped `context` line names a register, which is the only evidence we have
    /// for a register question in a language with no pack.
    var registerCuedPhraseIds: [String] = []
    /// True when the lexicon note itself states a register or agreement rule. 73 of 119 do.
    var noteStatesRule: Bool = false
    /// Other languages' notes, for the note question's distractors. They have to come from
    /// elsewhere: two statements about the same language are both true, so a four way built
    /// from one language's own notes has no wrong answer.
    var foreignNotes: [String] = []

    var hasScript: Bool { !scripts.isEmpty }
    var isRightToLeft: Bool { scripts.first?.isRightToLeft ?? false }
    func supports(_ kind: ExerciseKind) -> Bool { kinds.contains(kind) }

    func string(_ id: String) -> UsableString? { strings.first { $0.id == id } }

    /// The hardest question this course can build for a word, which is per item and never per
    /// language: a Chinese word with no tile split and a two syllable romanisation tops out at
    /// D2 while the word beside it reaches D3 through a sentence.
    func ceiling(forWord id: String, tier: ExerciseTier) -> Demand {
        if strings.contains(where: { $0.wordId == id }), supports(.sentenceBuild) { return .d3 }
        if tileableWords.contains(id), supports(.tileWord) { return .d3 }
        // Typing is a Polished tier tool, never a first meeting, so at Learned it does not count
        // toward the ceiling. Claiming a D3 a stop cannot build would cost the slot entirely.
        if typeableWords.contains(id), supports(.typedRecall), tier != .learned { return .d3 }
        return .d2
    }
}

struct Course: Identifiable, Hashable {
    let code: String
    let language: String
    let representativeCountryId: String?
    let countryIds: [String]
    let legs: [Leg]
    let capabilities: CourseCapabilities
    let lexicon: Lexicon
    let scripts: [WritingScript]
    let latinVariant: LatinVariant?
    let latinKey: String?
    let phrases: [AttributedPhrase]

    /// Nil for a course generated from the fifty word lexicon, set for one built from an authored
    /// `course-<code>.json`. Ninety eight of the 119 languages are nil today.
    ///
    /// This is what the paywall is scoped to, and it is the reason the field exists at all. The
    /// unlock sells authored courses; a phrasebook language is free end to end, because five paid
    /// units containing twenty five more words out of the same fifty is not a thing to charge for.
    /// See `Paywall.computeFreeLegIds`.
    let depth: CourseDepth?

    /// Whether this course was authored rather than generated. The paywall's only question.
    var isAuthored: Bool { depth != nil }

    var id: String { code }

    /// The writing system, in English and in its own characters. These are the script's names,
    /// never the language's: the bundle carries no endonym, and putting ひらがな where 日本語
    /// belongs is the wrong word rather than a near miss, so both are shown labelled as a script
    /// or not at all.
    var scriptName: String? { scripts.first?.name.nonEmpty }
    var scriptNativeName: String? { scripts.first?.nativeName.nonEmpty }

    var stops: [Stop] { legs.flatMap(\.stops) }
    var stopCount: Int { stops.count }
    var wordCount: Int { lexicon.words.count }
    var isRightToLeft: Bool { capabilities.isRightToLeft }

    var sentenceCount: Int { capabilities.strings.count }
    var pack: GrammarPack? { capabilities.pack }
    /// What the pack claims to cover, verbatim from the pack. Empty when there is no pack, and
    /// the header must not imply grammar without one behind it.
    var packCovers: [String] { capabilities.pack?.covers.map(\.title) ?? [] }

    /// "50 words · 13 sentences · 8 legs". Never a promise of fluency, and never the word
    /// grammar unless a reviewed pack is actually loaded.
    var headline: String {
        let legCount = legs.filter { !$0.isPrologue }.count
        var parts = ["\(lexicon.words.count) words"]
        if sentenceCount >= 3 { parts.append("\(sentenceCount) sentences") }
        if capabilities.pack != nil { parts.append("grammar pack") }
        parts.append("\(legCount) legs")
        if sentenceCount < 3 && capabilities.pack == nil { parts.append("the essentials") }
        return parts.joined(separator: " · ")
    }

    func stop(_ id: String) -> Stop? { stops.first { $0.id == id } }
    func leg(_ id: String) -> Leg? { legs.first { $0.id == id } }
    func leg(containing stopId: String) -> Leg? { legs.first { $0.stops.contains { $0.id == stopId } } }
    func word(_ id: String) -> LexWord? { lexicon.words.first { $0.id == id } }
    func words(_ ids: [String]) -> [LexWord] { ids.compactMap { word($0) } }
    func phrase(_ id: String) -> AttributedPhrase? { phrases.first { $0.id == id } }
    func script(_ id: String?) -> WritingScript? {
        guard let id else { return nil }
        return scripts.first { $0.id == id }
    }

    var allItemKeys: [String] { legs.flatMap(\.itemKeys) }

    /// The stop after this one, in path order. Powers Continue on the summary screen.
    func stopAfter(_ id: String) -> Stop? {
        let all = stops
        guard let i = all.firstIndex(where: { $0.id == id }), i + 1 < all.count else { return nil }
        return all[i + 1]
    }
}

// MARK: - Session results

struct SessionResult: Hashable {
    var courseCode: String
    var stopId: String
    var stopKind: StopKind
    var legId: String
    var tier: ExerciseTier
    var graded: Int
    var firstTry: Int
    var miles: Int
    var bestCombo: Int
    /// Item key to pass or fail. One entry per key, the first grading of that key in the session.
    var reviews: [String: Bool] = [:]
    var wordsStrengthened: [String] = []      // LexWord.id, in the order they were met
    var missedKeys: [String] = []
    var customsCards: [CustomsCard] = []
    var matchSeconds: Double? = nil
    /// One honest line. Never generic praise.
    var worthRemembering: String? = nil

    var firstTryPercent: Int {
        graded == 0 ? 0 : Int((Double(firstTry) / Double(graded) * 100).rounded())
    }
    var isPerfect: Bool { graded > 0 && firstTry == graded }
}

// MARK: - Preview fixture
//
// Shipped here on purpose so the UI agent can build screens before any real course exists.

extension Course {
    static let preview: Course = {
        let words: [LexWord] = [
            .init(native: "こんにちは", roman: "kon-nichi-wa", english: "hello", category: .greetings),
            .init(native: "さようなら", roman: "sa-yoo-na-ra", english: "goodbye", category: .greetings),
            .init(native: "ありがとう", roman: "a-ri-ga-toh", english: "thank you", category: .greetings),
            .init(native: "はい", roman: "hai", english: "yes", category: .greetings),
            .init(native: "いいえ", roman: "ee-e", english: "no", category: .greetings),
            .init(native: "みず", roman: "mi-zu", english: "water", category: .food),
            .init(native: "いち", roman: "i-chi", english: "one", category: .numbers),
            .init(native: "に", roman: "ni", english: "two", category: .numbers),
        ]
        let lex = Lexicon(code: "preview",
                          language: "Preview",
                          note: "A fixture, not a course. Real courses come from CourseBuilder.",
                          pronunciationTips: ["Every syllable gets the same length and weight.",
                                              "The u at the end of desu almost disappears.",
                                              "r is a single light tap of the tongue.",
                                              "A double consonant is a held pause."],
                          words: words)
        let stops = [
            Stop(id: "preview.l1.s1", legId: "preview.l1", kind: .teaching,
                 title: "First words", subtitle: "4 new words", index: 0, slotCount: 11,
                 newWordIds: words.prefix(4).map(\.id), reviewWordIds: [],
                 categories: [.greetings]),
            Stop(id: "preview.l1.cp", legId: "preview.l1", kind: .checkpoint,
                 title: "Checkpoint", subtitle: "12 items", index: 1, slotCount: 12,
                 reviewWordIds: words.map(\.id), categories: [.greetings]),
        ]
        let leg = Leg(id: "preview.l1", title: "Arrival", subtitle: "Hello, please, thank you",
                      symbol: LexCategory.greetings.symbol, category: .greetings,
                      stops: stops, isPrologue: false)
        return Course(code: "preview",
                      language: "Preview",
                      representativeCountryId: "jp",
                      countryIds: ["jp"],
                      legs: [leg],
                      capabilities: CourseCapabilities(kinds: [.present, .wordToMeaning, .meaningToWord, .matchPairs, .oddOneOut]),
                      lexicon: lex,
                      scripts: [],
                      latinVariant: nil,
                      latinKey: nil,
                      phrases: [],
                      // Authored, so SwiftUI previews of the path render the locked states.
                      depth: .standard)
    }()
}

// MARK: - The curriculum gate
//
// Nothing may be asked about before the course has taught it. `Stop` already carried half the
// ledger, `reviewWordIds` for everything taught earlier plus `newWordIds` for what this stop
// teaches, and nothing ever read it. That is how a learner four words into Japanese was asked
// which particle was missing from a sentence, with three decoys drawn from the forty-six words
// they had not met.
//
// The ledger lives on `Course` rather than inside the exercise factory because three callers need
// the same answer: the factory when it fills a stop, the engine when it regenerates a missed item,
// and the self test when it proves the rule held. A second copy would drift, and the copy that
// drifted would be the one saying the bug was fixed.

/// Everything a course has taught by the time a given stop runs, its own new material included.
///
/// A stop teaches before it tests: the planner emits the card, and `ExerciseFactory.cardGap` keeps
/// the question away from it. So a stop's own words, characters, strings and grammar points count
/// as taught inside that stop, and nothing from any later stop ever does.
struct Curriculum: Hashable {
    var wordIds: Set<String> = []
    /// Characters taught *as characters*, by a script row or a sounds card. Deliberately not the
    /// same as every character the learner has seen inside a word: a glyph question asks for a
    /// reading, and only the row that states the reading teaches it.
    var chars: Set<String> = []
    var phraseIds: Set<String> = []
    var stringIds: Set<String> = []
    /// Normalised, because that is the form every comparison against learner input uses.
    var tokens: Set<String> = []
    var pointIds: Set<String> = []
    /// A review or warm-up session ranges over the whole course, where everything in the queue is
    /// by definition already met. Spelled as a flag rather than an optional so no builder has to
    /// carry `Set<String>?` and no call site can forget to unwrap it.
    var isOpen = false

    static let open = Curriculum(isOpen: true)

    func teaches(word id: String) -> Bool { isOpen || wordIds.contains(id) }
    func teaches(word w: LexWord) -> Bool { teaches(word: w.id) }
    func teaches(char c: String) -> Bool { isOpen || chars.contains(c) }
    func teaches(char c: ScriptChar) -> Bool { teaches(char: c.c) }
    func teaches(phrase id: String) -> Bool { isOpen || phraseIds.contains(id) }
    func teaches(string id: String) -> Bool { isOpen || stringIds.contains(id) }
    func teaches(point id: String) -> Bool { isOpen || pointIds.contains(id) }

    /// A token with no letters in it is punctuation the shipped string carries verbatim, not a
    /// word anybody has to learn: nine languages write "please" as two forms separated by a
    /// slash, and Dutch alstublieft / alsjeblieft is one string with three tokens.
    func teaches(token t: String) -> Bool {
        let key = AnswerChecker.normalise(t)
        return isOpen || key.isEmpty || tokens.contains(key)
    }

    /// Every token of this string has been met. What a tray or an option list may hold.
    func teachesEveryToken(of s: UsableString) -> Bool {
        isOpen || s.tokens.allSatisfy { teaches(token: $0) }
    }
}

extension Course {

    /// The ledger at a given stop. Walks the route in stop order and stops at this one inclusive,
    /// which is why it reads `index` rather than trusting any single stop's own fields.
    func curriculum(at stop: Stop) -> Curriculum {
        var c = Curriculum()
        c.wordIds = Set(stop.reviewWordIds)
        for s in stops where s.index <= stop.index {
            c.wordIds.formUnion(s.newWordIds)
            c.phraseIds.formUnion(s.phraseIds)
            c.stringIds.formUnion(s.stringIds)
            c.pointIds.formUnion(s.pointIds)
            // Script rows and sounds cards are the only places a character is taught with its
            // reading attached. A character glimpsed inside a word is not one the learner can be
            // asked to read back.
            if s.kind == .script || s.kind == .sounds {
                for ch in s.characters { c.chars.insert(ch.c) }
            }
        }
        for s in taughtStrings(curriculum: c) {
            c.stringIds.insert(s.id)
            for token in s.tokens {
                let key = AnswerChecker.normalise(token)
                if !key.isEmpty { c.tokens.insert(key) }
            }
        }
        return c
    }

    /// Strings the course may draw on. A lexicon word's own string counts once that word is
    /// taught, a phrase's string once the Read the room stop carrying it has run, and a sentence
    /// stop's own strings once that stop has shown their cards. Nothing else: teaching a sentence
    /// does not teach a different sentence.
    func taughtStrings(curriculum c: Curriculum) -> [UsableString] {
        guard !c.isOpen else { return capabilities.strings }
        return capabilities.strings.filter { s in
            if c.stringIds.contains(s.id) { return true }
            if let wordId = s.wordId { return c.wordIds.contains(wordId) }
            if let phraseId = s.phraseId { return c.phraseIds.contains(phraseId) }
            return false
        }
    }

    func taughtStrings(at stop: Stop) -> [UsableString] {
        taughtStrings(curriculum: curriculum(at: stop))
    }

    /// The ledger for a session that is not standing on a stop: the daily warm-up, the course
    /// header's Refresh, and any regeneration inside them.
    ///
    /// Derived from the learner's own memory rather than from the route, because a warm-up is
    /// composed across courses and has no position on any of them. A key only enters memory by
    /// being graded, so its presence is proof the item was met. Treating a review session as
    /// unrestricted was the last hole in the rule: the item asked about was always one the learner
    /// had met, and its three distractors were drawn from the whole language.
    func curriculum(reviewed memory: [String: ItemMemory]) -> Curriculum {
        var c = Curriculum()
        for key in memory.keys {
            switch ItemKey.kind(of: key) {
            case .word:
                if let id = ItemKey.wordId(from: key) { c.wordIds.insert(id) }
            case .character:
                let parts = key.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
                if parts.count == 3 { c.chars.insert(String(parts[2])) }
            case .phrase:
                c.phraseIds.insert(key)
            case .grammar:
                if let id = ItemKey.pointId(from: key) { c.pointIds.insert(id) }
            case .string:
                // A phrasebook string is owned by the word or phrase it came from, so it used to
                // arrive here for free through `taughtStrings`. An authored sentence has no owner:
                // it belongs to a unit, not to a single word. Without this it would be graded in a
                // stop and then be invisible to every warm-up afterwards, which is the one place a
                // learner meets the whole course at once.
                c.stringIds.insert(ItemKey.string(key))
            case .tip, .unknown:
                break
            }
        }
        for s in taughtStrings(curriculum: c) {
            c.stringIds.insert(s.id)
            for token in s.tokens {
                let key = AnswerChecker.normalise(token)
                if !key.isEmpty { c.tokens.insert(key) }
            }
        }
        return c
    }
}

// MARK: - Circular exercises
//
// A question that shows the answer in its own prompt. It is not a hard question or an easy one, it
// is a non-question, and it looks broken to anyone who meets it: "What does *no* mean?" with the
// options goodbye, one, no, please.
//
// The cause is data, not logic. The English lexicon has all 50 words with `native` identical to
// `english`, so every prompt in that course already contains its answer. Jamaican Patois has 26
// such words, Belizean Creole 7 and Bislama 6, because they are English-lexified creoles where
// some words genuinely are the English word.

extension Exercise {

    /// True when the learner can read the answer straight off the prompt.
    var isCircular: Bool {
        let promptTexts: [String]
        if let c = choice {
            promptTexts = [c.prompt.display, c.prompt.displaySecondary].compactMap { $0 }
        } else if let t = typed {
            promptTexts = [t.gloss]
        } else if let t = tiles {
            promptTexts = [t.gloss]
        } else {
            return false
        }

        let prompt = Set(promptTexts.map(AnswerChecker.normalise).filter { !$0.isEmpty })
        guard !prompt.isEmpty else { return false }

        if let c = choice {
            return prompt.contains(AnswerChecker.normalise(c.correct.text))
        }
        if let t = typed {
            return prompt.contains(AnswerChecker.normalise(t.answer))
        }
        if let t = tiles {
            return prompt.contains(AnswerChecker.normalise(t.answer))
        }
        return false
    }
}

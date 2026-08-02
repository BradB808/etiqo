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

    enum Kind: String { case word = "w", character = "c", phrase = "p", tip = "t", unknown = "?" }

    static func kind(of key: String) -> Kind {
        guard let head = key.split(separator: ":", maxSplits: 1).first else { return .unknown }
        return Kind(rawValue: String(head)) ?? .unknown
    }

    /// The `LexWord.id` inside a word key, for looking the word back up in the lexicon.
    static func wordId(from key: String) -> String? {
        key.hasPrefix("w:") ? String(key.dropFirst(2)) : nil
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

    var isGraded: Bool { self != .present && self != .scriptRow }

    /// Some prompts are the very thing being asked about. A speaker on か in "how is it read?"
    /// reads the four options out loud for you, and the same goes for picking a romanisation, so
    /// those two prompts stay silent. Hearing them is offered everywhere else.
    var promptCanBeSpoken: Bool {
        switch self {
        case .glyphRecognition, .transliterationRead, .letterSound, .spellingChoice: return false
        default: return true
        }
    }

    var label: String {
        switch self {
        case .present, .scriptRow:  return "New"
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

struct Exercise: Identifiable, Hashable {
    let id: String
    let kind: ExerciseKind
    let tier: ExerciseTier
    /// Memory keys this item grades. `oddOneOut` and `matchPairs` carry several.
    let itemKeys: [String]
    let content: ExerciseContent
    let scene: SituationScene?

    init(id: String,
         kind: ExerciseKind,
         tier: ExerciseTier,
         itemKeys: [String],
         content: ExerciseContent,
         scene: SituationScene? = nil) {
        self.id = id
        self.kind = kind
        self.tier = tier
        self.itemKeys = itemKeys
        self.content = content
        self.scene = scene
    }

    var isGraded: Bool { kind.isGraded }

    var choice: ChoiceExercise? { if case .choice(let c) = content { return c }; return nil }
    var tiles: TileExercise? { if case .tiles(let t) = content { return t }; return nil }
    var match: MatchExercise? { if case .match(let m) = content { return m }; return nil }
    var typed: TypedExercise? { if case .typed(let t) = content { return t }; return nil }
    var presentCard: PresentCard? { if case .present(let p) = content { return p }; return nil }
    var rowCard: ScriptRowCard? { if case .scriptRow(let r) = content { return r }; return nil }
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

// MARK: - Course structure

enum StopKind: String, Codable, Hashable, CaseIterable {
    case teaching, script, sounds, situation, borders, checkpoint, departure

    var symbol: String {
        switch self {
        case .teaching:   return "text.book.closed.fill"
        case .script:     return "character.textbox"
        case .sounds:     return "waveform"
        case .situation:  return "person.2.wave.2.fill"
        case .borders:    return "map.fill"
        case .checkpoint: return "flag.checkered"
        case .departure:  return "airplane.departure"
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
         categories: [LexCategory] = []) {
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
    }

    /// Every memory key this stop touches. Drives the faded dot and the leg strength arc.
    var itemKeys: [String] {
        var keys = newWordIds.map { ItemKey.word($0) }
        if let scriptId {
            keys += characters.map { ItemKey.character(script: scriptId, char: $0.c) }
        }
        keys += phraseIds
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

    var hasScript: Bool { !scripts.isEmpty }
    var isRightToLeft: Bool { scripts.first?.isRightToLeft ?? false }
    func supports(_ kind: ExerciseKind) -> Bool { kinds.contains(kind) }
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

    /// "50 words, 8 legs, the essentials". Never a promise of fluency.
    var headline: String {
        "\(lexicon.words.count) words · \(legs.filter { !$0.isPrologue }.count) legs · the essentials"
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
                      phrases: [])
    }()
}

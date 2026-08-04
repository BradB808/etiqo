import Foundation

// MARK: - Authored courses
//
// The Learn tab's own content source. Explore's `lexicons.json` is the phrasebook and stays as it
// is; a course is a different product with a different shape, which is the whole point of the
// split recorded in `Research/LEARN-ROADMAP.md`.
//
// Every type here mirrors `Research/COURSES.md`, which is the contract. Every one of them decodes
// with `decodeIfPresent`, because Swift's synthesized Codable ignores a property's default when
// the key is missing: a synthesized init throws on the first field an author left out and takes
// the whole course down with it. Hand written inits are what let a course file gain a field
// without invalidating the files already written.

/// How far a course actually goes, shown to the learner. A course that only reaches A1 says so on
/// its card, which is the honest-labelling rule from the roadmap.
enum CourseDepth: String, Codable, CaseIterable {
    case full, standard, core

    /// An unreadable claim degrades to the weakest one, never to the strongest. A typo that
    /// promoted a core course to "full" would be the app lying about how far it can take someone.
    init(claim: String?) { self = CourseDepth(rawValue: claim ?? "") ?? .core }

    var label: String {
        switch self {
        case .full:     return "Full course"
        case .standard: return "Standard course"
        case .core:     return "Core course"
        }
    }
}

/// The provenance the app can defend if a learner asks where a course came from.
enum CourseVerification: String, Codable, CaseIterable {
    case nativeReviewed = "native-reviewed"
    case crossChecked = "cross-checked"
    case singlePass = "single-pass"

    /// Same asymmetry as `CourseDepth`. `native-reviewed` is a claim that a person actually
    /// looked, so an unrecognised value reads as the weakest provenance rather than the strongest.
    init(claim: String?) { self = CourseVerification(rawValue: claim ?? "") ?? .singlePass }

    var label: String {
        switch self {
        case .nativeReviewed: return "Reviewed by a native speaker"
        case .crossChecked:   return "Cross-checked against references"
        case .singlePass:     return "Written in a single pass"
        }
    }
}

// MARK: - The manifest

/// `courses-manifest.json`. Read at launch, and deliberately small: it carries the counts the
/// picker needs so that showing the list of courses does not mean decoding all of them.
struct CourseManifest: Codable, Hashable {
    let schemaVersion: Int
    let courses: [ManifestEntry]

    enum CodingKeys: String, CodingKey { case schemaVersion, courses }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? CourseFile.currentSchemaVersion
        courses = try c.decodeIfPresent([ManifestEntry].self, forKey: .courses) ?? []
    }

    func entry(_ code: String) -> ManifestEntry? { courses.first { $0.code == code } }

    /// The languages that have a real course behind them. Everything else stays at traveller
    /// depth, which is a label the picker has to be able to print.
    var codes: Set<String> { Set(courses.map(\.code)) }
}

struct ManifestEntry: Codable, Hashable, Identifiable {
    let code: String
    /// Basename only: no extension, no folder. The bundle namespace is flat, see
    /// `ContentStore.authoredCourse` and COURSES.md section 1.
    let file: String
    let language: String
    let depth: CourseDepth
    let cefrCeiling: String
    /// Authored counts, shown on the card before the course file is ever read. They are the
    /// reason the picker stays cheap, and the reason they can drift: the linter compares them
    /// against the file, the app trusts them.
    let unitCount: Int
    let vocabCount: Int
    let grammarCount: Int
    let sentenceCount: Int
    let verification: CourseVerification

    var id: String { code }

    enum CodingKeys: String, CodingKey {
        case code, file, language, depth, cefrCeiling
        case unitCount, vocabCount, grammarCount, sentenceCount, verification
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code) ?? ""
        let named = try c.decodeIfPresent(String.self, forKey: .file)?.nonEmpty
        // Every course file is `course-<code>.json`, so the one derivable field is derivable.
        file = named ?? "course-\(code)"
        language = try c.decodeIfPresent(String.self, forKey: .language) ?? ""
        let depthClaim = try c.decodeIfPresent(String.self, forKey: .depth)
        depth = CourseDepth(claim: depthClaim)
        cefrCeiling = try c.decodeIfPresent(String.self, forKey: .cefrCeiling) ?? ""
        unitCount = try c.decodeIfPresent(Int.self, forKey: .unitCount) ?? 0
        vocabCount = try c.decodeIfPresent(Int.self, forKey: .vocabCount) ?? 0
        grammarCount = try c.decodeIfPresent(Int.self, forKey: .grammarCount) ?? 0
        sentenceCount = try c.decodeIfPresent(Int.self, forKey: .sentenceCount) ?? 0
        let verificationClaim = try c.decodeIfPresent(String.self, forKey: .verification)
        verification = CourseVerification(claim: verificationClaim)
    }
}

// MARK: - The course file

/// `course-<code>.json`. One file per course, decoded the first time that course is opened.
struct CourseFile: Codable, Identifiable {
    /// The schema this code implements. A file claiming a different one is reported by
    /// `validate()` rather than decoded on a hope.
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let code: String
    let language: String
    let nativeName: String
    let depth: CourseDepth
    let cefrCeiling: String
    /// `ltr` or `rtl`, read exactly the way `WritingScript.direction` is. It drives tile layout
    /// and cloze rendering.
    let direction: String
    /// Repeated from `countries.json` only so the loader can assert the two agree. The real
    /// source stays `Country.languageRefs`: a course whose script ids disagree with the country
    /// data loses its alphabet prologue silently.
    let scriptIds: [String]
    let latinKey: String?
    let provenance: CourseProvenance?
    let vocab: [AuthoredVocab]
    let grammar: [AuthoredGrammar]
    let sentences: [AuthoredSentence]
    /// Ordered. The order is the whole curriculum.
    let units: [AuthoredUnit]
    /// Rows the alphabet prologue teaches, the other half of staging. When this is present it is
    /// the whole truth: a row in neither the prologue nor a unit is not taught by this course.
    let prologueScriptRows: [String]
    /// True when the course shows its romanisation until a script leg has taught the characters.
    /// Chinese needs it, because hanzi is an open set and `scripts.json` teaches 27 characters,
    /// so without this a learner is shown characters nobody taught them.
    let romanisedUntilTaught: Bool
    /// The legal `forms` keys for this language, keyed by part of speech. Spanish inflects for
    /// person, Japanese for politeness and form, and a drill written against one renders nonsense
    /// for the other.
    let formAxes: [String: [String]]

    var id: String { code }
    var isRightToLeft: Bool { direction == "rtl" }

    enum CodingKeys: String, CodingKey {
        case schemaVersion, code, language, nativeName, depth, cefrCeiling, direction
        case scriptIds, latinKey, provenance, vocab, grammar, sentences, units
        case prologueScriptRows, romanisedUntilTaught, formAxes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? Self.currentSchemaVersion
        code = try c.decodeIfPresent(String.self, forKey: .code) ?? ""
        language = try c.decodeIfPresent(String.self, forKey: .language) ?? ""
        nativeName = try c.decodeIfPresent(String.self, forKey: .nativeName) ?? ""
        prologueScriptRows = try c.decodeIfPresent([String].self, forKey: .prologueScriptRows) ?? []
        romanisedUntilTaught = try c.decodeIfPresent(Bool.self, forKey: .romanisedUntilTaught) ?? false
        formAxes = try c.decodeIfPresent([String: [String]].self, forKey: .formAxes) ?? [:]
        let depthClaim = try c.decodeIfPresent(String.self, forKey: .depth)
        depth = CourseDepth(claim: depthClaim)
        cefrCeiling = try c.decodeIfPresent(String.self, forKey: .cefrCeiling) ?? ""
        direction = try c.decodeIfPresent(String.self, forKey: .direction)?.nonEmpty ?? "ltr"
        scriptIds = try c.decodeIfPresent([String].self, forKey: .scriptIds) ?? []
        latinKey = try c.decodeIfPresent(String.self, forKey: .latinKey)?.nonEmpty
        provenance = try c.decodeIfPresent(CourseProvenance.self, forKey: .provenance)
        vocab = try c.decodeIfPresent([AuthoredVocab].self, forKey: .vocab) ?? []
        grammar = try c.decodeIfPresent([AuthoredGrammar].self, forKey: .grammar) ?? []
        sentences = try c.decodeIfPresent([AuthoredSentence].self, forKey: .sentences) ?? []
        units = try c.decodeIfPresent([AuthoredUnit].self, forKey: .units) ?? []
    }

    // MARK: Indexes
    //
    // Built per call, so a caller that needs one in a loop holds onto it. Duplicate ids keep the
    // first entry rather than trapping the way `Dictionary(uniqueKeysWithValues:)` would;
    // `validate()` is where a duplicate gets reported.

    var vocabById: [String: AuthoredVocab] {
        Dictionary(vocab.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
    var grammarById: [String: AuthoredGrammar] {
        Dictionary(grammar.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
    var sentencesById: [String: AuthoredSentence] {
        Dictionary(sentences.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
    /// Unit id to its position in the curriculum, which is what every gate check compares.
    var unitIndexById: [String: Int] {
        Dictionary(units.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { first, _ in first })
    }
}

/// COURSES.md section 3 prints this as `{ … }`, so the shape is deliberately loose: every field
/// is optional and unknown keys decode away. What the app needs from it is a line it can stand
/// behind, not a taxonomy.
struct CourseProvenance: Codable, Hashable {
    let source: String
    let verifiedBy: String
    let reviewedBy: String
    let reviewedAt: String
    let note: String?

    enum CodingKeys: String, CodingKey { case source, verifiedBy, reviewedBy, reviewedAt, note }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
        verifiedBy = try c.decodeIfPresent(String.self, forKey: .verifiedBy) ?? ""
        reviewedBy = try c.decodeIfPresent(String.self, forKey: .reviewedBy) ?? ""
        reviewedAt = try c.decodeIfPresent(String.self, forKey: .reviewedAt) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note)?.nonEmpty
    }
}

// MARK: - Vocabulary

struct AuthoredVocab: Codable, Hashable, Identifiable {
    let native: String
    /// A pronunciation respelling for a Latin-script language, a transliteration for a non-Latin
    /// one, and never empty. When the native form is read as spelled it repeats it, which is what
    /// `LexWord.showsRoman` tests for.
    let roman: String
    let english: String
    /// One of the widened `LexCategory` cases in COURSES.md section 6.2. Held as a String because
    /// the enum has not gained them yet, and decoding straight into `LexCategory` would throw away
    /// every entry the widening exists for.
    let topic: String
    let pos: String
    /// `m`, `f`, `n`, `c`, a Bantu class such as `class1`, or nil. Free text so that noun-class
    /// languages are expressible; it is displayed, never parsed.
    let gender: String?
    let cefr: String
    let unit: String
    /// The inflection paradigm the conjugation drills read. Nil when the word does not inflect or
    /// when the paradigm cannot be vouched for: an unverifiable paradigm is omitted, never guessed.
    let forms: [String: String]?
    let note: String?
    /// A second correct spelling of the same word, deliberately outside the id: kanji beside kana,
    /// Cyrillic beside Latin for Serbian, traditional beside simplified. Shown, never a key, and
    /// never the answer to a graded question until a leg has taught its script.
    let nativeAlt: String?
    /// The class that decides a paradigm: godan against ichidan, adj-i against adj-na. Two words
    /// with the same ending and different classes take different endings, so a drill that cannot
    /// read this cannot group correctly.
    let inflectionClass: String?
    /// Optional here, unlike on a sentence. Most languages do not need it because register is a
    /// property of the utterance. Japanese does, because politeness is lexicalised in pairs that
    /// are not inflectionally related.
    let register: String?

    /// The spaced repetition key, and the reason there is no `id` field in the JSON.
    ///
    /// This is exactly `LexWord.id`, so `ItemKey.word` turns it into `w:hola|hello` and an
    /// authored course's progress lives in the same key space as everything else. If an author
    /// could write this string by hand it would eventually drift from the two fields it is built
    /// from, and the drift would surface as a learner's progress silently detaching from a word.
    /// The loader derives it; authors cannot get it wrong because they cannot write it.
    ///
    /// The same reasoning makes `native` and `english` immutable once a course ships. Changing
    /// either resets that word's memory for every existing learner. `roman`, `note` and `topic`
    /// are free to fix.
    var id: String { native + "|" + english }

    enum CodingKeys: String, CodingKey {
        case native, roman, english, topic, pos, gender, cefr, unit, forms, note
        case nativeAlt, inflectionClass, register
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        native = try c.decodeIfPresent(String.self, forKey: .native) ?? ""
        english = try c.decodeIfPresent(String.self, forKey: .english) ?? ""
        // A missing romanisation falls back to the native form, which is what a Latin-script
        // course writes anyway and what keeps `showsRoman` from showing an empty second line.
        roman = try c.decodeIfPresent(String.self, forKey: .roman)?.nonEmpty ?? native
        topic = try c.decodeIfPresent(String.self, forKey: .topic) ?? ""
        pos = try c.decodeIfPresent(String.self, forKey: .pos) ?? ""
        gender = try c.decodeIfPresent(String.self, forKey: .gender)?.nonEmpty
        cefr = try c.decodeIfPresent(String.self, forKey: .cefr) ?? ""
        unit = try c.decodeIfPresent(String.self, forKey: .unit) ?? ""
        forms = try c.decodeIfPresent([String: String].self, forKey: .forms)
        note = try c.decodeIfPresent(String.self, forKey: .note)?.nonEmpty
        nativeAlt = try c.decodeIfPresent(String.self, forKey: .nativeAlt)?.nonEmpty
        inflectionClass = try c.decodeIfPresent(String.self, forKey: .inflectionClass)?.nonEmpty
        register = try c.decodeIfPresent(String.self, forKey: .register)?.nonEmpty
    }
}

// MARK: - Grammar

struct AuthoredGrammar: Codable, Hashable, Identifiable {
    /// `<lang>.g.<cefr>.<slug>`, hand written because unlike a word a grammar point has no natural
    /// key. Never reused and never renumbered: `ItemKey.grammar` makes it
    /// `g:es.g.a1.noun-gender`, and that is a persistence key.
    let id: String
    let title: String
    let cefr: String
    let unit: String
    let dimension: String
    /// Shown verbatim, in the app's voice, never paraphrased at runtime. The same contract
    /// `GrammarPoint.teach` already carries.
    let teach: String
    let examples: [AuthoredExample]
    /// What the curriculum gate reads. See `validate()`.
    let requiresVocab: [String]
    let requiresGrammar: [String]
    /// A paradigm table for a conjugation drill, in the same shape as a vocab `forms`.
    let forms: [String: String]?
    /// Minimal pairs for a "which form" question.
    let contrasts: [AuthoredContrast]?
    let source: String
    let verifiedBy: String

    enum CodingKeys: String, CodingKey {
        case id, title, cefr, unit, dimension, teach, examples
        case requiresVocab, requiresGrammar, forms, contrasts, source, verifiedBy
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        cefr = try c.decodeIfPresent(String.self, forKey: .cefr) ?? ""
        unit = try c.decodeIfPresent(String.self, forKey: .unit) ?? ""
        dimension = try c.decodeIfPresent(String.self, forKey: .dimension) ?? ""
        teach = try c.decodeIfPresent(String.self, forKey: .teach) ?? ""
        examples = try c.decodeIfPresent([AuthoredExample].self, forKey: .examples) ?? []
        requiresVocab = try c.decodeIfPresent([String].self, forKey: .requiresVocab) ?? []
        requiresGrammar = try c.decodeIfPresent([String].self, forKey: .requiresGrammar) ?? []
        forms = try c.decodeIfPresent([String: String].self, forKey: .forms)
        contrasts = try c.decodeIfPresent([AuthoredContrast].self, forKey: .contrasts)
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
        verifiedBy = try c.decodeIfPresent(String.self, forKey: .verifiedBy) ?? ""
    }
}

struct AuthoredExample: Codable, Hashable, Identifiable {
    let native: String
    let roman: String
    let english: String
    let note: String?
    /// The word by word reading. A word order point is the whole lesson in an SOV language and its
    /// examples are exactly where a literal gloss earns its keep, so without this the authors were
    /// writing it into `note`, where the app cannot style it differently from an aside.
    let literal: String?

    var id: String { native + "|" + english }

    enum CodingKeys: String, CodingKey { case native, roman, english, note, literal }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        native = try c.decodeIfPresent(String.self, forKey: .native) ?? ""
        english = try c.decodeIfPresent(String.self, forKey: .english) ?? ""
        roman = try c.decodeIfPresent(String.self, forKey: .roman)?.nonEmpty ?? native
        note = try c.decodeIfPresent(String.self, forKey: .note)?.nonEmpty
        literal = try c.decodeIfPresent(String.self, forKey: .literal)?.nonEmpty
    }
}

/// A minimal pair. The situation line and the correct answer come from the same authored row, so
/// the question never asserts a rule the file did not state.
struct AuthoredContrast: Codable, Hashable, Identifiable {
    let prompt: String
    let correct: String
    let wrong: [String]

    var id: String { prompt + "|" + correct }

    enum CodingKeys: String, CodingKey { case prompt, correct, wrong }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        prompt = try c.decodeIfPresent(String.self, forKey: .prompt) ?? ""
        correct = try c.decodeIfPresent(String.self, forKey: .correct) ?? ""
        wrong = try c.decodeIfPresent([String].self, forKey: .wrong) ?? []
    }
}

// MARK: - Sentences

struct AuthoredSentence: Codable, Hashable, Identifiable {
    /// `<lang>.s.<cefr>.<nnnn>`, and a persistence key like every other id here.
    let id: String
    let native: String
    let roman: String
    /// Authored, never split at runtime. Japanese, Thai, Chinese, Khmer, Lao, Burmese and
    /// Dzongkha put no spaces between words, so splitting on whitespace produces a single tile
    /// holding the entire sentence.
    let tokens: [String]
    /// True when the tokens came from the romanisation rather than the native script, exactly as
    /// `UsableString.isRomanised`. The exercise says so on screen, because implying that Japanese
    /// puts spaces there would be dishonest.
    let tokensAreRomanised: Bool
    let english: String
    /// The word by word reading, which is what makes a word-order lesson teachable. Nil when it
    /// would be identical to `english`.
    let literal: String?
    let cefr: String
    let unit: String
    let usesVocab: [String]
    let usesGrammar: [String]
    let register: String
    /// Which tokens may be blanked. Authored because the interesting gap is rarely the first
    /// content word, and because blanking the wrong token can leave more than one correct answer.
    let clozeTargets: [String]
    let source: String
    let verifiedBy: String

    enum CodingKeys: String, CodingKey {
        case id, native, roman, tokens, tokensAreRomanised, english, literal, cefr, unit
        case usesVocab, usesGrammar, register, clozeTargets, source, verifiedBy
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        native = try c.decodeIfPresent(String.self, forKey: .native) ?? ""
        english = try c.decodeIfPresent(String.self, forKey: .english) ?? ""
        roman = try c.decodeIfPresent(String.self, forKey: .roman)?.nonEmpty ?? native
        tokens = try c.decodeIfPresent([String].self, forKey: .tokens) ?? []
        tokensAreRomanised = try c.decodeIfPresent(Bool.self, forKey: .tokensAreRomanised) ?? false
        literal = try c.decodeIfPresent(String.self, forKey: .literal)?.nonEmpty
        cefr = try c.decodeIfPresent(String.self, forKey: .cefr) ?? ""
        unit = try c.decodeIfPresent(String.self, forKey: .unit) ?? ""
        usesVocab = try c.decodeIfPresent([String].self, forKey: .usesVocab) ?? []
        usesGrammar = try c.decodeIfPresent([String].self, forKey: .usesGrammar) ?? []
        register = try c.decodeIfPresent(String.self, forKey: .register)?.nonEmpty ?? "neutral"
        clozeTargets = try c.decodeIfPresent([String].self, forKey: .clozeTargets) ?? []
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
        verifiedBy = try c.decodeIfPresent(String.self, forKey: .verifiedBy) ?? ""
    }
}

// MARK: - Units

struct AuthoredUnit: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let cefr: String
    let goal: String
    let topic: String
    /// In teaching order. The builder chunks this into stops, so the order inside a unit matters
    /// as much as the order of the units themselves.
    let teachesVocab: [String]
    let teachesGrammar: [String]
    let sentences: [String]
    /// Writing system rows this unit opens, computed by Tools/stagescript.py rather than authored.
    /// Half of the staging mechanism, and dropping it silently is what left the whole alphabet in
    /// front of the first word.
    let teachesScriptRows: [String]

    enum CodingKeys: String, CodingKey {
        case id, title, cefr, goal, topic, teachesVocab, teachesGrammar, sentences
        case teachesScriptRows
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        cefr = try c.decodeIfPresent(String.self, forKey: .cefr) ?? ""
        goal = try c.decodeIfPresent(String.self, forKey: .goal) ?? ""
        topic = try c.decodeIfPresent(String.self, forKey: .topic) ?? ""
        teachesScriptRows = try c.decodeIfPresent([String].self, forKey: .teachesScriptRows) ?? []
        teachesVocab = try c.decodeIfPresent([String].self, forKey: .teachesVocab) ?? []
        teachesGrammar = try c.decodeIfPresent([String].self, forKey: .teachesGrammar) ?? []
        sentences = try c.decodeIfPresent([String].self, forKey: .sentences) ?? []
    }
}

// MARK: - Validation
//
// The curriculum gate, checked against the file rather than against the built course:
//
//   No graded exercise may reference a word, character, grammar point or sentence not already
//   taught, as answer or distractor.
//
// COURSES.md section 5 enforces this twice on purpose. This is the first of the two, the one that
// can run before the app does. `GameSelfTest` is the second, and it catches the builder rather
// than the content.

extension CourseFile {

    /// Every problem in the file, in words an author can act on. Empty means it passes.
    ///
    /// Section 5's fourth rule, that a non-Latin sentence may only use characters a script stop
    /// has already taught, is deliberately absent: it needs `scripts.json`, so it belongs to the
    /// builder and to `GameSelfTest`, not to a file that has never seen the country data.
    func validate() -> [String] {
        var problems: [String] = []

        if schemaVersion != Self.currentSchemaVersion {
            problems.append("the file claims schemaVersion \(schemaVersion), but this build reads version \(Self.currentSchemaVersion)")
        }
        if code.isEmpty { problems.append("the course has no code") }
        if units.isEmpty { problems.append("the course has no units, so there is no curriculum to teach") }

        // MARK: Unit ids are unique and ordered

        var unitIndex: [String: Int] = [:]
        var previousId = ""
        for (i, unit) in units.enumerated() {
            guard !unit.id.isEmpty else {
                problems.append("the unit at position \(i) has no id")
                continue
            }
            if let first = unitIndex[unit.id] {
                problems.append("unit \(unit.id) appears twice, at positions \(first) and \(i)")
                continue
            }
            unitIndex[unit.id] = i
            // Array order is what the builder reads. An id that sorts backwards means the two
            // statements of the curriculum disagree, and anyone skimming the file reads the
            // wrong one.
            if !previousId.isEmpty, unit.id < previousId {
                problems.append("unit \(unit.id) is listed after \(previousId), so the ids do not run in curriculum order (they compare as text, so pad them: u09, not u9)")
            }
            previousId = unit.id
        }

        // MARK: Every id resolves, and none is minted twice

        var vocabIds = Set<String>()
        for word in vocab {
            if word.native.isEmpty || word.english.isEmpty {
                problems.append("a vocab entry has an empty native or english, so its spaced repetition key would be \"\(word.id)\"")
            }
            if !vocabIds.insert(word.id).inserted {
                problems.append("vocab \(word.id) is listed twice; the id is the spaced repetition key, so both entries would share one learner memory")
            }
        }

        var grammarIds = Set<String>()
        for point in grammar {
            if point.id.isEmpty {
                problems.append("a grammar point has no id (\"\(point.title)\")")
            } else if !grammarIds.insert(point.id).inserted {
                problems.append("grammar \(point.id) is listed twice")
            }
        }

        var sentenceIds = Set<String>()
        for sentence in sentences {
            if sentence.id.isEmpty {
                problems.append("a sentence has no id (\"\(sentence.native)\")")
            } else if !sentenceIds.insert(sentence.id).inserted {
                problems.append("sentence \(sentence.id) is listed twice")
            }
        }

        // MARK: What each unit teaches

        var vocabTaughtAt: [String: Int] = [:]
        var grammarTaughtAt: [String: Int] = [:]
        var sentenceListedAt: [String: Int] = [:]
        for (i, unit) in units.enumerated() {
            for id in unit.teachesVocab {
                if !vocabIds.contains(id) {
                    problems.append("unit \(unit.id) teaches vocab \(id), which is not in the vocab list")
                }
                if let first = vocabTaughtAt[id] {
                    problems.append("vocab \(id) is taught twice, by \(units[first].id) and \(unit.id)")
                } else {
                    vocabTaughtAt[id] = i
                }
            }
            for id in unit.teachesGrammar {
                if !grammarIds.contains(id) {
                    problems.append("unit \(unit.id) teaches grammar \(id), which is not in the grammar list")
                }
                if let first = grammarTaughtAt[id] {
                    problems.append("grammar \(id) is taught twice, by \(units[first].id) and \(unit.id)")
                } else {
                    grammarTaughtAt[id] = i
                }
            }
            for id in unit.sentences {
                if !sentenceIds.contains(id) {
                    problems.append("unit \(unit.id) lists sentence \(id), which is not in the sentence list")
                }
                if let first = sentenceListedAt[id] {
                    problems.append("sentence \(id) is listed by two units, \(units[first].id) and \(unit.id)")
                } else {
                    sentenceListedAt[id] = i
                }
            }
        }

        // An item states its unit twice: once on itself, once in the unit's list. The unit list is
        // the curriculum the builder walks, so it wins, but the two drifting apart is exactly how
        // a gate hole opens. Report the drift and fall back to the item's own claim, so that one
        // missing line in a unit does not bury the file in prerequisite errors as well.
        for word in vocab where !word.id.isEmpty {
            guard let declared = unitIndex[word.unit] else {
                problems.append("vocab \(word.id) names unit \(word.unit), which does not exist")
                continue
            }
            if let taught = vocabTaughtAt[word.id] {
                if taught != declared {
                    problems.append("vocab \(word.id) names unit \(word.unit), but \(units[taught].id) is the unit whose teachesVocab lists it")
                }
            } else {
                problems.append("vocab \(word.id) names unit \(word.unit), but no unit's teachesVocab lists it, so it is never taught")
                vocabTaughtAt[word.id] = declared
            }
        }

        for point in grammar where !point.id.isEmpty {
            guard let declared = unitIndex[point.unit] else {
                problems.append("grammar \(point.id) names unit \(point.unit), which does not exist")
                continue
            }
            if let taught = grammarTaughtAt[point.id] {
                if taught != declared {
                    problems.append("grammar \(point.id) names unit \(point.unit), but \(units[taught].id) is the unit whose teachesGrammar lists it")
                }
            } else {
                problems.append("grammar \(point.id) names unit \(point.unit), but no unit's teachesGrammar lists it, so it is never taught")
                grammarTaughtAt[point.id] = declared
            }
        }

        // MARK: A grammar point may not need what its unit has not reached

        for point in grammar where !point.id.isEmpty {
            guard let at = grammarTaughtAt[point.id] else { continue }
            for id in point.requiresVocab {
                guard let taught = vocabTaughtAt[id] else {
                    problems.append("grammar \(point.id) requires vocab \(id), which the course never teaches")
                    continue
                }
                if taught > at {
                    problems.append("grammar \(point.id) is taught in \(units[at].id) but requires vocab \(id), which is not taught until \(units[taught].id)")
                }
            }
            for id in point.requiresGrammar {
                guard let taught = grammarTaughtAt[id] else {
                    problems.append("grammar \(point.id) requires grammar \(id), which the course never teaches")
                    continue
                }
                if taught > at {
                    problems.append("grammar \(point.id) is taught in \(units[at].id) but requires grammar \(id), which is not taught until \(units[taught].id)")
                }
            }
        }

        // MARK: A sentence may not use what its unit has not reached

        for sentence in sentences where !sentence.id.isEmpty {
            guard let at = unitIndex[sentence.unit] else {
                problems.append("sentence \(sentence.id) names unit \(sentence.unit), which does not exist")
                continue
            }
            if let listed = sentenceListedAt[sentence.id] {
                if listed != at {
                    problems.append("sentence \(sentence.id) names unit \(sentence.unit), but \(units[listed].id) is the unit that lists it")
                }
            } else {
                problems.append("sentence \(sentence.id) names unit \(sentence.unit), but no unit lists it, so it is never shown")
            }
            for id in sentence.usesVocab {
                guard let taught = vocabTaughtAt[id] else {
                    problems.append("sentence \(sentence.id) uses vocab \(id), which the course never teaches")
                    continue
                }
                if taught > at {
                    problems.append("sentence \(sentence.id) is in \(sentence.unit) but uses vocab \(id), which is not taught until \(units[taught].id)")
                }
            }
            for id in sentence.usesGrammar {
                guard let taught = grammarTaughtAt[id] else {
                    problems.append("sentence \(sentence.id) uses grammar \(id), which the course never teaches")
                    continue
                }
                if taught > at {
                    problems.append("sentence \(sentence.id) is in \(sentence.unit) but uses grammar \(id), which is not taught until \(units[taught].id)")
                }
            }

            // The circular rule, and the reason English is not offered as a course at all: an
            // exercise built on this sentence would show the answer in the prompt.
            if !sentence.english.isEmpty,
               AnswerChecker.normalise(sentence.english) == AnswerChecker.normalise(sentence.native) {
                problems.append("sentence \(sentence.id) has an english gloss identical to its native form once normalised, so translating it means copying it")
            }

            // A gap that is not in the sentence cannot be blanked, and the exercise would either
            // skip the sentence or blank the wrong token.
            if !sentence.tokens.isEmpty {
                for target in sentence.clozeTargets where !sentence.tokens.contains(target) {
                    problems.append("sentence \(sentence.id) lists clozeTarget \"\(target)\", which is not one of its tokens")
                }
            }
        }

        return problems
    }
}

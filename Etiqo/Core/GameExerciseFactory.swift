import Foundation

// MARK: - Tile splitting

enum TileSplit {

    /// Priority order, straight from the data audit: hyphenated romanisation first (107 of 119
    /// lexicons are syllable hyphenated), then native grapheme clusters, then word order.
    static func split(_ word: LexWord) -> (mode: TileMode, parts: [String])? {
        let syllables = word.roman
            .split { $0 == "-" || $0 == " " }
            .map(String.init)
            .filter { !$0.isEmpty }
        if syllables.count >= 3, word.showsRoman || syllables.count >= 3 {
            return (.syllable, Array(syllables.prefix(8)))
        }

        // A space becomes a tray tile drawn as an empty box, indistinguishable from an unfilled
        // slot, and "Wo is...?" becomes three identical dots. Character mode only takes a word
        // that is one unbroken run of letters; anything else falls through to word order.
        let clusters = word.native.map(String.init)
        if clusters.count >= 4, clusters.count <= 10, word.showsRoman,
           word.native.allSatisfy(\.isLetter) {
            return (.character, clusters)
        }

        let tokens = word.native.split(separator: " ").map(String.init)
        if tokens.count >= 3 { return (.word, tokens) }

        return nil
    }

    /// What a typed recall item compares against. Never a Devanagari keyboard: for a non-Latin
    /// course you type the romanisation.
    static func typeTarget(_ word: LexWord) -> String {
        word.showsRoman ? word.roman.replacingOccurrences(of: "-", with: "") : word.native
    }
}

// MARK: - Factory

/// Fills a stop's slots with concrete exercises.
///
/// The one rule that makes 119 courses work: nothing is emitted whose kind is absent from
/// `course.capabilities.kinds`. Every slot is an ordered list of preferences and the walker
/// skips what the data cannot support, with word to meaning as the guaranteed backstop.
enum ExerciseFactory {

    // MARK: Entry points

    static func exercises(for stop: Stop,
                          in course: Course,
                          tier: ExerciseTier,
                          memory: [String: ItemMemory] = [:],
                          countries: [String: Country] = [:],
                          foreignTips: [String] = [],
                          now: Date = Date(),
                          salt: String = "") -> [Exercise] {
        // Seeded per stop, so a replay reshuffles rather than becoming a different lesson.
        var rng = GameRandom("\(course.code)|\(stop.id)|\(tier.rawValue)|\(salt)")
        var ctx = Context(course: course, stop: stop, tier: tier, memory: memory,
                          countries: countries, foreignTips: foreignTips, now: now, rng: rng)
        defer { rng = ctx.rng }

        switch stop.kind {
        case .teaching:   return teaching(&ctx)
        case .script:     return script(&ctx)
        case .sounds:     return sounds(&ctx)
        case .situation:  return situation(&ctx)
        case .borders:    return borders(&ctx)
        case .checkpoint: return mixed(&ctx, words: legWords(ctx))
        case .departure:  return departure(&ctx)
        }
    }

    /// A checkpoint draws from its own leg only, with the words already met as the fallback.
    private static func legWords(_ ctx: Context) -> [LexWord] {
        if let leg = ctx.course.leg(ctx.stop.legId), !leg.wordIds.isEmpty {
            return ctx.course.words(leg.wordIds)
        }
        if let category = ctx.stop.categories.first {
            return ctx.course.lexicon.words(in: category)
        }
        return ctx.course.words(ctx.stop.reviewWordIds)
    }

    /// Convenience for callers that already hold the content store, which is all of the UI.
    static func exercises(for stop: Stop,
                          in course: Course,
                          tier: ExerciseTier,
                          memory: [String: ItemMemory] = [:],
                          content: ContentStore,
                          now: Date = Date(),
                          salt: String = "") -> [Exercise] {
        exercises(for: stop,
                  in: course,
                  tier: tier,
                  memory: memory,
                  countries: countryLookup(course, content),
                  foreignTips: foreignTips(course, content),
                  now: now,
                  salt: salt)
    }

    static func countryLookup(_ course: Course, _ content: ContentStore) -> [String: Country] {
        var out: [String: Country] = [:]
        for id in course.countryIds {
            if let c = content.country(id) { out[id] = c }
        }
        return out
    }

    /// Tip distractors have to come from other languages: two tips about the same language are
    /// both true, which makes a four way unanswerable.
    static func foreignTips(_ course: Course, _ content: ContentStore) -> [String] {
        var rng = GameRandom("\(course.code)|tips")
        let codes = content.lexicons.keys.filter { $0 != course.code }.sorted()
        return codes.sampled(4, using: &rng).compactMap { content.lexicon($0) }
            .flatMap { lex in lex.pronunciationTips.map { $0 } }
    }

    // MARK: Context

    private struct Context {
        let course: Course
        let stop: Stop
        let tier: ExerciseTier
        let memory: [String: ItemMemory]
        let countries: [String: Country]
        let foreignTips: [String]
        let now: Date
        var rng: GameRandom
        var counter = 0

        mutating func id(_ kind: ExerciseKind) -> String {
            counter += 1
            return "\(stop.id)#\(counter).\(kind.rawValue)"
        }

        func supports(_ kind: ExerciseKind) -> Bool { course.capabilities.supports(kind) }
        func mastery(_ key: String) -> Double { memory[key]?.mastery(at: now) ?? 0 }
    }

    // MARK: Stop templates

    private static func teaching(_ ctx: inout Context) -> [Exercise] {
        let newWords = ctx.course.words(ctx.stop.newWordIds)
        let known = ctx.course.words(ctx.stop.reviewWordIds)
        var out: [Exercise] = []
        var graded = 0
        let target = ctx.stop.slotCount
        let reserved = 2

        // Meet a word, then answer on it straight away. Two at a time, then the rest together.
        for (i, word) in newWords.enumerated() {
            out.append(present(word: word, course: ctx.course))
            let first = i.isMultiple(of: 2)
            if let ex = first
                ? wordToMeaning(word: word, course: ctx.course, tier: ctx.tier,
                                idPrefix: ctx.id(.wordToMeaning), rng: &ctx.rng)
                : meaningToWord(word: word, course: ctx.course, tier: ctx.tier,
                                idPrefix: ctx.id(.meaningToWord), rng: &ctx.rng) {
                out.append(ex)
                graded += 1
            }
            // Match up as soon as there are enough words to make one, never as the opener.
            if i == 1, graded < target - reserved {
                let pool = newWords.prefix(i + 1) + known.suffix(4)
                if let ex = matchPairs(words: Array(pool), course: ctx.course, tier: ctx.tier,
                                       idPrefix: ctx.id(.matchPairs), rng: &ctx.rng) {
                    out.append(ex)
                    graded += 1
                }
            }
        }

        // Reinforcement, rotating through the kinds this course can actually support.
        let rotation: [[ExerciseKind]] = [
            [.transliterationRead, .tileWord, .meaningToWord, .wordToMeaning],
            [.tileWord, .typedRecall, .meaningToWord, .wordToMeaning],
            [.meaningToWord, .transliterationRead, .wordToMeaning],
            [.typedRecall, .tileWord, .wordToMeaning],
        ]
        var r = 0
        while graded < target - reserved - 1 && !newWords.isEmpty {
            let word = newWords[r % newWords.count]
            if let ex = build(prefs: rotation[r % rotation.count], word: word, &ctx) {
                out.append(ex)
                graded += 1
            } else {
                break
            }
            r += 1
        }

        // Odd one out, framed situationally rather than taxonomically.
        if graded < target - reserved, let category = ctx.stop.categories.first,
           let ex = oddOneOut(category: category, course: ctx.course, tier: ctx.tier,
                              idPrefix: ctx.id(.oddOneOut), rng: &ctx.rng) {
            out.append(ex)
            graded += 1
        }

        out += closers(&ctx, count: target - graded, pool: newWords + known)
        return out
    }

    private static func script(_ ctx: inout Context) -> [Exercise] {
        guard let scriptId = ctx.stop.scriptId, let script = ctx.course.script(scriptId) else {
            return mixed(&ctx, words: ctx.course.words(ctx.stop.reviewWordIds))
        }
        let chars = ctx.stop.characters
        var out: [Exercise] = []
        var graded = 0
        let target = ctx.stop.slotCount

        out.append(Exercise(id: ctx.id(.scriptRow),
                            kind: .scriptRow,
                            tier: ctx.tier,
                            itemKeys: [],
                            content: .scriptRow(ScriptRowCard(scriptId: script.id,
                                                              scriptName: script.name,
                                                              label: ctx.stop.rowLabel ?? "",
                                                              note: rowNote(script, ctx.stop.rowLabel),
                                                              chars: chars,
                                                              learnFirst: ctx.stop.isFirstScriptStop ? script.learnFirst : nil,
                                                              isRightToLeft: script.isRightToLeft))))

        for (i, char) in chars.enumerated() where graded < target - 2 {
            // Every row is met both ways, reading and recall.
            let reverse = i % 3 == 2
            if let ex = glyph(char: char, script: script, course: ctx.course, reverse: reverse,
                              tier: ctx.tier, idPrefix: ctx.id(reverse ? .glyphRecall : .glyphRecognition),
                              rng: &ctx.rng) {
                out.append(ex)
                graded += 1
            }
        }

        if graded < target - 2, chars.count >= 3,
           let ex = matchChars(chars: chars, script: script, course: ctx.course, tier: ctx.tier,
                               idPrefix: ctx.id(.matchPairs), rng: &ctx.rng) {
            out.append(ex)
            graded += 1
        }

        // The first two script stops sit before any word has been taught, so there is nothing the
        // player already knows to close on. Their tail stays inside the alphabet rather than
        // reserving slots the closers cannot honestly fill.
        let reviewPool = ctx.course.words(ctx.stop.reviewWordIds)
        let reserved = reviewPool.isEmpty ? 0 : 2
        while graded < target - reserved {
            guard let ex = spotTheCharacter(chars: chars, script: script, course: ctx.course,
                                            tier: ctx.tier, idPrefix: ctx.id(.spotTheCharacter),
                                            rng: &ctx.rng) else { break }
            out.append(ex)
            graded += 1
        }

        out += closers(&ctx, count: target - graded, pool: reviewPool)
        return out
    }

    private static func sounds(_ ctx: inout Context) -> [Exercise] {
        var out: [Exercise] = []
        var graded = 0
        let target = ctx.stop.slotCount
        let variant = ctx.course.latinVariant

        if !ctx.stop.characters.isEmpty, let variant {
            for char in ctx.stop.characters {
                out.append(Exercise(id: ctx.id(.present),
                                    kind: .present,
                                    tier: ctx.tier,
                                    itemKeys: [],
                                    content: .present(PresentCard(native: char.c,
                                                                  roman: nil,
                                                                  english: char.r,
                                                                  categoryTitle: variant.name,
                                                                  symbol: "waveform",
                                                                  note: nil))))
            }
            for char in ctx.stop.characters where graded < target {
                if let ex = letterSound(char: char, variant: variant, course: ctx.course,
                                        tier: ctx.tier, idPrefix: ctx.id(.letterSound), rng: &ctx.rng) {
                    out.append(ex)
                    graded += 1
                }
            }
            // Whichever letters could not carry an honest four-way leave room here, and a real
            // word with the mark in the right place is the better question anyway.
            if ctx.supports(.spellingChoice) {
                let candidates = CourseBuilder.wordsContainingVariantChars(lexicon: ctx.course.lexicon,
                                                                           variant: variant)
                    .shuffled(using: &ctx.rng)
                for word in candidates where graded < target {
                    if let ex = spellingChoice(word: word, variant: variant, course: ctx.course,
                                               tier: ctx.tier, idPrefix: ctx.id(.spellingChoice),
                                               rng: &ctx.rng) {
                        out.append(ex)
                        graded += 1
                    }
                }
            }
        } else {
            // The four pronunciation tips, presented as cards and then asked about.
            for tip in ctx.course.lexicon.pronunciationTips {
                out.append(Exercise(id: ctx.id(.present),
                                    kind: .present,
                                    tier: ctx.tier,
                                    itemKeys: [],
                                    // Empty `native` means the card has no headword, just the line.
                                    content: .present(PresentCard(native: "",
                                                                  roman: nil,
                                                                  english: tip,
                                                                  categoryTitle: "How it sounds",
                                                                  symbol: "waveform",
                                                                  note: nil))))
            }
            for i in ctx.course.lexicon.pronunciationTips.indices where graded < target {
                if let ex = tipRecall(index: i, course: ctx.course, tier: ctx.tier,
                                      foreign: ctx.foreignTips, idPrefix: ctx.id(.tipRecall),
                                      rng: &ctx.rng) {
                    out.append(ex)
                    graded += 1
                }
            }
        }

        out += closers(&ctx, count: target - graded, pool: ctx.course.words(ctx.stop.reviewWordIds))
        return out
    }

    private static func situation(_ ctx: inout Context) -> [Exercise] {
        var out: [Exercise] = []
        var graded = 0
        let target = ctx.stop.slotCount
        let category = ctx.stop.categories.first ?? .greetings

        for id in ctx.stop.phraseIds {
            guard let attributed = ctx.course.phrase(id) else { continue }
            let country = ctx.countries[attributed.countryId]
            let scene = makeScene(attributed, country: country, category: category)

            if let say = situationSay(scene: scene, phrase: attributed, course: ctx.course,
                                      tier: ctx.tier, idPrefix: ctx.id(.situationSay), rng: &ctx.rng) {
                out.append(say)
                graded += 1
            }
            if let country,
               let act = situationDo(scene: scene, country: country, category: category,
                                     course: ctx.course, tier: ctx.tier,
                                     idPrefix: ctx.id(.situationDo), rng: &ctx.rng) {
                out.append(act)
                graded += 1
            }
        }

        // Word order assembly over a whole phrase. Only 29 of the 119 courses can support it
        // (CJK and Thai do not use spaces), so it is a bonus that lives here rather than a
        // teaching kind, and it never takes one of the reserved closing slots.
        if graded < target - 2, ctx.supports(.tilePhrase) {
            let candidates = ctx.stop.phraseIds.compactMap { ctx.course.phrase($0) }
                .filter { $0.phrase.native.split(separator: " ").count >= 3 }
            if let phrase = candidates.sampled(1, using: &ctx.rng).first,
               let ex = phraseTiles(phrase: phrase, course: ctx.course, tier: ctx.tier,
                                    idPrefix: ctx.id(.tilePhrase), rng: &ctx.rng) {
                out.append(ex)
                graded += 1
            }
        }

        out += closers(&ctx, count: max(0, target - graded),
                       pool: ctx.course.words(ctx.stop.reviewWordIds))
        return out
    }

    private static func borders(_ ctx: inout Context) -> [Exercise] {
        var out: [Exercise] = []
        var graded = 0
        let target = ctx.stop.slotCount
        let pool = ctx.course.countryIds.compactMap { ctx.countries[$0] }
        guard pool.count >= 2 else {
            return mixed(&ctx, words: ctx.course.words(ctx.stop.reviewWordIds))
        }

        for country in pool.sampled(min(4, pool.count), using: &ctx.rng) where graded < target - 2 {
            let others = pool.filter { $0.id != country.id }
            let distractors = others.sampled(3, using: &ctx.rng).map {
                ChoiceOption(id: "b:\($0.id)", text: trimmed($0.greeting.note, 160))
            }
            guard distractors.count >= 3 else { continue }
            let correct = ChoiceOption(id: "b:\(country.id)", text: trimmed(country.greeting.note, 160))
            guard let built = assemble(correct: correct, distractors: distractors, rng: &ctx.rng) else { continue }
            let prompt = ChoicePrompt(instruction: "You know the words. Now, where are you?",
                                      display: "How does hello land in \(country.name)?",
                                      displaySecondary: country.emojiFlag)
            out.append(Exercise(id: ctx.id(.borders),
                                kind: .borders,
                                tier: ctx.tier,
                                itemKeys: [],
                                content: .choice(ChoiceExercise(prompt: prompt,
                                                                options: built.options,
                                                                correctIndex: built.index,
                                                                teachingLine: country.greeting.note,
                                                                isRightToLeft: false))))
            graded += 1
        }

        out += closers(&ctx, count: target - graded, pool: ctx.course.words(ctx.stop.reviewWordIds))
        return out
    }

    /// Checkpoint shape: spread over the leg, no new material, harder at higher tiers.
    private static func mixed(_ ctx: inout Context, words: [LexWord]) -> [Exercise] {
        var out: [Exercise] = []
        var graded = 0
        let target = ctx.stop.slotCount
        let reserved = 2
        guard !words.isEmpty else { return out }

        var ordered = words.shuffled(using: &ctx.rng)
        // Weakest first, so a checkpoint spends its slots where they are worth spending.
        ordered.sort { ctx.mastery(ItemKey.word($0)) < ctx.mastery(ItemKey.word($1)) }

        let plan: [[ExerciseKind]] = ctx.tier == .learned
            ? [[.wordToMeaning], [.meaningToWord], [.wordToMeaning], [.meaningToWord],
               [.transliterationRead, .meaningToWord], [.transliterationRead, .wordToMeaning],
               [.tileWord, .meaningToWord], [.tileWord, .wordToMeaning]]
            : [[.meaningToWord], [.typedRecall, .meaningToWord], [.meaningToWord],
               [.typedRecall, .meaningToWord], [.transliterationRead, .meaningToWord],
               [.typedRecall, .tileWord, .meaningToWord], [.tileWord, .typedRecall, .meaningToWord],
               [.meaningToWord]]

        var i = 0
        while graded < target - reserved - 2 && i < plan.count * 2 {
            let word = ordered[i % ordered.count]
            if let ex = build(prefs: plan[i % plan.count], word: word, &ctx) {
                out.append(ex)
                graded += 1
            }
            i += 1
        }

        if graded < target - reserved,
           let ex = matchPairs(words: ordered, course: ctx.course, tier: ctx.tier,
                               idPrefix: ctx.id(.matchPairs), rng: &ctx.rng) {
            out.append(ex)
            graded += 1
        }
        if graded < target - reserved, let category = ctx.stop.categories.first,
           let ex = oddOneOut(category: category, course: ctx.course, tier: ctx.tier,
                              idPrefix: ctx.id(.oddOneOut), rng: &ctx.rng) {
            out.append(ex)
            graded += 1
        }
        while graded < target - reserved {
            let word = ordered[graded % ordered.count]
            guard let ex = build(prefs: [.meaningToWord, .wordToMeaning], word: word, &ctx) else { break }
            out.append(ex)
            graded += 1
        }

        out += closers(&ctx, count: target - graded, pool: ordered)
        return out
    }

    /// Two from every leg, weighted toward the lowest mastery, ending on the five words the
    /// player has got right most often. You finish your course by getting everything right.
    private static func departure(_ ctx: inout Context) -> [Exercise] {
        var out: [Exercise] = []
        var graded = 0
        let target = ctx.stop.slotCount
        let reserved = 5

        for leg in ctx.course.legs where !leg.isPrologue {
            let words = ctx.course.words(leg.wordIds)
                .sorted { ctx.mastery(ItemKey.word($0)) < ctx.mastery(ItemKey.word($1)) }
            for word in words.prefix(2) where graded < target - reserved {
                let prefs: [ExerciseKind] = ctx.tier == .learned
                    ? [.meaningToWord, .wordToMeaning]
                    : [.typedRecall, .meaningToWord, .wordToMeaning]
                if let ex = build(prefs: prefs, word: word, &ctx) {
                    out.append(ex)
                    graded += 1
                }
            }
        }

        let strongest = ctx.course.lexicon.words
            .sorted { ctx.mastery(ItemKey.word($0)) > ctx.mastery(ItemKey.word($1)) }
        while graded < target - reserved {
            let word = strongest[graded % strongest.count]
            guard let ex = build(prefs: [.meaningToWord, .wordToMeaning], word: word, &ctx) else { break }
            out.append(ex)
            graded += 1
        }

        out += closers(&ctx, count: target - graded, pool: strongest)
        return out
    }

    // MARK: End on a high
    //
    // The last slots of every stop come from items the player already knows. The engine also
    // swaps in anything answered correctly earlier in the same session, and never places a
    // requeue after them.
    //
    // A stop with nothing behind it, which is the first stop of all 119 courses, has no such
    // items. It closes short rather than falling back to the whole lexicon: that fallback ended
    // the prologue on graded questions about words the course had not taught, wrote failing
    // reviews for them and listed them on the summary as if they had been met.

    private static func closers(_ ctx: inout Context, count: Int, pool: [LexWord]) -> [Exercise] {
        guard count > 0, !pool.isEmpty else { return [] }
        var candidates = pool
        candidates.sort { ctx.mastery(ItemKey.word($0)) > ctx.mastery(ItemKey.word($1)) }
        var out: [Exercise] = []
        var i = 0
        while out.count < count && i < candidates.count * 2 {
            let word = candidates[i % candidates.count]
            let prefs: [ExerciseKind] = word.category == .numbers
                ? [.numeralDrill, .wordToMeaning]
                : [.wordToMeaning]
            if let ex = build(prefs: prefs, word: word, &ctx) { out.append(ex) }
            i += 1
        }
        return out
    }

    // MARK: The preference walker

    private static func build(prefs: [ExerciseKind], word: LexWord, _ ctx: inout Context) -> Exercise? {
        for kind in prefs {
            guard ctx.supports(kind) else { continue }
            let id = ctx.id(kind)
            let made: Exercise?
            switch kind {
            case .wordToMeaning:
                made = wordToMeaning(word: word, course: ctx.course, tier: ctx.tier, idPrefix: id, rng: &ctx.rng)
            case .meaningToWord:
                made = meaningToWord(word: word, course: ctx.course, tier: ctx.tier, idPrefix: id, rng: &ctx.rng)
            case .transliterationRead:
                made = transliteration(word: word, course: ctx.course, tier: ctx.tier, idPrefix: id, rng: &ctx.rng)
            case .tileWord:
                made = tiles(word: word, course: ctx.course, tier: ctx.tier, idPrefix: id, rng: &ctx.rng)
            case .typedRecall:
                made = ctx.tier == .learned
                    ? nil    // typing is a Polished tier tool, never a first meeting
                    : typed(word: word, course: ctx.course, tier: ctx.tier, idPrefix: id, rng: &ctx.rng)
            case .numeralDrill:
                made = numeral(word: word, course: ctx.course, tier: ctx.tier, reverse: false, idPrefix: id, rng: &ctx.rng)
            case .numeralRecall:
                made = numeral(word: word, course: ctx.course, tier: ctx.tier, reverse: true, idPrefix: id, rng: &ctx.rng)
            default:
                made = nil
            }
            if let made { return made }
        }
        // Word to meaning is the floor. Every course has fifty words with no duplicate glosses.
        return wordToMeaning(word: word, course: ctx.course, tier: ctx.tier,
                             idPrefix: ctx.id(.wordToMeaning), rng: &ctx.rng)
    }

    // MARK: Individual builders

    static func present(word: LexWord, course: Course) -> Exercise {
        let tip = matchingTip(for: word, in: course)
        return Exercise(id: "\(course.code).present.\(word.id)",
                        kind: .present,
                        tier: .learned,
                        itemKeys: [],
                        content: .present(PresentCard(native: word.native,
                                                      roman: word.showsRoman ? word.roman : nil,
                                                      english: word.english,
                                                      categoryTitle: word.category.title,
                                                      symbol: word.category.symbol,
                                                      note: tip,
                                                      isRightToLeft: course.isRightToLeft)))
    }

    static func wordToMeaning(word: LexWord,
                              course: Course,
                              tier: ExerciseTier,
                              idPrefix: String,
                              rng: inout GameRandom) -> Exercise? {
        let distractors = sameCategoryWords(word, course: course, rng: &rng, limit: 3)
            .map { ChoiceOption(id: $0.id, text: $0.english) }
        guard let built = assemble(correct: ChoiceOption(id: word.id, text: word.english),
                                   distractors: distractors, rng: &rng) else { return nil }
        let prompt = ChoicePrompt(instruction: "What does it mean?",
                                  display: word.native,
                                  displaySecondary: (tier.showsRoman && word.showsRoman) ? word.roman : nil,
                                  isNativeDisplay: true)
        return Exercise(id: idPrefix,
                        kind: .wordToMeaning,
                        tier: tier,
                        itemKeys: [ItemKey.word(word)],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: matchingTip(for: word, in: course),
                                                        isRightToLeft: course.isRightToLeft)))
    }

    static func meaningToWord(word: LexWord,
                              course: Course,
                              tier: ExerciseTier,
                              idPrefix: String,
                              rng: inout GameRandom) -> Exercise? {
        // Distractors that start with the same character are real confusion, not noise.
        var pool = course.lexicon.words.filter { $0.id != word.id && $0.category == word.category }
        pool.sort { a, b in
            let sa = a.native.first == word.native.first
            let sb = b.native.first == word.native.first
            return sa == sb ? a.native < b.native : sa
        }
        if pool.count < 3 {
            pool += course.lexicon.words.filter { $0.id != word.id && $0.category != word.category }
                .shuffled(using: &rng)
        }
        let distractors = pool.prefix(6).map { $0 }.sampled(3, using: &rng).map {
            ChoiceOption(id: $0.id,
                         text: $0.native,
                         secondary: (tier.showsRoman && $0.showsRoman) ? $0.roman : nil,
                         isNative: true)
        }
        let correct = ChoiceOption(id: word.id,
                                   text: word.native,
                                   secondary: (tier.showsRoman && word.showsRoman) ? word.roman : nil,
                                   isNative: true)
        guard let built = assemble(correct: correct, distractors: distractors, rng: &rng) else { return nil }
        let prompt = ChoicePrompt(instruction: "How do you say it?", display: word.english)
        return Exercise(id: idPrefix,
                        kind: .meaningToWord,
                        tier: tier,
                        itemKeys: [ItemKey.word(word)],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: matchingTip(for: word, in: course),
                                                        isRightToLeft: course.isRightToLeft)))
    }

    /// The exercise that actually teaches a script, because it forces character level reading
    /// rather than word shape recognition. Distractors are the nearest romanisations by edit
    /// distance, so they differ by a vowel, not by being obviously another word.
    static func transliteration(word: LexWord,
                                course: Course,
                                tier: ExerciseTier,
                                idPrefix: String,
                                rng: inout GameRandom) -> Exercise? {
        guard word.showsRoman else { return nil }
        let neighbours = course.lexicon.words
            .filter { $0.id != word.id && $0.showsRoman && $0.roman != word.roman }
            .sorted {
                let da = AnswerChecker.levenshtein($0.roman, word.roman)
                let db = AnswerChecker.levenshtein($1.roman, word.roman)
                return da == db ? $0.roman < $1.roman : da < db
            }
            .prefix(3)
            .map { ChoiceOption(id: $0.id, text: $0.roman) }
        guard let built = assemble(correct: ChoiceOption(id: word.id, text: word.roman),
                                   distractors: Array(neighbours), rng: &rng) else { return nil }
        let prompt = ChoicePrompt(instruction: "Which one says it?",
                                  display: word.native,
                                  isNativeDisplay: true)
        return Exercise(id: idPrefix,
                        kind: .transliterationRead,
                        tier: tier,
                        itemKeys: [ItemKey.word(word)],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: tier.hidesGloss ? nil : word.english,
                                                        isRightToLeft: course.isRightToLeft)))
    }

    static func glyph(char: ScriptChar,
                      script: WritingScript,
                      course: Course,
                      reverse: Bool,
                      tier: ExerciseTier,
                      idPrefix: String,
                      rng: inout GameRandom) -> Exercise? {
        // Same row first: visually and phonetically confusable is the point.
        //
        // Distractors are filtered on the reading as well as on the glyph. `assemble` only dedupes
        // an option against its own text, so in the recall direction, where the options are
        // characters, two letters both romanised "hä" survive it and the question has two right
        // answers. Nineteen rows across ten scripts contain such a pair.
        let row = script.rows.first { $0.chars.contains(char) }
        var seenChars: Set<String> = [char.c]
        var seenReadings: Set<String> = [char.r.lowercased()]
        func admit(_ candidate: ScriptChar) -> Bool {
            guard seenChars.insert(candidate.c).inserted else { return false }
            return seenReadings.insert(candidate.r.lowercased()).inserted
        }
        var pool = (row?.chars ?? []).filter(admit)
        if pool.count < 3 {
            pool += script.rows.flatMap(\.chars).filter(admit)
        }
        let picked = pool.sampled(3, using: &rng)
        let distractors = picked.map {
            reverse ? ChoiceOption(id: $0.id, text: $0.c, isNative: true)
                    : ChoiceOption(id: $0.id, text: $0.r)
        }
        let correct = reverse
            ? ChoiceOption(id: char.id, text: char.c, isNative: true)
            : ChoiceOption(id: char.id, text: char.r)
        guard let built = assemble(correct: correct, distractors: distractors, rng: &rng) else { return nil }
        let prompt = reverse
            ? ChoicePrompt(instruction: "Which character is this?", display: char.r)
            : ChoicePrompt(instruction: "How is it read?", display: char.c, isNativeDisplay: true)
        return Exercise(id: idPrefix,
                        kind: reverse ? .glyphRecall : .glyphRecognition,
                        tier: tier,
                        itemKeys: [ItemKey.character(script: script.id, char: char.c)],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: "\(char.c) is \(char.r)",
                                                        isRightToLeft: script.isRightToLeft)))
    }

    /// Which of these characters appears in this word. The bridge from alphabet to vocabulary.
    static func spotTheCharacter(chars: [ScriptChar],
                                 script: WritingScript,
                                 course: Course,
                                 tier: ExerciseTier,
                                 idPrefix: String,
                                 rng: inout GameRandom) -> Exercise? {
        let candidates = chars.compactMap { char -> (ScriptChar, LexWord)? in
            guard let word = course.lexicon.words.first(where: { $0.native.contains(char.c) }) else { return nil }
            return (char, word)
        }
        guard let (char, word) = candidates.sampled(1, using: &rng).first else { return nil }
        let others = script.rows.flatMap(\.chars)
            .filter { !word.native.contains($0.c) && $0.c != char.c }
            .sampled(3, using: &rng)
            .map { ChoiceOption(id: $0.id, text: $0.c, isNative: true) }
        guard let built = assemble(correct: ChoiceOption(id: char.id, text: char.c, isNative: true),
                                   distractors: others, rng: &rng) else { return nil }
        let prompt = ChoicePrompt(instruction: "Which of these is in the word?",
                                  display: word.native,
                                  displaySecondary: word.showsRoman ? word.roman : nil,
                                  isNativeDisplay: true)
        return Exercise(id: idPrefix,
                        kind: .spotTheCharacter,
                        tier: tier,
                        itemKeys: [ItemKey.character(script: script.id, char: char.c)],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: "\(word.native) is \(word.english)",
                                                        isRightToLeft: script.isRightToLeft)))
    }

    /// A letter's description with the letter itself taken out of it. "Á á, stressed a" and
    /// "É é, stressed e" both reduce to "stressed", which is the tell that the two are the same
    /// fact written twice.
    private static func soundSkeleton(_ char: ScriptChar) -> String {
        let letters = Set(char.c.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .filter { $0.isLetter })
        return char.r.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
            .filter { !($0.count == 1 && letters.contains($0.first!)) }
            .joined(separator: " ")
    }

    /// Latin variants describe their letters rather than transliterating them, so this runs the
    /// other way round: show the letter, pick the description.
    static func letterSound(char: ScriptChar,
                            variant: LatinVariant,
                            course: Course,
                            tier: ExerciseTier,
                            idPrefix: String,
                            rng: inout GameRandom) -> Exercise? {
        // Spanish offers Á É Í Ó Ú, all of them "stressed <that vowel>". Put four of them in one
        // question and the answer is whichever option ends in the letter on screen, which is
        // solvable with no Spanish at all. A sibling that reduces to the same skeleton is the same
        // fact, so it cannot be a distractor, and a letter left with fewer than three honest
        // distractors gets no question rather than a free one.
        let skeleton = soundSkeleton(char)
        let siblings = variant.chars.filter {
            $0.c != char.c
                && $0.r.caseInsensitiveCompare(char.r) != .orderedSame
                && soundSkeleton($0) != skeleton
        }
        let distractors = siblings.sampled(3, using: &rng).map { ChoiceOption(id: $0.id, text: $0.r) }
        guard let built = assemble(correct: ChoiceOption(id: char.id, text: char.r),
                                   distractors: distractors, rng: &rng) else { return nil }
        let prompt = ChoicePrompt(instruction: "What is this letter doing?",
                                  display: char.c,
                                  isNativeDisplay: true)
        return Exercise(id: idPrefix,
                        kind: .letterSound,
                        tier: tier,
                        itemKeys: [],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: "\(char.c): \(char.r)")))
    }

    /// Which spelling is right, built from a real word rather than an invented one.
    static func spellingChoice(word: LexWord,
                               variant: LatinVariant,
                               course: Course,
                               tier: ExerciseTier,
                               idPrefix: String,
                               rng: inout GameRandom) -> Exercise? {
        let stripped = word.native.folding(options: .diacriticInsensitive, locale: nil)
        var wrong: [String] = []
        if stripped != word.native { wrong.append(stripped) }
        // Move the mark somewhere else, and drop it entirely. Both are real mistakes.
        for other in variant.chars.prefix(4) {
            guard let target = other.c.lowercased().first(where: { $0.isLetter }) else { continue }
            let plain = String(target).folding(options: .diacriticInsensitive, locale: nil)
            guard plain != String(target) else { continue }
            let swapped = stripped.replacingOccurrences(of: plain, with: String(target))
            if swapped != word.native && swapped != stripped { wrong.append(swapped) }
            if wrong.count >= 3 { break }
        }
        let distractors = Array(Set(wrong)).sorted().prefix(3)
            .map { ChoiceOption(id: "s:\($0)", text: $0, isNative: true) }
        guard let built = assemble(correct: ChoiceOption(id: "s:\(word.native)", text: word.native, isNative: true),
                                   distractors: Array(distractors), rng: &rng,
                                   identity: { $0.text }) else { return nil }
        let prompt = ChoicePrompt(instruction: "Which spelling is right?", display: word.english)
        // No item key: this runs in the sounds prologue, before a single word has been taught, and
        // it grades whether a mark is in the right place rather than whether the word is known.
        // Writing a passing review here would seed mastery for vocabulary never presented.
        return Exercise(id: idPrefix,
                        kind: .spellingChoice,
                        tier: tier,
                        itemKeys: [],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: "\(word.native) is \(word.english)")))
    }

    /// Exactly two decoy tiles, taken from other words in the same lexicon rather than from
    /// random letters. Slot count equals the true tile count, so the decoys are the puzzle.
    static func tiles(word: LexWord,
                      course: Course,
                      tier: ExerciseTier,
                      idPrefix: String,
                      rng: inout GameRandom) -> Exercise? {
        guard let split = TileSplit.split(word), split.parts.count >= 3 else { return nil }
        var tiles = split.parts.enumerated().map { Tile(id: "t\($0.offset)", text: $0.element, isDecoy: false) }
        let solution = tiles.map(\.id)

        let others = course.lexicon.words.filter { $0.id != word.id }
            .compactMap { TileSplit.split($0)?.parts }
            .flatMap { $0 }
            .filter { part in !split.parts.contains(part) }
        for (i, decoy) in others.sampled(2, using: &rng).enumerated() {
            tiles.append(Tile(id: "d\(i)", text: decoy, isDecoy: true))
        }
        tiles.shuffle(using: &rng)

        let answer = split.mode == .word ? split.parts.joined(separator: " ")
            : split.mode == .character ? split.parts.joined()
            : split.parts.joined(separator: "-")
        return Exercise(id: idPrefix,
                        kind: .tileWord,
                        tier: tier,
                        itemKeys: [ItemKey.word(word)],
                        content: .tiles(TileExercise(instruction: split.mode.instruction,
                                                     gloss: word.english,
                                                     answer: answer,
                                                     tiles: tiles,
                                                     solution: solution,
                                                     mode: split.mode,
                                                     isRightToLeft: course.isRightToLeft,
                                                     teachingLine: word.showsRoman ? word.native : nil)))
    }

    static func phraseTiles(phrase: AttributedPhrase,
                            course: Course,
                            tier: ExerciseTier,
                            idPrefix: String,
                            rng: inout GameRandom) -> Exercise? {
        let tokens = phrase.phrase.native.split(separator: " ").map(String.init)
        guard tokens.count >= 3 else { return nil }
        var tiles = tokens.enumerated().map { Tile(id: "t\($0.offset)", text: $0.element, isDecoy: false) }
        let solution = tiles.map(\.id)
        let decoys = course.phrases
            .filter { $0.id != phrase.id }
            .flatMap { $0.phrase.native.split(separator: " ").map(String.init) }
            .filter { !tokens.contains($0) }
        for (i, decoy) in decoys.sampled(2, using: &rng).enumerated() {
            tiles.append(Tile(id: "d\(i)", text: decoy, isDecoy: true))
        }
        tiles.shuffle(using: &rng)
        return Exercise(id: idPrefix,
                        kind: .tilePhrase,
                        tier: tier,
                        itemKeys: [phrase.id],
                        content: .tiles(TileExercise(instruction: "Put the phrase in order",
                                                     gloss: phrase.phrase.english,
                                                     answer: phrase.phrase.native,
                                                     tiles: tiles,
                                                     solution: solution,
                                                     mode: .word,
                                                     isRightToLeft: course.isRightToLeft,
                                                     teachingLine: phrase.phrase.context)))
    }

    /// Five pairs, no fail state, an elapsed stopwatch rather than a countdown.
    static func matchPairs(words: [LexWord],
                           course: Course,
                           tier: ExerciseTier,
                           idPrefix: String,
                           rng: inout GameRandom) -> Exercise? {
        var unique: [LexWord] = []
        for w in words where !unique.contains(where: { $0.id == w.id }) { unique.append(w) }
        guard unique.count >= 3 else { return nil }
        let picked = unique.sampled(min(5, unique.count), using: &rng)
        guard picked.count >= 3 else { return nil }
        let pairs = picked.map {
            MatchPair(id: $0.id,
                      native: $0.native,
                      roman: (tier.showsRoman && $0.showsRoman) ? $0.roman : nil,
                      english: $0.english,
                      itemKey: ItemKey.word($0))
        }
        return Exercise(id: idPrefix,
                        kind: .matchPairs,
                        tier: tier,
                        itemKeys: pairs.map(\.itemKey),
                        content: .match(MatchExercise(instruction: "Match them up",
                                                      pairs: pairs,
                                                      leftOrder: pairs.map(\.id).shuffled(using: &rng),
                                                      rightOrder: pairs.map(\.id).shuffled(using: &rng),
                                                      isRightToLeft: course.isRightToLeft)))
    }

    private static func matchChars(chars: [ScriptChar],
                                   script: WritingScript,
                                   course: Course,
                                   tier: ExerciseTier,
                                   idPrefix: String,
                                   rng: inout GameRandom) -> Exercise? {
        // One character per reading. A grid whose English column reads "rä | lä | hä | hä | mä"
        // has no right answer for either of the two, and MatchGridView counts the inevitable
        // mis-tap against the character the learner read correctly.
        var seenReadings: Set<String> = []
        let distinct = chars.filter { seenReadings.insert($0.r.lowercased()).inserted }
        let picked = distinct.sampled(min(5, distinct.count), using: &rng)
        guard picked.count >= 3 else { return nil }
        let pairs = picked.map {
            MatchPair(id: $0.id,
                      native: $0.c,
                      roman: nil,
                      english: $0.r,
                      itemKey: ItemKey.character(script: script.id, char: $0.c))
        }
        return Exercise(id: idPrefix,
                        kind: .matchPairs,
                        tier: tier,
                        itemKeys: pairs.map(\.itemKey),
                        content: .match(MatchExercise(instruction: "Match them up",
                                                      pairs: pairs,
                                                      leftOrder: pairs.map(\.id).shuffled(using: &rng),
                                                      rightOrder: pairs.map(\.id).shuffled(using: &rng),
                                                      isRightToLeft: script.isRightToLeft)))
    }

    /// Framed situationally, never taxonomically. Nobody should learn our category names.
    private static let confusablePairs: [Set<LexCategory>] = [
        [.numbers, .time], [.directions, .survival], [.greetings, .survival], [.food, .shopping],
    ]

    static func oddOneOut(category: LexCategory,
                          course: Course,
                          tier: ExerciseTier,
                          idPrefix: String,
                          rng: inout GameRandom) -> Exercise? {
        let home = course.lexicon.words(in: category)
        guard home.count >= 3 else { return nil }
        let distant = LexCategory.allCases.filter { other in
            other != category && !confusablePairs.contains(Set([category, other]))
        }
        guard let awayCategory = distant.sampled(1, using: &rng).first else { return nil }
        let away = course.lexicon.words(in: awayCategory)
        guard let odd = away.sampled(1, using: &rng).first else { return nil }

        let three = home.sampled(3, using: &rng)
        guard three.count == 3 else { return nil }
        var options = (three + [odd]).map {
            ChoiceOption(id: $0.id,
                         text: $0.native,
                         secondary: tier.hidesGloss ? nil : $0.english,
                         isNative: true)
        }
        options.shuffle(using: &rng)
        guard let index = options.firstIndex(where: { $0.id == odd.id }) else { return nil }
        let prompt = ChoicePrompt(instruction: framing(category),
                                  display: "One of these does not belong")
        return Exercise(id: idPrefix,
                        kind: .oddOneOut,
                        tier: tier,
                        itemKeys: (three + [odd]).map { ItemKey.word($0) },
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: options,
                                                        correctIndex: index,
                                                        teachingLine: "\(odd.native) is \(odd.english). The others belong to \(category.title.lowercased()).",
                                                        isRightToLeft: course.isRightToLeft)))
    }

    private static func framing(_ category: LexCategory) -> String {
        switch category {
        case .greetings:  return "Three of these you would say on the way in. One you would not."
        case .survival:   return "Three of these get you out of trouble. One does not."
        case .numbers:    return "Three of these are numbers. One is not."
        case .directions: return "Three of these you would say to a stranger on a corner. One you would not."
        case .food:       return "Three of these belong at a table. One does not."
        case .shopping:   return "Three of these you would say at a market. One you would not."
        case .time:       return "Three of these are about when. One is not."
        case .emergency:  return "Three of these you would say if something went wrong. One you would not."
        }
    }

    static func typed(word: LexWord,
                      course: Course,
                      tier: ExerciseTier,
                      idPrefix: String,
                      rng: inout GameRandom) -> Exercise? {
        let target = TileSplit.typeTarget(word)
        // Typing "go" proves nothing.
        guard target.count >= 3 else { return nil }
        // Everything else this course teaches, so the near-miss credit cannot hand a pass to a
        // learner who typed a different word. 183 such pairs exist across 69 courses: Bulgarian
        // deset and devet, Afrikaans vier and hier, Aymara maya and paya.
        let confusables = course.lexicon.words
            .filter { $0.id != word.id }
            .flatMap { [TileSplit.typeTarget($0), $0.roman] }
            .filter { !$0.isEmpty }
        return Exercise(id: idPrefix,
                        kind: .typedRecall,
                        tier: tier,
                        itemKeys: [ItemKey.word(word)],
                        content: .typed(TypedExercise(instruction: word.showsRoman ? "Type it, as it sounds" : "Type it",
                                                      gloss: word.english,
                                                      answer: target,
                                                      alternatives: word.showsRoman ? [word.roman] : [],
                                                      confusables: confusables,
                                                      hint: String(target.prefix(1)),
                                                      native: word.native,
                                                      teachingLine: matchingTip(for: word, in: course))))
    }

    /// The only exercise whose prompt needs no language at all, and the most useful thing a
    /// traveller can use on day one.
    static func numeral(word: LexWord,
                        course: Course,
                        tier: ExerciseTier,
                        reverse: Bool,
                        idPrefix: String,
                        rng: inout GameRandom) -> Exercise? {
        guard word.category == .numbers, let value = digit(for: word.english) else { return nil }
        let others = course.lexicon.words(in: .numbers).filter { $0.id != word.id }
        let picked = others.sampled(3, using: &rng)
        guard picked.count == 3 else { return nil }

        if reverse {
            let distractors = picked.compactMap { w -> ChoiceOption? in
                guard let d = digit(for: w.english) else { return nil }
                return ChoiceOption(id: w.id, text: "\(d)")
            }
            guard let built = assemble(correct: ChoiceOption(id: word.id, text: "\(value)"),
                                       distractors: distractors, rng: &rng) else { return nil }
            let prompt = ChoicePrompt(instruction: "Which number is it?",
                                      display: word.native,
                                      displaySecondary: (tier.showsRoman && word.showsRoman) ? word.roman : nil,
                                      isNativeDisplay: true)
            return Exercise(id: idPrefix,
                            kind: .numeralRecall,
                            tier: tier,
                            itemKeys: [ItemKey.word(word)],
                            content: .choice(ChoiceExercise(prompt: prompt,
                                                            options: built.options,
                                                            correctIndex: built.index,
                                                            teachingLine: "\(word.native) is \(word.english)",
                                                            isRightToLeft: course.isRightToLeft)))
        }

        let distractors = picked.map {
            ChoiceOption(id: $0.id,
                         text: $0.native,
                         secondary: (tier.showsRoman && $0.showsRoman) ? $0.roman : nil,
                         isNative: true)
        }
        let correct = ChoiceOption(id: word.id,
                                   text: word.native,
                                   secondary: (tier.showsRoman && word.showsRoman) ? word.roman : nil,
                                   isNative: true)
        guard let built = assemble(correct: correct, distractors: distractors, rng: &rng) else { return nil }
        let prompt = ChoicePrompt(instruction: "Say the number", display: "\(value)", isNumeral: true)
        return Exercise(id: idPrefix,
                        kind: .numeralDrill,
                        tier: tier,
                        itemKeys: [ItemKey.word(word)],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: "\(word.native) is \(word.english)",
                                                        isRightToLeft: course.isRightToLeft)))
    }

    private static let numberWords = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
                                      "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10]

    private static func digit(for english: String) -> Int? {
        numberWords[english.lowercased().trimmingCharacters(in: .whitespaces)]
    }

    static func tipRecall(index: Int,
                          course: Course,
                          tier: ExerciseTier,
                          foreign: [String],
                          idPrefix: String,
                          rng: inout GameRandom) -> Exercise? {
        let tips = course.lexicon.pronunciationTips
        guard tips.indices.contains(index) else { return nil }
        // Two tips about the same language are both true, so the wrong answers have to come
        // from somewhere else. Without them there is no honest four way, and none is emitted.
        let distractors = foreign.filter { !tips.contains($0) }.sampled(3, using: &rng)
            .map { ChoiceOption(id: "ft:\($0.prefix(24))", text: $0) }
        guard distractors.count == 3 else { return nil }
        guard let built = assemble(correct: ChoiceOption(id: "t\(index)", text: tips[index]),
                                   distractors: distractors, rng: &rng) else { return nil }
        let prompt = ChoicePrompt(instruction: "Which of these is true of \(course.language)?",
                                  display: "How it sounds")
        return Exercise(id: idPrefix,
                        kind: .tipRecall,
                        tier: tier,
                        itemKeys: [ItemKey.tip(code: course.code, index: index)],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: tips[index])))
    }

    // MARK: Read the room

    private static func makeScene(_ attributed: AttributedPhrase,
                                  country: Country?,
                                  category: LexCategory) -> SituationScene {
        let place = setting(for: category, country: country)
        return SituationScene(id: attributed.id,
                              setting: place.setting,
                              moment: place.moment,
                              countryId: attributed.countryId,
                              countryName: attributed.countryName,
                              emojiFlag: attributed.emojiFlag,
                              reveal: attributed.phrase.context,
                              card: attributed.card)
    }

    /// Written from templates keyed on the leg's theme and the country, never "Situation 1".
    private static func setting(for category: LexCategory, country: Country?) -> (setting: String, moment: String) {
        let city = country?.capital ?? country?.name ?? "town"
        switch category {
        case .greetings:
            return ("A bakery in \(city), just after eight.", "The woman behind the counter looks up as you come in.")
        case .survival:
            return ("A hotel desk in \(city).", "You need something, and you need to ask for it.")
        case .numbers:
            return ("A ticket window in \(city).", "The clerk is waiting, and there is a queue behind you.")
        case .directions:
            return ("A corner in \(city), map in hand.", "Someone slows down to see if you need help.")
        case .food:
            return ("A small restaurant in \(city), late lunch.", "The waiter arrives with the menu still under his arm.")
        case .shopping:
            return ("A market stall in \(city).", "You have picked something up. The seller is watching.")
        case .time:
            return ("A station platform in \(city).", "The board has changed and you want to check.")
        case .emergency:
            return ("A pharmacy in \(city), ten minutes before closing.", "You need to be understood quickly.")
        }
    }

    private static func situationSay(scene: SituationScene,
                                     phrase: AttributedPhrase,
                                     course: Course,
                                     tier: ExerciseTier,
                                     idPrefix: String,
                                     rng: inout GameRandom) -> Exercise? {
        // Distractors are real phrases that are right in a different moment, so every wrong
        // answer still teaches something. Topped up from the lexicon when the pool is thin.
        var distractors = course.phrases
            .filter { $0.id != phrase.id && $0.phrase.native != phrase.phrase.native }
            .filter { $0.intent != phrase.intent }
            .sampled(3, using: &rng)
            .map { ChoiceOption(id: $0.id, text: $0.phrase.native,
                                secondary: tier.showsRoman && $0.phrase.showsRomanization ? $0.phrase.roman : nil,
                                isNative: true) }
        if distractors.count < 3 {
            let filler = course.lexicon.words
                .filter { $0.category == .greetings || $0.category == .survival }
                .filter { $0.native != phrase.phrase.native }
                .sampled(3 - distractors.count, using: &rng)
                .map { ChoiceOption(id: $0.id, text: $0.native,
                                    secondary: tier.showsRoman && $0.showsRoman ? $0.roman : nil,
                                    isNative: true) }
            distractors += filler
        }
        let correct = ChoiceOption(id: phrase.id,
                                   text: phrase.phrase.native,
                                   secondary: tier.showsRoman && phrase.phrase.showsRomanization ? phrase.phrase.roman : nil,
                                   isNative: true)
        guard let built = assemble(correct: correct, distractors: distractors, rng: &rng) else { return nil }
        let prompt = ChoicePrompt(instruction: scene.moment, display: "What do you say?")
        return Exercise(id: idPrefix,
                        kind: .situationSay,
                        tier: tier,
                        itemKeys: [phrase.id],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: phrase.phrase.context,
                                                        isRightToLeft: course.isRightToLeft)),
                        scene: scene)
    }

    /// Beat two is worth the same as beat one. The behaviour matters as much as the word, and
    /// the economy should say so.
    private static func situationDo(scene: SituationScene,
                                    country: Country,
                                    category: LexCategory,
                                    course: Course,
                                    tier: ExerciseTier,
                                    idPrefix: String,
                                    rng: inout GameRandom) -> Exercise? {
        let correctText: String
        if category == .shopping, !country.tipping.summary.isEmpty {
            correctText = trimmed(country.tipping.summary, 150)
        } else if !country.greeting.note.isEmpty {
            correctText = trimmed(country.greeting.note, 150)
        } else if let line = country.etiquetteChecklist.first {
            correctText = trimmed(line, 150)
        } else {
            return nil
        }

        // Wrong options are real gestures with real meanings, warnings first, so the reveal
        // teaches either way. Never invented behaviour.
        var pool = country.gestures.sorted { a, b in a.warning && !b.warning }
            .map { trimmed("\($0.gesture). \($0.meaning)", 150) }
        pool += country.etiquetteChecklist.dropFirst().map { trimmed($0, 150) }
        let distractors = pool.filter { $0 != correctText }.sampled(3, using: &rng)
            .map { ChoiceOption(id: "g:\($0.prefix(20))", text: $0) }
        guard let built = assemble(correct: ChoiceOption(id: "c:\(country.id)", text: correctText),
                                   distractors: distractors, rng: &rng) else { return nil }
        let prompt = ChoicePrompt(instruction: "And what do you do while you say it?",
                                  display: scene.setting)
        return Exercise(id: idPrefix,
                        kind: .situationDo,
                        tier: tier,
                        itemKeys: [],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: correctText)),
                        scene: scene)
    }

    // MARK: Shared helpers

    /// Four distinct options or nothing. A list with the right answer in it twice is a broken
    /// question, and the self check asserts on exactly that.
    ///
    /// `identity` decides what counts as the same option. Normalised text is right almost
    /// everywhere, because two options that read the same are one option. Spelling choice is the
    /// exception: accents are its entire subject and `normalise` folds them away, so every one of
    /// its questions collapsed to a single option and none was ever emitted.
    private static func assemble(correct: ChoiceOption,
                                 distractors: [ChoiceOption],
                                 rng: inout GameRandom,
                                 identity: (ChoiceOption) -> String = { AnswerChecker.normalise($0.text) })
        -> (options: [ChoiceOption], index: Int)? {
        var seen = Set([identity(correct)])
        var options = [correct]
        for d in distractors {
            let key = identity(d)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            options.append(d)
            if options.count == 4 { break }
        }
        guard options.count == 4 else { return nil }
        options.shuffle(using: &rng)
        guard let index = options.firstIndex(where: { $0.id == correct.id }) else { return nil }
        return (options, index)
    }

    private static func sameCategoryWords(_ word: LexWord,
                                          course: Course,
                                          rng: inout GameRandom,
                                          limit: Int) -> [LexWord] {
        var pool = course.lexicon.words.filter { $0.id != word.id && $0.category == word.category }
        if pool.count < limit {
            pool += course.lexicon.words.filter { $0.id != word.id && $0.category != word.category }
        }
        return pool.sampled(limit, using: &rng)
    }

    /// The pronunciation tip that actually mentions something in this word, or nothing.
    /// Generic praise is worse than silence.
    static func matchingTip(for word: LexWord, in course: Course) -> String? {
        // Substring matching finds "wa" inside "halfway", which is how kon-nichi-wa came to be
        // illustrated by a tip about the letter r. A syllable has to be a whole word of the tip,
        // or the start of one, so "mass" still claims "Massugu is mas" and two letter syllables
        // stop colliding with English function words.
        let syllables: [String] = word.roman.lowercased()
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
            .filter { $0.count >= 3 }
        guard !syllables.isEmpty else { return nil }
        return course.lexicon.pronunciationTips.first { tip in
            let words: [String] = tip.lowercased()
                .split(whereSeparator: { !$0.isLetter })
                .map(String.init)
            return words.contains { candidate in
                syllables.contains { candidate.hasPrefix($0) }
            }
        }
    }

    private static func rowNote(_ script: WritingScript, _ label: String?) -> String {
        guard let label else { return script.summary }
        return script.rows.first { $0.label == label }?.note.nonEmpty ?? script.summary
    }

    private static func trimmed(_ s: String, _ limit: Int) -> String {
        guard s.count > limit else { return s }
        let cut = s.prefix(limit)
        if let comma = cut.lastIndex(of: ",") { return String(cut[cut.startIndex..<comma]) }
        return String(cut) + "..."
    }
}

extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}

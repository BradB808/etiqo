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

// MARK: - Build options
//
// Five things vary per question that used to be fixed. Bundling them keeps every builder's
// signature readable and keeps the defaults identical to the old behaviour.

struct BuildOptions {
    /// The face rule. A word presented within the last few slots is asked with at most one of
    /// its three faces, so the romanisation the card just showed is not repeated in the prompt.
    var showsSecondary = true
    /// The contrast rule. The first graded touch of a newly presented word must include the
    /// other word from its card pair among the distractors: having seen both, you still have to
    /// tell them apart.
    var forcedDistractor: LexWord? = nil
    /// Closers only. Distractors come from the far end of the confusion ranking, so success
    /// stays likely without the question being trivial.
    var far = false
    /// Where the last two correct answers landed, so a run of three does not happen.
    var recentIndices: [Int] = []
    /// Option ids that were the correct answer of one of the two preceding items. Recency makes
    /// them feel wrong and the learner reads the rhythm rather than the word.
    var excludedIds: Set<String> = []

    static let standard = BuildOptions()
}

// MARK: - Factory

/// Fills a stop's slots with concrete exercises.
///
/// Two rules make 119 courses work without 119 special cases:
///
///   * Nothing is emitted whose kind is absent from `course.capabilities.kinds`.
///   * Nothing is emitted that would put two touches of the same item closer than `minGap`.
///
/// The first is checked at every build site. The second is the session planner's job, and
/// `enforceGap` is the belt to its braces for the templates that are still hand shaped.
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
        let rng = GameRandom("\(course.code)|\(stop.id)|\(tier.rawValue)|\(salt)")
        var ctx = Context(course: course, stop: stop, tier: tier, memory: memory,
                          countries: countries, foreignTips: foreignTips, now: now, rng: rng,
                          gate: course.curriculum(at: stop))

        let built: [Exercise]
        switch stop.kind {
        case .teaching:   built = teaching(&ctx)
        case .script:     built = script(&ctx)
        case .sounds:     built = sounds(&ctx)
        case .situation:  built = situation(&ctx)
        case .borders:    built = borders(&ctx)
        case .checkpoint: built = mixed(&ctx, words: legWords(ctx))
        case .departure:  built = departure(&ctx)
        case .sentences:  built = sentences(&ctx)
        case .grammar:    built = grammar(&ctx)
        }
        return enforceGap(dropCircular(built))
    }

    /// An exercise whose prompt already contains its own answer teaches nothing. "What does *no*
    /// mean?" with the answer "no" is the shape, and it is not hypothetical: every one of the 50
    /// English lexicon words has `native` identical to `english`, and Jamaican Patois has 26.
    ///
    /// Filtered here, at the one boundary every exercise passes through, rather than in each of the
    /// twenty-odd builders, so a builder added later cannot reintroduce it.
    static func dropCircular(_ exercises: [Exercise]) -> [Exercise] {
        exercises.filter { !$0.isCircular }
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
        /// The curriculum gate for this stop, computed once. Every builder that draws from a pool
        /// takes it, which is what makes the rule checkable at one place per pool rather than at
        /// every call site.
        let gate: Curriculum
        var counter = 0

        /// Slot index of the last graded touch of each item key, so nothing is asked twice
        /// inside the gap and the closers know what they may not close on.
        var lastTouch: [String: Int] = [:]
        /// The demand each key was last asked at. A sentence item grades the word inside it as
        /// well as the string, so the planner alone cannot see the whole ladder for that word.
        var lastDemand: [String: Demand] = [:]
        /// Which kinds each target has already been asked with this session. A closer is the
        /// same word, a different question.
        var usedKinds: [String: Set<ExerciseKind>] = [:]
        /// How often each kind has been used anywhere in this stop. Preference lists are stable
        /// per demand level, so without this a course whose first preference always builds asks
        /// four transliteration reads in a row and the stop reads as one exercise repeated.
        var kindCounts: [ExerciseKind: Int] = [:]
        /// Slot index at which each word's card was shown, for the face rule.
        var presentedAt: [String: Int] = [:]
        /// The other word from the same card pair, for the contrast rule.
        var pairPartner: [String: String] = [:]
        /// Where the last correct answers landed, and what they were.
        var recentIndices: [Int] = []
        var recentCorrectIds: [String] = []
        /// How many items have been emitted, graded or not. Present cards count as slots for gap
        /// purposes, which is the whole point of the fix.
        var emitted = 0

        mutating func id(_ kind: ExerciseKind) -> String {
            counter += 1
            return "\(stop.id)#\(counter).\(kind.rawValue)"
        }

        func supports(_ kind: ExerciseKind) -> Bool { course.capabilities.supports(kind) }
        func mastery(_ key: String) -> Double { memory[key]?.mastery(at: now) ?? 0 }
        func mastery(of word: LexWord) -> Double { mastery(ItemKey.word(word)) }

        // MARK: The curriculum gate
        //
        // Nothing may be asked about before this course has taught it. `Course.curriculum(at:)`
        // holds the ledger; these are the pools drawn from it. Before they existed, a learner four
        // words into Japanese was asked which particle was missing from a sentence, with three
        // decoys pulled from the other forty-six words they had never seen.

        var strings: [UsableString] { course.taughtStrings(curriculum: gate) }
        var pack: GrammarPack? { course.capabilities.pack }

        /// Every word met so far, in lexicon order. The distractor pool for every word question.
        var taughtWords: [LexWord] { course.lexicon.words.filter { gate.teaches(word: $0) } }

        /// The face rule window. Six slots is long enough to cover the pair block plus the two
        /// first touches, and short enough that a word met again later still shows its faces.
        func wasJustPresented(_ key: String) -> Bool {
            guard let at = presentedAt[key] else { return false }
            return emitted - at <= 6
        }

        func canPlace(_ keys: [String]) -> Bool {
            keys.allSatisfy { key in
                guard let last = lastTouch[key] else { return true }
                return emitted - last >= SessionPlanner.minGap
            }
        }

        /// Would this exercise be a step down for anything it grades? Set items are exempt: a
        /// match up holds the gap ledger for five keys but is not a rung on any of their ladders.
        func canEscalate(_ keys: [String], to demand: Demand, kind: ExerciseKind) -> Bool {
            guard !kind.isSetItem else { return true }
            return keys.allSatisfy { key in
                guard let last = lastDemand[key] else { return true }
                return demand > last
            }
        }

        mutating func note(_ ex: Exercise) {
            emitted += 1
            guard ex.isGraded else { return }
            for key in ex.itemKeys { lastTouch[key] = emitted - 1 }
            if !ex.kind.isSetItem {
                for key in ex.itemKeys {
                    lastDemand[key] = max(lastDemand[key] ?? ex.kind.demand, ex.kind.demand)
                }
            }
            usedKinds[targetKey(of: ex), default: []].insert(ex.kind)
            kindCounts[ex.kind, default: 0] += 1
            if let choice = ex.choice {
                recentIndices.append(choice.correctIndex)
                recentCorrectIds.append(choice.correct.id)
                if recentIndices.count > 3 { recentIndices.removeFirst() }
                if recentCorrectIds.count > 2 { recentCorrectIds.removeFirst() }
            }
        }

        func targetKey(of ex: Exercise) -> String { ex.itemKeys.first ?? ex.kind.rawValue }

        /// A phrase belonging to this leg, for the checkpoint's one situational slot.
        func legPhraseId() -> String? {
            let ids = course.legs.first { $0.id == stop.legId }?.stops.flatMap(\.phraseIds) ?? []
            return ids.first ?? course.phrases.first?.id
        }

        func options(far: Bool = false) -> BuildOptions {
            BuildOptions(showsSecondary: true,
                         forcedDistractor: nil,
                         far: far,
                         recentIndices: recentIndices,
                         excludedIds: Set(recentCorrectIds))
        }
    }

    // MARK: The planner bridge

    /// Which kinds may fill a slot at a given demand, in preference order. The planner asks;
    /// only the factory knows what this course can build.
    private static func preferences(_ target: PlanTarget,
                                    _ demand: Demand,
                                    _ ctx: Context) -> [ExerciseKind] {
        let caps = ctx.course.capabilities
        switch target {
        case .word(let id):
            let word = ctx.course.word(id)
            let isNumber = word?.category == .numbers
            switch demand {
            case .d1: return isNumber ? [.numeralRecall, .wordToMeaning] : [.wordToMeaning]
            case .d2: return isNumber
                ? [.numeralDrill, .meaningToWord, .transliterationRead]
                : [.transliterationRead, .meaningToWord]
            case .d3:
                var out: [ExerciseKind] = []
                if caps.strings.contains(where: { $0.wordId == id }) { out.append(.sentenceBuild) }
                if ctx.tier != .learned { out.append(.typedRecall) }
                out.append(.tileWord)
                return out
            default: return []
            }
        case .character:
            switch demand {
            case .d1: return [.glyphRecognition, .spotTheCharacter]
            case .d2: return [.glyphRecall]
            default:  return []
            }
        case .string:
            switch demand {
            case .d2: return [.clozeToken]
            case .d3: return [.orderFix, .sentenceBuild]
            default:  return []
            }
        case .grammarPoint:
            switch demand {
            case .d1: return [.noteRecall]
            case .d3: return [.formChoice, .orderFix]
            case .d4: return [.patternSwap, .registerChoice]
            default:  return []
            }
        case .phrase:
            return demand == .d4 ? [.situationSay] : []
        case .tip:
            return demand == .d1 ? [.tipRecall] : []
        case .note:
            switch demand {
            case .d1: return [.noteRecall]
            case .d4: return [.registerChoice, .noteRecall]
            default:  return []
            }
        case .set(let members):
            // Everything in a set is a word or a character; the demand says which set kind.
            let allWords = members.allSatisfy { $0.wordId != nil }
            if demand == .d2 && allWords { return [.oddOneOut] }
            return [.matchPairs]
        }
    }

    /// Walks a plan, turning each item into a concrete exercise. A slot the data cannot fill is
    /// dropped rather than downgraded, because a slot filled with an easier question is exactly
    /// the leak this rewrite exists to close.
    private static func realise(_ plan: SessionPlan, _ ctx: inout Context) -> [Exercise] {
        var out: [Exercise] = []
        for item in plan.items {
            switch item {
            case .present(let target):
                if let ex = presentCard(target, &ctx) {
                    out.append(ex)
                    for key in target.itemKeys { ctx.presentedAt[key] = ctx.emitted }
                    ctx.note(ex)
                }
            case .graded(let slot):
                guard ctx.canPlace(slot.target.itemKeys) else { continue }
                if let ex = build(slot, &ctx) {
                    // R2, checked against what the exercise actually grades rather than against
                    // what the slot declared. A sentence build grades the word inside the string
                    // too, and that word may already have been asked harder.
                    guard ctx.canEscalate(ex.itemKeys, to: ex.kind.demand, kind: ex.kind) else { continue }
                    out.append(ex)
                    ctx.note(ex)
                }
            }
        }
        return out
    }

    private static func presentCard(_ target: PlanTarget, _ ctx: inout Context) -> Exercise? {
        switch target {
        case .word(let id):
            guard let word = ctx.course.word(id) else { return nil }
            return present(word: word, course: ctx.course)
        case .string(let id):
            guard let s = ctx.course.capabilities.string(id) else { return nil }
            return stringCard(s, ctx: &ctx)
        case .grammarPoint(let id):
            guard let point = ctx.pack?.point(id) else { return nil }
            return pointCard(point, ctx: &ctx)
        case .note:
            return noteCard(ctx: &ctx)
        default:
            return nil
        }
    }

    private static func build(_ slot: PlanSlot, _ ctx: inout Context) -> Exercise? {
        let used = ctx.usedKinds[slot.target.itemKeys.first ?? slot.target.id] ?? []
        // Two orderings, in this priority: a kind this target has already carried goes last, and
        // within that, the kind this stop has leaned on least goes first. Both stay inside the
        // demand level, so nothing here ever makes a slot easier than the planner asked for.
        let counts = ctx.kindCounts
        let ordered = slot.prefs.enumerated().sorted { a, b in
            let ua = used.contains(a.element), ub = used.contains(b.element)
            if ua != ub { return !ua }
            let ca = counts[a.element] ?? 0, cb = counts[b.element] ?? 0
            if ca != cb { return ca < cb }
            return a.offset < b.offset
        }.map(\.element)
        for kind in ordered {
            guard ctx.supports(kind) else { continue }
            if let made = make(kind: kind, target: slot.target, isCloser: slot.isCloser, &ctx) {
                return made
            }
        }
        return nil
    }

    /// The single build site. Everything the planner emits comes through here, which is what
    /// makes the capability rule checkable in one place.
    private static func make(kind: ExerciseKind,
                             target: PlanTarget,
                             isCloser: Bool,
                             _ ctx: inout Context) -> Exercise? {
        var opts = ctx.options(far: isCloser)
        let id = ctx.id(kind)

        switch (kind, target) {
        case (.wordToMeaning, .word(let wid)), (.meaningToWord, .word(let wid)),
             (.transliterationRead, .word(let wid)), (.tileWord, .word(let wid)),
             (.typedRecall, .word(let wid)), (.numeralDrill, .word(let wid)),
             (.numeralRecall, .word(let wid)), (.sentenceBuild, .word(let wid)):
            guard let word = ctx.course.word(wid) else { return nil }
            let key = ItemKey.word(word)
            opts.showsSecondary = !ctx.wasJustPresented(key)
            if let partnerId = ctx.pairPartner[wid], ctx.wasJustPresented(key) {
                opts.forcedDistractor = ctx.course.word(partnerId)
            }
            switch kind {
            case .wordToMeaning:
                return wordToMeaning(word: word, course: ctx.course, tier: ctx.tier,
                                     idPrefix: id, rng: &ctx.rng, gate: ctx.gate, options: opts)
            case .meaningToWord:
                return meaningToWord(word: word, course: ctx.course, tier: ctx.tier,
                                     idPrefix: id, rng: &ctx.rng, gate: ctx.gate, options: opts)
            case .transliterationRead:
                return transliteration(word: word, course: ctx.course, tier: ctx.tier,
                                       idPrefix: id, rng: &ctx.rng, gate: ctx.gate)
            case .tileWord:
                return tiles(word: word, course: ctx.course, tier: ctx.tier,
                             idPrefix: id, rng: &ctx.rng, gate: ctx.gate)
            case .typedRecall:
                // Typing is a Polished tier tool, never a first meeting.
                guard ctx.tier != .learned else { return nil }
                return typed(word: word, course: ctx.course, tier: ctx.tier,
                             idPrefix: id, rng: &ctx.rng, gate: ctx.gate)
            case .numeralDrill, .numeralRecall:
                return numeral(word: word, course: ctx.course, tier: ctx.tier,
                               reverse: kind == .numeralRecall, idPrefix: id,
                               rng: &ctx.rng, gate: ctx.gate, options: opts)
            case .sentenceBuild:
                guard let s = ctx.strings.first(where: { $0.wordId == wid }) else { return nil }
                return sentenceBuild(s, course: ctx.course, tier: ctx.tier, idPrefix: id,
                                     rng: &ctx.rng, gate: ctx.gate)
            default:
                return nil
            }

        case (.glyphRecognition, .character(let scriptId, let char)),
             (.glyphRecall, .character(let scriptId, let char)),
             (.spotTheCharacter, .character(let scriptId, let char)):
            guard let script = ctx.course.script(scriptId),
                  let sc = script.rows.flatMap(\.chars).first(where: { $0.c == char }) else { return nil }
            if kind == .spotTheCharacter {
                return spotTheCharacter(chars: [sc], script: script, course: ctx.course,
                                        tier: ctx.tier, idPrefix: id, rng: &ctx.rng, gate: ctx.gate)
            }
            return glyph(char: sc, script: script, course: ctx.course,
                         reverse: kind == .glyphRecall, tier: ctx.tier,
                         idPrefix: id, rng: &ctx.rng, gate: ctx.gate, options: opts)

        case (.sentenceBuild, .string(let sid)):
            guard let s = ctx.course.capabilities.string(sid) else { return nil }
            return sentenceBuild(s, course: ctx.course, tier: ctx.tier, idPrefix: id,
                                 rng: &ctx.rng, gate: ctx.gate)

        case (.clozeToken, .string(let sid)):
            guard let s = ctx.course.capabilities.string(sid) else { return nil }
            return clozeToken(s, course: ctx.course, tier: ctx.tier, idPrefix: id,
                              rng: &ctx.rng, gate: ctx.gate, options: opts)

        case (.orderFix, .string(let sid)):
            guard let s = ctx.course.capabilities.string(sid) else { return nil }
            return orderFix(s, pointId: nil, course: ctx.course, tier: ctx.tier,
                            idPrefix: id, rng: &ctx.rng, gate: ctx.gate, options: opts)

        case (.noteRecall, .grammarPoint(let pid)):
            guard let point = ctx.pack?.point(pid) else { return nil }
            return pointRecall(point, course: ctx.course, tier: ctx.tier, idPrefix: id,
                               rng: &ctx.rng, gate: ctx.gate, options: opts)

        case (.formChoice, .grammarPoint(let pid)):
            return formChoice(pointId: pid, course: ctx.course, tier: ctx.tier, idPrefix: id,
                              rng: &ctx.rng, gate: ctx.gate, options: opts)

        case (.orderFix, .grammarPoint(let pid)):
            guard let pack = ctx.pack,
                  let sid = pack.orderFixed.sampled(1, using: &ctx.rng).first,
                  let s = ctx.course.capabilities.string(sid) else { return nil }
            return orderFix(s, pointId: pid, course: ctx.course, tier: ctx.tier,
                            idPrefix: id, rng: &ctx.rng, gate: ctx.gate, options: opts)

        case (.patternSwap, .grammarPoint(let pid)):
            return patternSwap(pointId: pid, course: ctx.course, tier: ctx.tier, idPrefix: id,
                               rng: &ctx.rng, gate: ctx.gate)

        case (.registerChoice, .grammarPoint), (.registerChoice, .phrase), (.registerChoice, .note):
            return registerChoice(course: ctx.course, tier: ctx.tier, countries: ctx.countries,
                                  idPrefix: id, rng: &ctx.rng, gate: ctx.gate, options: opts)

        case (.noteRecall, .note):
            return noteRecall(course: ctx.course, tier: ctx.tier, idPrefix: id,
                              rng: &ctx.rng, options: opts)

        case (.tipRecall, .tip(let index)):
            return tipRecall(index: index, course: ctx.course, tier: ctx.tier,
                             foreign: ctx.foreignTips, idPrefix: id, rng: &ctx.rng)

        case (.matchPairs, .set(let members)):
            let words = members.compactMap { $0.wordId }.compactMap { ctx.course.word($0) }
            if !words.isEmpty {
                return matchPairs(words: words, course: ctx.course, tier: ctx.tier,
                                  idPrefix: id, rng: &ctx.rng, gate: ctx.gate)
            }
            // A character match up. The planner declares every character it carries, which is
            // what keeps it clear of the glyph drills over those same characters.
            var scriptId: String? = nil
            var chars: [ScriptChar] = []
            for member in members {
                guard case .character(let sid, let c) = member else { continue }
                scriptId = sid
                if let script = ctx.course.script(sid),
                   let sc = script.rows.flatMap(\.chars).first(where: { $0.c == c }) {
                    chars.append(sc)
                }
            }
            guard let sid = scriptId, let script = ctx.course.script(sid), chars.count >= 3 else { return nil }
            return matchChars(chars: chars, script: script, course: ctx.course, tier: ctx.tier,
                              idPrefix: id, rng: &ctx.rng, gate: ctx.gate)

        case (.oddOneOut, .set(let members)):
            let words = members.compactMap { $0.wordId }.compactMap { ctx.course.word($0) }
            guard words.count == 4, let category = ctx.stop.categories.first else { return nil }
            return oddOneOut(words: Array(words.prefix(3)), odd: words[3], category: category,
                             course: ctx.course, tier: ctx.tier, idPrefix: id, rng: &ctx.rng,
                             gate: ctx.gate)

        case (.situationSay, .phrase(let pid)):
            guard let attributed = ctx.course.phrase(pid) else { return nil }
            let category = ctx.stop.categories.first ?? .greetings
            let scene = makeScene(attributed, country: ctx.countries[attributed.countryId], category: category)
            return situationSay(scene: scene, phrase: attributed, course: ctx.course,
                                tier: ctx.tier, idPrefix: id, rng: &ctx.rng, gate: ctx.gate,
                                options: opts)

        default:
            return nil
        }
    }

    // MARK: Stop templates
    //
    // Each one is now a declaration of intent rather than a fill loop. It says which items get
    // how many touches; the planner decides the order and the demands.

    private static func teaching(_ ctx: inout Context) -> [Exercise] {
        let newWords = ctx.course.words(ctx.stop.newWordIds)
        guard !newWords.isEmpty else { return mixed(&ctx, words: ctx.course.words(ctx.stop.reviewWordIds)) }
        let known = ctx.course.words(ctx.stop.reviewWordIds)
        let closerCount = 2
        let body = max(2, ctx.stop.slotCount - closerCount)

        // Card pairs, recorded before anything is built so the contrast rule can reach them.
        for i in stride(from: 0, to: newWords.count - 1, by: 2) {
            ctx.pairPartner[newWords[i].id] = newWords[i + 1].id
            ctx.pairPartner[newWords[i + 1].id] = newWords[i].id
        }

        var bill: [DemandBillEntry] = newWords.map {
            DemandBillEntry(target: .word($0.id),
                            touches: 2,
                            mastery: ctx.mastery(of: $0),
                            ceiling: ceiling(for: $0, ctx))
        }

        // One new word and up to four known ones, not all four new ones.
        //
        // A match up over every new word gives each of them three touches in a twelve slot stop,
        // and at a gap of four there is provably no legal ordering for that: the arithmetic wants
        // (3-1)*4+1 = 9 slots for one word alone and four words all want it at once. The planner
        // would drop the match up every time, so the honest version is a match up that reaches
        // back into what the learner already knows and picks up one new word on the way.
        let matchWords = Array(newWords.prefix(1)) + known.suffix(4)
        if ctx.supports(.matchPairs), matchWords.count >= 3 {
            bill.append(DemandBillEntry(target: .set(matchWords.map { .word($0.id) }), fixedDemand: .d1))
        }
        // Cloze where the leg has a usable string, odd one out where it does not.
        if let s = legString(ctx), ctx.supports(.clozeToken) {
            bill.append(DemandBillEntry(target: .string(s.id),
                                        mastery: ctx.mastery(s.itemKey),
                                        ceiling: .d2,
                                        fixedDemand: .d2))
        } else if let odd = oddSet(ctx, home: newWords) {
            bill.append(DemandBillEntry(target: odd, fixedDemand: .d2))
        }

        let plan = SessionPlanner.plan(bill: bill,
                                       slotCount: body,
                                       filler: wordFiller(ctx, pool: known.suffix(8).map { $0 }),
                                       presents: newWords.map { .word($0.id) }) {
            preferences($0, $1, ctx)
        }
        var out = realise(plan, &ctx)
        out += closers(&ctx, count: ctx.stop.slotCount - out.filter(\.isGraded).count,
                       pool: newWords + known)
        return out
    }

    /// Review words the planner may drop into a slot the bill cannot legally fill. Ordered
    /// weakest first, so a filled slot is still a slot spent where it is worth spending.
    private static func wordFiller(_ ctx: Context, pool: [LexWord]) -> [DemandBillEntry] {
        pool.sorted { ctx.mastery(of: $0) < ctx.mastery(of: $1) }
            .prefix(8)
            .map { DemandBillEntry(target: .word($0.id),
                                   touches: 1,
                                   mastery: ctx.mastery(of: $0),
                                   ceiling: ceiling(for: $0, ctx)) }
    }

    private static func script(_ ctx: inout Context) -> [Exercise] {
        guard let scriptId = ctx.stop.scriptId, let script = ctx.course.script(scriptId) else {
            return mixed(&ctx, words: ctx.course.words(ctx.stop.reviewWordIds))
        }
        let chars = ctx.stop.characters
        var out: [Exercise] = []
        let row = Exercise(id: ctx.id(.scriptRow),
                           kind: .scriptRow,
                           tier: ctx.tier,
                           itemKeys: [],
                           content: .scriptRow(ScriptRowCard(scriptId: script.id,
                                                             scriptName: script.name,
                                                             label: ctx.stop.rowLabel ?? "",
                                                             note: rowNote(script, ctx.stop.rowLabel),
                                                             chars: chars,
                                                             learnFirst: ctx.stop.isFirstScriptStop ? script.learnFirst : nil,
                                                             isRightToLeft: script.isRightToLeft)))
        out.append(row)
        ctx.note(row)

        // The first two script stops sit before any word has been taught, so there is nothing the
        // player already knows to close on.
        let reviewPool = ctx.course.words(ctx.stop.reviewWordIds)
        let closerCount = reviewPool.isEmpty ? 0 : 2
        let body = max(2, ctx.stop.slotCount - closerCount)

        var bill: [DemandBillEntry] = chars.enumerated().map { i, char in
            // Half the row is met both ways. The match up already covers reading, so a second
            // touch is only worth a slot on the characters the row leads with.
            DemandBillEntry(target: .character(scriptId: script.id, char: char.c),
                            touches: i < 3 ? 2 : 1,
                            mastery: ctx.mastery(ItemKey.character(script: script.id, char: char.c)),
                            ceiling: .d2)
        }
        // A match up over characters the row has just drilled is exactly the leak this rewrite
        // closes, so it declares every character it carries and the planner keeps it clear of them.
        if chars.count >= 3, ctx.supports(.matchPairs) {
            var seen = Set<String>()
            let distinct = chars.filter { seen.insert($0.r.lowercased()).inserted }
            let picked = Array(distinct.prefix(5))
            if picked.count >= 3 {
                bill.append(DemandBillEntry(target: .set(picked.map { .character(scriptId: script.id, char: $0.c) }),
                                            fixedDemand: .d1))
            }
        }

        let plan = SessionPlanner.plan(bill: bill,
                                       slotCount: body,
                                       filler: characterFiller(ctx)) { preferences($0, $1, ctx) }
        out += realise(plan, &ctx)
        out += closers(&ctx, count: ctx.stop.slotCount - out.filter(\.isGraded).count, pool: reviewPool)
        return out
    }

    /// Characters this course has already taught, for the slots a script stop's own row cannot
    /// legally fill.
    ///
    /// A row of three has six touches to declare and eight slots to fill, and the gap rule can
    /// only place a handful of them, so the tail of the stop used to come from `closers` over the
    /// words behind it. With the alphabet in front of the vocabulary there are no words behind it,
    /// and the last rows of Arabic and Chinese were shipping as a row card and a single match up.
    ///
    /// The honest filler for an alphabet stop is the rest of the alphabet, which is also what the
    /// stop is for: row six of Arabic is the right moment to be asked about row two again.
    /// Weakest first, and drawn from `gate` rather than from the script table, so nothing here can
    /// reach a character the route has not taught.
    private static func characterFiller(_ ctx: Context) -> [DemandBillEntry] {
        let own = Set(ctx.stop.characters.map(\.c))
        var out: [DemandBillEntry] = []
        for script in ctx.course.scripts {
            for char in script.rows.flatMap(\.chars)
            where !own.contains(char.c) && ctx.gate.teaches(char: char) {
                out.append(DemandBillEntry(target: .character(scriptId: script.id, char: char.c),
                                           touches: 1,
                                           mastery: ctx.mastery(ItemKey.character(script: script.id,
                                                                                  char: char.c)),
                                           ceiling: .d2))
            }
        }
        return out.sorted { $0.mastery < $1.mastery }
    }

    /// The sounds prologue keeps its shape: its items carry no word keys, so there is nothing for
    /// the gap rule to protect, and the letters are the content rather than a drill over it.
    private static func sounds(_ ctx: inout Context) -> [Exercise] {
        var out: [Exercise] = []
        var graded = 0
        let target = ctx.stop.slotCount
        let variant = ctx.course.latinVariant

        if !ctx.stop.characters.isEmpty, let variant {
            for char in ctx.stop.characters {
                let card = Exercise(id: ctx.id(.present),
                                    kind: .present,
                                    tier: ctx.tier,
                                    itemKeys: [],
                                    content: .present(PresentCard(native: char.c,
                                                                  roman: nil,
                                                                  english: char.r,
                                                                  categoryTitle: variant.name,
                                                                  symbol: "waveform",
                                                                  note: nil)))
                out.append(card)
                ctx.note(card)
            }
            for char in ctx.stop.characters where graded < target {
                if let ex = letterSound(char: char, variant: variant, course: ctx.course,
                                        tier: ctx.tier, idPrefix: ctx.id(.letterSound),
                                        rng: &ctx.rng, gate: ctx.gate, options: ctx.options()) {
                    out.append(ex)
                    ctx.note(ex)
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
                                               rng: &ctx.rng, gate: ctx.gate) {
                        out.append(ex)
                        ctx.note(ex)
                        graded += 1
                    }
                }
            }
        }

        // The pronunciation tips, either as the whole stop or as the top up.
        //
        // A letter only gets a question when three of its siblings reduce to different sounds,
        // which is the right rule and a strict one: Danish and Dutch have four special letters
        // each and not one of them clears it, so their sounds stop was shipping as three cards
        // and no questions at all. Every one of the 119 lexicons carries pronunciation tips, so
        // there is always something honest to ask instead of nothing.
        if graded < target, ctx.supports(.tipRecall) {
            // Only the tips this stop will actually ask about: a card for a question that never
            // comes is a card the learner has no reason to read.
            let tips = Array(ctx.course.lexicon.pronunciationTips.prefix(target - graded))
            for tip in tips {
                let card = Exercise(id: ctx.id(.present),
                                    kind: .present,
                                    tier: ctx.tier,
                                    itemKeys: [],
                                    // Empty `native` means the card has no headword, just the line.
                                    content: .present(PresentCard(native: "",
                                                                  roman: nil,
                                                                  english: tip,
                                                                  categoryTitle: "How it sounds",
                                                                  symbol: "waveform",
                                                                  note: nil)))
                out.append(card)
                ctx.note(card)
            }
            for i in tips.indices where graded < target {
                if let ex = tipRecall(index: i, course: ctx.course, tier: ctx.tier,
                                      foreign: ctx.foreignTips, idPrefix: ctx.id(.tipRecall),
                                      rng: &ctx.rng) {
                    out.append(ex)
                    ctx.note(ex)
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

        // The gesture is a property of the country, not of the phrase, so one country's "and what
        // do you do while you say it" has exactly one answer. Asking it once per phrase put the
        // identical question with the identical answer in slots 1, 3 and 5 of the same stop,
        // which is the owner's complaint in its purest form.
        var askedGesture = Set<String>()

        for id in ctx.stop.phraseIds {
            guard let attributed = ctx.course.phrase(id) else { continue }
            let country = ctx.countries[attributed.countryId]
            let scene = makeScene(attributed, country: country, category: category)

            if let say = situationSay(scene: scene, phrase: attributed, course: ctx.course,
                                      tier: ctx.tier, idPrefix: ctx.id(.situationSay),
                                      rng: &ctx.rng, gate: ctx.gate, options: ctx.options()) {
                out.append(say)
                ctx.note(say)
                graded += 1
            }
            if let country, !askedGesture.contains(country.id),
               let act = situationDo(scene: scene, country: country, category: category,
                                     course: ctx.course, tier: ctx.tier,
                                     idPrefix: ctx.id(.situationDo), rng: &ctx.rng) {
                askedGesture.insert(country.id)
                out.append(act)
                ctx.note(act)
                graded += 1
            }
        }

        // Who are you talking to. Only where a shipped context line names a register, which is
        // 74 of the 119 languages, and the reveal quotes that line verbatim.
        if graded < target - 2, ctx.supports(.registerChoice),
           let ex = registerChoice(course: ctx.course, tier: ctx.tier, countries: ctx.countries,
                                   idPrefix: ctx.id(.registerChoice), rng: &ctx.rng,
                                   gate: ctx.gate, options: ctx.options()) {
            out.append(ex)
            ctx.note(ex)
            graded += 1
        }

        // Word order assembly over a whole phrase. Only some courses can support it, so it is a
        // bonus that lives here rather than a teaching kind, and it never takes a closing slot.
        if graded < target - 2, ctx.supports(.tilePhrase) {
            let candidates = ctx.stop.phraseIds.compactMap { ctx.course.phrase($0) }
                .filter { $0.phrase.native.split(separator: " ").count >= 3 }
            if let phrase = candidates.sampled(1, using: &ctx.rng).first,
               let ex = phraseTiles(phrase: phrase, course: ctx.course, tier: ctx.tier,
                                    idPrefix: ctx.id(.tilePhrase), rng: &ctx.rng, gate: ctx.gate) {
                out.append(ex)
                ctx.note(ex)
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
            guard let built = assemble(correct: correct, distractors: distractors,
                                       rng: &ctx.rng, options: ctx.options()) else { continue }
            let prompt = ChoicePrompt(instruction: "You know the words. Now, where are you?",
                                      display: "How does hello land in \(country.name)?",
                                      displaySecondary: country.emojiFlag)
            let ex = Exercise(id: ctx.id(.borders),
                              kind: .borders,
                              tier: ctx.tier,
                              itemKeys: [],
                              content: .choice(ChoiceExercise(prompt: prompt,
                                                              options: built.options,
                                                              correctIndex: built.index,
                                                              teachingLine: country.greeting.note,
                                                              isRightToLeft: false)))
            out.append(ex)
            ctx.note(ex)
            graded += 1
        }

        out += closers(&ctx, count: target - graded, pool: ctx.course.words(ctx.stop.reviewWordIds))
        return out
    }

    /// Checkpoint shape: spread over the leg, no new material, and every target enters at the
    /// level its own mastery earns. A checkpoint on a leg you know cold is genuinely a harder
    /// session than the same checkpoint on a leg you crammed.
    private static func mixed(_ ctx: inout Context, words: [LexWord]) -> [Exercise] {
        guard !words.isEmpty else { return [] }
        // Two reserved closers out of twelve is a tail. Two out of six is a third of the stop,
        // and on the three word emergency leg it left the planner two slots to work in.
        let closerCount = ctx.stop.slotCount >= 9 ? 2 : 1
        let body = max(2, ctx.stop.slotCount - closerCount)

        var ordered = words.shuffled(using: &ctx.rng)
        ordered.sort { ctx.mastery(of: $0) < ctx.mastery(of: $1) }

        // A leg of ten number words fills a checkpoint at one touch each. A leg of three
        // emergency words does not, and asking those three once is a shorter checkpoint rather
        // than a deeper one. Small legs are tested twice over instead.
        let perWord = ordered.count >= 6 ? 1 : 2
        var bill: [DemandBillEntry] = ordered.prefix(6).map {
            DemandBillEntry(target: .word($0.id),
                            touches: perWord,
                            mastery: ctx.mastery(of: $0),
                            ceiling: ceiling(for: $0, ctx))
        }
        let matchWords = Array(ordered.prefix(5))
        if ctx.supports(.matchPairs), matchWords.count >= 3 {
            bill.append(DemandBillEntry(target: .set(matchWords.map { .word($0.id) }), fixedDemand: .d1))
        }
        if let odd = oddSet(ctx, home: ordered) {
            bill.append(DemandBillEntry(target: odd, fixedDemand: .d2))
        }
        // The checkpoint stops being a vocabulary quiz from leg two onward, which is where the
        // "courses feel small" gain is actually felt.
        if let s = legString(ctx), ctx.supports(.sentenceBuild) || ctx.supports(.clozeToken) {
            bill.append(DemandBillEntry(target: .string(s.id),
                                        mastery: ctx.mastery(s.itemKey),
                                        ceiling: .d3,
                                        explicitDemands: [.d3]))
        }
        if ctx.supports(.situationSay), let pid = ctx.legPhraseId() {
            bill.append(DemandBillEntry(target: .phrase(pid),
                                        mastery: ctx.mastery(pid),
                                        ceiling: .d4,
                                        explicitDemands: [.d4]))
        }

        let plan = SessionPlanner.plan(bill: bill,
                                       slotCount: body,
                                       filler: wordFiller(ctx, pool: Array(ordered.dropFirst(6)))) {
            preferences($0, $1, ctx)
        }
        var out = realise(plan, &ctx)
        out += closers(&ctx, count: ctx.stop.slotCount - out.filter(\.isGraded).count, pool: ordered)
        return out
    }

    /// Two targets per leg at their floor, weighted to the lowest mastery, plus sentence work,
    /// and five closers. You finish your course by getting everything right.
    private static func departure(_ ctx: inout Context) -> [Exercise] {
        let closerCount = 5
        let body = max(2, ctx.stop.slotCount - closerCount)
        var bill: [DemandBillEntry] = []

        for leg in ctx.course.legs where !leg.isPrologue {
            let words = ctx.course.words(leg.wordIds)
                .sorted { ctx.mastery(of: $0) < ctx.mastery(of: $1) }
            for word in words.prefix(2) {
                bill.append(DemandBillEntry(target: .word(word.id),
                                            touches: 1,
                                            mastery: ctx.mastery(of: word),
                                            ceiling: ceiling(for: word, ctx)))
            }
        }
        for s in ctx.strings.prefix(2) where ctx.supports(.sentenceBuild) {
            bill.append(DemandBillEntry(target: .string(s.id),
                                        mastery: ctx.mastery(s.itemKey),
                                        ceiling: .d3,
                                        explicitDemands: [.d3]))
        }

        let plan = SessionPlanner.plan(bill: bill,
                                       slotCount: body,
                                       filler: wordFiller(ctx, pool: ctx.taughtWords)) {
            preferences($0, $1, ctx)
        }
        var out = realise(plan, &ctx)
        let strongest = ctx.taughtWords.sorted { ctx.mastery(of: $0) > ctx.mastery(of: $1) }
        out += closers(&ctx, count: ctx.stop.slotCount - out.filter(\.isGraded).count, pool: strongest)
        return out
    }

    /// Putting it together. Three shipped strings, each met as a card, filled in, then built.
    ///
    /// The spec asks for build at D3 then cloze at D2, which would make the second touch easier
    /// than the first and break R2. The ladder runs the other way here and the card carries the
    /// teaching, which is the only ordering that satisfies both rules.
    private static func sentences(_ ctx: inout Context) -> [Exercise] {
        let picked = ctx.stop.stringIds.compactMap { ctx.course.capabilities.string($0) }
        guard !picked.isEmpty else { return mixed(&ctx, words: legWords(ctx)) }
        let closerCount = 2
        let body = max(2, ctx.stop.slotCount - closerCount)

        var bill: [DemandBillEntry] = picked.map { s in
            // Taking a token out of a two token string leaves nothing to read around, so those
            // strings are built and not filled in. Declaring the D2 anyway would plan a slot the
            // factory then refuses, and the stop would silently lose the slot rather than spend
            // it on another sentence.
            let canCloze = s.tokens.count >= 3 && ctx.supports(.clozeToken)
            return DemandBillEntry(target: .string(s.id),
                                   mastery: ctx.mastery(s.itemKey),
                                   ceiling: .d3,
                                   explicitDemands: canCloze ? [.d2, .d3] : [.d3])
        }
        if ctx.supports(.registerChoice) {
            bill.append(DemandBillEntry(target: .note, ceiling: .d4, explicitDemands: [.d4]))
        } else {
            bill.append(DemandBillEntry(target: .note, ceiling: .d1, explicitDemands: [.d1]))
        }

        var presents: [PlanTarget] = picked.map { .string($0.id) }
        presents.append(.note)

        // Strings the stop is not teaching, plus leg vocabulary. A stop of three sentences at
        // two touches each wants slots 0, 1, 2, 6, 7, 8 and has nothing legal in between.
        var filler: [DemandBillEntry] = ctx.strings
            .filter { s in !picked.contains { $0.id == s.id } }
            .prefix(4)
            .map { DemandBillEntry(target: .string($0.id),
                                   mastery: ctx.mastery($0.itemKey),
                                   ceiling: .d3,
                                   explicitDemands: [.d3]) }
        filler += wordFiller(ctx, pool: legWords(ctx))

        let plan = SessionPlanner.plan(bill: bill, slotCount: body, filler: filler, presents: presents) {
            preferences($0, $1, ctx)
        }
        var out = realise(plan, &ctx)
        out += closers(&ctx, count: ctx.stop.slotCount - out.filter(\.isGraded).count,
                       pool: ctx.course.words(ctx.stop.reviewWordIds))
        return out
    }

    /// How it works. Pack courses only, and every line on screen is quoted from the pack.
    private static func grammar(_ ctx: inout Context) -> [Exercise] {
        guard let pack = ctx.pack else { return sentences(&ctx) }
        let points = ctx.stop.pointIds.compactMap { pack.point($0) }
        guard !points.isEmpty else { return sentences(&ctx) }
        let closerCount = 2
        let body = max(2, ctx.stop.slotCount - closerCount)

        var bill: [DemandBillEntry] = []
        for point in points {
            var ladder: [Demand] = [.d1]
            let hasForm = !pack.forms(for: point.id).isEmpty
            let hasOrderFix = !pack.orderFixed.isEmpty
            let hasPattern = !pack.patterns(for: point.id).isEmpty
            if hasForm && ctx.supports(.formChoice) { ladder.append(.d3) }
            else if hasOrderFix && ctx.supports(.orderFix) { ladder.append(.d3) }
            if hasPattern && ctx.supports(.patternSwap) { ladder.append(.d4) }
            bill.append(DemandBillEntry(target: .grammarPoint(point.id),
                                        mastery: ctx.mastery(point.itemKey),
                                        ceiling: .d4,
                                        explicitDemands: ladder))
        }

        // A grammar stop is never only grammar: two points at two touches each leave the middle
        // of the stop empty, and the right thing in that hole is the vocabulary the point is
        // about rather than a shorter stop.
        var filler: [DemandBillEntry] = ctx.strings.prefix(3).map {
            DemandBillEntry(target: .string($0.id),
                            mastery: ctx.mastery($0.itemKey),
                            ceiling: .d3,
                            explicitDemands: [.d3])
        }
        filler += wordFiller(ctx, pool: legWords(ctx))

        let plan = SessionPlanner.plan(bill: bill,
                                       slotCount: body,
                                       filler: filler,
                                       presents: points.map { .grammarPoint($0.id) }) {
            preferences($0, $1, ctx)
        }
        var out = realise(plan, &ctx)
        out += closers(&ctx, count: ctx.stop.slotCount - out.filter(\.isGraded).count,
                       pool: ctx.course.words(ctx.stop.reviewWordIds))
        return out
    }

    // MARK: Bill helpers

    private static func ceiling(for word: LexWord, _ ctx: Context) -> Demand {
        ctx.course.capabilities.ceiling(forWord: word.id, tier: ctx.tier)
    }

    /// A string belonging to this leg's theme, or any string at all. Deterministic per stop.
    private static func legString(_ ctx: Context) -> UsableString? {
        guard !ctx.strings.isEmpty else { return nil }
        let category = ctx.stop.categories.first
        let mine = ctx.strings.filter { $0.tokens.count >= 3 && $0.category == category }
        let any = ctx.strings.filter { $0.tokens.count >= 3 }
        let pool = mine.isEmpty ? any : mine
        guard !pool.isEmpty else { return nil }
        // Index on the stop id rather than the rng, so this does not move when an earlier
        // template consumes a different number of random draws.
        return pool[Int(GameSeed.hash(ctx.stop.id) % UInt64(pool.count))]
    }

    /// Four words for an odd one out, chosen up front so the planner knows which keys it holds.
    private static func oddSet(_ ctx: Context, home: [LexWord]) -> PlanTarget? {
        guard ctx.supports(.oddOneOut), let category = ctx.stop.categories.first else { return nil }
        let pool = ctx.course.lexicon.words(in: category).filter { ctx.gate.teaches(word: $0) }
        let three = home.filter { ctx.gate.teaches(word: $0) && $0.category == category }.prefix(3)
        let backfill = pool.filter { w in !three.contains { $0.id == w.id } }.prefix(3 - three.count)
        let chosen = Array(three) + Array(backfill)
        guard chosen.count == 3 else { return nil }
        let distant = LexCategory.allCases.filter { other in
            other != category && !confusablePairs.contains(Set([category, other]))
        }
        var rng = GameRandom("\(ctx.stop.id)|odd")
        // The odd one is the answer. It has to be a word the learner can recognise as not
        // belonging, which means one they have met.
        let away = distant.flatMap { c in
            ctx.course.lexicon.words(in: c).filter { ctx.gate.teaches(word: $0) }
        }
        guard let odd = away.sampled(1, using: &rng).first else { return nil }
        return .set((chosen + [odd]).map { .word($0.id) })
    }

    // MARK: End on a high
    //
    // The rule stays and the implementation changes. A closer is asked at the level its own
    // mastery earns, not at the beginner level, and it is generated rather than copied: the old
    // version sorted candidates by mastery descending and then handed the strongest word in the
    // stop the easiest question in the game, which inverted the whole idea.

    private static func closers(_ ctx: inout Context, count: Int, pool: [LexWord]) -> [Exercise] {
        guard count > 0, !pool.isEmpty else { return [] }
        var candidates = pool.filter { ctx.gate.teaches(word: $0) }
        guard !candidates.isEmpty else { return [] }
        candidates.sort { ctx.mastery(of: $0) > ctx.mastery(of: $1) }
        // Items the player actually knows. The engine tops this up with anything answered
        // correctly earlier in the session, which only improves on it.
        let strong = candidates.filter { ctx.mastery(of: $0) >= 0.6 }
        let ordered = strong.count >= count ? strong : candidates

        var out: [Exercise] = []
        var used = Set<String>()
        for word in ordered {
            guard out.count < count else { break }
            let key = ItemKey.word(word)
            guard used.insert(key).inserted, ctx.canPlace([key]) else { continue }
            // A closer is asked at the level its own mastery earns, and never below what this
            // session has already asked of it. The old version handed the strongest word in the
            // stop the easiest question in the game, which inverted strength aware difficulty.
            let top = ceiling(for: word, ctx)
            var demand = Demand.floor(mastery: ctx.mastery(of: word))
            if let last = ctx.lastDemand[key] { demand = max(demand, last.next) }
            guard demand <= top else { continue }
            let slot = PlanSlot(target: .word(word.id),
                                demand: demand,
                                prefs: preferences(.word(word.id), demand, ctx),
                                isCloser: true)
            if let ex = build(slot, &ctx),
               ctx.canEscalate(ex.itemKeys, to: ex.kind.demand, kind: ex.kind) {
                out.append(ex)
                ctx.note(ex)
            }
        }
        return out
    }

    // MARK: Gap safety net
    //
    // Every planner built stop is legal by construction. The templates that are still hand
    // shaped, and the closers, go through this too, so the one rule the owner actually noticed
    // holds for all nine stop kinds rather than for six of them.

    /// A card is a touch too, at a shorter gap. Cards go in pairs so that a word's own card is
    /// two slots from its first question with a different word in between, and the face rule and
    /// the contrast rule carry the rest. Holding cards to the full gap of four would push every
    /// teaching stop's first question past the end of the stop.
    static let cardGap = 2

    /// Drops any graded item that would break R1 or R2 against what has already been emitted.
    /// Shortening is the sanctioned failure mode: a short stop is fine, a stop that asks the same
    /// thing twice in a row is not.
    static func enforceGap(_ exercises: [Exercise], gap: Int = SessionPlanner.minGap) -> [Exercise] {
        var out: [Exercise] = []
        var lastGraded: [String: Int] = [:]
        var lastCard: [String: Int] = [:]
        var lastDemand: [String: Demand] = [:]
        for ex in exercises {
            if ex.isGraded {
                let tooClose = ex.itemKeys.contains { key in
                    if let last = lastGraded[key], out.count - last < gap { return true }
                    if let card = lastCard[key], out.count - card < cardGap { return true }
                    return false
                }
                if tooClose { continue }
                if !ex.kind.isSetItem {
                    let stepsDown = ex.itemKeys.contains { key in
                        guard let last = lastDemand[key] else { return false }
                        return ex.kind.demand <= last
                    }
                    if stepsDown { continue }
                    for key in ex.itemKeys {
                        lastDemand[key] = max(lastDemand[key] ?? ex.kind.demand, ex.kind.demand)
                    }
                }
                for key in ex.itemKeys { lastGraded[key] = out.count }
            } else {
                for key in ex.itemKeys { lastCard[key] = out.count }
            }
            out.append(ex)
        }
        return out
    }

    // MARK: Regeneration
    //
    // A missed item used to come back as the identical `Exercise` value: same prompt, same four
    // options, same shuffled order, three items after the answer had been shown. That taught
    // position, not language. The engine now asks for a fresh question over the same item.

    static func regenerate(_ exercise: Exercise,
                           course: Course,
                           tier: ExerciseTier,
                           memory: [String: ItemMemory],
                           now: Date,
                           avoiding: Set<ExerciseKind>,
                           far: Bool,
                           salt: String,
                           gate: Curriculum = .open) -> Exercise? {
        guard let key = exercise.itemKeys.first else { return nil }
        var rng = GameRandom("\(course.code)|\(salt)|\(key)")
        let mastery = memory[key]?.mastery(at: now) ?? 0
        let options = BuildOptions(showsSecondary: true, forcedDistractor: nil, far: far,
                                   recentIndices: [], excludedIds: [])

        switch ItemKey.kind(of: key) {
        case .word:
            guard let id = ItemKey.wordId(from: key), let word = course.word(id) else { return nil }
            let demand = min(Demand.floor(mastery: mastery),
                             course.capabilities.ceiling(forWord: id, tier: tier))
            var prefs: [ExerciseKind] = []
            switch demand {
            case .d3: prefs = [.tileWord, .typedRecall, .meaningToWord, .wordToMeaning]
            case .d2: prefs = [.meaningToWord, .transliterationRead, .wordToMeaning]
            default:  prefs = [.wordToMeaning, .meaningToWord]
            }
            for kind in prefs where !avoiding.contains(kind) && course.capabilities.supports(kind) {
                let made: Exercise?
                switch kind {
                case .tileWord:
                    made = tiles(word: word, course: course, tier: tier,
                                 idPrefix: "\(salt).\(kind.rawValue)", rng: &rng, gate: gate)
                case .typedRecall:
                    made = tier == .learned ? nil
                        : typed(word: word, course: course, tier: tier,
                                idPrefix: "\(salt).\(kind.rawValue)", rng: &rng, gate: gate)
                case .meaningToWord:
                    made = meaningToWord(word: word, course: course, tier: tier,
                                         idPrefix: "\(salt).\(kind.rawValue)", rng: &rng,
                                         gate: gate, options: options)
                case .transliterationRead:
                    made = transliteration(word: word, course: course, tier: tier,
                                           idPrefix: "\(salt).\(kind.rawValue)", rng: &rng, gate: gate)
                default:
                    made = wordToMeaning(word: word, course: course, tier: tier,
                                         idPrefix: "\(salt).\(kind.rawValue)", rng: &rng,
                                         gate: gate, options: options)
                }
                if let made { return made }
            }
            return nil

        case .character:
            let parts = key.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3,
                  let script = course.script(String(parts[1])),
                  let char = script.rows.flatMap(\.chars).first(where: { $0.c == String(parts[2]) })
            else { return nil }
            let reverse = !avoiding.contains(.glyphRecall)
            return glyph(char: char, script: script, course: course, reverse: reverse,
                         tier: tier, idPrefix: "\(salt).glyph", rng: &rng,
                         gate: gate, options: options)

        case .string:
            guard let s = course.capabilities.string(key) else { return nil }
            if !avoiding.contains(.clozeToken), course.capabilities.supports(.clozeToken),
               let ex = clozeToken(s, course: course, tier: tier, idPrefix: "\(salt).cloze",
                                   rng: &rng, gate: gate, options: options) {
                return ex
            }
            guard course.capabilities.supports(.sentenceBuild) else { return nil }
            return sentenceBuild(s, course: course, tier: tier, idPrefix: "\(salt).build",
                                 rng: &rng, gate: gate)

        case .grammar:
            guard let pointId = ItemKey.pointId(from: key), let pack = course.pack,
                  gate.teaches(point: pointId), let point = pack.point(pointId) else { return nil }
            if !avoiding.contains(.formChoice), course.capabilities.supports(.formChoice),
               let ex = formChoice(pointId: pointId, course: course, tier: tier,
                                   idPrefix: "\(salt).form", rng: &rng, gate: gate, options: options) {
                return ex
            }
            return pointRecall(point, course: course, tier: tier, idPrefix: "\(salt).note",
                               rng: &rng, gate: gate, options: options)

        case .phrase, .tip, .unknown:
            return nil
        }
    }

    /// Last resort when nothing can be regenerated: the same question with the options in a
    /// different order. Weaker than a new question, and still better than handing back the
    /// identical screen with the answer in the same position.
    static func reshuffled(_ exercise: Exercise, salt: String) -> Exercise {
        guard let choice = exercise.choice else { return exercise }
        var rng = GameRandom("\(exercise.id)|\(salt)")
        let correctId = choice.correct.id
        var options = choice.options
        options.shuffle(using: &rng)
        guard let index = options.firstIndex(where: { $0.id == correctId }) else { return exercise }
        var updated = choice
        updated.options = options
        updated.correctIndex = index
        return Exercise(id: "\(exercise.id).\(salt)",
                        kind: exercise.kind,
                        tier: exercise.tier,
                        itemKeys: exercise.itemKeys,
                        content: .choice(updated),
                        scene: exercise.scene,
                        detail: exercise.detail)
    }

    // MARK: Individual builders

    static func present(word: LexWord, course: Course) -> Exercise {
        let tip = matchingTip(for: word, in: course)
        return Exercise(id: "\(course.code).present.\(word.id)",
                        kind: .present,
                        tier: .learned,
                        itemKeys: [ItemKey.word(word)],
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
                              rng: inout GameRandom,
                              gate: Curriculum = .open,
                              options: BuildOptions = .standard) -> Exercise? {
        // Score on the gloss, not on the native form: these options are glosses, and "left /
        // water / seven / sorry" is not a question however similar the native words look.
        var pool = course.lexicon.words.filter { gate.teaches(word: $0) }
        if let forced = options.forcedDistractor { pool = pool.filter { $0.id != forced.id } }
        var picked = options.far
            ? Confusion.far(word, in: pool, scoring: Confusion.glossScore,
                            excluding: options.excludedIds, count: 3, rng: &rng)
            : Confusion.near(word, in: pool, scoring: Confusion.glossScore,
                             excluding: options.excludedIds, count: 3, rng: &rng)
        if let forced = options.forcedDistractor {
            picked = [forced] + picked.prefix(2)
        }
        let distractors = picked.map { ChoiceOption(id: $0.id, text: $0.english) }
        guard let built = assemble(correct: ChoiceOption(id: word.id, text: word.english),
                                   distractors: distractors, rng: &rng, options: options) else { return nil }
        let showsRoman = options.showsSecondary && tier.showsRoman && word.showsRoman
        let prompt = ChoicePrompt(instruction: "What does it mean?",
                                  display: word.native,
                                  displaySecondary: showsRoman ? word.roman : nil,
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
                              rng: inout GameRandom,
                              gate: Curriculum = .open,
                              options: BuildOptions = .standard) -> Exercise? {
        var pool = course.lexicon.words.filter { gate.teaches(word: $0) }
        if let forced = options.forcedDistractor { pool = pool.filter { $0.id != forced.id } }
        var picked = options.far
            ? Confusion.far(word, in: pool, excluding: options.excludedIds, count: 3, rng: &rng)
            : Confusion.near(word, in: pool, excluding: options.excludedIds, count: 3, rng: &rng)
        if let forced = options.forcedDistractor {
            picked = [forced] + picked.prefix(2)
        }
        let showsRoman = options.showsSecondary && tier.showsRoman
        let distractors = picked.map {
            ChoiceOption(id: $0.id,
                         text: $0.native,
                         secondary: (showsRoman && $0.showsRoman) ? $0.roman : nil,
                         isNative: true)
        }
        let correct = ChoiceOption(id: word.id,
                                   text: word.native,
                                   secondary: (showsRoman && word.showsRoman) ? word.roman : nil,
                                   isNative: true)
        guard let built = assemble(correct: correct, distractors: distractors,
                                   rng: &rng, options: options) else { return nil }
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
                                rng: inout GameRandom,
                                gate: Curriculum = .open) -> Exercise? {
        guard word.showsRoman, gate.teaches(word: word) else { return nil }
        let neighbours = course.lexicon.words
            .filter { gate.teaches(word: $0) }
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
                      rng: inout GameRandom,
                      gate: Curriculum = .open,
                      options: BuildOptions = .standard) -> Exercise? {
        // Same row first: visually and phonetically confusable is the point. The duplicate
        // reading guard stays, because in the recall direction two letters both romanised "hä"
        // give the question two right answers, and nineteen rows across ten scripts have such a
        // pair.
        //
        // Both pools are gated. A row the learner has not reached yet is three free eliminations
        // in the reading direction and three unreadable options in the recall direction, and a
        // script taught progressively across the route has plenty of those.
        guard gate.teaches(char: char) else { return nil }
        let row = script.rows.first { $0.chars.contains(char) }
        let picked = Confusion.nearChars(char,
                                         rowChars: (row?.chars ?? []).filter { gate.teaches(char: $0) },
                                         allChars: script.rows.flatMap(\.chars).filter { gate.teaches(char: $0) },
                                         count: 3,
                                         rng: &rng)
        guard picked.count >= 3 else { return nil }
        let distractors = picked.map {
            reverse ? ChoiceOption(id: $0.id, text: $0.c, isNative: true)
                    : ChoiceOption(id: $0.id, text: $0.r)
        }
        let correct = reverse
            ? ChoiceOption(id: char.id, text: char.c, isNative: true)
            : ChoiceOption(id: char.id, text: char.r)
        guard let built = assemble(correct: correct, distractors: distractors,
                                   rng: &rng, options: options) else { return nil }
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
                                 rng: inout GameRandom,
                                 gate: Curriculum = .open) -> Exercise? {
        // The word on the prompt has to be one the learner has met: the question is which
        // character is inside it, and a word never taught is native text they cannot read at all.
        let candidates = chars.filter { gate.teaches(char: $0) }.compactMap { char -> (ScriptChar, LexWord)? in
            guard let word = course.lexicon.words.first(where: {
                gate.teaches(word: $0) && $0.native.contains(char.c)
            }) else { return nil }
            return (char, word)
        }
        guard let (char, word) = candidates.sampled(1, using: &rng).first else { return nil }
        let others = script.rows.flatMap(\.chars)
            .filter { gate.teaches(char: $0) }
            .filter { !word.native.contains($0.c) && $0.c != char.c }
            .sampled(3, using: &rng)
            .map { ChoiceOption(id: $0.id, text: $0.c, isNative: true) }
        guard others.count >= 3 else { return nil }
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
                            rng: inout GameRandom,
                            gate: Curriculum = .open,
                            options: BuildOptions = .standard) -> Exercise? {
        // Spanish offers Á É Í Ó Ú, all of them "stressed <that vowel>". Put four of them in one
        // question and the answer is whichever option ends in the letter on screen, which is
        // solvable with no Spanish at all. A sibling that reduces to the same skeleton is the
        // same fact, so it cannot be a distractor, and a letter left with fewer than three honest
        // distractors gets no question rather than a free one.
        guard gate.teaches(char: char) else { return nil }
        let skeleton = soundSkeleton(char)
        let siblings = variant.chars.filter { gate.teaches(char: $0) }.filter {
            $0.c != char.c
                && $0.r.caseInsensitiveCompare(char.r) != .orderedSame
                && soundSkeleton($0) != skeleton
        }
        let distractors = siblings.sampled(3, using: &rng).map { ChoiceOption(id: $0.id, text: $0.r) }
        guard let built = assemble(correct: ChoiceOption(id: char.id, text: char.r),
                                   distractors: distractors, rng: &rng, options: options) else { return nil }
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
                               rng: inout GameRandom,
                               gate: Curriculum = .open) -> Exercise? {
        // Where the mark goes in a word nobody has shown you is a coin toss, not a question. The
        // sounds prologue runs before any word is taught, so under the gate this kind simply does
        // not appear there and the stop asks a pronunciation tip instead.
        guard gate.teaches(word: word) else { return nil }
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
                      rng: inout GameRandom,
                      gate: Curriculum = .open) -> Exercise? {
        guard let split = TileSplit.split(word), split.parts.count >= 3 else { return nil }
        var tiles = split.parts.enumerated().map { Tile(id: "t\($0.offset)", text: $0.element, isDecoy: false) }
        let solution = tiles.map(\.id)

        let others = course.lexicon.words.filter { gate.teaches(word: $0) && $0.id != word.id }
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
                            rng: inout GameRandom,
                            gate: Curriculum = .open) -> Exercise? {
        let tokens = phrase.phrase.native.split(separator: " ").map(String.init)
        guard tokens.count >= 3, gate.teaches(phrase: phrase.id) else { return nil }
        var tiles = tokens.enumerated().map { Tile(id: "t\($0.offset)", text: $0.element, isDecoy: false) }
        let solution = tiles.map(\.id)
        let decoys = course.phrases
            .filter { gate.teaches(phrase: $0.id) && $0.id != phrase.id }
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
                           rng: inout GameRandom,
                           gate: Curriculum = .open) -> Exercise? {
        var unique: [LexWord] = []
        for w in words where gate.teaches(word: w) && !unique.contains(where: { $0.id == w.id }) {
            unique.append(w)
        }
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

    static func matchChars(chars: [ScriptChar],
                           script: WritingScript,
                           course: Course,
                           tier: ExerciseTier,
                           idPrefix: String,
                           rng: inout GameRandom,
                           gate: Curriculum = .open) -> Exercise? {
        // One character per reading. A grid whose English column reads "rä | lä | hä | hä | mä"
        // has no right answer for either of the two, and MatchGridView counts the inevitable
        // mis-tap against the character the learner read correctly.
        var seenReadings: Set<String> = []
        let distinct = chars.filter { gate.teaches(char: $0) }
            .filter { seenReadings.insert($0.r.lowercased()).inserted }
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
                          rng: inout GameRandom,
                          gate: Curriculum = .open) -> Exercise? {
        let home = course.lexicon.words(in: category).filter { gate.teaches(word: $0) }
        guard home.count >= 3 else { return nil }
        // Only categories this course actually stocks with a taught word. Since the enum widened
        // to nineteen cases, most of them hold nothing in any given course, and sampling one of
        // those picks an empty list and drops the exercise on the floor.
        let distant = LexCategory.allCases.filter { other in
            other != category && !confusablePairs.contains(Set([category, other]))
                && course.lexicon.words(in: other).contains { gate.teaches(word: $0) }
        }
        // The odd one out *is* the answer here. Drawn from a category the route has not reached,
        // it asks the learner to recognise a word they have never seen as not belonging, which is
        // the purest version of the bug this gate exists to stop.
        guard let awayCategory = distant.sampled(1, using: &rng).first,
              let odd = course.lexicon.words(in: awayCategory)
                  .filter({ gate.teaches(word: $0) }).sampled(1, using: &rng).first
        else { return nil }
        let three = home.sampled(3, using: &rng)
        guard three.count == 3 else { return nil }
        return oddOneOut(words: three, odd: odd, category: category, course: course,
                         tier: tier, idPrefix: idPrefix, rng: &rng, gate: gate)
    }

    /// The explicit form. The planner picks the four words up front, because a slot that grades
    /// four keys has to declare which four before the order is decided.
    static func oddOneOut(words: [LexWord],
                          odd: LexWord,
                          category: LexCategory,
                          course: Course,
                          tier: ExerciseTier,
                          idPrefix: String,
                          rng: inout GameRandom,
                          gate: Curriculum = .open) -> Exercise? {
        guard words.count == 3, (words + [odd]).allSatisfy({ gate.teaches(word: $0) }) else { return nil }
        var options = (words + [odd]).map {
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
                        itemKeys: (words + [odd]).map { ItemKey.word($0) },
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
        case .family:     return "Three of these are people you are related to. One is not."
        case .people:     return "Three of these are people. One is not."
        case .home:       return "Three of these you would find in a house. One you would not."
        case .work:       return "Three of these belong at work or at school. One does not."
        case .travel:     return "Three of these you would need on a journey. One you would not."
        case .health:     return "Three of these are about the body or feeling unwell. One is not."
        case .weather:    return "Three of these describe the weather. One does not."
        case .colours:    return "Three of these are colours. One is not."
        case .verbs:      return "Three of these are things you do. One is not."
        case .describing: return "Three of these describe what something is like. One does not."
        case .smalltalk:  return "Three of these you would say making conversation. One you would not."
        }
    }

    static func typed(word: LexWord,
                      course: Course,
                      tier: ExerciseTier,
                      idPrefix: String,
                      rng: inout GameRandom,
                      gate: Curriculum = .open) -> Exercise? {
        let target = TileSplit.typeTarget(word)
        // Typing "go" proves nothing.
        guard target.count >= 3, gate.teaches(word: word) else { return nil }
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
                        rng: inout GameRandom,
                        gate: Curriculum = .open,
                        options: BuildOptions = .standard) -> Exercise? {
        guard word.category == .numbers, gate.teaches(word: word),
              let value = digit(for: word.english) else { return nil }
        let others = course.lexicon.words(in: .numbers)
            .filter { gate.teaches(word: $0) && $0.id != word.id }
        let picked = others.sampled(3, using: &rng)
        guard picked.count == 3 else { return nil }
        let showsRoman = options.showsSecondary && tier.showsRoman

        if reverse {
            let distractors = picked.compactMap { w -> ChoiceOption? in
                guard let d = digit(for: w.english) else { return nil }
                return ChoiceOption(id: w.id, text: "\(d)")
            }
            guard let built = assemble(correct: ChoiceOption(id: word.id, text: "\(value)"),
                                       distractors: distractors, rng: &rng, options: options) else { return nil }
            let prompt = ChoicePrompt(instruction: "Which number is it?",
                                      display: word.native,
                                      displaySecondary: (showsRoman && word.showsRoman) ? word.roman : nil,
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
                         secondary: (showsRoman && $0.showsRoman) ? $0.roman : nil,
                         isNative: true)
        }
        let correct = ChoiceOption(id: word.id,
                                   text: word.native,
                                   secondary: (showsRoman && word.showsRoman) ? word.roman : nil,
                                   isNative: true)
        guard let built = assemble(correct: correct, distractors: distractors,
                                   rng: &rng, options: options) else { return nil }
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

    // MARK: Sentences, Tier A
    //
    // These four never assert a grammar rule. They assert that this string is written like this,
    // which is true because we ship it. The learner induces the grammar; we do not state it.

    /// The card that introduces a shipped string. Ungraded, and the only place its order is on
    /// screen before the learner has to produce it.
    private static func stringCard(_ s: UsableString, ctx: inout Context) -> Exercise {
        Exercise(id: ctx.id(.grammarNote),
                 kind: .grammarNote,
                 tier: ctx.tier,
                 itemKeys: [s.itemKey],
                 content: .present(PresentCard(native: s.display,
                                               roman: s.native,
                                               english: s.gloss,
                                               categoryTitle: "Putting it together",
                                               symbol: "text.alignleft",
                                               note: s.context,
                                               isRightToLeft: ctx.course.isRightToLeft)),
                 detail: .sentence(SentenceDetail(tokens: s.tokens,
                                                  display: s.display,
                                                  gloss: s.gloss,
                                                  nativeReveal: s.native,
                                                  isRomanised: s.isRomanised,
                                                  context: s.context)))
    }

    /// The lexicon note, verbatim, with no headword. Present for all 119 languages, which makes
    /// it the floor of the grammar track the way word to meaning is the floor of vocabulary.
    private static func noteCard(ctx: inout Context) -> Exercise? {
        guard let note = ctx.course.lexicon.note.nonEmpty else { return nil }
        return Exercise(id: ctx.id(.grammarNote),
                        kind: .grammarNote,
                        tier: ctx.tier,
                        itemKeys: [],
                        content: .present(PresentCard(native: "",
                                                      roman: nil,
                                                      english: note,
                                                      categoryTitle: "Worth knowing",
                                                      symbol: "lightbulb.fill",
                                                      note: nil)))
    }

    private static func pointCard(_ point: GrammarPoint, ctx: inout Context) -> Exercise {
        Exercise(id: ctx.id(.grammarNote),
                 kind: .grammarNote,
                 tier: ctx.tier,
                 itemKeys: [point.itemKey],
                 content: .present(PresentCard(native: "",
                                               roman: nil,
                                               english: point.teach,
                                               categoryTitle: point.title,
                                               symbol: "puzzlepiece.fill",
                                               note: nil)))
    }

    /// Build the sentence. Tiles are the shipped tokens, the solution is the shipped order.
    ///
    /// Only the shipped order is accepted, but the feedback never says another order is wrong:
    /// we cannot know that the learner's ordering is ungrammatical unless a reviewed pack says
    /// so. The teaching line reads "Here it is the way it is written" rather than "Actually...".
    static func sentenceBuild(_ s: UsableString,
                              course: Course,
                              tier: ExerciseTier,
                              idPrefix: String,
                              rng: inout GameRandom,
                              gate: Curriculum = .open) -> Exercise? {
        guard s.tokens.count >= 2, s.tokens.count <= GameStrings.maxTokens,
              gate.teaches(string: s.id) else { return nil }
        var tiles = s.tokens.enumerated().map { Tile(id: "t\($0.offset)", text: $0.element, isDecoy: false) }
        let solution = tiles.map(\.id)

        // Decoys are tokens of other strings in the same language. Never invented text, never a
        // token already in the answer, and never a token this course has not taught yet: a tray
        // holding two words the learner has never seen tells them nothing when they get it right
        // and nothing when they get it wrong.
        let own = Set(s.tokens.map(AnswerChecker.normalise))
        let decoys = course.capabilities.strings
            .filter { $0.id != s.id && gate.teaches(string: $0.id) }
            .flatMap(\.tokens)
            .filter { !own.contains(AnswerChecker.normalise($0)) }
            .filter { gate.teaches(token: $0) }
        for (i, decoy) in decoys.sampled(2, using: &rng).enumerated() {
            tiles.append(Tile(id: "d\(i)", text: decoy, isDecoy: true))
        }
        tiles.shuffle(using: &rng)

        let instruction = s.isRomanised ? "Put it in order, as it sounds" : "Put it in order"
        let teaching = s.isRomanised ? (s.native ?? s.context) : s.context
        var keys = [s.itemKey]
        if let wordId = s.wordId { keys.append(ItemKey.word(wordId)) }
        return Exercise(id: idPrefix,
                        kind: .sentenceBuild,
                        tier: tier,
                        itemKeys: keys,
                        content: .tiles(TileExercise(instruction: instruction,
                                                     gloss: s.gloss,
                                                     answer: s.display,
                                                     tiles: tiles,
                                                     solution: solution,
                                                     mode: .word,
                                                     isRightToLeft: course.isRightToLeft,
                                                     teachingLine: teaching)),
                        detail: .sentence(SentenceDetail(tokens: s.tokens,
                                                         display: s.display,
                                                         gloss: s.gloss,
                                                         nativeReveal: s.native,
                                                         isRomanised: s.isRomanised,
                                                         context: s.context)))
    }

    /// Fill the gap. One token removed, four real tokens offered, all of them from other strings
    /// this language actually ships. This is where particles are learned without anyone claiming
    /// to teach particles.
    /// `taughtTokens` is the curriculum gate. Pass the tokens the learner has actually met and
    /// the exercise restricts itself to them, or refuses to build. Passing nil means no gate,
    /// which is only correct for a review session over material already covered.
    static func clozeToken(_ s: UsableString,
                           course: Course,
                           tier: ExerciseTier,
                           idPrefix: String,
                           rng: inout GameRandom,
                           gate: Curriculum = .open,
                           options: BuildOptions = .standard) -> Exercise? {
        // Removing one of two tokens leaves nothing to read around.
        guard s.tokens.count >= 3, gate.teaches(string: s.id),
              let index = GameStrings.clozeIndex(for: s, inventory: course.capabilities.tokenInventory)
        else { return nil }
        let answer = s.tokens[index]

        // The token being asked for must itself have been taught. Teaching the sentence is not
        // teaching the particle inside it, and asking for an untaught particle is not a hard
        // question, it is an unanswerable one.
        guard gate.teaches(token: answer) else { return nil }

        // Decoys have to be taught too. An unseen wrong option is either eliminated for free or
        // picked in good faith and punished for something never covered.
        let pool = course.capabilities.strings.filter { gate.teachesEveryToken(of: $0) }

        let decoys = GameStrings.clozeDistractors(for: s, at: index,
                                                  pool: pool,
                                                  rng: &rng, limit: 3)
        guard decoys.count >= 3 else { return nil }
        let distractors = decoys.map { ChoiceOption(id: "tok:\($0)", text: $0, isNative: !s.isRomanised) }
        guard let built = assemble(correct: ChoiceOption(id: "tok:\(answer)", text: answer,
                                                        isNative: !s.isRomanised),
                                   distractors: distractors, rng: &rng, options: options) else { return nil }
        let blanked = GameStrings.blanked(s, at: index)
        let prompt = ChoicePrompt(instruction: "Which word is missing?",
                                  display: blanked,
                                  displaySecondary: s.gloss,
                                  isNativeDisplay: !s.isRomanised)
        var keys = [s.itemKey]
        if let wordId = s.wordId { keys.append(ItemKey.word(wordId)) }
        return Exercise(id: idPrefix,
                        kind: .clozeToken,
                        tier: tier,
                        itemKeys: keys,
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: s.context ?? s.display,
                                                        isRightToLeft: course.isRightToLeft)),
                        detail: .cloze(ClozeDetail(tokens: s.tokens,
                                                   blankIndex: index,
                                                   answer: answer,
                                                   display: blanked,
                                                   nativeReveal: s.native,
                                                   isRomanised: s.isRomanised)))
    }

    /// Who are you talking to. The Tier A register question, and the reason 74 languages get
    /// something rather than nothing. The reveal quotes the shipped context line verbatim: we
    /// never paraphrase a register rule.
    static func registerChoice(course: Course,
                               tier: ExerciseTier,
                               countries: [String: Country],
                               idPrefix: String,
                               rng: inout GameRandom,
                               gate: Curriculum = .open,
                               options: BuildOptions = .standard) -> Exercise? {
        let cued = course.capabilities.registerCuedPhraseIds
            .filter { gate.teaches(phrase: $0) }.compactMap { course.phrase($0) }
        guard let phrase = cued.sampled(1, using: &rng).first else { return nil }
        // The other real phrases, exactly as Read the room does it, so the game has one idiom
        // rather than two.
        let distractors = course.phrases
            .filter { gate.teaches(phrase: $0.id) }
            .filter { $0.id != phrase.id && $0.phrase.native != phrase.phrase.native }
            .filter { $0.intent != phrase.intent }
            .sampled(3, using: &rng)
            .map { ChoiceOption(id: $0.id, text: $0.phrase.native,
                                secondary: tier.showsRoman && $0.phrase.showsRomanization ? $0.phrase.roman : nil,
                                isNative: true) }
        let correct = ChoiceOption(id: phrase.id,
                                   text: phrase.phrase.native,
                                   secondary: tier.showsRoman && phrase.phrase.showsRomanization ? phrase.phrase.roman : nil,
                                   isNative: true)
        guard let built = assemble(correct: correct, distractors: distractors,
                                   rng: &rng, options: options) else { return nil }
        let country = countries[phrase.countryId]
        let scene = makeScene(phrase, country: country, category: .greetings)
        let prompt = ChoicePrompt(instruction: registerSetup(phrase.phrase.context),
                                  display: "What do you say?")
        return Exercise(id: idPrefix,
                        kind: .registerChoice,
                        tier: tier,
                        itemKeys: [phrase.id],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: phrase.phrase.context,
                                                        isRightToLeft: course.isRightToLeft)),
                        scene: scene)
    }

    /// Words that mark a context line as being about who you are talking to.
    static let registerCues = ["polite", "formal", "informal", "casual", "respect", "elder",
                               "stranger", "friend", "younger", "older", "senior", "superior",
                               "with friends", "to a woman", "to a man", "if you are"]

    static func statesRegister(_ text: String) -> Bool {
        let s = text.lowercased()
        return registerCues.contains { s.contains($0) }
    }

    private static func registerSetup(_ context: String) -> String {
        let s = context.lowercased()
        if s.contains("elder") || s.contains("older") || s.contains("senior") {
            return "The person in front of you is a good deal older than you."
        }
        if s.contains("friend") || s.contains("casual") || s.contains("informal") {
            return "You are with someone you already know well."
        }
        return "You have never met this person before."
    }

    /// The lexicon note asked back, against other languages' notes. Fair, because the notes are
    /// specific and mutually contradictory: "Use usted with strangers" cannot be true of Japanese.
    static func noteRecall(course: Course,
                           tier: ExerciseTier,
                           idPrefix: String,
                           rng: inout GameRandom,
                           options: BuildOptions = .standard) -> Exercise? {
        guard let note = course.lexicon.note.nonEmpty else { return nil }
        let distractors = course.capabilities.foreignNotes
            .filter { $0 != note }
            .sampled(3, using: &rng)
            .map { ChoiceOption(id: "fn:\($0.prefix(24))", text: trimmed($0, 160)) }
        guard distractors.count == 3 else { return nil }
        guard let built = assemble(correct: ChoiceOption(id: "note", text: trimmed(note, 160)),
                                   distractors: distractors, rng: &rng, options: options) else { return nil }
        let prompt = ChoicePrompt(instruction: "Which of these is true of \(course.language)?",
                                  display: "How it works")
        return Exercise(id: idPrefix,
                        kind: .noteRecall,
                        tier: tier,
                        itemKeys: [],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: note)))
    }

    // MARK: Grammar, Tier B
    //
    // Everything here quotes the pack. No line is generated, no form is inflected, and the only
    // string construction in the app is dropping a lexicon word into an authored frame.

    /// A pack point asked back, against the other points in the same pack. The distractors are
    /// other reviewed statements about the same language, which is a harder and fairer question
    /// than a note from somewhere else.
    static func pointRecall(_ point: GrammarPoint,
                            course: Course,
                            tier: ExerciseTier,
                            idPrefix: String,
                            rng: inout GameRandom,
                            gate: Curriculum = .open,
                            options: BuildOptions = .standard) -> Exercise? {
        guard let pack = course.pack, gate.teaches(point: point.id) else { return nil }
        // Only points already reached. A point from later in the pack is a statement the learner
        // has never seen, and every other language's note backfills the pool anyway.
        var pool = pack.points.filter { $0.id != point.id && gate.teaches(point: $0.id) }
            .map { trimmed($0.teach, 160) }
        pool += course.capabilities.foreignNotes.map { trimmed($0, 160) }
        let distractors = pool.sampled(3, using: &rng).enumerated()
            .map { ChoiceOption(id: "gp:\($0.offset):\($0.element.prefix(20))", text: $0.element) }
        guard distractors.count == 3 else { return nil }
        guard let built = assemble(correct: ChoiceOption(id: point.id, text: trimmed(point.teach, 160)),
                                   distractors: distractors, rng: &rng, options: options) else { return nil }
        let prompt = ChoicePrompt(instruction: "Which of these is true of \(course.language)?",
                                  display: point.title)
        return Exercise(id: idPrefix,
                        kind: .noteRecall,
                        tier: tier,
                        itemKeys: [point.itemKey],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: point.teach)))
    }

    /// Which form. A one line situation, the gloss, and the pack's own variants. The reveal is
    /// the point's `teach` line, verbatim. Tier B only, and there is no Tier A substitute
    /// because building one would mean building native text.
    static func formChoice(pointId: String,
                           course: Course,
                           tier: ExerciseTier,
                           idPrefix: String,
                           rng: inout GameRandom,
                           gate: Curriculum = .open,
                           options: BuildOptions = .standard) -> Exercise? {
        guard let pack = course.pack,
              gate.teaches(point: pointId),
              let point = pack.point(pointId),
              let form = pack.forms(for: pointId).sampled(1, using: &rng).first,
              let correctVariant = form.variants.sampled(1, using: &rng).first
        else { return nil }

        var pool = form.variants.filter { $0.native != correctVariant.native }
            .map { ChoiceOption(id: "gv:\($0.native)", text: $0.native,
                                secondary: tier.showsRoman ? $0.roman : nil, isNative: true) }
        // Topped up from other forms on the same dimension in the same pack. Never from another
        // language, and never constructed.
        if pool.count < 3 {
            let near = pack.forms.filter { $0.id != form.id && $0.dimension == form.dimension }
                .flatMap(\.variants)
            pool += near.sampled(3 - pool.count, using: &rng)
                .map { ChoiceOption(id: "gv:\($0.native)", text: $0.native,
                                    secondary: tier.showsRoman ? $0.roman : nil, isNative: true) }
        }
        let correct = ChoiceOption(id: "gv:\(correctVariant.native)",
                                   text: correctVariant.native,
                                   secondary: tier.showsRoman ? correctVariant.roman : nil,
                                   isNative: true)
        guard let built = assemble(correct: correct, distractors: pool,
                                   rng: &rng, options: options) else { return nil }
        let situation = correctVariant.correctWhen.first.map(situationLine) ?? correctVariant.label
        let prompt = ChoicePrompt(instruction: situation,
                                  display: "How do you say \"\(form.gloss)\"?")
        return Exercise(id: idPrefix,
                        kind: .formChoice,
                        tier: tier,
                        itemKeys: [point.itemKey],
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: built.options,
                                                        correctIndex: built.index,
                                                        teachingLine: point.teach,
                                                        isRightToLeft: course.isRightToLeft)))
    }

    private static func situationLine(_ tag: String) -> String {
        switch tag.lowercased() {
        case "stranger":  return "You have never met this person before."
        case "older":     return "The person in front of you is a good deal older than you."
        case "official":  return "You are at a counter, talking to someone in uniform."
        case "friend":    return "You are with someone you already know well."
        case "child":     return "You are talking to a child."
        case "man":       return "You are talking to a man."
        case "woman":     return "You are talking to a woman."
        case "male", "speakingasman":   return "You are a man, saying it about yourself."
        case "female", "speakingaswoman": return "You are a woman, saying it about yourself."
        case "group":     return "You are talking to more than one person."
        // Register tags name a manner rather than a person, so the "talking to <tag>" template
        // produced "You are talking to formal." on screen.
        case "formal", "polite":     return "This is a situation that calls for the polite form."
        case "informal", "casual":   return "You are somewhere relaxed, with people you know."
        default:          return "You are talking to \(tag)."
        }
    }

    /// What is out of place. A shipped string with exactly two adjacent tokens swapped.
    ///
    /// Pack `orderFixed` entries only, when a point is attached. A reviewer is the only one who
    /// can say which strings have a fixed order, and asking a Turkish or Russian learner to fix
    /// an order that is in fact grammatical would be teaching a falsehood.
    static func orderFix(_ s: UsableString,
                         pointId: String?,
                         course: Course,
                         tier: ExerciseTier,
                         idPrefix: String,
                         rng: inout GameRandom,
                         gate: Curriculum = .open,
                         options: BuildOptions = .standard) -> Exercise? {
        guard gate.teachesEveryToken(of: s) else { return nil }
        // Without a pack behind it, only a string the pack lists as order fixed may be asked.
        if pointId == nil {
            guard course.pack?.orderFixed.contains(s.id) == true else { return nil }
        }
        guard let swap = GameStrings.swapped(s, rng: &rng) else { return nil }
        let tokens = swap.tokens
        // The options are the adjacent pairs, read left to right. Tapping the pair is the
        // interaction; a dedicated view can make the pair snap back into place.
        var pairs: [ChoiceOption] = []
        for i in 0..<(tokens.count - 1) {
            pairs.append(ChoiceOption(id: "pr:\(i)",
                                      text: "\(tokens[i]) \(tokens[i + 1])",
                                      isNative: !s.isRomanised))
        }
        // Three, not two. A three token string has two adjacent pairs, and "which of these two is
        // wrong" is a coin flip rather than a question. A fourth option cannot be manufactured
        // either: the options are the string's own pairs, so inventing one means inventing a word
        // order nobody wrote.
        guard pairs.count >= 3, pairs.indices.contains(swap.index) else { return nil }
        var options = Array(pairs.prefix(4))
        if !options.contains(where: { $0.id == "pr:\(swap.index)" }) {
            options[options.count - 1] = pairs[swap.index]
        }
        options.shuffle(using: &rng)
        guard let index = options.firstIndex(where: { $0.id == "pr:\(swap.index)" }) else { return nil }
        let prompt = ChoicePrompt(instruction: "Two of these words are the wrong way round.",
                                  display: tokens.joined(separator: " "),
                                  displaySecondary: s.gloss,
                                  isNativeDisplay: !s.isRomanised)
        var keys = [s.itemKey]
        if let pointId { keys.append(ItemKey.grammar(pointId)) }
        return Exercise(id: idPrefix,
                        kind: .orderFix,
                        tier: tier,
                        itemKeys: keys,
                        content: .choice(ChoiceExercise(prompt: prompt,
                                                        options: options,
                                                        correctIndex: index,
                                                        teachingLine: "It is written \(s.display)",
                                                        isRightToLeft: course.isRightToLeft)),
                        detail: .orderFix(OrderFixDetail(tokens: tokens,
                                                         swappedIndex: swap.index,
                                                         correctTokens: s.tokens,
                                                         display: s.display)))
    }

    /// Say it about something else. The frame is authored, the filler is a word the course
    /// teaches, so the assembled sentence is verified by construction. One frame with a three
    /// word slot is three verified sentences, which is the only real content multiplier here.
    static func patternSwap(pointId: String,
                            course: Course,
                            tier: ExerciseTier,
                            idPrefix: String,
                            rng: inout GameRandom,
                            gate: Curriculum = .open) -> Exercise? {
        guard let pack = course.pack,
              gate.teaches(point: pointId),
              let point = pack.point(pointId),
              let pattern = pack.patterns(for: pointId).sampled(1, using: &rng).first,
              pattern.wordIds.count >= 2 else { return nil }
        // The frame comes from the pack, but the words dropped into it are lexicon words, and a
        // filler from a leg the learner has not reached is a tile they cannot place.
        let fillers = pattern.wordIds.compactMap { course.word($0) }.filter { gate.teaches(word: $0) }
        guard fillers.count >= 2 else { return nil }
        let shown = fillers[0]
        guard let asked = Array(fillers.dropFirst()).sampled(1, using: &rng).first else { return nil }

        let answerTokens = pattern.filled(asked.native).split(separator: " ").map(String.init)
        guard answerTokens.count >= 2, answerTokens.count <= 8 else { return nil }
        var tiles = answerTokens.enumerated().map { Tile(id: "t\($0.offset)", text: $0.element, isDecoy: false) }
        let solution = tiles.map(\.id)

        // Two decoys: another filler for this frame, and a token from a different frame in the
        // same pack. Both are real text from the same reviewed file.
        var decoys: [String] = [shown.native]
        let otherTokens = pack.patterns.filter { $0.id != pattern.id }
            .flatMap { $0.frameTokens }
            .filter { !$0.contains(GrammarPattern.slotToken) && !answerTokens.contains($0) }
        decoys += otherTokens.sampled(1, using: &rng)
        for (i, decoy) in decoys.prefix(2).enumerated() where !answerTokens.contains(decoy) {
            tiles.append(Tile(id: "d\(i)", text: decoy, isDecoy: true))
        }
        tiles.shuffle(using: &rng)

        let example = pattern.filled(shown.native)
        return Exercise(id: idPrefix,
                        kind: .patternSwap,
                        tier: tier,
                        itemKeys: [point.itemKey, ItemKey.grammar(pointId, filler: asked.id),
                                   ItemKey.word(asked)],
                        content: .tiles(TileExercise(instruction: "You know \(example). Now ask about \(asked.english).",
                                                     gloss: pattern.filledGloss(asked.english),
                                                     answer: pattern.filled(asked.native),
                                                     tiles: tiles,
                                                     solution: solution,
                                                     mode: .word,
                                                     isRightToLeft: course.isRightToLeft,
                                                     teachingLine: point.teach)))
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
        // Situations are built from Explore's attributed phrases, which only the phrasebook path
        // has, so the eleven course-only categories never reach here. A neutral scene beats a
        // crash if a later path ever does.
        default:
            return ("A quiet street in \(city).", "Someone has just spoken to you.")
        }
    }

    private static func situationSay(scene: SituationScene,
                                     phrase: AttributedPhrase,
                                     course: Course,
                                     tier: ExerciseTier,
                                     idPrefix: String,
                                     rng: inout GameRandom,
                                     gate: Curriculum = .open,
                                     options: BuildOptions = .standard) -> Exercise? {
        // Distractors are real phrases that are right in a different moment, so every wrong
        // answer still teaches something. Topped up from the lexicon when the pool is thin.
        var distractors = course.phrases
            .filter { gate.teaches(phrase: $0.id) }
            .filter { $0.id != phrase.id && $0.phrase.native != phrase.phrase.native }
            .filter { $0.intent != phrase.intent }
            .sampled(3, using: &rng)
            .map { ChoiceOption(id: $0.id, text: $0.phrase.native,
                                secondary: tier.showsRoman && $0.phrase.showsRomanization ? $0.phrase.roman : nil,
                                isNative: true) }
        if distractors.count < 3 {
            let filler = course.lexicon.words
                .filter { gate.teaches(word: $0) }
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
        guard let built = assemble(correct: correct, distractors: distractors,
                                   rng: &rng, options: options) else { return nil }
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
                                 options: BuildOptions = .standard,
                                 identity: (ChoiceOption) -> String = { AnswerChecker.normalise($0.text) })
        -> (options: [ChoiceOption], index: Int)? {
        var seen = Set([identity(correct)])
        var built = [correct]
        // A distractor that was the correct answer two questions ago feels wrong for the wrong
        // reason, so it is tried last rather than dropped: dropping it can cost the question.
        let ordered = distractors.filter { !options.excludedIds.contains($0.id) }
            + distractors.filter { options.excludedIds.contains($0.id) }
        for d in ordered {
            let key = identity(d)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            built.append(d)
            if built.count == 4 { break }
        }
        guard built.count == 4 else { return nil }
        return Confusion.shuffle(built, correctId: correct.id,
                                 recentIndices: options.recentIndices, rng: &rng)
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

import Foundation

/// Builds the whole route for one language: legs, stops, and the order they sit in.
///
/// Every lexicon in the bundle has the same 50 words in the same eight categories, so the word
/// spine below is fixed for all 119 courses and the builder never has to handle a ragged lexicon.
/// Everything that does vary (a writing system or none, a phrase pool of 130 or of 3) is handled
/// by the capability set rather than by special cases.
enum CourseBuilder {

    struct LegSpec {
        let slug: String
        let title: String
        let subtitle: String
        let category: LexCategory
    }

    static let spine: [LegSpec] = [
        .init(slug: "l1", title: "Arrival", subtitle: "Hello, please, thank you", category: .greetings),
        .init(slug: "l2", title: "Getting by", subtitle: "The words that get you through a door", category: .survival),
        .init(slug: "l3", title: "Numbers", subtitle: "Prices, platforms, room numbers", category: .numbers),
        .init(slug: "l4", title: "Finding your way", subtitle: "Left, right, and where is it", category: .directions),
        .init(slug: "l5", title: "Eating", subtitle: "Ordering without pointing", category: .food),
        .init(slug: "l6", title: "Money and shops", subtitle: "How much, and how to pay", category: .shopping),
        .init(slug: "l7", title: "Time", subtitle: "Today, tomorrow, now", category: .time),
        .init(slug: "l8", title: "If something goes wrong", subtitle: "The three words you hope not to need", category: .emergency),
    ]

    /// Words per teaching stop. Chunking is by count, not by hard-coded stops, so a bigger
    /// lexicon in a later phase absorbs into the same structure with no redesign.
    ///
    /// Four on the phrasebook route and frozen there. A stop id carries its ordinal, so changing
    /// this renumbers `l1.s1…` for all 119 courses and voids the ticks of every learner mid-route.
    /// The authored route sizes itself with `authoredWordsPerStop` instead.
    static let wordsPerStop = 4
    /// Characters per script stop. A row of six or fewer is never split: the Japanese gojuon is
    /// learned in rows of five and the existing character grid already makes that point.
    static let charsPerStop = 6

    // MARK: How big an authored stop is
    //
    // These three used to borrow the phrasebook's arithmetic, which was written for a course of
    // fifty words and about a dozen strings. An authored A1 unit is roughly 25 words, 2 grammar
    // points and 50 sentences, and at four, two and three that unit came out as 27 stops: seven
    // word stops, two grammar stops and seventeen sentence stops. Twenty seven stops is not a
    // unit, it is a course, and each of them was under the length its own template could fill.
    //
    // The sizes below are read off `teachingSlots` and the slot formulas rather than picked, so
    // each one is the largest chunk that still fits in one stop.

    /// Words per teaching stop on an authored leg.
    ///
    /// `teachingSlots` caps a stop at 14, and a chunk of six is twelve touches plus the two extras
    /// the learner has earned, which is exactly that ceiling. Seven fills the same fourteen slots
    /// with new words alone and evicts the review; four left 25 words as 4,4,4,4,3,3,3 and seven
    /// stops of 12, 12, 12, 12, 10, 10, 10 slots. Six splits the same 25 as 5,5,5,5,5, five stops
    /// of a full fourteen, and no word loses either of its two touches.
    static let authoredWordsPerStop = 6

    /// Grammar points per stop on an authored leg.
    ///
    /// A unit teaches one to three points, so three is "the unit's grammar is one lesson". At two
    /// a three point unit split into a stop of two and a stop of one, and the stop of one
    /// advertised six slots for a single point: the thinnest stop on the route. Three points is
    /// twelve slots, which sits beside the fourteen of a teaching stop.
    static let pointsPerStop = 3

    /// Sentences per stop on an authored leg.
    ///
    /// A sentence is worth two slots, a build and a fill-in, and the stop's `count * 2 + 3` is
    /// sized so the body is exactly the bill. Three of them was a nine slot stop next to fourteen
    /// slot neighbours, and it turned a unit's fifty sentences into seventeen stops. Six is a
    /// fifteen slot stop and nine per unit, which is the same lesson length the rest of the route
    /// runs at. Nothing is dropped: every sentence the pool accepted is still taught.
    static let sentencesPerStop = 6

    // MARK: Stop ids
    //
    // A stop id is a persistence key. `CourseProgress.stops` is keyed by it and by nothing else,
    // so an id that moves when content is inserted silently voids a learner's completed ticks.
    // Both routes mint theirs here and nowhere else: the format used to be interpolated at about
    // ten sites, which is how `legacyScriptStopIds` came to hold a second, hand kept copy of the
    // same arithmetic.

    enum StopSlug {
        case script, sounds, words, borders, sentences, grammar, situation, checkpoint, departure

        /// The phrasebook route's single letter. **Frozen.** These exact strings are the keys in
        /// every save file already written, so the table may gain rows and may never change one.
        var letter: String {
            switch self {
            case .script:            return "c"
            case .sounds:            return "x"
            case .words, .departure: return "s"
            case .borders:           return "b"
            case .sentences:         return "t"
            case .grammar:           return "g"
            case .situation:         return "r"
            case .checkpoint:        return "cp"
            }
        }

        /// The authored route's word. `spanish.u05.words.2` says what it is in a save file or a
        /// crash report; `spanish.u05.s2` needs this table to say the same thing.
        var word: String {
            switch self {
            case .script:     return "script"
            case .sounds:     return "sounds"
            case .words:      return "words"
            case .borders:    return "borders"
            case .sentences:  return "sentences"
            case .grammar:    return "grammar"
            case .situation:  return "situation"
            case .checkpoint: return "checkpoint"
            case .departure:  return "departure"
            }
        }

        /// One per leg, so an ordinal on it could only ever read `1`. The shipped checkpoint id is
        /// `.cp` with no number, and the authored one keeps that shape for the same reason.
        var isSingleton: Bool { self == .checkpoint }
    }

    static let prologueSlug = "l0"
    static let departureSlug = "departure"

    static func legId(code: String, slug: String) -> String { "\(code).\(slug)" }

    /// The phrasebook route's ids, byte identical to what shipped in build 2.
    static func stopId(leg legId: String, _ slug: StopSlug, _ n: Int = 1) -> String {
        slug.isSingleton ? "\(legId).\(slug.letter)" : "\(legId).\(slug.letter)\(n)"
    }

    /// The authored route's ids, `<code>.<unitId>.<kind>.<n>`, content addressed rather than
    /// ordinal. `legId` is already `<code>.<unitId>`, so inserting a unit renames nothing: the
    /// stops of every other unit keep the ids the learner's ticks are filed under.
    static func authoredStopId(leg legId: String, _ slug: StopSlug, _ n: Int = 1) -> String {
        slug.isSingleton ? "\(legId).\(slug.word)" : "\(legId).\(slug.word).\(n)"
    }

    // MARK: Entry point

    static func build(code: String,
                      languageName: String,
                      lexicon: Lexicon,
                      scripts: [WritingScript],
                      latinVariant: LatinVariant?,
                      latinKey: String?,
                      phrases: [AttributedPhrase],
                      countryIds: [String],
                      representativeCountryId: String?,
                      rawPack: RawGrammarPack? = nil,
                      foreignNotes: [String] = []) -> Course {

        let capabilities = capabilities(lexicon: lexicon,
                                        scripts: scripts,
                                        latinVariant: latinVariant,
                                        phrases: phrases,
                                        countryIds: countryIds,
                                        rawPack: rawPack,
                                        foreignNotes: foreignNotes)

        let runs = scriptRuns(scripts)
        // The alphabet leads. Where the reading is done in a script an English speaker cannot
        // read, the whole of that script comes before the first word, because until it is behind
        // them the learner is memorising shapes rather than reading a language.
        //
        // Why the whole of the *first* script and not the whole of every script, which is the
        // question the next person will ask. Japanese ships three: hiragana, katakana and kanji,
        // which is 24 runs between the learner and the word "hello", and the balance is drawn
        // where reading stops depending on it. Hiragana is the load bearing one: every word in
        // the Japanese lexicon is written with it and its own row card says "learn hiragana
        // first, it unlocks pronunciation of everything else", so all ten of its runs sit in the
        // prologue. Katakana and kanji do not gate reading the course, so they still lead their
        // legs, one or two stops at a time, in the order the script table lists them. Every other
        // course has a single script, so for the other 33 of the 34 "the whole script first" is
        // simply what happens. The old arrangement put two runs up front and dealt the remaining
        // 22 round robin, which left the last hiragana row on leg eight: a Japanese learner met
        // all fifty words, written in hiragana, before the row that reads a third of them.
        let primaryScriptId = scripts.first?.id
        let prologueRuns = runs.filter { $0.script.id == primaryScriptId }
        let trailingRuns = Array(runs.dropFirst(prologueRuns.count))
        // Contiguous blocks rather than round robin. Dealt one at a time, katakana row nine would
        // land on leg one and row two on leg two, which teaches a syllabary in the wrong order for
        // no gain. Blocks keep the script table's own order down the route.
        //
        // Leg one is kept clear of them on purpose. The prologue is already ten stops of hiragana
        // for a Japanese learner, and the reward for finishing it is the word "hello", not two
        // more alphabet stops. Everything after leg one has vocabulary behind it and can carry a
        // second script without the course reading as an alphabet course.
        let scriptBlocks = [0] + blockSizes(total: trailingRuns.count, parts: spine.count - 1)
        var runCursor = 0

        let situationPlan = situationPlan(phrases: phrases)
        var phraseLegs: [String: Int] = [:]
        for (legIndex, assigned) in situationPlan {
            for phrase in assigned { phraseLegs[phrase.id] = legIndex }
        }
        let sentencePlan = sentencePlan(strings: capabilities.strings,
                                        supported: capabilities.supports(.sentenceBuild),
                                        phraseLegs: phraseLegs)
        let grammarPlan = grammarPlan(pack: capabilities.pack)
        var index = 0
        var taught: [String] = []
        var legs: [Leg] = []

        // Prologue: the writing system, or the sounds of a Latin variant, or the tips.
        if let prologue = prologueLeg(code: code,
                                      runs: prologueRuns,
                                      scripts: scripts,
                                      latinVariant: latinVariant,
                                      lexicon: lexicon,
                                      index: &index,
                                      taught: taught) {
            legs.append(prologue)
        }

        for (legIndex, spec) in spine.enumerated() {
            let legId = Self.legId(code: code, slug: spec.slug)
            let words = lexicon.words(in: spec.category)
            var stops: [Stop] = []

            // The script this leg still owes, at its head. A leg that opens on the alphabet reads
            // as a change of gear; the same stops buried between two vocabulary stops read as an
            // interruption, and the learner meets the words before the characters they are
            // written in either way.
            var scriptStops: [Stop] = []
            let mine = Array(trailingRuns[runCursor..<runCursor + scriptBlocks[legIndex]])
            runCursor += scriptBlocks[legIndex]
            for (i, run) in mine.enumerated() {
                scriptStops.append(scriptStop(id: stopId(leg: legId, .script, i + 1),
                                              legId: legId, run: run))
            }

            let sizes = chunkSizes(total: words.count, maxPer: wordsPerStop)
            var cursor = 0
            var teaching: [Stop] = []
            // How much the learner already has behind them, counted stop by stop rather than leg
            // by leg. It decides how long this stop can honestly be.
            var known = taught.count
            for (i, size) in sizes.enumerated() {
                let chunk = Array(words[cursor..<min(cursor + size, words.count)])
                cursor += size
                teaching.append(Stop(id: stopId(leg: legId, .words, i + 1),
                                     legId: legId,
                                     kind: .teaching,
                                     title: chunk.first?.english.capitalizedFirst ?? spec.title,
                                     subtitle: "\(chunk.count) new words",
                                     index: 0,
                                     slotCount: teachingSlots(newWords: chunk.count, known: known),
                                     newWordIds: chunk.map(\.id),
                                     categories: [spec.category]))
                known += chunk.count
            }

            stops += scriptStops
            stops += teaching

            // One language, many borders. Late in the course, and only where the language
            // actually crosses one.
            if legIndex == 6, capabilities.supports(.borders) {
                stops.append(Stop(id: stopId(leg: legId, .borders),
                                  legId: legId,
                                  kind: .borders,
                                  title: "Many borders",
                                  subtitle: "Same words, different room",
                                  index: 0,
                                  slotCount: 6,
                                  categories: [spec.category]))
            }

            // Putting it together. New material rather than a re-drill, so it goes on the path
            // as its own stop where the learner can see it.
            if let assigned = sentencePlan[legIndex], !assigned.isEmpty {
                stops.append(Stop(id: stopId(leg: legId, .sentences),
                                  legId: legId,
                                  kind: .sentences,
                                  title: "Putting it together",
                                  subtitle: assigned.count == 1 ? "One sentence" : "\(assigned.count) sentences",
                                  index: 0,
                                  slotCount: assigned.count * 2 + 3,
                                  categories: [spec.category],
                                  stringIds: assigned.map(\.id)))
            }

            if let points = grammarPlan[legIndex], !points.isEmpty {
                stops.append(Stop(id: stopId(leg: legId, .grammar),
                                  legId: legId,
                                  kind: .grammar,
                                  title: "How it works",
                                  subtitle: points.first?.title ?? "The small print",
                                  index: 0,
                                  // Three per point, not two: a point met twice at a gap of four
                                  // needs a slot for the gap itself, and the stop fills it with
                                  // the vocabulary the point is about.
                                  slotCount: points.count * 3 + 3,
                                  categories: [spec.category],
                                  pointIds: points.map(\.id)))
            }

            if let assigned = situationPlan[legIndex], !assigned.isEmpty {
                stops.append(Stop(id: stopId(leg: legId, .situation),
                                  legId: legId,
                                  kind: .situation,
                                  title: "Read the room",
                                  subtitle: assigned.count == 1 ? "One scene" : "\(assigned.count) scenes",
                                  index: 0,
                                  slotCount: assigned.count * 2 + 2,
                                  phraseIds: assigned.map(\.id),
                                  categories: [spec.category]))
            }

            // Sized to the leg, not to a constant. Every lexicon carries exactly three emergency
            // words and four time words, and a twelve item checkpoint over three words cannot be
            // built: the gap rule allows each word two touches and the stop came out half empty
            // with a subtitle promising twelve. Advertise what the leg can actually hold.
            let checkpointSlots = Self.checkpointSlots(words: words.count)
            stops.append(Stop(id: stopId(leg: legId, .checkpoint),
                              legId: legId,
                              kind: .checkpoint,
                              title: "Checkpoint",
                              subtitle: "\(checkpointSlots) items from \(spec.title.lowercased())",
                              index: 0,
                              slotCount: checkpointSlots,
                              categories: [spec.category]))

            let numbered = stops.map { stop -> Stop in
                let s = renumber(stop, index: index, review: taught)
                index += 1
                taught += stop.newWordIds
                return s
            }

            legs.append(Leg(id: legId,
                            title: spec.title,
                            subtitle: spec.subtitle,
                            symbol: spec.category.symbol,
                            category: spec.category,
                            stops: numbered,
                            isPrologue: false))
        }

        // Departure. The path visibly ends, on purpose.
        let departureId = Self.legId(code: code, slug: departureSlug)
        let departure = Stop(id: stopId(leg: departureId, .departure),
                             legId: departureId,
                             kind: .departure,
                             title: "Departure",
                             subtitle: "20 items across everything",
                             index: index,
                             slotCount: 20,
                             reviewWordIds: taught,
                             categories: LexCategory.allCases)
        legs.append(Leg(id: departureId,
                        title: "Departure",
                        subtitle: "Everything, one last time",
                        symbol: "airplane.departure",
                        category: nil,
                        stops: [departure],
                        isPrologue: false))

        return Course(code: code,
                      language: languageName,
                      representativeCountryId: representativeCountryId,
                      countryIds: countryIds,
                      legs: legs,
                      capabilities: capabilities,
                      lexicon: lexicon,
                      scripts: scripts,
                      latinVariant: latinVariant,
                      latinKey: latinKey,
                      phrases: phrases)
    }

    // MARK: Authored entry point
    //
    // The second path. `build` above stays exactly as it was, because 119 courses still come from
    // the phrasebook and none of them is being reshaped; the two converge on one set of downstream
    // types, so everything below `Course` is untouched by this.
    //
    // The shape, from COURSES.md section 6.1: the alphabet prologue first, then one leg per
    // authored unit in the authored order. The eight category spine does not survive here. A
    // twenty four unit A1 to A2 route does not fit inside eight legs, and the units already carry
    // the ordering the spine was standing in for.

    /// Nil when the file decoded but carries no route: no units to walk, or too little vocabulary
    /// for a single four way. `LanguageCatalog` falls through to the phrasebook course on nil,
    /// which is a worse course than the authored one and a far better one than an empty path.
    ///
    /// `phrases` and `foreignNotes` default to empty because the authored path does not need
    /// either: they are Explore's, and Learn stopped sharing. They stay in the signature so that a
    /// later situation stop, or a note question drawing its distractors from other languages, has
    /// somewhere to arrive without every caller changing.
    static func buildAuthored(file: CourseFile,
                              scripts: [WritingScript],
                              latinVariant: LatinVariant?,
                              latinKey: String?,
                              phrases: [AttributedPhrase] = [],
                              countryIds: [String],
                              representativeCountryId: String?,
                              foreignNotes: [String] = []) -> Course? {

        let code = file.code
        // One display category per unit, from the unit's own topic. `LexCategory` survives as the
        // taxonomy a stop prints on its card, never as the curriculum: the CEFR unit is a second,
        // orthogonal axis and it is the unit list that carries it.
        var unitCategories: [String: LexCategory] = [:]
        for unit in file.units { unitCategories[unit.id] = category(forTopic: unit.topic) }

        let lexicon = authoredLexicon(file: file)
        // Four is the floor for a four way, and a course that cannot build one has no graded
        // vocabulary question anywhere in it.
        guard !file.units.isEmpty, lexicon.words.count >= 4 else { return nil }

        let pack = authoredPack(file: file)
        let strings = authoredStrings(file: file, categories: unitCategories, lexicon: lexicon)
        let capabilities = capabilities(authored: lexicon,
                                        strings: strings,
                                        pack: pack,
                                        scripts: scripts,
                                        latinVariant: latinVariant,
                                        phrases: phrases,
                                        countryIds: countryIds,
                                        foreignNotes: foreignNotes)

        let wordById = Dictionary(lexicon.words.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let stringById = Dictionary(strings.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

        // Alphabet first, unchanged, and still driven by `scripts.json` rather than by the course
        // file. The whole of the primary script leads; a second or third script is dealt into the
        // units after the first, which is the same balance `build` draws and for the same reason.
        let runs = scriptRuns(scripts)
        let primaryScriptId = scripts.first?.id
        let prologueRuns = runs.filter { $0.script.id == primaryScriptId }
        let trailingRuns = Array(runs.dropFirst(prologueRuns.count))
        let scriptBlocks: [Int] = file.units.count > 1
            ? [0] + blockSizes(total: trailingRuns.count, parts: file.units.count - 1)
            : [trailingRuns.count]
        var runCursor = 0

        var index = 0
        var taught: [String] = []
        var seenWords = Set<String>()
        var legs: [Leg] = []

        // The prologue is the phrasebook's, verbatim, and that is deliberate rather than lazy: its
        // ids are already content addressed against `scripts.json`, which no course file touches,
        // so a learner who moves from the phrasebook course to the authored one keeps every
        // alphabet tick for free. An authored file ships no pronunciation tips, so the third
        // branch returns nil and a course with neither a script nor a Latin variant simply opens
        // on its first word.
        if let prologue = prologueLeg(code: code,
                                      runs: prologueRuns,
                                      scripts: scripts,
                                      latinVariant: latinVariant,
                                      lexicon: lexicon,
                                      index: &index,
                                      taught: taught) {
            legs.append(prologue)
        }

        for (unitIndex, unit) in file.units.enumerated() {
            let legId = Self.legId(code: code, slug: unit.id)
            let category = unitCategories[unit.id] ?? .survival
            var stops: [Stop] = []

            // Any script this unit still owes, at its head, for the same reason `build` puts it
            // there: a leg that opens on the alphabet reads as a change of gear.
            let block = scriptBlocks.indices.contains(unitIndex) ? scriptBlocks[unitIndex] : 0
            let mine = Array(trailingRuns[runCursor..<min(runCursor + block, trailingRuns.count)])
            runCursor += mine.count
            for (i, run) in mine.enumerated() {
                stops.append(scriptStop(id: authoredStopId(leg: legId, .script, i + 1),
                                        legId: legId, run: run))
            }

            // New vocabulary, in the order the unit teaches it. A word listed by two units is
            // taught by the first: `CourseFile.validate` reports the duplicate, and teaching it
            // twice would mean two stops both claiming to introduce it.
            let words = unit.teachesVocab.compactMap { wordById[$0] }
                .filter { seenWords.insert($0.id).inserted }
            let sizes = chunkSizes(total: words.count, maxPer: authoredWordsPerStop)
            var cursor = 0
            // How much the learner has behind them, counted stop by stop. It decides how long this
            // stop can honestly be.
            var known = taught.count
            for (i, size) in sizes.enumerated() {
                let chunk = Array(words[cursor..<min(cursor + size, words.count)])
                cursor += size
                stops.append(Stop(id: authoredStopId(leg: legId, .words, i + 1),
                                  legId: legId,
                                  kind: .teaching,
                                  title: chunk.first?.english.capitalizedFirst ?? unit.title,
                                  subtitle: "\(chunk.count) new words",
                                  index: 0,
                                  slotCount: teachingSlots(newWords: chunk.count, known: known),
                                  newWordIds: chunk.map(\.id),
                                  categories: [category]))
                known += chunk.count
            }

            // Grammar before sentences, which is the one place the authored order differs from the
            // phrasebook's. A unit states the rule and then uses it; the phrasebook has no rule to
            // state, so its sentence stop had nothing to sit behind.
            let points = unit.teachesGrammar.compactMap { pack?.point($0) }
            let pointSizes = chunkSizes(total: points.count, maxPer: pointsPerStop)
            cursor = 0
            for (i, size) in pointSizes.enumerated() {
                let chunk = Array(points[cursor..<min(cursor + size, points.count)])
                cursor += size
                stops.append(Stop(id: authoredStopId(leg: legId, .grammar, i + 1),
                                  legId: legId,
                                  kind: .grammar,
                                  title: "How it works",
                                  subtitle: chunk.first?.title ?? "The small print",
                                  index: 0,
                                  // Three per point: a point met twice at a gap of four needs a
                                  // slot for the gap itself, and the stop fills it with the
                                  // vocabulary the point is about.
                                  slotCount: chunk.count * 3 + 3,
                                  categories: [category],
                                  pointIds: chunk.map(\.id)))
            }

            // Only sentences that made it into the pool. One that did not is a sentence no
            // exercise can be built from, and listing its id here would buy an empty slot.
            let sentences = unit.sentences.compactMap { stringById[ItemKey.string($0)] }
            let sentenceSizes = chunkSizes(total: sentences.count, maxPer: sentencesPerStop)
            cursor = 0
            for (i, size) in sentenceSizes.enumerated() {
                let chunk = Array(sentences[cursor..<min(cursor + size, sentences.count)])
                cursor += size
                stops.append(Stop(id: authoredStopId(leg: legId, .sentences, i + 1),
                                  legId: legId,
                                  kind: .sentences,
                                  title: "Putting it together",
                                  subtitle: chunk.count == 1 ? "One sentence" : "\(chunk.count) sentences",
                                  index: 0,
                                  slotCount: chunk.count * 2 + 3,
                                  categories: [category],
                                  stringIds: chunk.map(\.id)))
            }

            // Sized to the unit, not to a constant, so a short unit does not advertise twelve
            // items it cannot honestly fill.
            let checkpointSlots = Self.checkpointSlots(words: words.count)
            stops.append(Stop(id: authoredStopId(leg: legId, .checkpoint),
                              legId: legId,
                              kind: .checkpoint,
                              title: "Checkpoint",
                              subtitle: "\(checkpointSlots) items from \(unit.title.lowercased())",
                              index: 0,
                              slotCount: checkpointSlots,
                              categories: [category]))

            let numbered = stops.map { stop -> Stop in
                let s = renumber(stop, index: index, review: taught)
                index += 1
                taught += stop.newWordIds
                return s
            }

            legs.append(Leg(id: legId,
                            title: unit.title,
                            subtitle: unit.goal,
                            symbol: category.symbol,
                            category: category,
                            stops: numbered,
                            isPrologue: false))
        }

        // Departure, and it keeps the phrasebook's id rather than taking an authored one. There is
        // exactly one per course and it does not move when a unit is inserted, so it is already
        // content addressed, and holding the id still carries a migrating learner's last tick.
        let departureId = Self.legId(code: code, slug: departureSlug)
        let departure = Stop(id: stopId(leg: departureId, .departure),
                             legId: departureId,
                             kind: .departure,
                             title: "Departure",
                             subtitle: "20 items across everything",
                             index: index,
                             slotCount: 20,
                             reviewWordIds: taught,
                             categories: LexCategory.allCases)
        legs.append(Leg(id: departureId,
                        title: "Departure",
                        subtitle: "Everything, one last time",
                        symbol: "airplane.departure",
                        category: nil,
                        stops: [departure],
                        isPrologue: false))

        return Course(code: code,
                      language: file.language,
                      representativeCountryId: representativeCountryId,
                      countryIds: countryIds,
                      legs: legs,
                      capabilities: capabilities,
                      lexicon: lexicon,
                      scripts: scripts,
                      latinVariant: latinVariant,
                      latinKey: latinKey,
                      phrases: phrases)
    }

    // MARK: Authored content, in the engine's own types
    //
    // Nothing below invents content. Each function is a rename of what the course file already
    // states into the type the engine already reads, which is why the whole engine under `Course`
    // needs no authored branch.

    /// The authored vocabulary as a `Lexicon`, so `Course.lexicon` stays populated and every
    /// existing call site keeps working.
    ///
    /// `LexWord.id` is `native|english`, which is exactly `AuthoredVocab.id`, so a learner's word
    /// memory carries straight across from the phrasebook course wherever the two teach the same
    /// pair. That is the whole reason COURSES.md forbids an authored `id` field.
    ///
    /// Words come out in teaching order rather than file order, because a checkpoint reads its
    /// leg's words and `placement` still treats the last word of a category as its hardest.
    /// Anything no unit teaches is appended rather than dropped, so the count on the course header
    /// matches the file; `CourseFile.validate` is where an untaught word is reported.
    static func authoredLexicon(file: CourseFile) -> Lexicon {
        let byId = file.vocabById
        var words: [LexWord] = []
        var seen = Set<String>()

        func add(_ v: AuthoredVocab) {
            guard !v.native.isEmpty, !v.english.isEmpty, seen.insert(v.id).inserted else { return }
            words.append(LexWord(native: v.native,
                                 roman: v.roman,
                                 english: v.english,
                                 category: category(forTopic: v.topic)))
        }

        for unit in file.units {
            for id in unit.teachesVocab {
                if let v = byId[id] { add(v) }
            }
        }
        for v in file.vocab { add(v) }

        // No note and no tips, on purpose. `Lexicon.note` is the phrasebook's one line about the
        // language and it is what the `noteRecall` floor is built from; an authored course states
        // its rules in real grammar points instead, and claiming the floor as well would ask a
        // question with nothing behind it. Same for the four pronunciation tips.
        return Lexicon(code: file.code,
                       language: file.language,
                       note: "",
                       pronunciationTips: [],
                       words: words)
    }

    /// An authored topic as a display category.
    ///
    /// `LexCategory` is a display taxonomy and nothing else (COURSES.md 6.5): it is decoded only
    /// from `lexicons.json` and is never persisted, so an unrecognised topic degrades to the
    /// nearest of the eight rather than failing the course. `rawValue` is tried first, so the
    /// widening in 6.2 needs no change here once the enum gains its cases.
    static func category(forTopic topic: String) -> LexCategory {
        let key = topic.lowercased()
        if let exact = LexCategory(rawValue: key) { return exact }
        switch key {
        case "family", "people", "smalltalk", "small-talk", "introductions": return .greetings
        case "travel", "transport", "places", "directions": return .directions
        case "health", "body", "safety": return .emergency
        case "money", "clothes": return .shopping
        case "eating", "drink", "drinks", "restaurant": return .food
        case "days", "dates", "calendar", "weather": return .time
        case "colours", "colors", "describing", "verbs", "home", "work", "school": return .survival
        default: return .survival
        }
    }

    /// The authored grammar as a `GrammarPack`, which is what `ExerciseFactory.grammar` resolves a
    /// stop's `pointIds` through. Without one it falls back to a sentence stop and the points are
    /// never taught at all.
    ///
    /// Points only. `forms`, `patterns` and `orderFixed` are deliberately left empty even where the
    /// file carries a paradigm or a contrast: a `GrammarForm` variant is a claim that *this* form
    /// is the right one for *this* situation, and the authored `contrasts` row states that for one
    /// of its variants and not for the others. Filling the pack with rows the exercise would then
    /// present as interchangeable is the kind of quiet falsehood this project has refused twice.
    /// The inflect-the-lemma and paradigm drills are their own task.
    static func authoredPack(file: CourseFile) -> GrammarPack? {
        let points: [GrammarPoint] = file.grammar.compactMap { g in
            guard !g.id.isEmpty, !g.teach.isEmpty else { return nil }
            return GrammarPoint(id: g.id,
                                dimension: g.dimension,
                                title: g.title,
                                teach: g.teach,
                                source: g.source,
                                verifiedBy: g.verifiedBy,
                                // Placement is the unit's job here, so there is no leg to hint at.
                                legHint: nil)
        }
        guard !points.isEmpty else { return nil }

        return GrammarPack(code: file.code,
                           language: file.language,
                           version: file.schemaVersion,
                           // Closed vocabulary, and an authored `dimension` is free text. Nothing
                           // may be claimed on the course header that the file did not state in
                           // terms the header can print.
                           covers: [],
                           headline: "",
                           scopeNote: nil,
                           reviewedBy: file.provenance?.reviewedBy ?? "",
                           reviewedAt: file.provenance?.reviewedAt ?? "",
                           points: points,
                           forms: [],
                           patterns: [],
                           orderFixed: [],
                           particles: [])
    }

    /// The string pool for an authored course: its own sentences first, then the multi-word entries
    /// of its own vocabulary.
    ///
    /// The vocabulary half is what `CourseCapabilities.ceiling(forWord:)` reads to decide a word
    /// can reach D3 through a sentence, so leaving it out would quietly cap half the course at D2.
    /// Explore's phrases are not in it: Learn stopped sharing a content source, which is the whole
    /// point of the split.
    ///
    /// The conversion itself is `GameStrings.usable`, not a second copy of it. What is decided here
    /// is only which sentences are in and in what order: a one token sentence is dropped because
    /// `GameStrings.minTokens` is the floor at which there is an order to learn at all, and a
    /// display that repeats one already in the pool is dropped because two identical strings make
    /// the cloze answer non unique. No upper bound on token count, unlike the phrasebook pool:
    /// that cap exists because marking one of several grammatical orderings wrong becomes a lie
    /// past six tokens, and an authored sentence's order is the reviewed evidence it stood in for.
    static func authoredStrings(file: CourseFile,
                                categories: [String: LexCategory],
                                lexicon: Lexicon) -> [UsableString] {
        var out: [UsableString] = []
        var seen = Set<String>()

        for sentence in file.sentences where sentence.tokens.count >= GameStrings.minTokens {
            guard let s = GameStrings.usable(sentence, category: categories[sentence.unit]),
                  !s.display.isEmpty,
                  seen.insert(AnswerChecker.normalise(s.display)).inserted else { continue }
            out.append(s)
        }

        for s in GameStrings.pool(lexicon: lexicon, phrases: [])
        where seen.insert(AnswerChecker.normalise(s.display)).inserted {
            out.append(s)
        }
        return out
    }

    // MARK: Capabilities

    static func capabilities(lexicon: Lexicon,
                             scripts: [WritingScript],
                             latinVariant: LatinVariant?,
                             phrases: [AttributedPhrase],
                             countryIds: [String],
                             rawPack: RawGrammarPack? = nil,
                             foreignNotes: [String] = [],
                             packReport: ((GrammarPack.LoadReport) -> Void)? = nil) -> CourseCapabilities {
        var caps = CourseCapabilities()
        caps.scripts = scripts
        caps.latinVariant = latinVariant
        caps.phrasePool = phrases
        caps.countryIds = countryIds
        caps.foreignNotes = foreignNotes

        caps.strings = GameStrings.pool(lexicon: lexicon, phrases: phrases)
        caps.tokenInventory = GameStrings.inventory(caps.strings)
        caps.registerCuedPhraseIds = phrases
            .filter { ExerciseFactory.statesRegister($0.phrase.context) }
            .map(\.id)
        caps.noteStatesRule = ExerciseFactory.statesRegister(lexicon.note)

        // A pack that fails any of its own rules is treated as absent, which is exactly the same
        // path 105 of the 119 courses take. There is no half loaded pack.
        if let rawPack {
            var report = GrammarPack.LoadReport()
            caps.pack = GrammarPack.validated(rawPack, lexicon: lexicon,
                                              strings: caps.strings, report: &report)
            packReport?(report)
        }

        caps.tileableWords = Set(lexicon.words.filter { TileSplit.split($0) != nil }.map(\.id))
        caps.typeableWords = Set(lexicon.words.filter { TileSplit.typeTarget($0).count >= 3 }.map(\.id))

        // The floor. Every course has 50 words with no duplicate glosses, so these three are
        // always available and word to meaning is the backstop every preference list ends on.
        var kinds: Set<ExerciseKind> = [.present, .wordToMeaning, .meaningToWord, .matchPairs, .oddOneOut]

        if !lexicon.words(in: .numbers).isEmpty {
            kinds.insert(.numeralDrill)
            kinds.insert(.numeralRecall)
        }
        if !lexicon.pronunciationTips.isEmpty { kinds.insert(.tipRecall) }

        if !scripts.isEmpty {
            kinds.formUnion([.scriptRow, .glyphRecognition, .glyphRecall, .spotTheCharacter])
        }
        if lexicon.words.filter(\.showsRoman).count >= 4 { kinds.insert(.transliterationRead) }
        // Gate per word, not per language. Chinese only has nine qualifying words, and the
        // factory shifts that budget elsewhere rather than the course losing a stop.
        if caps.tileableWords.count >= 4 { kinds.insert(.tileWord) }
        if caps.typeableWords.count >= 6 { kinds.insert(.typedRecall) }
        if let v = latinVariant, v.chars.count >= 4 {
            kinds.insert(.letterSound)
            if !wordsContainingVariantChars(lexicon: lexicon, variant: v).isEmpty {
                kinds.insert(.spellingChoice)
            }
        }
        if phrases.filter({ $0.phrase.native.split(separator: " ").count >= 3 }).count >= 2 {
            kinds.insert(.tilePhrase)
        }
        if !phrases.isEmpty {
            kinds.insert(.situationSay)
            kinds.insert(.situationDo)
        }
        if countryIds.count >= 2 { kinds.insert(.borders) }

        // Sentences, Tier A. 118 of the 119 courses clear the three string bar; Comorian, with
        // two, does not, and its path simply has no sentence stops. No empty state, no "coming
        // soon", no greyed leg. The path is a function of the data and the data is allowed to be
        // thin.
        if caps.strings.count >= 3 {
            kinds.insert(.sentenceBuild)
            kinds.insert(.grammarNote)
        }
        if caps.strings.contains(where: { $0.tokens.count >= 3 }), caps.tokenInventory.count >= 6 {
            kinds.insert(.clozeToken)
        }
        // Only where a shipped context line names a register, or the note states one. 74 of 119
        // languages land here; the other 45 run their sentence stops on build and cloze alone.
        if !caps.registerCuedPhraseIds.isEmpty || caps.noteStatesRule {
            kinds.insert(.registerChoice)
        }
        // The floor of the grammar track, the way word to meaning is the floor of vocabulary.
        if !lexicon.note.isEmpty && !foreignNotes.isEmpty {
            kinds.insert(.noteRecall)
            kinds.insert(.grammarNote)
        }

        // Grammar, Tier B. Every gate reads the loaded pack, so a language with no pack simply
        // never sees these kinds and nothing in the UI implies it is missing them.
        if let pack = caps.pack {
            if pack.forms.contains(where: { $0.variants.count >= 2 }) { kinds.insert(.formChoice) }
            if !pack.orderFixed.isEmpty { kinds.insert(.orderFix) }
            if !pack.patterns.isEmpty { kinds.insert(.patternSwap) }
            kinds.insert(.noteRecall)
            kinds.insert(.grammarNote)
        }

        caps.kinds = kinds
        return caps
    }

    /// The same gate, re-derived from what an authored course actually ships.
    ///
    /// This is the function that decides what the exercise engine is *allowed* to build, and it is
    /// the one place where being generous is worse than being strict: a kind claimed here that the
    /// content cannot support does not fail loudly, it plans a slot the factory then refuses and
    /// the stop comes out short with a subtitle promising more.
    ///
    /// So every threshold below counts authored material. The phrasebook floor ("every course has
    /// 50 words in 8 categories, so these are always available") does not transfer: an authored
    /// course sets its own size, and unit one of it is four words in one topic.
    static func capabilities(authored lexicon: Lexicon,
                             strings: [UsableString],
                             pack: GrammarPack?,
                             scripts: [WritingScript],
                             latinVariant: LatinVariant?,
                             phrases: [AttributedPhrase],
                             countryIds: [String],
                             foreignNotes: [String] = []) -> CourseCapabilities {
        var caps = CourseCapabilities()
        caps.scripts = scripts
        caps.latinVariant = latinVariant
        caps.phrasePool = phrases
        caps.countryIds = countryIds
        caps.foreignNotes = foreignNotes
        caps.strings = strings
        caps.tokenInventory = GameStrings.inventory(strings)
        caps.pack = pack
        // Both of these are read only by the phrase-cued register question, and the authored route
        // has no stop that teaches a phrase, so the gate below never lets one be built. Left empty
        // rather than populated and unusable.
        caps.registerCuedPhraseIds = []
        caps.noteStatesRule = false

        caps.tileableWords = Set(lexicon.words.filter { TileSplit.split($0) != nil }.map(\.id))
        caps.typeableWords = Set(lexicon.words.filter { TileSplit.typeTarget($0).count >= 3 }.map(\.id))

        let words = lexicon.words
        // Presenting a word needs the word and nothing else.
        var kinds: Set<ExerciseKind> = [.present]
        // A four way needs the answer plus three distractors, and under the curriculum gate every
        // one of them has to be a word this course teaches.
        if words.count >= 4 { kinds.formUnion([.wordToMeaning, .meaningToWord]) }
        // Three pairs down each column, drawn from one leg.
        if words.count >= 6 { kinds.insert(.matchPairs) }
        // The odd one out is odd because it comes from somewhere else, so it needs a second topic
        // to draw the outsider from.
        if words.count >= 8, Set(words.map(\.category)).count >= 2 { kinds.insert(.oddOneOut) }

        if !lexicon.words(in: .numbers).isEmpty {
            kinds.insert(.numeralDrill)
            kinds.insert(.numeralRecall)
        }
        if !scripts.isEmpty {
            kinds.formUnion([.scriptRow, .glyphRecognition, .glyphRecall, .spotTheCharacter])
        }
        if words.filter(\.showsRoman).count >= 4 { kinds.insert(.transliterationRead) }
        // Gate per word, not per language, exactly as the phrasebook path does: a course whose
        // script does not split into syllables loses the budget rather than the stop.
        if caps.tileableWords.count >= 4 { kinds.insert(.tileWord) }
        if caps.typeableWords.count >= 6 { kinds.insert(.typedRecall) }

        // No `letterSound` and no `spellingChoice`. Both are built only by the sounds stop, and
        // `prologueLeg` no longer gives an authored course one: the letters cannot fill it and the
        // authored lexicon carries no pronunciation tips to top it up. Claiming a kind whose only
        // stop does not exist is exactly the drift this function is written to avoid.

        // No phrase-shaped kinds, and no borders. Every one of them is built from a phrase the
        // curriculum gate has seen taught, and the authored route has no Read the room stop and no
        // borders stop to teach one with. `Course.phrases` is still populated, because Explore's
        // cultural material is what a later situation stop would read.

        // Sentences. Same three thresholds as the phrasebook path, counted over the authored pool.
        if strings.count >= 3 {
            kinds.insert(.sentenceBuild)
            kinds.insert(.grammarNote)
        }
        if strings.contains(where: { $0.tokens.count >= 3 }), caps.tokenInventory.count >= 6 {
            kinds.insert(.clozeToken)
        }

        // Grammar. `pointRecall` asks a point back against the other points already taught, topped
        // up from other languages' notes, so a pack of one point on a course with no foreign notes
        // has no fourth option and the question cannot be built.
        if let pack, pack.points.count + foreignNotes.count >= 4 {
            kinds.insert(.noteRecall)
            kinds.insert(.grammarNote)
        }
        // `formChoice`, `orderFix` and `patternSwap` stay out. `authoredPack` ships no forms, no
        // patterns and no `orderFixed`, and the same three gates the phrasebook path uses would
        // read empty anyway; naming them here is how the gate and the pack drift apart.

        caps.kinds = kinds
        return caps
    }

    /// Real lexicon words that carry one of the variant's special letters. These are what the
    /// spelling choice item is built from, so a variant with none simply does not get that kind.
    static func wordsContainingVariantChars(lexicon: Lexicon, variant: LatinVariant) -> [LexWord] {
        let specials = Set(variant.chars.flatMap { $0.c.lowercased().filter { !$0.isWhitespace } })
        guard !specials.isEmpty else { return [] }
        return lexicon.words.filter { word in
            word.native.lowercased().contains { specials.contains($0) }
        }
    }

    // MARK: Prologue

    private static func prologueLeg(code: String,
                                    runs: [ScriptRun],
                                    scripts: [WritingScript],
                                    latinVariant: LatinVariant?,
                                    lexicon: Lexicon,
                                    index: inout Int,
                                    taught: [String]) -> Leg? {
        let legId = Self.legId(code: code, slug: prologueSlug)
        var stops: [Stop] = []

        if !runs.isEmpty {
            for (i, run) in runs.enumerated() {
                stops.append(scriptStop(id: stopId(leg: legId, .script, i + 1),
                                        legId: legId, run: run))
            }
            let title = scripts.first.map { $0.name } ?? "The writing system"
            return finishPrologue(legId: legId,
                                  title: title,
                                  subtitle: scripts.first?.learnFirst ?? "Where the reading starts",
                                  symbol: "character.textbox",
                                  stops: stops,
                                  index: &index,
                                  taught: taught)
        }

        // No new writing system, so what is left is the sounds the spelling hides. Both remaining
        // branches are built from the pronunciation tips as well as from the letters, and neither
        // can stand without them, which is why the guard covers both rather than only the last.
        //
        // The letters alone do not fill a stop, and that is a property of the question rather than
        // of any one language: `letterSound` only asks a letter whose siblings reduce to three
        // *different* sounds, and Spanish's Á É Í Ó Ú are one fact five times over, so seven extra
        // letters yield two honest questions between them. `spellingChoice` cannot cover the rest
        // here either, because the sounds leg runs before a single word is taught and the
        // curriculum gate refuses a word nobody has met. The phrasebook route never felt any of
        // this: all 119 lexicons carry four pronunciation tips and the stop topped itself up from
        // those. An authored course states its rules as real grammar points and ships none by
        // design (see `authoredLexicon`), so its sounds stops opened advertising six slots and
        // asked one question. A stop with nothing to ask is worse than no stop, so an authored
        // Latin script course now opens on its first word.
        guard !lexicon.pronunciationTips.isEmpty else { return nil }

        // All of the letters, not the first two stops' worth. An a to z drill for an English
        // speaker is an insult, but ñ, ä, ł and Vietnamese's tone marks are exactly what an
        // English speaker cannot read, and stopping after eight of Latvian's eleven left three
        // letters the course then used in words without ever having named them.
        if let variant = latinVariant, !variant.chars.isEmpty {
            let sizes = chunkSizes(total: variant.chars.count, maxPer: 4)
            var cursor = 0
            for (i, size) in sizes.enumerated() {
                let chunk = Array(variant.chars[cursor..<min(cursor + size, variant.chars.count)])
                cursor += size
                stops.append(Stop(id: stopId(leg: legId, .sounds, i + 1),
                                  legId: legId,
                                  kind: .sounds,
                                  title: "Letters and sounds",
                                  subtitle: chunk.map(\.c).joined(separator: "  "),
                                  index: 0,
                                  slotCount: max(4, chunk.count + 2),
                                  characters: chunk))
            }
            return finishPrologue(legId: legId,
                                  title: "Sounds and spelling",
                                  subtitle: variant.note.isEmpty ? "The letters English does not have" : variant.note,
                                  symbol: "waveform",
                                  stops: stops,
                                  index: &index,
                                  taught: taught)
        }

        // Neither a script nor extra letters, which is 44 of the 119: Zulu, Swahili, Irish,
        // Indonesian, English and the rest that write with the plain 26.
        //
        // These get one stop, and it is deliberately not an alphabet stop. Drilling a to z at an
        // English speaker teaches nothing and reads as an insult, so what leads here instead is
        // the four authored pronunciation facts every lexicon carries, which is the same question
        // the letters answer for the other 75: what does this language do that English does not.
        // Zulu's c, q and x are clicks, Irish's bh is a v, English's own spelling is a poor guide
        // to its sound. Real, written, and about this language.
        stops.append(Stop(id: stopId(leg: legId, .sounds, 1),
                          legId: legId,
                          kind: .sounds,
                          title: "How it sounds",
                          subtitle: "Four things worth knowing before you speak",
                          index: 0,
                          slotCount: 4))
        return finishPrologue(legId: legId,
                              title: "How it sounds",
                              subtitle: "No new alphabet here, just the traps",
                              symbol: "waveform",
                              stops: stops,
                              index: &index,
                              taught: taught)
    }

    private static func finishPrologue(legId: String,
                                       title: String,
                                       subtitle: String,
                                       symbol: String,
                                       stops: [Stop],
                                       index: inout Int,
                                       taught: [String]) -> Leg? {
        guard !stops.isEmpty else { return nil }
        let numbered = stops.map { stop -> Stop in
            let s = renumber(stop, index: index, review: taught)
            index += 1
            return s
        }
        return Leg(id: legId, title: title, subtitle: subtitle, symbol: symbol,
                   category: nil, stops: numbered, isPrologue: true)
    }

    // MARK: Script runs

    struct ScriptRun: Hashable {
        let script: WritingScript
        let rowLabel: String
        let rowNote: String
        let chars: [ScriptChar]
        /// How many stops the row this run came from was split across. Devanagari's consonants
        /// make three stops from one row, and with the whole script now in the prologue that put
        /// "Consonants 3" on the path three times over. A split row shows its own characters
        /// instead, which is both distinct and the more useful of the two labels.
        var partCount = 1
        /// True on the first run of each script rather than only on the first of the course.
        /// Katakana opens leg one for a Japanese learner and its own line, "worth learning second,
        /// most of what a visitor needs to read is a borrowed English word", is the whole reason
        /// that stop is there. Shown once per script, on the stop that opens it.
        var opensScript = false
    }

    /// A four way needs the answer plus three characters the learner has already met, so a run of
    /// fewer than four cannot carry a single honest question of its own.
    static let minCharsPerRun = 4

    /// Rows of six or fewer stay whole. A row of 23 (Khmer, Lao, Burmese) splits 6/6/6/5.
    /// Scripts are consumed in `scriptIds` order, so Japanese does all of hiragana, then
    /// katakana, then kanji, rather than mixing three systems in one stop.
    ///
    /// A row too short to fill a four way is folded into the next one. Mongolian Cyrillic opens
    /// with a two character row, "Extra letters", and under the curriculum gate that stop shipped
    /// as a row card and nothing else: one of its two characters is the answer, the other is the
    /// only legal distractor, and the rest of the alphabet has not been taught yet.
    static func scriptRuns(_ scripts: [WritingScript]) -> [ScriptRun] {
        var out: [ScriptRun] = []
        for script in scripts {
            var heldChars: [ScriptChar] = []
            var heldLabels: [String] = []
            var heldNote = ""
            for (i, row) in script.rows.enumerated() {
                let chars = heldChars + row.chars
                let labels = heldLabels + [row.label]
                let note = heldNote.isEmpty ? row.note : heldNote
                let isLast = i == script.rows.count - 1
                if chars.count < minCharsPerRun, !isLast {
                    heldChars = chars
                    heldLabels = labels
                    heldNote = note
                    continue
                }
                heldChars = []
                heldLabels = []
                heldNote = ""
                let label = labels.filter { !$0.isEmpty }.joined(separator: " and ")
                let sizes = chunkSizes(total: chars.count, maxPer: charsPerStop)
                var cursor = 0
                for size in sizes {
                    let chunk = Array(chars[cursor..<min(cursor + size, chars.count)])
                    cursor += size
                    guard !chunk.isEmpty else { continue }
                    out.append(ScriptRun(script: script,
                                         rowLabel: label,
                                         rowNote: note,
                                         chars: chunk,
                                         partCount: sizes.count))
                }
            }
        }
        var seen = Set<String>()
        return out.map { run in
            var flagged = run
            flagged.opensScript = seen.insert(run.script.id).inserted
            return flagged
        }
    }

    private static func scriptStop(id: String, legId: String, run: ScriptRun) -> Stop {
        Stop(id: id,
             legId: legId,
             kind: .script,
             title: run.script.name,
             subtitle: run.rowLabel.isEmpty || run.partCount > 1
                 ? run.chars.map(\.c).joined(separator: " ")
                 : run.rowLabel,
             index: 0,
             slotCount: min(11, max(6, run.chars.count + 5)),
             scriptId: run.script.id,
             rowLabel: run.rowLabel,
             characters: run.chars,
             isFirstScriptStop: run.opensScript)
    }

    // MARK: Situations

    /// Which phrases each leg's Read the room stop uses. Legs whose theme matches a phrase's
    /// intent get first refusal, so the food leg gets the restaurant scene where one exists.
    static func situationPlan(phrases: [AttributedPhrase]) -> [Int: [AttributedPhrase]] {
        guard !phrases.isEmpty else { return [:] }
        var pool = phrases
        var plan: [Int: [AttributedPhrase]] = [:]
        let scenesPerStop = 3
        let stops = min(spine.count, max(1, min(phrases.count, phrases.count / scenesPerStop + (phrases.count % scenesPerStop == 0 ? 0 : 1))))

        for legIndex in 0..<stops {
            let category = spine[legIndex].category
            var picked: [AttributedPhrase] = []
            let wanted = min(scenesPerStop, max(1, pool.count / max(1, stops - legIndex)))
            for _ in 0..<wanted {
                guard !pool.isEmpty else { break }
                let i = pool.firstIndex { matches($0.intent, category) } ?? 0
                picked.append(pool.remove(at: i))
            }
            if !picked.isEmpty { plan[legIndex] = picked }
        }
        return plan
    }

    // MARK: Sentences and grammar

    /// How many sentence stops a course gets, and which strings go on which leg.
    ///
    /// `min(6, usableStrings / 3)`, so the median course (13 strings) gets 4 and the richest are
    /// capped at 6. A course below three strings gets none, and nothing announces their absence.
    ///
    /// A string may only land on a leg that has already taught what it is made of. The old version
    /// fell back to "anything left in the pool" when the leg's own theme was exhausted, which put
    /// the Japanese for "I'm lost" on the directions leg while the word itself is taught on the
    /// emergency leg six stops later: the card showed it, the build then graded a word the learner
    /// had not met, and the route had no way of knowing.
    static func sentencePlan(strings: [UsableString],
                             supported: Bool,
                             phraseLegs: [String: Int] = [:]) -> [Int: [UsableString]] {
        guard supported, strings.count >= 3 else { return [:] }
        let stopCount = min(6, strings.count / 3)
        guard stopCount > 0 else { return [:] }

        // Legs 2, 4 and 6 first, because a sentence stop wants words behind it. The odd legs
        // fill in only once the pool is rich enough to reach them.
        let order = [1, 3, 5, 0, 2, 4, 6, 7]
        var plan: [Int: [UsableString]] = [:]
        var pool = strings
        for i in 0..<stopCount {
            let legIndex = order[i % order.count]
            let category = spine[legIndex].category
            var picked: [UsableString] = []
            for _ in 0..<3 {
                let eligible = pool.indices.filter { taughtBy(pool[$0], phraseLegs) <= legIndex }
                guard !eligible.isEmpty else { break }
                // The leg's own theme first, then anything else already behind the learner.
                let j = eligible.first { pool[$0].category == category } ?? eligible[0]
                picked.append(pool.remove(at: j))
            }
            if !picked.isEmpty { plan[legIndex] = picked }
        }
        return plan
    }

    /// The first leg whose sentence stop may use this string. A lexicon word is taught by the
    /// teaching stops of the leg carrying its category, and those run before that leg's sentence
    /// stop, so the same leg qualifies. A phrase is taught by Read the room, which is appended
    /// *after* the sentence stop, so its leg does not: the next one does. `spine.count` means
    /// never, which keeps an unassignable string off every sentence stop rather than on the wrong
    /// one.
    private static func taughtBy(_ s: UsableString, _ phraseLegs: [String: Int]) -> Int {
        if let phraseId = s.phraseId { return phraseLegs[phraseId].map { $0 + 1 } ?? spine.count }
        guard let category = s.category,
              let i = spine.firstIndex(where: { $0.category == category }) else { return spine.count }
        return i
    }

    /// Grammar stops, pack courses only. Points go on the leg their own `legHint` names, and
    /// anything unhinted is dealt round robin over the legs that have room.
    static func grammarPlan(pack: GrammarPack?) -> [Int: [GrammarPoint]] {
        guard let pack, !pack.points.isEmpty else { return [:] }
        var byLeg: [Int: [GrammarPoint]] = [:]
        var unhinted: [GrammarPoint] = []
        for point in pack.points {
            if let hint = point.legHint, let i = spine.firstIndex(where: { $0.category == hint }) {
                byLeg[i, default: []].append(point)
            } else {
                unhinted.append(point)
            }
        }
        // Legs 1, 3, 5 and 7 are where a grammar stop reads as a change of pace rather than a
        // third quiz in a row.
        let spread = [0, 2, 4, 6, 1]
        for (i, point) in unhinted.enumerated() {
            byLeg[spread[i % spread.count], default: []].append(point)
        }
        // Two points per stop keeps the stop under three minutes, and a fifth stop is the
        // realistic ceiling for a pack of eight or nine points.
        var out: [Int: [GrammarPoint]] = [:]
        var stops = 0
        for legIndex in byLeg.keys.sorted() {
            guard stops < 5, let points = byLeg[legIndex] else { continue }
            out[legIndex] = Array(points.prefix(2))
            stops += 1
        }
        return out
    }

    private static func matches(_ intent: PhraseIntent, _ category: LexCategory) -> Bool {
        switch category {
        case .greetings:  return intent == .greeting || intent == .farewell
        case .survival:   return intent == .thanks || intent == .apology || intent == .request
        case .numbers:    return intent == .money
        case .directions: return intent == .question
        case .food:       return intent == .food
        case .shopping:   return intent == .money
        case .time:       return intent == .question
        case .emergency:  return intent == .request
        // The eleven course-only categories can only come from an authored course, and the
        // authored path teaches no phrases at all, so there is no intent for them to match.
        default:          return false
        }
    }

    // MARK: Placement
    //
    // Shared by both paths for now, and deliberately not rewritten yet. It probes the last word of
    // each spine category and treats it as that category's hardest, which is a pure ordering
    // convention with no difficulty metadata behind it; an authored course has real CEFR levels and
    // should be placed against those instead. It stays correct in the meantime because `score`
    // credits a leg only when the probe it asked was actually asked and passed, so an authored
    // course whose legs the probes never touched simply credits nothing and unlocks leg one.

    enum PlacementDepth: Int, Hashable, CaseIterable {
        case none = 0, few = 8, some = 12

        var title: String {
            switch self {
            case .none: return "New to it"
            case .few:  return "I know a few words"
            case .some: return "I can get by"
            }
        }
        var copy: String {
            switch self {
            case .none: return "Start from hello."
            case .few:  return "We'll check what sticks, 8 quick questions."
            case .some: return "Let's find the right place to start, 12 questions."
            }
        }
    }

    /// One item per word leg, drawn from that leg's hardest words, in leg order. The twelve item
    /// version adds two glyph drills and two transliteration reads. No timer, no lives, and the
    /// player can bail out on any question.
    static func placement(for course: Course, depth: PlacementDepth) -> [Exercise] {
        guard depth != .none else { return [] }
        var rng = GameRandom("\(course.code)|placement|\(depth.rawValue)")
        var out: [Exercise] = []

        for spec in spine {
            let words = course.lexicon.words(in: spec.category)
            guard let word = words.last else { continue }
            if let ex = ExerciseFactory.wordToMeaning(word: word,
                                                     course: course,
                                                     tier: .learned,
                                                     idPrefix: "placement.\(spec.slug)",
                                                     rng: &rng) {
                out.append(ex)
            }
        }

        if depth == .some {
            if let script = course.scripts.first {
                let rows = script.rows
                if let first = rows.first?.chars.first,
                   let ex = ExerciseFactory.glyph(char: first, script: script, course: course,
                                                  reverse: false, tier: .learned,
                                                  idPrefix: "placement.g1", rng: &rng) {
                    out.append(ex)
                }
                if let late = rows.last?.chars.last,
                   let ex = ExerciseFactory.glyph(char: late, script: script, course: course,
                                                  reverse: true, tier: .learned,
                                                  idPrefix: "placement.g2", rng: &rng) {
                    out.append(ex)
                }
            }
            let readable = course.lexicon.words.filter(\.showsRoman)
            for (i, word) in readable.sampled(2, using: &rng).enumerated() {
                if let ex = ExerciseFactory.transliteration(word: word, course: course,
                                                           tier: .learned,
                                                           idPrefix: "placement.t\(i)", rng: &rng) {
                    out.append(ex)
                }
            }
            // Top up with vocabulary if the course has no script to test.
            while out.count < depth.rawValue {
                let pool = course.lexicon.words.filter { w in
                    !out.contains { $0.itemKeys.contains(ItemKey.word(w)) }
                }
                guard let word = pool.sampled(1, using: &rng).first,
                      let ex = ExerciseFactory.wordToMeaning(word: word, course: course,
                                                             tier: .learned,
                                                             idPrefix: "placement.x\(out.count)",
                                                             rng: &rng) else { break }
                out.append(ex)
            }
        }

        // Same guard as the stop builder: a placement question that shows its own answer is the
        // first thing a new learner meets, so it is the worst possible place to leak one.
        return Array(ExerciseFactory.dropCircular(out).prefix(depth.rawValue))
    }

    /// Credited legs are unlocked, not completed, and never more than five of the eight. Even a
    /// perfect run leaves shopping, time and emergency plus every checkpoint to play, because an
    /// expert opening a finished looking course is the worst possible first session.
    static let maxPlacementSkip = 5

    struct PlacementOutcome: Hashable {
        var creditedLegIds: [String] = []
        var seededWordIds: [String] = []
        var unlockedLegs: Int = 1
    }

    static func score(placement exercises: [Exercise], correct: Set<String>, course: Course) -> PlacementOutcome {
        var outcome = PlacementOutcome()
        let wordLegs = course.legs.filter { !$0.isPrologue && $0.category != nil }
        var credited = 0
        for leg in wordLegs {
            guard credited < maxPlacementSkip, let category = leg.category else { break }
            // Only the leg's own probe counts, which is the word `placement` actually asked. The
            // twelve item run tops up from the whole lexicon, and every word belongs to one of the
            // eight spine categories, so scoring the category as a whole made one missed bonus
            // word fail the leg it happened to land in and, through the break, every leg after it.
            guard let probe = course.lexicon.words(in: category).last else { break }
            let probeKey = ItemKey.word(probe)
            let asked = exercises.filter { $0.itemKeys.contains(probeKey) }
            guard !asked.isEmpty, asked.allSatisfy({ correct.contains($0.id) }) else { break }
            credited += 1
            outcome.creditedLegIds.append(leg.id)
            outcome.seededWordIds += course.lexicon.words(in: category).map(\.id)
        }
        outcome.unlockedLegs = credited + 1
        return outcome
    }

    // MARK: Helpers

    /// Even split with the larger chunks first. Ten words at four per stop gives 4, 3, 3 rather
    /// than 4, 4, 2, and a trailing chunk of one never happens.
    static func chunkSizes(total: Int, maxPer: Int) -> [Int] {
        guard total > 0, maxPer > 0 else { return [] }
        let n = max(1, Int(ceil(Double(total) / Double(maxPer))))
        let base = total / n
        let rem = total % n
        return (0..<n).map { base + ($0 < rem ? 1 : 0) }
    }

    /// The same even split, but into a fixed number of parts rather than a fixed part size, and
    /// empty parts are allowed. Japanese's fourteen katakana and kanji runs over the seven legs
    /// that may carry one gives 2,2,2,2,2,2,2; a course with a single script asks for zero and
    /// gets seven zeroes, so no leg carries an alphabet stop at all.
    static func blockSizes(total: Int, parts: Int) -> [Int] {
        guard parts > 0 else { return [] }
        guard total > 0 else { return Array(repeating: 0, count: parts) }
        let base = total / parts
        let rem = total % parts
        return (0..<parts).map { base + ($0 < rem ? 1 : 0) }
    }

    /// `2n` for two touches of each new word, plus the extras a stop can only build when the
    /// learner has something behind them.
    ///
    /// The old flat `2n + 4` assumed a match up, an odd one out or a cloze, and two closers were
    /// always available. Under the curriculum gate none of them are on the first teaching stop of
    /// a course: the match up wants three pairs and there are only four words in the world, the
    /// odd one out wants a word from a theme the route has not reached, and a closer wants a word
    /// whose ladder still has a rung left. Twelve slots there described a lesson the curriculum
    /// cannot honestly fill, and the stop reported itself two thirds empty for doing the right
    /// thing.
    static func teachingSlots(newWords: Int, known: Int) -> Int {
        var extras = 0
        if known >= 2 { extras += 1 }   // a match up: one new word and two already known
        if known >= 4 { extras += 2 }   // two closers, at the level the learner has earned
        if known >= 8 { extras += 1 }   // an odd one out, once a second theme exists to draw on
        return min(14, 2 * newWords + extras)
    }

    /// Two slots a word, floored at six so a checkpoint is still a checkpoint and capped at twelve
    /// so the ten word numbers leg does not run twenty items long. The floor is reached by the
    /// emergency leg, which carries exactly three words in all 119 lexicons; `mixed` covers the
    /// shortfall by asking a small leg's words twice rather than by padding the stop.
    static func checkpointSlots(words: Int) -> Int { min(12, max(6, words * 2)) }

    // MARK: Route migration

    /// Where every script stop used to live, mapped onto where it lives now.
    ///
    /// Stop ids are the keys of `CourseProgress.stops`, so moving the alphabet to the front moved
    /// somebody's ticks with it. Before this change the prologue held runs one and two and the
    /// rest were dealt round robin over the eight word legs, which put hiragana row three at
    /// `japanese.l1.c1`; it is now `japanese.l0.c3`, and without this map that cleared stop reads
    /// as never played while `japanese.l1.c1` reads as cleared and is actually katakana.
    ///
    /// Both layouts are pure functions of `scriptRuns`, so the run's index in that array is the
    /// identity that survives the move, and the map is exact rather than a guess at what looks
    /// similar. Empty for the 85 courses with no script, which is most of them.
    ///
    /// `route` is where the run now lives, read off the built legs rather than reconstructed. It
    /// is the difference between the two routes and the reason this needs to be told rather than
    /// to work it out: the phrasebook route deals a trailing run onto the eight category spine and
    /// calls it `japanese.l3.c2`, and the authored route deals it onto a unit leg and calls it
    /// `japanese.u02.script.2`. Rebuilding the spine layout from `scripts` alone assumed the first
    /// of those, which on an authored course produced two dozen addresses that are not stops on it
    /// at all, so a learner carried across the change had those ticks filed under an id nothing
    /// would ever read again.
    ///
    /// Without a route only the prologue half is claimed, and that half is safe on both routes for
    /// a reason rather than by luck: `buildAuthored` runs the phrasebook's own `prologueLeg`, so
    /// `<code>.l0.c<n>` means the same run whichever route the learner is on. The runs that landed
    /// on a word leg are left unmapped instead of guessed, because a missing entry costs a tick and
    /// a wrong one costs the tick *and* lies about where it went. Hand this the legs and every run
    /// is mapped exactly.
    static func legacyScriptStopIds(code: String,
                                    scripts: [WritingScript],
                                    route: [Leg] = []) -> [String: String] {
        let runs = scriptRuns(scripts)
        guard !runs.isEmpty else { return [:] }

        let prologueId = legId(code: code, slug: prologueSlug)

        var old = [String](repeating: "", count: runs.count)
        for i in 0..<min(2, runs.count) { old[i] = stopId(leg: prologueId, .script, i + 1) }
        if runs.count > 2 {
            var perLeg = [Int](repeating: 0, count: spine.count)
            for (offset, runIndex) in (2..<runs.count).enumerated() {
                let legIndex = offset % spine.count
                perLeg[legIndex] += 1
                old[runIndex] = stopId(leg: legId(code: code, slug: spine[legIndex].slug),
                                       .script, perLeg[legIndex])
            }
        }

        var new = [String](repeating: "", count: runs.count)
        if route.isEmpty {
            // The prologue only. Every course puts the whole of its first script there, in run
            // order, under the ids `prologueLeg` mints, so these resolve whichever route was built.
            let primary = min(runs.filter { $0.script.id == scripts.first?.id }.count, runs.count)
            for i in 0..<primary { new[i] = stopId(leg: prologueId, .script, i + 1) }
        } else {
            // Both builders emit their script stops in run order, prologue first and then leg by
            // leg, so walking the route is the same identity the array index already carries.
            for (i, id) in route.flatMap(\.stops).filter({ $0.kind == .script }).map(\.id).enumerated()
            where i < new.count {
                new[i] = id
            }
        }

        var map: [String: String] = [:]
        for i in runs.indices where !old[i].isEmpty && !new[i].isEmpty && old[i] != new[i] {
            map[old[i]] = new[i]
        }
        return map
    }

    private static func renumber(_ stop: Stop, index: Int, review: [String]) -> Stop {
        Stop(id: stop.id,
             legId: stop.legId,
             kind: stop.kind,
             title: stop.title,
             subtitle: stop.subtitle,
             index: index,
             slotCount: stop.slotCount,
             newWordIds: stop.newWordIds,
             reviewWordIds: review,
             scriptId: stop.scriptId,
             rowLabel: stop.rowLabel,
             characters: stop.characters,
             isFirstScriptStop: stop.isFirstScriptStop,
             phraseIds: stop.phraseIds,
             categories: stop.categories,
             stringIds: stop.stringIds,
             pointIds: stop.pointIds)
    }
}

extension String {
    /// Title case for a gloss without touching the rest of the string, which may be a phrase.
    var capitalizedFirst: String {
        guard let first else { return self }
        return String(first).uppercased() + dropFirst()
    }
}

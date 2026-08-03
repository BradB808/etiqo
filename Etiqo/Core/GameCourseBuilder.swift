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
    static let wordsPerStop = 4
    /// Characters per script stop. A row of six or fewer is never split: the Japanese gojuon is
    /// learned in rows of five and the existing character grid already makes that point.
    static let charsPerStop = 6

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
            let legId = "\(code).\(spec.slug)"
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
                scriptStops.append(scriptStop(id: "\(legId).c\(i + 1)", legId: legId, run: run))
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
                teaching.append(Stop(id: "\(legId).s\(i + 1)",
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
                stops.append(Stop(id: "\(legId).b1",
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
                stops.append(Stop(id: "\(legId).t1",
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
                stops.append(Stop(id: "\(legId).g1",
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
                stops.append(Stop(id: "\(legId).r1",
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
            stops.append(Stop(id: "\(legId).cp",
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
        let departureId = "\(code).departure"
        let departure = Stop(id: "\(departureId).s1",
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
        let legId = "\(code).l0"
        var stops: [Stop] = []

        if !runs.isEmpty {
            for (i, run) in runs.enumerated() {
                stops.append(scriptStop(id: "\(legId).c\(i + 1)", legId: legId, run: run))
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

        // No new writing system. Forty odd courses land here, and they do not get an empty
        // alphabet track: they get the sounds their spelling actually hides.
        //
        // All of them, not the first two stops' worth. An a to z drill for an English speaker is
        // an insult, but ñ, ä, ł and Vietnamese's tone marks are exactly what an English speaker
        // cannot read, and stopping after eight of Latvian's eleven left three letters the course
        // then used in words without ever having named them.
        if let variant = latinVariant, !variant.chars.isEmpty {
            let sizes = chunkSizes(total: variant.chars.count, maxPer: 4)
            var cursor = 0
            for (i, size) in sizes.enumerated() {
                let chunk = Array(variant.chars[cursor..<min(cursor + size, variant.chars.count)])
                cursor += size
                stops.append(Stop(id: "\(legId).x\(i + 1)",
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
        //
        // If a lexicon ever ships without tips there is nothing here worth a stop, and the course
        // goes straight to its first word rather than opening on a stop that fills a slot and
        // teaches nothing. That branch is the reason for the guard.
        guard !lexicon.pronunciationTips.isEmpty else { return nil }
        stops.append(Stop(id: "\(legId).x1",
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
        }
    }

    // MARK: Placement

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
    static func legacyScriptStopIds(code: String, scripts: [WritingScript]) -> [String: String] {
        let runs = scriptRuns(scripts)
        guard !runs.isEmpty else { return [:] }

        var old = [String](repeating: "", count: runs.count)
        for i in 0..<min(2, runs.count) { old[i] = "\(code).l0.c\(i + 1)" }
        if runs.count > 2 {
            var perLeg = [Int](repeating: 0, count: spine.count)
            for (offset, runIndex) in (2..<runs.count).enumerated() {
                let legIndex = offset % spine.count
                perLeg[legIndex] += 1
                old[runIndex] = "\(code).l\(legIndex + 1).c\(perLeg[legIndex])"
            }
        }

        var new = [String](repeating: "", count: runs.count)
        let primary = runs.filter { $0.script.id == scripts.first?.id }.count
        for i in 0..<primary { new[i] = "\(code).l0.c\(i + 1)" }
        var cursor = primary
        let blocks = [0] + blockSizes(total: runs.count - primary, parts: spine.count - 1)
        for (legIndex, size) in blocks.enumerated() {
            for i in 0..<size {
                new[cursor] = "\(code).l\(legIndex + 1).c\(i + 1)"
                cursor += 1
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

#if DEBUG
import Foundation

/// The course conformance harness: section 11 of `Research/GAME.md`, written as assertions.
///
/// Three of the 119 courses had ever been driven by hand. The other 116 were an assumption, and
/// this is what turns that assumption into a number. It answers one question per language: does
/// this course build, is every exercise it can produce actually answerable, and does it only ever
/// ask about material the route has already taught?
///
/// It used to sit beside `GameSelfCheck`, which walked the same 119 courses over the same three
/// tiers and reported a corpus wide aggregate instead of a per language verdict. Two harnesses
/// meant two definitions of a pass, and the four checks that were genuinely only in that one
/// (escalation ladders, string pool sanity, verbatim repeats, position bias) now live here. An
/// aggregate that says "0 failures" hides which of the 119 courses was actually walked; a list
/// that says PASS 119 times does not.
///
/// DEBUG only, and never on a normal launch: it builds 119 courses across three tiers and drives
/// a real `SessionEngine` over every stop, which is minutes of work.
///
///     SIMCTL_CHILD_ETIQO_GAME_SELFTEST=1 xcrun simctl launch <udid> com.etiqo.app
///
/// The report is printed and also written to the app's Documents directory as
/// `game-selftest.txt`, because a simulator run's stdout is not reliably readable from a script.
/// `SIMCTL_CHILD_ETIQO_GAME_SELFTEST_CODES=japanese,arabic,zulu` narrows it to a subset while
/// iterating; the codes are the keys of `lexicons.json` and of `courses-manifest.json`, which are
/// language names, not ISO codes.
enum GameSelfTest {

    /// Which of the eight required assertions a failure belongs to. Named rather than numbered in
    /// the output, because "structure" tells you where to look and "check 1" does not.
    enum Check: String, CaseIterable {
        case structure      // 1. the course builds, with a sane number of legs and stops
        case coverage       // 2. every stop fills its slots, nothing empty, nothing short
        case answerable     // 3. a correct answer exists, is offered, and is offered once
        case capability     // 4. no kind escapes the course's capability set
        case gap            // 5. no item tested twice inside the minimum gap
        case grading        // 6. the checker accepts the right answer and rejects a wrong one
        case grammarPack    // 7. grammar exercises only where a pack was actually loaded
        case persistence    // 8. a pre-game save file still decodes
        case curriculum     // 9. nothing is asked about before the route has taught it
        case escalation     // 10. an item's second touch in a stop sits above its first
        case stringPool     // 11. every shipped string is text the bundle actually contains
        case verbatim       // 12. no identical prompt with an identical option ordering
        case feasibility    // 13. the touches a stop asks for can legally fit in its length
        case positionBias   // 14. the correct answer is not biased toward one tap position
        case determinism    // 15. the same stop, built twice in one run, comes out identical
    }

    struct Failure {
        let check: Check
        let code: String
        let site: String
        let detail: String
        var line: String { "\(check.rawValue): \(site) \(detail)" }
    }

    struct CoverageSample {
        let site: String
        let graded: Int
        let slots: Int
        var fill: Double { slots == 0 ? 1 : Double(graded) / Double(slots) }
    }

    struct LanguageResult {
        let code: String
        let language: String
        var stops = 0
        var exercises = 0
        var graded = 0
        var hasPack = false
        var coverage: [CoverageSample] = []
        var failures: [Failure] = []
        var indexHistogram = [0, 0, 0, 0]
        var passed: Bool { failures.isEmpty }
    }

    struct Report {
        var results: [LanguageResult] = []
        /// Not attributable to one language: the persistence fixture, and anything that only
        /// makes sense across the whole corpus.
        var globalFailures: [Failure] = []
        var missingCodes: [String] = []
        /// Correct answer index over every four option question built, corpus wide. Position bias
        /// is only visible in aggregate, which is why it cannot be a per language check.
        var indexHistogram = [0, 0, 0, 0]

        var checked: Int { results.count }
        var passing: Int { results.filter(\.passed).count }
        var passed: Bool { globalFailures.isEmpty && missingCodes.isEmpty && passing == checked }
    }

    // MARK: Entry point

    @discardableResult
    static func run(content: ContentStore,
                    codes: [String]? = nil,
                    tiers: [ExerciseTier] = ExerciseTier.allCases) -> Report {
        var report = Report()

        // 8 first. A save file that no longer decodes is somebody's entire history, so if this
        // one fails the rest of the numbers are beside the point.
        report.globalFailures += persistenceFailures()
        report.globalFailures += testingUnlockFailures()

        // The corpus was exactly the keys of `lexicons.json`, because every course was built from
        // one. An authored course is keyed to a code some country lists and needs no lexicon
        // entry at all, so a course file for a code `lexicons.json` does not carry would have been
        // audited by nobody and reported as nothing, which is the one outcome a harness must never
        // produce. Both pilots happen to be in both, so today this union changes no number.
        let wanted = codes ?? Set(content.lexicons.keys)
            .union(content.courseManifest?.codes ?? []).sorted()
        for code in wanted {
            guard let course = LanguageCatalog.course(for: code, content: content) else {
                report.missingCodes.append(code)
                continue
            }
            report.results.append(audit(course, content: content, tiers: tiers))
        }
        for r in report.results {
            for (i, n) in r.indexHistogram.enumerated() { report.indexHistogram[i] += n }
        }
        report.globalFailures += positionBiasFailures(report.indexHistogram)
        return report
    }

    /// 14. Position bias. A learner who notices that the answer is rarely in slot four starts
    /// playing the layout rather than the language, so this is asserted over the whole corpus
    /// rather than sampled. Ten percent off uniform is the line: below that a run of 119 courses
    /// is just noise, above it there is a builder putting the answer somewhere.
    private static func positionBiasFailures(_ histogram: [Int]) -> [Failure] {
        let total = histogram.reduce(0, +)
        guard total > 0 else { return [] }
        let expected = Double(total) / 4
        return histogram.enumerated().compactMap { i, count in
            let drift = abs(Double(count) - expected) / expected
            guard drift > 0.10 else { return nil }
            return Failure(check: .positionBias, code: "-", site: "all courses",
                           detail: "index \(i) holds \(count) of \(total), \(Int(drift * 100))% off uniform")
        }
    }

    // MARK: One course

    private static func audit(_ course: Course,
                              content: ContentStore,
                              tiers: [ExerciseTier]) -> LanguageResult {
        var r = LanguageResult(code: course.code, language: course.language)
        r.hasPack = course.pack != nil
        var fails: [Failure] = []

        func fail(_ check: Check, _ site: String, _ detail: String) {
            fails.append(Failure(check: check, code: course.code, site: site, detail: detail))
        }

        // Which of the two content sources this route actually came from. Almost every assertion
        // below is the same either way; the handful that are not are the ones that were written
        // against fifty words in eight categories and have no meaning for a twelve unit course.
        let file = authoredFile(for: course, content: content)

        // Where a stop sits, in the words somebody fixing it would search for. A stop id names its
        // unit on the authored route and its leg ordinal on the phrasebook one, and neither says
        // which lesson it is, so the leg and the stop kind go in the message rather than being
        // looked up afterwards.
        let legTitles = Dictionary(course.legs.map { ($0.id, $0.title) }, uniquingKeysWith: { a, _ in a })
        func placement(_ stop: Stop) -> String {
            "\(stop.kind.rawValue) stop in \(stop.legId) \"\(legTitles[stop.legId] ?? stop.legId)\""
        }

        // 1. Structure.
        let legs = course.legs
        let stops = course.stops
        let minLegs = Limits.legFloor(authoredUnits: file?.units.count)
        if legs.count < minLegs {
            fail(.structure, course.code, "has \(legs.count) legs, expected at least \(minLegs)"
                 + (file == nil ? "" : " (one per authored unit, plus departure)"))
        }
        if stops.count < Limits.minStops {
            fail(.structure, course.code, "has \(stops.count) stops, expected at least \(Limits.minStops)")
        }
        for leg in legs where leg.stops.isEmpty {
            fail(.structure, leg.id, "leg has no stops")
        }
        let ids = stops.map(\.id)
        if Set(ids).count != ids.count {
            let dupes = Dictionary(grouping: ids, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted()
            fail(.structure, course.code, "duplicate stop ids: \(dupes.prefix(4).joined(separator: ", "))")
        }
        // Every word leg ends on its checkpoint, which is what unlocks the next one. A word leg
        // without one is a course that cannot be finished. The departure leg is the exception by
        // design: it is the final gate and has no leg after it to unlock.
        for leg in legs where !leg.isPrologue && !leg.stops.contains(where: { $0.kind == .departure }) {
            if leg.checkpointStop == nil { fail(.structure, leg.id, "word leg has no checkpoint") }
        }
        if !stops.contains(where: { $0.kind == .departure }) {
            fail(.structure, course.code, "no departure stop")
        }
        // The route migration, which is the other half of "a saved stop id still resolves". Every
        // address the alphabet-first remap points at has to be a stop that exists on this route,
        // and no two old stops may land on the same one, or a learner carried across it loses a
        // tick to an overwrite rather than to a move.
        let live = Set(ids)
        let remap = CourseBuilder.legacyScriptStopIds(code: course.code,
                                                      scripts: course.scripts,
                                                      route: course.legs)
        for (old, new) in remap.sorted(by: { $0.key < $1.key }) where !live.contains(new) {
            fail(.structure, course.code, "route migration sends \(old) to \(new), which is not a stop")
        }
        if Set(remap.values).count != remap.count {
            fail(.structure, course.code, "route migration sends two old stops to the same id")
        }

        // Determinism, because a course that reshuffles between two builds means a saved stop id
        // can stop resolving. Cheap enough to do on every course rather than a sampled few.
        if let again = LanguageCatalog.course(for: course.code, content: content),
           again.stops.map(\.id) != ids {
            fail(.structure, course.code, "second build produced a different stop order")
        }

        let countries = ExerciseFactory.countryLookup(course, content)
        let tips = ExerciseFactory.foreignTips(course, content)

        for tier in tiers {
            for stop in stops {
                let memory = seededMemory(for: stop, in: course, tier: tier)
                let exercises = ExerciseFactory.exercises(for: stop, in: course, tier: tier,
                                                          memory: memory,
                                                          countries: countries,
                                                          foreignTips: tips,
                                                          now: clock)
                r.stops += 1
                r.exercises += exercises.count
                let gradedCount = exercises.filter(\.isGraded).count
                r.graded += gradedCount
                let site = "\(stop.id)@\(tier.rawValue)"

                // 2. Coverage.
                if exercises.isEmpty {
                    fail(.coverage, site, "produced no exercises at all (\(placement(stop)))")
                    continue
                }
                if gradedCount == 0 {
                    fail(.coverage, site, "produced \(exercises.count) exercises,"
                         + " none of them graded (\(placement(stop)))")
                }
                // The planner is allowed to shorten a stop the gap rule cannot schedule, so an
                // exact slot match is not the assertion. What must hold is that a stop is still
                // a lesson: enough graded questions to be worth opening, and not a fraction of
                // what it advertised.
                r.coverage.append(CoverageSample(site: site, graded: gradedCount, slots: stop.slotCount))
                //
                // Both thresholds are deliberately the same for an authored course as for a
                // phrasebook one. Neither is a statement about where the content came from: a stop
                // with one graded question is not a lesson whoever wrote it, and `slotCount` is
                // what the *builder* advertised for this stop, so filling half of it means the
                // builder promised a length its own templates could not fill. Relaxing either for
                // authored content would turn a builder bug into a passing number.
                if gradedCount < Limits.minGraded {
                    fail(.coverage, site, "only \(gradedCount) graded questions, needs \(Limits.minGraded)"
                         + " (\(placement(stop)))")
                } else if Double(gradedCount) < Double(stop.slotCount) * Limits.minFill {
                    fail(.coverage, site, "filled \(gradedCount) of \(stop.slotCount) slots,"
                         + " under \(Int(Limits.minFill * 100))% (\(placement(stop)))")
                }

                for ex in exercises {
                    // 3. Answerable.
                    for detail in answerabilityFailures(ex) {
                        fail(.answerable, site, "\(ex.kind.rawValue) \(detail)")
                    }
                    // 4. Capability containment, with no exemptions. A kind the course never
                    // declared is a kind whose data may not be there.
                    if !course.capabilities.supports(ex.kind) {
                        fail(.capability, site, "emitted \(ex.kind.rawValue), absent from the capability set")
                    }
                    // 7. Grammar. These three read a pack and nothing else, so seeing one without
                    // a loaded pack means an exercise was built from data that was not reviewed.
                    if Limits.packOnlyKinds.contains(ex.kind), course.pack == nil {
                        fail(.grammarPack, site, "emitted \(ex.kind.rawValue) with no grammar pack loaded")
                    }
                }
                if stop.kind == .grammar, course.pack == nil {
                    fail(.grammarPack, site, "grammar stop exists with no grammar pack loaded")
                }

                // 5. Gap. The owner's complaint, and the reason this harness exists.
                for detail in gapFailures(exercises) { fail(.gap, site, detail) }

                // 6. Grading, over the real engine rather than a reimplementation of it.
                for detail in gradingFailures(course: course, stop: stop, tier: tier,
                                              exercises: exercises, memory: memory) {
                    fail(.grading, site, detail)
                }

                // 9. The curriculum gate. The one the owner found by playing.
                let gate = course.curriculum(at: stop)
                for detail in curriculumFailures(exercises, course: course, gate: gate) {
                    fail(.curriculum, site, detail)
                }

                // 10, 12, 13. Escalation, verbatim repeats and feasibility, folded in from the
                // harness this one replaced.
                for detail in escalationFailures(exercises) { fail(.escalation, site, detail) }
                for detail in verbatimFailures(exercises) { fail(.verbatim, site, detail) }
                for detail in feasibilityFailures(exercises) { fail(.feasibility, site, detail) }

                // 15. The same stop, built again from the same seed, in the same run. Every input
                // is re-derived rather than reused, the memory fixture included, so what is
                // asserted is that the seed is the only thing the build reads.
                let rebuilt = ExerciseFactory.exercises(
                    for: stop, in: course, tier: tier,
                    memory: seededMemory(for: stop, in: course, tier: tier),
                    countries: countries,
                    foreignTips: tips,
                    now: clock)
                for detail in determinismFailures(exercises, rebuilt) {
                    fail(.determinism, site, detail)
                }

                for ex in exercises {
                    guard let c = ex.choice, c.options.count == 4,
                          c.options.indices.contains(c.correctIndex) else { continue }
                    r.indexHistogram[c.correctIndex] += 1
                }
            }
        }

        // 11. The string pool. Per course rather than per stop: it is a property of the bundle,
        // and asserting it once per stop per tier said the same thing four hundred times.
        for detail in stringPoolFailures(course, authored: file) { fail(.stringPool, course.code, detail) }

        r.failures = fails
        return r
    }

    private enum Limits {
        /// Eight word legs plus the sounds and script prologue. A course that lost one lost a
        /// category of vocabulary with it.
        static let minLegs = 8

        /// The same assertion for a route that has no eight category spine to lose.
        ///
        /// COURSES.md section 6.1 builds one leg per authored unit plus the departure leg, and the
        /// prologue in front of them when the language has a script. So the expectation is derived
        /// from the file rather than fixed: a three unit probe legitimately has five legs and a
        /// twelve unit course has fourteen, and holding either to eight tests the phrasebook's
        /// shape instead of this one.
        ///
        /// Deriving it rather than lowering it is what keeps this a real check. `units + 1` fails
        /// the moment the builder drops a unit on the floor, which is the authored equivalent of
        /// the lost category the constant was written to catch, and it is a tighter net than 8
        /// ever was. The prologue is not counted: a Latin script course with no `scriptIds` has
        /// none, and demanding one would fail every course that needs no alphabet.
        static func legFloor(authoredUnits: Int?) -> Int {
            guard let authoredUnits else { return minLegs }
            return authoredUnits + 1
        }

        /// Section 3.4's floor. Below this the path is not a route, it is a list.
        static let minStops = 20
        /// Fewer graded questions than this is not a lesson, whatever the stop advertised.
        static let minGraded = 4
        /// How much of the advertised slot count a stop must actually fill. Not 100%: the planner
        /// is allowed, and required, to shorten a stop whose bill the minimum gap cannot legally
        /// schedule. Two thirds is the line between "the gap trimmed a touch" and "the template
        /// could not fill the stop it asked for".
        static let minFill = 0.66
        /// Built only from a validated pack. Everything else in the grammar track runs off the
        /// lexicon note or a shipped string, which every course has.
        static let packOnlyKinds: Set<ExerciseKind> = [.formChoice, .orderFix, .patternSwap]

        /// Four is the design's default. The culture beats and the register question are built
        /// from deliberately smaller pools, and the spec says so, so they are held to three.
        /// Order fix is held to three for a different reason: its options are the adjacent pairs
        /// of a shipped string, so a fourth option would have to be a word order nobody wrote.
        static func minOptions(for kind: ExerciseKind) -> Int {
            switch kind {
            case .situationSay, .situationDo, .borders, .registerChoice, .orderFix: return 3
            default: return 4
            }
        }
    }

    /// The one clock the whole run reads. A frozen instant, not `Date()`.
    ///
    /// This is the fix for a harness that gave two answers off one binary: 10149 Spanish exercises
    /// on one launch and 10148 on the next. The fixture below used to stamp `lastReviewed` with
    /// `Date()` *per item*, and the factory then read `Date()` again for its own `now`, so an
    /// item's mastery was `exp(-(daysAgo + noise) / strength)` where the noise was however many
    /// microseconds had passed between seeding that key and building the stop.
    ///
    /// The noise is far too small to move an item across a demand threshold, and that is exactly
    /// why it was so hard to see. What it moves is *ties*. `daysAgo` is one of 60 whole numbers and
    /// `strength` one of five rungs, so hundreds of the keys in a 297 word course share a mastery
    /// to the bit, and the factory sorts by mastery with no secondary key in six places
    /// (`GameExerciseFactory.wordFiller`, the script and checkpoint bills, the departure bill, and
    /// `closers`), several of which then take a `prefix`. With clock noise on top, two keys land in
    /// the same microsecond on one launch and in different ones on the next, the tie order flips,
    /// a different word reaches the `prefix`, and one exercise in ten thousand exists or does not.
    ///
    /// Frozen, every mastery is `exp(-daysAgo / strength)` exactly: ties are exact ties and the
    /// sort resolves them the same way every time. The date itself is arbitrary and only has to
    /// stay put, so it is written as an absolute instant rather than derived from anything.
    private static let clock = Date(timeIntervalSince1970: 1_700_000_000)

    /// A plausible mid-course memory state. Every item at the floor would take the same branch
    /// through the factory every time and leave the strength aware paths untested.
    ///
    /// The elapsed time matters as much as the strength, and getting it wrong quietly weakens the
    /// whole run: a day since review puts every item above 0.8 mastery whatever its strength, the
    /// factory correctly declines to re-drill what the learner plainly knows, and the harness then
    /// reads its own unrealistic fixture as a coverage bug. Spreading the last review over two
    /// months gives the range a real course has.
    ///
    /// A pure function of the seed, which is what makes the rebuild in check 15 an assertion
    /// rather than a coincidence: it re-derives this fixture rather than reusing the dictionary,
    /// so the fixture is inside what is being proved deterministic.
    private static func seededMemory(for stop: Stop, in course: Course, tier: ExerciseTier) -> [String: ItemMemory] {
        guard tier != .learned else { return [:] }
        var out: [String: ItemMemory] = [:]
        var rng = GameRandom("selftest|\(course.code)|\(stop.id)|\(tier.rawValue)")
        for key in course.allItemKeys {
            let strength = ItemMemory.ladder[Int(rng.next() % UInt64(ItemMemory.ladder.count))]
            let daysAgo = Double(rng.next() % 60)
            out[key] = ItemMemory(strength: strength,
                                  lastReviewed: clock.addingTimeInterval(-daysAgo * 86_400))
        }
        return out
    }

    // MARK: 3. Answerability

    /// Everything that has to be true for a learner to be able to get this exercise right.
    private static func answerabilityFailures(_ ex: Exercise) -> [String] {
        var out: [String] = []
        switch ex.content {
        case .choice(let c):
            if c.options.isEmpty {
                out.append("has no options")
                break
            }
            if !c.options.indices.contains(c.correctIndex) {
                out.append("correctIndex \(c.correctIndex) is outside \(c.options.count) options")
            }
            if c.options.count < Limits.minOptions(for: ex.kind) {
                out.append("offers \(c.options.count) options, needs \(Limits.minOptions(for: ex.kind))")
            }
            if c.prompt.display.isEmpty && c.prompt.instruction.isEmpty {
                out.append("has an empty prompt")
            }
            if c.options.contains(where: { $0.text.trimmed.isEmpty }) {
                out.append("has an empty option")
            }
            // Two options that read the same make the question unanswerable even when one of
            // them is flagged correct. Spelling choice is the one honest exception: its options
            // differ only by diacritic, which is exactly what normalisation folds away.
            if ex.kind != .spellingChoice {
                let texts = c.options.map { AnswerChecker.normalise($0.text) }
                if Set(texts).count != texts.count {
                    out.append("repeats an option: \(duplicate(in: texts) ?? "?")")
                }
            } else {
                let raw = c.options.map(\.text)
                if Set(raw).count != raw.count { out.append("repeats a spelling verbatim") }
            }
            if Set(c.options.map(\.id)).count != c.options.count {
                out.append("repeats an option id, so the tap cannot be resolved")
            }
        case .tiles(let t):
            if t.solution.isEmpty { out.append("has an empty solution") }
            if t.tiles.isEmpty { out.append("has no tiles") }
            let byId = Set(t.tiles.map(\.id))
            for id in t.solution where !byId.contains(id) {
                out.append("solution references tile \(id), which is not in the tray")
            }
            if t.tiles.count < t.solution.count { out.append("has fewer tiles than solution slots") }
            if t.answer.trimmed.isEmpty { out.append("has an empty answer") }
            // The single assertion that matters: laying the solution out wins.
            if !t.solution.isEmpty, !AnswerChecker.tilesMatch(t.solution, solution: t.solution, tiles: t.tiles) {
                out.append("the solution itself does not grade as correct")
            }
        case .typed(let t):
            if t.answer.trimmed.isEmpty { out.append("has an empty answer") }
            if AnswerChecker.check(typed: t.answer, against: t.answer,
                                   alternatives: t.alternatives,
                                   confusables: t.confusables) != .exact {
                out.append("the answer \"\(t.answer)\" is not accepted by the checker")
            }
        case .match(let m):
            if m.pairs.count < 2 { out.append("has \(m.pairs.count) pairs") }
            let pairIds = Set(m.pairs.map(\.id))
            if Set(m.leftOrder) != pairIds { out.append("left column is not a permutation of the pairs") }
            if Set(m.rightOrder) != pairIds { out.append("right column is not a permutation of the pairs") }
            if m.pairs.contains(where: { $0.english.trimmed.isEmpty || $0.native.trimmed.isEmpty }) {
                out.append("has a pair with an empty side")
            }
            // Two pairs sharing an English gloss give the learner two right answers and one of
            // them is scored wrong.
            let glosses = m.pairs.map { AnswerChecker.normalise($0.english) }
            if Set(glosses).count != glosses.count { out.append("two pairs share a gloss") }
        case .present(let c):
            if c.native.trimmed.isEmpty && c.english.trimmed.isEmpty { out.append("card is blank") }
        case .scriptRow(let row):
            if row.chars.isEmpty { out.append("script row has no characters") }
        }
        return out
    }

    /// What the gap rule protects. Normally the item keys, but the sounds prologue and the two
    /// culture beats carry none on purpose (their content is the letter or the scene, not a word
    /// in the memory model). The owner's rule still applies to them, so they are identified by
    /// the question they ask instead of by a key they do not have.
    private static func identity(_ ex: Exercise) -> [String] {
        if !ex.itemKeys.isEmpty { return ex.itemKeys }
        switch ex.content {
        case .choice(let c):    return ["q:\(ex.kind.rawValue)|\(c.prompt.display)|\(c.correct.text)"]
        case .tiles(let t):     return ["q:\(ex.kind.rawValue)|\(t.answer)"]
        case .typed(let t):     return ["q:\(ex.kind.rawValue)|\(t.answer)"]
        case .match(let m):     return ["q:\(ex.kind.rawValue)|\(m.pairs.map(\.native).joined(separator: "+"))"]
        case .present, .scriptRow: return []
        }
    }

    private static func duplicate(in texts: [String]) -> String? {
        var seen = Set<String>()
        for t in texts where !seen.insert(t).inserted { return t }
        return nil
    }

    // MARK: 5. Minimum gap

    private static func gapFailures(_ exercises: [Exercise]) -> [String] {
        var out: [String] = []
        var lastGraded: [String: Int] = [:]
        var lastCard: [String: Int] = [:]
        for (i, ex) in exercises.enumerated() {
            guard ex.isGraded else {
                for key in identity(ex) + ex.itemKeys { lastCard[key] = i }
                continue
            }
            for key in identity(ex) {
                if let last = lastGraded[key], i - last < SessionPlanner.minGap {
                    out.append("\(key) graded at \(last) and again at \(i), gap \(i - last) < \(SessionPlanner.minGap)")
                }
                // The owner's exact example: the card that shows the word, then the question
                // that asks what it means, back to back.
                if let card = lastCard[key], i - card < ExerciseFactory.cardGap {
                    out.append("\(key) shown at \(card) and asked at \(i), gap \(i - card) < \(ExerciseFactory.cardGap)")
                }
                lastGraded[key] = i
            }
        }
        return out
    }

    // MARK: 6. Grading

    /// Drives the real `SessionEngine`, because the thing worth asserting is that the app's own
    /// answer path accepts the right answer, not that a copy of it in the test does.
    private static func gradingFailures(course: Course,
                                        stop: Stop,
                                        tier: ExerciseTier,
                                        exercises: [Exercise],
                                        memory: [String: ItemMemory]) -> [String] {
        var out: [String] = []

        let engine = SessionEngine(course: course, stop: stop, tier: tier, kind: .stop,
                                   exercises: exercises, memory: memory, now: clock)
        var guardRail = 0
        while !engine.isFinished, guardRail < SessionEngine.hardCap * 4 {
            guardRail += 1
            guard let ex = engine.current else { break }
            guard ex.isGraded else { engine.advance(); continue }
            switch ex.content {
            case .choice(let c):
                let feedback = engine.answer(optionIndex: c.correctIndex)
                if !feedback.isCorrect {
                    out.append("\(ex.kind.rawValue) rejected its own correct option")
                }
            case .tiles(let t):
                let feedback = engine.answer(tiles: t.solution)
                if !feedback.isCorrect {
                    out.append("\(ex.kind.rawValue) rejected its own solution")
                }
            case .typed(let t):
                let feedback = engine.answer(text: t.answer)
                if !feedback.isCorrect {
                    out.append("\(ex.kind.rawValue) rejected its own answer \"\(t.answer)\"")
                }
            case .match(let m):
                _ = engine.finishMatch(cleanKeys: Set(m.pairs.map(\.itemKey)), misTaps: 0, seconds: 4)
            case .present, .scriptRow:
                break
            }
            engine.advance()
        }
        if !engine.isFinished {
            out.append("session did not finish after \(guardRail) answers")
        }

        // And the other half of the assertion: a plausible wrong answer has to be rejected.
        // Plausible means one of the distractors the exercise itself offered, or another real
        // word from the same course, never a string nobody would ever type.
        for ex in exercises where ex.isGraded {
            let probe = SessionEngine(course: course, stop: stop, tier: tier, kind: .stop,
                                      exercises: [ex], memory: memory, now: clock)
            switch ex.content {
            case .choice(let c):
                guard c.options.count > 1, c.options.indices.contains(c.correctIndex) else { break }
                let wrong = c.correctIndex == 0 ? 1 : 0
                if probe.answer(optionIndex: wrong).isCorrect {
                    out.append("\(ex.kind.rawValue) accepted distractor \"\(c.options[wrong].text)\"")
                }
            case .typed(let t):
                guard let wrong = plausibleWrongTyping(for: t, in: course) else { break }
                if probe.answer(text: wrong).isCorrect {
                    out.append("\(ex.kind.rawValue) accepted \"\(wrong)\" for \"\(t.answer)\"")
                }
            case .tiles(let t):
                guard t.solution.count > 1 else { break }
                let scrambled = Array(t.solution.reversed())
                // A palindrome under the tile texts is genuinely the same answer, so it is not a
                // wrong answer to reject.
                guard !AnswerChecker.tilesMatch(scrambled, solution: t.solution, tiles: t.tiles) else { break }
                if probe.answer(tiles: scrambled).isCorrect {
                    out.append("\(ex.kind.rawValue) accepted the solution in reverse")
                }
            case .match, .present, .scriptRow:
                break
            }
        }
        return out
    }

    /// Another word this very course teaches, far enough from the answer that the one-character
    /// slip rule does not, correctly, forgive it.
    private static func plausibleWrongTyping(for t: TypedExercise, in course: Course) -> String? {
        let targets = ([t.answer] + t.alternatives).map(AnswerChecker.normalise)
        for word in course.lexicon.words {
            let candidate = TileSplit.typeTarget(word)
            let n = AnswerChecker.normalise(candidate)
            guard !n.isEmpty, !targets.contains(n) else { continue }
            guard targets.allSatisfy({ AnswerChecker.levenshtein(n, $0) > 1 }) else { continue }
            return candidate
        }
        return nil
    }

    // MARK: 9. The curriculum gate

    /// Everything the learner is legitimately able to read at this point on the route, indexed the
    /// way the checks below need it.
    ///
    /// Built once per stop rather than per exercise: a course with fifty words, a hundred strings
    /// and a script produces a few thousand entries, and rebuilding that for every option of every
    /// question turned a two minute run into a twenty minute one.
    private struct Legible {
        var displays: Set<String> = []
        var tilePieces: Set<String> = []
    }

    private static func legible(_ course: Course, _ gate: Curriculum) -> Legible {
        var out = Legible()

        func display(_ s: String) {
            let key = AnswerChecker.normalise(s)
            if !key.isEmpty { out.displays.insert(key) }
        }
        func piece(_ s: String) {
            let key = AnswerChecker.normalise(s)
            if !key.isEmpty { out.tilePieces.insert(key) }
        }

        for word in course.lexicon.words where gate.teaches(word: word) {
            display(word.native)
            display(word.roman)
            piece(word.native)
            piece(word.roman)
            for part in TileSplit.split(word)?.parts ?? [] { piece(part) }
        }
        for phrase in course.phrases where gate.teaches(phrase: phrase.id) {
            display(phrase.phrase.native)
            display(phrase.phrase.roman)
            for token in phrase.phrase.native.split(separator: " ") { piece(String(token)) }
        }
        for s in course.capabilities.strings where gate.teaches(string: s.id) {
            display(s.display)
            display(s.native ?? "")
            for token in s.tokens { piece(token) }
        }
        for c in gate.chars {
            display(c)
            piece(c)
        }
        // A pack's own frames and forms are reviewed text attached to a grammar point, and the
        // point's card is what teaches them. Only the points already reached count.
        if let pack = course.pack {
            for point in pack.points where gate.teaches(point: point.id) {
                for pattern in pack.patterns(for: point.id) {
                    for token in pattern.frameTokens where !token.contains(GrammarPattern.slotToken) {
                        piece(token)
                    }
                }
                for form in pack.forms(for: point.id) {
                    for variant in form.variants { display(variant.native); piece(variant.native) }
                }
            }
        }
        return out
    }

    /// What a graded exercise puts in front of the learner, resolved back to the items the course
    /// either has or has not taught yet.
    ///
    /// Resolved by option id, never by reading the text on screen. Every builder stamps its options
    /// with the id of the thing they came from (`LexWord.id`, `ScriptChar.id`, `tok:<token>`, the
    /// phrase key), so the mapping is exact. Matching on text would be a guess, and a guess inside
    /// a harness is worse than no harness: it reports green for the wrong reason.
    ///
    /// What deliberately does *not* count as a violation, decided rather than overlooked:
    ///
    ///   * Ungraded cards. A present card, a script row and a grammar note are how teaching
    ///     happens; a stop's own card for a word is what makes that word taught inside that stop.
    ///   * English on screen. A gloss, a pronunciation tip, a lexicon note, a country's greeting
    ///     custom and a pack's teach line are not items in the learner's target language, and the
    ///     owner's rule names words, tokens, characters and grammar points.
    ///   * A misspelling manufactured as a distractor by `spellingChoice`. It is not a word the
    ///     course could ever teach; what is checked there is that the *right* spelling belongs to
    ///     a word already taught.
    private static func curriculumFailures(_ exercises: [Exercise],
                                           course: Course,
                                           gate: Curriculum) -> [String] {
        var out: [String] = []
        let readable = legible(course, gate)
        let chars = Dictionary(
            (course.scripts.flatMap { $0.rows.flatMap(\.chars) }
             + (course.latinVariant?.chars ?? [])).map { ($0.id, $0) },
            uniquingKeysWith: { a, _ in a })

        for ex in exercises where ex.isGraded {
            let where_ = ex.kind.rawValue

            // The keys the exercise says it grades.
            for key in ex.itemKeys {
                switch ItemKey.kind(of: key) {
                case .word:
                    if let id = ItemKey.wordId(from: key), !gate.teaches(word: id) {
                        out.append("\(where_) grades untaught word \(id)")
                    }
                case .character:
                    let parts = key.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
                    if parts.count == 3, !gate.teaches(char: String(parts[2])) {
                        out.append("\(where_) grades untaught character \(parts[2])")
                    }
                case .string:
                    if !gate.teaches(string: key) {
                        out.append("\(where_) grades untaught string \(key)")
                    }
                case .grammar:
                    if let id = ItemKey.pointId(from: key), !gate.teaches(point: id) {
                        out.append("\(where_) grades untaught grammar point \(id)")
                    }
                case .phrase:
                    if !gate.teaches(phrase: key) {
                        out.append("\(where_) grades untaught phrase \(key)")
                    }
                case .tip:
                    break
                case .unknown:
                    // Silence here would be the worst possible failure: an unrecognised prefix
                    // means this audit cannot vouch for the key, and passing it reads as proof the
                    // gate holds. Anything added to `ItemKey.Kind` has to be given a rule above
                    // before it can be graded.
                    out.append("\(where_) grades a key this audit does not understand: \(key)")
                }
            }

            // Every token of a sentence, cloze or order fix, correct answer and prompt alike.
            switch ex.detail {
            case .cloze(let d):
                for token in d.tokens where !gate.teaches(token: token) {
                    out.append("\(where_) prompt holds untaught token \"\(token)\"")
                }
            case .orderFix(let d):
                for token in d.correctTokens where !gate.teaches(token: token) {
                    out.append("\(where_) prompt holds untaught token \"\(token)\"")
                }
            case .sentence(let d):
                for token in d.tokens where !gate.teaches(token: token) {
                    out.append("\(where_) prompt holds untaught token \"\(token)\"")
                }
            case nil:
                break
            }

            switch ex.content {
            case .choice(let c):
                for option in c.options {
                    if let word = course.word(option.id) {
                        if !gate.teaches(word: word) {
                            out.append("\(where_) offers untaught word \(word.native) (\(word.english))")
                        }
                    } else if option.id.hasPrefix("tok:") {
                        let token = String(option.id.dropFirst(4))
                        if !gate.teaches(token: token) {
                            out.append("\(where_) offers untaught token \"\(token)\"")
                        }
                    } else if let phrase = course.phrase(option.id) {
                        if !gate.teaches(phrase: phrase.id) {
                            out.append("\(where_) offers untaught phrase \(phrase.phrase.native)")
                        }
                    } else if let char = chars[option.id] {
                        if !gate.teaches(char: char) {
                            out.append("\(where_) offers untaught character \(char.c)")
                        }
                    }
                }
                // Native text the learner has to parse before they can answer at all. A prompt is
                // not a card: nothing on this screen teaches what it says.
                if c.prompt.isNativeDisplay, ex.detail == nil,
                   !readable.displays.contains(AnswerChecker.normalise(c.prompt.display)) {
                    out.append("\(where_) prompt shows untaught native text \"\(c.prompt.display)\"")
                }
                // Spelling choice carries no item key and its distractors are misspellings that
                // resolve to nothing, so the one thing worth asserting is asserted by hand: the
                // right answer has to be a word the route has already put on screen.
                if ex.kind == .spellingChoice,
                   !readable.displays.contains(AnswerChecker.normalise(c.correct.text)) {
                    out.append("spellingChoice asks how to spell \"\(c.correct.text)\", which is untaught")
                }

            case .tiles(let t):
                // A tile with no letters in it is punctuation carried verbatim from the shipped
                // string, the same exemption `Curriculum.teaches(token:)` makes.
                for tile in t.tiles {
                    let key = AnswerChecker.normalise(tile.text)
                    if !key.isEmpty, !readable.tilePieces.contains(key) {
                        out.append("\(where_) tray holds untaught tile \"\(tile.text)\"")
                    }
                }

            case .match(let m):
                for pair in m.pairs {
                    switch ItemKey.kind(of: pair.itemKey) {
                    case .word:
                        if let id = ItemKey.wordId(from: pair.itemKey), !gate.teaches(word: id) {
                            out.append("matchPairs holds untaught word \(id)")
                        }
                    case .character:
                        if !gate.teaches(char: pair.native) {
                            out.append("matchPairs holds untaught character \(pair.native)")
                        }
                    default:
                        break
                    }
                }

            case .typed, .present, .scriptRow:
                break
            }
        }
        // One line per distinct violation. A stop that repeats the same untaught word in four
        // questions is one bug, and printing it four times buries the next one.
        var seen = Set<String>()
        return out.filter { seen.insert($0).inserted }
    }

    // MARK: 10. Escalation

    /// An item's second touch in a stop has to sit above its first. Set items hold the gap ledger
    /// for every key they carry but are not a rung on anybody's ladder, so they are excluded.
    private static func escalationFailures(_ exercises: [Exercise]) -> [String] {
        var byKey: [String: [Demand]] = [:]
        for ex in exercises where ex.isGraded && !ex.kind.isSetItem {
            for key in ex.itemKeys { byKey[key, default: []].append(ex.kind.demand) }
        }
        var out: [String] = []
        for (key, demands) in byKey.sorted(by: { $0.key < $1.key }) where demands.count > 1 {
            for i in 1..<demands.count where demands[i] <= demands[i - 1] {
                out.append("\(key) went D\(demands[i - 1].rawValue) then D\(demands[i].rawValue)")
            }
        }
        return out
    }

    // MARK: 12. Verbatim repeats

    /// The identical prompt with the identical option ordering, twice in one stop. That is what
    /// made a requeue teach a tap position rather than a word. Two questions about different
    /// letters may legitimately offer the same four descriptions, so the signature includes the
    /// prompt and the items as well as the options.
    private static func verbatimFailures(_ exercises: [Exercise]) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for (i, ex) in exercises.enumerated() {
            guard ex.isGraded, !ex.itemKeys.isEmpty, let c = ex.choice else { continue }
            let signature = "\(ex.kind.rawValue)|\(c.prompt.display)|"
                + ex.itemKeys.sorted().joined(separator: ",") + "|"
                + c.options.map(\.id).joined(separator: ">")
            if !seen.insert(signature).inserted {
                out.append("identical \(ex.kind.rawValue) prompt and option ordering repeated at \(i)")
            }
        }
        return out
    }

    // MARK: 13. Feasibility

    /// A stop that cannot be scheduled should have been shortened, not silently degraded, so the
    /// arithmetic is asserted rather than trusted. The length the gap has to fit into is every
    /// item, cards included, because a card is a slot.
    private static func feasibilityFailures(_ exercises: [Exercise]) -> [String] {
        var counts: [String: Int] = [:]
        for ex in exercises where ex.isGraded {
            for key in ex.itemKeys { counts[key, default: 0] += 1 }
        }
        guard let most = counts.values.max(), most > 1,
              (most - 1) * SessionPlanner.minGap + 1 > exercises.count else { return [] }
        return ["an item is touched \(most) times across \(exercises.count) items, which the gap cannot schedule"]
    }

    // MARK: 15. Determinism

    /// One stop, built twice off the same seed inside one run, compared item by item.
    ///
    /// This check exists because the harness itself drifted and nothing in the harness noticed:
    /// two runs off one binary reported 10149 and 10148 Spanish exercises, and the report gave no
    /// way to tell which number was the true one. Every other figure here is a measurement only if
    /// the build is a function of the seed, so that has to be asserted rather than assumed, and a
    /// count that moves by one is worth catching precisely because the next thing to move that way
    /// will be a verdict.
    ///
    /// Compared with `==` rather than on a summary of the two lists, because `Exercise` is
    /// `Hashable` over everything it carries and a hand written comparison would only ever assert
    /// the fields whoever wrote it thought of. The signature is for the message, not the verdict.
    private static func determinismFailures(_ first: [Exercise], _ second: [Exercise]) -> [String] {
        if first.count != second.count {
            return ["rebuilt as \(second.count) exercises, was \(first.count)"]
        }
        for (i, pair) in zip(first, second).enumerated() where pair.0 != pair.1 {
            // Only the first divergence. Everything after it is downstream of the same cause, and
            // a stop that reports twelve differences reads as twelve bugs.
            return ["exercise \(i) rebuilt differently:"
                    + " \(signature(pair.0)) then \(signature(pair.1))"]
        }
        return []
    }

    /// Enough of an exercise to say what changed, in one line somebody can search the code for.
    private static func signature(_ ex: Exercise) -> String {
        var parts = [ex.id, ex.kind.rawValue, ex.itemKeys.joined(separator: ",")]
        switch ex.content {
        case .choice(let c):
            parts.append("\"\(c.prompt.display)\"")
            parts.append(c.options.map(\.id).joined(separator: ">"))
            parts.append("correct \(c.correctIndex)")
        case .tiles(let t):
            parts.append("\"\(t.answer)\"")
            parts.append(t.tiles.map(\.id).joined(separator: ">"))
        case .typed(let t):
            parts.append("\"\(t.answer)\"")
        case .match(let m):
            parts.append(m.leftOrder.joined(separator: ">"))
            parts.append(m.rightOrder.joined(separator: ">"))
        case .present(let c):
            parts.append("\"\(c.native.nonEmpty ?? c.english)\"")
        case .scriptRow(let r):
            parts.append(r.chars.map(\.c).joined(separator: ">"))
        }
        return parts.filter { !$0.isEmpty }.joined(separator: " ")
    }

    // MARK: Which content source built this route

    /// The course file this route was actually built from, or nil when it came from the fifty word
    /// phrasebook.
    ///
    /// Asked of the built course rather than of `Resources`. `LanguageCatalog` falls through to the
    /// phrasebook route when a file decodes but cannot be turned into a path, and a course that
    /// fell through has to be held to the phrasebook's shape whatever is sitting on disk. One leg
    /// per unit is what the authored path builds and its leg ids are minted from the unit ids, so a
    /// leg carrying a unit id is the evidence.
    ///
    /// One match is enough on purpose. Requiring all of them would make a builder that dropped a
    /// unit look like a phrasebook course, and the harness would then report the wrong failure for
    /// the one bug this is most useful for finding.
    private static func authoredFile(for course: Course, content: ContentStore) -> CourseFile? {
        guard let file = content.authoredCourse(course.code), !file.units.isEmpty else { return nil }
        let legIds = Set(course.legs.map(\.id))
        let built = file.units.contains { legIds.contains(CourseBuilder.legId(code: course.code, slug: $0.id)) }
        return built ? file : nil
    }

    // MARK: 11. The string pool

    /// Every string this course's own resource files literally contain, split by which of the two
    /// forms a display is drawn from.
    ///
    /// Built once per course. The check compares 627 displays against 297 words on Spanish, and a
    /// linear scan per display turned a per-course property into a nested loop.
    private struct ShippedText {
        var native: Set<String> = []
        var roman: Set<String> = []

        mutating func add(native n: String, roman r: String) {
            if !n.isEmpty { native.insert(n) }
            if !r.isEmpty { roman.insert(r) }
        }

        /// Verbatim, never normalised. The whole point is that the string on screen is the string
        /// a human typed into a resource file, and a comparison that folds case, diacritics and
        /// punctuation away would pass text nobody wrote.
        func contains(_ display: String, romanised: Bool) -> Bool {
            romanised ? roman.contains(display) : native.contains(display)
        }
    }

    private static func shippedText(_ course: Course, authored: CourseFile?) -> ShippedText {
        var out = ShippedText()
        for word in course.lexicon.words { out.add(native: word.native, roman: word.roman) }
        for phrase in course.phrases { out.add(native: phrase.phrase.native, roman: phrase.phrase.roman) }
        // The third source, and the reason this check read 885 failures against two courses that
        // ship almost nothing but authored text: a sentence lives in `course-<code>.json`, which
        // the phrasebook has no equivalent of, so the pool knew only two of the three places
        // authored text can come from.
        //
        // Read from the file, never from `course.capabilities.strings`. Comparing the built pool
        // against itself would pass by construction and this check would be proving nothing; the
        // file's own `native` and `roman` are the reviewed text, and a builder that re-joins its
        // tokens, drops a character or reaches for the wrong one of the two forms still fails here.
        for sentence in authored?.sentences ?? [] {
            out.add(native: sentence.native, roman: sentence.roman)
        }
        return out
    }

    /// Enough tokens to have an order, a tokenisation the pool builder can vouch for, and a display
    /// that is text the bundle actually ships. The last one is the assertion that matters, and it
    /// is the same for both content sources: the app never constructs native text.
    private static func stringPoolFailures(_ course: Course, authored: CourseFile?) -> [String] {
        let shipped = shippedText(course, authored: authored)
        var out = course.capabilities.strings.flatMap { stringPoolFailures($0, shipped: shipped) }
        out += stringPoolControlFailures(course, shipped: shipped)
        return out
    }

    /// One string against the bundle. Split out from the loop so the negative control below can
    /// run the real predicate rather than a second copy of it that could agree with itself.
    private static func stringPoolFailures(_ s: UsableString, shipped: ShippedText) -> [String] {
        var out: [String] = []

        // The floor holds for everyone: below two tokens there is no order to learn, whoever wrote
        // them, and both pool builders enforce it, so this asserts the builder rather than the
        // content.
        if s.tokens.count < GameStrings.minTokens {
            out.append("\(s.id) has \(s.tokens.count) tokens")
        }

        // The ceiling and the no-repeat rule are `GameStrings.split()`'s two refusals, and they are
        // refusals about a tokenisation *the app manufactured*. Past six tokens the app cannot know
        // which of several grammatical orderings it would be marking wrong, and a token it repeated
        // makes a tray it cannot vouch for. An authored token list is the reviewed evidence for
        // both, carries `source` and `verifiedBy`, and `CourseBuilder.authoredStrings` admits it
        // for exactly that reason, so re-asserting the splitter's caution against it fails the file
        // for a rule that was never about the file.
        //
        // Nothing downstream is left unguarded by dropping them here. `AnswerChecker.tilesMatch`
        // resolves a placed tile id to its text before comparing, so two tiles reading "de" are
        // interchangeable and either order grades correct; `GameStrings.clozeDistractors` excludes
        // every token of the string itself, so the second occurrence can never be offered as a
        // wrong answer to its own gap. And check 3 asserts answerability on the built exercise, so
        // an ambiguity that does reach a learner is caught where it happens rather than assumed
        // away here.
        if s.sentenceId == nil {
            if s.tokens.count > GameStrings.maxTokens {
                out.append("\(s.id) has \(s.tokens.count) tokens")
            }
            if Set(s.tokens.map(AnswerChecker.normalise)).count != s.tokens.count {
                out.append("\(s.id) repeats a token")
            }
        }

        if !shipped.contains(s.display, romanised: s.isRomanised) {
            out.append("\(s.id) display is not verbatim in the bundle")
        }
        return out
    }

    /// The negative control, run once per course.
    ///
    /// A safety check that has just been widened is a safety check somebody has to prove still
    /// fails, and the widening was real: `course-<code>.json` now counts as the bundle. So the
    /// audit fabricates a string no file contains and asserts the check rejects it. If this ever
    /// comes back clean the pool check has been loosened into a no-op and the app can ship native
    /// text a human never wrote, which is the failure the check exists to make impossible.
    private static func stringPoolControlFailures(_ course: Course, shipped: ShippedText) -> [String] {
        // A string the check is already happy with, so the mutation is the only thing that can
        // change the verdict.
        guard let clean = course.capabilities.strings.first(where: {
            stringPoolFailures($0, shipped: shipped).isEmpty
        }) else { return [] }

        // Nearly right rather than nonsense, because a display that is one character off is what a
        // builder that re-cases or re-joins its tokens actually produces. U+FFFD is the character
        // no course file can legitimately contain: it is what a decoder emits when the bytes were
        // not text, so no author can have typed it.
        let invented = UsableString(id: clean.id,
                                    source: clean.source,
                                    tokens: clean.tokens,
                                    display: clean.display + "\u{FFFD}",
                                    gloss: clean.gloss,
                                    isRomanised: clean.isRomanised,
                                    native: clean.native,
                                    context: clean.context,
                                    category: clean.category)
        guard stringPoolFailures(invented, shipped: shipped).isEmpty else { return [] }
        return ["the pool check accepted a display no file contains, so it is proving nothing"]
    }

    // MARK: 8. Persistence

    /// `progress-v0.json` is a real pre-game save: countries, badges, streak, review queue and
    /// not one game field. If it stops decoding, an update wipes everybody's history, which is
    /// the one failure in this file that is worse than a broken exercise.
    /// The tripwire on `Paywall.unlockedForTesting`.
    ///
    /// That flag exists so a TestFlight build can be played end to end while the Paid Apps
    /// Agreement is still pending and no purchase can complete. It is a build for one person, and
    /// left on it would ship the entire paid course free to everybody, silently, with the paywall
    /// still drawing perfectly. Nothing else in the app would look wrong.
    ///
    /// So it is not left to memory. The harness runs before every submission and refuses to pass
    /// while the flag is on, which turns "remember to flip it back" into "the build tells you".
    private static func testingUnlockFailures() -> [Failure] {
        guard Paywall.unlockedForTesting else { return [] }
        return [Failure(check: .structure, code: "-", site: "Paywall.unlockedForTesting",
                        detail: "is true, so every unit is free. Set it to false before submitting.")]
    }

    private static func persistenceFailures() -> [Failure] {
        func fail(_ detail: String) -> Failure {
            Failure(check: .persistence, code: "-", site: "progress-v0.json", detail: detail)
        }
        guard let url = Bundle.main.url(forResource: "progress-v0", withExtension: "json") else {
            return [fail("is not in the app bundle, so the decoder was never exercised")]
        }
        guard let data = try? Data(contentsOf: url) else {
            return [fail("could not be read")]
        }
        let decoded: UserProgress
        do {
            decoded = try JSONDecoder().decode(UserProgress.self, from: data)
        } catch {
            return [fail("failed to decode: \(error)")]
        }

        var out: [Failure] = []
        // The point of the fixture: a save written before the game existed must come back with
        // every pre-game field intact and no game state invented for it.
        if decoded.language != nil { out.append(fail("invented a `language` value for a v0 save")) }
        if decoded.miles != 4820 { out.append(fail("miles came back \(decoded.miles), expected 4820")) }
        if decoded.countries.count != 2 { out.append(fail("lost country progress")) }
        if decoded.countries["japan"]?.stampedAt == nil { out.append(fail("lost a stamp date")) }
        if decoded.countries["japan"]?.memory.count != 3 { out.append(fail("lost module memory")) }
        if decoded.countries["japan"]?.rulesRead.count != 3 { out.append(fail("lost rulesRead")) }
        if decoded.badges.count != 2 { out.append(fail("lost badges")) }
        if decoded.reviewQueue.count != 2 { out.append(fail("lost the review queue")) }
        if decoded.history.count != 3 { out.append(fail("lost daily history")) }
        if decoded.currentStreak != 6 || decoded.longestStreak != 11 { out.append(fail("lost the streak")) }
        if decoded.homeCountryId != "united-kingdom" { out.append(fail("lost the home country")) }
        if decoded.hapticsEnabled != false { out.append(fail("lost a preference")) }

        // Re-encoding then re-decoding has to be stable, which is what an upgrade actually does:
        // read the old file, write the new one, read it back next launch.
        guard let round = try? JSONEncoder().encode(decoded),
              let back = try? JSONDecoder().decode(UserProgress.self, from: round) else {
            return out + [fail("did not survive a re-encode")]
        }
        if back.miles != decoded.miles || back.countries.count != decoded.countries.count
            || back.reviewQueue != decoded.reviewQueue || back.badges.count != decoded.badges.count {
            out.append(fail("round trip changed the data"))
        }

        // And the forward direction: a fully populated game save has to survive the same trip.
        var populated = decoded
        var course = CourseProgress(code: "ja")
        course.memory["w:こんにちは|hello"] = ItemMemory(strength: 45, lastReviewed: clock)
        var record = StopRecord()
        record.completions = 2
        record.bestFirstTryPercent = 90
        record.lastCompleted = clock
        record.tierPlayed = 1
        course.stops["ja.leg1.s1"] = record
        course.legTier["ja.leg1"] = 2
        course.unlockedLegs = 4
        course.customsCardIds = ["japan|こんにちは"]
        course.placementDone = true
        course.packVersion = 3
        var language = LanguageProgress()
        language.courses = ["ja": course]
        language.activeCourseId = "ja"
        populated.language = language
        guard let encoded = try? JSONEncoder().encode(populated),
              let restored = try? JSONDecoder().decode(UserProgress.self, from: encoded) else {
            return out + [fail("a populated LanguageProgress did not survive a round trip")]
        }
        if restored.language?.courses["ja"]?.unlockedLegs != 4
            || restored.language?.courses["ja"]?.memory.count != 1
            || restored.language?.activeCourseId != "ja" {
            out.append(fail("a populated LanguageProgress lost fields in a round trip"))
        }
        return out
    }

    // MARK: Output

    /// One line per language, pass or fail, with the specific failure named underneath the ones
    /// that failed. Never a wall of every exercise it looked at.
    static func summary(_ report: Report) -> String {
        var lines: [String] = []
        lines.append("=== GAME SELF TEST ===")
        lines.append("\(report.passing) of \(report.checked) courses pass every check"
                     + (report.globalFailures.isEmpty ? "" : ", plus \(report.globalFailures.count) global failure(s)"))

        // Per check, how many courses are clean. A single check failing on a handful of stops
        // should not read the same as a course that does not build.
        for check in Check.allCases {
            let clean = report.results.filter { r in !r.failures.contains { $0.check == check } }.count
                - (report.globalFailures.contains { $0.check == check } ? report.checked : 0)
            lines.append(String(format: "  %-12@ %d/%d courses clean",
                                check.rawValue as NSString, max(0, clean), report.checked))
        }

        for f in report.globalFailures { lines.append("GLOBAL  \(f.line)") }
        for code in report.missingCodes { lines.append("MISSING \(code): no course could be built") }

        // Failures first, so the thing worth reading is at the top rather than 119 lines down.
        let ordered = report.results.sorted { a, b in
            a.passed == b.passed ? a.code < b.code : (!a.passed && b.passed)
        }
        for r in ordered {
            let head = String(format: "%@ %-5@ %-22@ %4d stops  %6d exercises%@",
                              r.passed ? "PASS" : "FAIL",
                              r.code as NSString,
                              r.language as NSString,
                              r.stops, r.exercises,
                              r.hasPack ? "  [pack]" : "")
            lines.append(head)
            guard !r.passed else { continue }
            // Grouped by check and capped: twenty identical gap failures say the same thing once.
            for check in Check.allCases {
                let hits = r.failures.filter { $0.check == check }
                guard !hits.isEmpty else { continue }
                lines.append("      \(check.rawValue) x\(hits.count)")
                for f in hits.prefix(3) { lines.append("        \(f.site) \(f.detail)") }
            }
        }

        // The corpus level counters, so a green run still says something about what it covered.
        let stops = report.results.reduce(0) { $0 + $1.stops }
        let exercises = report.results.reduce(0) { $0 + $1.exercises }
        let graded = report.results.reduce(0) { $0 + $1.graded }
        let packs = report.results.filter(\.hasPack).count
        lines.append("checked \(stops) stop builds, \(exercises) exercises, \(graded) graded, \(packs) grammar packs")
        // Slot fill, because "the stop was allowed to be short" is only an acceptable answer if
        // somebody can see how short it actually got.
        let samples = report.results.flatMap(\.coverage).sorted { $0.fill < $1.fill }
        if !samples.isEmpty {
            let fills = samples.map(\.fill)
            let mean = fills.reduce(0, +) / Double(fills.count)
            lines.append(String(format: "slot fill: mean %.0f%%, worst %.0f%%, p05 %.0f%%, p50 %.0f%%",
                                mean * 100, fills[0] * 100,
                                fills[fills.count / 20] * 100, fills[fills.count / 2] * 100))
            lines.append("thinnest stops: " + samples.prefix(6)
                .map { "\($0.site) \($0.graded)/\($0.slots)" }.joined(separator: ", "))
        }
        let byCheck = Check.allCases.compactMap { check -> String? in
            let n = report.results.reduce(0) { $0 + $1.failures.filter { $0.check == check }.count }
                + report.globalFailures.filter { $0.check == check }.count
            return n == 0 ? nil : "\(check.rawValue) \(n)"
        }
        lines.append(byCheck.isEmpty ? "every check clean" : "failures by check: " + byCheck.joined(separator: ", "))
        let total = report.indexHistogram.reduce(0, +)
        if total > 0 {
            let pcts = report.indexHistogram.map { String(format: "%.1f%%", Double($0) / Double(total) * 100) }
            lines.append("correct answer position: \(pcts.joined(separator: " / ")) over \(total) four-way questions")
        }
        return lines.joined(separator: "\n")
    }

    /// The route as a list: every leg, every stop, in path order, with how many alphabet stops
    /// stand before the first word. Cheap enough to run on its own, which is the point: checking
    /// the shape of a course should not cost a three tier walk of every exercise in it.
    ///
    ///     SIMCTL_CHILD_ETIQO_ROUTE_DUMP=japanese,greek xcrun simctl launch --console-pty ...
    static func route(code: String, content: ContentStore) -> String {
        guard let course = LanguageCatalog.course(for: code, content: content) else {
            return "no such course: \(code)"
        }
        let stops = course.stops
        let firstWord = stops.firstIndex { $0.kind == .teaching }
        let leading = firstWord.map { stops.prefix($0).filter { $0.kind == .script || $0.kind == .sounds }.count } ?? 0
        var lines = ["=== \(course.language) (\(course.code)) ===",
                     "\(course.legs.count) legs, \(stops.count) stops, "
                     + "\(leading) alphabet stop(s) before the first word stop, "
                     + "scripts: \(course.scripts.map(\.name).joined(separator: " + ").nonEmpty ?? "none")"]
        for leg in course.legs {
            lines.append("  \(leg.id)  \(leg.title)\(leg.isPrologue ? "  [prologue]" : "")")
            for stop in leg.stops {
                lines.append(String(format: "    %3d %-10@ %-26@ %-34@ %2d slots",
                                    stop.index,
                                    stop.kind.rawValue as NSString,
                                    stop.id as NSString,
                                    "\(stop.title) / \(stop.subtitle)" as NSString,
                                    stop.slotCount))
            }
        }
        return lines.joined(separator: "\n")
    }

    /// One stop, item by item, so the running order can be read rather than trusted. This is how
    /// the owner's own two examples get checked: the Japanese Hello stop and the Sorry stop.
    static func dump(stopId: String, content: ContentStore, tier: ExerciseTier = .learned) -> String {
        guard let code = stopId.split(separator: ".").first.map(String.init),
              let course = LanguageCatalog.course(for: code, content: content),
              let stop = course.stop(stopId) else { return "no such stop: \(stopId)" }
        let exercises = ExerciseFactory.exercises(for: stop, in: course, tier: tier,
                                                  countries: ExerciseFactory.countryLookup(course, content),
                                                  foreignTips: ExerciseFactory.foreignTips(course, content),
                                                  now: clock)
        let gate = course.curriculum(at: stop)
        var lines = ["\(stopId) \"\(stop.title)\" at \(tier.title): \(exercises.count) items, "
                     + "\(exercises.filter(\.isGraded).count) graded, slotCount \(stop.slotCount)"]
        lines.append("taught here: \(gate.wordIds.count) words, \(gate.chars.count) characters, "
                     + "\(gate.stringIds.count) strings, \(gate.tokens.count) tokens, "
                     + "\(gate.phraseIds.count) phrases, \(gate.pointIds.count) grammar points")
        for (i, ex) in exercises.enumerated() {
            let head: String
            switch ex.content {
            case .present(let c):   head = "card: \(c.native.isEmpty ? c.english : c.native) / \(c.roman ?? "-") / \(c.english)"
            case .choice(let c):    head = "\(c.prompt.instruction) [\(c.prompt.display)]"
                + (c.prompt.displaySecondary.map { " (\($0))" } ?? "")
                + " -> " + c.options.enumerated()
                    .map { $0.offset == c.correctIndex ? "*\($0.element.text)" : $0.element.text }
                    .joined(separator: " | ")
            case .tiles(let t):     head = "\(t.instruction) [\(t.gloss)] -> \(t.answer) from "
                + t.tiles.map(\.text).joined(separator: " ")
            case .match(let m):     head = "\(m.instruction) over \(m.pairs.map(\.native).joined(separator: " "))"
            case .typed(let t):     head = "\(t.instruction) [\(t.gloss)] -> \(t.answer)"
            case .scriptRow(let r): head = "row: \(r.label) \(r.chars.map(\.c).joined(separator: " "))"
            }
            lines.append(String(format: "%2d  D%d  %-18@  %@",
                                i, ex.kind.demand.rawValue,
                                ex.kind.rawValue as NSString, head as NSString))
        }
        let problems = curriculumFailures(exercises, course: course, gate: gate)
        lines.append(problems.isEmpty ? "curriculum: clean"
                     : "curriculum: " + problems.joined(separator: "; "))
        return lines.joined(separator: "\n")
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
#endif

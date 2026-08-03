#if DEBUG
import Foundation

/// The course conformance harness: section 11 of `Research/GAME.md`, written as assertions.
///
/// Three of the 119 courses had ever been driven by hand. The other 116 were an assumption, and
/// this is what turns that assumption into a number. It answers one question per language: does
/// this course build, and is every exercise it can produce actually answerable?
///
/// It sits beside `GameSelfCheck`, which reports corpus wide statistics (position bias, escalation
/// ladders, string pool sanity) as one aggregate. This one reports a verdict per language, which
/// is the thing nobody had: an aggregate that says "0 failures" hides which of the 119 courses was
/// actually walked, and an aggregate that says "40 failures" does not say whose.
///
/// DEBUG only, and never on a normal launch: it builds 119 courses across three tiers and drives
/// a real `SessionEngine` over every stop, which is minutes of work.
///
///     SIMCTL_CHILD_ETIQO_GAME_SELFTEST=1 xcrun simctl launch <udid> com.etiqo.app
///
/// The report is printed and also written to the app's Documents directory as
/// `game-selftest.txt`, because a simulator run's stdout is not reliably readable from a script.
/// `SIMCTL_CHILD_ETIQO_GAME_SELFTEST_CODES=japanese,arabic,zulu` narrows it to a subset while
/// iterating; the codes are the keys of `lexicons.json`, which are language names, not ISO codes.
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
        var passed: Bool { failures.isEmpty }
    }

    struct Report {
        var results: [LanguageResult] = []
        /// Not attributable to one language: the persistence fixture, and anything that only
        /// makes sense across the whole corpus.
        var globalFailures: [Failure] = []
        var missingCodes: [String] = []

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

        let wanted = codes ?? content.lexicons.keys.sorted()
        for code in wanted {
            guard let course = LanguageCatalog.course(for: code, content: content) else {
                report.missingCodes.append(code)
                continue
            }
            report.results.append(audit(course, content: content, tiers: tiers))
        }
        return report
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

        // 1. Structure.
        let legs = course.legs
        let stops = course.stops
        if legs.count < Limits.minLegs {
            fail(.structure, course.code, "has \(legs.count) legs, expected at least \(Limits.minLegs)")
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
                                                          foreignTips: tips)
                r.stops += 1
                r.exercises += exercises.count
                let gradedCount = exercises.filter(\.isGraded).count
                r.graded += gradedCount
                let site = "\(stop.id)@\(tier.rawValue)"

                // 2. Coverage.
                if exercises.isEmpty {
                    fail(.coverage, site, "produced no exercises at all")
                    continue
                }
                if gradedCount == 0 {
                    fail(.coverage, site, "produced \(exercises.count) exercises, none of them graded")
                }
                // The planner is allowed to shorten a stop the gap rule cannot schedule, so an
                // exact slot match is not the assertion. What must hold is that a stop is still
                // a lesson: enough graded questions to be worth opening, and not a fraction of
                // what it advertised.
                r.coverage.append(CoverageSample(site: site, graded: gradedCount, slots: stop.slotCount))
                if gradedCount < Limits.minGraded {
                    fail(.coverage, site, "only \(gradedCount) graded questions, needs \(Limits.minGraded)")
                } else if Double(gradedCount) < Double(stop.slotCount) * Limits.minFill {
                    fail(.coverage, site, "filled \(gradedCount) of \(stop.slotCount) slots, under \(Int(Limits.minFill * 100))%")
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
            }
        }

        r.failures = fails
        return r
    }

    private enum Limits {
        /// Eight word legs plus the sounds and script prologue. A course that lost one lost a
        /// category of vocabulary with it.
        static let minLegs = 8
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

    /// A plausible mid-course memory state. Every item at the floor would take the same branch
    /// through the factory every time and leave the strength aware paths untested.
    ///
    /// The elapsed time matters as much as the strength, and getting it wrong quietly weakens the
    /// whole run: a day since review puts every item above 0.8 mastery whatever its strength, the
    /// factory correctly declines to re-drill what the learner plainly knows, and the harness then
    /// reads its own unrealistic fixture as a coverage bug. Spreading the last review over two
    /// months gives the range a real course has.
    private static func seededMemory(for stop: Stop, in course: Course, tier: ExerciseTier) -> [String: ItemMemory] {
        guard tier != .learned else { return [:] }
        var out: [String: ItemMemory] = [:]
        var rng = GameRandom("selftest|\(course.code)|\(stop.id)|\(tier.rawValue)")
        for key in course.allItemKeys {
            let strength = ItemMemory.ladder[Int(rng.next() % UInt64(ItemMemory.ladder.count))]
            let daysAgo = Double(rng.next() % 60)
            out[key] = ItemMemory(strength: strength,
                                  lastReviewed: Date().addingTimeInterval(-daysAgo * 86_400))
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
                                   exercises: exercises, memory: memory)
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
                                      exercises: [ex], memory: memory)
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

    // MARK: 8. Persistence

    /// `progress-v0.json` is a real pre-game save: countries, badges, streak, review queue and
    /// not one game field. If it stops decoding, an update wipes everybody's history, which is
    /// the one failure in this file that is worse than a broken exercise.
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
        course.memory["w:こんにちは|hello"] = ItemMemory(strength: 45, lastReviewed: Date())
        var record = StopRecord()
        record.completions = 2
        record.bestFirstTryPercent = 90
        record.lastCompleted = Date()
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
        lines.append("\(report.passing) of \(report.checked) courses pass all eight checks"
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
        lines.append(byCheck.isEmpty ? "all eight checks clean" : "failures by check: " + byCheck.joined(separator: ", "))
        return lines.joined(separator: "\n")
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
#endif

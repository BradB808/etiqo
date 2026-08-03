#if DEBUG
import Foundation
import OSLog

private let gameLog = Logger(subsystem: "com.etiqo.game", category: "selfcheck")

/// The regression harness for the difficulty fix.
///
/// The owner's complaint was precise: "for japanese say please then right after the next question
/// asks them what it means which is too easy because they just saw it". Check 1 below is that
/// complaint written as an assertion, and it runs over every stop of every course at every tier.
/// If it ever passes silently again, this is the thing that will have stopped working.
///
/// DEBUG only, and it is not wired into launch: it walks 119 courses and would cost seconds on
/// every start. Call `GameSelfCheck.run(content:)` from a breakpoint, a temporary button, or a
/// test target.
enum GameSelfCheck {

    struct Failure: CustomStringConvertible {
        let check: String
        let course: String
        let stop: String
        let detail: String
        var description: String { "[\(check)] \(course)/\(stop): \(detail)" }
    }

    struct Report {
        var coursesChecked = 0
        var stopsChecked = 0
        var exercisesChecked = 0
        var failures: [Failure] = []
        /// Correct answer index, counted over every four option question built.
        var indexHistogram = [0, 0, 0, 0]
        var longestIndexRun = 0
        var minGapSeen = Int.max
        var packsLoaded: [String] = []
        var packsDropped: [String] = []
        var sentenceStops = 0
        var grammarStops = 0
        var stopCounts: [String: Int] = [:]

        var passed: Bool { failures.isEmpty }
    }

    /// Every course, or a named subset. The subset form is what you want interactively: the full
    /// run builds 119 courses three times.
    @discardableResult
    static func run(content: ContentStore,
                    codes: [String]? = nil,
                    tiers: [ExerciseTier] = ExerciseTier.allCases,
                    verbose: Bool = true) -> Report {
        var report = Report()
        let wanted = codes ?? content.lexicons.keys.sorted()

        for code in wanted {
            guard let course = LanguageCatalog.course(for: code, content: content) else { continue }
            report.coursesChecked += 1
            report.stopCounts[code] = course.stopCount
            report.sentenceStops += course.stops.filter { $0.kind == .sentences }.count
            report.grammarStops += course.stops.filter { $0.kind == .grammar }.count
            if let pack = course.pack { report.packsLoaded.append("\(code) v\(pack.version) covers \(pack.covers.map(\.rawValue).joined(separator: ", "))") }
            else if content.grammarPack(code) != nil { report.packsDropped.append(code) }

            let countries = ExerciseFactory.countryLookup(course, content)
            let tips = ExerciseFactory.foreignTips(course, content)

            for tier in tiers {
                for stop in course.stops {
                    let exercises = ExerciseFactory.exercises(for: stop, in: course, tier: tier,
                                                              memory: seededMemory(for: stop, in: course, tier: tier),
                                                              countries: countries,
                                                              foreignTips: tips)
                    report.stopsChecked += 1
                    report.exercisesChecked += exercises.count
                    check(exercises, stop: stop, course: course, tier: tier, into: &report)
                }
            }
        }

        finishIndexChecks(&report)

        if verbose {
            gameLog.notice("""
            self check: \(report.coursesChecked, privacy: .public) courses, \
            \(report.stopsChecked, privacy: .public) stops, \
            \(report.exercisesChecked, privacy: .public) exercises, \
            \(report.failures.count, privacy: .public) failures
            """)
            for f in report.failures.prefix(40) { gameLog.error("\(f.description, privacy: .public)") }
            gameLog.notice("packs loaded: \(report.packsLoaded.joined(separator: " | "), privacy: .public)")
            if !report.packsDropped.isEmpty {
                gameLog.error("packs present in grammar.json but refused: \(report.packsDropped.joined(separator: ", "), privacy: .public)")
            }
        }
        return report
    }

    /// A plausible mid-course memory state, so the strength aware rules are actually exercised
    /// rather than every item entering at the floor.
    private static func seededMemory(for stop: Stop, in course: Course, tier: ExerciseTier) -> [String: ItemMemory] {
        guard tier != .learned else { return [:] }
        var out: [String: ItemMemory] = [:]
        var rng = GameRandom("selfcheck|\(course.code)|\(stop.id)|\(tier.rawValue)")
        for key in course.allItemKeys {
            let strength = 5 + Double(rng.next() % 40)
            out[key] = ItemMemory(strength: strength, lastReviewed: Date().addingTimeInterval(-86_400))
        }
        return out
    }

    // MARK: The checks

    private static func check(_ exercises: [Exercise],
                              stop: Stop,
                              course: Course,
                              tier: ExerciseTier,
                              into report: inout Report) {
        let label = "\(stop.id)@\(tier.rawValue)"

        var lastGraded: [String: Int] = [:]
        var lastCard: [String: Int] = [:]
        var demandsByKey: [String: [Demand]] = [:]
        var signatures = Set<String>()

        for (i, ex) in exercises.enumerated() {
            // 1. Gap. The owner's complaint, as an assertion.
            if ex.isGraded {
                for key in ex.itemKeys {
                    if let last = lastGraded[key] {
                        let gap = i - last
                        report.minGapSeen = min(report.minGapSeen, gap)
                        if gap < SessionPlanner.minGap {
                            report.failures.append(Failure(check: "gap", course: course.code, stop: label,
                                                           detail: "\(key) touched at \(last) and again at \(i), gap \(gap)"))
                        }
                    }
                    if let card = lastCard[key], i - card < ExerciseFactory.cardGap {
                        report.failures.append(Failure(check: "cardGap", course: course.code, stop: label,
                                                       detail: "\(key) presented at \(card), asked at \(i)"))
                    }
                    lastGraded[key] = i
                    // 2. Escalation, over the single-target touches. Set items hold the gap
                    // ledger but never advance a ladder, which is why they are excluded here.
                    if !ex.kind.isSetItem { demandsByKey[key, default: []].append(ex.kind.demand) }
                }

                // 3. No verbatim repeat. Same item, same options, same order is the leak that
                // made a requeue teach a tap position.
                if let choice = ex.choice {
                    // Only for items that carry a key, and only when the question itself is the
                    // same one. Two letter-sound questions about different letters can offer the
                    // same four descriptions, and a word asked once as "what does it mean" and
                    // once as "which number is it" is two questions however its options fall.
                    // What must never recur is the identical prompt with the identical ordering.
                    let signature = "\(ex.kind.rawValue)|\(choice.prompt.display)|"
                        + "\(ex.itemKeys.sorted().joined(separator: ","))|"
                        + choice.options.map(\.id).joined(separator: ">")
                    if !ex.itemKeys.isEmpty, !signatures.insert(signature).inserted {
                        report.failures.append(Failure(check: "verbatim", course: course.code, stop: label,
                                                       detail: "identical option ordering repeated at \(i)"))
                    }
                    if choice.options.count == 4 {
                        report.indexHistogram[choice.correctIndex] += 1
                    }
                    // A four way with a duplicate option is a broken question.
                    let texts = Set(choice.options.map { AnswerChecker.normalise($0.text) })
                    if texts.count != choice.options.count, ex.kind != .spellingChoice {
                        report.failures.append(Failure(check: "duplicateOption", course: course.code, stop: label,
                                                       detail: "\(ex.kind.rawValue) has a repeated option"))
                    }
                }
            } else {
                for key in ex.itemKeys { lastCard[key] = i }
            }

            // 4. Capability containment. Nothing may be emitted whose kind the course does not
            // declare, at any tier, for any of the 119 courses.
            if ex.isGraded, !course.capabilities.supports(ex.kind),
               ex.kind != .situationDo, ex.kind != .spellingChoice, ex.kind != .letterSound {
                report.failures.append(Failure(check: "capability", course: course.code, stop: label,
                                               detail: "emitted \(ex.kind.rawValue), which is not in the capability set"))
            }
        }

        for (key, demands) in demandsByKey where demands.count > 1 {
            for i in 1..<demands.count where demands[i] <= demands[i - 1] {
                report.failures.append(Failure(check: "escalation", course: course.code, stop: label,
                                               detail: "\(key) went \(demands[i - 1].rawValue) then \(demands[i].rawValue)"))
            }
        }

        // 5. String pool. Two to six tokens, no repeat, and the display is text we ship.
        for s in course.capabilities.strings {
            if s.tokens.count < GameStrings.minTokens || s.tokens.count > GameStrings.maxTokens {
                report.failures.append(Failure(check: "stringPool", course: course.code, stop: label,
                                               detail: "\(s.id) has \(s.tokens.count) tokens"))
            }
            if Set(s.tokens.map(AnswerChecker.normalise)).count != s.tokens.count {
                report.failures.append(Failure(check: "stringPool", course: course.code, stop: label,
                                               detail: "\(s.id) repeats a token"))
            }
            let shipped = s.isRomanised
                ? course.lexicon.words.contains { $0.roman == s.display } || course.phrases.contains { $0.phrase.roman == s.display }
                : course.lexicon.words.contains { $0.native == s.display } || course.phrases.contains { $0.phrase.native == s.display }
            if !shipped {
                report.failures.append(Failure(check: "constructedText", course: course.code, stop: label,
                                               detail: "\(s.id) display is not verbatim in the bundle"))
            }
        }

        // 6. Feasibility. A stop that cannot be scheduled should have been shortened, not
        // silently degraded, so the arithmetic is asserted rather than trusted. The length the
        // gap actually has to fit into is every item, cards included, because a card is a slot.
        var counts: [String: Int] = [:]
        for ex in exercises where ex.isGraded {
            for key in ex.itemKeys { counts[key, default: 0] += 1 }
        }
        if let m = counts.values.max(), m > 1,
           (m - 1) * SessionPlanner.minGap + 1 > exercises.count {
            report.failures.append(Failure(check: "feasibility", course: course.code, stop: label,
                                           detail: "max touches \(m) over \(exercises.count) items"))
        }
    }

    private static func finishIndexChecks(_ report: inout Report) {
        let total = report.indexHistogram.reduce(0, +)
        guard total > 0 else { return }
        let expected = Double(total) / 4
        for (i, count) in report.indexHistogram.enumerated() {
            let drift = abs(Double(count) - expected) / expected
            if drift > 0.10 {
                report.failures.append(Failure(check: "positionBias", course: "all", stop: "all",
                                               detail: "index \(i) holds \(count) of \(total), \(Int(drift * 100))% off uniform"))
            }
        }
    }

    // MARK: Readable summary

    /// One line per check, for pasting into a report.
    static func summary(_ r: Report) -> String {
        var lines: [String] = []
        lines.append("courses \(r.coursesChecked), stops \(r.stopsChecked), exercises \(r.exercisesChecked)")
        lines.append("failures \(r.failures.count)")
        lines.append("smallest gap seen between two touches of one item: \(r.minGapSeen == Int.max ? 0 : r.minGapSeen) (minimum allowed \(SessionPlanner.minGap))")
        let total = r.indexHistogram.reduce(0, +)
        if total > 0 {
            let pcts = r.indexHistogram.map { String(format: "%.1f%%", Double($0) / Double(total) * 100) }
            lines.append("correct answer position: \(pcts.joined(separator: " / ")) over \(total) questions")
        }
        lines.append("sentence stops built \(r.sentenceStops), grammar stops built \(r.grammarStops)")
        lines.append("packs loaded \(r.packsLoaded.count), packs refused \(r.packsDropped.count)")
        let counts = r.stopCounts.values.sorted()
        if !counts.isEmpty {
            lines.append("stops per course: min \(counts.first!), median \(counts[counts.count / 2]), max \(counts.last!)")
        }
        if r.stopCounts.count <= 15 {
            for (code, n) in r.stopCounts.sorted(by: { $0.key < $1.key }) {
                lines.append("  \(code): \(n) stops")
            }
        }
        for f in r.failures.prefix(20) { lines.append("  \(f)") }
        return lines.joined(separator: "\n")
    }

    /// One stop, item by item, so the running order can be read rather than trusted. This is how
    /// you check the owner's own example: the first Japanese teaching stop.
    static func dump(stopId: String, content: ContentStore, tier: ExerciseTier = .learned) -> String {
        guard let code = stopId.split(separator: ".").first.map(String.init),
              let course = LanguageCatalog.course(for: code, content: content),
              let stop = course.stop(stopId) else { return "no such stop: \(stopId)" }
        let exercises = ExerciseFactory.exercises(for: stop, in: course, tier: tier,
                                                  countries: ExerciseFactory.countryLookup(course, content),
                                                  foreignTips: ExerciseFactory.foreignTips(course, content))
        var lines = ["\(stopId) at \(tier.title): \(exercises.count) items, \(exercises.filter(\.isGraded).count) graded"]
        for (i, ex) in exercises.enumerated() {
            let head: String
            switch ex.content {
            case .present(let c):  head = "card: \(c.native.isEmpty ? c.english : c.native) / \(c.roman ?? "-") / \(c.english)"
            case .choice(let c):   head = "\(c.prompt.instruction) [\(c.prompt.display)]\(c.prompt.displaySecondary.map { " (\($0))" } ?? "") -> \(c.correct.text)"
            case .tiles(let t):    head = "\(t.instruction) [\(t.gloss)] -> \(t.answer)"
            case .match(let m):    head = "\(m.instruction) over \(m.pairs.map(\.native).joined(separator: " "))"
            case .typed(let t):    head = "\(t.instruction) [\(t.gloss)] -> \(t.answer)"
            case .scriptRow(let r): head = "row: \(r.label)"
            }
            lines.append(String(format: "%2d  D%d  %-18@  %@",
                                i, ex.kind.demand.rawValue,
                                ex.kind.rawValue as NSString, head as NSString))
        }
        return lines.joined(separator: "\n")
    }
}
#endif

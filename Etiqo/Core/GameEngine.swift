import Foundation
import Observation

enum SessionKind: String, Hashable {
    case stop, warmUp, refresh, placement

    var title: String {
        switch self {
        case .stop:      return "Stop"
        case .warmUp:    return "Warm-up"
        case .refresh:   return "Refresh"
        case .placement: return "Where to start"
        }
    }
}

/// The runtime for one session. Knows nothing about views.
///
/// A session cannot be failed. There are no hearts and no clock. A wrong answer makes a stop
/// longer, never lost, and the queue is capped so a stop that will not end cannot happen.
@Observable
final class SessionEngine {

    // MARK: Configuration

    /// No session ever exceeds this many graded items, requeues included. A stop that will not
    /// end is worse than a stop you did not ace.
    static let hardCap = 24
    /// How far ahead a missed item comes back, and it is the same minimum gap the planner uses.
    /// Three was short enough that the learner was still holding the answer text the feedback
    /// banner had just shown them.
    static let requeueGap = SessionPlanner.minGap

    let course: Course
    let stop: Stop?
    let tier: ExerciseTier
    let kind: SessionKind

    /// The curriculum gate for regenerated questions. A retry is a fresh question over an item the
    /// learner has already met, but its decoys are drawn anew, so they have to respect the same
    /// rule the original did. A session with no stop behind it is a warm-up or a refresh, and
    /// there the ledger comes from the learner's own memory instead of from the route.
    private let gate: Curriculum

    private(set) var queue: [Exercise]
    private(set) var index: Int = 0
    private(set) var combo: Int = 0
    private(set) var bestCombo: Int = 0
    private(set) var miles: Int = 0
    private(set) var lastFeedback: AnswerFeedback?
    private(set) var isFinished = false
    private(set) var hintUsed = false

    /// One review per item per session, taken on its first grading. Requeues do not double
    /// demote, and a match up that touches five words does not inflate five rungs in a stop
    /// that also drilled two of them.
    private(set) var reviews: [String: Bool] = [:]
    private var gradedKeys: Set<String> = []
    private var requeuedIds: Set<String> = []
    private var requeueCounts: [String: Int] = [:]
    private var correctBank: [Exercise] = []
    private var closersPrepared = false
    private var gradedSeen = 0
    private var firstTryCount = 0
    private var missed: [String] = []
    private var earnedCards: [CustomsCard] = []
    private var wordOrder: [String] = []
    private var matchSeconds: Double?

    /// Replaying content already at mastery pays a quarter. The exploit is removed rather than
    /// policed, the same way `ProgressStore.milesAreFree` already does it.
    private let milesFactor: Double
    /// How many graded slots at the tail are the end on a high reservation.
    private let reservedTail: Int

    /// What a requeue and a closer are rebuilt from. Both used to copy an `Exercise` value the
    /// learner had already answered, which handed back the same four options in the same order
    /// and taught position rather than language.
    private let memory: [String: ItemMemory]
    private let startedAt: Date
    /// Which kinds each item key has already been asked with in this session, so the second time
    /// round is a different question about the same word.
    private var kindsAsked: [String: Set<ExerciseKind>] = [:]

    // MARK: Init

    init(course: Course,
         stop: Stop?,
         tier: ExerciseTier,
         kind: SessionKind,
         exercises: [Exercise],
         memory: [String: ItemMemory] = [:],
         now: Date = Date()) {
        self.course = course
        self.stop = stop
        self.gate = stop.map { course.curriculum(at: $0) } ?? course.curriculum(reviewed: memory)
        self.tier = tier
        self.kind = kind
        self.queue = exercises
        self.reservedTail = stop?.kind == .departure ? 5 : (kind == .stop ? 2 : 0)
        self.memory = memory
        self.startedAt = now

        // The quarter rate is for replaying a stop that is already at mastery. The daily warm-up
        // falls back to settled items precisely when nothing has decayed, which is the case it
        // exists to cover, so paying it a quarter charged the player for remembering.
        let keys = exercises.filter(\.isGraded).flatMap(\.itemKeys)
        let mastered = !keys.isEmpty && keys.allSatisfy { (memory[$0]?.mastery(at: now) ?? 0) >= 0.8 }
        self.milesFactor = (mastered && kind == .stop) ? 0.25 : 1.0

        for ex in exercises where ex.isGraded {
            for key in ex.itemKeys { kindsAsked[key, default: []].insert(ex.kind) }
        }
    }

    /// The normal way in. Builds the queue from the factory for a stop on the path.
    convenience init(course: Course,
                     stop: Stop,
                     tier: ExerciseTier,
                     memory: [String: ItemMemory],
                     countries: [String: Country],
                     foreignTips: [String] = [],
                     now: Date = Date(),
                     salt: String = "") {
        let exercises = ExerciseFactory.exercises(for: stop,
                                                  in: course,
                                                  tier: tier,
                                                  memory: memory,
                                                  countries: countries,
                                                  foreignTips: foreignTips,
                                                  now: now,
                                                  salt: salt)
        self.init(course: course, stop: stop, tier: tier, kind: .stop,
                  exercises: exercises, memory: memory, now: now)
    }

    // MARK: Derived state

    var current: Exercise? { queue.indices.contains(index) ? queue[index] : nil }
    var gradedTotal: Int { queue.filter(\.isGraded).count }
    var gradedDone: Int { gradedSeen }
    var progress: Double {
        gradedTotal == 0 ? 0 : min(1, Double(gradedSeen) / Double(gradedTotal))
    }
    var comboMultiplier: Double { Miles.comboMultiplier(combo) }
    /// The scene shared by two consecutive Read the room beats, so the UI keeps the card up.
    var currentScene: SituationScene? { current?.scene }

    // MARK: Answering

    @discardableResult
    func answer(optionIndex: Int) -> AnswerFeedback {
        guard let ex = current, let choice = ex.choice else { return noop() }
        let correct = optionIndex == choice.correctIndex
        return grade(ex,
                     correct: correct,
                     detail: choice.teachingLine,
                     correctText: choice.correct.text)
    }

    @discardableResult
    func answer(text: String) -> AnswerFeedback {
        guard let ex = current, let typed = ex.typed else { return noop() }
        let verdict = AnswerChecker.check(typed: text,
                                          against: typed.answer,
                                          alternatives: typed.alternatives,
                                          confusables: typed.confusables)
        switch verdict {
        case .exact:
            return grade(ex, correct: true, detail: typed.teachingLine, correctText: typed.answer)
        case .close:
            // A single character out on a real word is a slip, not a guess. Credit it and say so.
            return grade(ex, correct: true,
                         detail: "Almost, it is \(typed.native.isEmpty ? typed.answer : typed.native)",
                         correctText: typed.answer)
        case .wrong:
            return grade(ex, correct: false, detail: typed.teachingLine, correctText: typed.answer)
        }
    }

    @discardableResult
    func answer(tiles placed: [String]) -> AnswerFeedback {
        guard let ex = current, let t = ex.tiles else { return noop() }
        let correct = AnswerChecker.tilesMatch(placed, solution: t.solution, tiles: t.tiles)
        return grade(ex, correct: correct, detail: t.teachingLine, correctText: t.answer)
    }

    /// Match up cannot be failed. It reports how cleanly it went, and only pairs matched with no
    /// mis-tap count as a pass for the memory model.
    @discardableResult
    func finishMatch(cleanKeys: Set<String>, misTaps: Int, seconds: Double) -> AnswerFeedback {
        guard let ex = current, let m = ex.match else { return noop() }
        matchSeconds = seconds
        for pair in m.pairs {
            record(key: pair.itemKey, passed: cleanKeys.contains(pair.itemKey))
            if cleanKeys.contains(pair.itemKey) { noteWord(pair.itemKey) }
        }
        let base = m.pairs.count * Miles.wordCorrectFirstTry
        let earned = scaled(max(base / 2, base - misTaps * 2))
        miles += earned
        gradedSeen += 1
        if misTaps == 0 {
            firstTryCount += 1
            combo += 1
            bestCombo = max(bestCombo, combo)
        }
        let feedback = AnswerFeedback(outcome: misTaps == 0 ? .correctFirstTry : .correctAfterRetry,
                                      headline: misTaps == 0 ? "All five, clean" : "Matched",
                                      detail: nil,
                                      correctText: nil,
                                      miles: earned,
                                      combo: combo,
                                      willRequeue: false)
        lastFeedback = feedback
        return feedback
    }

    /// Placement only. Nobody is ever stuck on a question.
    func skip() {
        guard let ex = current else { return }
        if ex.isGraded {
            gradedSeen += 1
            for key in ex.itemKeys { record(key: key, passed: false) }
        }
        combo = 0
        lastFeedback = nil
        step()
    }

    func useHint() { hintUsed = true }

    func advance() {
        lastFeedback = nil
        hintUsed = false
        step()
    }

    // MARK: Grading

    private func grade(_ ex: Exercise, correct: Bool, detail: String?, correctText: String?) -> AnswerFeedback {
        let wasRequeued = requeuedIds.contains(ex.id)
        gradedSeen += 1

        if correct {
            if !wasRequeued && !hintUsed { firstTryCount += 1 }
            combo += 1
            bestCombo = max(bestCombo, combo)
            let base = (wasRequeued || hintUsed) ? Miles.wordCorrectRequeued : Miles.wordCorrectFirstTry
            let earned = scaled(Int((Double(base) * Miles.comboMultiplier(combo)).rounded()))
            miles += earned
            // Odd one out is about the categories, not about the words. A wrong answer already
            // demotes nothing, and a right one must not promote either: its four keys include a
            // word drawn from a category the course has not reached, so crediting them seeds
            // mastery, and a WORDS STRENGTHENED entry, for a word never shown.
            if ex.kind != .oddOneOut {
                for key in ex.itemKeys {
                    record(key: key, passed: true)
                    noteWord(key)
                }
            }
            if let scene = ex.scene, ex.kind == .situationSay {
                if !earnedCards.contains(where: { $0.id == scene.card.id }) { earnedCards.append(scene.card) }
            }
            correctBank.append(ex)
            let feedback = AnswerFeedback(outcome: wasRequeued ? .correctAfterRetry : .correctFirstTry,
                                          headline: wasRequeued ? "That's it" : "Nice",
                                          detail: detail,
                                          correctText: nil,
                                          miles: earned,
                                          combo: combo,
                                          willRequeue: false)
            lastFeedback = feedback
            return feedback
        }

        // Combo breaks silently. Nothing shatters.
        combo = 0
        // Odd one out grades four keys at once with a light touch: a wrong answer is about the
        // categories, not about the words, so nothing is demoted.
        if ex.kind != .oddOneOut {
            for key in ex.itemKeys {
                record(key: key, passed: false)
                if !missed.contains(key) { missed.append(key) }
            }
        }
        let requeued = requeue(ex)
        // "Actually..." claims the learner was wrong. On a sentence we cannot know that: we know
        // the order we ship, and unless a reviewed pack lists the string as order fixed we have
        // no grounds to call another ordering ungrammatical. This is the only place in the game
        // where the incorrect copy softens, and the inconsistency is deliberate.
        let cannotClaimWrong = ex.kind == .sentenceBuild || ex.kind == .patternSwap
        let feedback = AnswerFeedback(outcome: .incorrect,
                                      headline: cannotClaimWrong ? "Here it is the way it is written" : "Actually...",
                                      detail: detail,
                                      correctText: correctText,
                                      miles: 0,
                                      combo: 0,
                                      willRequeue: requeued)
        lastFeedback = feedback
        return feedback
    }

    private func record(key: String, passed: Bool) {
        guard gradedKeys.insert(key).inserted else { return }
        reviews[key] = passed
    }

    private func noteWord(_ key: String) {
        guard let id = ItemKey.wordId(from: key), !wordOrder.contains(id) else { return }
        wordOrder.append(id)
    }

    private func scaled(_ amount: Int) -> Int {
        milesFactor >= 1 ? amount : Int((Double(amount) * milesFactor).rounded())
    }

    /// A requeue lands `requeueGap` positions ahead, or immediately before the reserved closers.
    /// It is never last: you always leave on a correct answer.
    ///
    /// The item comes back as a *different question about the same word*. Re-inserting the same
    /// `Exercise` value put the identical prompt, options and shuffle back on screen a few items
    /// after the feedback banner had spelled out the answer, so the second attempt tested nothing
    /// but short term memory of a tap position.
    @discardableResult
    private func requeue(_ ex: Exercise) -> Bool {
        guard queue.count < Self.hardCap else { return false }
        guard (requeueCounts[ex.id] ?? 0) < 2 else { return false }
        requeueCounts[ex.id, default: 0] += 1

        let avoiding = ex.itemKeys.first.flatMap { kindsAsked[$0] } ?? [ex.kind]
        let fresh = ExerciseFactory.regenerate(ex,
                                               course: course,
                                               tier: tier,
                                               memory: memory,
                                               now: startedAt,
                                               avoiding: avoiding,
                                               far: false,
                                               salt: "requeue.\(ex.id).\(requeueCounts[ex.id] ?? 1)",
                                               gate: gate)
            ?? ExerciseFactory.reshuffled(ex, salt: "requeue\(requeueCounts[ex.id] ?? 1)")
        requeuedIds.insert(fresh.id)
        requeueCounts[fresh.id] = requeueCounts[ex.id] ?? 1
        for key in fresh.itemKeys { kindsAsked[key, default: []].insert(fresh.kind) }

        // Never inside the gap, and never on top of another touch of the same item.
        let tailStart = max(index + 1, queue.count - reservedTail)
        var target = min(index + Self.requeueGap, tailStart)
        let keys = Set(fresh.itemKeys)
        while target < tailStart, queue.indices.contains(target),
              !keys.isDisjoint(with: queue[target].itemKeys) {
            target += 1
        }
        queue.insert(fresh, at: min(max(target, index + 1), queue.count))
        return true
    }

    private func step() {
        prepareClosersIfNeeded()
        index += 1
        if index >= queue.count {
            index = max(0, queue.count - 1)
            isFinished = true
        }
    }

    /// The last graded slots come from items answered correctly earlier in this session, when
    /// there are any. The factory already seeded them from high mastery items, so this only
    /// improves on that.
    ///
    /// End on a high means high probability, not low demand. The closer is regenerated at the
    /// level the item's own mastery earns, with a kind it has not carried yet this session and
    /// far distractors. Copying `source.content` verbatim, which is what this used to do, made
    /// the tail a memory test of the last two minutes rather than of the word.
    private func prepareClosersIfNeeded() {
        guard !closersPrepared, reservedTail > 0, !correctBank.isEmpty else { return }
        guard index + 1 >= queue.count - reservedTail else { return }
        closersPrepared = true
        let start = queue.count - reservedTail

        // Taking the newest correct answers hands the user the two questions they just answered,
        // word for word. Go from the oldest end instead, and refuse anything whose item is
        // already sitting at the tail of the queue, so a stop closes on something met earlier
        // rather than on an echo.
        var seen = Set(queue.suffix(reservedTail * 2).flatMap(\.itemKeys))
        var sources: [Exercise] = []
        for candidate in correctBank where sources.count < reservedTail {
            guard candidate.kind != .matchPairs,
                  !candidate.itemKeys.contains(where: { seen.contains($0) }) else { continue }
            seen.formUnion(candidate.itemKeys)
            sources.append(candidate)
        }

        for (offset, source) in sources.enumerated() {
            let slot = start + offset
            guard queue.indices.contains(slot), queue[slot].isGraded else { continue }
            let avoiding = source.itemKeys.first.flatMap { kindsAsked[$0] } ?? [source.kind]
            guard let fresh = ExerciseFactory.regenerate(source,
                                                         course: course,
                                                         tier: tier,
                                                         memory: memory,
                                                         now: startedAt,
                                                         avoiding: avoiding,
                                                         far: true,
                                                         salt: "\(stop?.id ?? kind.rawValue)|closer|\(offset)",
                                                         gate: gate)
            else { continue }
            for key in fresh.itemKeys { kindsAsked[key, default: []].insert(fresh.kind) }
            queue[slot] = fresh
        }
    }

    private func noop() -> AnswerFeedback {
        AnswerFeedback(outcome: .incorrect, headline: "", detail: nil, correctText: nil,
                       miles: 0, combo: combo, willRequeue: false)
    }

    // MARK: Result

    func result() -> SessionResult {
        var r = SessionResult(courseCode: course.code,
                              stopId: stop?.id ?? kind.rawValue,
                              stopKind: stop?.kind ?? .teaching,
                              legId: stop?.legId ?? "",
                              tier: tier,
                              graded: gradedSeen,
                              firstTry: firstTryCount,
                              miles: miles,
                              bestCombo: bestCombo)
        r.reviews = reviews
        r.wordsStrengthened = wordOrder
        r.missedKeys = missed
        r.customsCards = earnedCards
        r.matchSeconds = matchSeconds
        r.worthRemembering = worthRemembering()
        return r
    }

    /// One line, in priority order: a tip that matches a word here, then a phrase's context,
    /// then the script's opening line, then the lexicon note. Never generic praise.
    private func worthRemembering() -> String? {
        let words = course.words(wordOrder)
        for word in words {
            if let tip = ExerciseFactory.matchingTip(for: word, in: course) { return tip }
        }
        if let scene = queue.compactMap(\.scene).first { return scene.reveal }
        if let stop, stop.kind == .script, let script = course.script(stop.scriptId) {
            return script.learnFirst.nonEmpty ?? script.summary.nonEmpty
        }
        return course.lexicon.note.nonEmpty
    }
}

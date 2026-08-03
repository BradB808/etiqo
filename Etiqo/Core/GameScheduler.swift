import Foundation

/// Due-ness, warm-up composition and the decay readouts. One rule, derived from the memory
/// model already in the app. There is no second scheduler, and language items never enter the
/// culture quiz's `reviewQueue`: two systems, two domains, zero interaction.
enum WordScheduler {

    /// `mastery = exp(-days / strength)`, so 0.65 means days greater than 0.43 times strength.
    /// A word met once returns within the week, a word hit five times returns in a season.
    static let dueThreshold = 0.65
    /// A stop grows the small hollow dot below this.
    static let fadedThreshold = 0.5

    static func isDue(_ memory: ItemMemory, at now: Date = Date()) -> Bool {
        memory.mastery(at: now) < dueThreshold
    }

    // MARK: Readouts

    /// Mean over keys that actually have a memory entry. Unmet words are not counted as zero:
    /// a four percent strength readout on a course you are three stops into is a lie that
    /// makes people quit.
    static func strength(of keys: [String], memory: [String: ItemMemory], at now: Date = Date()) -> Double? {
        let known = keys.compactMap { memory[$0]?.mastery(at: now) }
        guard !known.isEmpty else { return nil }
        return known.reduce(0, +) / Double(known.count)
    }

    static func stopStrength(_ stop: Stop, memory: [String: ItemMemory], at now: Date = Date()) -> Double? {
        strength(of: stop.itemKeys, memory: memory, at: now)
    }

    static func isFaded(_ stop: Stop, memory: [String: ItemMemory], at now: Date = Date()) -> Bool {
        guard let s = stopStrength(stop, memory: memory, at: now) else { return false }
        return s < fadedThreshold
    }

    static func legStrength(_ leg: Leg, memory: [String: ItemMemory], at now: Date = Date()) -> Double? {
        strength(of: leg.itemKeys, memory: memory, at: now)
    }

    static func courseStrength(_ course: Course, memory: [String: ItemMemory], at now: Date = Date()) -> Double? {
        strength(of: course.allItemKeys, memory: memory, at: now)
    }

    static func fadedStopIds(in course: Course, memory: [String: ItemMemory], at now: Date = Date()) -> [String] {
        course.stops.filter { isFaded($0, memory: memory, at: now) }.map(\.id)
    }

    /// Keys that have decayed past the threshold, weakest first.
    static func dueKeys(in course: Course, memory: [String: ItemMemory], at now: Date = Date()) -> [String] {
        course.allItemKeys
            .compactMap { key -> (String, Double)? in
                guard let m = memory[key] else { return nil }
                let mastery = m.mastery(at: now)
                return mastery < dueThreshold ? (key, mastery) : nil
            }
            .sorted { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0 < $1.0 }
            .map(\.0)
    }

    static func settledKeys(in course: Course, memory: [String: ItemMemory], at now: Date = Date()) -> [String] {
        course.allItemKeys.filter { (memory[$0]?.mastery(at: now) ?? 0) >= 0.7 }
    }

    /// "Twelve words have faded since March." A fact, not pressure.
    static func decayLine(course: Course, memory: [String: ItemMemory], at now: Date = Date()) -> String? {
        let due = dueKeys(in: course, memory: memory, at: now).filter { ItemKey.kind(of: $0) == .word }
        guard due.count >= 3 else { return nil }
        let oldest = due.compactMap { memory[$0]?.lastReviewed }.min()
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        let when = oldest.map { " since \(formatter.string(from: $0))" } ?? ""
        return "\(due.count) words have faded\(when). Five minutes puts them back."
    }

    // MARK: Warm-up

    struct WarmUpPlan: Hashable {
        enum Source: Hashable {
            case due
            /// Nothing has decayed yet, so the card offers yesterday's stop one tier up.
            /// Never an empty card, and never a fake due item.
            case replayStop(String, ExerciseTier)
        }

        var courseCode: String
        var source: Source
        var exercises: [Exercise]
        var headline: String
        var subhead: String
    }

    /// Five items, about ninety seconds. Deliberately short: it has to be doable in a queue.
    /// Composed across every course the player has, not just the active one.
    static func warmUp(courses: [Course],
                       progress: LanguageProgress,
                       countries: [String: Country] = [:],
                       at now: Date = Date(),
                       size: Int = 5) -> WarmUpPlan? {
        guard !courses.isEmpty else { return nil }
        var rng = GameRandom("warmup|\(DayIndex.today(now))")

        // Weakest first across all courses, then a couple of settled items so the warm-up is
        // not purely a list of your weaknesses.
        var candidates: [(course: Course, key: String, mastery: Double)] = []
        for course in courses {
            let memory = progress.courses[course.code]?.memory ?? [:]
            for key in dueKeys(in: course, memory: memory, at: now) {
                candidates.append((course, key, memory[key]?.mastery(at: now) ?? 0))
            }
        }
        candidates.sort { $0.mastery != $1.mastery ? $0.mastery < $1.mastery : $0.key < $1.key }

        let dueTake = min(candidates.count, Int(Double(size) * 0.7))
        var chosen = Array(candidates.prefix(dueTake))

        if chosen.count < size {
            var settled: [(Course, String, Double)] = []
            for course in courses {
                let memory = progress.courses[course.code]?.memory ?? [:]
                for key in settledKeys(in: course, memory: memory, at: now) {
                    settled.append((course, key, memory[key]?.mastery(at: now) ?? 1))
                }
            }
            chosen += settled.sampled(size - chosen.count, using: &rng)
                .map { (course: $0.0, key: $0.1, mastery: $0.2) }
        }
        // Nothing settled to leaven it with, so take the next weakest rather than a short card.
        if chosen.count < size, candidates.count > chosen.count {
            chosen += candidates[chosen.count..<min(candidates.count, size)]
        }

        guard !chosen.isEmpty else { return replayPlan(courses: courses, progress: progress) }

        let code = chosen[0].course.code
        // One ledger per course, built once: a warm-up is composed across every course the player
        // has, and each one has its own idea of what has been met.
        var gates: [String: Curriculum] = [:]
        for course in courses {
            gates[course.code] = course.curriculum(reviewed: progress.courses[course.code]?.memory ?? [:])
        }
        var exercises: [Exercise] = []
        for (i, item) in chosen.prefix(size).enumerated() {
            if let ex = exercise(for: item.key,
                                 in: item.course,
                                 tier: .learned,
                                 idPrefix: "warmup.\(DayIndex.today(now)).\(i)",
                                 rng: &rng,
                                 gate: gates[item.course.code] ?? .open) {
                exercises.append(ex)
            }
        }
        guard !exercises.isEmpty else { return replayPlan(courses: courses, progress: progress) }

        return WarmUpPlan(courseCode: code,
                          source: .due,
                          exercises: exercises,
                          headline: "Warm-up",
                          subhead: "\(exercises.count) items, about ninety seconds")
    }

    private static func replayPlan(courses: [Course], progress: LanguageProgress) -> WarmUpPlan? {
        for course in courses {
            guard let c = progress.courses[course.code] else { continue }
            let played = course.stops.filter { c.isPlayed($0.id) }
            guard let last = played.last else { continue }
            let tier = ExerciseTier(rawValue: min(2, c.record(last.id).tierPlayed + 1)) ?? .fluent
            return WarmUpPlan(courseCode: course.code,
                              source: .replayStop(last.id, tier),
                              exercises: [],
                              headline: "Yesterday's stop, harder",
                              subhead: "\(last.title) at \(tier.title.lowercased())")
        }
        return nil
    }

    /// The course header's one-tap Refresh: a ten item session across the faded stops.
    static func refresh(course: Course,
                        memory: [String: ItemMemory],
                        at now: Date = Date(),
                        size: Int = 10) -> [Exercise] {
        var rng = GameRandom("refresh|\(course.code)|\(DayIndex.today(now))")
        let gate = course.curriculum(reviewed: memory)
        let keys = dueKeys(in: course, memory: memory, at: now).prefix(size)
        return keys.enumerated().compactMap { i, key in
            exercise(for: key, in: course, tier: .learned, idPrefix: "refresh.\(i)",
                     rng: &rng, gate: gate)
        }
    }

    /// Maps a memory key back to something playable. Phrase and tip keys have no standalone
    /// drill, so they are skipped rather than faked.
    static func exercise(for key: String,
                         in course: Course,
                         tier: ExerciseTier,
                         idPrefix: String,
                         rng: inout GameRandom,
                         gate: Curriculum = .open) -> Exercise? {
        switch ItemKey.kind(of: key) {
        case .word:
            guard let id = ItemKey.wordId(from: key), let word = course.word(id) else { return nil }
            let reverse = rng.next() % 2 == 0
            return reverse
                ? ExerciseFactory.meaningToWord(word: word, course: course, tier: tier,
                                                idPrefix: idPrefix, rng: &rng, gate: gate)
                : ExerciseFactory.wordToMeaning(word: word, course: course, tier: tier,
                                                idPrefix: idPrefix, rng: &rng, gate: gate)
        case .character:
            let parts = key.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3,
                  let script = course.script(String(parts[1])),
                  let char = script.rows.flatMap(\.chars).first(where: { $0.c == String(parts[2]) })
            else { return nil }
            return ExerciseFactory.glyph(char: char, script: script, course: course,
                                         reverse: false, tier: tier, idPrefix: idPrefix,
                                         rng: &rng, gate: gate)
        case .string:
            // Without these two cases a decayed sentence or grammar point would be silently
            // unreviewable: it would sit in `dueKeys`, fall through to nil here, and never come
            // back in a warm-up.
            guard let s = course.capabilities.string(key) else { return nil }
            if course.capabilities.supports(.clozeToken),
               let ex = ExerciseFactory.clozeToken(s, course: course, tier: tier,
                                                   idPrefix: idPrefix, rng: &rng, gate: gate) {
                return ex
            }
            guard course.capabilities.supports(.sentenceBuild) else { return nil }
            return ExerciseFactory.sentenceBuild(s, course: course, tier: tier,
                                                 idPrefix: idPrefix, rng: &rng, gate: gate)
        case .grammar:
            guard let pointId = ItemKey.pointId(from: key),
                  let point = course.pack?.point(pointId) else { return nil }
            if course.capabilities.supports(.formChoice),
               let ex = ExerciseFactory.formChoice(pointId: pointId, course: course, tier: tier,
                                                   idPrefix: idPrefix, rng: &rng, gate: gate) {
                return ex
            }
            return ExerciseFactory.pointRecall(point, course: course, tier: tier,
                                               idPrefix: idPrefix, rng: &rng, gate: gate)
        case .phrase, .tip, .unknown:
            return nil
        }
    }
}

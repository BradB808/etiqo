import Foundation

/// The same memory model the rest of the app uses, verbatim. We do not build a second one:
/// `ModuleMemory` is already tuned, already understood, and already decays on a curve that
/// suits a trip horizon.
typealias ItemMemory = ModuleMemory

// MARK: - Persisted state
//
// Every struct below hand writes `init(from:)` with `decodeIfPresent` and a default for every
// key. Swift's synthesized decoder calls `decode(_:forKey:)` for non-optional properties and
// does not consult the property's default, so a file written by an older build would throw
// `.keyNotFound` and `ProgressStore.init` would fall back to a blank `UserProgress`. That is a
// silent wipe of someone's two hundred country progress. Never let these be synthesized.

struct StopRecord: Codable, Hashable {
    var completions: Int = 0
    var bestFirstTryPercent: Int = 0
    var lastCompleted: Date? = nil
    var tierPlayed: Int = 0

    init() {}

    enum CodingKeys: String, CodingKey {
        case completions, bestFirstTryPercent, lastCompleted, tierPlayed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        completions = try c.decodeIfPresent(Int.self, forKey: .completions) ?? 0
        bestFirstTryPercent = try c.decodeIfPresent(Int.self, forKey: .bestFirstTryPercent) ?? 0
        lastCompleted = try c.decodeIfPresent(Date.self, forKey: .lastCompleted)
        tierPlayed = try c.decodeIfPresent(Int.self, forKey: .tierPlayed) ?? 0
    }
}

struct CourseProgress: Codable, Hashable {
    var code: String = ""
    var startedAt: Date = Date()
    var lastPlayed: Date? = nil
    var memory: [String: ItemMemory] = [:]
    var stops: [String: StopRecord] = [:]
    var legTier: [String: Int] = [:]          // leg id to 0 learned, 1 polished, 2 fluent
    var unlockedLegs: Int = 1                 // placement can raise this
    var customsCardIds: [String] = []
    var departureAt: Date? = nil
    var fluentAt: Date? = nil
    var placementDone: Bool = false
    var totalAnswered: Int = 0
    var totalCorrect: Int = 0
    var bestCombo: Int = 0
    var bestMatchSeconds: Double? = nil
    /// The once per course route draw. Nil means it has not happened yet, which is exactly what
    /// every existing save file will decode to, and that is the right answer for them: a course
    /// already in progress draws its path once more and then never again.
    var routeDrawnAt: Date? = nil
    /// Which grammar pack version this progress was played against, so a later correction can
    /// invalidate the affected memory keys rather than silently contradicting what was taught.
    /// Nil on every file written before packs existed, and on every course that has no pack.
    var packVersion: Int? = nil

    init() {}
    init(code: String) { self.code = code }

    enum CodingKeys: String, CodingKey {
        case code, startedAt, lastPlayed, memory, stops, legTier, unlockedLegs, customsCardIds
        case departureAt, fluentAt, placementDone, totalAnswered, totalCorrect, bestCombo, bestMatchSeconds
        case routeDrawnAt, packVersion
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code) ?? ""
        startedAt = try c.decodeIfPresent(Date.self, forKey: .startedAt) ?? Date()
        lastPlayed = try c.decodeIfPresent(Date.self, forKey: .lastPlayed)
        memory = try c.decodeIfPresent([String: ItemMemory].self, forKey: .memory) ?? [:]
        stops = try c.decodeIfPresent([String: StopRecord].self, forKey: .stops) ?? [:]
        legTier = try c.decodeIfPresent([String: Int].self, forKey: .legTier) ?? [:]
        unlockedLegs = try c.decodeIfPresent(Int.self, forKey: .unlockedLegs) ?? 1
        customsCardIds = try c.decodeIfPresent([String].self, forKey: .customsCardIds) ?? []
        departureAt = try c.decodeIfPresent(Date.self, forKey: .departureAt)
        fluentAt = try c.decodeIfPresent(Date.self, forKey: .fluentAt)
        placementDone = try c.decodeIfPresent(Bool.self, forKey: .placementDone) ?? false
        totalAnswered = try c.decodeIfPresent(Int.self, forKey: .totalAnswered) ?? 0
        totalCorrect = try c.decodeIfPresent(Int.self, forKey: .totalCorrect) ?? 0
        bestCombo = try c.decodeIfPresent(Int.self, forKey: .bestCombo) ?? 0
        bestMatchSeconds = try c.decodeIfPresent(Double.self, forKey: .bestMatchSeconds)
        // Both new in v2. `decodeIfPresent` rather than `decode` for the reason stated at the top
        // of this file: the synthesized decoder does not consult a property's default value, so a
        // file written by any earlier build would throw `.keyNotFound` here and `ProgressStore`
        // would fall back to a blank `UserProgress`. That is a silent wipe of someone's whole
        // language history, and it is one missing question mark away at all times.
        routeDrawnAt = try c.decodeIfPresent(Date.self, forKey: .routeDrawnAt)
        packVersion = try c.decodeIfPresent(Int.self, forKey: .packVersion)
    }

    func record(_ stopId: String) -> StopRecord { stops[stopId] ?? StopRecord() }
    func isPlayed(_ stopId: String) -> Bool { record(stopId).completions > 0 }
    func tier(of legId: String) -> ExerciseTier {
        ExerciseTier(rawValue: legTier[legId] ?? 0) ?? .learned
    }
    func hasTier(_ tier: ExerciseTier, for legId: String) -> Bool {
        guard let raw = legTier[legId] else { return false }
        return raw >= tier.rawValue
    }
    var isComplete: Bool { departureAt != nil }
}

struct LanguageProgress: Codable, Hashable {
    var courses: [String: CourseProgress] = [:]
    var activeCourseId: String? = nil
    var lastWarmUpDay: Int? = nil
    var warmUpsDone: Int = 0
    var hideTimers: Bool = false
    var schemaVersion: Int = 1

    init() {}

    enum CodingKeys: String, CodingKey {
        case courses, activeCourseId, lastWarmUpDay, warmUpsDone, hideTimers, schemaVersion
    }

    /// Hand written on purpose: every key is optional with a default, so a file written by any
    /// past or future version decodes into a valid value. Never make this synthesized.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        courses = try c.decodeIfPresent([String: CourseProgress].self, forKey: .courses) ?? [:]
        activeCourseId = try c.decodeIfPresent(String.self, forKey: .activeCourseId)
        lastWarmUpDay = try c.decodeIfPresent(Int.self, forKey: .lastWarmUpDay)
        warmUpsDone = try c.decodeIfPresent(Int.self, forKey: .warmUpsDone) ?? 0
        hideTimers = try c.decodeIfPresent(Bool.self, forKey: .hideTimers) ?? false
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
    }

    var startedCodes: [String] {
        courses.values.sorted { ($0.lastPlayed ?? $0.startedAt) > ($1.lastPlayed ?? $1.startedAt) }
            .map(\.code)
    }
}

// MARK: - Miles
//
// One economy. The game pays into the same currency, the same level, the same rank.

extension Miles {
    static let wordCorrectFirstTry = 6
    static let wordCorrectRequeued = 2
    static let stopComplete = 15
    static let stopPerfectBonus = 10
    static let checkpointPass = 30
    static let situationPass = 25
    static let legLearned = 60
    static let legPolished = 40
    static let legFluent = 60
    static let departure = 250      // deliberately equal to Miles.sealed
    static let warmUpDone = 20
    static let matchNewBest = 5
}

// MARK: - What a finished session gave back

struct SessionAward: Hashable {
    var miles: Int = 0
    var isPerfect: Bool = false
    var stopFirstCompletion: Bool = false
    var legCompleted: String? = nil
    var tierClaimed: ExerciseTier? = nil
    var unlockedNextLeg: Bool = false
    /// True the first time Departure is passed. The caller fires the visa ceremony: the
    /// celebration case for it lives in Progress.swift and is not ours to add.
    var earnedVisa: Bool = false
    /// How many percentage points short of the visa a Departure run fell. Nil unless this was
    /// Departure and the visa is still unearned.
    var visaShortfall: Int? = nil
    var newCards: [CustomsCard] = []
}

// MARK: - Store API
//
// The UI calls these. The UI never writes `progress.data` itself.

extension ProgressStore {

    var language: LanguageProgress { data.language ?? LanguageProgress() }

    var activeCourseCode: String? { language.activeCourseId }

    func courseProgress(_ code: String) -> CourseProgress {
        language.courses[code] ?? CourseProgress(code: code)
    }

    func hasCourse(_ code: String) -> Bool { language.courses[code] != nil }

    var startedCourseCodes: [String] { language.startedCodes }

    // MARK: Starting and switching

    func startCourse(_ code: String) {
        updateLanguage { lang in
            if lang.courses[code] == nil {
                var c = CourseProgress(code: code)
                c.startedAt = Date()
                lang.courses[code] = c
            }
            lang.activeCourseId = code
        }
    }

    func setActiveCourse(_ code: String?) {
        updateLanguage { $0.activeCourseId = code }
    }

    func setHideTimers(_ on: Bool) {
        updateLanguage { $0.hideTimers = on }
    }

    // MARK: Route migration

    /// Bumped when the shape of the route changes in a way that moves stop ids. 2 is the alphabet
    /// moving to the front of every course.
    static let routeSchemaVersion = 2

    /// Carry a mid-course learner across a route change, once per install.
    ///
    /// `CourseProgress.stops` is keyed by stop id and the ids of the script stops moved, so
    /// without this a Japanese learner eleven stops in would have opened the app to nine untouched
    /// hiragana stops they had already cleared. Legs, tiers, memory and Miles are all keyed by
    /// something else and are untouched: only the ticks move, and they move to the same run they
    /// were earned on.
    ///
    /// Called from the Learn tab, which is the only screen that reads a stop record, and which
    /// builds every started course before it draws anything.
    func migrateRoutes(_ courses: [Course]) {
        guard data.language != nil, language.schemaVersion < Self.routeSchemaVersion else { return }
        updateLanguage { lang in
            for course in courses {
                guard var c = lang.courses[course.code] else { continue }
                let map = CourseBuilder.legacyScriptStopIds(code: course.code,
                                                            scripts: course.scripts,
                                                            route: course.legs)
                guard !map.isEmpty else { continue }
                // Rebuilt rather than edited in place: two ids swap addresses whenever a run moves
                // into a slot another run has just left, and moving them one at a time deletes the
                // record that had already arrived.
                var moved: [String: StopRecord] = [:]
                for (id, record) in c.stops { moved[map[id] ?? id] = record }
                c.stops = moved
                lang.courses[course.code] = c
            }
            lang.schemaVersion = Self.routeSchemaVersion
        }
    }

    func resetCourse(_ code: String) {
        updateLanguage { lang in
            lang.courses[code] = nil
            if lang.activeCourseId == code { lang.activeCourseId = lang.courses.keys.sorted().first }
        }
    }

    /// Credited legs are unlocked, not completed. Their words are seeded one rung up so they
    /// decay on the normal curve and come back in a warm-up within about nine days. Placement
    /// buys a head start, not a hollow trophy.
    ///
    /// `miles` is what the run actually tallied. The player is shown "+6 mi" on every correct
    /// answer, so it has to be paid; placement runs once per course, which is why paying it is
    /// not a grind.
    func applyPlacement(_ outcome: CourseBuilder.PlacementOutcome,
                        course: Course,
                        miles: Int = 0,
                        at now: Date = Date()) {
        updateLanguage { lang in
            var c = lang.courses[course.code] ?? CourseProgress(code: course.code)
            c.unlockedLegs = max(c.unlockedLegs, outcome.unlockedLegs)
            c.placementDone = true
            for id in outcome.seededWordIds {
                c.memory[ItemKey.word(id)] = ItemMemory(strength: 20, lastReviewed: now)
            }
            lang.courses[course.code] = c
        }
        award(miles)
        touchStreak()
        checkBadges()
        flush()
    }

    func markPlacementSkipped(_ code: String) {
        updateLanguage { lang in
            var c = lang.courses[code] ?? CourseProgress(code: code)
            c.placementDone = true
            lang.courses[code] = c
        }
    }

    // MARK: Finishing a session

    /// First-try percentage the Departure stop has to clear for the visa.
    static let visaPercent = 70

    @discardableResult
    func finishSession(_ result: SessionResult, course: Course, at now: Date = Date()) -> SessionAward {
        var outcome = SessionAward()
        var milesToAward = result.miles

        updateLanguage { lang in
            var c = lang.courses[course.code] ?? CourseProgress(code: course.code)
            c.lastPlayed = now
            c.totalAnswered += result.graded
            c.totalCorrect += result.firstTry
            c.bestCombo = max(c.bestCombo, result.bestCombo)

            for (key, passed) in result.reviews {
                var memory = c.memory[key] ?? ItemMemory(strength: 10, lastReviewed: now)
                memory.review(passed: passed, at: now)
                c.memory[key] = memory
            }
            for card in result.customsCards where !c.customsCardIds.contains(card.id) {
                c.customsCardIds.append(card.id)
                outcome.newCards.append(card)
            }
            if let seconds = result.matchSeconds {
                if c.bestMatchSeconds == nil || seconds < (c.bestMatchSeconds ?? .greatestFiniteMagnitude) {
                    c.bestMatchSeconds = seconds
                    milesToAward += Miles.matchNewBest
                }
            }

            var record = c.record(result.stopId)
            outcome.stopFirstCompletion = record.completions == 0
            record.completions += 1
            record.bestFirstTryPercent = max(record.bestFirstTryPercent, result.firstTryPercent)
            record.lastCompleted = now
            record.tierPlayed = max(record.tierPlayed, result.tier.rawValue)
            c.stops[result.stopId] = record

            milesToAward += Miles.stopComplete
            if result.isPerfect { milesToAward += Miles.stopPerfectBonus }
            outcome.isPerfect = result.isPerfect

            switch result.stopKind {
            case .situation:
                milesToAward += Miles.situationPass
            case .checkpoint:
                milesToAward += Miles.checkpointPass
                // Tiers, once earned, are permanent. Decay is shown separately and never takes
                // one away, exactly as `CountryProgress` already states for stamps.
                if let claimed = tierEarned(by: result), !c.hasTier(claimed, for: result.legId) {
                    c.legTier[result.legId] = claimed.rawValue
                    outcome.tierClaimed = claimed
                    milesToAward += milesForTier(claimed)
                }
                outcome.legCompleted = result.legId
                let legIndex = (course.legs.filter { !$0.isPrologue }
                    .firstIndex { $0.id == result.legId } ?? 0) + 1
                if legIndex + 1 > c.unlockedLegs {
                    c.unlockedLegs = legIndex + 1
                    outcome.unlockedNextLeg = true
                }
            case .departure:
                if c.departureAt == nil, result.firstTryPercent >= Self.visaPercent {
                    c.departureAt = now
                    milesToAward += Miles.departure
                    outcome.earnedVisa = true
                } else if c.departureAt == nil {
                    // Below the bar the run is still recorded, so the path shows a tick and the
                    // player has no way to tell why no visa arrived. The summary says it instead
                    // of leaving them to guess.
                    outcome.visaShortfall = Self.visaPercent - result.firstTryPercent
                }
                let wordLegs = course.legs.filter { !$0.isPrologue }
                if c.fluentAt == nil, wordLegs.allSatisfy({ c.hasTier(.fluent, for: $0.id) }) {
                    c.fluentAt = now
                }
            default:
                break
            }

            lang.courses[course.code] = c
            lang.activeCourseId = course.code
        }

        outcome.miles = milesToAward
        award(milesToAward)
        touchStreak()
        checkBadges()
        // `updateLanguage` has already saved, but these three only mutate memory: `touchStreak`
        // returns at its guard on a day already counted and neither `award` nor `checkBadges`
        // writes. Without this the stop is on disk and the Miles it paid are not.
        flush()
        return outcome
    }

    /// Polished needs 90 percent first try on a replayed checkpoint, Fluent needs all of it.
    private func tierEarned(by result: SessionResult) -> ExerciseTier? {
        switch result.tier {
        case .learned:  return .learned
        case .polished: return result.firstTryPercent >= 90 ? .polished : nil
        case .fluent:   return result.firstTryPercent >= 100 ? .fluent : nil
        }
    }

    private func milesForTier(_ tier: ExerciseTier) -> Int {
        switch tier {
        case .learned:  return Miles.legLearned
        case .polished: return Miles.legPolished
        case .fluent:   return Miles.legFluent
        }
    }

    // MARK: Warm-up

    func completeWarmUp(_ result: SessionResult, courseCode: String, at now: Date = Date()) {
        updateLanguage { lang in
            var c = lang.courses[courseCode] ?? CourseProgress(code: courseCode)
            for (key, passed) in result.reviews {
                var memory = c.memory[key] ?? ItemMemory(strength: 10, lastReviewed: now)
                memory.review(passed: passed, at: now)
                c.memory[key] = memory
            }
            c.lastPlayed = now
            c.totalAnswered += result.graded
            c.totalCorrect += result.firstTry
            lang.courses[courseCode] = c
            lang.lastWarmUpDay = DayIndex.today(now)
            lang.warmUpsDone += 1
        }
        award(result.miles + Miles.warmUpDone)
        touchStreak()
        checkBadges()
        // `lastWarmUpDay` is already on disk, so without this the day's warm-up is spent and the
        // Miles it paid are gone.
        flush()
    }

    var warmUpAvailable: Bool { language.lastWarmUpDay != DayIndex.today() }

    /// The header's one-tap Refresh across faded stops. It pays its reviews into memory and its
    /// miles into the economy, but it is not the daily warm-up and never consumes it.
    func recordReview(_ result: SessionResult, courseCode: String, at now: Date = Date()) {
        updateLanguage { lang in
            var c = lang.courses[courseCode] ?? CourseProgress(code: courseCode)
            for (key, passed) in result.reviews {
                var memory = c.memory[key] ?? ItemMemory(strength: 10, lastReviewed: now)
                memory.review(passed: passed, at: now)
                c.memory[key] = memory
            }
            c.lastPlayed = now
            c.totalAnswered += result.graded
            c.totalCorrect += result.firstTry
            lang.courses[courseCode] = c
        }
        award(result.miles)
        touchStreak()
        checkBadges()
        flush()
    }

    // MARK: The path

    /// Linear, one path, no branching. Stop n unlocks when stop n minus one has been played, a
    /// leg behind the frontier is open as a block, and nothing is ever re-locked: decay changes
    /// how a stop looks, never whether you can play it.
    ///
    /// `unlockedLegs` is the frontier, raised by a checkpoint and by placement. Legs strictly
    /// behind it are open in full, which is what makes a credited placement mean anything: while
    /// this also demanded the immediately preceding stop, five credited legs opened nothing and
    /// the expert was told otherwise and then made to start from stop one.
    func isUnlocked(_ stop: Stop, in course: Course) -> Bool {
        let c = courseProgress(course.code)
        if c.isPlayed(stop.id) { return true }
        let wordLegs = course.legs.filter { !$0.isPrologue }
        if let legIndex = wordLegs.firstIndex(where: { $0.id == stop.legId }) {
            if legIndex + 1 > c.unlockedLegs { return false }
            if legIndex + 1 < c.unlockedLegs { return true }
        }
        let all = course.stops
        guard let i = all.firstIndex(where: { $0.id == stop.id }) else { return false }
        guard i > 0 else { return true }
        return c.isPlayed(all[i - 1].id)
    }

    /// Where the cursor sits: the first stop that has never been played. Nil once the course is
    /// finished, so a completed Departure node is not left wearing a cursor ring and a START pill
    /// for the rest of the course's life.
    func cursorStop(in course: Course) -> Stop? {
        let c = courseProgress(course.code)
        return course.stops.first { !c.isPlayed($0.id) && isUnlocked($0, in: course) }
    }

    func stopRecord(_ stopId: String, in course: Course) -> StopRecord {
        courseProgress(course.code).record(stopId)
    }

    /// The tier a replay of this stop should run at. One above what has been played, capped.
    func nextTier(for stop: Stop, in course: Course) -> ExerciseTier {
        let record = stopRecord(stop.id, in: course)
        guard record.completions > 0 else { return .learned }
        return ExerciseTier(rawValue: min(2, record.tierPlayed + 1)) ?? .fluent
    }

    /// The route draws itself once per course, ever. After that the path is simply there.
    func markRouteDrawn(_ code: String, at now: Date = Date()) {
        guard courseProgress(code).routeDrawnAt == nil else { return }
        updateLanguage { lang in
            var c = lang.courses[code] ?? CourseProgress(code: code)
            c.routeDrawnAt = now
            lang.courses[code] = c
        }
    }

    func shouldDrawRoute(_ code: String) -> Bool { courseProgress(code).routeDrawnAt == nil }

    /// Records which pack version the learner has been taught against. A later correction can
    /// then invalidate exactly the grammar keys it affects rather than the whole course.
    func recordPackVersion(_ course: Course) {
        guard let version = course.pack?.version,
              courseProgress(course.code).packVersion != version else { return }
        updateLanguage { lang in
            var c = lang.courses[course.code] ?? CourseProgress(code: course.code)
            if let old = c.packVersion, old != version {
                // The pack changed under a learner who has already answered against it. Those
                // answers are no longer evidence, so the grammar keys go and the vocabulary
                // stays: the words were never in question.
                c.memory = c.memory.filter { ItemKey.kind(of: $0.key) != .grammar }
            }
            c.packVersion = version
            lang.courses[course.code] = c
        }
    }

    func customsCards(for course: Course) -> [CustomsCard] {
        let ids = Set(courseProgress(course.code).customsCardIds)
        return course.phrases.filter { ids.contains($0.id) }.map(\.card)
    }
}

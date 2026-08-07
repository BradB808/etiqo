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
    ///
    /// `canPlay` rather than `isUnlocked`, because the cursor is a promise: it wears a ring and a
    /// START pill and it is what the path scrolls to. Parking it on the first stop of unit 4 would
    /// point a non payer at a tap that opens a paywall instead of a session, which reads as the app
    /// being broken rather than as an offer. Nil now has a second meaning, "walled rather than
    /// finished", and `landingStop(in:)` below is what tells the two apart.
    func cursorStop(in course: Course) -> Stop? {
        let c = courseProgress(course.code)
        return course.stops.first { !c.isPlayed($0.id) && canPlay($0, in: course) }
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

// MARK: - The paid boundary
//
// Everything below is presentation layered over progress, never progress itself. It reads a built
// `Course` and the StoreKit entitlement and it writes nothing at all: no key joins the save file,
// `isUnlocked` keeps its meaning and every one of its callers, and `finishSession` and
// `applyPlacement` are untouched. That is what makes the purchase moment honest. A learner who pays
// finds their history exactly as they left it, because the lock was never written into it, and a
// learner who is refunded loses no stop they actually played.
//
// The lock is a question asked ABOUT a stop, never a filter OVER the route. `course.legs` and
// `course.stops` are never trimmed. Trimming would renumber every stop after the cut, change what
// each checkpoint believes has been taught, make `Course.stopAfter` lie, break the curriculum gate
// and fail the structure check on all 119 courses.

enum Paywall {

    /// Permanent, and byte identical in three places: here, `EtiqoProducts.storekit`, and the App
    /// Store Connect product. Drift does not throw. `Product.products(for:)` silently EXCLUDES an
    /// identifier the App Store does not recognise, so the symptom of a typo is a paywall with no
    /// price rather than an error anybody would notice in a log.
    static let productID = "com.etiqo.app.unlock.all"

    /// Free units per language, forever, with no clock and no account. One constant, so the
    /// boundary is one edit rather than a literal 3 scattered across a predicate, a view and a
    /// sentence, and so nothing bakes the number into a permanent string.
    static let freeUnitCount = 3

    /// Whether THIS RELEASE sells the unlock at all.
    ///
    /// False for 1.0, which ships free with no in-app purchase, because the Canadian GST/HST
    /// registration that Apple's Paid Apps Agreement depends on is still outstanding and the app is
    /// finished. Version 1.1 turns this on once that clears.
    ///
    /// Everything the purchase needs stays in the binary and stays tested: `EntitlementStore`, the
    /// StoreKit listener, `PaywallView`, the free-unit boundary and the lock states. None of it is
    /// reachable while this is false, because `paidUnlocked` answers true for everyone, so no stop
    /// is ever paid-locked, no lock glyph draws, and neither paywall trigger can fire. Turning the
    /// purchase on later is this one line plus a build.
    ///
    /// Deliberately NOT the same switch as `unlockedForTesting`, and the difference is the point:
    ///   - `unlockedForTesting` is a temporary escape hatch, and `GameSelfTest` FAILS while it is
    ///     true, so a build can never ship with it left on by accident.
    ///   - `sellsUpgrade` is a considered release decision. False is a correct, shippable state,
    ///     so it carries no tripwire.
    static let sellsUpgrade = false

    /// TEMPORARY, AND IT MUST BE FALSE BEFORE ANY APP STORE SUBMISSION.
    ///
    /// True opens every unit in every language regardless of entitlement. It exists because the
    /// Paid Apps Agreement is still Pending User Info, so no purchase can complete in sandbox or on
    /// TestFlight, and a build with the wall live would let a tester see three units of each course
    /// and nothing else, with a dead button as the only way forward.
    ///
    /// This is not defended by discipline. `GameSelfTest` fails outright while it is true, and the
    /// harness is run before every submission, so the tripwire is what catches it rather than
    /// somebody remembering. Flip it to false, watch the harness go green, then archive.
    static let unlockedForTesting = false

    /// The whole app's answer to "has the full course been paid for?".
    ///
    /// A closure rather than a mirrored `Bool`, and the reason is SwiftUI rather than taste: called
    /// from inside a view body it reads `EntitlementStore.isUnlocked` at the point of use, so
    /// Observation registers the entitlement store as a dependency of every screen that asks, and
    /// the path repaints itself in the same pass the purchase lands in. A plain stored mirror is
    /// invisible to Observation, and the most important frame in the app would sit stale until
    /// something unrelated invalidated it.
    ///
    /// Wired exactly once, in `EtiqoApp`, and nowhere else:
    ///
    ///     Paywall.entitlement = { entitlement.isUnlocked }
    ///
    /// Defaults to permissive because the entitlement is genuinely unknown until StoreKit's first
    /// pass completes, which is the same call `EntitlementStore.isUnlocked` makes and for the same
    /// reason: a few milliseconds of openness costs a tap a non payer has already earned, while a
    /// wall flashed over a paying customer's own content costs a one star review on every cold
    /// launch.
    nonisolated(unsafe) static var entitlement: () -> Bool = { true }

    // Course content is immutable for a given code within a process, and `freeLegIds` is asked once
    // per node while a 321 stop path scrolls, so the answer is computed once per course. The leg
    // count joins the key because a rebuilt course is the only way the answer could change, and a
    // stale entry here would be a silently wrong boundary rather than a visible bug.
    private nonisolated(unsafe) static var freeLegCache: [String: Set<String>] = [:]
    private static let freeLegCacheLock = NSLock()

    static func freeLegIds(for course: Course) -> Set<String> {
        let key = "\(course.code)|\(course.legs.count)"
        freeLegCacheLock.lock()
        defer { freeLegCacheLock.unlock() }
        if let hit = freeLegCache[key] { return hit }
        let ids = computeFreeLegIds(for: course)
        freeLegCache[key] = ids
        return ids
    }

    private static func computeFreeLegIds(for course: Course) -> Set<String> {
        // A phrasebook language is free end to end, and this is the first thing checked because it
        // decides 98 of the 119.
        //
        // Every language gets an eight unit route whether or not anybody authored a course for it,
        // because `CourseBuilder.build` lays the same spine over the fifty word lexicon. Charging
        // for units four to eight of that spine would be charging for twenty five more words out of
        // the same fifty, on a row the picker has already labelled "Traveller essentials, 50 words".
        // It is defensible and it is not worth defending: it is the likeliest refund in the app and
        // the one claim a reviewer could read as overselling under guideline 2.3.1.
        //
        // So the unlock sells authored courses. That also keeps the promise self maintaining: a
        // language authored later becomes paid content the day its JSON lands, with no edit here.
        guard course.isAuthored else { return Set(course.legs.map(\.id)) }

        let units = course.units
        // The degenerate case is stated rather than left to `prefix` to decide silently: a course
        // with three units or fewer has nothing to sell, so Departure is free too instead of being
        // a paid one stop stub. No shipping course is in that state today.
        guard units.count > freeUnitCount else { return Set(course.legs.map(\.id)) }
        var ids = Set(course.legs.filter(\.isPrologue).map(\.id))
        ids.formUnion(units.prefix(freeUnitCount).map(\.id))
        return ids
    }
}

extension Leg {

    /// The single stop finale. The same test as `CoursePathView.isFinale`, hoisted here so the
    /// numbering the learner reads on the band and the boundary they are sold agree by
    /// construction rather than by two copies that drift.
    var isDeparture: Bool { stops.count == 1 && stops.first?.kind == .departure }
}

extension Course {

    /// The legs the learner reads as 01, 02, 03: neither the prologue nor Departure. Twelve of them
    /// on an authored course, eight on a phrasebook course whose spine legs simply are its units.
    /// One rule serves both kinds and there must not be a special case.
    var units: [Leg] { legs.filter { !$0.isPrologue && !$0.isDeparture } }

    /// The number printed on the band, or nil for the prologue and for Departure, which have none.
    func unitNumber(ofLeg legId: String) -> Int? {
        units.firstIndex { $0.id == legId }.map { $0 + 1 }
    }

    /// Free forever, in every language, with no clock and no account: the prologue where one
    /// exists, plus the first three units.
    ///
    /// Derived from leg IDENTITY and never from leg index. `prologueLeg` returns nil on the twelve
    /// Latin script authored courses by design, so `legs[3]` is unit 3 on the nine script courses
    /// and unit 4 on the rest: `legs.prefix(4)` would give a fourth unit away on every Spanish
    /// sized course while looking perfectly correct on Japanese.
    ///
    /// The prologue is in here unconditionally. It is the only place the alphabet is taught, and
    /// selling unit 4 of Japanese to somebody who has not been allowed to read hiragana is not a
    /// business model. The script rows staged into later units stay paid, because they are those
    /// units' content.
    var freeLegIds: Set<String> { Paywall.freeLegIds(for: self) }
}

/// Three states rather than a Bool, because "not reached yet" and "paid" are opposite messages.
/// The first says you may not yet and the way through is to play; the second says you may right
/// now and the way through is to buy. Drawing the second as the first tells a willing customer
/// their money is not wanted and makes the app look broken to everyone else.
enum StopLockState: Equatable {
    case open
    case notReached
    case paid
}

extension ProgressStore {

    /// Mirrors `EntitlementStore.isUnlocked`.
    ///
    /// Computed rather than stored, and deliberately absent from `UserProgress`: `resetEverything`
    /// blanks that struct, and a customer who taps "delete my data" must not also lose the thing
    /// they paid for. Assignment works, so the plain mirror in `EtiqoApp` compiles, but installing
    /// `Paywall.entitlement` once is the wiring to prefer. See the note on that property.
    var paidUnlocked: Bool {
        // One place, so neither switch can be honoured on the path and missed by the player, which
        // is exactly how the "Keep going" bypass happened. A release that does not sell the upgrade
        // answers true for everyone, and every lock, caption and paywall trigger downstream reads
        // this one predicate.
        get { !Paywall.sellsUpgrade || Paywall.unlockedForTesting || Paywall.entitlement() }
        set { Paywall.entitlement = { newValue } }
    }

    /// Beyond the free boundary and not paid for. Pure: no I/O, no StoreKit, no writes.
    func isPaidLocked(_ stop: Stop, in course: Course) -> Bool {
        if paidUnlocked { return false }
        // A played stop is free forever, whatever the entitlement says a year from now. Without
        // this, one failed entitlement read would re-lock work the learner has already finished,
        // which is the most corrosive thing a paywall can do, and a refund would confiscate stops
        // they genuinely played rather than just closing the ones they never opened.
        if courseProgress(course.code).isPlayed(stop.id) { return false }
        return !course.freeLegIds.contains(stop.legId)
    }

    /// The band's lock, and the folded strip's caption. A unit is locked only when nothing in it
    /// may be played: a unit the learner has already walked partway into keeps its ordinary
    /// treatment, so a refund never puts a lock glyph over stops that are still theirs.
    func isPaidLocked(_ leg: Leg, in course: Course) -> Bool {
        guard !leg.stops.isEmpty else { return false }
        return leg.stops.allSatisfy { isPaidLocked($0, in: course) }
    }

    /// What every path that can START a session must ask, in the model and not only in a
    /// `.disabled` modifier. `isUnlocked` keeps meaning progression and keeps all of its callers.
    func canPlay(_ stop: Stop, in course: Course) -> Bool {
        isUnlocked(stop, in: course) && !isPaidLocked(stop, in: course)
    }

    /// What the path draws with. Paid outranks not reached: for a non payer a unit 7 stop is both,
    /// and "buy" is the true and useful thing to say about it.
    func lockState(_ stop: Stop, in course: Course) -> StopLockState {
        if isPaidLocked(stop, in: course) { return .paid }
        return isUnlocked(stop, in: course) ? .open : .notReached
    }

    /// The next stop, but only when it may actually be played. This is the one real hole a paywall
    /// opens, and it is invisible in every screenshot because the path draws correctly and the path
    /// is not what is being tapped.
    ///
    /// `Course.stopAfter` is pure route arithmetic and asks progress nothing. That is harmless
    /// today, since finishing stop n is exactly what unlocks stop n plus one, and it becomes the
    /// bypass the moment there is a boundary: finish the unit 3 checkpoint, tap Keep going, and be
    /// inside unit 4 with no node tap and no path interaction at all. `finishSession` would then
    /// record that stop and raise `unlockedLegs`, so the bypass would persist in the save file and
    /// repeat, one tap at a time, through all 321 stops of Spanish.
    func playableStopAfter(_ stopId: String, in course: Course) -> Stop? {
        guard let next = course.stopAfter(stopId) else { return nil }
        return canPlay(next, in: course) ? next : nil
    }

    /// True when there IS a next stop and the boundary is the only thing in its way. Tells the
    /// summary's wall state apart from the end of the course, which has no next stop at all and
    /// must keep saying so.
    func isWalled(after stopId: String, in course: Course) -> Bool {
        guard let next = course.stopAfter(stopId) else { return false }
        return isPaidLocked(next, in: course)
    }

    /// The leg the path should open on when there is no cursor because the learner is walled.
    ///
    /// Nil means the cursor is either present or genuinely absent because the course is finished,
    /// and the caller keeps its existing behaviour. Without this, "no cursor" keeps meaning
    /// "finished" and a walled learner opens folded on Departure, which is both wrong and the least
    /// encouraging screen in the app.
    func walledLegId(in course: Course) -> String? {
        guard cursorStop(in: course) == nil else { return nil }
        guard course.stops.contains(where: { isPaidLocked($0, in: course) }) else { return nil }
        return course.legs.last { course.freeLegIds.contains($0.id) && !$0.stops.isEmpty }?.id
    }

    /// Where the path should land and scroll to: the cursor when there is one, otherwise the edge
    /// of the free units when the reason there is no cursor is the wall. Nil keeps the existing
    /// "give up quietly" behaviour for a finished course.
    func landingStop(in course: Course) -> Stop? {
        if let cursor = cursorStop(in: course) { return cursor }
        guard let legId = walledLegId(in: course) else { return nil }
        return course.leg(legId)?.stops.last
    }

    /// The deepest unit the frontier has opened in full, as the number printed on the band, for the
    /// sentence placement prints. Nil when nothing is open in full yet, and nil when the frontier
    /// has reached Departure, which carries no unit number.
    ///
    /// Placement is not clamped and `applyPlacement` is not touched: it is a measurement rather
    /// than a sale, it runs once per course, and cutting the credit to three would destroy
    /// something the learner earned and can never re-earn. The paid predicate composes on top of
    /// the frontier instead, so a learner placed into unit 7 without paying plays the prologue and
    /// units 1 to 3 like everybody else while units 4 to 7 read as paid rather than as unreached,
    /// and the whole credit is live the instant a purchase lands, with no re-run and no "take the
    /// test again". What has to change is the sentence: "the rest is yours to play" is false for a
    /// non payer, and a paywall must never sell what it then refuses to deliver.
    ///
    /// `unlockedLegs` counts over `legs.filter { !$0.isPrologue }`, and that list ENDS WITH
    /// Departure, so it is not unit numbering and arithmetic on it alone inherits an off by
    /// Departure error. `isUnlocked` opens a leg in full one rung BEHIND the frontier, hence the
    /// minus two. Index into that space, then translate through leg identity.
    func openedUnitNumber(in course: Course) -> Int? {
        let wordLegs = course.legs.filter { !$0.isPrologue }
        let index = courseProgress(course.code).unlockedLegs - 2
        guard index >= 0, index < wordLegs.count else { return nil }
        return course.unitNumber(ofLeg: wordLegs[index].id)
    }
}

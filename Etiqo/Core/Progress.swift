import SwiftUI
import Observation

// MARK: - Memory model
//
// Each module carries a review interval. Mastery is modelled recall, not a checkbox,
// so "I read it three months ago" and "I read it today" are honestly different.
//
// Every persisted struct below hand writes `init(from:)` with `decodeIfPresent` and a default
// for every key, for the reason already written down in `GameProgress.swift`: Swift's synthesized
// decoder calls `decode(_:forKey:)` for non-optional properties and never consults the property's
// default, so a file written by an older build throws `.keyNotFound`, `ProgressStore.init` falls
// back to a blank `UserProgress`, and somebody's two hundred destinations are gone. The rule was
// stated there and not applied here, and a save file from before `modulesOpened` existed really
// did reset on launch. Never let these be synthesized.

struct ModuleMemory: Codable, Hashable {
    var strength: Double = 10          // days
    var lastReviewed: Date = Date()

    init(strength: Double = 10, lastReviewed: Date = Date()) {
        self.strength = strength
        self.lastReviewed = lastReviewed
    }

    enum CodingKeys: String, CodingKey { case strength, lastReviewed }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        strength = try c.decodeIfPresent(Double.self, forKey: .strength) ?? 10
        lastReviewed = try c.decodeIfPresent(Date.self, forKey: .lastReviewed) ?? Date()
    }

    static let ladder: [Double] = [10, 20, 45, 90, 180]

    func mastery(at now: Date = Date()) -> Double {
        let days = max(0, now.timeIntervalSince(lastReviewed) / 86_400)
        return min(1, exp(-days / max(1, strength)))
    }

    /// A pass climbs one rung, a miss drops exactly one rung, never to zero.
    mutating func review(passed: Bool, at now: Date = Date()) {
        let i = Self.ladder.firstIndex { $0 >= strength } ?? 0
        strength = passed ? Self.ladder[min(i + 1, Self.ladder.count - 1)] : Self.ladder[max(i - 1, 0)]
        lastReviewed = now
    }
}

/// Missed questions come back on a short 3-box schedule. The trip horizon is two weeks,
/// not two years, so this deliberately isn't a full spaced-repetition scheduler.
struct ReviewCard: Codable, Hashable, Identifiable {
    var countryId: String
    var questionId: String
    var box: Int = 1                   // 1 → +1 day, 2 → +3 days, 3 → +7 days
    var dueDay: Int

    init(countryId: String, questionId: String, box: Int = 1, dueDay: Int) {
        self.countryId = countryId
        self.questionId = questionId
        self.box = box
        self.dueDay = dueDay
    }

    enum CodingKeys: String, CodingKey { case countryId, questionId, box, dueDay }

    /// The two ids and the due day identify the card, so those stay required: a card missing one
    /// of them is not a card. Only `box` carries a default here.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        countryId = try c.decode(String.self, forKey: .countryId)
        questionId = try c.decode(String.self, forKey: .questionId)
        box = try c.decodeIfPresent(Int.self, forKey: .box) ?? 1
        dueDay = try c.decode(Int.self, forKey: .dueDay)
    }

    var id: String { "\(countryId)|\(questionId)" }
    static let intervals = [1, 1, 3, 7]

    mutating func answered(correct: Bool, today: Int) {
        box = correct ? min(3, box + 1) : 1
        dueDay = today + ReviewCard.intervals[box]
    }
}

// MARK: - Country state

enum CountryState: String, Codable, Comparable {
    case unvisited, briefed, stamped, sealed

    private var order: Int {
        switch self {
        case .unvisited: return 0
        case .briefed:   return 1
        case .stamped:   return 2
        case .sealed:    return 3
        }
    }
    static func < (a: CountryState, b: CountryState) -> Bool { a.order < b.order }

    var label: String {
        switch self {
        case .unvisited: return "Not started"
        case .briefed:   return "Briefed"
        case .stamped:   return "Stamped"
        case .sealed:    return "Sealed"
        }
    }
    var symbol: String {
        switch self {
        case .unvisited: return "circle.dotted"
        case .briefed:   return "book.pages"
        case .stamped:   return "checkmark.seal.fill"
        case .sealed:    return "seal.fill"
        }
    }
    var tint: Color {
        switch self {
        case .unvisited: return CU.C.textFaint
        case .briefed:   return CU.C.brand
        case .stamped:   return CU.C.jade
        case .sealed:    return CU.C.gold
        }
    }
}

// MARK: - Persisted model

struct CountryProgress: Codable, Hashable {
    var rulesRead: Set<String> = []
    var modulesOpened: Set<String> = []          // ModuleCategory.rawValue
    var memory: [String: ModuleMemory] = [:]     // ModuleCategory.rawValue → memory
    var phrasesLearned: Set<String> = []
    var bestQuizPercent: Int = 0
    var lastQuizPercent: Int = 0
    var quizAttempts: Int = 0
    var stampedAt: Date? = nil
    var sealedAt: Date? = nil
    var sealCheckPassedAt: Date? = nil
    var lastStudied: Date? = nil
    var isFavourite: Bool = false

    init() {}

    enum CodingKeys: String, CodingKey {
        case rulesRead, modulesOpened, memory, phrasesLearned
        case bestQuizPercent, lastQuizPercent, quizAttempts
        case stampedAt, sealedAt, sealCheckPassedAt, lastStudied, isFavourite
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rulesRead = try c.decodeIfPresent(Set<String>.self, forKey: .rulesRead) ?? []
        modulesOpened = try c.decodeIfPresent(Set<String>.self, forKey: .modulesOpened) ?? []
        memory = try c.decodeIfPresent([String: ModuleMemory].self, forKey: .memory) ?? [:]
        phrasesLearned = try c.decodeIfPresent(Set<String>.self, forKey: .phrasesLearned) ?? []
        bestQuizPercent = try c.decodeIfPresent(Int.self, forKey: .bestQuizPercent) ?? 0
        lastQuizPercent = try c.decodeIfPresent(Int.self, forKey: .lastQuizPercent) ?? 0
        quizAttempts = try c.decodeIfPresent(Int.self, forKey: .quizAttempts) ?? 0
        stampedAt = try c.decodeIfPresent(Date.self, forKey: .stampedAt)
        sealedAt = try c.decodeIfPresent(Date.self, forKey: .sealedAt)
        sealCheckPassedAt = try c.decodeIfPresent(Date.self, forKey: .sealCheckPassedAt)
        lastStudied = try c.decodeIfPresent(Date.self, forKey: .lastStudied)
        isFavourite = try c.decodeIfPresent(Bool.self, forKey: .isFavourite) ?? false
    }

    /// Mean modelled recall across all 8 modules. Modules never completed count as zero.
    func mastery(at now: Date = Date()) -> Double {
        let total = ModuleCategory.allCases.count
        let sum = ModuleCategory.allCases.reduce(0.0) { acc, cat in
            acc + (memory[cat.rawValue]?.mastery(at: now) ?? 0)
        }
        return sum / Double(total)
    }

    func moduleMastery(_ cat: ModuleCategory, at now: Date = Date()) -> Double {
        memory[cat.rawValue]?.mastery(at: now) ?? 0
    }

    var allModulesCompleted: Bool { memory.count >= ModuleCategory.allCases.count }
    var allModulesOpened: Bool { modulesOpened.count >= ModuleCategory.allCases.count }

    /// Modules still to finish. Opening one does not count, only reading every rule in it does,
    /// which is the same bar `allModulesCompleted` and the stamp already use.
    var modulesRemaining: Int { max(0, ModuleCategory.allCases.count - memory.count) }

    /// The country quiz is the route to a stamp, so it opens only once the whole brief is read.
    /// The seal check is deliberately not this: it is a delayed recall test for a country that
    /// has already been stamped, and stamping proves the modules were finished.
    var quizUnlocked: Bool { allModulesCompleted }

    /// One sentence, shared by every screen that offers the quiz, so the lock never explains
    /// itself two different ways.
    var quizLockReason: String {
        "Finish all \(ModuleCategory.allCases.count) modules to unlock the quiz. \(modulesRemaining) to go."
    }

    /// A stamp, once earned, is permanent: it records "I learned this", not "I'd pass right now".
    func state(at now: Date = Date()) -> CountryState {
        if sealedAt != nil { return .sealed }
        if stampedAt != nil { return .stamped }
        if allModulesOpened { return .briefed }
        return .unvisited
    }

    /// Sealing needs a genuine delayed recall check, so it can't be crammed in one sitting.
    func sealEligible(at now: Date = Date()) -> Bool {
        guard let stamped = stampedAt, sealedAt == nil else { return false }
        guard bestQuizPercent >= 90, allModulesCompleted else { return false }
        return now.timeIntervalSince(stamped) >= 14 * 86_400
    }
}

struct DailyRecord: Codable, Hashable {
    var day: Int
    var miles: Int
    var challengeDone: Bool
}

struct UserProgress: Codable {
    var miles: Int = 0
    var countries: [String: CountryProgress] = [:]
    var badges: [String: Date] = [:]
    var reviewQueue: [ReviewCard] = []

    // Streak, kept but deliberately de-fanged.
    var currentStreak: Int = 0
    var longestStreak: Int = 0
    var lastActiveDay: Int? = nil
    var streakFreezes: Int = 2

    var history: [DailyRecord] = []
    var lastChallengeDay: Int? = nil

    var totalCorrect: Int = 0
    var totalAnswered: Int = 0
    var perfectQuizzes: Int = 0
    var bestCombo: Int = 0

    var homeCountryId: String? = nil
    var focusCountryId: String? = nil
    var hasOnboarded: Bool = false
    var hasSeenIntro: Bool = false
    var soundEnabled: Bool = true
    var hapticsEnabled: Bool = true
    var reduceCelebration: Bool = false

    /// The language game's entire state, and the only key the game adds here. It is Optional so
    /// the synthesized decoder uses `decodeIfPresent`: a save file written before the game
    /// existed still decodes, and nobody's country progress is wiped on the update. Everything
    /// else nests inside `LanguageProgress`, which hand-writes its decoder for the same reason.
    var language: LanguageProgress? = nil

    /// The marketing version of the first build this install ever ran, written once and never
    /// rewritten. "1.0" means the app was here before there was anything to buy.
    ///
    /// Exists only so a later release can tell an early adopter from a new arrival WITHOUT an
    /// account, a server or a network call. The progress file survives an app update, so the
    /// answer travels with the install.
    ///
    /// Deliberately local only. iCloud key-value storage would survive a delete and reinstall too,
    /// and was rejected: it makes network calls, and "no network request of any kind" is a true
    /// and load-bearing claim in the privacy policy and on the store listing. Deleting the app is
    /// a deliberate act, and coming back later to whatever the app is by then is a fair outcome.
    ///
    /// Nil on any save file written before this field existed, which is the correct reading:
    /// those installs predate it and are early by definition. Nothing decides anything on this
    /// today. It is recorded now because it can only ever be recorded now.
    var firstSeenVersion: String? = nil

    /// When Etiqo last asked iOS to show the rating prompt. Nil means never.
    ///
    /// Ours, not Apple's. `requestReview` is already rate limited to three prompts a year and may
    /// silently show nothing, but that limit is invisible from here: a call that displays nothing
    /// looks identical to one that does. Without our own record the app would keep firing at every
    /// stamp, burning the year's allowance on somebody having a good afternoon and leaving nothing
    /// for the moment they have actually fallen for the thing.
    var lastReviewRequest: Date? = nil

    init() {}

    enum CodingKeys: String, CodingKey {
        case miles, countries, badges, reviewQueue
        case currentStreak, longestStreak, lastActiveDay, streakFreezes
        case history, lastChallengeDay
        case totalCorrect, totalAnswered, perfectQuizzes, bestCombo
        case homeCountryId, focusCountryId, hasOnboarded, hasSeenIntro
        case soundEnabled, hapticsEnabled, reduceCelebration, language
        case firstSeenVersion, lastReviewRequest
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        miles = try c.decodeIfPresent(Int.self, forKey: .miles) ?? 0
        countries = try c.decodeIfPresent([String: CountryProgress].self, forKey: .countries) ?? [:]
        badges = try c.decodeIfPresent([String: Date].self, forKey: .badges) ?? [:]
        reviewQueue = try c.decodeIfPresent([ReviewCard].self, forKey: .reviewQueue) ?? []
        currentStreak = try c.decodeIfPresent(Int.self, forKey: .currentStreak) ?? 0
        longestStreak = try c.decodeIfPresent(Int.self, forKey: .longestStreak) ?? 0
        lastActiveDay = try c.decodeIfPresent(Int.self, forKey: .lastActiveDay)
        streakFreezes = try c.decodeIfPresent(Int.self, forKey: .streakFreezes) ?? 2
        history = try c.decodeIfPresent([DailyRecord].self, forKey: .history) ?? []
        lastChallengeDay = try c.decodeIfPresent(Int.self, forKey: .lastChallengeDay)
        totalCorrect = try c.decodeIfPresent(Int.self, forKey: .totalCorrect) ?? 0
        totalAnswered = try c.decodeIfPresent(Int.self, forKey: .totalAnswered) ?? 0
        perfectQuizzes = try c.decodeIfPresent(Int.self, forKey: .perfectQuizzes) ?? 0
        bestCombo = try c.decodeIfPresent(Int.self, forKey: .bestCombo) ?? 0
        homeCountryId = try c.decodeIfPresent(String.self, forKey: .homeCountryId)
        focusCountryId = try c.decodeIfPresent(String.self, forKey: .focusCountryId)
        hasOnboarded = try c.decodeIfPresent(Bool.self, forKey: .hasOnboarded) ?? false
        hasSeenIntro = try c.decodeIfPresent(Bool.self, forKey: .hasSeenIntro) ?? false
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        reduceCelebration = try c.decodeIfPresent(Bool.self, forKey: .reduceCelebration) ?? false
        language = try c.decodeIfPresent(LanguageProgress.self, forKey: .language)
        firstSeenVersion = try c.decodeIfPresent(String.self, forKey: .firstSeenVersion)
        lastReviewRequest = try c.decodeIfPresent(Date.self, forKey: .lastReviewRequest)
    }

    var accuracy: Double { totalAnswered == 0 ? 0 : Double(totalCorrect) / Double(totalAnswered) }
}

// MARK: - Levels & rank

enum Levels {
    static let cap = 60
    static func milesRequired(for level: Int) -> Int {
        guard level > 1 else { return 0 }
        return 25 * (level - 1) * level
    }
    static func level(for miles: Int) -> Int {
        var l = 1
        while l < cap && milesRequired(for: l + 1) <= miles { l += 1 }
        return l
    }
    static func progress(for miles: Int) -> Double {
        let l = level(for: miles)
        guard l < cap else { return 1 }
        let lo = milesRequired(for: l), hi = milesRequired(for: l + 1)
        return hi > lo ? Double(miles - lo) / Double(hi - lo) : 1
    }
    static func milesIntoLevel(_ miles: Int) -> Int { miles - milesRequired(for: level(for: miles)) }
    static func milesForLevelSpan(_ miles: Int) -> Int {
        let l = level(for: miles)
        guard l < cap else { return 1 }
        return milesRequired(for: l + 1) - milesRequired(for: l)
    }
}

/// Identity comes from breadth of travel, never from grinding Miles.
struct TravellerRank {
    let title: String
    let symbol: String
    let stampsNeeded: Int
    let regionsNeeded: Int
    let isGold: Bool

    static let ladder: [TravellerRank] = [
        .init(title: "Newcomer",   symbol: "figure.stand",                        stampsNeeded: 0,   regionsNeeded: 0, isGold: false),
        .init(title: "Tourist",    symbol: "figure.walk",                          stampsNeeded: 1,   regionsNeeded: 1, isGold: false),
        .init(title: "Sightseer",  symbol: "binoculars.fill",                      stampsNeeded: 3,   regionsNeeded: 1, isGold: false),
        .init(title: "Traveller",  symbol: "suitcase.fill",                        stampsNeeded: 8,   regionsNeeded: 2, isGold: false),
        .init(title: "Voyager",    symbol: "airplane",                             stampsNeeded: 20,  regionsNeeded: 3, isGold: false),
        .init(title: "Navigator",  symbol: "location.north.circle.fill",           stampsNeeded: 40,  regionsNeeded: 4, isGold: false),
        .init(title: "Envoy",      symbol: "globe.europe.africa.fill",             stampsNeeded: 70,  regionsNeeded: 5, isGold: false),
        .init(title: "Consul",     symbol: "building.columns.fill",                stampsNeeded: 110, regionsNeeded: 5, isGold: false),
        .init(title: "Diplomat",   symbol: "person.crop.circle.badge.checkmark",   stampsNeeded: 160, regionsNeeded: 5, isGold: false),
        .init(title: "Ambassador", symbol: "crown.fill",                           stampsNeeded: 200, regionsNeeded: 5, isGold: false),
    ]

    static func current(stamps: Int, regions: Int) -> TravellerRank {
        ladder.last { stamps >= $0.stampsNeeded && regions >= $0.regionsNeeded } ?? ladder[0]
    }
    static func next(after rank: TravellerRank) -> TravellerRank? {
        guard let i = ladder.firstIndex(where: { $0.title == rank.title }), i + 1 < ladder.count else { return nil }
        return ladder[i + 1]
    }
}

// MARK: - Miles

enum Miles {
    static let ruleRead = 4
    static let moduleComplete = 20
    static let correctFirstTry = 8
    static let correctRequeued = 2
    static let reviewCorrect = 8
    static let perfectQuizBonus = 40
    static let dailyChallenge = 30
    static let weeklyRing = 60
    static let stamped = 120
    static let sealed = 250
    static let phrase = 3

    /// No timer, ever. Breaking a combo is silent.
    static func comboMultiplier(_ combo: Int) -> Double {
        switch combo {
        case ..<3: return 1.00
        case ..<5: return 1.15
        case ..<8: return 1.30
        default:   return 1.50
        }
    }
}

enum DayIndex {
    static func today(_ date: Date = Date()) -> Int {
        Int(Calendar.current.startOfDay(for: date).timeIntervalSince1970 / 86_400)
    }
    static func date(from day: Int) -> Date { Date(timeIntervalSince1970: Double(day) * 86_400) }
}

// MARK: - Store

@Observable
final class ProgressStore {

    private(set) var data: UserProgress
    private let url: URL

    var pendingCelebrations: [Celebration] = []

    struct Celebration: Identifiable, Equatable {
        enum Kind: Equatable {
            case miles(Int)
            case levelUp(Int)
            case badge(Badge)
            case stamp(String)
            case seal(String)
            case rank(String)
            case streak(Int)
        }
        let id = UUID()
        let kind: Kind
    }

    /// Region lookup so rank can require breadth. Populated once content loads.
    nonisolated(unsafe) static var regionIndex: [String: String] = [:]

    init(filename: String = "etiqo-progress.json") {
        let dir = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? URL.documentsDirectory
        url = dir.appendingPathComponent(filename)
        if let d = try? Data(contentsOf: url) {
            if let p = try? JSONDecoder().decode(UserProgress.self, from: d) {
                data = p
            } else {
                // A file that exists but will not decode is somebody's whole history. Keep it
                // before starting over, so a bad schema change is recoverable rather than silent.
                let backup = url.deletingLastPathComponent()
                    .appendingPathComponent("etiqo-progress.corrupt-\(Int(Date().timeIntervalSince1970)).json")
                try? d.write(to: backup, options: .atomic)
                data = UserProgress()
            }
        } else {
            data = UserProgress()
        }
        stampFirstSeenVersion()
    }

    /// Records the marketing version this install first ran, once, and never again.
    ///
    /// Deliberately in `init` rather than behind a feature: it has to run on the very first launch
    /// of the very first version, and there is exactly one chance to do that. A build that ships
    /// without it can never work out afterwards whether an install predates a change, because the
    /// evidence was never written.
    ///
    /// The guard is what makes it a marker rather than a version tracker. Once set it is left
    /// alone, so updating from 1.0 to 1.1 does not overwrite "1.0" with "1.1" and quietly erase the
    /// only fact this exists to preserve.
    ///
    /// A reset from Settings clears it, which is correct: "delete all my data" that leaves a hidden
    /// record behind is not a delete.
    private func stampFirstSeenVersion() {
        guard data.firstSeenVersion == nil else { return }
        data.firstSeenVersion =
            Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        save()
    }

    private func save() {
        guard let d = try? JSONEncoder().encode(data) else { return }
        try? d.write(to: url, options: .atomic)
    }

    /// Stamps the rating request and persists it immediately.
    ///
    /// Written before iOS is asked rather than after, because `requestReview` reports nothing back:
    /// there is no completion handler and no way to learn whether a sheet appeared. Recording the
    /// attempt is the only honest thing available, and recording it first means a crash between the
    /// two cannot leave us thinking we never asked.
    @MainActor
    func recordReviewRequest(at now: Date = Date()) {
        data.lastReviewRequest = now
        save()
    }

    /// Writes `data` as it stands. The language game pays Miles, touches the streak and checks
    /// badges after `updateLanguage` has already written the file, and none of those three saves
    /// on its own, so without this a finished stop lands on disk while the Miles it earned do not.
    func flush() { save() }

    /// Main actor because the pronunciation switch lives in its own file next to this one, and
    /// "delete all my data" that leaves one preference behind is not a delete.
    @MainActor
    func resetEverything() {
        data = UserProgress()
        // `setHaptics` keeps the runtime flag and the stored value in step, and a reset has to do
        // the same: the flag is otherwise only re-read at launch, so the toggle would read on
        // while every tap stayed silent until the next cold start.
        Haptics.enabled = data.hapticsEnabled
        save()
        Speaker.shared.forgetPreference()
    }

    /// The one door into the language game's state. `data`'s setter and `save()` are file
    /// private, and the game lives in Game*.swift, so every mutation it makes comes through
    /// here rather than the store being opened up wholesale.
    func updateLanguage(_ body: (inout LanguageProgress) -> Void) {
        var lang = data.language ?? LanguageProgress()
        body(&lang)
        data.language = lang
        save()
    }

    // MARK: Derived

    var level: Int { Levels.level(for: data.miles) }
    var levelProgress: Double { Levels.progress(for: data.miles) }

    func progress(for id: String) -> CountryProgress { data.countries[id] ?? CountryProgress() }
    func mastery(of country: Country) -> Double { progress(for: country.id).mastery() }
    func state(of country: Country) -> CountryState { progress(for: country.id).state() }
    func hasStamp(_ country: Country) -> Bool { state(of: country) >= .stamped }

    var stampedIds: [String] { data.countries.filter { $0.value.stampedAt != nil }.map(\.key) }
    var sealedIds: [String] { data.countries.filter { $0.value.sealedAt != nil }.map(\.key) }
    var regionsCovered: Set<String> { Set(stampedIds.compactMap { Self.regionIndex[$0] }) }

    var rank: TravellerRank { TravellerRank.current(stamps: stampedIds.count, regions: regionsCovered.count) }

    var startedCountryIds: [String] {
        data.countries.filter { !$0.value.rulesRead.isEmpty || $0.value.quizAttempts > 0 }.map(\.key)
    }

    var todayMiles: Int { data.history.first { $0.day == DayIndex.today() }?.miles ?? 0 }
    var challengeDoneToday: Bool { data.lastChallengeDay == DayIndex.today() }

    /// Active days in the current 7-day window, the weekly ring.
    var activeDaysThisWeek: Int {
        let today = DayIndex.today()
        return data.history.filter { $0.day > today - 7 && $0.day <= today && $0.miles > 0 }.count
    }
    static let weeklyTarget = 5

    var dueReviews: [ReviewCard] {
        let today = DayIndex.today()
        return data.reviewQueue.filter { $0.dueDay <= today }.prefix(5).map { $0 }
    }

    func isFavourite(_ id: String) -> Bool { progress(for: id).isFavourite }

    func toggleFavourite(_ id: String) {
        var p = progress(for: id)
        p.isFavourite.toggle()
        data.countries[id] = p
        save()
    }

    // MARK: Miles

    /// Internal rather than private so the language game can pay into the same economy from
    /// its own file. There is one currency, not two.
    func award(_ amount: Int, celebrate: Bool = false) {
        guard amount > 0 else { return }
        let before = level
        data.miles += amount
        let day = DayIndex.today()
        if let i = data.history.firstIndex(where: { $0.day == day }) {
            data.history[i].miles += amount
        } else {
            data.history.append(DailyRecord(day: day, miles: amount, challengeDone: false))
            if data.history.count > 400 { data.history.removeFirst(data.history.count - 400) }
        }
        if celebrate { pendingCelebrations.append(.init(kind: .miles(amount))) }
        let after = Levels.level(for: data.miles)
        if after > before { pendingCelebrations.append(.init(kind: .levelUp(after))) }
    }

    /// Content already mastered pays nothing, the grind exploit is removed rather than policed.
    private func milesAreFree(country: Country, category: ModuleCategory) -> Bool {
        progress(for: country.id).moduleMastery(category) >= 0.8
    }

    // MARK: Streak

    func touchStreak() {
        let today = DayIndex.today()
        guard data.lastActiveDay != today else { return }
        if let last = data.lastActiveDay {
            let gap = today - last
            if gap == 1 {
                data.currentStreak += 1
            } else if gap > 1 {
                let missed = gap - 1
                if missed <= data.streakFreezes {
                    data.streakFreezes -= missed
                    data.currentStreak += 1
                } else {
                    data.currentStreak = 1
                }
            }
        } else {
            data.currentStreak = 1
        }
        data.lastActiveDay = today
        data.longestStreak = max(data.longestStreak, data.currentStreak)
        if data.currentStreak % 5 == 0 { data.streakFreezes = min(3, data.streakFreezes + 1) }
        save()
    }

    // MARK: Learning

    func openModule(country: Country, category: ModuleCategory) {
        var p = progress(for: country.id)
        guard !p.modulesOpened.contains(category.rawValue) else { return }
        p.modulesOpened.insert(category.rawValue)
        p.lastStudied = Date()
        data.countries[country.id] = p
        evaluateState(country)
        save()
    }

    func markRuleRead(country: Country, rule: Rule, module: Module) {
        var p = progress(for: country.id)
        let isNew = !p.rulesRead.contains(rule.id)
        p.rulesRead.insert(rule.id)
        p.modulesOpened.insert(module.category.rawValue)
        p.lastStudied = Date()

        var gained = 0
        if isNew && !milesAreFree(country: country, category: module.category) { gained += Miles.ruleRead }

        let allRead = Set(module.rules.map(\.id)).isSubset(of: p.rulesRead)
        let wasComplete = p.memory[module.category.rawValue] != nil
        if allRead && !wasComplete {
            p.memory[module.category.rawValue] = ModuleMemory(strength: 10, lastReviewed: Date())
            gained += Miles.moduleComplete
        }
        data.countries[country.id] = p
        if gained > 0 { award(gained) }
        touchStreak()
        evaluateState(country)
        checkBadges()
        save()
    }

    func markPhraseLearned(country: Country, phrase: Phrase) {
        var p = progress(for: country.id)
        guard !p.phrasesLearned.contains(phrase.native) else { return }
        p.phrasesLearned.insert(phrase.native)
        p.lastStudied = Date()
        data.countries[country.id] = p
        award(Miles.phrase)
        touchStreak()
        save()
    }

    // MARK: Quiz

    /// Records a single answer. Returns Miles awarded (0 when it was wrong or already mastered).
    @discardableResult
    func recordAnswer(country: Country, question: QuizQuestion, correct: Bool, combo: Int, wasRequeued: Bool) -> Int {
        data.totalAnswered += 1
        let today = DayIndex.today()

        if correct {
            data.totalCorrect += 1
            data.bestCombo = max(data.bestCombo, combo)
            if let i = data.reviewQueue.firstIndex(where: { $0.countryId == country.id && $0.questionId == question.id }) {
                data.reviewQueue[i].answered(correct: true, today: today)
                if data.reviewQueue[i].box >= 3 { data.reviewQueue.remove(at: i) }
            }
            guard !milesAreFree(country: country, category: question.category) else { save(); return 0 }
            let base = wasRequeued ? Miles.correctRequeued : Miles.correctFirstTry
            let gained = Int((Double(base) * Miles.comboMultiplier(combo)).rounded())
            award(gained)
            save()
            return gained
        } else {
            // A miss schedules a revisit rather than punishing.
            if let i = data.reviewQueue.firstIndex(where: { $0.countryId == country.id && $0.questionId == question.id }) {
                data.reviewQueue[i].answered(correct: false, today: today)
            } else {
                data.reviewQueue.append(ReviewCard(countryId: country.id, questionId: question.id, box: 1, dueDay: today + 1))
            }
            if data.reviewQueue.count > 300 { data.reviewQueue.removeFirst(data.reviewQueue.count - 300) }
            save()
            return 0
        }
    }

    /// Finishes a country quiz and returns any session bonus.
    @discardableResult
    func finishQuiz(country: Country, correct: Int, total: Int, categories: [ModuleCategory]) -> Int {
        guard total > 0 else { return 0 }
        let percent = Int((Double(correct) / Double(total) * 100).rounded())
        var p = progress(for: country.id)
        p.quizAttempts += 1
        p.lastQuizPercent = percent
        p.bestQuizPercent = max(p.bestQuizPercent, percent)
        p.lastStudied = Date()

        // A quiz is a review of every module it touched.
        let passed = percent >= 70
        for cat in Set(categories) {
            if var m = p.memory[cat.rawValue] {
                m.review(passed: passed)
                p.memory[cat.rawValue] = m
            }
        }
        data.countries[country.id] = p

        var bonus = 0
        if correct == total, total >= 5 {
            data.perfectQuizzes += 1
            bonus += Miles.perfectQuizBonus
        }
        if bonus > 0 { award(bonus) }
        touchStreak()
        evaluateState(country)
        checkBadges()
        save()
        return bonus
    }

    /// The delayed recall check that turns a Stamp into a Seal.
    func recordSealCheck(country: Country, passed: Bool) {
        var p = progress(for: country.id)
        guard p.sealedAt == nil else { return }
        if passed {
            p.sealCheckPassedAt = Date()
            data.countries[country.id] = p
            evaluateState(country)
        } else {
            for cat in ModuleCategory.allCases {
                if var m = p.memory[cat.rawValue] { m.review(passed: false); p.memory[cat.rawValue] = m }
            }
            data.countries[country.id] = p
        }
        save()
    }

    /// Promotes state and fires the (rare, earned) celebrations.
    private func evaluateState(_ country: Country) {
        var p = progress(for: country.id)
        let before = p.state()

        if p.stampedAt == nil, p.allModulesCompleted, p.bestQuizPercent >= 70 {
            p.stampedAt = Date()
            award(Miles.stamped)
            pendingCelebrations.append(.init(kind: .stamp(country.id)))
        }
        if p.sealedAt == nil, p.stampedAt != nil, p.sealCheckPassedAt != nil,
           p.bestQuizPercent >= 90, p.allModulesCompleted {
            p.sealedAt = Date()
            award(Miles.sealed)
            pendingCelebrations.append(.init(kind: .seal(country.id)))
        }
        data.countries[country.id] = p

        if p.state() > before {
            let r = rank
            if r.title != TravellerRank.current(stamps: max(0, stampedIds.count - 1), regions: regionsCovered.count).title {
                pendingCelebrations.append(.init(kind: .rank(r.title)))
            }
        }
    }

    // MARK: Daily

    func completeDailyChallenge() {
        let today = DayIndex.today()
        guard data.lastChallengeDay != today else { return }
        data.lastChallengeDay = today
        if let i = data.history.firstIndex(where: { $0.day == today }) { data.history[i].challengeDone = true }
        award(Miles.dailyChallenge)
        touchStreak()
        if activeDaysThisWeek == Self.weeklyTarget { award(Miles.weeklyRing) }
        checkBadges()
        save()
    }

    // MARK: Preferences

    func completeOnboarding(home: String?, focus: String?) {
        data.homeCountryId = home
        data.focusCountryId = focus
        data.hasOnboarded = true
        touchStreak()
        save()
    }
    func markIntroSeen() { data.hasSeenIntro = true; save() }
    func setFocus(_ id: String?) { data.focusCountryId = id; save() }
    func setHome(_ id: String?) { data.homeCountryId = id; save() }
    func setSound(_ on: Bool) { data.soundEnabled = on; save() }
    func setHaptics(_ on: Bool) { data.hapticsEnabled = on; Haptics.enabled = on; save() }
    func setReduceCelebration(_ on: Bool) { data.reduceCelebration = on; save() }

    // MARK: Badges

    func hasBadge(_ id: String) -> Bool { data.badges[id] != nil }

    func checkBadges() {
        for badge in Badge.all where !hasBadge(badge.id) {
            if badge.isEarned(self) {
                data.badges[badge.id] = Date()
                pendingCelebrations.append(.init(kind: .badge(badge)))
            }
        }
    }

    func consumeCelebration() -> Celebration? {
        pendingCelebrations.isEmpty ? nil : pendingCelebrations.removeFirst()
    }
}

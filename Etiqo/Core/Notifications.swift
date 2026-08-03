import Foundation
import Observation
import SwiftUI
import UserNotifications

// MARK: - Reminders
//
// Local notifications only. `UNUserNotificationCenter` schedules everything on the device from
// state the app already has on disk, so the privacy policy's claim that Etiqo makes no network
// request stays literally true. There is no APNs registration, no device token and no server.
//
// The scheduling rules matter more than the feature. In order of importance:
//
//   1. At most one notification a day. Several kinds can be eligible on the same day; exactly
//      one is sent and the rest are dropped rather than queued.
//   2. Nothing on a day the app has already been opened. Everything pending is torn down when
//      the app comes to the foreground and rebuilt when it leaves.
//   3. Nothing between 22:00 and 08:00 local.
//   4. The send time is the user's own habit, not a hardcoded evening slot.
//   5. Ignore three in a row of one kind and that kind goes quiet for ten days.
//
// Permission is asked at an earned moment, never at launch: see `askIfEarned`.

// MARK: - Kinds

enum NotificationKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case streak, review, challenge

    var id: String { rawValue }

    /// The order that settles a day on which more than one kind is eligible. The streak is first
    /// because it is the only one that expires; a review only gets staler, and the challenge
    /// comes round again tomorrow regardless.
    static let byPriority: [NotificationKind] = [.streak, .review, .challenge]

    var settingsTitle: String {
        switch self {
        case .streak:    return "Streak reminder"
        case .review:    return "Words and rules that faded"
        case .challenge: return "Daily challenge"
        }
    }

    var settingsDetail: String {
        switch self {
        case .streak:
            return "Only when you have a streak going and haven't renewed it that day. Never when there is no streak to protect."
        case .review:
            return "Only when enough of what you've learned has decayed to be worth one pass. At most once every three days."
        case .challenge:
            return "One quiet nudge if the day's five questions are still unplayed. At most every other day."
        }
    }

    var symbol: String {
        switch self {
        case .streak:    return "flame.fill"
        case .review:    return "arrow.triangle.2.circlepath"
        case .challenge: return "bolt.fill"
        }
    }

    /// Days that must pass after one of these lands before another may be sent.
    var minGapDays: Int {
        switch self {
        case .streak:    return 1
        case .review:    return 3
        case .challenge: return 2
        }
    }
}

/// Where a tap lands. Decided when the notification is scheduled, because that is the moment we
/// know which queue was actually due, and carried in `userInfo`.
enum NotificationDestination: String, Codable, Hashable {
    case today, learn, challenge
}

/// The `userInfo` keys a scheduled notification carries. Deliberately not on the scheduler: the
/// delegate that reads them back is not main actor isolated, and reaching into an isolated type
/// for a string constant is an error in the Swift 6 language mode.
enum NotificationPayloadKey {
    static let destination = "etiqo.destination"
    static let kind = "etiqo.kind"
}

// MARK: - A single scheduled notification

struct PlannedNudge: Codable, Hashable, Identifiable {
    var kind: NotificationKind
    var day: Int
    var fireDate: Date
    var destination: NotificationDestination
    var title: String
    var message: String

    /// Stable and derived, so rescheduling the same day and kind replaces rather than duplicates.
    var id: String { "etiqo.\(kind.rawValue).\(day)" }

    init(kind: NotificationKind, day: Int, fireDate: Date,
         destination: NotificationDestination, title: String, message: String) {
        self.kind = kind
        self.day = day
        self.fireDate = fireDate
        self.destination = destination
        self.title = title
        self.message = message
    }

    enum CodingKeys: String, CodingKey { case kind, day, fireDate, destination, title, message }

    /// Hand written for the same reason every persisted struct in this app is: the synthesized
    /// decoder throws on a missing key instead of using the property default, and this blob is
    /// read back from a file written by an older build.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decodeIfPresent(NotificationKind.self, forKey: .kind) ?? .challenge
        day = try c.decodeIfPresent(Int.self, forKey: .day) ?? 0
        fireDate = try c.decodeIfPresent(Date.self, forKey: .fireDate) ?? .distantPast
        destination = try c.decodeIfPresent(NotificationDestination.self, forKey: .destination) ?? .today
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        message = try c.decodeIfPresent(String.self, forKey: .message) ?? ""
    }
}

// MARK: - What the planner is allowed to know

/// A flat read of everything the rules need, taken once. The planner is a pure function of this
/// plus the stored notification state, which is what makes fabricated states testable without
/// writing anything to somebody's real progress file.
struct NotificationSnapshot {
    var now: Date = Date()
    var today: Int = 0

    var streak: Int = 0
    var lastActiveDay: Int?
    var freezes: Int = 0

    var challengeDoneDay: Int?

    /// `dueDay` of every card in the culture review queue.
    var dueCardDays: [Int] = []
    var focusHasDueCards: Bool = false
    /// Language words whose modelled recall has dropped below the point where a pass is worth it.
    var fadedWordCount: Int = 0

    /// Hours of the day this user has been seen learning, most reliable sample first.
    var habitHours: [Int] = []

    var focusName: String?
    var courseName: String?
    /// False for someone who has opened the app but never finished anything. They get nothing.
    var hasLearnedSomething: Bool = false

    /// Recall below this counts as faded. `ModuleMemory.mastery` is an exponential decay, so 0.4
    /// is roughly "you'd still get it, but not for much longer".
    static let fadedThreshold = 0.4

    func cardsDue(on day: Int) -> Int { dueCardDays.filter { $0 <= day }.count }

    /// Whether the streak is still standing on `day`, using the same freeze arithmetic
    /// `ProgressStore.touchStreak` applies when the user comes back.
    func streakSurvives(to day: Int) -> Bool {
        guard let last = lastActiveDay, streak > 0 else { return false }
        if day <= last { return true }
        return (day - last - 1) <= freezes
    }

    func streakNeedsRenewing(on day: Int) -> Bool {
        guard let last = lastActiveDay else { return false }
        return day > last
    }
}

// MARK: - Stored state

struct NotificationState: Codable {
    var enabled: Bool = true
    var streakOn: Bool = true
    var reviewOn: Bool = true
    var challengeOn: Bool = true

    /// Day indices the app has been opened on. The one rule nothing may override.
    var openDays: [Int] = []
    /// The hour of the first open of each recent day. The only honest sample of when this person
    /// actually shows up, and better than anything derivable from the progress file.
    var openHours: [Int] = []

    /// What has been handed to the system and not yet resolved.
    var sent: [PlannedNudge] = []

    var ignoreRun: [String: Int] = [:]
    var mutedUntilDay: [String: Int] = [:]
    var lastSentDay: [String: Int] = [:]

    var hasAsked: Bool = false

    init() {}

    enum CodingKeys: String, CodingKey {
        case enabled, streakOn, reviewOn, challengeOn, openDays, openHours
        case sent, ignoreRun, mutedUntilDay, lastSentDay, hasAsked
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        streakOn = try c.decodeIfPresent(Bool.self, forKey: .streakOn) ?? true
        reviewOn = try c.decodeIfPresent(Bool.self, forKey: .reviewOn) ?? true
        challengeOn = try c.decodeIfPresent(Bool.self, forKey: .challengeOn) ?? true
        openDays = try c.decodeIfPresent([Int].self, forKey: .openDays) ?? []
        openHours = try c.decodeIfPresent([Int].self, forKey: .openHours) ?? []
        sent = try c.decodeIfPresent([PlannedNudge].self, forKey: .sent) ?? []
        ignoreRun = try c.decodeIfPresent([String: Int].self, forKey: .ignoreRun) ?? [:]
        mutedUntilDay = try c.decodeIfPresent([String: Int].self, forKey: .mutedUntilDay) ?? [:]
        lastSentDay = try c.decodeIfPresent([String: Int].self, forKey: .lastSentDay) ?? [:]
        hasAsked = try c.decodeIfPresent(Bool.self, forKey: .hasAsked) ?? false
    }
}

// MARK: - Where a tap lands

/// Set by the notification delegate, read and cleared by the views. Kept separate from the
/// scheduler so a view that only needs to know "did a tap ask for the challenge" does not have
/// to observe every change to the scheduling state.
@MainActor
@Observable
final class NotificationRouter {
    var pending: NotificationDestination?
}

// MARK: - The scheduler

@MainActor
@Observable
final class NotificationScheduler {

    // Rules, all in one place so they can be read without reading the code.
    static let quietStartHour = 22
    static let quietEndHour = 8
    /// Days ahead to fill. One per day, so this is also the most notifications a user who never
    /// comes back can receive before the app falls silent until they do.
    static let horizonDays = 3
    /// Below this many due items a review nudge is not worth a notification.
    static let reviewThreshold = 6
    static let ignoreLimit = 3
    static let muteDays = 10
    /// A one day streak is not a streak worth interrupting somebody's evening for.
    static let minStreakWorthProtecting = 2
    /// Used only when there is no habit to derive a time from at all.
    static let fallbackHour = 19

    private(set) var state: NotificationState
    private(set) var authorization: UNAuthorizationStatus = .notDetermined

    private let store: NotificationStateStore
    private let bridge = NotificationTapBridge()

    var isAuthorized: Bool { authorization == .authorized || authorization == .provisional }
    var isDenied: Bool { authorization == .denied }
    var isUndecided: Bool { authorization == .notDetermined }

    init(filename: String = "etiqo-notifications.json") {
        store = NotificationStateStore(filename: filename)
        state = store.read() ?? NotificationState()
        // Installed here rather than from a view, because a tap that launched the app cold is
        // delivered moments after launch finishes and there is no delegate to hear it if the
        // view tree has not been built yet. The bridge holds the destination until `start`.
        UNUserNotificationCenter.current().delegate = bridge
    }

    /// Installs the deep link handler and replays a tap that arrived before the view tree existed.
    func start(onTap: @escaping (NotificationDestination) -> Void) {
        bridge.onTap = onTap
    }

    func isOn(_ kind: NotificationKind) -> Bool {
        guard state.enabled else { return false }
        switch kind {
        case .streak:    return state.streakOn
        case .review:    return state.reviewOn
        case .challenge: return state.challengeOn
        }
    }

    // MARK: Authorization

    func refreshAuthorization() async {
        authorization = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Asked once, and only from a moment that has earned it: the user has just finished
    /// something and there is now a real reason to come back. A cold prompt at launch is how an
    /// app gets denied permanently, and there is no second chance to ask.
    func askIfEarned(snapshot: NotificationSnapshot) async {
        await refreshAuthorization()
        guard !state.hasAsked, authorization == .notDetermined else { return }
        // Written before the await so a second earned moment arriving while the system sheet is
        // up cannot queue a second request.
        state.hasAsked = true
        save()
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refreshAuthorization()
        // Granted at a moment worth scheduling from, so schedule now rather than waiting for the
        // app to be backgrounded.
        await apply(plan(snapshot))
    }

    /// The user turned the master switch on from Settings while iOS had never been asked. That is
    /// an intentional moment too, so it is allowed to prompt.
    func requestFromSettings(snapshot: NotificationSnapshot) async {
        await refreshAuthorization()
        guard authorization == .notDetermined else { return }
        state.hasAsked = true
        save()
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refreshAuthorization()
        await apply(plan(snapshot))
    }

    // MARK: Lifecycle

    /// The app is in front. Nothing may fire on a day it has been opened, so the queue is torn
    /// down completely and rebuilt when the app leaves.
    func appDidBecomeActive(snapshot: NotificationSnapshot) async {
        await refreshAuthorization()
        recordOpen(at: snapshot.now, day: snapshot.today)
        resolveOutstanding(now: snapshot.now, today: snapshot.today)
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        // Anything already sitting in Notification Center is answered by the app being open.
        center.removeAllDeliveredNotifications()
        save()
    }

    func appDidEnterBackground(snapshot: NotificationSnapshot) async {
        await refreshAuthorization()
        await apply(plan(snapshot))
        #if DEBUG
        // The only moment the real queue exists, since foregrounding tears it down again.
        await dumpPending("live queue, built on backgrounding")
        #endif
    }

    // MARK: Settings

    /// Synchronous on purpose. A `Toggle` bound to state that only lands after an await flicks
    /// back to its old position for a frame before it settles.
    func setEnabled(_ on: Bool, snapshot: NotificationSnapshot) {
        state.enabled = on
        save()
        Task {
            if on, authorization == .notDetermined {
                await requestFromSettings(snapshot: snapshot)
            } else {
                await apply(plan(snapshot))
            }
        }
    }

    func setKind(_ kind: NotificationKind, on: Bool, snapshot: NotificationSnapshot) {
        switch kind {
        case .streak:    state.streakOn = on
        case .review:    state.reviewOn = on
        case .challenge: state.challengeOn = on
        }
        save()
        Task { await apply(plan(snapshot)) }
    }

    /// Called when the user deletes everything. Reminders derived from progress that no longer
    /// exists have no business still being queued.
    func forgetEverything() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        state = NotificationState()
        store.erase()
    }

    // MARK: The plan

    /// Pure apart from reading `state`. Returns at most one nudge per day for the next few days,
    /// which is the one rule everything else is arranged around.
    func plan(_ snapshot: NotificationSnapshot) -> [PlannedNudge] {
        guard state.enabled else { return [] }
        let hour = preferredHour(snapshot)
        // Seeded from what has actually been delivered, so a frequency cap survives the constant
        // cancel and rebuild that foregrounding causes.
        var lastSent = state.lastSentDay
        var out: [PlannedNudge] = []

        for offset in 0...Self.horizonDays {
            let day = snapshot.today + offset
            guard !state.openDays.contains(day) else { continue }
            guard let fire = Self.fireDate(daysFromNow: offset, hour: hour, from: snapshot.now),
                  fire.timeIntervalSince(snapshot.now) > 60 else { continue }

            for kind in NotificationKind.byPriority {
                guard isOn(kind) else { continue }
                if let muted = state.mutedUntilDay[kind.rawValue], day < muted { continue }
                if let last = lastSent[kind.rawValue], day - last < kind.minGapDays { continue }
                guard let copy = Self.copy(for: kind, on: day, snapshot: snapshot) else { continue }
                out.append(PlannedNudge(kind: kind, day: day, fireDate: fire,
                                        destination: copy.destination,
                                        title: copy.title, message: copy.body))
                lastSent[kind.rawValue] = day
                // One a day, whatever else was eligible.
                break
            }
        }
        return out
    }

    /// The hour of day this person actually opens the app, pushed one hour later so their own
    /// habit gets a chance to happen before anything interrupts it.
    func preferredHour(_ snapshot: NotificationSnapshot) -> Int {
        // The app's own open log is a direct observation; the progress file's timestamps are an
        // inference from when things were finished. Prefer the first once it means anything.
        let sample = state.openHours.count >= 4 ? state.openHours : snapshot.habitHours
        guard !sample.isEmpty else { return Self.fallbackHour }
        var counts: [Int: Int] = [:]
        for h in sample where (0..<24).contains(h) { counts[h, default: 0] += 1 }
        guard !counts.isEmpty else { return Self.fallbackHour }
        // Ties break later: a reminder is more use after the usual window has passed than before
        // it has opened.
        let modal = counts.max { a, b in a.value == b.value ? a.key < b.key : a.value < b.value }?.key
            ?? Self.fallbackHour
        return Self.insideQuietHours((modal + 1) % 24)
    }

    /// 22:00 to 08:00 is off limits. An hour that lands inside it moves to the nearest edge
    /// rather than being dropped, so a night owl still gets a sensible time.
    static func insideQuietHours(_ hour: Int) -> Int {
        if hour >= quietStartHour { return quietStartHour - 1 }
        if hour < quietEndHour { return quietEndHour + 1 }
        return hour
    }

    static func fireDate(daysFromNow offset: Int, hour: Int, from now: Date) -> Date? {
        let cal = Calendar.current
        // Built by adding calendar days rather than by converting a `DayIndex`, which is a UTC
        // bucket count and is not the local midnight of that day outside UTC.
        guard let shifted = cal.date(byAdding: .day, value: offset, to: now) else { return nil }
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: shifted)
    }

    // MARK: Copy

    private struct Copy {
        let title: String
        let body: String
        let destination: NotificationDestination
    }

    /// Nil means this kind has nothing honest to say on that day. Every number in here is
    /// something the app can actually show once opened; nothing is invented to make a nudge
    /// sound more personal than it is.
    private static func copy(for kind: NotificationKind, on day: Int,
                             snapshot s: NotificationSnapshot) -> Copy? {
        switch kind {

        case .streak:
            guard s.streak >= minStreakWorthProtecting,
                  s.streakNeedsRenewing(on: day),
                  s.streakSurvives(to: day),
                  let last = s.lastActiveDay else { return nil }
            let destination: NotificationDestination = s.courseName != nil ? .learn : .today
            // Past the first missed day the streak is only standing because a freeze is holding
            // it. Saying so is more useful, and more honest, than repeating the same line.
            if day - last > 1 {
                let body: String
                if let place = s.focusName {
                    body = "One session on \(place) picks it back up."
                } else if let language = s.courseName {
                    body = "One \(language) warm-up picks it back up."
                } else {
                    body = "One session picks it back up where it left off."
                }
                return Copy(title: "\(s.streak) days, held by a streak freeze",
                            body: body, destination: destination)
            }
            let body: String
            if let place = s.focusName {
                body = "A few minutes on \(place) keeps it going."
            } else if let language = s.courseName {
                body = "A short \(language) warm-up keeps it going."
            } else {
                body = "A few minutes on any destination keeps it going."
            }
            return Copy(title: "Your \(s.streak) day streak is still alive",
                        body: body, destination: destination)

        case .review:
            let cards = s.cardsDue(on: day)
            let words = s.fadedWordCount
            guard cards + words >= reviewThreshold else { return nil }
            // Whichever queue is carrying more of the weight names the notification, because
            // that is the one the tap is going to open.
            if words >= cards, words > 0, let language = s.courseName {
                let noun = words == 1 ? "word is" : "words are"
                return Copy(title: "\(words) \(language) \(noun) starting to fade",
                            body: "A warm-up brings them back. It takes about two minutes.",
                            destination: .learn)
            }
            guard cards > 0 else { return nil }
            let noun = cards == 1 ? "question is" : "questions are"
            let body: String
            if s.focusHasDueCards, let place = s.focusName {
                body = "The ones you missed before, \(place) among them."
            } else {
                body = "These are the ones you missed before, back for a second pass."
            }
            return Copy(title: "\(cards) \(noun) ready for another look",
                        body: body, destination: .challenge)

        case .challenge:
            guard s.hasLearnedSomething, s.challengeDoneDay != day else { return nil }
            // The daily challenge seeds itself with up to three cards from the review queue, so
            // this is a description of what is waiting, not a sales line.
            let body = s.cardsDue(on: day) >= 3
                ? "Five questions, three of them things you've missed before."
                : "Five questions from around the world. About two minutes."
            return Copy(title: "Today's challenge is ready", body: body, destination: .challenge)
        }
    }

    // MARK: Handing it to the system

    private func apply(_ nudges: [PlannedNudge]) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard isAuthorized else {
            state.sent = []
            save()
            return
        }
        var confirmed: [PlannedNudge] = []
        for nudge in nudges {
            let content = UNMutableNotificationContent()
            content.title = nudge.title
            content.body = nudge.message
            content.sound = .default
            content.userInfo = [NotificationPayloadKey.destination: nudge.destination.rawValue,
                                NotificationPayloadKey.kind: nudge.kind.rawValue]
            content.threadIdentifier = "etiqo.\(nudge.kind.rawValue)"
            var comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute],
                                                        from: nudge.fireDate)
            comps.second = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: nudge.id, content: content, trigger: trigger)
            do {
                try await center.add(request)
                confirmed.append(nudge)
            } catch {
                // Nothing to retry against offline. The nudge is simply not recorded as sent, so
                // it cannot later be counted as one the user ignored.
                continue
            }
        }
        state.sent = confirmed
        save()
    }

    // MARK: Habit and back-off bookkeeping

    private func recordOpen(at date: Date, day: Int) {
        guard !state.openDays.contains(day) else { return }
        state.openDays.append(day)
        state.openDays = Array(state.openDays.sorted().suffix(90))
        // One sample per day, taken at the first open. Sampling every foreground would just
        // count how long somebody sat in the app rather than when they turn up.
        state.openHours.append(Calendar.current.component(.hour, from: date))
        if state.openHours.count > 40 {
            state.openHours.removeFirst(state.openHours.count - 40)
        }
    }

    /// Settles what happened to everything that had been handed to the system. A nudge counts as
    /// answered when the app was opened on its own day: a nudge for a future day cannot have
    /// fired yet, and one for today is cancelled the moment the app is opened, so "the app was
    /// opened that day" is the same question as "did this work".
    private func resolveOutstanding(now: Date, today: Int) {
        for shot in state.sent {
            // Not yet fired, and about to be cancelled below, so it never happened.
            guard shot.fireDate <= now else { continue }
            let key = shot.kind.rawValue
            state.lastSentDay[key] = max(state.lastSentDay[key] ?? shot.day, shot.day)
            if state.openDays.contains(shot.day) {
                state.ignoreRun[key] = 0
            } else {
                let run = (state.ignoreRun[key] ?? 0) + 1
                if run >= Self.ignoreLimit {
                    state.ignoreRun[key] = 0
                    state.mutedUntilDay[key] = today + Self.muteDays
                } else {
                    state.ignoreRun[key] = run
                }
            }
        }
        state.sent = []
    }

    private func save() {
        store.write(state)
    }
}

// MARK: - State storage
//
// A small JSON file in the app's own container, the way `ProgressStore` and the pronunciation
// setting already do it. Not UserDefaults: `PrivacyInfo.xcprivacy` states in writing that this app
// does not use it, and UserDefaults is a required-reason API, so reaching for it here would both
// make the shipped manifest false and add a declaration the app otherwise does not need.

private struct NotificationStateStore {
    private let url: URL

    init(filename: String) {
        let dir = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                appropriateFor: nil, create: true)) ?? URL.documentsDirectory
        url = dir.appendingPathComponent(filename)
    }

    func read() -> NotificationState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(NotificationState.self, from: data)
    }

    func write(_ state: NotificationState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func erase() {
        try? FileManager.default.removeItem(at: url)
    }
}

// MARK: - Delegate

/// `UNUserNotificationCenterDelegate` has to be an `NSObject`, which an `@Observable` class is
/// not, so the two are kept apart and the scheduler owns this.
private final class NotificationTapBridge: NSObject, UNUserNotificationCenterDelegate {

    /// A tap that launched the app cold arrives before any view has installed a handler, so it is
    /// held here and replayed rather than dropped on the floor.
    private var buffered: NotificationDestination?

    var onTap: ((NotificationDestination) -> Void)? {
        didSet {
            guard let held = buffered, onTap != nil else { return }
            buffered = nil
            onTap?(held)
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let raw = response.notification.request.content.userInfo[NotificationPayloadKey.destination] as? String
        let destination = raw.flatMap(NotificationDestination.init(rawValue:)) ?? .today
        Task { @MainActor in
            if let onTap = self.onTap {
                onTap(destination)
            } else {
                self.buffered = destination
            }
        }
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // The app is open, which is the one situation these are built never to interrupt. A
        // banner here would break the "never on a day you opened the app" rule on a technicality.
        completionHandler([])
    }
}

// MARK: - Reading the app's state

extension NotificationSnapshot {

    static func make(progress: ProgressStore, content: ContentStore,
                     now: Date = Date()) -> NotificationSnapshot {
        var s = NotificationSnapshot()
        s.now = now
        s.today = DayIndex.today(now)
        s.streak = progress.data.currentStreak
        s.lastActiveDay = progress.data.lastActiveDay
        s.freezes = progress.data.streakFreezes
        s.challengeDoneDay = progress.data.lastChallengeDay
        s.dueCardDays = progress.data.reviewQueue.map(\.dueDay)

        if let focusId = progress.data.focusCountryId {
            s.focusName = content.country(focusId)?.name
            s.focusHasDueCards = progress.data.reviewQueue
                .contains { $0.countryId == focusId && $0.dueDay <= s.today }
        }

        // The one place that reads the language game's stored word memory. If that model moves,
        // this is the only thing to fix.
        var faded = 0
        var playedAStop = false
        for course in progress.language.courses.values {
            faded += course.memory.values.filter { $0.mastery(at: now) < fadedThreshold }.count
            if !playedAStop { playedAStop = course.stops.values.contains { $0.completions > 0 } }
        }
        s.fadedWordCount = faded

        if let code = progress.activeCourseCode ?? progress.startedCourseCodes.first {
            s.courseName = content.lexicon(code)?.language
        }

        s.hasLearnedSomething = playedAStop
            || progress.data.lastChallengeDay != nil
            || progress.data.countries.values.contains { !$0.memory.isEmpty }

        s.habitHours = habitHours(progress: progress)
        return s
    }

    /// When this person has been seen learning, reconstructed from the timestamps the progress
    /// file already keeps. `DailyRecord` stores a day and no time, so the hour has to come from
    /// the dated fields instead.
    private static func habitHours(progress: ProgressStore) -> [Int] {
        var dates: [Date] = []
        for country in progress.data.countries.values {
            if let d = country.lastStudied { dates.append(d) }
            if let d = country.stampedAt { dates.append(d) }
            if let d = country.sealedAt { dates.append(d) }
        }
        dates.append(contentsOf: progress.data.badges.values)
        for course in progress.language.courses.values {
            if let d = course.lastPlayed { dates.append(d) }
            dates.append(contentsOf: course.stops.values.compactMap(\.lastCompleted))
        }
        let cal = Calendar.current
        // Newest first, capped: a habit from two years ago is not this person's habit.
        return dates.sorted(by: >).prefix(60).map { cal.component(.hour, from: $0) }
    }
}

extension ProgressStore {

    /// A count of things finished that give a real reason to come back. Used only as a change
    /// signal for when to ask for notification permission, never as a level: an existing user
    /// whose count is already high must not be prompted at launch, only after their next one.
    var earnedMomentCount: Int {
        var n = data.countries.values.reduce(0) { $0 + $1.memory.count }
        n += data.badges.count
        n += data.history.filter(\.challengeDone).count
        n += language.courses.values.reduce(0) { total, course in
            total + course.stops.values.reduce(0) { $0 + $1.completions }
        }
        return n
    }
}

// MARK: - Opening iOS Settings

extension NotificationScheduler {
    /// The app's own page in the Settings app, which is the only place a denied permission can be
    /// turned back on.
    static var systemSettingsURL: URL? { URL(string: UIApplication.openSettingsURLString) }
}

// MARK: - Inspection
//
// Debug only. A notification cannot be waited for in a test, so the thing that gets checked is
// the queue: what is scheduled, for when, and whether the rules held.

#if DEBUG
extension UNAuthorizationStatus {
    var etiqoName: String {
        switch self {
        case .notDetermined: return "notDetermined"
        case .denied:        return "denied"
        case .authorized:    return "authorized"
        case .provisional:   return "provisional"
        case .ephemeral:     return "ephemeral"
        @unknown default:    return "unknown"
        }
    }
}

extension NotificationScheduler {

    static let logTag = "[ETIQO-NOTIF]"

    /// Prints the live pending queue, plus a check of the two rules that are cheapest to break
    /// by accident.
    func dumpPending(_ label: String) async {
        let center = UNUserNotificationCenter.current()
        let requests = await center.pendingNotificationRequests()
        let status = await center.notificationSettings().authorizationStatus
        let tag = Self.logTag
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE d MMM HH:mm"

        print("\(tag) ======== \(label) ========")
        print("\(tag) authorization: \(status.etiqoName)  master: \(state.enabled ? "on" : "off")  pending: \(requests.count)")

        var hours: [Int] = []
        var days: [String] = []
        let sorted = requests.sorted {
            ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() ?? .distantFuture
                < ($1.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() ?? .distantFuture
        }
        for request in sorted {
            let date = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
            let when = date.map { formatter.string(from: $0) } ?? "no trigger date"
            if let date {
                hours.append(Calendar.current.component(.hour, from: date))
                days.append(DateFormatter.localizedString(from: date, dateStyle: .short, timeStyle: .none))
            }
            let kind = request.content.userInfo[NotificationPayloadKey.kind] as? String ?? "?"
            let destination = request.content.userInfo[NotificationPayloadKey.destination] as? String ?? "?"
            print("\(tag)   \(when)  kind=\(kind)  opens=\(destination)  id=\(request.identifier)")
            print("\(tag)     title: \(request.content.title)")
            print("\(tag)     body:  \(request.content.body)")
        }

        var perDay: [String: Int] = [:]
        for d in days { perDay[d, default: 0] += 1 }
        let worstDay = perDay.values.max() ?? 0
        let quietHeld = hours.allSatisfy { $0 >= Self.quietEndHour && $0 < Self.quietStartHour }
        print("\(tag) check one-per-day: \(worstDay <= 1 ? "OK" : "FAIL, \(worstDay) on one day")")
        print("\(tag) check quiet hours 22:00-08:00: \(quietHeld ? "OK" : "FAIL, hours \(hours)")")
    }

    private struct Scenario {
        let name: String
        let state: NotificationState
        let snapshot: NotificationSnapshot
    }

    /// Fabricated states run through the real planner and the real notification centre, then read
    /// back out of the pending queue. Restores the real state when it finishes.
    func runSelfTest(now: Date = Date()) async {
        let saved = state
        print("\(Self.logTag) self test starting, real state parked")
        for scenario in Self.scenarios(now: now) {
            state = scenario.state
            await apply(plan(scenario.snapshot))
            await dumpPending(scenario.name)
        }
        state = saved
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        save()
        print("\(Self.logTag) self test done, real state restored, queue cleared")
    }

    private static func scenarios(now: Date) -> [Scenario] {
        let today = DayIndex.today(now)
        // A fixed habit so the derived send time is reproducible: 19:00 is the mode, and the
        // planner adds an hour, so everything below should land at 20:00.
        let eveningHabit = [19, 19, 18, 19, 20, 19]

        func base() -> NotificationSnapshot {
            var s = NotificationSnapshot()
            s.now = now
            s.today = today
            s.habitHours = eveningHabit
            s.hasLearnedSomething = true
            s.freezes = 2
            return s
        }

        var noStreak = base()
        noStreak.streak = 0
        noStreak.lastActiveDay = nil
        noStreak.challengeDoneDay = today

        var activeToday = base()
        activeToday.streak = 12
        activeToday.lastActiveDay = today
        activeToday.focusName = "Japan"
        activeToday.courseName = "Japanese"
        activeToday.challengeDoneDay = today

        var lapsed = base()
        lapsed.streak = 12
        lapsed.lastActiveDay = today - 1
        lapsed.focusName = "Japan"
        lapsed.courseName = "Japanese"

        var manyReviews = base()
        manyReviews.streak = 0
        manyReviews.lastActiveDay = nil
        manyReviews.dueCardDays = Array(repeating: today - 1, count: 40)
        manyReviews.focusName = "Japan"
        manyReviews.focusHasDueCards = true
        manyReviews.challengeDoneDay = today

        var everything = base()
        everything.streak = 12
        everything.lastActiveDay = today - 1
        everything.dueCardDays = Array(repeating: today - 1, count: 40)
        everything.fadedWordCount = 30
        everything.focusName = "Japan"
        everything.focusHasDueCards = true
        everything.courseName = "Japanese"

        var nightOwl = lapsed
        nightOwl.habitHours = [23, 23, 22, 23]

        var offState = NotificationState()
        offState.enabled = false

        var mutedState = NotificationState()
        mutedState.mutedUntilDay[NotificationKind.streak.rawValue] = today + 5

        var openedState = NotificationState()
        openedState.openDays = [today, today + 1]

        return [
            .init(name: "no streak", state: NotificationState(), snapshot: noStreak),
            .init(name: "12 day streak, already active today", state: NotificationState(), snapshot: activeToday),
            .init(name: "12 day streak, not active today", state: NotificationState(), snapshot: lapsed),
            .init(name: "40 reviews due, no streak", state: NotificationState(), snapshot: manyReviews),
            .init(name: "everything eligible at once", state: NotificationState(), snapshot: everything),
            .init(name: "night owl, habit inside quiet hours", state: NotificationState(), snapshot: nightOwl),
            .init(name: "master toggle off", state: offState, snapshot: everything),
            .init(name: "streak muted by back-off", state: mutedState, snapshot: everything),
            .init(name: "app already opened today and tomorrow", state: openedState, snapshot: everything),
        ]
    }
}
#endif

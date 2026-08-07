import Foundation

// MARK: - When to ask for a rating, and when to shut up
//
// Ratings are the single biggest lever on App Store ranking for a new app, and the difference
// between zero and ten matters more than the difference between a hundred and a hundred and ten.
// That is the whole reason this file exists.
//
// It is also the easiest thing in an app to get wrong, because the failure is invisible: an
// ill-timed prompt does not crash, it just converts somebody who liked the app into a two star
// review about being nagged. So the rule here is narrow on purpose, and every condition below
// exists to prevent a specific bad moment rather than to maximise the number of asks.

enum ReviewPrompt {

    /// Our own floor between asks, independent of Apple's.
    ///
    /// `requestReview` is already limited to three prompts per year, but that limit is invisible
    /// from inside the app: a call that displays nothing is indistinguishable from one that does.
    /// Firing at every stamp would therefore spend the year's allowance silently, in a single
    /// afternoon, on somebody who has not yet decided how they feel.
    static let minimumGap: TimeInterval = 120 * 24 * 60 * 60   // 120 days

    /// Whether this is a moment worth asking at.
    ///
    /// Three conditions, each of which rules out a specific way of annoying somebody:
    ///
    /// 1. **They have finished something real.** A seal means a country's eight modules were read
    ///    AND its quiz passed; three stamps means three countries read end to end. Either is
    ///    genuine investment. Asking somebody who opened the app twice produces a rating about
    ///    nothing, and it is worse than not asking, because the ask is spent.
    ///
    /// 2. **We have not asked recently.** See `minimumGap`.
    ///
    /// 3. **They have not turned celebrations off.** Somebody who switched off confetti has told us
    ///    plainly that they do not want fanfare interrupting them, and a rating sheet is fanfare
    ///    that also wants something. Honouring that setting here is not a stretch of its meaning;
    ///    ignoring it would make the setting a lie.
    ///
    /// Deliberately NOT triggered by: a streak, miles, a level, or opening the app N times. None of
    /// those mean the app was useful, only that it was present.
    static func shouldAsk(_ data: UserProgress, now: Date = Date()) -> Bool {
        guard !data.reduceCelebration else { return false }

        if let last = data.lastReviewRequest, now.timeIntervalSince(last) < minimumGap {
            return false
        }

        let sealed = data.countries.values.filter { $0.sealedAt != nil }.count
        let stamped = data.countries.values.filter { $0.stampedAt != nil }.count
        return sealed >= 1 || stamped >= 3
    }
}

import SwiftUI

// MARK: - End of stop
//
// Leads with what was earned, never with what was missed. Missed items appear under a heading
// that promises a return, which is the same shape the culture quiz's results screen already uses.

struct StopSummaryView: View {
    let payload: SummaryPayload
    let course: Course
    let palette: CountryPalette
    /// Nil when there is nothing after this, which is true for warm-ups and the last stop.
    let onContinue: (() -> Void)?
    /// Offered when the run left something on the table and replaying is the way to claim it,
    /// which today means a Departure that came in under the visa bar.
    var onReplay: (() -> Void)? = nil
    /// Set only when there IS a next stop and the boundary is the only thing in its way. Nil at the
    /// genuine end of a course, which must keep reading as an ending rather than as a sales pitch.
    var onUnlock: (() -> Void)? = nil
    let onDone: () -> Void

    @Environment(ProgressStore.self) private var progress
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var ringProgress: Double = 0
    @State private var milesShown: Double = 0
    @State private var showingVisa = false
    /// The stop press. Half the country stamp's gesture, because a stop is not a country.
    @State private var pressed = false

    private var result: SessionResult { payload.result }
    private var award: SessionAward { payload.award }

    private var memory: [String: ItemMemory] { progress.courseProgress(course.code).memory }

    var body: some View {
        ScrollView {
            VStack(spacing: CU.S.lg) {
                Spacer(minLength: CU.S.md)

                ring
                headline

                if award.miles > 0 { milesRow }
                if let claimed = award.tierClaimed { tierBanner(claimed) }
                if award.unlockedNextLeg { unlockBanner }
                if let shortfall = award.visaShortfall { visaBanner(shortfall) }

                if !strengthenedWords.isEmpty { strengthened }
                if !award.newCards.isEmpty { customs }
                if let line = result.worthRemembering, !line.isEmpty { worthRemembering(line) }
                if !missedWords.isEmpty { missed }
                if let next = payload.nextStop {
                    nextPreview(next)
                } else if onUnlock != nil {
                    wallCard
                }

                buttons
                Spacer(minLength: CU.S.lg)
            }
            .cuGutter()
        }
        .background(CU.C.surface0)
        .onAppear {
            pressed = true
            Haptics.medium()
            withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : CU.A.bouncy) {
                ringProgress = Double(result.firstTryPercent) / 100
            }
            withAnimation(.easeOut(duration: 0.9)) { milesShown = Double(award.miles) }
            if award.earnedVisa { showingVisa = true }
        }
        .fullScreenCover(isPresented: $showingVisa) {
            LanguageVisaView(course: course, palette: palette) { showingVisa = false }
        }
    }

    // MARK: Pieces

    private var ring: some View {
        ZStack {
            ProgressRing(progress: ringProgress, size: 146, lineWidth: 13,
                         tint: result.firstTryPercent >= 70 ? CU.C.success : CU.C.warningFill,
                         track: CU.C.surface2)
            VStack(spacing: -2) {
                Text("\(result.firstTryPercent)").font(.cuStat(44)).foregroundStyle(CU.C.text)
                Text("FIRST TRY").font(.cuMicro).foregroundStyle(CU.C.textFaint)
            }
        }
        // Press, then the ink bleeding out from under it. Reduce Motion keeps the ink and the
        // haptic and drops the lift, the tilt and the scale.
        .cuPress(pressed, angle: -3, from: 0.86, lift: 6)
        .background {
            Circle()
                .fill(result.firstTryPercent >= 70 ? CU.C.successTint : CU.C.warningTint)
                .frame(width: 168, height: 168)
                .opacity(pressed ? 1 : 0)
                .scaleEffect(reduceMotion || pressed ? 1 : 0.8)
                .animation(reduceMotion ? .easeInOut(duration: 0.2) : .easeOut(duration: 0.14).delay(0.1),
                           value: pressed)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(result.firstTryPercent) percent right first time")
    }

    private var headline: some View {
        VStack(spacing: 5) {
            Text(title)
                .font(.cuTitle)
                .foregroundStyle(CU.C.text)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.cuCallout)
                .foregroundStyle(CU.C.textSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var title: String {
        if payload.mode == .placement { return "That's where you start" }
        if result.isPerfect { return "Clean run" }
        switch result.firstTryPercent {
        case 90...:  return "Sharp"
        case 70..<90: return "Solid"
        case 50..<70: return "Getting there"
        default:      return "That's the hard part done"
        }
    }

    private var subtitle: String {
        switch payload.mode {
        case .placement:
            let opened = payload.placementUnlocked - 1
            guard opened >= 1 else { return "Starting from hello. Nothing to prove." }
            let legs = opened == 1 ? "the first leg" : "the first \(opened) legs"
            // The credit is never clamped, so a strong run can open more legs than a non payer may
            // play. "The rest is yours to play" would then be a promise the next tap refuses, which
            // is the one thing a paywall must never do. The credit is real and waiting either way.
            guard progress.paidUnlocked else {
                return "We've opened \(legs). The first \(Paywall.freeUnitCount) units are yours to play now."
            }
            return "We've opened \(legs). The rest is yours to play."
        case .warmUp:
            return "\(result.firstTry) of \(result.graded) straight back."
        case .refresh:
            return "\(result.graded) faded items, back in place."
        case .stop:
            return "\(result.firstTry) of \(result.graded) right first time."
        }
    }

    private var milesRow: some View {
        HStack(spacing: CU.S.sm) {
            stat(symbol: "arrow.up.forward", value: "+\(Int(milesShown.rounded()))", label: "miles")
            if result.bestCombo >= 3 {
                stat(symbol: "flame.fill", value: "\(result.bestCombo)", label: "best run")
            }
            if let seconds = result.matchSeconds {
                stat(symbol: "stopwatch", value: "\(Int(seconds.rounded()))s", label: "match up")
            }
        }
    }

    private func stat(symbol: String, value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(palette.primary)
            Text(value).font(.cuStat(20)).foregroundStyle(CU.C.text).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.cuMicro).foregroundStyle(CU.C.textFaint)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CU.S.sm)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(CU.C.surface1))
        .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).strokeBorder(CU.C.hairline, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func tierBanner(_ tier: ExerciseTier) -> some View {
        banner(symbol: tier == .fluent ? "seal.fill" : "checkmark.seal.fill",
               tint: tier == .fluent ? CU.C.gold : CU.C.success,
               title: "\(legTitle) is \(tier.title)",
               subtitle: tier.blurb)
    }

    private var unlockBanner: some View {
        banner(symbol: "lock.open.fill",
               tint: palette.primary,
               onTint: palette.onPrimary,
               title: "Next leg is open",
               subtitle: "The road carries on from here.")
    }

    /// Departure below the bar earns nothing, and it used to say nothing either: the record was
    /// written, the path grew a tick, and the player was left to work out why no visa arrived.
    private func visaBanner(_ shortfall: Int) -> some View {
        banner(symbol: "airplane.departure",
               tint: CU.C.warningFill,
               title: "The visa needs \(ProgressStore.visaPercent)% first time",
               subtitle: "You had \(result.firstTry) of \(result.graded), \(shortfall) point\(shortfall == 1 ? "" : "s") short. Departure is always replayable, and nothing you have done is lost.")
    }

    /// `onTint` defaults to the app's on-colour, which is right for the adaptive tokens. A flag
    /// colour has its own, and the two are not interchangeable.
    private func banner(symbol: String,
                        tint: Color,
                        onTint: Color = CU.C.onBrand,
                        title: String,
                        subtitle: String) -> some View {
        HStack(spacing: CU.S.sm) {
            Image(systemName: symbol)
                // Not `.white`: `gold` and `success` both invert to light values in dark mode, so
                // a white glyph on them measured 1.6:1 and the banner read as a blank dot.
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(onTint)
                .frame(width: 34, height: 34)
                .background(Circle().fill(tint))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.cuSubhead).foregroundStyle(CU.C.text)
                Text(subtitle).font(.cuCaption).foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(tint.opacity(0.12)))
        .accessibilityElement(children: .combine)
    }

    private var legTitle: String {
        course.leg(result.legId)?.title ?? "This leg"
    }

    // MARK: Words

    private var strengthenedWords: [LexWord] { course.words(result.wordsStrengthened) }

    private var strengthened: some View {
        VStack(alignment: .leading, spacing: CU.S.xs) {
            Text("WORDS STRENGTHENED · \(strengthenedWords.count)")
                .font(.cuMicro).foregroundStyle(CU.C.textFaint)
            FlowLayout(spacing: 6, lineSpacing: 6, alignment: .leading) {
                ForEach(strengthenedWords, id: \.id) { word in
                    WordChip(word: word,
                             strength: memory[ItemKey.word(word)]?.mastery(),
                             rightToLeft: course.isRightToLeft)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var missedWords: [LexWord] {
        result.missedKeys.compactMap { ItemKey.wordId(from: $0).flatMap(course.word) }
    }

    private var missed: some View {
        VStack(alignment: .leading, spacing: CU.S.xs) {
            Text("THESE COME BACK IN THE WARM-UP")
                .font(.cuMicro).foregroundStyle(CU.C.textFaint)
            ForEach(missedWords.prefix(4), id: \.id) { word in
                HStack(spacing: CU.S.sm) {
                    Text(word.native)
                        .font(.nativeText(17, .semibold))
                        .foregroundStyle(CU.C.text)
                        .environment(\.layoutDirection, course.isRightToLeft ? .rightToLeft : .leftToRight)
                    Spacer(minLength: CU.S.xs)
                    Text(word.english).font(.cuCallout).foregroundStyle(CU.C.textSoft)
                }
                .padding(.horizontal, CU.S.sm)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(CU.C.surface1))
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var customs: some View {
        VStack(alignment: .leading, spacing: CU.S.xs) {
            Text("NEW CUSTOMS CARDS").font(.cuMicro).foregroundStyle(CU.C.textFaint)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CU.S.xs) {
                    ForEach(award.newCards) { card in
                        CustomsCardTile(card: card)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func worthRemembering(_ line: String) -> some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(CU.C.warning)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text("WORTH REMEMBERING").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                Text(line).font(.cuCallout).foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(CU.C.warningTint))
        .accessibilityElement(children: .combine)
    }

    private func nextPreview(_ stop: Stop) -> some View {
        HStack(spacing: CU.S.sm) {
            Image(systemName: stop.kind.symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.primary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(palette.primary.opacity(0.14)))
            VStack(alignment: .leading, spacing: 1) {
                Text("NEXT").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                Text(stop.title).font(.cuSubhead).foregroundStyle(CU.C.text).lineLimit(1)
                Text(stop.subtitle).font(.cuCaption).foregroundStyle(CU.C.textSoft).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.md)
        .accessibilityElement(children: .combine)
    }

    /// The edge of the free units, said once and without a number. The price belongs on the paywall,
    /// where it comes from StoreKit already formatted for the customer's own storefront.
    private var wallCard: some View {
        HStack(spacing: CU.S.sm) {
            Image(systemName: "signpost.right.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.primary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(palette.primary.opacity(0.14)))
            VStack(alignment: .leading, spacing: 1) {
                Text("THE ROAD GOES ON").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                // No reassurance underneath. "Everything you've played stays yours" answers a fear
                // nobody had until it was raised, and raising it here, at the exact moment the app
                // starts asking for money, plants the idea that progress could have been taken away.
                Text("That's the first \(Paywall.freeUnitCount) units")
                    .font(.cuSubhead).foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.md)
        .accessibilityElement(children: .combine)
    }

    private var buttons: some View {
        VStack(spacing: CU.S.xs) {
            if let onContinue {
                PrimaryButton(title: "Keep going",
                              symbol: "arrow.right",
                              tint: palette.primary,
                              foreground: palette.onPrimary,
                              action: onContinue)
            } else if let onUnlock {
                PrimaryButton(title: "See the full course",
                              symbol: "arrow.right",
                              tint: palette.primary,
                              foreground: palette.onPrimary,
                              action: onUnlock)
            } else if let onReplay {
                PrimaryButton(title: "Take Departure again",
                              symbol: "arrow.clockwise",
                              tint: palette.primary,
                              foreground: palette.onPrimary,
                              action: onReplay)
            }
            SecondaryButton(title: onContinue == nil && onUnlock == nil ? "Done" : "That's enough for now",
                            tint: palette.primary,
                            action: onDone)
        }
        .padding(.top, CU.S.xs)
    }
}

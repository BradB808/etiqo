import SwiftUI

/// Step one of onboarding.
///
/// Claiming the app is useful is cheap, so this shows instead: genuine rules from genuine
/// countries deal onto the table one at a time, a stamp presses over the pile, and only then does
/// a line of copy appear. Nothing here is written by hand, it is read out of `ContentStore`,
/// which is the whole point: what you see is what you get.
///
/// Which is why the subtitle counts the cards on the screen instead of naming a number. The deck
/// holds three, and three of these cards plus the stamp and the closing line want roughly 690pt
/// at the default text size, while an iPhone SE leaves this step about 510pt between the step bar
/// and Continue. The pile is now whatever fits the space it is given, and the copy says how many
/// that turned out to be, so the screen cannot promise a rule it is not showing.
struct OnboardingExplainer: View {
    @Environment(ContentStore.self) private var content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How many beats have landed. A card takes one beat each, then the stamp, then the closing
    /// line. Counting rather than a set of booleans is what lets a tap jump straight to the end,
    /// and it is what lets a page showing two of the three cards run the same sequence one beat
    /// shorter: every page reads this counter against its own card count.
    @State private var beat = 0
    @State private var skipped = false

    private struct Showcase: Identifiable {
        let country: Country
        let rule: Rule
        var id: String { country.id }
    }

    /// Read on every pass rather than captured once into `@State`. The library is decoded off the
    /// main actor and this step can be on screen before it lands, and a deck captured at that
    /// moment stays empty for good. `pick` is deterministic, so reading it again always deals the
    /// same hand.
    private var deck: [Showcase] { Self.pick(from: content) }

    /// The last beat the sequence reaches. A page showing fewer cards has finished before this
    /// and ignores the beats after its own.
    private var lastBeat: Int { deck.count + 2 }

    var body: some View {
        let deck = self.deck
        return ViewThatFits(in: .vertical) {
            page(deck, showing: 3)
            page(deck, showing: 2)
            page(deck, showing: 1)
            // Nothing fits. At the accessibility sizes the heading alone is half an SE screen, so
            // scrolling is the honest answer there, and one card is what keeps the subtitle true.
            ScrollView {
                page(deck, showing: 1)
                    .padding(.bottom, CU.S.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        // Never a blocker: one tap lands the whole sequence rather than waiting it out.
        .onTapGesture { revealAll() }
        // Keyed on the load state because the first run can happen with an empty library, and a
        // screen that offered to show you a rule and never did would be worse than no screen.
        .task(id: content.state) { await run() }
    }

    // MARK: Pieces

    /// One complete page holding at most `limit` cards. Every candidate is measured, only the
    /// first that fits is built, so nothing below decides anything for itself: the count it was
    /// handed is the count its copy names.
    private func page(_ deck: [Showcase], showing limit: Int) -> some View {
        let shown = Array(deck.prefix(limit))
        return VStack(alignment: .leading, spacing: CU.S.md) {
            heading(shown.count)
            pile(shown)
            closing(after: shown.count)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuGutter()
        .padding(.top, CU.S.xs)
    }

    private func heading(_ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(CU.C.brand)
                .frame(width: 42, height: 42)
                .background(Circle().fill(CU.C.brandSoft))
            Text("The things nobody tells you")
                .font(.cuTitle).foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(Self.promise(count))
                .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The subtitle counts what is on the screen rather than what the deck holds. This line is the
    /// app's first claim about itself, so it is the last one that can afford to say three and
    /// show two.
    private static func promise(_ count: Int) -> String {
        switch count {
        case 1:  return "One of them, from a real destination, right now."
        case 2:  return "Two of them, from two destinations, right now."
        case 3:  return "Three of them, from three destinations, right now."
        // Only while the library is still being read, and only for as long as that takes.
        default: return "Real rules, from real destinations, right now."
        }
    }

    private func pile(_ shown: [Showcase]) -> some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: CU.S.xs) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { i, item in
                    ruleCard(item, index: i)
                }
            }
            // Room left under the pile so the stamp lands on the corner rather than on the rule
            // it is meant to be endorsing.
            .padding(.bottom, stampSize - unit)

            stamp(after: shown.count).offset(x: unit, y: unit * 0.5)
        }
        .padding(.top, CU.S.xxs)
    }

    private func ruleCard(_ item: Showcase, index: Int) -> some View {
        let shown = beat > index
        return HStack(alignment: .top, spacing: CU.S.sm) {
            VStack(spacing: 5) {
                FlagView(id: item.country.id, width: 44, corner: 9, shadow: true)
                Text(item.country.name)
                    .font(.cuMicro)
                    .foregroundStyle(CU.C.textFaint)
                    .lineLimit(2)
                    // The column is a fixed width, so at accessibility sizes a name like Morocco
                    // breaks mid-word rather than wrapping. Shrinking reads as a caption, hyphen
                    // free, which a broken word does not.
                    .minimumScaleFactor(0.6)
                    .multilineTextAlignment(.center)
            }
            .frame(width: 60)

            VStack(alignment: .leading, spacing: 5) {
                SeverityChip(severity: item.rule.severity)
                Text(item.rule.title)
                    .font(.cuSubhead).foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(CU.C.jade)
                        .padding(.top, 2)
                    Text(item.rule.doThis)
                        .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .cuCard(radius: CU.R.md)
        .rotationEffect(.degrees(tilt(index)))
        .offset(y: shown ? 0 : 30)
        .scaleEffect(shown ? 1 : 0.94, anchor: .top)
        .opacity(shown ? 1 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.country.name). \(item.rule.severity.label). \(item.rule.title). \(item.rule.doThis)")
    }

    /// A dealt hand is never perfectly square. Fixed per position rather than random, so the
    /// layout does not reshuffle itself on every redraw.
    private func tilt(_ index: Int) -> Double {
        guard !reduceMotion else { return 0 }
        return [-1.1, 0.8, -0.5][index % 3]
    }

    /// The stamp is measured in `unit`, the size its own smallest type is rendering at, rather
    /// than in fixed points. The word is what has to fit, and the word grows with the text size
    /// setting, so the circle has to grow with it or one notch of Dynamic Type breaks the word
    /// in half.
    private var unit: CGFloat { Font.cuMicroSize }

    /// Ten units across. "DESTINATIONS" is 7.7 units wide, it sits below the centre where the
    /// circle has already started closing in, and the inner ring takes half a unit back, which
    /// needs 9.3 before the word touches anything and ten to look deliberate. The old stamp was a
    /// fixed 88pt, eight units at the default text size and fewer at every size above it, which is
    /// why the last S was already on the rim before anyone touched the text size setting.
    private var stampSize: CGFloat { unit * 10 }

    private func stamp(after count: Int) -> some View {
        let shown = beat >= count + 1
        return ZStack {
            Circle().fill(CU.C.surface1)
            Circle().strokeBorder(CU.C.brand.opacity(0.8),
                                  style: StrokeStyle(lineWidth: unit * 0.23, dash: [unit * 0.45, unit * 0.36]))
            Circle().strokeBorder(CU.C.brand.opacity(0.3), lineWidth: 1).padding(unit * 0.5)
            VStack(spacing: -1) {
                Text("\(max(content.countries.count, 1))")
                    .font(.cuStat(23)).foregroundStyle(CU.C.brand)
                Text("DESTINATIONS")
                    .font(.cuMicro).foregroundStyle(CU.C.brand.opacity(0.85))
                    // The circle is drawn to fit this word, so neither of these should ever fire.
                    // They are here because a wrap is the one failure this element cannot survive:
                    // it put "ONS" on a second line, outside the rim.
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(width: stampSize, height: stampSize)
        .rotationEffect(.degrees(reduceMotion ? 0 : -9))
        .shadow(color: CU.C.brand.opacity(shown ? 0.28 : 0), radius: unit * 1.3, y: unit * 0.55)
        .cuPress(shown, angle: -14, from: 1.5, lift: 10)
        .opacity(shown ? 1 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(content.countries.count) destinations")
    }

    /// No padding of its own above it. The pile already leaves a stamp's height of clear space
    /// under the last card, so a second gap on top of the stack spacing bought nothing but the
    /// scrolling that hid the card this line follows.
    private func closing(after count: Int) -> some View {
        let shown = beat >= count + 2
        return HStack(alignment: .center, spacing: CU.S.sm) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(CU.C.jade)
                .frame(width: 34, height: 34)
                .background(Circle().fill(CU.C.jadeTint))
            Text("All of them bundled in, so it still works on the plane.")
                .font(.cuCallout).foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : 8)
    }

    // MARK: Sequence

    private func run() async {
        let deck = self.deck
        guard !deck.isEmpty else { return }
        let last = deck.count + 2

        // A tap that landed while the library was still loading still counts. The sequence it
        // asked to skip had not been dealt yet, and it is not going to ask twice.
        guard !skipped else {
            withAnimation(.easeInOut(duration: 0.25)) { beat = last }
            return
        }

        guard !reduceMotion else {
            // The same rules and the same stamp, no travel. The point survives.
            withAnimation(.easeInOut(duration: 0.25)) { beat = last }
            return
        }

        // Cards, stamp, closing line. Roughly three and a half seconds if left alone. A page
        // showing fewer cards than the deck holds reaches its own last beat early and spends the
        // remainder standing still, which is invisible: there is nothing left for it to reveal.
        let schedule: [Double] = Array(repeating: 0.78, count: deck.count) + [0.72, 0.42]
        for (i, gap) in schedule.enumerated() {
            let wait = i == 0 ? 0.3 : gap
            try? await Task.sleep(for: .seconds(wait))
            // A cancelled sleep throws, and `try?` swallows it, so the loop would otherwise
            // race to the end animating a view that has already gone.
            if Task.isCancelled || skipped { return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.76)) { beat += 1 }
        }
    }

    private func revealAll() {
        let last = lastBeat
        guard beat < last else { return }
        skipped = true
        Haptics.soft()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { beat = last }
    }

    /// Three real rules, chosen the same way every launch.
    ///
    /// Three that can each show a rule, rather than the first three and whatever survives: the
    /// old version filtered after taking the prefix, so one rule-less country left the pile a card
    /// short with no sign that anything had gone missing.
    private static func pick(from content: ContentStore) -> [Showcase] {
        let wanted = ["jp", "ma", "br", "th", "in", "it", "mx", "kr"]
        var out: [Showcase] = []

        func take(_ list: [Country]) {
            for c in list {
                guard out.count < 3 else { return }
                guard !out.contains(where: { $0.country.id == c.id }),
                      let rule = shortestRule(of: c) else { continue }
                out.append(Showcase(country: c, rule: rule))
            }
        }

        take(wanted.compactMap { content.byId[$0] })
        if out.count < 3 { take(content.featured.isEmpty ? content.countries : content.featured) }
        return out
    }

    /// Preference goes to essentials with the shortest title: a long title reads as a paragraph
    /// and stops looking like a rule.
    private static func shortestRule(of country: Country) -> Rule? {
        let essential = country.essentialRules
        let pool = essential.isEmpty ? country.modules.flatMap(\.rules) : essential
        return pool.min { $0.title.count < $1.title.count }
    }
}

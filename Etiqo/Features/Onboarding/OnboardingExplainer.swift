import SwiftUI

/// Step one of onboarding.
///
/// Claiming the app is useful is cheap, so this shows instead: three genuine rules from three
/// genuine countries deal onto the table one at a time, a stamp presses over the pile, and only
/// then does a line of copy appear. Nothing here is written by hand, it is read out of
/// `ContentStore`, which is the whole point: what you see is what you get.
struct OnboardingExplainer: View {
    @Environment(ContentStore.self) private var content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How many beats have landed. Beats 1...3 are the cards, 4 is the stamp, 5 the closing line.
    /// Counting rather than a set of booleans is what lets a tap jump straight to the end.
    @State private var beat = 0
    @State private var cards: [Showcase] = []
    @State private var skipped = false

    private var stampBeat: Int { cards.count + 1 }
    private var closingBeat: Int { cards.count + 2 }

    private struct Showcase: Identifiable {
        let country: Country
        let rule: Rule
        var id: String { country.id }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.md) {
                heading

                ZStack(alignment: .bottomTrailing) {
                    VStack(spacing: CU.S.xs) {
                        ForEach(Array(cards.enumerated()), id: \.element.id) { i, item in
                            ruleCard(item, index: i)
                        }
                    }
                    // Room left under the pile so the stamp lands on the corner rather than on
                    // the rule it is meant to be endorsing.
                    .padding(.bottom, stampSize - unit)

                    stamp.offset(x: unit, y: unit * 0.5)
                }
                .padding(.top, CU.S.xxs)

                closing
            }
            .cuGutter()
            .padding(.top, CU.S.xs)
            .padding(.bottom, CU.S.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .contentShape(Rectangle())
        // Never a blocker: one tap lands the whole sequence rather than waiting it out.
        .onTapGesture { revealAll() }
        .task { await run() }
    }

    // MARK: Pieces

    private var heading: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(CU.C.brand)
                .frame(width: 42, height: 42)
                .background(Circle().fill(CU.C.brandSoft))
            Text("The things nobody tells you")
                .font(.cuTitle).foregroundStyle(CU.C.text)
            Text("Three of them, from three destinations, right now.")
                .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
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

    private var stamp: some View {
        let shown = beat >= stampBeat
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

    private var closing: some View {
        HStack(alignment: .center, spacing: CU.S.sm) {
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
        .padding(.top, CU.S.md)
        .opacity(beat >= closingBeat ? 1 : 0)
        .offset(y: beat >= closingBeat ? 0 : 8)
    }

    // MARK: Sequence

    private func run() async {
        cards = Self.pick(from: content)
        guard !cards.isEmpty else { return }

        guard !reduceMotion else {
            // Same three rules and the same stamp, no travel. The point survives.
            withAnimation(.easeInOut(duration: 0.25)) { beat = closingBeat }
            return
        }

        // Cards, stamp, closing line. Roughly three and a half seconds if left alone.
        let schedule: [Double] = Array(repeating: 0.78, count: cards.count) + [0.72, 0.42]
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
        guard beat < closingBeat else { return }
        skipped = true
        Haptics.soft()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { beat = closingBeat }
    }

    /// Three real rules, chosen the same way every launch. Preference goes to essentials with the
    /// shortest title: a long title reads as a paragraph and stops looking like a rule.
    private static func pick(from content: ContentStore) -> [Showcase] {
        let wanted = ["jp", "ma", "br", "th", "in", "it", "mx", "kr"]
        var pool = wanted.compactMap { content.byId[$0] }
        if pool.count < 3 {
            pool += (content.featured.isEmpty ? content.countries : content.featured)
                .filter { c in !pool.contains { $0.id == c.id } }
        }
        return pool.prefix(3).compactMap { c in
            let all = c.allRules
            let essential = all.filter { $0.rule.severity == .essential }
            guard let best = (essential.isEmpty ? all : essential)
                .min(by: { $0.rule.title.count < $1.rule.title.count }) else { return nil }
            return Showcase(country: c, rule: best.rule)
        }
    }
}

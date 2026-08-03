import SwiftUI

// MARK: - Native text
//
// The app's rounded display family has no coverage for Devanagari, Khmer, Amharic, Thai and most
// of the other scripts this feature puts on screen. SwiftUI falls back silently and the result is
// inconsistent weight and vertical rhythm, so native strings ask for the default design instead.

extension Font {
    static func nativeText(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight)
    }
}

/// One native string. Scales with Dynamic Type up to a ceiling, because a 60pt headword at
/// accessibility sizes pushes the options off the screen it is being answered on.
struct NativeText: View {
    let text: String
    var size: CGFloat = 28
    var weight: Font.Weight = .semibold
    var rightToLeft: Bool = false
    var color: Color = CU.C.text
    var roman: String? = nil

    @ScaledMetric(relativeTo: .title2) private var scale: CGFloat = 1

    var body: some View {
        Text(text)
            .font(.nativeText(size * min(scale, 1.5), weight))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, rightToLeft ? .rightToLeft : .leftToRight)
            .accessibilityLabel(roman.map { "\(text), \($0)" } ?? text)
    }
}

// MARK: - Course cache
//
// `CourseBuilder.build` walks the whole lexicon, script table and phrase pool. Doing that inside
// a view body would rebuild every course on every keystroke of the picker's search field.

@Observable
final class LearnCourses {
    private var courses: [String: Course] = [:]
    private var countryLookups: [String: [String: Country]] = [:]
    private var tips: [String: [String]] = [:]

    func course(_ code: String, _ content: ContentStore) -> Course? {
        if let hit = courses[code] { return hit }
        guard let built = LanguageCatalog.course(for: code, content: content) else { return nil }
        courses[code] = built
        return built
    }

    func countries(_ course: Course, _ content: ContentStore) -> [String: Country] {
        if let hit = countryLookups[course.code] { return hit }
        let built = ExerciseFactory.countryLookup(course, content)
        countryLookups[course.code] = built
        return built
    }

    func foreignTips(_ course: Course, _ content: ContentStore) -> [String] {
        if let hit = tips[course.code] { return hit }
        let built = ExerciseFactory.foreignTips(course, content)
        tips[course.code] = built
        return built
    }

    /// Course structure is deterministic, so this only exists for a course reset in Settings.
    func forget(_ code: String) {
        courses[code] = nil
        countryLookups[code] = nil
        tips[code] = nil
    }
}

// MARK: - Small readouts

/// Three pips: Learned, Polished, Fluent. Gold on the third, which is the one place in this
/// feature gold is spent.
struct TierPips: View {
    /// Nil when the leg has never been closed out.
    let tier: ExerciseTier?
    var accent: Color = CU.C.brand
    var size: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// What is on screen, which trails `tier` by a beat when a tier has just been claimed so the
    /// pips can fill left to right rather than all at once.
    @State private var shown: Int = -1

    private func filled(_ i: Int) -> Bool { shown >= i }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(filled(i) ? (i == 2 ? CU.C.gold : accent) : accent.opacity(0.25))
                    .frame(width: size, height: size)
            }
        }
        .accessibilityLabel(tier.map { "\($0.title)" } ?? "Not finished")
        .onAppear { shown = tier?.rawValue ?? -1 }
        .onChange(of: tier) { old, new in
            claim(from: old?.rawValue ?? -1, to: new?.rawValue ?? -1)
        }
    }

    /// 120ms apart, and only on the way up. Reduce Motion fills them together.
    private func claim(from old: Int, to new: Int) {
        guard new > old, !reduceMotion else {
            shown = new
            return
        }
        for step in (old + 1)...new {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(step - old - 1) * 0.12) {
                withAnimation(CU.A.quick) { shown = step }
            }
        }
    }
}

struct StrengthBar: View {
    let value: Double
    var width: CGFloat = 46
    var tint: Color = CU.C.jade

    var body: some View {
        Capsule()
            .fill(CU.C.surface3)
            .frame(width: width, height: 4)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(value < 0.4 ? CU.C.warningFill : tint)
                    .frame(width: max(3, width * min(1, max(0, value))), height: 4)
            }
            .accessibilityHidden(true)
    }
}

/// A word and how well it is holding. The end-of-stop screen's best idea: it makes the memory
/// model visible, and it is true.
struct WordChip: View {
    let word: LexWord
    var strength: Double? = nil
    var rightToLeft: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(word.native)
                .font(.nativeText(15, .semibold))
                .foregroundStyle(CU.C.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .environment(\.layoutDirection, rightToLeft ? .rightToLeft : .leftToRight)
            Text(word.english)
                .font(.cuMicro)
                .foregroundStyle(CU.C.textSoft)
                .lineLimit(1)
            if let strength {
                StrengthBar(value: strength, width: 40)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(CU.C.surface1))
        .overlay(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).strokeBorder(CU.C.hairline, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(word.native), \(word.english)")
    }
}

/// The Customs deck collectible.
struct CustomsCardTile: View {
    let card: CustomsCard
    var width: CGFloat = 210

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                FlagView(id: card.countryId, width: 22, corner: 4)
                Text(card.english).font(.cuMicro).foregroundStyle(CU.C.textFaint).lineLimit(1)
                Spacer(minLength: 0)
            }
            Text(card.native)
                .font(.nativeText(18, .semibold))
                .foregroundStyle(CU.C.text)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(card.context)
                .font(.cuCaption)
                .foregroundStyle(CU.C.textSoft)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(width: width, alignment: .leading)
        .frame(minHeight: 128, alignment: .top)
        .cuCard(radius: CU.R.md)
        .accessibilityElement(children: .combine)
    }
}

/// The switcher chip at the top of the Learn tab.
struct CourseFlagChip: View {
    let countryId: String?
    let name: String
    let selected: Bool
    var accent: Color = CU.C.brand
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.select()
            action()
        } label: {
            HStack(spacing: 6) {
                if let countryId {
                    FlagView(id: countryId, width: 20, corner: 4)
                }
                Text(name).font(.cuLabel).lineLimit(1)
            }
            .foregroundStyle(selected ? CU.C.onBrand : CU.C.text)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(Capsule().fill(selected ? accent : CU.C.surface1))
            .overlay(Capsule().strokeBorder(selected ? .clear : CU.C.hairline, lineWidth: 1))
        }
        .cuPressable()
        .accessibilityLabel("\(name)\(selected ? ", selected" : "")")
    }
}

// MARK: - Path furniture

/// The full-width band that opens a leg. Reads like a station board.
struct LegStationHeader: View {
    let leg: Leg
    let palette: CountryPalette
    let tier: ExerciseTier?
    let strength: Double?
    let doneCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: CU.S.xs) {
                Image(systemName: leg.symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.onPrimary)
                Text(leg.title)
                    .font(.cuHeading)
                    .foregroundStyle(palette.onPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: CU.S.xs)
                if !leg.isPrologue {
                    TierPips(tier: tier, accent: palette.onPrimary)
                }
            }
            HStack(spacing: CU.S.xs) {
                Text(leg.subtitle)
                    .font(.cuCaption)
                    .foregroundStyle(palette.onPrimary.opacity(0.85))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CU.S.xs)
                // Counters and readouts sit on their own surface. They land at the far end of
                // `heroRich`, which is the flag's `secondary` and can be a pale yellow, and
                // `onPrimary` is white in most of the 200 palettes.
                readout("\(doneCount)/\(leg.stops.count)", symbol: "mappin.and.ellipse")
                // Word for word, because an unlabelled bar under a stop counter reads as the same
                // measure: an untouched leg whose words were refreshed in a warm-up showed 0/7
                // over a full-width bar, which says the opposite of 0/7.
                if let strength {
                    readout("\(Int((strength * 100).rounded()))% held", symbol: "brain.head.profile")
                }
            }
        }
        .padding(.horizontal, CU.S.md)
        .padding(.vertical, CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                .fill(palette.heroRich)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(leg.title). \(doneCount) of \(leg.stops.count) stops done"
                            + (strength.map { ". Memory holding at \(Int(($0 * 100).rounded())) percent" } ?? "")
                            + (tier.map { ". \($0.title)" } ?? ""))
    }

    private func readout(_ text: String, symbol: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 9, weight: .bold))
            Text(text).font(.cuMicro)
        }
        .foregroundStyle(CU.C.text)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Capsule().fill(CU.C.surface1.opacity(0.92)))
        .fixedSize()
    }
}

/// One node on the route. Locked stops are quiet rather than padlocked: nothing here is shouting
/// at you about what you have not done yet.
struct StopNode: View {
    let stop: Stop
    let isUnlocked: Bool
    let isDone: Bool
    let isCursor: Bool
    let isFaded: Bool
    let palette: CountryPalette
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var side: CGFloat { isCursor ? 72 : 56 }

    private var fill: some ShapeStyle {
        if isDone { return AnyShapeStyle(palette.hero) }
        if !isUnlocked { return AnyShapeStyle(CU.C.surface3) }
        return AnyShapeStyle(CU.C.surface1)
    }

    private var symbolTint: Color {
        if isDone { return palette.onPrimary }
        if !isUnlocked { return CU.C.textFaint.opacity(0.7) }
        return palette.primary
    }

    var body: some View {
        Button {
            guard isUnlocked else { return }
            Haptics.tap()
            action()
        } label: {
            ZStack {
                Circle()
                    .fill(fill)
                    .frame(width: side, height: side)
                    .overlay {
                        Circle().strokeBorder(
                            isDone ? .clear : (isUnlocked ? palette.primary.opacity(0.55) : CU.C.hairlineStrong),
                            lineWidth: isUnlocked && !isDone ? 2 : 1
                        )
                    }
                    // Gates carry a second ring, so a checkpoint reads as heavier than a stop.
                    .overlay {
                        if stop.kind.isGate {
                            Circle()
                                .strokeBorder(isDone ? palette.onPrimary.opacity(0.55) : palette.primary.opacity(0.35),
                                              style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                                .padding(5)
                        }
                    }
                    .shadow(color: isCursor ? palette.primary.opacity(0.45) : .clear, radius: 14, y: 6)

                Image(systemName: stop.kind.symbol)
                    .font(.system(size: side * 0.34, weight: .bold))
                    .foregroundStyle(symbolTint)

                if isCursor {
                    Circle()
                        .strokeBorder(palette.primary, lineWidth: 3)
                        .frame(width: side + 10, height: side + 10)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isDone {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(CU.C.success)
                        .background(Circle().fill(CU.C.surface0).padding(2))
                        .offset(x: 3, y: -1)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                // The faded dot is a fact about memory, not a demand. Hollow on purpose.
                if isFaded {
                    Circle()
                        .strokeBorder(CU.C.warningFill, lineWidth: 2)
                        .background(Circle().fill(CU.C.surface0))
                        .frame(width: 13, height: 13)
                        .offset(x: 2, y: 1)
                }
            }
        }
        .buttonStyle(NodeButtonStyle(reduceMotion: reduceMotion))
        .disabled(!isUnlocked)
        .accessibilityLabel(label)
        .accessibilityHint(isUnlocked ? "Starts this stop" : "Finish the stop before it first")
    }

    private var label: String {
        var parts = ["\(stop.title), \(stop.kind.label)"]
        if isDone { parts.append("done") } else if !isUnlocked { parts.append("locked") }
        if isCursor { parts.append("next up") }
        if isFaded { parts.append("worth reviewing") }
        return parts.joined(separator: ", ")
    }
}

private struct NodeButtonStyle: ButtonStyle {
    let reduceMotion: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.92 : 1))
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(CU.A.snappy, value: configuration.isPressed)
    }
}

/// The route line behind one row. Drawn per row rather than as one long Path so the path scroll
/// can stay lazy: a fifty node course is exactly the case a single giant shape would choke on.
struct RouteSegment: Shape {
    let previousOffset: CGFloat?
    let offset: CGFloat
    let nextOffset: CGFloat?

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let mid = CGPoint(x: rect.midX + offset, y: rect.midY)
        if let previousOffset {
            let start = CGPoint(x: rect.midX + previousOffset, y: rect.minY)
            p.move(to: start)
            p.addQuadCurve(to: mid, control: CGPoint(x: rect.midX + offset, y: rect.minY + rect.height * 0.28))
        }
        if let nextOffset {
            let end = CGPoint(x: rect.midX + nextOffset, y: rect.maxY)
            p.move(to: mid)
            p.addQuadCurve(to: end, control: CGPoint(x: rect.midX + offset, y: rect.maxY - rect.height * 0.28))
        }
        return p
    }
}

/// Stops weave gently across the centre line, five to a full period.
enum RoutePath {
    static func offset(for index: Int) -> CGFloat {
        CGFloat(sin(Double(index) * .pi * 2 / 5)) * 28
    }
}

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

/// What a band and the route index need about a unit that `Leg` does not carry.
struct ChapterMark: Hashable {
    /// The unit's number in the journey. Nil for the alphabet prologue and for Departure: those
    /// are the covers rather than chapters, and numbering them would put a thirteenth unit on a
    /// twelve unit course.
    let ordinal: Int?

    /// Named rather than `none`, because `mark ?? .none` on an optional resolves to
    /// `Optional.none` and Swift only warns about it.
    static let blank = ChapterMark(ordinal: nil)
}

/// Deterministic per leg. `String.hashValue` is seeded per process, so hashing here would re-tilt
/// every stamp on each launch and the same route would look different every time. Shared so a
/// unit's stamp sits at the same angle whether the unit is open or folded.
extension Leg {
    var stampTilt: Double {
        let h = id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 997 }
        return Double(h % 11) - 5
    }
}

/// The full-width band that opens a unit. Reads like a station board.
///
/// It is also the control that opens and closes the unit under it. At 321 stops the band is the
/// only thing on the path that knows where one chapter ends and the next begins, so it had to
/// become the handle as well as the sign.
struct LegStationHeader: View {
    let leg: Leg
    let ink: LegInk
    let mark: ChapterMark
    let tier: ExerciseTier?
    let strength: Double?
    let doneCount: Int
    let isExpanded: Bool
    /// Beyond the free boundary and not paid for. The purchase is per unit and beyond, so the one
    /// lock in this feature lives here, on the band, which is already the handle for a unit as a
    /// whole. Never one per node: a column of padlocks is the thing this path exists instead of.
    var isPaid: Bool = false
    let onToggle: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: onToggle) { band }
            .cuPressable()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityHint(isPaid
                               ? "Opens the full course"
                               : (isExpanded ? "Closes this unit" : "Opens this unit"))
    }

    private var band: some View {
        Group {
            // At accessibility sizes the title alone can be four lines, so nothing shares a row
            // with anything. Two crowded rows become one honest column.
            if typeSize.isAccessibilitySize {
                stacked
            } else {
                compact
            }
        }
        .padding(.horizontal, CU.S.md)
        .padding(.vertical, CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                .fill(ink.gradient)
        )
        // A pale flag colour keeps its paleness, so a band can land close to the light canvas.
        // The hairline is what stops it dissolving into the page.
        .overlay(
            RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                .strokeBorder(CU.C.hairline, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous))
    }

    private var compact: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: CU.S.xs) {
                ordinalMark
                lockMark
                title
                Spacer(minLength: CU.S.xs)
                // Three empty pips on a unit that cannot be played yet reads as a score of nought
                // rather than as a unit that is simply not yours yet.
                if !leg.isPrologue && !isPaid {
                    TierPips(tier: tier, accent: ink.bandInk)
                }
                disclosure
            }
            HStack(spacing: CU.S.xs) {
                goal
                Spacer(minLength: CU.S.xs)
                readouts
            }
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: CU.S.xs) {
            HStack(spacing: CU.S.xs) {
                ordinalMark
                lockMark
                Spacer(minLength: 0)
                disclosure
            }
            title
            goal
            VStack(alignment: .leading, spacing: 6) { readouts }
            if !leg.isPrologue && !isPaid {
                TierPips(tier: tier, accent: ink.bandInk)
            }
        }
    }

    /// One glyph, in the leg's own ink rather than in gold. Gold is the app's one scarcity colour
    /// and it is already spent on Fluent: a paid unit wearing it would read as an achievement.
    @ViewBuilder
    private var lockMark: some View {
        if isPaid {
            Image(systemName: "lock.fill")
                // Sized off the size `.cuMicro` is actually rendering at, so the glyph grows with
                // the ordinal chip beside it instead of shrinking away from it.
                .font(.system(size: Font.cuMicroSize, weight: .bold))
                .foregroundStyle(ink.bandInk)
                .accessibilityHidden(true)
        }
    }

    private var title: some View {
        Text(leg.title)
            .font(.cuHeading)
            .foregroundStyle(ink.bandInk)
            // Shrinking a title that is already at an accessibility size is undoing the setting,
            // so past that point it wraps as far as it needs to instead.
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.7)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The unit's one line goal, verbatim from the course file.
    private var goal: some View {
        Text(leg.subtitle)
            .font(.cuCaption)
            .foregroundStyle(ink.bandInk.opacity(0.85))
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The unit number, set like a platform number. The prologue and Departure have none and take
    /// the leg's own symbol in the same box, so the row keeps its shape either way.
    private var ordinalMark: some View {
        Group {
            if let ordinal = mark.ordinal {
                Text(String(format: "%02d", ordinal))
                    .font(.system(size: Font.cuMicroSize, weight: .black, design: .monospaced))
            } else {
                Image(systemName: leg.symbol)
                    .font(.system(size: Font.cuMicroSize, weight: .bold))
            }
        }
        .foregroundStyle(ink.bandInk)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        // Measured from the size the font is actually rendering at, not from a raw point value:
        // a box that keeps its width while the number inside it grows loses the number.
        .frame(minWidth: Font.cuMicroSize * 2.4)
        .background(RoundedRectangle(cornerRadius: CU.R.xs, style: .continuous)
            .fill(ink.bandInk.opacity(0.16)))
        .overlay(RoundedRectangle(cornerRadius: CU.R.xs, style: .continuous)
            .strokeBorder(ink.bandInk.opacity(0.32), lineWidth: 1))
        .fixedSize()
    }

    /// No rotation, no transition. What this chevron controls is up to 27 rows arriving at once,
    /// and a chevron that turns smoothly in front of an instant reflow reads as a stutter.
    ///
    /// A paid unit's band opens the offer rather than the unit, so it takes the "goes somewhere"
    /// chevron instead of the "expands here" one. A disclosure arrow over a sheet is a small lie
    /// and this is the screen where small lies cost the most.
    private var disclosure: some View {
        Image(systemName: isPaid ? "chevron.right" : (isExpanded ? "chevron.up" : "chevron.down"))
            .font(.system(size: Font.cuMicroSize, weight: .black))
            .foregroundStyle(ink.bandInk.opacity(0.8))
            .frame(width: Font.cuMicroSize * 1.7)
    }

    @ViewBuilder
    private var readouts: some View {
        // Counters and readouts sit on their own surface rather than on the band. They land at the
        // far end of the gradient, and the band's ink is chosen against its near end.
        readout("\(doneCount)/\(leg.stops.count)", symbol: "mappin.and.ellipse")
        // Word for word, because an unlabelled bar under a stop counter reads as the same
        // measure: an untouched leg whose words were refreshed in a warm-up showed 0/7
        // over a full-width bar, which says the opposite of 0/7.
        if let strength {
            readout("\(Int((strength * 100).rounded()))% held", symbol: "brain.head.profile")
        }
    }

    private func readout(_ text: String, symbol: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: Font.cuMicroSize * 0.85, weight: .bold))
            Text(text).font(.cuMicro)
        }
        .foregroundStyle(CU.C.text)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Capsule().fill(CU.C.surface1.opacity(0.92)))
        .fixedSize()
    }

    private var label: String {
        var parts: [String] = []
        if let ordinal = mark.ordinal { parts.append("Unit \(ordinal)") }
        parts.append(leg.title)
        if !leg.subtitle.isEmpty { parts.append(leg.subtitle) }
        parts.append("\(doneCount) of \(leg.stops.count) stops done")
        if isPaid { parts.append("included with the full course") }
        if let strength {
            parts.append("memory holding at \(Int((strength * 100).rounded())) percent")
        }
        if let tier, !isPaid { parts.append(tier.title) }
        return parts.joined(separator: ". ")
    }
}

// MARK: - A unit, folded

/// The weave the path draws down the page, laid on its side and compressed to one length. Same
/// gesture, a fraction of the height, so a closed unit still reads as route rather than as a row
/// in a table.
struct FoldedRoute: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let amplitude = Double(min(6, rect.height / 2 - 1))
        let steps = 60
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        for step in 1...steps {
            let t = Double(step) / Double(steps)
            p.addLine(to: CGPoint(x: rect.minX + rect.width * CGFloat(t),
                                  y: rect.midY + CGFloat(sin(t * .pi * 2 * 2.5) * amplitude)))
        }
        return p
    }
}

/// A unit folded to a single line.
///
/// A finished unit must not cost 27 stops of scrolling to get past, and a unit three chapters ahead
/// must not cost 27 either. But hiding either behind a plain disclosure row would turn the route
/// into a table of contents, which is the thing the route exists instead of. So the route is still
/// drawn: the same pale bed under the same dark line, filled as far as the learner actually walked
/// it, with the unit's stamp at the end of it exactly where the open path would put it.
struct CollapsedLegStrip: View {
    let leg: Leg
    let ink: LegInk
    let doneCount: Int
    /// When the unit was cleared, if it was.
    let date: Date?
    /// Set only when this is the unit the cursor is in, which happens when the learner has closed
    /// the unit they are on. Without it a folded current unit would be the one place on the path
    /// with no visible next step.
    let nextStopTitle: String?
    /// Beyond the free boundary. The trail and the dashed stamp are unchanged: a route nobody has
    /// walked yet already draws correctly, and the only thing that needs saying is why.
    var isPaid: Bool = false
    let onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption2) private var typeScale: CGFloat = 1

    private var total: Int { leg.stops.count }
    private var isEarned: Bool { total > 0 && doneCount == total }
    private var walked: CGFloat { total == 0 ? 0 : CGFloat(doneCount) / CGFloat(total) }
    /// Capped for the same reason `LegMilestone` caps: the stamp is a disc, and text that grows
    /// without the disc growing with it simply leaves the disc.
    private var stampSide: CGFloat { 44 * min(typeScale, 1.3) }

    var body: some View {
        Button(action: onOpen) {
            content
                .padding(.horizontal, CU.S.md)
                .padding(.vertical, CU.S.xs)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .cuPressable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityHint(isPaid ? "Opens the full course" : "Opens this unit")
    }

    @ViewBuilder
    private var content: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: CU.S.xs) {
                HStack(alignment: .top, spacing: CU.S.sm) {
                    stamp
                    caption
                    Spacer(minLength: 0)
                }
                trail
            }
        } else {
            HStack(spacing: CU.S.sm) {
                VStack(alignment: .leading, spacing: 6) {
                    trail
                    caption
                }
                stamp
            }
        }
    }

    private var trail: some View {
        ZStack(alignment: .leading) {
            FoldedRoute()
                .stroke(CU.C.surface2, style: StrokeStyle(lineWidth: 11, lineCap: .round))
            FoldedRoute()
                .stroke(ink.ahead, style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [0.5, 9]))
            if walked > 0 {
                FoldedRoute()
                    .trim(from: 0, to: walked)
                    .stroke(ink.haze, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                FoldedRoute()
                    .trim(from: 0, to: walked)
                    .stroke(ink.line, style: StrokeStyle(lineWidth: 5, lineCap: .round))
            }
        }
        .frame(height: 22)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private var caption: some View {
        Text(captionText)
            .font(.cuMicro)
            // A paid unit takes the readable grey rather than the faint one. It is content that is
            // there, not content that is missing.
            .foregroundStyle(nextStopTitle == nil && !isPaid ? CU.C.textFaint : CU.C.textSoft)
            .tracking(0.4)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var captionText: String {
        if let nextStopTitle { return "NEXT UP · \(nextStopTitle.uppercased())" }
        if isEarned {
            guard let date else { return "\(total) STOPS · CLEARED" }
            let stamped = date
                .formatted(.dateTime.day(.twoDigits).month(.abbreviated).year(.twoDigits))
                .uppercased()
            return "\(total) STOPS · CLEARED \(stamped)"
        }
        if doneCount > 0 { return "\(doneCount) OF \(total) STOPS" }
        // "AHEAD" is a promise about progression and would be false here: this unit is not waiting
        // on the learner, it is part of what the full course includes.
        return isPaid ? "\(total) STOPS · IN THE FULL COURSE" : "\(total) STOPS AHEAD"
    }

    private var stamp: some View {
        ZStack {
            if isEarned { Circle().fill(CU.C.surface1) }
            Circle()
                .strokeBorder(isEarned ? ink.line.opacity(0.7) : CU.C.hairlineStrong,
                              style: StrokeStyle(lineWidth: 1.8, dash: [4, 3]))
            if isEarned, !ink.countryId.isEmpty {
                FlagView(id: ink.countryId, width: stampSide * 0.42, corner: 3)
                    .opacity(0.9)
            } else {
                Image(systemName: leg.symbol)
                    .font(.system(size: stampSide * 0.3, weight: .bold))
                    .foregroundStyle(isEarned ? ink.line.opacity(0.8) : CU.C.textFaint.opacity(0.45))
            }
        }
        .frame(width: stampSide, height: stampSide)
        .rotationEffect(.degrees(leg.stampTilt))
        // Ink soaks unevenly into paper. A perfectly opaque stamp looks printed, not stamped.
        .opacity(isEarned ? 0.95 : 1)
    }

    private var label: String {
        var parts = [leg.title]
        if let nextStopTitle { parts.append("next up, \(nextStopTitle)") }
        parts.append(isEarned
                     ? "cleared, all \(total) stops"
                     : "\(doneCount) of \(total) stops done")
        if isPaid { parts.append("included with the full course") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - The contents page of the route

/// Fourteen units is more than a scroll can hold in your head, and the whole point of folding them
/// away is to be able to move between them. One ticket stub per unit, the one you are on ringed,
/// tap to open it and go there.
///
/// A stub for a unit that is not open yet is quiet rather than barred. Reading ahead is allowed and
/// playing ahead is not, and which is which is `ProgressStore.lockState`'s decision, never this
/// view's: the nodes it scrolls you to carry the same state whether you arrived by index or by
/// thumb. Jumping is also how a paid unit gets opened and read, since its band leads to the offer.
struct RouteIndexRail: View {
    struct Item: Identifiable, Hashable {
        let id: String
        let title: String
        let symbol: String
        let mark: ChapterMark
        let done: Int
        let total: Int
        let isFocus: Bool
        /// Whether the leg's first stop can be played, which is the only sense in which a unit is
        /// open. Nothing here decides it.
        let isOpen: Bool
        /// Closed because it is beyond the free boundary rather than because it is ahead of the
        /// learner. The two look different here for the same reason they look different on the
        /// path: one is a fact about progress and the other is not.
        var isPaid: Bool = false
    }

    let items: [Item]
    let inks: [String: LegInk]
    let onJump: (String) -> Void

    @ScaledMetric(relativeTo: .caption) private var typeScale: CGFloat = 1

    /// Capped, like every other measure in this feature that has to hold a word: at AX5 an uncapped
    /// stub is wider than the phone and the rail becomes one card you cannot see the end of.
    private var stubWidth: CGFloat { 116 * min(typeScale, 1.5) }
    private var stubHeight: CGFloat { 64 * min(typeScale, 1.9) }
    private var barWidth: CGFloat { stubWidth - CU.S.xs * 2 }

    var body: some View {
        ScrollViewReader { rail in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CU.S.xs) {
                    ForEach(items) { item in
                        stub(item).id(item.id)
                    }
                }
                .padding(.vertical, 2)
            }
            .onAppear { centre(rail, animated: false) }
            .onChange(of: items.first(where: { $0.isFocus })?.id) { _, _ in
                centre(rail, animated: true)
            }
        }
    }

    private func centre(_ rail: ScrollViewProxy, animated: Bool) {
        guard let focus = items.first(where: { $0.isFocus })?.id else { return }
        if animated {
            withAnimation(CU.A.smooth) { rail.scrollTo(focus, anchor: .center) }
        } else {
            rail.scrollTo(focus, anchor: .center)
        }
    }

    private func stub(_ item: Item) -> some View {
        let ink = inks[item.id] ?? LegInk.neutral
        let walked: CGFloat = item.total == 0 ? 0 : CGFloat(item.done) / CGFloat(item.total)

        // A stub for a unit that is not open yet is faint. A paid one is a step up from that, in
        // the readable grey, carrying the same small lock the band does: present, priced, not
        // absent.
        let quiet: Color = item.isPaid ? CU.C.textSoft : CU.C.textFaint

        return Button {
            onJump(item.id)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Group {
                        if let ordinal = item.mark.ordinal {
                            Text(String(format: "%02d", ordinal))
                                .font(.system(size: Font.cuMicroSize, weight: .black, design: .monospaced))
                        } else {
                            Image(systemName: item.symbol)
                                .font(.system(size: Font.cuMicroSize, weight: .bold))
                        }
                    }
                    .foregroundStyle(item.isOpen ? ink.line : quiet)
                    Spacer(minLength: 0)
                    if item.isPaid {
                        Image(systemName: "lock.fill")
                            .font(.system(size: Font.cuMicroSize * 0.85, weight: .bold))
                            .foregroundStyle(CU.C.textSoft)
                    }
                }
                Text(item.title)
                    .font(.cuMicro)
                    .foregroundStyle(item.isOpen ? CU.C.text : quiet)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                Capsule()
                    .fill(CU.C.surface3)
                    .frame(width: barWidth, height: 3)
                    .overlay(alignment: .leading) {
                        if walked > 0 {
                            Capsule()
                                .fill(ink.line)
                                .frame(width: max(3, barWidth * walked), height: 3)
                        }
                    }
            }
            .padding(CU.S.xs)
            .frame(width: stubWidth, alignment: .leading)
            .frame(minHeight: stubHeight, alignment: .top)
            .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                .fill(item.isFocus ? ink.line.opacity(0.10) : CU.C.surface1))
            .overlay(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                .strokeBorder(item.isFocus ? ink.line : CU.C.hairline,
                              lineWidth: item.isFocus ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous))
        }
        .cuPressable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(item))
        .accessibilityHint("Goes to this unit")
    }

    private func label(_ item: Item) -> String {
        var parts: [String] = []
        if let ordinal = item.mark.ordinal { parts.append("Unit \(ordinal)") }
        parts.append(item.title)
        parts.append("\(item.done) of \(item.total) stops done")
        if item.isPaid {
            parts.append("included with the full course")
        } else if !item.isOpen {
            parts.append("not open yet")
        }
        if item.isFocus { parts.append("where you are") }
        return parts.joined(separator: ", ")
    }
}

/// One node on the route. Locked stops are quiet rather than padlocked: nothing here is shouting
/// at you about what you have not done yet.
///
/// Three states rather than two, because "you have not got here yet" and "this one is in the full
/// course" are opposite messages and drawing them identically tells a learner they are behind when
/// they are not. A stop that is merely ahead of the frontier is drawn as absent, in the app's grey
/// hairline. A paid one is drawn as present: it keeps the leg's own ink, at a weight that reads as
/// an invitation rather than a wall, and it stays tappable, because opening the offer is the one
/// useful thing a tap there can do.
struct StopNode: View {
    let stop: Stop
    let lock: StopLockState
    let isDone: Bool
    let isCursor: Bool
    let isFaded: Bool
    let ink: LegInk
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var side: CGFloat { isCursor ? 72 : 56 }
    private var isOpen: Bool { lock == .open }
    private var isPaid: Bool { lock == .paid }

    private var fill: some ShapeStyle {
        if isDone { return AnyShapeStyle(ink.gradient) }
        if isOpen { return AnyShapeStyle(CU.C.surface1) }
        // Paid and not-yet-reached share the recessed fill. What separates them is the ring and
        // the ink, which is a quieter difference than a padlock and a truer one.
        return AnyShapeStyle(CU.C.surface3)
    }

    private var symbolTint: Color {
        if isDone { return ink.bandInk }
        if isOpen { return ink.line }
        return isPaid ? ink.line.opacity(0.55) : CU.C.textFaint.opacity(0.7)
    }

    /// The leg's ink at reduced weight for a paid stop, the app's grey for one not reached. The
    /// ring is where the two states are told apart at a glance.
    private var ringColor: Color {
        if isOpen { return ink.line.opacity(0.8) }
        return isPaid ? ink.line.opacity(0.35) : CU.C.hairlineStrong
    }

    var body: some View {
        Button {
            // Not disabled when paid: the tap is what opens the offer. Only a stop the learner
            // genuinely has not reached refuses, exactly as it always has.
            guard lock != .notReached else { return }
            Haptics.tap()
            action()
        } label: {
            ZStack {
                Circle()
                    .fill(fill)
                    .frame(width: side, height: side)
                    .overlay {
                        Circle().strokeBorder(
                            isDone ? .clear : ringColor,
                            lineWidth: isOpen && !isDone ? 2.5 : 1
                        )
                    }
                    // Gates carry a second ring, so a checkpoint reads as heavier than a stop.
                    .overlay {
                        if stop.kind.isGate {
                            Circle()
                                .strokeBorder(isDone
                                              ? ink.bandInk.opacity(0.55)
                                              : ink.line.opacity(isPaid ? 0.25 : 0.4),
                                              style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                                .padding(5)
                        }
                    }
                    .shadow(color: isCursor ? ink.line.opacity(0.45) : .clear, radius: 14, y: 6)

                Image(systemName: stop.kind.symbol)
                    .font(.system(size: side * 0.34, weight: .bold))
                    .foregroundStyle(symbolTint)

                if isCursor {
                    Circle()
                        .strokeBorder(ink.line, lineWidth: 3)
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
        .disabled(lock == .notReached)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private var hint: String {
        if isOpen { return "Starts this stop" }
        return isPaid ? "Opens the full course" : "Finish the stop before it first"
    }

    /// "Locked" is the wrong word for a paid stop: nothing has been taken away and nothing has
    /// been failed. It is simply part of what the full course includes.
    private var label: String {
        var parts = ["\(stop.title), \(stop.kind.label)"]
        if isDone {
            parts.append("done")
        } else if isPaid {
            parts.append("included with the full course")
        } else if lock == .notReached {
            parts.append("locked")
        }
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
///
/// Split into halves because the two halves belong to different stops: the piece above a node is
/// travelled once the stop before it is done, the piece below once the stop itself is. Drawn as
/// one shape, a whole row of trail flipped state a stop too early.
struct RouteSegment: Shape {
    enum Half { case inbound, outbound }

    let half: Half
    /// Where the trail enters from above, and where it leaves to below.
    let neighbourOffset: CGFloat
    let offset: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let mid = CGPoint(x: rect.midX + offset, y: rect.midY)
        switch half {
        case .inbound:
            p.move(to: CGPoint(x: rect.midX + neighbourOffset, y: rect.minY))
            p.addQuadCurve(to: mid, control: CGPoint(x: rect.midX + offset, y: rect.minY + rect.height * 0.28))
        case .outbound:
            p.move(to: mid)
            p.addQuadCurve(to: CGPoint(x: rect.midX + neighbourOffset, y: rect.maxY),
                           control: CGPoint(x: rect.midX + offset, y: rect.maxY - rect.height * 0.28))
        }
        return p
    }
}

/// One half of one row's trail. A route on a map is drawn twice, a wide pale bed under a narrow
/// dark line, and that is the whole difference between an inked route and a wire. Travelled is
/// solid and heavy, ahead is a dotted plan at the same width as the bed.
struct TrailStroke: View {
    let shape: RouteSegment
    let ink: LegInk
    let travelled: Bool
    let drawn: CGFloat

    private var reveal: CGFloat { max(0.0001, drawn) }

    var body: some View {
        ZStack {
            shape
                .trim(from: 0, to: reveal)
                .stroke(travelled ? ink.haze : CU.C.surface2,
                        style: StrokeStyle(lineWidth: 13, lineCap: .round))
            shape
                .trim(from: 0, to: reveal)
                .stroke(travelled ? ink.line : ink.ahead,
                        style: StrokeStyle(lineWidth: travelled ? 6 : 4,
                                           lineCap: .round,
                                           dash: travelled ? [] : [0.5, 9]))
        }
        .accessibilityHidden(true)
    }
}

/// Stops weave gently across the centre line, five to a full period.
enum RoutePath {
    static func offset(for index: Int) -> CGFloat {
        CGFloat(sin(Double(index) * .pi * 2 / 5)) * 28
    }
}

// MARK: - The beat at the end of a leg

/// Node, node, node with nothing between them is a list with curves. A leg ends in a stamp, in the
/// passport's own vocabulary and in the leg's own flag colour, so finishing one is an event and
/// the next one starts against a different colour.
struct LegMilestone: View {
    let leg: Leg
    let ink: LegInk
    let isEarned: Bool
    let tier: ExerciseTier?
    let date: Date?
    /// Where the trail comes down from, so the stamp is on the route rather than beside it.
    let entryOffset: CGFloat
    let drawn: CGFloat

    @ScaledMetric(relativeTo: .caption2) private var typeScale: CGFloat = 1

    /// Capped for the same reason `NativeText` caps: the stamp is a disc, and text that grows
    /// without the disc growing with it simply leaves the disc.
    private var side: CGFloat { 104 * min(typeScale, 1.3) }

    private var dateText: String {
        guard let date else { return "" }
        return date.formatted(.dateTime.day(.twoDigits).month(.abbreviated).year(.twoDigits)).uppercased()
    }

    var body: some View {
        VStack(spacing: 0) {
            TrailStroke(shape: RouteSegment(half: .inbound, neighbourOffset: entryOffset, offset: 0),
                        ink: ink,
                        travelled: isEarned,
                        drawn: drawn)
                .frame(height: 34)
            stamp
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, CU.S.sm)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private var stamp: some View {
        ZStack {
            if isEarned {
                Circle().fill(CU.C.surface1)
            }
            Circle()
                .strokeBorder(isEarned ? ink.line.opacity(0.7) : CU.C.hairlineStrong,
                              style: StrokeStyle(lineWidth: 2.4, dash: [5, 4]))
            Circle()
                .strokeBorder(isEarned ? ink.line.opacity(0.32) : CU.C.hairline, lineWidth: 1)
                .padding(6)

            if isEarned {
                earnedFace
            } else {
                Image(systemName: leg.symbol)
                    .font(.system(size: side * 0.22, weight: .bold))
                    .foregroundStyle(CU.C.textFaint.opacity(0.45))
            }
        }
        .frame(width: side, height: side)
        .rotationEffect(.degrees(leg.stampTilt))
        // Ink soaks unevenly into paper. A perfectly opaque stamp looks printed, not stamped.
        .opacity(isEarned ? 0.95 : 1)
    }

    private var earnedFace: some View {
        VStack(spacing: 2) {
            Text(leg.title.uppercased())
                .font(.system(size: side * 0.082, weight: .black, design: .rounded))
                .tracking(0.4)
                .foregroundStyle(ink.line)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, side * 0.16)

            if ink.countryId.isEmpty {
                Image(systemName: leg.symbol)
                    .font(.system(size: side * 0.2, weight: .bold))
                    .foregroundStyle(ink.line.opacity(0.8))
            } else {
                FlagView(id: ink.countryId, width: side * 0.28, corner: 3)
                    .opacity(0.92)
            }

            Text(dateText)
                .font(.system(size: side * 0.065, weight: .bold, design: .monospaced))
                .foregroundStyle(ink.line.opacity(0.75))
                .lineLimit(1)

            Text((tier?.title ?? "Cleared").uppercased())
                .font(.system(size: side * 0.062, weight: .black, design: .rounded))
                .tracking(1.0)
                .foregroundStyle(ink.line.opacity(0.7))
                .lineLimit(1)
        }
    }

    private var label: String {
        guard isEarned else { return "\(leg.title), leg stamp not earned yet" }
        var parts = ["\(leg.title), leg cleared"]
        if let tier { parts.append(tier.title) }
        if !dateText.isEmpty { parts.append("stamped \(dateText)") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - The column the path does not use

/// Quiet, not blank. One mark every few stops in the free column: a contour, the flag the leg is
/// inked from, a stamp impression, or a glyph of the script being learned. No mascot, on purpose.
struct RouteMargin: View {
    let mark: RouteMark
    let ink: LegInk
    let glyph: String?
    let symbol: String
    let seed: Int

    private var side: CGFloat { 68 }

    var body: some View {
        content
            .frame(width: side, height: side)
            .rotationEffect(.degrees(Double(seed % 7) - 3))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        switch mark {
        case .contour:
            ContourLines(seed: seed)
                .stroke(ink.line.opacity(0.22), lineWidth: 1.2)
        case .flag:
            FlagView(id: ink.countryId, width: side * 0.72, corner: 4, showsEdge: false)
                .opacity(0.3)
        case .stamp:
            ZStack {
                Circle().strokeBorder(ink.line.opacity(0.26), style: StrokeStyle(lineWidth: 1.6, dash: [4, 4]))
                Image(systemName: symbol)
                    .font(.system(size: side * 0.26, weight: .bold))
                    .foregroundStyle(ink.line.opacity(0.22))
            }
            .padding(6)
        case .glyph:
            Text(glyph ?? "")
                .font(.nativeText(side * 0.62, .semibold))
                .foregroundStyle(ink.line.opacity(0.2))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
        }
    }
}

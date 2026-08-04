import SwiftUI

// MARK: - Starting a language
//
// Plays once per language, ever, at the moment somebody commits to one. It is the app issuing a
// visa: a passport leaf swings open, the language writes its own name on the page, the countries
// it opens land as flags, and a rubber stamp comes down on what the first unit teaches. Then it
// hands straight back to the caller, which asks where to start.
//
// Almost none of the vocabulary here is new. The paper stock, the guilloché watermark, the
// stitched spine, the leaf turning about its own leading edge and the four row round stamp all
// belong to `PassportBook.swift` and `PassportView.swift`, and they are borrowed rather than
// re-invented so that the first thing a learner sees of a new language is recognisably the same
// object as the rest of the app. The motion primitives are Learn's own four, from `Motion.swift`.
//
// It runs a little over three seconds. That is a deliberate ceiling: this screen is standing
// between a person and the thing they have just decided to do, and it only gets one showing, so
// anything longer is a first impression spent on itself.

struct StartLanguageView: View {
    let course: CourseSummary
    let palette: CountryPalette
    var onFinish: () -> Void

    @Environment(ContentStore.self) private var content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Staged one flag per beat, the way `LaunchIntroView` stages its own, so each element can be
    /// timed against the others rather than every element sharing one curve.
    @State private var wash = false
    @State private var pageIn = false
    @State private var nameIn = false
    @State private var ruleDrawn: CGFloat = 0
    @State private var flagsIn = false
    @State private var stamped = false
    @State private var goalIn = false
    @State private var sheen: CGFloat = -1
    @State private var finished = false

    /// Ignore taps until the sequence has drawn something worth looking at. `LaunchIntroView`
    /// carries the same 600ms window and for the same reason: a learner arrives here off a tap on
    /// the language they chose, and a finger still on the glass when the first frame lands would
    /// dismiss the whole thing before it had drawn anything.
    @State private var skippable = false

    /// Resolved once in `run`, not in `body`. Reading an authored course fills a cache on
    /// `ContentStore`, and a view body is not the place to do that.
    @State private var nativeName: String?
    @State private var rightToLeft = false
    @State private var opening: CourseOpening?

    /// The round stamp has to hold words, so it is sized in the units the words are actually
    /// rendered in rather than in raw points. Capped for the same reason `Font.scaled` caps: an
    /// uncapped stamp at AX5 is wider than the page it is being pressed onto.
    @ScaledMetric(relativeTo: .caption2) private var stampScale: CGFloat = 1

    private var stampDiameter: CGFloat { Self.stampBase * min(stampScale, 1.5) }

    /// What sits where the CEFR band used to, top right of the visa.
    ///
    /// "A1" was a code from a language teaching framework printed on the first screen of a course,
    /// which is the worst place for a word the reader has to look up. The number of units is the
    /// same promise in a unit anybody already owns, and it is the number the picker row showed a
    /// moment earlier, so the two agree.
    private var courseScale: String? {
        guard let units = course.unitCount, units > 0 else { return nil }
        return units == 1 ? "1 UNIT" : "\(units) UNITS"
    }

    private static let stampBase: CGFloat = 106

    /// The stamp stops sharing a line with the words well before the accessibility sizes: by
    /// xxLarge the two are already down to a third of the column each and neither reads.
    private var stampSitsBelow: Bool { typeSize >= .xxLarge }

    var body: some View {
        ZStack {
            backdrop

            VStack(spacing: CU.S.md) {
                GeometryReader { geo in
                    ScrollView {
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            leaf
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: geo.size.height)
                        .cuGutter()
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                skipHint
            }
            .padding(.vertical, CU.S.lg)
        }
        .contentShape(Rectangle())
        .onTapGesture { if skippable { finish() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double tap to continue")
        .task { await run() }
    }

    // MARK: - Sequence

    private func run() async {
        resolve()

        // Skippable on the same clock whichever branch runs below. Reduce Motion is not a reason
        // to trap somebody in a screen they have already read.
        Task { try? await Task.sleep(nanoseconds: 600_000_000); skippable = true }

        guard !reduceMotion else {
            // A dignified fade, and nothing that travels. Every offset, rotation and stagger below
            // is guarded on `reduceMotion`, so setting these flags only crosses opacity; the ruled
            // line and the stamp are set outside the animation so neither draws nor presses.
            ruleDrawn = 1
            stamped = true
            withAnimation(.easeInOut(duration: 0.35)) {
                wash = true; pageIn = true; nameIn = true; flagsIn = true; goalIn = true
            }
            Haptics.soft()
            await dwell(seconds: 2.4)
            return
        }

        // 0.00  the flag colour floods the desk. Ink, the first of Learn's four primitives.
        Haptics.soft()
        withAnimation(.easeOut(duration: 0.55)) { wash = true }

        // 0.12  the leaf swings open about its spine, the way a page turns in `PageTurner`.
        guard await beat(120_000_000) else { return }
        withAnimation(.spring(response: 0.62, dampingFraction: 0.78)) { pageIn = true }

        // 0.55  the language writes its own name, and a rule is drawn under it. Settle, then Draw.
        guard await beat(430_000_000) else { return }
        withAnimation(CU.A.settle) { nameIn = true }
        withAnimation(CU.A.draw.delay(0.10)) { ruleDrawn = 1 }

        // 0.92  the destinations land, one flag at a time. The stagger lives on each flag.
        guard await beat(370_000_000) else { return }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) { flagsIn = true }

        // 1.42  the stamp comes down. Press, and the haptic the app reserves for a stamp.
        // Set flat, not inside `withAnimation`: `cuPress` owns the motion and would otherwise
        // animate its own pre-state before animating out of it.
        guard await beat(500_000_000) else { return }
        stamped = true
        Haptics.medium()

        // 1.72  what the first unit actually teaches, in the course author's own words.
        guard await beat(300_000_000) else { return }
        withAnimation(.easeOut(duration: 0.40)) { goalIn = true }

        // 1.95  one pass of the flag's accent across the page. Never loops.
        guard await beat(230_000_000) else { return }
        withAnimation(.easeInOut(duration: 0.62)) { sheen = 1 }

        // 3.20  done.
        await dwell(seconds: 1.25)
    }

    /// Hold, then hand back. VoiceOver is the exception: the label is a paragraph, and finishing
    /// on a timer would cut it off mid sentence and yank the screen out from under the reader.
    /// The whole view is a button with a hint, so there is always a way forward.
    private func dwell(seconds: Double) async {
        guard !voiceOver else { return }
        guard await beat(UInt64(seconds * 1_000_000_000)) else { return }
        finish()
    }

    /// Sleep, and say whether the sequence is still wanted.
    ///
    /// This is the whole reason the arrival never appeared. `try? await Task.sleep` turns a
    /// cancelled sleep into "carry on", so when SwiftUI restarted the task the remaining beats
    /// each returned instantly and `dwell` called `finish()` on the way past. The cover was
    /// presented and dismissed inside a single frame, every time, and looked like it was never
    /// built. A cancelled beat now stops the sequence instead of racing it to the end.
    private func beat(_ nanoseconds: UInt64) async -> Bool {
        do { try await Task.sleep(nanoseconds: nanoseconds) } catch { return false }
        return !Task.isCancelled
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        Haptics.soft()
        onFinish()
    }

    // MARK: - What this screen is allowed to claim

    /// Everything printed here has to be true of the course that is about to be built, so it is
    /// read from the same places the builder reads: the authored course when there is one, and
    /// otherwise the first thing `CourseBuilder` will actually put in front of the learner.
    private func resolve() {
        if let file = content.authoredCourse(course.code) {
            nativeName = file.nativeName.nonEmpty
            rightToLeft = file.isRightToLeft
            if let unit = file.units.first {
                opening = CourseOpening(kicker: "UNIT 01",
                                        title: unit.title,
                                        goal: unit.goal)

            }
        }

        guard opening == nil else { return }

        // No authored course, so the language stays at traveller depth. A new writing system comes
        // before any of the words, which is what `CourseBuilder.prologueLeg` builds.
        if let script = course.scriptIds.first.flatMap({ content.script($0) }) {
            rightToLeft = script.isRightToLeft
            opening = CourseOpening(kicker: "FIRST STOP",
                                    title: script.name,
                                    goal: script.learnFirst.nonEmpty ?? "Where the reading starts")
        } else if let leg = CourseBuilder.spine.first {
            opening = CourseOpening(kicker: "FIRST STOP",
                                    title: leg.title,
                                    goal: leg.subtitle)
        }
    }

    /// `reachLine` reads "1 destination" in the singular, which does not fit anywhere this screen
    /// wants to put it.
    private var reach: String {
        course.countryCount == 1 ? "opens 1 destination" : course.reachLine
    }

    /// Only countries the bundle can actually draw a flag for.
    private var flagIds: [String] {
        course.countryIds.filter { content.byId[$0] != nil }
    }

    private var shownFlagIds: [String] { Array(flagIds.prefix(Self.flagLimit)) }
    /// Ten is what fits in two rows on the narrowest phone. The rest are counted, not drawn: the
    /// number is the claim, and the flags are only there to make it feel like a number of places.
    private static let flagLimit = 10
    private static let flagWidth: CGFloat = 28

    private var stampFlagId: String? {
        if let rep = course.representativeCountryId, content.byId[rep] != nil { return rep }
        return flagIds.first
    }

    private var spokenLabel: String {
        var parts = ["Starting \(course.name)."]
        if let nativeName { parts.append("Its own name for itself is \(nativeName).") }
        parts.append("\(course.name) \(reach).")
        if let opening {
            parts.append("You start with \(opening.title). \(opening.goal)")
        }
        return parts.joined(separator: " ")
    }

    // MARK: - Ink

    /// Flag palettes run from near white to near black and this ink is printed on paper stock, so
    /// the flag's own colour is not always usable: a Vatican yellow ruled line is an invisible
    /// ruled line. Take the darkest palette colour that can hold a stroke, and fall back to the
    /// passport's own ink rather than printing something nobody can read.
    private var ink: Color {
        [palette.deep, palette.secondary, palette.primary]
            .first { $0.cuLuminance < 0.42 } ?? PassportInk.ink
    }

    // MARK: - Backdrop

    /// The desk the passport is lying on. `LanguageVisaView` builds its ceremony the same way, so
    /// the two language milestones sit on the same surface.
    private var backdrop: some View {
        ZStack {
            palette.deep.ignoresSafeArea()
            RadialGradient(colors: [palette.primary.opacity(wash ? 0.55 : 0), .clear],
                           center: .init(x: 0.5, y: 0.22), startRadius: 10, endRadius: 460)
                .ignoresSafeArea()
        }
    }

    // MARK: - The leaf

    private var leaf: some View {
        PassportPage {
            VStack(alignment: .leading, spacing: CU.S.md) {
                header
                nameBlock
                destinations
                openingBlock
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Clears the stitched spine `PassportPage` draws down the leading edge.
            .padding(.leading, CU.S.xl)
            .padding(.trailing, CU.S.lg)
            .padding(.vertical, CU.S.xl)
            .overlay { sheenPass }
        }
        // `PassportPage` frames its content to fill whatever it is given, which inside a scroll
        // view would fight the spacers above and below for the height. The page hugs its printing.
        .fixedSize(horizontal: false, vertical: true)
        .opacity(pageIn ? 1 : 0)
        // The leaf turns about its own spine, with the same anchor and perspective `PageTurner`
        // uses. Reduce Motion keeps the paper and drops the turn.
        .rotation3DEffect(.degrees(reduceMotion || pageIn ? 0 : -74),
                          axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.5)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: CU.S.xs) {
            HStack(spacing: CU.S.xs) {
                Image(systemName: "airplane.departure")
                    .font(.cuMicro)
                Text("ENTRY VISA")
                    .font(.cuMicro)
                    .tracking(2.0)
                Spacer(minLength: 0)
                if let scale = courseScale {
                    Text(scale)
                        .font(.cuMicro)
                        .tracking(1.4)
                }
            }
            .foregroundStyle(PassportInk.inkSoft)

            Rectangle()
                .fill(ink.opacity(0.30))
                .frame(height: 1)
                .scaleEffect(x: ruleDrawn, anchor: .leading)
        }
    }

    private var nameBlock: some View {
        VStack(alignment: .leading, spacing: CU.S.xxs) {
            if let nativeName {
                // The language's own name for itself, which is what a course file's `nativeName`
                // is. `CourseSummary.scriptNativeName` is deliberately not used here: that is the
                // writing system's name, and printing ひらがな as though Japanese called itself
                // that would be a lie on the one screen that exists to tell the truth.
                NativeText(text: nativeName,
                           size: 40,
                           weight: .bold,
                           rightToLeft: rightToLeft,
                           color: PassportInk.ink)
                Text(course.name.uppercased())
                    .font(.cuMicro)
                    .tracking(1.8)
                    .foregroundStyle(PassportInk.inkFaint)
            } else {
                Text(course.name)
                    .font(.cuHero)
                    .foregroundStyle(PassportInk.ink)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(nameIn ? 1 : 0)
        .offset(y: reduceMotion || nameIn ? 0 : 10)
    }

    @ViewBuilder
    private var destinations: some View {
        if !shownFlagIds.isEmpty {
            VStack(alignment: .leading, spacing: CU.S.xs) {
                Text(reach.uppercased())
                    .font(.cuMicro)
                    .tracking(1.4)
                    .foregroundStyle(PassportInk.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    // The claim and the flags that back it arrive together, and after the name.
                    .opacity(nameIn ? 1 : 0)

                FlowLayout(spacing: CU.S.xxs, lineSpacing: CU.S.xxs, alignment: .leading) {
                    ForEach(Array(shownFlagIds.enumerated()), id: \.element) { i, id in
                        FlagView(id: id, width: Self.flagWidth, corner: CU.S.xxs)
                            .opacity(flagsIn ? 1 : 0)
                            .scaleEffect(reduceMotion || flagsIn ? 1 : 0.4)
                            .rotationEffect(.degrees(reduceMotion || flagsIn ? 0 : -12))
                            .animation(reduceMotion
                                       ? nil
                                       : .spring(response: 0.55, dampingFraction: 0.72)
                                           .delay(Double(i) * 0.035),
                                       value: flagsIn)
                    }
                    if flagIds.count > Self.flagLimit {
                        Text("+\(flagIds.count - Self.flagLimit)")
                            .font(.cuMicro)
                            .foregroundStyle(PassportInk.inkSoft)
                            .opacity(flagsIn ? 1 : 0)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var openingBlock: some View {
        if let opening {
            VStack(alignment: .leading, spacing: CU.S.sm) {
                Rectangle()
                    .fill(PassportInk.rule)
                    .frame(height: 1)
                    .scaleEffect(x: ruleDrawn, anchor: .leading)

                // A stamp beside a paragraph leaves neither enough room once the text grows, so
                // the stamp moves under the words rather than fighting them for the column.
                if stampSitsBelow {
                    VStack(alignment: .leading, spacing: CU.S.sm) {
                        openingText(opening)
                        stamp(opening)
                    }
                } else {
                    HStack(alignment: .top, spacing: CU.S.sm) {
                        openingText(opening)
                        stamp(opening)
                    }
                }
            }
        }
    }

    private func openingText(_ opening: CourseOpening) -> some View {
        VStack(alignment: .leading, spacing: CU.S.xxs) {
            Text("YOU START WITH")
                .font(.cuMicro)
                .tracking(1.6)
                .foregroundStyle(PassportInk.inkFaint)
            Text(opening.title)
                .font(.cuHeading)
                .foregroundStyle(PassportInk.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(opening.goal)
                .font(.cuCallout)
                .foregroundStyle(PassportInk.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(goalIn ? 1 : 0)
                .offset(y: reduceMotion || goalIn ? 0 : 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Arrives with the flags rather than with the name, so the page fills in a line at a time
        // instead of printing itself all at once.
        .opacity(flagsIn ? 1 : 0)
    }

    // MARK: - The stamp
    //
    // `PassportView.InkStamp`'s anatomy, four rows deep: what it is, the flag, the date, the mark.
    // The date is today's because this screen plays once per language ever, so today is the day
    // this language was entered.

    private func stamp(_ opening: CourseOpening) -> some View {
        ZStack {
            Circle().strokeBorder(ink.opacity(0.62), lineWidth: 2)
            Circle().strokeBorder(ink.opacity(0.34), lineWidth: 0.8).padding(CU.S.xxs)

            VStack(spacing: CU.S.xxs) {
                Text(opening.kicker)
                    .font(.cuMicro)
                    .tracking(0.8)
                    .foregroundStyle(ink.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, CU.S.sm)

                if let stampFlagId {
                    FlagView(id: stampFlagId, width: stampDiameter * 0.26, corner: CU.S.xxs)
                        .opacity(0.92)
                } else {
                    Image(systemName: "globe")
                        .font(.cuLabel)
                        .foregroundStyle(ink.opacity(0.7))
                }

                Text(issuedText)
                    // The point size `.cuMicro` is rendering at right now, so a date inside a
                    // circle still grows with the setting. `Theme.swift` exposes it for exactly
                    // this: shapes that hold a word need the number the font is actually using.
                    .font(.system(size: Font.cuMicroSize, weight: .bold, design: .monospaced))
                    .foregroundStyle(ink.opacity(0.7))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

            }
            .padding(.horizontal, CU.S.xxs)
        }
        .frame(width: stampDiameter, height: stampDiameter)
        .rotationEffect(.degrees(tilt))
        // Ink soaks unevenly into paper. A perfectly opaque stamp reads as printed, not stamped.
        .opacity(stamped ? 0.94 : 0)
        .animation(.easeOut(duration: 0.14), value: stamped)
        // Press: the stamp descends onto the page and settles. Reduce Motion is answered inside
        // the primitive, so this call site does not have to ask.
        .cuPress(stamped, angle: -11, from: 1.5, lift: 0)
        .accessibilityHidden(true)
    }

    private var issuedText: String {
        Date().formatted(.dateTime.day(.twoDigits).month(.abbreviated).year(.twoDigits)).uppercased()
    }

    /// Deterministic per language. `String.hashValue` is seeded per process, so hashing here would
    /// re-tilt the stamp on every launch. Same reasoning, and the same arithmetic, as `InkStamp`.
    private var tilt: Double {
        let h = course.code.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 997 }
        return Double(h % 11) - 5
    }

    // MARK: - Sheen

    /// One pass of the flag's own accent across the page, in the flag's colour rather than gold:
    /// gold is spent on Sealed countries and Fluent legs and nowhere else. Clipped by
    /// `PassportPage`, which is why it lives inside the content rather than over the leaf.
    @ViewBuilder
    private var sheenPass: some View {
        if !reduceMotion {
            GeometryReader { geo in
                LinearGradient(colors: [.clear, palette.accent.opacity(0.22), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: geo.size.width * 0.42)
                    .offset(x: sheen * geo.size.width * 1.1)
            }
            .allowsHitTesting(false)
        }
    }

    // MARK: - Skip

    private var skipHint: some View {
        HStack(spacing: CU.S.xxs) {
            Image(systemName: "hand.tap")
            Text(voiceOver ? "Tap to continue" : "Tap to skip")
        }
        .font(.cuMicro)
        .foregroundStyle(CU.C.onColorLight.opacity(0.6))
        .padding(.horizontal, CU.S.sm)
        .padding(.vertical, CU.S.xxs)
        .background(Capsule().fill(CU.C.onColorLight.opacity(0.10)))
        .opacity(skippable ? 1 : 0)
        .animation(CU.A.quick, value: skippable)
        .accessibilityHidden(true)
    }
}

// MARK: - What the course opens on

/// The first thing this course will actually teach, resolved from the authored course when there
/// is one and from the builder's own opening leg when there is not. Held as plain strings so that
/// nothing on screen can outrun what the content says.
private struct CourseOpening {
    /// The mark pressed into the stamp: "UNIT 01", or "FIRST STOP" at traveller depth.
    let kicker: String
    let title: String
    let goal: String
}

import SwiftUI

// MARK: - The route
//
// A path you can see beats a list. Stops weave across the centre line, legs open with a station
// band and close with a stamp, and locked stops are simply quiet: no padlocks shouting about what
// you have not done.
//
// Every leg is inked from a real flag rather than from the brand. A course is up to 58 stops, and
// one colour down all of them read as a list no matter how it wove. `RouteInks` decides which
// colour each leg gets and guarantees it can carry text; this file only spends them.
//
// There is deliberately no per-node entrance animation on scroll. A fifty node course is exactly
// the case the design spec bans that for, and it is exactly why the one draw this file does have
// happens once per course ever and is recorded in `CourseProgress.routeDrawnAt`.

struct CoursePathView: View {
    let course: Course
    /// The course's own accent, kept for the first frame and for a course whose countries do not
    /// resolve. Per leg colour comes from `RouteInks`.
    let palette: CountryPalette
    let cursorStopId: String?
    let onSelect: (Stop) -> Void

    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How much of the route has been inked in. 1 means "simply there", which is what it is on
    /// every open after the first.
    @State private var routeDrawn: Double = 1
    /// Legs whose opening line has already been drawn, so returning from a session draws the one
    /// that just opened and nothing else.
    @State private var openLegIds: Set<String> = []
    @State private var unlockingLegId: String?
    @State private var legDraw: CGFloat = 1
    /// A handful of characters of the script being learned, for the marginalia. Held rather than
    /// derived in the body: a kana course walks several hundred of them to find four.
    @State private var glyphs: [String] = []

    private var record: CourseProgress { progress.courseProgress(course.code) }
    private var memory: [String: ItemMemory] { record.memory }

    /// A leg is open once its first stop can be played.
    private var currentlyOpenLegIds: Set<String> {
        Set(course.legs.filter { leg in
            guard let first = leg.stops.first else { return false }
            return progress.isUnlocked(first, in: course)
        }.map(\.id))
    }

    var body: some View {
        let inks = RouteInks.plan(for: course, content: content)

        // Zero spacing on purpose: every gap between two rows is a gap in the route line, because
        // each row draws its own segment from its own rect. Breathing room is added to the leg
        // header instead, where the line is already broken.
        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: []) {
            ForEach(course.legs) { leg in
                let ink = inks[leg.id] ?? LegInk(source: palette.primary,
                                                 countryId: course.representativeCountryId ?? "")

                LegStationHeader(leg: leg,
                                 ink: ink,
                                 tier: leg.isPrologue ? nil : legTier(leg),
                                 strength: WordScheduler.legStrength(leg, memory: memory),
                                 doneCount: leg.stops.filter { record.isPlayed($0.id) }.count)
                    .padding(.top, CU.S.md)
                    .padding(.bottom, CU.S.xs)
                    // The header fades up behind the line as it passes, not before it.
                    .opacity(unlockingLegId == leg.id ? Double(legDraw) : 1)

                ForEach(Array(leg.stops.enumerated()), id: \.element.id) { position, stop in
                    row(stop, at: position, in: leg, ink: ink)
                        .id(stop.id)
                }

                milestone(leg, ink: ink)
            }
        }
        .onAppear { beginDrawIfOwed() }
        .task(id: course.code) { glyphs = Self.marginGlyphs(course) }
        .onChange(of: currentlyOpenLegIds) { old, new in
            drawNewlyOpened(from: old, to: new)
        }
    }

    private func legTier(_ leg: Leg) -> ExerciseTier? {
        record.legTier[leg.id].flatMap { ExerciseTier(rawValue: $0) }
    }

    // MARK: Drawing the route

    /// Once per course, ever. The whole path inks in from the top and the nodes fade up as the
    /// line reaches them. Afterwards the path is simply there, which is why this is recorded in
    /// the progress file rather than in view state.
    private func beginDrawIfOwed() {
        openLegIds = currentlyOpenLegIds
        guard progress.shouldDrawRoute(course.code) else { return }
        guard !reduceMotion else {
            // Skipped entirely, and still marked: the learner has seen the finished path, and
            // owing them a draw forever would mean drawing it the day they turn the setting off.
            progress.markRouteDrawn(course.code)
            return
        }
        routeDrawn = 0
        withAnimation(.easeOut(duration: 0.9)) { routeDrawn = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            progress.markRouteDrawn(course.code)
        }
    }

    /// A leg opening extends the line into it, once, with a light impact as the line lands.
    /// Under Reduce Motion the line is already complete and only the header crossfades.
    private func drawNewlyOpened(from old: Set<String>, to new: Set<String>) {
        let opened = new.subtracting(old)
        openLegIds = new
        guard let legId = opened.first, !reduceMotion else { return }
        unlockingLegId = legId
        legDraw = 0
        withAnimation(.easeOut(duration: 0.7)) { legDraw = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.72) {
            Haptics.tap()
            unlockingLegId = nil
        }
    }

    /// How much of this row's segment is inked. Two sources, and they never overlap: the once per
    /// course draw walks the whole path, a leg opening only touches the leg that just opened.
    private func drawn(_ stop: Stop) -> CGFloat {
        if unlockingLegId == stop.legId { return legDraw }
        guard routeDrawn < 1 else { return 1 }
        let reached = routeDrawn * Double(course.stopCount)
        return CGFloat(min(1, max(0, reached - Double(stop.index))))
    }

    // MARK: One stop

    private func row(_ stop: Stop, at position: Int, in leg: Leg, ink: LegInk) -> some View {
        let index = stop.index
        let isCursor = stop.id == cursorStopId
        let isDone = record.isPlayed(stop.id)
        let unlocked = progress.isUnlocked(stop, in: course)
        let faded = isDone && WordScheduler.isFaded(stop, memory: memory)
        let offset = RoutePath.offset(for: index)
        let labelLeading = offset <= 0
        let ink0 = drawn(stop)

        // The trail above a node belongs to the stop before it and the trail below to this one,
        // so a finished stop darkens the piece it actually walked. The first stop of a leg has no
        // piece above it in this leg: the band and the previous leg's stamp sit in that gap.
        let previous = position > 0 ? leg.stops[position - 1] : nil
        let inboundOffset = previous.map { RoutePath.offset(for: $0.index) } ?? offset
        let inboundTravelled = previous.map { record.isPlayed($0.id) } ?? isDone

        return ZStack {
            TrailStroke(shape: RouteSegment(half: .inbound, neighbourOffset: inboundOffset, offset: offset),
                        ink: ink,
                        travelled: inboundTravelled,
                        drawn: ink0)

            if position < leg.stops.count - 1 {
                TrailStroke(shape: RouteSegment(half: .outbound,
                                                neighbourOffset: RoutePath.offset(for: index + 1),
                                                offset: offset),
                            ink: ink,
                            travelled: isDone,
                            drawn: ink0)
            }

            HStack(spacing: 0) {
                if labelLeading {
                    label(stop, isCursor: isCursor, unlocked: unlocked, ink: ink, alignment: .trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // The node slides along the weave but its column does not, so the label
                        // has to give way by the same amount or the cursor ring sits on top of it.
                        .padding(.trailing, CU.S.xs + max(0, -offset))
                } else {
                    margin(stop, ink: ink, alignment: .leading)
                }

                StopNode(stop: stop,
                         isUnlocked: unlocked,
                         isDone: isDone,
                         isCursor: isCursor,
                         isFaded: faded,
                         ink: ink,
                         action: { onSelect(stop) })
                    .frame(width: 92)
                    .offset(x: offset)

                if labelLeading {
                    margin(stop, ink: ink, alignment: .trailing)
                } else {
                    label(stop, isCursor: isCursor, unlocked: unlocked, ink: ink, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, CU.S.xs + max(0, offset))
                }
            }
        }
        // Opacity only as the line passes. Per node entrance on scroll stays banned, which is
        // exactly why the route draw is once per course and not on every appear.
        .opacity(ink0 < 0.5 ? Double(ink0 * 2) : 1)
        .frame(height: isCursor ? 122 : 104)
        .frame(maxWidth: .infinity)
    }

    private func label(_ stop: Stop,
                       isCursor: Bool,
                       unlocked: Bool,
                       ink: LegInk,
                       alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 3) {
            if isCursor {
                Text("START")
                    .font(.cuMicro)
                    .foregroundStyle(ink.bandInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(ink.band))
            }
            Text(stop.title)
                .font(.cuLabel)
                .foregroundStyle(unlocked ? CU.C.text : CU.C.textFaint)
                .lineLimit(2)
                .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
            Text(stop.subtitle)
                .font(.cuMicro)
                .foregroundStyle(CU.C.textFaint)
                .lineLimit(2)
                .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHidden(true)
    }

    // MARK: The free column

    /// One mark every fourth stop, on the side the label is not using. Sparse on purpose: the
    /// point is that the column is not blank, not that it is busy.
    @ViewBuilder
    private func margin(_ stop: Stop, ink: LegInk, alignment: Alignment) -> some View {
        if stop.index % 4 == 2, let mark = markKind(for: stop, ink: ink) {
            RouteMargin(mark: mark,
                        ink: ink,
                        glyph: glyphs.isEmpty ? nil : glyphs[(stop.index / 4) % glyphs.count],
                        symbol: stop.kind.symbol,
                        seed: stop.index)
                .frame(maxWidth: .infinity, alignment: alignment)
                .padding(alignment == .leading ? .leading : .trailing, CU.S.xs)
        } else {
            Color.clear.frame(maxWidth: .infinity)
        }
    }

    private func markKind(for stop: Stop, ink: LegInk) -> RouteMark? {
        var kinds: [RouteMark] = [.contour, .stamp]
        if !ink.countryId.isEmpty { kinds.append(.flag) }
        if !glyphs.isEmpty { kinds.append(.glyph) }
        guard !kinds.isEmpty else { return nil }
        return kinds[(stop.index / 4) % kinds.count]
    }

    /// Four characters, spread across the script so the marginalia are not four vowels in a row.
    /// Latin courses have no script table and get none of these, which is correct: a lone Latin
    /// letter in the margin of an English speaker's route says nothing.
    private static func marginGlyphs(_ course: Course) -> [String] {
        let all = course.scripts.flatMap { $0.rows.flatMap { $0.chars.map(\.c) } }
        guard all.count >= 4 else { return all }
        let step = all.count / 4
        return (0..<4).map { all[$0 * step] }
    }

    // MARK: The beat at the end of a leg

    @ViewBuilder
    private func milestone(_ leg: Leg, ink: LegInk) -> some View {
        if let last = leg.stops.last {
            let earned = leg.stops.allSatisfy { record.isPlayed($0.id) }
            LegMilestone(leg: leg,
                         ink: ink,
                         isEarned: earned,
                         tier: leg.isPrologue ? nil : legTier(leg),
                         date: earned ? leg.stops.compactMap { record.record($0.id).lastCompleted }.max() : nil,
                         entryOffset: RoutePath.offset(for: last.index),
                         drawn: drawn(last))
                .opacity(drawn(last) < 0.5 ? Double(drawn(last) * 2) : 1)
        }
    }
}

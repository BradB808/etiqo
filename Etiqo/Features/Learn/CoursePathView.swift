import SwiftUI

// MARK: - The route
//
// A path you can see beats a list. Stops weave across the centre line, legs open with a station
// band and close with a stamp, and locked stops are simply quiet: no padlocks shouting about what
// you have not done.
//
// Every leg is inked from a real flag rather than from the brand. `RouteInks` decides which colour
// each leg gets and guarantees it can carry text; this file only spends them.
//
// This was built for a 58 stop phrasebook course and drew every one of those stops as one
// continuous ribbon. An authored course is a different animal. Twelve A1 Spanish units come out as
// 14 legs and 321 stops, and 321 stops in one ribbon has no top, no bottom and no way to tell where
// you are: it is the same undifferentiated list the weave was invented to escape, only six times
// longer. So the route is now read as chapters. One section per unit, the unit you are on open and
// the rest folded to a single compressed length of trail, an index across the top to move between
// them, and the scroll landing on your own stop rather than on stop one.
//
// Folding changes what is drawn and nothing at all about what can be played. Whether a stop can be
// played lives in `ProgressStore` and is not touched, restated or second guessed here, and the unit
// holding the cursor is the one that opens itself, so the next stop is always on screen and always
// reachable without a single tap.
//
// There are now two reasons a stop cannot be played and they are opposite messages, so the path
// asks `lockState` rather than `isUnlocked` and draws three states instead of two. "You have not
// reached this yet" stays exactly as quiet as it has always been. "This one is in the full course"
// is drawn as present rather than absent, is never disabled, and never implies the learner has
// done something wrong: it is an invitation, and a tap on it opens the offer. The lock glyph
// itself appears once per unit on the band, never once per node, because the purchase is per unit
// and beyond and because a column of padlocks is the thing this whole path exists instead of.
//
// Nothing here decides entitlement. `lockState` does, out of StoreKit, and this file only spends
// its answer.
//
// There is deliberately no per-node entrance animation on scroll, and opening a unit is not
// animated either: 27 rows arriving with a transition is exactly the case the design spec bans that
// for. The one draw this file does have happens once per course ever and is recorded in
// `CourseProgress.routeDrawnAt`.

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

    /// Units the learner has opened or closed by hand, laid over the default. Absent means the
    /// default applies, which is what lets the unit you have just reached open itself without ever
    /// contradicting a decision you made about some other unit.
    @State private var overrides: [String: Bool] = [:]
    /// Which course `overrides` belongs to.
    @State private var loadedCode: String?
    /// Leg id to its number in the journey. Derived once per course rather than once per body.
    @State private var marks: [String: ChapterMark] = [:]
    /// Leg id to how well its material is holding. Memoised because `legStrength` walks every item
    /// key in the leg, and twelve units of Spanish is some fifteen hundred of them.
    @State private var strengths: [String: Double] = [:]

    private var record: CourseProgress { progress.courseProgress(course.code) }
    private var memory: [String: ItemMemory] { record.memory }

    /// A leg is open once its first stop can be played, which now means reached AND paid for.
    /// A unit the learner has walked up to but not bought is not open, and must not be drawn as
    /// though the next tap would start it.
    private var currentlyOpenLegIds: Set<String> {
        Set(course.legs.filter { leg in
            guard let first = leg.stops.first else { return false }
            return progress.canPlay(first, in: course)
        }.map(\.id))
    }

    /// Units beyond the free boundary that have not been bought.
    ///
    /// The question is asked of `ProgressStore` rather than answered here, so the band's lock and
    /// the node's state cannot drift apart: a unit is locked only when nothing in it may be played,
    /// which is what keeps a lock glyph off a unit the learner has already walked partway into.
    private var paidLegIds: Set<String> {
        Set(course.legs.filter { progress.isPaidLocked($0, in: course) }.map(\.id))
    }

    /// The unit the path opens on: the one holding the cursor, and something sensible once there is
    /// no cursor left to hold.
    ///
    /// No cursor used to mean exactly one thing, finished, and the last leg was the right answer to
    /// it. It now means two, and for the second the last leg is Departure at the far end of a course
    /// the learner cannot reach. `walledLegId` is nil for the finished case and names the last free
    /// unit for the walled one, which is where somebody who has run out of free units actually is.
    private var focusLegId: String? {
        if let cursorStopId, let leg = course.leg(containing: cursorStopId) { return leg.id }
        return progress.walledLegId(in: course) ?? course.legs.last?.id
    }

    private var cursorStopTitle: String? {
        cursorStopId.flatMap { course.stop($0) }?.title
    }

    /// Changes exactly when a strength reading goes stale, which is when a session ends or a new
    /// item is first met. Cheap enough to evaluate per body; what it guards is not.
    private var strengthKey: String {
        "\(course.code)|\(record.lastPlayed?.timeIntervalSince1970 ?? 0)|\(record.memory.count)"
    }

    var body: some View {
        let inks = RouteInks.plan(for: course, content: content)
        let focus = focusLegId
        let openNow = currentlyOpenLegIds
        let paid = paidLegIds
        let done = Self.doneCounts(course, record: record)

        // Zero spacing on purpose: every gap between two rows is a gap in the route line, because
        // each row draws its own segment from its own rect. Breathing room is added to the leg
        // header instead, where the line is already broken.
        ScrollViewReader { proxy in
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: []) {
                // A three leg course is short enough to read by scrolling. An index over it would
                // be a contents page for a pamphlet.
                if course.legs.count > 3 {
                    RouteIndexRail(items: course.legs.map { leg in
                                       RouteIndexRail.Item(id: leg.id,
                                                           title: leg.title,
                                                           symbol: leg.symbol,
                                                           mark: marks[leg.id] ?? .blank,
                                                           done: done[leg.id] ?? 0,
                                                           total: leg.stops.count,
                                                           isFocus: leg.id == focus,
                                                           isOpen: openNow.contains(leg.id),
                                                           isPaid: paid.contains(leg.id))
                                   },
                                   inks: inks,
                                   onJump: { jump(to: $0, proxy: proxy) })
                        .padding(.bottom, CU.S.xs)
                }

                ForEach(course.legs) { leg in
                    let ink = inks[leg.id] ?? LegInk(source: palette.primary,
                                                     countryId: course.representativeCountryId ?? "")
                    let expanded = isExpanded(leg.id, focus: focus)
                    let doneCount = done[leg.id] ?? 0
                    let isPaid = paid.contains(leg.id)

                    LegStationHeader(leg: leg,
                                     ink: ink,
                                     mark: marks[leg.id] ?? .blank,
                                     tier: leg.isPrologue ? nil : legTier(leg),
                                     strength: strengths[leg.id],
                                     doneCount: doneCount,
                                     isExpanded: expanded,
                                     isPaid: isPaid,
                                     onToggle: {
                                         if isPaid {
                                             invite(leg)
                                         } else {
                                             toggle(leg.id, focus: focus, proxy: proxy)
                                         }
                                     })
                        .padding(.top, CU.S.md)
                        .padding(.bottom, CU.S.xs)
                        // The header fades up behind the line as it passes, not before it.
                        .opacity(unlockingLegId == leg.id ? Double(legDraw) : 1)
                        .id(Self.anchor(leg.id))

                    if expanded {
                        ForEach(Array(leg.stops.enumerated()), id: \.element.id) { position, stop in
                            row(stop, at: position, in: leg, ink: ink)
                                .id(stop.id)
                        }

                        milestone(leg, ink: ink)
                    } else {
                        CollapsedLegStrip(leg: leg,
                                          ink: ink,
                                          doneCount: doneCount,
                                          date: doneCount == leg.stops.count ? clearedAt(leg) : nil,
                                          nextStopTitle: leg.id == focus ? cursorStopTitle : nil,
                                          isPaid: isPaid,
                                          onOpen: {
                                              if isPaid {
                                                  invite(leg)
                                              } else {
                                                  toggle(leg.id, focus: focus, proxy: proxy)
                                              }
                                          })
                            .padding(.bottom, CU.S.xs)
                    }
                }
            }
            .onAppear { beginDrawIfOwed() }
            .task(id: course.code) {
                // Against the code rather than against the task firing, because `task` runs again
                // every time the tab comes back and a unit the learner opened by hand should still
                // be open when they return to it. A different course is a different journey, and
                // that is the only thing that clears them.
                if loadedCode != course.code {
                    overrides = [:]
                    loadedCode = course.code
                }
                glyphs = Self.marginGlyphs(course)
                marks = Self.chapterMarks(course)
                land(proxy)
            }
            .task(id: strengthKey) { strengths = Self.strengths(course, record: record) }
            .onChange(of: openNow) { old, new in
                drawNewlyOpened(from: old, to: new)
            }
            // The cursor crossing into a new unit folds the one behind it, which pulls a screenful
            // of content out from above you. Landing again is what stops that reading as a lurch.
            .onChange(of: focus) { _, _ in land(proxy) }
        }
    }

    private func legTier(_ leg: Leg) -> ExerciseTier? {
        record.legTier[leg.id].flatMap { ExerciseTier(rawValue: $0) }
    }

    private func clearedAt(_ leg: Leg) -> Date? {
        leg.stops.compactMap { record.record($0.id).lastCompleted }.max()
    }

    // MARK: Chapters

    /// The scroll id of a unit's band. Prefixed so it can never collide with a stop id, which is
    /// what `LearnHomeView` scrolls to from the outside.
    private static func anchor(_ legId: String) -> String { "band:\(legId)" }

    private func isExpanded(_ legId: String, focus: String?) -> Bool {
        overrides[legId] ?? (legId == focus)
    }

    private func toggle(_ legId: String, focus: String?, proxy: ScrollViewProxy) {
        Haptics.tap()
        // Deliberately not inside `withAnimation`. What this controls is up to 27 rows arriving in
        // or leaving a lazy stack, and animating that is the per-node entrance the design spec
        // bans, paid all at once.
        overrides[legId] = !isExpanded(legId, focus: focus)
        // Both directions land on the band. Opening puts what was just revealed on screen; closing
        // stops the scroll clamping somewhere arbitrary when the content under you disappears.
        settle(proxy, on: Self.anchor(legId), anchor: .top, after: 0.03)
    }

    /// The band and the folded strip of a paid unit lead to the offer instead of opening the unit.
    ///
    /// Routed through `onSelect`, deliberately, rather than through a second closure of its own.
    /// The screen that owns the paywall sheet is the same screen that owns the guard in `play`, so
    /// one channel means one decision: whatever that guard does with a stop it will not start is
    /// what a tap here gets, and there is no second path for the two to drift apart on.
    ///
    /// The index rail is untouched by this. Reading ahead stays allowed, and jumping to a unit is
    /// how a paid one still gets opened and looked at.
    private func invite(_ leg: Leg) {
        let target = leg.stops.first { progress.lockState($0, in: course) == .paid } ?? leg.stops.first
        guard let target else { return }
        Haptics.tap()
        onSelect(target)
    }

    private func jump(to legId: String, proxy: ScrollViewProxy) {
        Haptics.select()
        // One unit open at a time from the index, plus whichever one the cursor is in. Reading
        // through six units and leaving all six open rebuilds the 321 stop ribbon this exists to
        // break up, which is the one thing the index must not do.
        overrides = [legId: true]
        settle(proxy, on: Self.anchor(legId), anchor: .top, after: 0.03)
    }

    /// Scrolls, then scrolls again a beat later.
    ///
    /// Never animated, so the correction is invisible when the first attempt was already right. A
    /// lazy stack sizes rows it has not built from an estimate, so a hop of ten folded units lands
    /// against estimates and then drifts as the real heights arrive. The second call is measured
    /// against rows that now exist.
    private func settle(_ proxy: ScrollViewProxy,
                        on id: String,
                        anchor: UnitPoint,
                        after delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            proxy.scrollTo(id, anchor: anchor)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                proxy.scrollTo(id, anchor: anchor)
            }
        }
    }

    /// Where the learner already is, not where the course starts.
    ///
    /// The single most important thing this view does. At 321 stops, opening on stop one and asking
    /// someone to go and find their place is the whole problem with a ribbon, and it is a problem
    /// the fold only halves rather than solves.
    private func land(_ proxy: ScrollViewProxy) {
        guard let target = landingTarget else { return }
        // A frame first: the stack is lazy and a row has to exist before it can be reached. It is a
        // short hop rather than a walk past three hundred nodes, because every unit behind the
        // cursor is one line tall by the time this runs.
        settle(proxy, on: target, anchor: .center, after: 0.05)
    }

    /// The cursor node, or the band above it. A learner who has closed the unit they are on has no
    /// cursor node on screen to land on, and the band is then the honest target.
    ///
    /// `landingStop` rather than the cursor alone: with a boundary in the course, no cursor means
    /// finished OR walled, and a walled learner belongs at the edge of what is theirs rather than
    /// at stop one of a 321 stop course.
    private var landingTarget: String? {
        guard let focus = focusLegId else { return cursorStopId }
        guard let target = progress.landingStop(in: course)?.id,
              isExpanded(focus, focus: focus) else { return Self.anchor(focus) }
        return target
    }

    // MARK: Drawing the route

    /// Once per course, ever. The path inks in from the top of the open unit and the nodes fade up
    /// as the line reaches them. Afterwards the path is simply there, which is why this is recorded
    /// in the progress file rather than in view state.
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
        // More than one unit opening in a single change is a purchase, not progression: nine units
        // arrive at once and `opened.first` on a Set would ink an arbitrary one of them while the
        // other eight simply appear. That is the most important frame in the app and it must not
        // look like a glitch, so it is drawn without the single leg animation.
        guard opened.count == 1 else { return }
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
    /// course draw walks the open unit, a leg opening only touches the leg that just opened.
    ///
    /// Measured within the unit rather than across the course, because across 321 stops the ink
    /// front crossed a node every three milliseconds. That is not a line being drawn, it is a
    /// flicker, and on a fresh course the two are identical anyway: the cursor is in the first leg.
    private func drawn(_ stop: Stop, at position: Int, of count: Int) -> CGFloat {
        if unlockingLegId == stop.legId { return legDraw }
        guard routeDrawn < 1 else { return 1 }
        let reached = routeDrawn * Double(max(1, count))
        return CGFloat(min(1, max(0, reached - Double(position))))
    }

    // MARK: One stop

    private func row(_ stop: Stop, at position: Int, in leg: Leg, ink: LegInk) -> some View {
        let index = stop.index
        let isCursor = stop.id == cursorStopId
        let isDone = record.isPlayed(stop.id)
        let lock = progress.lockState(stop, in: course)
        let faded = isDone && WordScheduler.isFaded(stop, memory: memory)
        let offset = RoutePath.offset(for: index)
        let labelLeading = offset <= 0
        let ink0 = drawn(stop, at: position, of: leg.stops.count)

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
                    label(stop, isCursor: isCursor, lock: lock, ink: ink, alignment: .trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // The node slides along the weave but its column does not, so the label
                        // has to give way by the same amount or the cursor ring sits on top of it.
                        .padding(.trailing, CU.S.xs + max(0, -offset))
                } else {
                    margin(stop, ink: ink, alignment: .leading)
                }

                StopNode(stop: stop,
                         lock: lock,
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
                    label(stop, isCursor: isCursor, lock: lock, ink: ink, alignment: .leading)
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
                       lock: StopLockState,
                       ink: LegInk,
                       alignment: HorizontalAlignment) -> some View {
        // Three greys for three states. A stop you have reached is full contrast, one that is in
        // the full course is readable, and one you have not walked to yet is faint. The paid stop
        // sits between them on purpose: it is content you can see the shape of, not content that
        // has been taken away.
        let titleInk: Color = {
            switch lock {
            case .open:       return CU.C.text
            case .paid:       return CU.C.textSoft
            case .notReached: return CU.C.textFaint
            }
        }()

        return VStack(alignment: alignment, spacing: 3) {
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
                .foregroundStyle(titleInk)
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
            let ink0 = drawn(last, at: leg.stops.count - 1, of: leg.stops.count)
            LegMilestone(leg: leg,
                         ink: ink,
                         isEarned: earned,
                         tier: leg.isPrologue ? nil : legTier(leg),
                         date: earned ? clearedAt(leg) : nil,
                         entryOffset: RoutePath.offset(for: last.index),
                         drawn: ink0)
                .opacity(ink0 < 0.5 ? Double(ink0 * 2) : 1)
        }
    }

    // MARK: What a leg is, derived once

    /// Done counts for every leg in one pass, because the band, the folded strip and the index all
    /// want them and 321 lookups is not a thing to do three times over.
    private static func doneCounts(_ course: Course, record: CourseProgress) -> [String: Int] {
        var out: [String: Int] = [:]
        out.reserveCapacity(course.legs.count)
        for leg in course.legs {
            out[leg.id] = leg.stops.reduce(into: 0) { $0 += record.isPlayed($1.id) ? 1 : 0 }
        }
        return out
    }

    private static func strengths(_ course: Course, record: CourseProgress) -> [String: Double] {
        var out: [String: Double] = [:]
        for leg in course.legs {
            if let value = WordScheduler.legStrength(leg, memory: record.memory) {
                out[leg.id] = value
            }
        }
        return out
    }

    /// Which number each unit is.
    ///
    /// It used to carry the CEFR level too, read back off the authored ids. CEFR is real and the
    /// engine needs it: placement has to have something to place against and ordering has to mean
    /// something. But it is scaffolding for the builder, not information for a traveller. "A1" on
    /// every chip told a learner nothing that the unit's own goal line underneath it does not tell
    /// them better, in words they already know.
    private static func chapterMarks(_ course: Course) -> [String: ChapterMark] {
        var out: [String: ChapterMark] = [:]
        var unit = 0
        for leg in course.legs {
            let numbered = !leg.isPrologue && !isFinale(leg)
            if numbered { unit += 1 }
            out[leg.id] = ChapterMark(ordinal: numbered ? unit : nil)
        }
        return out
    }

    /// Departure: one stop, and that stop is the departure. Recognised from the leg's content
    /// rather than from its id, because the id is minted by `GameCourseBuilder` and belongs to it.
    /// The prologue and Departure are the covers of the journey rather than chapters of it, so
    /// neither takes a unit number.
    private static func isFinale(_ leg: Leg) -> Bool {
        leg.stops.count == 1 && leg.stops.first?.kind == .departure
    }

}

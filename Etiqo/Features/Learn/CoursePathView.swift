import SwiftUI

// MARK: - The route
//
// A path you can see beats a list. Stops weave across the centre line, legs open with a station
// band, and locked stops are simply quiet: no padlocks shouting about what you have not done.
//
// There is deliberately no per-node entrance animation on scroll. A fifty node course is exactly
// the case the design spec bans that for, and it is exactly why the one draw this file does have
// happens once per course ever and is recorded in `CourseProgress.routeDrawnAt`.

struct CoursePathView: View {
    let course: Course
    let palette: CountryPalette
    let cursorStopId: String?
    let onSelect: (Stop) -> Void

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
        // Zero spacing on purpose: every gap between two rows is a gap in the route line, because
        // each row draws its own segment from its own rect. Breathing room is added to the leg
        // header instead, where the line is already broken.
        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: []) {
            ForEach(course.legs) { leg in
                LegStationHeader(leg: leg,
                                 palette: palette,
                                 tier: leg.isPrologue ? nil : legTier(leg),
                                 strength: WordScheduler.legStrength(leg, memory: memory),
                                 doneCount: leg.stops.filter { record.isPlayed($0.id) }.count)
                    .padding(.top, CU.S.md)
                    .padding(.bottom, CU.S.xs)
                    // The header fades up behind the line as it passes, not before it.
                    .opacity(unlockingLegId == leg.id ? Double(legDraw) : 1)

                ForEach(leg.stops) { stop in
                    row(stop)
                        .id(stop.id)
                }
            }
        }
        .onAppear { beginDrawIfOwed() }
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

    private func row(_ stop: Stop) -> some View {
        let index = stop.index
        let isCursor = stop.id == cursorStopId
        let isDone = record.isPlayed(stop.id)
        let unlocked = progress.isUnlocked(stop, in: course)
        let faded = isDone && WordScheduler.isFaded(stop, memory: memory)
        let offset = RoutePath.offset(for: index)
        let labelLeading = offset <= 0

        let ink = drawn(stop)

        return ZStack {
            RouteSegment(previousOffset: index == 0 ? nil : RoutePath.offset(for: index - 1),
                         offset: offset,
                         nextOffset: index >= course.stopCount - 1 ? nil : RoutePath.offset(for: index + 1))
                .trim(from: 0, to: max(0.0001, ink))
                .stroke(isDone ? palette.primary.opacity(0.45) : CU.C.surface3,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round))

            HStack(spacing: 0) {
                if labelLeading {
                    label(stop, isCursor: isCursor, unlocked: unlocked, alignment: .trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // The node slides along the weave but its column does not, so the label
                        // has to give way by the same amount or the cursor ring sits on top of it.
                        .padding(.trailing, CU.S.xs + max(0, -offset))
                } else {
                    Color.clear.frame(maxWidth: .infinity)
                }

                StopNode(stop: stop,
                         isUnlocked: unlocked,
                         isDone: isDone,
                         isCursor: isCursor,
                         isFaded: faded,
                         palette: palette,
                         action: { onSelect(stop) })
                    .frame(width: 92)
                    .offset(x: offset)

                if labelLeading {
                    Color.clear.frame(maxWidth: .infinity)
                } else {
                    label(stop, isCursor: isCursor, unlocked: unlocked, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, CU.S.xs + max(0, offset))
                }
            }
        }
        // Opacity only as the line passes. Per node entrance on scroll stays banned, which is
        // exactly why the route draw is once per course and not on every appear.
        .opacity(ink < 0.5 ? Double(ink * 2) : 1)
        .frame(height: isCursor ? 122 : 104)
        .frame(maxWidth: .infinity)
    }

    private func label(_ stop: Stop, isCursor: Bool, unlocked: Bool, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 3) {
            if isCursor {
                Text("START")
                    .font(.cuMicro)
                    .foregroundStyle(palette.onPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(palette.primary))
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
}

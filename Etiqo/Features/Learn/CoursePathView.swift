import SwiftUI

// MARK: - The route
//
// A path you can see beats a list. Stops weave across the centre line, legs open with a station
// band, and locked stops are simply quiet: no padlocks shouting about what you have not done.
//
// There is deliberately no per-node entrance animation. A fifty node course is exactly the case
// the design spec bans that for.

struct CoursePathView: View {
    let course: Course
    let palette: CountryPalette
    let cursorStopId: String?
    let onSelect: (Stop) -> Void

    @Environment(ProgressStore.self) private var progress

    private var record: CourseProgress { progress.courseProgress(course.code) }
    private var memory: [String: ItemMemory] { record.memory }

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

                ForEach(leg.stops) { stop in
                    row(stop)
                        .id(stop.id)
                }
            }
        }
    }

    private func legTier(_ leg: Leg) -> ExerciseTier? {
        record.legTier[leg.id].flatMap { ExerciseTier(rawValue: $0) }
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

        return ZStack {
            RouteSegment(previousOffset: index == 0 ? nil : RoutePath.offset(for: index - 1),
                         offset: offset,
                         nextOffset: index >= course.stopCount - 1 ? nil : RoutePath.offset(for: index + 1))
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

import SwiftUI

/// Identifiable wrapper so a language code can drive a sheet.
private struct CodeBox: Identifiable, Hashable { let id: String }

// MARK: - The Learn tab
//
// The screen people open daily: which language, how far along, what has faded, and the one thing
// to do next. Everything else on it is subordinate to the path.

struct LearnHomeView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    @State private var courses = LearnCourses()
    @State private var showingPicker = false
    @State private var placing: CodeBox?
    @State private var playing: SessionRequest?
    @State private var showingCustoms = false
    @State private var warmUp: WordScheduler.WarmUpPlan?
    @State private var decayLine: String?
    @State private var fadedCount = 0

    private var activeCode: String? {
        progress.activeCourseCode ?? progress.startedCourseCodes.first
    }
    private var course: Course? { activeCode.flatMap { courses.course($0, content) } }
    private var palette: CountryPalette {
        course.map { LanguageCatalog.palette(for: $0, content: content) } ?? .neutral
    }
    private var record: CourseProgress? { course.map { progress.courseProgress($0.code) } }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: CU.S.md) {
                    if let course {
                        // Shown from the first course onwards, not the second: the plus lives in
                        // this row, so hiding it left anyone with one course no way back to the
                        // picker at all.
                        switcher
                        courseHeader(course)
                        if let warmUp { warmUpCard(warmUp) }
                        if let decayLine { refreshCard(course, line: decayLine) }
                        CoursePathView(course: course,
                                       palette: palette,
                                       cursorStopId: progress.cursorStop(in: course)?.id,
                                       onSelect: { play($0, in: course) })
                            .padding(.top, CU.S.xs)
                    } else {
                        emptyState
                    }
                    Color.clear.frame(height: CU.S.xl)
                }
                .cuGutter()
                .padding(.top, CU.S.xs)
            }
            .background(CU.C.surface0)
            .onAppear {
                refreshDerived()
                scrollToCursor(proxy, animated: false)
            }
            .onChange(of: playing?.id) { _, new in
                guard new == nil else { return }
                refreshDerived()
                scrollToCursor(proxy, animated: true)
            }
        }
        .navigationTitle("Learn")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                StreakPill(days: progress.data.currentStreak, frozen: progress.data.streakFreezes)
            }
        }
        .sheet(isPresented: $showingPicker) {
            CoursePickerView(started: Set(progress.startedCourseCodes)) { code in
                showingPicker = false
                pick(code)
            }
        }
        .sheet(item: $placing) { box in
            if let course = courses.course(box.id, content) {
                PlacementView(course: course,
                              palette: LanguageCatalog.palette(for: course, content: content)) { depth in
                    placing = nil
                    begin(depth, in: course)
                }
            }
        }
        .sheet(isPresented: $showingCustoms) {
            if let course { CustomsDeckView(course: course, palette: palette) }
        }
        .fullScreenCover(item: $playing) { request in
            if let course = courses.course(request.courseCode, content) {
                StopPlayerView(request: request,
                               course: course,
                               palette: LanguageCatalog.palette(for: course, content: content))
                    .environment(courses)
            }
        }
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            VStack(alignment: .leading, spacing: CU.S.sm) {
                Image(systemName: "character.bubble.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(CU.C.brand)
                Text("Fifty words, cold")
                    .font(.cuTitle)
                    .foregroundStyle(CU.C.text)
                // Counted from the catalog rather than written down. It read 119 until English was
                // dropped for being entirely circular, and a hardcoded number goes stale silently
                // every time the catalog gains or loses a language.
                Text("Not fluency. The greetings, numbers, directions and please-and-thank-you you will actually use, in any of \(LanguageCatalog.summaries(content).count) languages, learned in stops of three minutes.")
                    .font(.cuCallout)
                    .foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
                PrimaryButton(title: "Choose a language", symbol: "globe") { showingPicker = true }
                    .padding(.top, CU.S.xs)
            }
            .padding(CU.S.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cuCard(radius: CU.R.lg)

            SectionHeader(title: "Opens the most borders",
                          subtitle: "The honest number, counted from the library")
            ForEach(quickPicks) { summary in
                CourseRow(summary: summary, started: false, progress: nil) { pick(summary.code) }
            }
        }
    }

    private var quickPicks: [CourseSummary] {
        LanguageCatalog.mostUseful(LanguageCatalog.summaries(content), limit: 5)
    }

    // MARK: Header

    private var switcher: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(progress.startedCourseCodes, id: \.self) { code in
                    let summary = courses.course(code, content)
                    CourseFlagChip(countryId: summary?.representativeCountryId,
                                   name: summary?.language ?? code,
                                   selected: code == activeCode,
                                   accent: palette.primary) {
                        progress.setActiveCourse(code)
                    }
                }
                Button {
                    Haptics.tap()
                    showingPicker = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(CU.C.textSoft)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(CU.C.surface1))
                        .overlay(Circle().strokeBorder(CU.C.hairline, lineWidth: 1))
                }
                .accessibilityLabel("Add another language")
            }
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
    }

    private func courseHeader(_ course: Course) -> some View {
        let record = progress.courseProgress(course.code)
        let played = course.stops.filter { record.isPlayed($0.id) }.count
        let strength = WordScheduler.courseStrength(course, memory: record.memory)
        let cards = record.customsCardIds.count

        return VStack(alignment: .leading, spacing: CU.S.sm) {
            HStack(spacing: CU.S.sm) {
                if let id = course.representativeCountryId {
                    FlagView(id: id, width: 46, shadow: true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(course.language)
                        .font(.cuHeading)
                        .foregroundStyle(palette.onPrimary)
                        .lineLimit(1)
                    Text(course.headline)
                        .font(.cuCaption)
                        .foregroundStyle(palette.onPrimary.opacity(0.85))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                if record.departureAt != nil {
                    Image(systemName: record.fluentAt != nil ? "seal.fill" : "checkmark.seal.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(record.fluentAt != nil ? CU.C.gold : palette.onPrimary)
                        .accessibilityLabel("Course finished")
                }
            }

            HStack(spacing: CU.S.sm) {
                stat("\(played)/\(course.stopCount)", "stops")
                if let strength {
                    stat("\(Int((strength * 100).rounded()))%", "holding")
                }
                if cards > 0 {
                    Button {
                        Haptics.tap()
                        showingCustoms = true
                    } label: {
                        stat("\(cards)", "customs")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(cards) customs cards. Opens the deck")
                }
            }
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).fill(palette.heroRich))
    }

    /// A small card rather than a wash of `onPrimary`. The tiles sit at the far end of `heroRich`,
    /// which resolves to the flag's `secondary`: that is a pale yellow in a dozen of the 200
    /// palettes, and white on it measures 1.2:1. A surface fill and the app's own text tokens are
    /// legible on every one of them.
    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.cuStat(17)).foregroundStyle(CU.C.text)
            Text(label.uppercased()).font(.cuMicro).foregroundStyle(CU.C.textSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7)
        .padding(.horizontal, CU.S.xs)
        .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
            .fill(CU.C.surface1.opacity(0.92)))
        .accessibilityElement(children: .combine)
    }

    // MARK: Daily hooks

    private func warmUpCard(_ plan: WordScheduler.WarmUpPlan) -> some View {
        Button {
            Haptics.tap()
            startWarmUp(plan)
        } label: {
            HStack(spacing: CU.S.sm) {
                Image(systemName: "sunrise.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(CU.C.coral)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(CU.C.coralTint))
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.headline).font(.cuSubhead).foregroundStyle(CU.C.text)
                    Text(plan.subhead)
                        .font(.cuCaption)
                        .foregroundStyle(CU.C.textSoft)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(CU.C.textFaint)
            }
            .padding(CU.S.sm)
            .frame(maxWidth: .infinity)
            .cuCard(radius: CU.R.md)
        }
        .cuPressable()
        .accessibilityLabel("\(plan.headline). \(plan.subhead)")
    }

    private func refreshCard(_ course: Course, line: String) -> some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(CU.C.warning)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: CU.S.xs) {
                Text(fadedCount >= 3 ? "A few stops have faded" : "Worth a look")
                    .font(.cuLabel)
                    .foregroundStyle(CU.C.text)
                Text(line)
                    .font(.cuCaption)
                    .foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Haptics.tap()
                    startRefresh(course)
                } label: {
                    Chip(text: "REFRESH", symbol: "arrow.clockwise",
                         tint: CU.C.warning, background: CU.C.warningTint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Refresh the faded words")
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(CU.C.surface1))
        .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
            .strokeBorder(CU.C.hairline, lineWidth: 1))
    }

    // MARK: Actions

    private func pick(_ code: String) {
        let isNew = !progress.hasCourse(code)
        progress.startCourse(code)
        courses.forget(code)
        refreshDerived()
        if isNew || !progress.courseProgress(code).placementDone {
            placing = CodeBox(id: code)
        }
    }

    private func begin(_ depth: CourseBuilder.PlacementDepth, in course: Course) {
        guard depth != .none else {
            progress.markPlacementSkipped(course.code)
            return
        }
        let exercises = CourseBuilder.placement(for: course, depth: depth)
        guard !exercises.isEmpty else {
            progress.markPlacementSkipped(course.code)
            return
        }
        playing = SessionRequest(id: "\(course.code)|placement|\(depth.rawValue)|\(UUID().uuidString)",
                                 courseCode: course.code,
                                 mode: .placement,
                                 exercises: exercises)
    }

    private func play(_ stop: Stop, in course: Course) {
        playing = SessionRequest.stop(stop, in: course, tier: progress.nextTier(for: stop, in: course))
    }

    private func startWarmUp(_ plan: WordScheduler.WarmUpPlan) {
        switch plan.source {
        case .due:
            playing = SessionRequest(id: "warmup|\(plan.courseCode)|\(DayIndex.today())",
                                     courseCode: plan.courseCode,
                                     mode: .warmUp,
                                     exercises: plan.exercises)
        case .replayStop(let stopId, let tier):
            playing = SessionRequest(id: "warmup|\(plan.courseCode)|\(stopId)",
                                     courseCode: plan.courseCode,
                                     mode: .warmUp,
                                     stopId: stopId,
                                     tier: tier)
        }
    }

    private func startRefresh(_ course: Course) {
        let exercises = WordScheduler.refresh(course: course,
                                              memory: progress.courseProgress(course.code).memory)
        guard !exercises.isEmpty else { return }
        playing = SessionRequest(id: "refresh|\(course.code)|\(DayIndex.today())",
                                 courseCode: course.code,
                                 mode: .refresh,
                                 exercises: exercises)
    }

    // MARK: Derived state
    //
    // The warm-up plan builds real exercises, so it is computed on appear and after a session
    // rather than in the view body.

    private func refreshDerived() {
        let built = progress.startedCourseCodes.compactMap { courses.course($0, content) }
        // Before anything reads a stop record. The alphabet moved to the front of every course,
        // which moved the ids of its stops, and this is where a save written by the old route is
        // carried across.
        progress.migrateRoutes(built)
        warmUp = progress.warmUpAvailable
            ? WordScheduler.warmUp(courses: built, progress: progress.language)
            : nil
        if let course {
            let memory = progress.courseProgress(course.code).memory
            fadedCount = WordScheduler.fadedStopIds(in: course, memory: memory).count
            decayLine = WordScheduler.decayLine(course: course, memory: memory)
        } else {
            fadedCount = 0
            decayLine = nil
        }
    }

    private func scrollToCursor(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let course, let cursor = progress.cursorStop(in: course) else { return }
        // A frame's delay: the path is lazy, so the node has to exist before it can be reached.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if animated {
                withAnimation(CU.A.smooth) { proxy.scrollTo(cursor.id, anchor: .center) }
            } else {
                proxy.scrollTo(cursor.id, anchor: .center)
            }
        }
    }
}

// MARK: - Customs deck

struct CustomsDeckView: View {
    let course: Course
    let palette: CountryPalette

    @Environment(ProgressStore.self) private var progress
    @Environment(\.dismiss) private var dismiss

    private var cards: [CustomsCard] { progress.customsCards(for: course) }

    var body: some View {
        NavigationStack {
            ScrollView {
                if cards.isEmpty {
                    EmptyStateView(symbol: "rectangle.stack",
                                   title: "No cards yet",
                                   message: "Read the room stops hand you one card each. They collect here.")
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: CU.S.xs)],
                              spacing: CU.S.xs) {
                        ForEach(cards) { card in
                            CustomsCardTile(card: card, width: 165)
                        }
                    }
                    .cuGutter()
                    .padding(.top, CU.S.sm)
                }
            }
            .background(CU.C.surface0)
            .navigationTitle("Customs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.font(.cuLabel)
                }
            }
        }
    }
}

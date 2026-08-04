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
    /// The first-open moment, which is a different question from placement and has to be able to
    /// be on screen while placement is not.
    @State private var starting: CourseSummary?
    /// The language whose arrival is playing, kept because the question that follows it is asked
    /// once the cover has gone and `starting` is already back to nil by then.
    @State private var arrivedCode: String?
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
            CoursePickerView(started: Set(progress.startedCourseCodes)) { summary in
                showingPicker = false
                pick(summary)
            }
        }
        // Full screen, and before `placing`: this is the arrival, and the where-to-start question
        // is what follows it. It is driven by `starting` rather than by the picker so that the two
        // ways into a language, the picker and the empty state's quick picks, get the same moment.
        //
        // The next sheet is opened from `onDismiss` rather than from `onFinish`. Asking for a sheet
        // in the same turn that a cover is being taken down is how one of the two ends up never
        // appearing, and the one that would go missing here is the placement question.
        .fullScreenCover(item: $starting, onDismiss: {
            guard let code = arrivedCode else { return }
            arrivedCode = nil
            beginPicked(code)
        }) { summary in
            StartLanguageView(course: summary, palette: paletteFor(summary)) { starting = nil }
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
        // Built once here and handed down. Every number on this card is read off it, and the rows
        // under it are the same list, so counting twice would only be two chances to disagree.
        let catalogue = LanguageCatalog.summaries(content)

        return VStack(alignment: .leading, spacing: CU.S.md) {
            VStack(alignment: .leading, spacing: CU.S.sm) {
                Image(systemName: "character.bubble.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(CU.C.brand)
                Text("Start cold")
                    .font(.cuTitle)
                    .foregroundStyle(CU.C.text)
                // Two offers, two paragraphs, both counted rather than written down. The old copy
                // said "any of 119 languages" and had already gone quietly wrong once, when English
                // was dropped for being entirely circular. It then went wrong a second way: it
                // described the fifty word course as though it were the only kind there is.
                if let authored = authoredLine(catalogue) {
                    Text(authored)
                        .font(.cuCallout)
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(essentialsLine(catalogue))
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
            ForEach(LanguageCatalog.mostUseful(catalogue, limit: 5)) { summary in
                CourseRow(summary: summary, started: false, progress: nil) { pick(summary) }
            }
        }
    }

    /// What the authored courses are, in their own words and their own numbers.
    ///
    /// Nil when nothing has been authored yet, so the card silently loses a paragraph rather than
    /// claiming "0 of 118". Everything printed comes from `courses-manifest.json`, which is the
    /// same file the picker reads, so this line cannot drift from the rows below it.
    private func authoredLine(_ catalogue: [CourseSummary]) -> String? {
        let authored = catalogue.filter(\.hasAuthoredCourse)
        guard !authored.isEmpty else { return nil }

        let alone = authored.count == 1
        let opening = "\(authored.count) of the \(catalogue.count) languages here "
            + (alone ? "has a course of its own" : "have a course of their own")

        // Deepest by vocabulary, with sentences breaking a tie. Naming the strongest course by
        // name is the only honest way to say how deep this can go: an average across two courses
        // would describe neither of them.
        let entries = authored.compactMap { content.courseManifest?.entry($0.code) }
        guard let deepest = entries.max(by: {
            ($0.vocabCount, $0.sentenceCount) < ($1.vocabCount, $1.sentenceCount)
        }), deepest.unitCount > 0, deepest.vocabCount > 0,
            deepest.grammarCount > 0, deepest.sentenceCount > 0 else {
            return opening + "."
        }

        return opening + ". \(deepest.language) is the deepest: "
            + "\(count(deepest.unitCount, "unit")) and \(count(deepest.sentenceCount, "sentence")) "
            + "built from \(count(deepest.vocabCount, "word")) and "
            + "\(count(deepest.grammarCount, "grammar point")), "
            + "none of it tested before it has been taught."
    }

    /// The other kind of course, said without apology. Most languages are here, and for someone
    /// flying on Tuesday this is the right offer rather than a shortfall.
    private func essentialsLine(_ catalogue: [CourseSummary]) -> String {
        let pace = "Every stop is about three minutes."
        let rest = catalogue.filter { !$0.hasAuthoredCourse }
        guard !rest.isEmpty else { return pace }

        let lead = rest.count == catalogue.count
            ? "All \(catalogue.count) languages here give you"
            : "The other \(rest.count) give you"
        // The phrasebook is the same length in every language today, so the number is real. If it
        // ever stops being the same length the sentence drops the number rather than picking one
        // language's count and printing it over the others.
        let sizes = Set(rest.compactMap { content.lexicon($0.code)?.words.count })
        let offer: String
        if sizes.count == 1, let words = sizes.first, words > 0 {
            offer = "the traveller's \(words) words"
        } else {
            offer = "the traveller's essentials"
        }

        return "\(lead) \(offer): the greetings, numbers, directions and please-and-thank-you you "
            + "will actually use. Not a course, and still the thing you want in your pocket when "
            + "you land. \(pace)"
    }

    private func count(_ n: Int, _ noun: String) -> String { "\(n) \(noun)\(n == 1 ? "" : "s")" }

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

    /// First open is asked before `startCourse`, because `startCourse` is the call that writes the
    /// `CourseProgress` this test reads. One line later the answer is no, and it stays no forever,
    /// which is exactly the "never again for that language" the moment needs.
    ///
    /// On a first open the course is NOT started here, and the order matters more than it looks.
    /// `startCourse` gives `activeCode` a value, which swaps this view's whole body from the empty
    /// state to the course path. Doing that in the same turn as `starting = summary` cancelled the
    /// cover SwiftUI had just been asked to present: it appeared and was torn down inside one
    /// frame, `onDismiss` fired anyway, and the arrival looked like it had never been built. The
    /// body has to stay still until the moment has played, so starting the course moves to
    /// `beginPicked`, which the cover's `onDismiss` calls.
    private func pick(_ summary: CourseSummary) {
        guard progress.hasCourse(summary.code) else {
            arrivedCode = summary.code
            starting = summary
            return
        }
        beginPicked(summary.code)
    }

    private func beginPicked(_ code: String) {
        progress.startCourse(code)
        courses.forget(code)
        refreshDerived()
        askWhereToStart(code)
    }

    private func askWhereToStart(_ code: String) {
        guard !progress.courseProgress(code).placementDone else { return }
        placing = CodeBox(id: code)
    }

    /// The accent for a language we have a row for but have not built a `Course` from yet. Same
    /// source as `LanguageCatalog.palette`, the representative country's flag, reached from the
    /// summary so that the start moment does not have to wait on a course being built.
    private func paletteFor(_ summary: CourseSummary) -> CountryPalette {
        summary.representativeCountryId.flatMap { content.country($0)?.palette } ?? .neutral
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

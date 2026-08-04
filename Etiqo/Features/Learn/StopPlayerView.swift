import SwiftUI

// MARK: - What to play

struct SessionRequest: Identifiable, Hashable {
    enum Mode: String, Hashable { case stop, warmUp, refresh, placement }

    let id: String
    let courseCode: String
    let mode: Mode
    var stopId: String? = nil
    var tier: ExerciseTier = .learned
    /// Pre-built queue. Stops build their own from the factory; everything else arrives ready.
    var exercises: [Exercise] = []

    static func stop(_ stop: Stop, in course: Course, tier: ExerciseTier) -> SessionRequest {
        SessionRequest(id: "\(course.code)|\(stop.id)|\(tier.rawValue)",
                       courseCode: course.code, mode: .stop, stopId: stop.id, tier: tier)
    }
}

// MARK: - The player
//
// Full screen, one exercise at a time. A session cannot be failed: there are no hearts and no
// clock, a wrong answer makes the stop longer rather than lost, and the queue is capped so a
// stop that will not end cannot happen.

struct StopPlayerView: View {
    let request: SessionRequest
    let course: Course
    let palette: CountryPalette

    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(LearnCourses.self) private var courses
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var engine: SessionEngine?
    @State private var active: SessionRequest?
    @State private var summary: SummaryPayload?
    @State private var askingToLeave = false
    @State private var showingPaywall = false

    // Per-exercise state, reset whenever the current exercise changes.
    @State private var selected: Int?
    @State private var revealed = false
    @State private var placed: [String] = []
    @State private var answerText = ""
    @State private var correctIds: Set<String> = []
    @State private var lastMiles = 0

    /// Streak marks. Three in a row presses a stamp into the step bar, five takes one gold pass.
    /// Nothing at four, six or seven: the moments are rare so that they mean something.
    @State private var streakStamp: Int?
    @State private var sheening = false

    /// The height of the scrolling region itself, measured. The exercise is centred in exactly
    /// this, so a four option question is composed rather than stacked against the top with the
    /// feedback bar a screen away. Deriving it from the footer's height instead double counted
    /// the footer and left the middle of an iPhone 17 Pro empty.
    @State private var stageHeight: CGFloat = 0

    private var speechCode: String? {
        Speech.code(slug: course.code, country: course.representativeCountryId)
    }

    var body: some View {
        ZStack {
            CU.C.surface0.ignoresSafeArea()
            LinearGradient(colors: [palette.primary.opacity(0.16), .clear],
                           startPoint: .top, endPoint: .center)
                .ignoresSafeArea()

            if let summary {
                StopSummaryView(payload: summary,
                                course: course,
                                palette: palette,
                                onContinue: summary.nextStop == nil ? nil : { startNextStop() },
                                onReplay: summary.replayStop == nil ? nil : { replayStop() },
                                onUnlock: summary.walled ? { showingPaywall = true } : nil,
                                onDone: { dismiss() })
                .transition(.opacity)
            } else if let engine, let exercise = engine.current {
                player(engine, exercise)
                    .transition(.opacity)
            } else {
                ProgressView().tint(palette.primary)
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .animation(CU.A.smooth, value: summary?.id)
        .task { if engine == nil { start(request) } }
        .confirmationDialog("Leave this stop?", isPresented: $askingToLeave, titleVisibility: .visible) {
            Button("Leave", role: .destructive) { dismiss() }
            Button("Keep going", role: .cancel) { }
        } message: {
            Text("Your answers here are not saved until the stop is finished.")
        }
        .sheet(isPresented: $showingPaywall) { PaywallView() }
    }

    // MARK: Session lifecycle

    private func start(_ request: SessionRequest) {
        active = request
        engine = makeEngine(request)
        resetExerciseState()
        correctIds = []
        if engine == nil { dismiss() }
    }

    private func makeEngine(_ request: SessionRequest) -> SessionEngine? {
        let memory = progress.courseProgress(course.code).memory
        let countries = courses.countries(course, content)
        let tips = courses.foreignTips(course, content)

        if request.mode == .stop {
            guard let id = request.stopId, let stop = course.stop(id) else { return nil }
            return SessionEngine(course: course, stop: stop, tier: request.tier,
                                 memory: memory, countries: countries, foreignTips: tips)
        }

        var exercises = request.exercises
        if exercises.isEmpty, let id = request.stopId, let stop = course.stop(id) {
            exercises = ExerciseFactory.exercises(for: stop, in: course, tier: request.tier,
                                                  memory: memory, countries: countries,
                                                  foreignTips: tips)
        }
        guard !exercises.isEmpty else { return nil }
        let kind: SessionKind = request.mode == .warmUp ? .warmUp
            : request.mode == .refresh ? .refresh : .placement
        return SessionEngine(course: course, stop: nil, tier: request.tier, kind: kind,
                             exercises: exercises, memory: memory)
    }

    private func resetExerciseState() {
        selected = nil
        revealed = false
        placed = []
        answerText = ""
        lastMiles = 0
    }

    // MARK: Chrome

    private func player(_ engine: SessionEngine, _ exercise: Exercise) -> some View {
        // Header, stage, footer, all laid out by the same stack. The stage measures itself and
        // hands that height back to its own content, so the exercise is centred in the room it
        // actually has however tall the footer grows. Anything taller than the stage scrolls.
        VStack(spacing: 0) {
            header(engine, exercise)

            ScrollView {
                exerciseBody(engine, exercise)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cuGutter()
                    .padding(.vertical, CU.S.md)
                    .frame(minHeight: stageHeight, alignment: .center)
                    // The page turn. Identity per exercise, so the card that is leaving and the
                    // card arriving are two views rather than one view changing its mind.
                    .id(exercise.id)
                    .transition(.cuPage(reduceMotion: reduceMotion))
            }
            .scrollDismissesKeyboard(.interactively)
            .frame(maxHeight: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { stageHeight = $0 }
            .cuAnimation(CU.A.smooth, value: stageHeight)

            footer(engine, exercise)
        }
    }

    private func header(_ engine: SessionEngine, _ exercise: Exercise) -> some View {
        VStack(spacing: CU.S.sm) {
            HStack(spacing: CU.S.sm) {
                Button {
                    Haptics.tap()
                    if engine.gradedDone > 0 { askingToLeave = true } else { dismiss() }
                } label: {
                    // 34pt disc, 44pt target: this is the only way out of a full screen session
                    // and it sits in the corner where a one-handed reach is already awkward.
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(CU.C.text)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(CU.C.surface2))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                // Reclaims the 5pt the larger target added, so the disc still lines up with the
                // gutter and the step bar under it.
                .padding(.horizontal, -5)
                .accessibilityLabel("Close")

                VStack(alignment: .leading, spacing: 1) {
                    Text(title(for: engine))
                        .font(.cuSubhead)
                        .foregroundStyle(CU.C.text)
                        .lineLimit(1)
                    Text(exercise.kind.label)
                        .font(.cuMicro)
                        .foregroundStyle(CU.C.textFaint)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)

                if engine.tier != .learned {
                    Chip(text: engine.tier.title.uppercased(),
                         tint: engine.tier == .fluent ? CU.C.gold : palette.primary,
                         background: (engine.tier == .fluent ? CU.C.gold : palette.primary).opacity(0.14))
                }
                // The combo chip fades when broken. Nothing shatters.
                if engine.combo >= 3 {
                    Chip(text: "×\(String(format: "%.2g", engine.comboMultiplier))", symbol: "flame.fill",
                         tint: CU.C.coral, background: CU.C.coralTint)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            StepBar(total: max(1, engine.gradedTotal), current: engine.gradedDone - 1, tint: palette.primary)
                .cuSheen(sheening)
                .overlay(alignment: .trailing) {
                    if let streakStamp {
                        StreakStamp(count: streakStamp)
                            .cuPress(true, angle: -4, from: 0.7, lift: 4)
                            .offset(y: -13)
                            .transition(.opacity)
                    }
                }
        }
        .cuGutter()
        .padding(.top, CU.S.xs)
        .padding(.bottom, CU.S.sm)
        .cuAnimation(CU.A.snappy, value: engine.combo)
    }

    private func title(for engine: SessionEngine) -> String {
        switch engine.kind {
        case .stop:      return engine.stop?.title ?? course.language
        case .warmUp:    return "Warm-up"
        case .refresh:   return "Refresh"
        case .placement: return "Where to start"
        }
    }

    // MARK: Exercise routing

    @ViewBuilder
    private func exerciseBody(_ engine: SessionEngine, _ exercise: Exercise) -> some View {
        switch exercise.content {
        case .present(let card):
            // Sized to its content and centred by the container. Stretching it to fill turned a
            // two line Latin letter card into a mostly empty sheet of white.
            if exercise.kind == .grammarNote {
                GrammarNoteCardView(card: card,
                                    sentence: exercise.sentence,
                                    palette: palette,
                                    speechCode: speechCode,
                                    pack: course.pack)
            } else {
                PresentCardView(card: card, palette: palette, speechCode: speechCode)
            }

        case .scriptRow(let card):
            ScriptRowCardView(card: card, palette: palette, speechCode: speechCode)

        case .choice(let choice):
            choiceBody(engine, exercise, choice)

        case .tiles(let tile):
            // Keyed on the kind rather than on `.word` mode: the phrase builder shares the mode
            // but not the copy, and only these two are allowed to say "here it is the way it is
            // written" instead of "actually".
            if exercise.kind == .sentenceBuild || exercise.kind == .patternSwap {
                SentenceBuildView(exercise: exercise,
                                  tile: tile,
                                  palette: palette,
                                  placed: $placed,
                                  revealed: revealed,
                                  wasCorrect: engine.lastFeedback?.isCorrect == true,
                                  speechCode: speechCode)
            } else {
                TileAssemblyView(tile: tile,
                                 palette: palette,
                                 placed: $placed,
                                 revealed: revealed,
                                 wasWrong: revealed && engine.lastFeedback?.isCorrect == false)
            }

        case .match(let match):
            MatchGridView(match: match,
                          palette: palette,
                          hideTimer: progress.language.hideTimers,
                          onFinish: { keys, misTaps, seconds in
                              guard !revealed else { return }
                              let feedback = engine.finishMatch(cleanKeys: keys, misTaps: misTaps, seconds: seconds)
                              lastMiles = feedback.miles
                              if misTaps == 0 { correctIds.insert(exercise.id) }
                              revealed = true
                          })

        case .typed(let typed):
            TypedRecallView(typed: typed,
                            palette: palette,
                            text: $answerText,
                            revealed: revealed,
                            wasCorrect: engine.lastFeedback?.isCorrect == true,
                            hintUsed: engine.hintUsed,
                            onHint: { engine.useHint() },
                            onSubmit: { submitTyped(engine) })
        }
    }

    /// Four options, with whatever the kind wants above them. Every branch here ends in the same
    /// `ChoiceOptionsGrid`, so the ink, the correction mark and the reveal are identical.
    @ViewBuilder
    private func choiceBody(_ engine: SessionEngine, _ exercise: Exercise, _ choice: ChoiceExercise) -> some View {
        if let scene = exercise.scene {
            // Register choice shares the scene card with Read the room on purpose: the game has
            // one idiom for "you are standing somewhere, what do you say", not two.
            SituationExerciseView(exercise: exercise,
                                  scene: scene,
                                  choice: choice,
                                  palette: palette,
                                  briefed: briefed(scene.countryId),
                                  selected: selected,
                                  revealed: revealed,
                                  speechCode: speechCode,
                                  onSelect: { choose($0, engine) })
        } else if exercise.kind == .clozeToken, let cloze = exercise.cloze {
            ClozeExerciseView(choice: choice,
                              cloze: cloze,
                              palette: palette,
                              selected: selected,
                              revealed: revealed,
                              onSelect: { choose($0, engine) })
        } else if exercise.kind == .orderFix, let fix = exercise.orderFix {
            OrderFixView(choice: choice,
                         fix: fix,
                         palette: palette,
                         selected: selected,
                         revealed: revealed,
                         onSelect: { choose($0, engine) })
        } else if exercise.kind == .formChoice {
            FormChoiceView(choice: choice,
                           palette: palette,
                           selected: selected,
                           revealed: revealed,
                           onSelect: { choose($0, engine) })
        } else {
            ChoiceExerciseView(exercise: exercise,
                               choice: choice,
                               palette: palette,
                               selected: selected,
                               revealed: revealed,
                               speechCode: speechCode,
                               onSelect: { choose($0, engine) })
        }
    }

    private func briefed(_ countryId: String) -> Bool {
        guard let c = content.country(countryId) else { return false }
        return progress.hasStamp(c)
    }

    // MARK: Answering

    private func choose(_ index: Int, _ engine: SessionEngine) {
        guard !revealed, let exercise = engine.current else { return }
        selected = index
        let feedback = engine.answer(optionIndex: index)
        settle(feedback, exercise)
    }

    private func submitTiles(_ engine: SessionEngine) {
        guard !revealed, let exercise = engine.current else { return }
        let feedback = engine.answer(tiles: placed)
        settle(feedback, exercise)
    }

    private func submitTyped(_ engine: SessionEngine) {
        guard !revealed, !answerText.trimmingCharacters(in: .whitespaces).isEmpty,
              let exercise = engine.current else { return }
        let feedback = engine.answer(text: answerText)
        settle(feedback, exercise)
    }

    private func settle(_ feedback: AnswerFeedback, _ exercise: Exercise) {
        lastMiles = feedback.miles
        if feedback.outcome == .correctFirstTry { correctIds.insert(exercise.id) }
        if feedback.isCorrect { Haptics.success() } else { Haptics.warning() }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : CU.A.snappy) { revealed = true }
        markStreak(feedback)
    }

    /// One motion per event. A stop that completes on a five run gets the stop press and no
    /// sheen, which is why nothing fires on the last graded question of a session.
    private func markStreak(_ feedback: AnswerFeedback) {
        guard feedback.isCorrect, let engine, engine.gradedDone < engine.gradedTotal else { return }
        switch engine.combo {
        case 3:
            withAnimation(CU.A.quick) { streakStamp = 3 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation(CU.A.smooth) { streakStamp = nil }
            }
        case 5:
            sheening = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { sheening = false }
        default:
            break
        }
    }

    private func advance(_ engine: SessionEngine) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : CU.A.snappy) {
            engine.advance()
            if !engine.isFinished { resetExerciseState() }
        }
        if engine.isFinished { finish(engine) }
    }

    // MARK: Footer

    @ViewBuilder
    private func footer(_ engine: SessionEngine, _ exercise: Exercise) -> some View {
        VStack(spacing: CU.S.sm) {
            if revealed, let feedback = engine.lastFeedback, exercise.isGraded {
                feedbackBanner(feedback)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            HStack(spacing: CU.S.sm) {
                if engine.kind == .placement, !revealed {
                    Button {
                        Haptics.tap()
                        engine.skip()
                        if engine.isFinished { finish(engine) } else { resetExerciseState() }
                    } label: {
                        Text("Skip")
                            .font(.cuLabel)
                            .foregroundStyle(CU.C.textSoft)
                            .padding(.horizontal, 18)
                            .frame(height: 52)
                            .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                                .fill(CU.C.surface2))
                    }
                    .cuPressable()
                    .accessibilityLabel("Skip this question")
                }

                if showsPrimary(exercise) {
                    PrimaryButton(title: primaryTitle(engine, exercise),
                                  tint: palette.primary,
                                  foreground: palette.onPrimary,
                                  enabled: primaryEnabled(exercise)) {
                        if revealed || !exercise.isGraded {
                            advance(engine)
                        } else if case .tiles = exercise.content {
                            submitTiles(engine)
                        } else if case .typed = exercise.content {
                            submitTyped(engine)
                        }
                    }
                }
            }
        }
        .cuGutter()
        .padding(.top, CU.S.xs)
        .padding(.bottom, CU.S.xs)
        .background(
            LinearGradient(colors: [CU.C.surface0.opacity(0), CU.C.surface0, CU.C.surface0],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        )
        .cuAnimation(CU.A.smooth, value: revealed)
    }

    private func showsPrimary(_ exercise: Exercise) -> Bool {
        switch exercise.content {
        case .choice, .match: return revealed
        default:              return true
        }
    }

    private func primaryTitle(_ engine: SessionEngine, _ exercise: Exercise) -> String {
        if !exercise.isGraded { return "Got it" }
        if revealed { return engine.gradedDone >= engine.gradedTotal ? "Finish" : "Continue" }
        return "Check"
    }

    private func primaryEnabled(_ exercise: Exercise) -> Bool {
        if revealed || !exercise.isGraded { return true }
        switch exercise.content {
        case .tiles(let t): return placed.count == t.slotCount
        case .typed:        return !answerText.trimmingCharacters(in: .whitespaces).isEmpty
        default:            return true
        }
    }

    private func feedbackBanner(_ feedback: AnswerFeedback) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Image(systemName: feedback.symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(feedback.tint)
                Text(feedback.headline)
                    .font(.cuSubhead)
                    .foregroundStyle(feedback.tint)
                Spacer(minLength: 0)
                if lastMiles > 0 {
                    Text("+\(lastMiles) mi")
                        .font(.cuLabel)
                        .foregroundStyle(CU.C.textSoft)
                        .contentTransition(.numericText())
                }
            }
            if let correct = feedback.correctText, !feedback.isCorrect {
                Text(correct)
                    .font(.nativeText(18, .semibold))
                    .foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let detail = feedback.detail, !detail.isEmpty {
                Text(detail)
                    .font(.cuCallout)
                    .foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if feedback.willRequeue {
                Text("This one comes back before the end.")
                    .font(.cuMicro)
                    .foregroundStyle(CU.C.textFaint)
            }
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
            .fill(feedback.isCorrect ? CU.C.successTint : CU.C.warningTint))
        .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
            .strokeBorder(feedback.tint.opacity(0.4), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    // MARK: Finishing

    private func finish(_ engine: SessionEngine) {
        let result = engine.result()
        let mode = active?.mode ?? .stop
        var award = SessionAward()
        var placementUnlocked = 1

        switch mode {
        case .stop:
            award = progress.finishSession(result, course: course)
        case .warmUp:
            progress.completeWarmUp(result, courseCode: course.code)
            award.miles = result.miles + Miles.warmUpDone
        case .refresh:
            progress.recordReview(result, courseCode: course.code)
            award.miles = result.miles
        case .placement:
            let outcome = CourseBuilder.score(placement: engine.queue.filter(\.isGraded),
                                              correct: correctIds,
                                              course: course)
            // The run showed "+6 mi" on every correct answer, so it gets paid. Placement happens
            // once per course, which is why paying it is not a way to farm the economy.
            progress.applyPlacement(outcome, course: course, miles: result.miles)
            placementUnlocked = outcome.unlockedLegs
            award.miles = result.miles
        }

        Haptics.success()
        // `playableStopAfter` rather than `course.stopAfter`. Route arithmetic alone was correct
        // while finishing stop n was the only thing that opened stop n plus one; with a boundary in
        // the course it is a bypass that needs no path interaction at all, and `finishSession` would
        // write each stolen stop into the save file and raise the frontier behind it.
        let walled = mode == .stop && !result.stopId.isEmpty && progress.isWalled(after: result.stopId, in: course)
        let next = mode == .stop && !result.stopId.isEmpty
            ? progress.playableStopAfter(result.stopId, in: course)
            : nil
        withAnimation(CU.A.smooth) {
            summary = SummaryPayload(id: UUID().uuidString,
                                     mode: mode,
                                     result: result,
                                     award: award,
                                     nextStop: next,
                                     replayStop: award.visaShortfall == nil ? nil : course.stop(result.stopId),
                                     placementUnlocked: placementUnlocked,
                                     walled: walled)
        }
    }

    private func startNextStop() {
        guard let next = summary?.nextStop else { return }
        let tier = progress.nextTier(for: next, in: course)
        withAnimation(CU.A.smooth) { summary = nil }
        start(SessionRequest.stop(next, in: course, tier: tier))
    }

    /// Departure again after a run under the visa bar. A fresh salt, so the queue reshuffles
    /// rather than handing back the same twenty questions in the same order.
    private func replayStop() {
        guard let stop = summary?.replayStop else { return }
        let tier = progress.nextTier(for: stop, in: course)
        withAnimation(CU.A.smooth) { summary = nil }
        start(SessionRequest(id: "\(course.code)|\(stop.id)|retry|\(UUID().uuidString)",
                             courseCode: course.code,
                             mode: .stop,
                             stopId: stop.id,
                             tier: tier))
    }
}

/// Everything the end-of-stop screen needs, captured at the moment the session closed.
struct SummaryPayload: Identifiable, Hashable {
    let id: String
    let mode: SessionRequest.Mode
    let result: SessionResult
    let award: SessionAward
    let nextStop: Stop?
    /// Set when replaying this stop is the way to claim what the run left behind.
    var replayStop: Stop? = nil
    /// Placement only: how far up the path the run moved the cursor.
    var placementUnlocked: Int = 1
    /// There IS a next stop and the only thing in its way is the boundary. Distinct from
    /// `nextStop == nil`, which also means the end of the course and must keep saying so.
    var walled: Bool = false
}

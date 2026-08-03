import SwiftUI

// MARK: - Item

struct QuizItem: Identifiable, Hashable {
    let country: Country
    let question: QuizQuestion
    var isRequeued: Bool = false
    var id: String { "\(country.id)-\(question.id)" }
}

enum QuizMode: Equatable {
    case country
    case sealCheck
    case daily

    var title: String {
        switch self {
        case .country:   return "Quiz"
        case .sealCheck: return "Seal check"
        case .daily:     return "Today's Five"
        }
    }
}

// MARK: - Country quiz

struct QuizView: View {
    let country: Country
    var mode: QuizMode = .country

    @Environment(ProgressStore.self) private var progress
    @Environment(\.dismiss) private var dismiss

    private var items: [QuizItem] {
        let pool = country.validQuiz.shuffled()
        let take = mode == .sealCheck ? min(10, pool.count) : min(16, pool.count)
        return pool.prefix(take).map { QuizItem(country: country, question: $0) }
    }

    var body: some View {
        QuizRunner(
            items: items,
            mode: mode,
            accent: country.palette.primary,
            deep: country.palette.deep,
            subtitle: country.name
        ) { result in
            switch mode {
            case .sealCheck:
                progress.recordSealCheck(country: country, passed: result.percent >= 90)
                progress.finishQuiz(country: country, correct: result.correct, total: result.total,
                                    categories: result.categories)
            case .country:
                progress.finishQuiz(country: country, correct: result.correct, total: result.total,
                                    categories: result.categories)
            case .daily:
                break
            }
        } onExit: {
            dismiss()
        }
    }
}

// MARK: - Daily challenge

struct DailyChallengeView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(\.dismiss) private var dismiss

    /// Three from the review queue (what's actually fading), two fresh, so decay is
    /// something you act on rather than something that just nags at you.
    private var items: [QuizItem] {
        var out: [QuizItem] = []
        var used = Set<String>()

        for card in progress.dueReviews.prefix(3) {
            guard let c = content.country(card.countryId),
                  let q = c.validQuiz.first(where: { $0.id == card.questionId }) else { continue }
            out.append(QuizItem(country: c, question: q, isRequeued: true))
            used.insert(q.id)
        }

        // Fill the rest from countries the user has touched first, then widen to featured
        // destinations and finally the whole library. A user one destination in still gets five.
        let studied = progress.startedCountryIds.compactMap { content.country($0) }
        var pool = studied.shuffled()
        pool += content.featured.shuffled().filter { c in !pool.contains(where: { $0.id == c.id }) }
        pool += content.countries.shuffled().filter { c in !pool.contains(where: { $0.id == c.id }) }
        guard !pool.isEmpty else { return out }

        var attempts = 0
        var i = 0
        while out.count < 5, attempts < 400 {
            let c = pool[i % pool.count]
            if let q = c.validQuiz.shuffled().first(where: { !used.contains($0.id) }) {
                out.append(QuizItem(country: c, question: q))
                used.insert(q.id)
            }
            i += 1
            attempts += 1
        }
        return out
    }

    var body: some View {
        QuizRunner(
            items: items,
            mode: .daily,
            accent: CU.C.brand,
            deep: CU.C.brandDeep,
            subtitle: "5 questions from around the world"
        ) { _ in
            progress.completeDailyChallenge()
        } onExit: {
            dismiss()
        }
    }
}

// MARK: - Runner

struct QuizResult {
    let correct: Int
    let total: Int
    let miles: Int
    let categories: [ModuleCategory]
    var percent: Int { total == 0 ? 0 : Int((Double(correct) / Double(total) * 100).rounded()) }
}

struct QuizRunner: View {
    let items: [QuizItem]
    let mode: QuizMode
    let accent: Color
    let deep: Color
    let subtitle: String
    let onFinish: (QuizResult) -> Void
    let onExit: () -> Void

    @Environment(ProgressStore.self) private var progress
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var loaded: [QuizItem] = []
    @State private var index = 0
    @State private var selected: Int? = nil
    @State private var revealed = false
    @State private var correctCount = 0
    @State private var combo = 0
    @State private var milesEarned = 0
    @State private var lastAward = 0
    @State private var finished = false
    @State private var didFinalize = false

    private var current: QuizItem? { loaded.indices.contains(index) ? loaded[index] : nil }

    var body: some View {
        ZStack {
            deep.ignoresSafeArea()
            LinearGradient(colors: [accent.opacity(0.5), .clear], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()

            if loaded.isEmpty {
                EmptyStateView(symbol: "questionmark.circle",
                               title: "No questions yet",
                               message: "There aren't any questions available for this just now.",
                               actionTitle: "Close", action: onExit)
                .cuGutter()
            } else if finished {
                resultsView.transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                questionView.transition(.opacity)
            }
        }
        .onAppear { if loaded.isEmpty { loaded = items } }
        .animation(CU.A.smooth, value: finished)
    }

    // MARK: Question

    private var questionView: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: CU.S.lg) {
                    if let item = current {
                        // Which country this is about matters when the daily mixes them up.
                        if mode == .daily {
                            HStack(spacing: 8) {
                                FlagView(id: item.country.id, width: 30, corner: 5)
                                Text(item.country.name).font(.cuLabel).foregroundStyle(.white.opacity(0.9))
                                if item.isRequeued {
                                    Chip(text: "REVIEW", symbol: "arrow.clockwise",
                                         tint: .white, background: .white.opacity(0.2))
                                }
                                Spacer(minLength: 0)
                            }
                        }

                        Text(item.question.question)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                            .id(item.id)

                        VStack(spacing: CU.S.xs) {
                            ForEach(Array(item.question.options.enumerated()), id: \.offset) { i, option in
                                QuizOptionRow(
                                    text: option,
                                    state: optionState(i, answer: item.question.answer),
                                    onTap: { choose(i, item: item) }
                                )
                                .disabled(revealed)
                            }
                        }

                        if revealed {
                            explanation(for: item)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }
                    Color.clear.frame(height: 90)
                }
                .cuGutter()
                .padding(.top, CU.S.md)
            }
        }
        .overlay(alignment: .bottom) {
            if revealed {
                // A scrim so the white button never merges into the white explanation card.
                VStack(spacing: 0) {
                    LinearGradient(colors: [deep.opacity(0), deep], startPoint: .top, endPoint: .bottom)
                        .frame(height: 32)
                    nextButton.background(deep)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : CU.A.smooth, value: revealed)
    }

    private var header: some View {
        VStack(spacing: CU.S.sm) {
            HStack(spacing: CU.S.sm) {
                Button {
                    Haptics.tap()
                    onExit()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(.white.opacity(0.18)))
                }
                .accessibilityLabel("Close quiz")

                VStack(alignment: .leading, spacing: 1) {
                    Text(mode.title).font(.cuSubhead).foregroundStyle(.white)
                    Text(subtitle).font(.cuMicro).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                }
                Spacer(minLength: 0)

                // The combo chip simply fades when broken. Nothing shatters, nothing turns red.
                if combo >= 3 {
                    Chip(text: "×\(String(format: "%.2g", Miles.comboMultiplier(combo)))", symbol: "flame.fill",
                         tint: .white, background: .white.opacity(0.22))
                    .transition(.scale.combined(with: .opacity))
                }
            }
            StepBar(total: loaded.count, current: index, tint: .white)
        }
        .cuGutter()
        .padding(.top, CU.S.xs)
        .padding(.bottom, CU.S.sm)
        .animation(CU.A.snappy, value: combo)
    }

    private func optionState(_ i: Int, answer: Int) -> QuizOptionRow.State {
        guard revealed else { return selected == i ? .selected : .idle }
        if i == answer { return .correct }
        if i == selected { return .incorrect }
        return .dimmed
    }

    private func choose(_ i: Int, item: QuizItem) {
        guard !revealed else { return }
        selected = i
        revealed = true
        let isCorrect = i == item.question.answer

        if isCorrect {
            combo += 1
            correctCount += 1
            Haptics.success()
        } else {
            combo = 0
            // Amber, not red: a wrong answer is the highest-value teaching moment in the app.
            Haptics.warning()
        }

        let award = progress.recordAnswer(country: item.country, question: item.question,
                                          correct: isCorrect, combo: combo, wasRequeued: item.isRequeued)
        lastAward = award
        milesEarned += award
    }

    private func explanation(for item: QuizItem) -> some View {
        let isCorrect = selected == item.question.answer
        return VStack(alignment: .leading, spacing: CU.S.xs) {
            HStack(spacing: 7) {
                Image(systemName: isCorrect ? "checkmark.circle.fill" : "arrow.uturn.left.circle.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(isCorrect ? CU.C.success : CU.C.warning)
                Text(isCorrect ? "That's it" : "Not quite")
                    .font(.cuSubhead)
                    .foregroundStyle(isCorrect ? CU.C.success : CU.C.warning)
                Spacer(minLength: 0)
                if lastAward > 0 {
                    Text("+\(lastAward) mi").font(.cuLabel).foregroundStyle(CU.C.textSoft)
                }
            }
            Text(item.question.explanation)
                .font(.cuBody).foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) {
                Image(systemName: item.question.category.symbol)
                    .font(.system(size: 10, weight: .bold))
                Text(item.question.category.title.uppercased())
                    .font(.cuMicro)
            }
            .foregroundStyle(CU.C.textFaint)
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).fill(CU.C.surface1))
        .overlay(
            RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                .strokeBorder((isCorrect ? CU.C.success : CU.C.warning).opacity(0.35), lineWidth: 1)
        )
    }

    private var nextButton: some View {
        Button {
            Haptics.tap()
            advance()
        } label: {
            HStack(spacing: 8) {
                Text(index == loaded.count - 1 ? "See results" : "Next")
                    .font(.cuSubhead)
                Image(systemName: "arrow.right").font(.system(size: 15, weight: .bold))
            }
            .foregroundStyle(deep)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(.white))
        }
        .cuPressable()
        .cuGutter()
        .padding(.bottom, CU.S.md)
    }

    private func advance() {
        if index < loaded.count - 1 {
            withAnimation(CU.A.smooth) {
                index += 1
                selected = nil
                revealed = false
                lastAward = 0
            }
        } else {
            finalize()
        }
    }

    private func finalize() {
        guard !didFinalize else { return }
        didFinalize = true
        let result = QuizResult(correct: correctCount, total: loaded.count, miles: milesEarned,
                                categories: loaded.map(\.question.category))
        onFinish(result)
        withAnimation(CU.A.bouncy) { finished = true }
    }

    // MARK: Results

    private var resultsView: some View {
        let percent = loaded.isEmpty ? 0 : Int((Double(correctCount) / Double(loaded.count) * 100).rounded())

        return ScrollView {
            VStack(spacing: CU.S.lg) {
                Spacer(minLength: 24)

                ZStack {
                    ProgressRing(progress: Double(correctCount) / Double(max(1, loaded.count)),
                                 size: 152, lineWidth: 14,
                                 tint: percent >= 70 ? CU.C.success : CU.C.warning,
                                 track: .white.opacity(0.16))
                    VStack(spacing: -4) {
                        Text("\(percent)").font(.cuStat(46)).foregroundStyle(.white)
                        Text("PERCENT").font(.cuMicro).foregroundStyle(.white.opacity(0.7))
                    }
                }

                VStack(spacing: 6) {
                    Text(headline(percent)).font(.cuTitle).foregroundStyle(.white)
                    Text("\(correctCount) of \(loaded.count) correct")
                        .font(.cuCallout).foregroundStyle(.white.opacity(0.85))
                }

                HStack(spacing: CU.S.sm) {
                    resultStat("\(milesEarned)", "miles", "arrow.up.forward")
                    resultStat("\(progress.data.bestCombo)", "best run", "flame.fill")
                    if mode == .sealCheck {
                        resultStat(percent >= 90 ? "Passed" : "Not yet", "seal check", "seal.fill")
                    }
                }

                if !missedItems.isEmpty {
                    VStack(alignment: .leading, spacing: CU.S.xs) {
                        Text("WORTH ANOTHER LOOK")
                            .font(.cuMicro).foregroundStyle(.white.opacity(0.65))
                        ForEach(missedItems, id: \.id) { item in
                            HStack(alignment: .top, spacing: CU.S.sm) {
                                Image(systemName: item.question.category.symbol)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(CU.C.warning)
                                    .padding(.top, 2)
                                Text(item.question.explanation)
                                    .font(.cuCallout).foregroundStyle(CU.C.text)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(CU.S.sm)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(CU.C.surface1))
                        }
                        Text("These come back in a day or two so they actually stick.")
                            .font(.cuMicro).foregroundStyle(.white.opacity(0.6))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(spacing: CU.S.xs) {
                    Button {
                        Haptics.tap()
                        onExit()
                    } label: {
                        Text("Done").font(.cuSubhead)
                            .foregroundStyle(deep)
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(.white))
                    }
                    .cuPressable()

                    if mode != .daily {
                        Button {
                            Haptics.tap()
                            restart()
                        } label: {
                            Text("Try again").font(.cuSubhead)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 50)
                                .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(.white.opacity(0.16)))
                        }
                        .cuPressable()
                    }
                }
                .padding(.top, CU.S.xs)

                Spacer(minLength: 20)
            }
            .cuGutter()
        }
    }

    private var missedItems: [QuizItem] {
        // Rebuilt from the review queue so the summary shows exactly what got requeued.
        let ids = Set(progress.dueReviews.map(\.questionId))
        return loaded.filter { ids.contains($0.question.id) }.prefix(3).map { $0 }
    }

    private func headline(_ percent: Int) -> String {
        switch percent {
        case 100: return "Perfect"
        case 90...: return "Excellent"
        case 70...: return "Solid work"
        case 50...: return "Getting there"
        default:   return "Good start"
        }
    }

    private func resultStat(_ value: String, _ label: String, _ symbol: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(.white.opacity(0.8))
            Text(value).font(.cuStat(19)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.cuMicro).foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CU.S.sm)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(.white.opacity(0.13)))
        .accessibilityElement(children: .combine)
    }

    private func restart() {
        withAnimation(CU.A.smooth) {
            loaded = items
            index = 0
            selected = nil
            revealed = false
            correctCount = 0
            combo = 0
            milesEarned = 0
            lastAward = 0
            finished = false
            didFinalize = false
        }
    }
}

// MARK: - Option row

struct QuizOptionRow: View {
    enum State { case idle, selected, correct, incorrect, dimmed }

    let text: String
    let state: State
    let onTap: () -> Void

    private var tint: Color {
        switch state {
        case .idle, .dimmed: return CU.C.text
        case .selected:      return CU.C.brand
        case .correct:       return CU.C.success
        case .incorrect:     return CU.C.warning
        }
    }

    private var background: Color {
        switch state {
        case .correct:   return CU.C.successTint
        case .incorrect: return CU.C.warningTint
        default:         return CU.C.surface1
        }
    }

    private var symbol: String? {
        switch state {
        case .correct:   return "checkmark.circle.fill"
        case .incorrect: return "arrow.uturn.left.circle.fill"
        default:         return nil
        }
    }

    var body: some View {
        Button {
            onTap()
        } label: {
            HStack(spacing: CU.S.sm) {
                Text(text)
                    .font(.cuBodyMedium)
                    .foregroundStyle(state == .dimmed ? CU.C.textFaint : CU.C.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(tint)
                }
            }
            .padding(.horizontal, CU.S.md)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(background))
            .overlay(
                RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                    .strokeBorder(state == .idle || state == .dimmed ? CU.C.hairline : tint.opacity(0.55),
                                  lineWidth: state == .idle || state == .dimmed ? 1 : 1.8)
            )
            .opacity(state == .dimmed ? 0.55 : 1)
        }
        .cuPressable()
        .accessibilityLabel(text)
        .accessibilityHint(state == .correct ? "Correct answer" : state == .incorrect ? "Your answer, not correct" : "")
    }
}

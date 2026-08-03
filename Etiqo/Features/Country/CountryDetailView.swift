import SwiftUI

struct CountryDetailView: View {
    let country: Country

    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @State private var showQuiz = false
    @State private var showSealCheck = false

    private var cp: CountryProgress { progress.progress(for: country.id) }
    private var palette: CountryPalette { country.palette }

    private var segments: [Double] {
        ModuleCategory.allCases.map { cp.moduleMastery($0) }
    }

    /// The next module worth opening: first one not yet finished, else the weakest.
    private var nextModule: Module? {
        country.modules.first { cp.memory[$0.category.rawValue] == nil }
            ?? country.modules.min { cp.moduleMastery($0.category) < cp.moduleMastery($1.category) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: CU.S.xl) {
                hero
                VStack(spacing: CU.S.xl) {
                    statusCard
                    overviewCard
                    if cp.sealEligible() { sealCard }
                    modulesSection
                    quizCard
                    cultureProfileSection
                    phrasesSection
                    essentialsSection
                    factsSection
                    referenceLinks
                }
                .cuGutter()
                Color.clear.frame(height: 20)
            }
        }
        .background(CU.C.surface0)
        .ignoresSafeArea(edges: .top)
        .navigationTitle(country.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Haptics.tap()
                    progress.toggleFavourite(country.id)
                } label: {
                    Image(systemName: progress.isFavourite(country.id) ? "heart.fill" : "heart")
                        .foregroundStyle(progress.isFavourite(country.id) ? CU.C.coral : CU.C.text)
                }
                .accessibilityLabel(progress.isFavourite(country.id) ? "Remove from saved" : "Save destination")
            }
        }
        .fullScreenCover(isPresented: $showQuiz) {
            QuizView(country: country)
        }
        .fullScreenCover(isPresented: $showSealCheck) {
            QuizView(country: country, mode: .sealCheck)
        }
    }

    // MARK: Hero

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            palette.heroRich
            LinearGradient(colors: [.clear, .black.opacity(0.5)], startPoint: .center, endPoint: .bottom)

            // A soft, oversized flag echo behind the content.
            FlagView(id: country.id, width: 300, corner: 28)
                .opacity(0.14)
                .blur(radius: 2)
                .rotationEffect(.degrees(-12))
                .offset(x: 130, y: -20)

            VStack(alignment: .leading, spacing: CU.S.sm) {
                FlagView(id: country.id, width: 84, corner: 12, shadow: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(country.name)
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text(country.tagline)
                        .font(.cuSubhead)
                        .foregroundStyle(.white.opacity(0.92))
                        .fixedSize(horizontal: false, vertical: true)
                }
                factChips
            }
            .padding(CU.S.gutter)
            .padding(.bottom, CU.S.xs)
        }
        .frame(minHeight: 320)
        .clipped()
    }

    private var factChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Chip(text: country.capital, symbol: "building.2.fill", tint: .white, background: .white.opacity(0.20))
                if !country.primaryLanguage.isEmpty {
                    Chip(text: country.primaryLanguage, symbol: "character.bubble.fill", tint: .white, background: .white.opacity(0.20))
                }
                if !country.currencyCode.isEmpty {
                    Chip(text: "\(country.currencyCode)\(country.currencySymbol.isEmpty ? "" : " \(country.currencySymbol)")",
                         symbol: "banknote.fill", tint: .white, background: .white.opacity(0.20))
                }
                Chip(text: country.region, symbol: "globe", tint: .white, background: .white.opacity(0.20))
            }
        }
        .scrollClipDisabled()
    }

    // MARK: Status

    private var statusCard: some View {
        VStack(spacing: CU.S.md) {
            HStack(spacing: CU.S.md) {
                ZStack {
                    MasteryRing(segments: segments, size: 72, lineWidth: 7, tint: palette.primary)
                    VStack(spacing: -2) {
                        Text("\(Int(cp.mastery() * 100))")
                            .font(.cuStat(20)).foregroundStyle(CU.C.text)
                        Text("%").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    StateChip(state: cp.state(), started: !cp.modulesOpened.isEmpty)
                    Text(statusLine)
                        .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            PrimaryButton(
                title: cp.modulesOpened.isEmpty ? "Start learning" : "Continue",
                symbol: "play.fill",
                tint: palette.primary,
                foreground: palette.onPrimary
            ) {
                // Handled by the navigation link overlay below.
            }
            .overlay {
                if let m = nextModule {
                    NavigationLink(value: Route.module(countryId: country.id, category: m.category)) {
                        Color.clear
                    }
                }
            }
        }
        .padding(CU.S.md)
        .cuCard()
    }

    private var statusLine: String {
        switch cp.state() {
        case .unvisited:
            guard !cp.modulesOpened.isEmpty else {
                return "8 modules · \(country.ruleCount) rules · \(country.validQuiz.count) questions"
            }
            // Partway through: the module count is the useful number, not the library size.
            return "\(cp.modulesOpened.count) of 8 modules opened. Finish all eight to unlock your stamp."
        case .briefed:
            let done = cp.memory.count
            // Pointing at a locked quiz would send people to a card they cannot tap, so until
            // it opens this line names the module count instead.
            return cp.quizUnlocked
                ? "All 8 modules finished. Score 70% on the quiz to earn your stamp."
                : "\(done) of 8 modules finished. The quiz unlocks at 8."
        case .stamped:
            return cp.sealEligible()
                ? "Stamped. You're ready for the seal check."
                : "Stamped. Come back in a couple of weeks to seal it."
        case .sealed:
            return "Sealed, you still knew it two weeks later. That's the real test."
        }
    }

    private var sealCard: some View {
        Button {
            Haptics.tap()
            showSealCheck = true
        } label: {
            HStack(spacing: CU.S.md) {
                Image(systemName: "seal.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(CU.C.gold)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(CU.C.goldTint))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Seal check unlocked").font(.cuSubhead).foregroundStyle(CU.C.text)
                    Text("Pass without revising and \(country.name) gets its gold seal.")
                        .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(CU.C.gold)
            }
            .padding(CU.S.md)
            .cuCard(fill: CU.C.goldTint, stroke: CU.C.gold.opacity(0.3))
        }
        .cuPressable()
    }

    // MARK: Overview

    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "The short version")
            Text(country.overview)
                .font(.cuBody).foregroundStyle(CU.C.textSoft)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: CU.S.sm) {
                Image(systemName: "quote.opening")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(palette.primary)
                Text(country.bestPhrase)
                    .font(.cuSubhead).foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(CU.S.sm)
            .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(palette.primary.opacity(0.10)))
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard()
    }

    // MARK: Modules

    private var modulesSection: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Modules", subtitle: "\(cp.memory.count) of 8 finished")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: CU.S.sm), GridItem(.flexible(), spacing: CU.S.sm)], spacing: CU.S.sm) {
                ForEach(country.modules) { module in
                    NavigationLink(value: Route.module(countryId: country.id, category: module.category)) {
                        ModuleCard(
                            module: module,
                            mastery: cp.moduleMastery(module.category),
                            rulesRead: module.rules.filter { cp.rulesRead.contains($0.id) }.count,
                            tint: palette.primary
                        )
                    }
                    .cuPressable()
                }
            }
        }
    }

    // MARK: Quiz

    private var quizCard: some View {
        Button {
            Haptics.tap()
            showQuiz = true
        } label: {
            if cp.quizUnlocked { quizCardOpen } else { quizCardLocked }
        }
        .cuPressable()
        .disabled(!cp.quizUnlocked)
    }

    private var quizCardOpen: some View {
        HStack(spacing: CU.S.md) {
            ZStack {
                Circle().fill(palette.primary.opacity(0.14)).frame(width: 46, height: 46)
                Image(systemName: "checklist")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(palette.primary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(cp.quizAttempts == 0 ? "Take the quiz" : "Retake the quiz")
                    .font(.cuSubhead).foregroundStyle(CU.C.text)
                Text(cp.quizAttempts == 0
                     ? "\(country.validQuiz.count) scenario questions"
                     : "Best score \(cp.bestQuizPercent)% · \(cp.quizAttempts) \(cp.quizAttempts == 1 ? "attempt" : "attempts")")
                    .font(.cuCaption).foregroundStyle(CU.C.textSoft)
            }
            Spacer(minLength: 0)
            if cp.bestQuizPercent > 0 {
                Text("\(cp.bestQuizPercent)%")
                    .font(.cuStat(18))
                    .foregroundStyle(cp.bestQuizPercent >= 70 ? CU.C.jade : CU.C.textSoft)
            }
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(CU.C.textFaint)
        }
        .padding(CU.S.md)
        .cuCard()
    }

    /// A disabled control that does not say why is just a dead end, so the lock carries the
    /// reason and the exact distance left, and repeats the count as a bar you can see at a glance.
    private var quizCardLocked: some View {
        let done = ModuleCategory.allCases.count - cp.modulesRemaining
        return VStack(alignment: .leading, spacing: CU.S.sm) {
            HStack(spacing: CU.S.md) {
                ZStack {
                    Circle().fill(CU.C.surface3).frame(width: 46, height: 46)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(CU.C.textSoft)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Take the quiz")
                        .font(.cuSubhead).foregroundStyle(CU.C.textSoft)
                    Text(cp.quizLockReason)
                        .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: CU.S.sm) {
                // Drawn here rather than with XPBar: its track is surface2, which is this card's
                // own fill, so the unfinished part of the bar would vanish into the card.
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(CU.C.surface4)
                        Capsule()
                            .fill(palette.primary.opacity(0.75))
                            .frame(width: max(6, geo.size.width * Double(done) / Double(ModuleCategory.allCases.count)))
                    }
                }
                .frame(height: 6)
                Text("\(done)/\(ModuleCategory.allCases.count)")
                    .font(.cuMicro).foregroundStyle(CU.C.textFaint)
            }
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(fill: CU.C.surface2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Take the quiz, locked. \(cp.quizLockReason)")
    }

    // MARK: Culture profile

    private var cultureProfileSection: some View {
        let home = progress.data.homeCountryId.flatMap { content.country($0) }
        let showCompare = home != nil && home?.id != country.id

        return VStack(alignment: .leading, spacing: CU.S.md) {
            SectionHeader(
                title: "Cultural profile",
                subtitle: showCompare ? "Marker shows \(home!.name)" : "How things tend to work here"
            )
            VStack(spacing: CU.S.md) {
                ForEach(Array(country.cultureProfile.dimensions.enumerated()), id: \.offset) { i, d in
                    ProfileBar(
                        name: d.name, value: d.value, low: d.low, high: d.high,
                        tint: palette.primary,
                        compare: showCompare ? home!.cultureProfile.dimensions[i].value : nil
                    )
                }
            }
            .padding(CU.S.md)
            .cuCard()

            Text("These are broad tendencies, not rules about individuals. Every destination contains every kind of person.")
                .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Phrases

    private var phrasesSection: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Say this", subtitle: "\(country.phrases.count) phrases worth knowing")
            VStack(spacing: CU.S.xs) {
                ForEach(Array(country.phrases.prefix(4).enumerated()), id: \.offset) { _, phrase in
                    PhraseRow(phrase: phrase, tint: palette.primary,
                              learned: cp.phrasesLearned.contains(phrase.native),
                              // Resolved per phrase: a multilingual country's list is not one language.
                              languageCode: Speech.code(for: country, text: phrase.native, content: content)) {
                        progress.markPhraseLearned(country: country, phrase: phrase)
                    }
                }
            }
        }
    }

    // MARK: Essentials

    private var essentialsSection: some View {
        let essentials = country.essentialRules
        return Group {
            if !essentials.isEmpty {
                VStack(alignment: .leading, spacing: CU.S.sm) {
                    SectionHeader(title: "Never do this", subtitle: "\(essentials.count) things that genuinely matter")
                    VStack(spacing: CU.S.xs) {
                        ForEach(essentials.prefix(4)) { rule in
                            HStack(alignment: .top, spacing: CU.S.sm) {
                                Image(systemName: Severity.essential.displaySymbol)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(CU.C.danger)
                                    .padding(.top, 2)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rule.title).font(.cuSubhead).foregroundStyle(CU.C.text)
                                    Text(rule.dontDo.isEmpty ? rule.body : rule.dontDo)
                                        .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(CU.S.sm)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cuCard(radius: CU.R.md, fill: CU.C.dangerTint, stroke: CU.C.danger.opacity(0.18))
                        }
                    }
                }
            }
        }
    }

    // MARK: Facts

    private var factsSection: some View {
        Group {
            if !country.funFacts.isEmpty {
                VStack(alignment: .leading, spacing: CU.S.sm) {
                    SectionHeader(title: "Worth knowing")
                    VStack(alignment: .leading, spacing: CU.S.sm) {
                        ForEach(Array(country.funFacts.prefix(4).enumerated()), id: \.offset) { _, fact in
                            HStack(alignment: .top, spacing: CU.S.sm) {
                                Image(systemName: "sparkle")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(palette.primary)
                                    .padding(.top, 3)
                                Text(fact).font(.cuCallout).foregroundStyle(CU.C.textSoft)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(CU.S.md)
                    .cuCard()
                }
            }
        }
    }

    // MARK: Reference

    private var referenceLinks: some View {
        VStack(spacing: CU.S.xs) {
            NavigationLink(value: Route.language(countryId: country.id)) {
                referenceRow("character.book.closed.fill", languageRowTitle, languageRowSubtitle)
            }
            .cuPressable()

            NavigationLink(value: Route.allRules(countryId: country.id)) {
                referenceRow("text.book.closed.fill", "All \(country.ruleCount) rules", "Every rule in one list")
            }
            .cuPressable()
        }
    }

    private var languageRowTitle: String {
        let names = country.languageList.prefix(2).map(\.name)
        return names.isEmpty ? "Language" : names.joined(separator: " & ")
    }

    private var languageRowSubtitle: String {
        guard let ref = country.languageList.first else { return "Alphabet and essential words" }
        let scripts = ref.scriptIds.compactMap { content.script($0) }
        if !scripts.isEmpty {
            return "\(scripts.map(\.name).joined(separator: ", ")) and 50 words to know"
        }
        return "The alphabet and 50 words to know"
    }

    private func referenceRow(_ symbol: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: CU.S.sm) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.primary)
                .frame(width: 36, height: 36)
                .background(Circle().fill(palette.primary.opacity(0.13)))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.cuSubhead).foregroundStyle(CU.C.text)
                Text(subtitle).font(.cuCaption).foregroundStyle(CU.C.textFaint)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(CU.C.textFaint)
        }
        .padding(CU.S.sm)
        .cuCard(radius: CU.R.md)
    }
}

// MARK: - Module card

struct ModuleCard: View {
    let module: Module
    let mastery: Double
    let rulesRead: Int
    var tint: Color

    private var complete: Bool { rulesRead >= module.rules.count }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.xs) {
            HStack {
                Image(systemName: module.category.symbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(tint.opacity(0.13)))
                Spacer(minLength: 0)
                if complete {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(CU.C.jade)
                }
            }
            Text(module.category.title)
                .font(.cuSubhead).foregroundStyle(CU.C.text)
                .lineLimit(1).minimumScaleFactor(0.8)
            Text("\(rulesRead)/\(module.rules.count) rules")
                .font(.cuCaption).foregroundStyle(CU.C.textFaint)
            XPBar(progress: module.rules.isEmpty ? 0 : Double(rulesRead) / Double(module.rules.count),
                  height: 5,
                  tint: LinearGradient(colors: [tint.opacity(0.7), tint], startPoint: .leading, endPoint: .trailing))
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.md)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(module.category.title), \(rulesRead) of \(module.rules.count) rules read")
    }
}

// MARK: - Phrase row

struct PhraseRow: View {
    let phrase: Phrase
    var tint: Color
    var learned: Bool
    /// nil when the destination has no voice, and then no speaker is drawn at all.
    var languageCode: String? = nil
    var onLearn: () -> Void

    var body: some View {
        // The speaker sits beside the save button, not inside its label: a button nested in another
        // button's label does not reliably get the tap.
        HStack(spacing: CU.S.xs) {
            Button {
                Haptics.soft()
                onLearn()
            } label: {
                HStack(alignment: .center, spacing: CU.S.sm) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(phrase.native)
                            .font(.system(size: 19, weight: .semibold, design: .rounded))
                            .foregroundStyle(CU.C.text)
                            .fixedSize(horizontal: false, vertical: true)
                        if phrase.showsRomanization {
                            Text(phrase.roman).font(.cuCaption).foregroundStyle(CU.C.textFaint)
                        }
                        Text(phrase.english).font(.cuCallout).foregroundStyle(CU.C.textSoft)
                        if !phrase.context.isEmpty {
                            Text(phrase.context).font(.cuMicro).foregroundStyle(CU.C.textFaint)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: learned ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 20))
                        .foregroundStyle(learned ? CU.C.jade : tint.opacity(0.6))
                }
                .contentShape(Rectangle())
            }
            .cuPressable()
            .accessibilityLabel("\(phrase.native), \(phrase.english). \(learned ? "Learned" : "Tap to mark learned")")

            SpeakButton(text: phrase.native, languageCode: languageCode, size: 32, tint: tint)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.md)
    }
}

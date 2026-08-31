import SwiftUI

struct TodayView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(NotificationRouter.self) private var router

    @State private var showDailyChallenge = false

    private var focusCountry: Country? {
        progress.data.focusCountryId.flatMap { content.country($0) }
    }

    private var recentCountries: [Country] {
        progress.data.countries
            .filter { $0.value.lastStudied != nil }
            .sorted { ($0.value.lastStudied ?? .distantPast) > ($1.value.lastStudied ?? .distantPast) }
            .prefix(8)
            .compactMap { content.country($0.key) }
    }

    private var dailyCountry: Country? { content.countryOfTheDay(for: DayIndex.today()) }

    var body: some View {
        // The gutter sits on each section rather than on the column, because the carousel below
        // has to reach both screen edges. Insetting the column and then cancelling that inset with
        // negative padding makes the carousel wider than the column it lives in, and a child wider
        // than the column is what lets the page itself be dragged sideways.
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.xl) {
                greetingHeader.cuGutter()
                levelCard.cuGutter()

                if !progress.challengeDoneToday {
                    dailyChallengeCard.cuGutter()
                } else {
                    challengeDoneCard.cuGutter()
                }

                if let focus = focusCountry {
                    focusSection(focus).cuGutter()
                }

                if !recentCountries.isEmpty {
                    continueSection
                }

                if let daily = dailyCountry, daily.id != focusCountry?.id {
                    countryOfTheDaySection(daily).cuGutter()
                }

                essentialsSection
                exploreNudge.cuGutter()

                Color.clear.frame(height: 12)
            }
            .padding(.top, CU.S.xs)
            // Pin the column to the viewport width. A vertical ScrollView will happily let itself
            // be dragged sideways the moment any child lays out wider than the screen, and the
            // rubber band makes even a few points of overflow feel like a broken page. Fixing the
            // width here means an over-wide child is clipped instead of dragging the whole tab
            // with it, so the page can only ever scroll up and down.
            .containerRelativeFrame(.horizontal, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .background(CU.C.surface0)
        .navigationTitle("Etiqo")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // Identity lives behind the rank insignia, freeing the fifth tab for search.
                NavigationLink(value: Route.profile) {
                    Image(systemName: progress.rank.symbol)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(CU.C.brand)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(CU.C.brandTint))
                }
                .accessibilityLabel("Your profile, rank \(progress.rank.title)")
            }
        }
        .etiqoDestinations()
        .fullScreenCover(isPresented: $showDailyChallenge) {
            DailyChallengeView()
        }
        .onAppear { followNotification() }
        .onChange(of: router.pending) { _, _ in followNotification() }
    }

    /// A tapped challenge notification opens the challenge itself, not the screen it lives on.
    /// If it has already been played the route is still consumed and the user simply lands here.
    private func followNotification() {
        guard router.pending == .challenge else { return }
        router.pending = nil
        guard !progress.challengeDoneToday else { return }
        showDailyChallenge = true
    }

    // MARK: Header

    private var greetingHeader: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(timeGreeting).font(.cuCaption).foregroundStyle(CU.C.textFaint)
                Text(headline)
                    .font(.cuTitle)
                    .foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: CU.S.sm)
            StreakPill(days: progress.data.currentStreak, frozen: progress.data.streakFreezes)
        }
    }

    private var timeGreeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12:  return "GOOD MORNING"
        case 12..<18: return "GOOD AFTERNOON"
        case 18..<23: return "GOOD EVENING"
        default:      return "STILL UP?"
        }
    }

    private var headline: String {
        if let f = focusCountry { return "\(f.name) is waiting" }
        if progress.data.currentStreak >= 3 { return "\(progress.data.currentStreak) days strong" }
        return "Where to today?"
    }

    // MARK: Level

    private var levelCard: some View {
        VStack(spacing: CU.S.sm) {
            HStack(spacing: CU.S.sm) {
                ZStack {
                    ProgressRing(progress: progress.levelProgress, size: 54, lineWidth: 6, tint: CU.C.brand)
                    Text("\(progress.level)").font(.cuStat(20)).foregroundStyle(CU.C.text)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: progress.rank.symbol)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(CU.C.brand)
                        Text(progress.rank.title).font(.cuSubhead).foregroundStyle(CU.C.text)
                    }
                    Text("\(Levels.milesIntoLevel(progress.data.miles)) / \(Levels.milesForLevelSpan(progress.data.miles)) miles to level \(progress.level + 1)")
                        .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(progress.data.miles)").font(.cuStat(22)).foregroundStyle(CU.C.text)
                    Text("TOTAL MILES").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                }
            }
            XPBar(progress: progress.levelProgress)
        }
        .padding(CU.S.md)
        .cuCard()
    }

    // MARK: Daily challenge

    private var dailyChallengeCard: some View {
        Button {
            Haptics.tap()
            showDailyChallenge = true
        } label: {
            HStack(spacing: CU.S.md) {
                ZStack {
                    Circle().fill(.white.opacity(0.22)).frame(width: 52, height: 52)
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Daily Challenge").font(.cuHeading).foregroundStyle(.white)
                    Text("5 questions from around the world · +\(Miles.dailyChallenge) miles")
                        .font(.cuCaption).foregroundStyle(.white.opacity(0.9))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(CU.S.md)
            .background(
                RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                    .fill(LinearGradient(colors: [CU.C.brand, Color(hex: "#E8913F")],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(alignment: .topTrailing) {
                Image(systemName: "sparkles")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(.white.opacity(0.16))
                    .offset(x: -14, y: 10)
            }
            .clipShape(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous))
            .shadow(color: CU.C.brand.opacity(0.4), radius: 20, y: 10)
        }
        .cuPressable()
    }

    private var challengeDoneCard: some View {
        HStack(spacing: CU.S.sm) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(CU.C.mint)
            VStack(alignment: .leading, spacing: 1) {
                Text("Daily challenge done").font(.cuSubhead).foregroundStyle(CU.C.text)
                Text("Come back tomorrow for a fresh set").font(.cuCaption).foregroundStyle(CU.C.textSoft)
            }
            Spacer(minLength: 0)
            Text("+\(Miles.dailyChallenge) mi").font(.cuLabel).foregroundStyle(CU.C.jade)
        }
        .padding(CU.S.md)
        .cuCard(fill: CU.C.mintSoft, stroke: CU.C.mint.opacity(0.25))
    }

    // MARK: Focus country

    private func focusSection(_ c: Country) -> some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Your trip", subtitle: "Focused destination")
            NavigationLink(value: Route.country(c.id)) {
                FocusCountryCard(country: c, mastery: progress.mastery(of: c))
            }
            .cuPressable()
        }
    }

    // MARK: Continue

    /// The one section that runs to both screen edges, so it is laid out at full width and the
    /// gutter is carried by its header and by the row of cards instead.
    private var continueSection: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Pick up where you left off").cuGutter()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CU.S.sm) {
                    ForEach(recentCountries) { c in
                        NavigationLink(value: Route.country(c.id)) {
                            MiniCountryCard(country: c, mastery: progress.mastery(of: c))
                        }
                        .cuPressable()
                    }
                }
                .padding(.horizontal, CU.S.gutter)
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: Country of the day

    private func countryOfTheDaySection(_ c: Country) -> some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Destination of the day", subtitle: c.tagline)
            NavigationLink(value: Route.country(c.id)) {
                CountryHeroCard(country: c, mastery: progress.mastery(of: c))
            }
            .cuPressable()
        }
    }

    // MARK: Essentials

    private var essentialsSection: some View {
        let source = focusCountry ?? dailyCountry
        let rules: [(Country, Rule)] = {
            guard let source else { return [] }
            return source.essentialRules.prefix(3).map { (source, $0) }
        }()

        // The gutter goes inside the condition so an absent section stays truly empty and the
        // column does not space around it.
        return Group {
            if let source, !rules.isEmpty {
                VStack(alignment: .leading, spacing: CU.S.sm) {
                    SectionHeader(title: "Don't get this wrong", subtitle: "Essentials for \(source.name)")
                    VStack(spacing: CU.S.xs) {
                        ForEach(rules, id: \.1.id) { _, rule in
                            EssentialRow(rule: rule, tint: source.palette.primary)
                        }
                    }
                }
                .cuGutter()
            }
        }
    }

    private var exploreNudge: some View {
        NavigationLink(value: Route.ruleSearch) {
            HStack(spacing: CU.S.sm) {
                Image(systemName: "text.magnifyingglass")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(CU.C.brand)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(CU.C.brandSoft))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Look something up").font(.cuSubhead).foregroundStyle(CU.C.text)
                    Text("Search every rule across \(content.countries.count) destinations")
                        .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(CU.C.textFaint)
            }
            .padding(CU.S.md)
            .cuCard(radius: CU.R.md)
        }
        .cuPressable()
    }
}

// MARK: - Cards

struct FocusCountryCard: View {
    let country: Country
    let mastery: Double

    /// Reflects what the user has actually done, not just modelled recall.
    private var masteryLabel: String {
        if mastery >= 0.8 { return "Strong recall" }
        if mastery > 0 { return "In progress" }
        return "Ready when you are"
    }

    var body: some View {
        let p = country.palette
        return VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                p.heroRich
                    .frame(height: 132)
                    .overlay(alignment: .topTrailing) {
                        FlagView(id: country.id, width: 108, corner: 12, shadow: true)
                            .rotationEffect(.degrees(8))
                            .offset(x: 16, y: -14)
                            .opacity(0.95)
                    }
                    .clipped()

                VStack(alignment: .leading, spacing: 3) {
                    Text(country.name)
                        .font(.system(size: 27, weight: .heavy, design: .rounded))
                        .foregroundStyle(p.onPrimary)
                    Text(country.tagline)
                        .font(.cuCaption)
                        .foregroundStyle(p.onPrimary.opacity(0.9))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CU.S.md)
                .frame(maxWidth: 250, alignment: .leading)
            }

            HStack(spacing: CU.S.md) {
                ProgressRing(progress: mastery, size: 40, lineWidth: 5, tint: p.primary)
                    .overlay(Text("\(Int(mastery * 100))").font(.cuStat(12)).foregroundStyle(CU.C.text))
                VStack(alignment: .leading, spacing: 1) {
                    Text(masteryLabel)
                        .font(.cuLabel).foregroundStyle(CU.C.text)
                    Text("\(country.ruleCount) rules · \(country.validQuiz.count) questions")
                        .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                }
                Spacer(minLength: 0)
                Text("Open").font(.cuLabel).foregroundStyle(p.primary)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(p.primary)
            }
            .padding(CU.S.md)
        }
        .background(CU.C.surface)
        .clipShape(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).strokeBorder(CU.C.stroke, lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 20, y: 10)
    }
}

struct CountryHeroCard: View {
    let country: Country
    let mastery: Double

    var body: some View {
        let p = country.palette
        return ZStack(alignment: .bottomLeading) {
            p.hero
            LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .center, endPoint: .bottom)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(country.name)
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text(country.capital + " · " + country.region)
                        .font(.cuCaption).foregroundStyle(.white.opacity(0.85))
                }
                Spacer(minLength: 0)
                FlagView(id: country.id, width: 62, corner: 9, shadow: true)
            }
            .padding(CU.S.md)
        }
        .frame(height: 140)
        .clipShape(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous))
        .shadow(color: p.primary.opacity(0.3), radius: 18, y: 9)
    }
}

struct MiniCountryCard: View {
    let country: Country
    let mastery: Double

    var body: some View {
        let p = country.palette
        return VStack(alignment: .leading, spacing: CU.S.xs) {
            FlagView(id: country.id, width: 108, corner: 10)
            Text(country.name)
                .font(.cuLabel).foregroundStyle(CU.C.text)
                .lineLimit(1)
            HStack(spacing: 5) {
                ProgressRing(progress: mastery, size: 16, lineWidth: 3, tint: p.primary)
                Text("\(Int(mastery * 100))%").font(.cuMicro).foregroundStyle(CU.C.textFaint)
            }
        }
        .padding(10)
        .frame(width: 128)
        .cuCard(radius: CU.R.md)
    }
}

struct EssentialRow: View {
    let rule: Rule
    var tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(CU.C.coral)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(rule.title).font(.cuSubhead).foregroundStyle(CU.C.text)
                Text(rule.dontDo.isEmpty ? rule.body : rule.dontDo)
                    .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.md)
    }
}

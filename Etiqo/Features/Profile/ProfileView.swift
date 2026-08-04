import SwiftUI

// MARK: - Profile
//
// The identity page. Pushed from Today's nav bar, so it is a normal stack screen.
// Everything here is derived from what the stores already know, nothing is stored twice.

struct ProfileView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    @State private var homeDraft: String?
    @State private var focusDraft: String?
    @State private var showHomePicker = false
    @State private var showFocusPicker = false

    var body: some View {
        // The gutter sits on each section rather than on the column, because the badge carousel
        // below has to reach both screen edges. Insetting the column and then cancelling that
        // inset with negative padding makes the carousel wider than the column it lives in, and a
        // child wider than the column is what lets the page itself be dragged sideways.
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.xl) {
                identityCard.cuGutter()
                statsSection.cuGutter()
                weekSection.cuGutter()
                activitySection.cuGutter()
                badgesSection
                passportRow.cuGutter()
                destinationsCard.cuGutter()

                Color.clear.frame(height: 8)
            }
            .padding(.top, CU.S.sm)
        }
        .background(CU.C.surface0)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showHomePicker) {
            ProfileCountryChoiceSheet(
                title: "Home country",
                hint: "We use this to show you how far each destination sits from what you're used to.",
                selection: $homeDraft
            ) {
                progress.setHome(homeDraft)
            }
        }
        .sheet(isPresented: $showFocusPicker) {
            ProfileCountryChoiceSheet(
                title: "Focus destination",
                hint: "The destination Today keeps front and centre. Change it whenever your plans do.",
                selection: $focusDraft
            ) {
                progress.setFocus(focusDraft)
            }
        }
    }

    // MARK: Derived

    private var countryStates: [CountryProgress] { Array(progress.data.countries.values) }
    private var stampedCount: Int { countryStates.filter { $0.stampedAt != nil }.count }
    private var sealedCount: Int { countryStates.filter { $0.sealedAt != nil }.count }
    private var rulesReadCount: Int { countryStates.reduce(0) { $0 + $1.rulesRead.count } }
    private var phrasesLearnedCount: Int { countryStates.reduce(0) { $0 + $1.phrasesLearned.count } }

    private var homeCountry: Country? { progress.data.homeCountryId.flatMap { content.country($0) } }
    private var focusCountry: Country? { progress.data.focusCountryId.flatMap { content.country($0) } }

    private var earnedBadges: [(badge: Badge, date: Date)] {
        Badge.all
            .compactMap { b in progress.data.badges[b.id].map { (badge: b, date: $0) } }
            .sorted { $0.date > $1.date }
    }

    private var accuracyText: String {
        guard progress.data.totalAnswered > 0 else { return ", " }
        return "\(Int((progress.data.accuracy * 100).rounded()))%"
    }

    // MARK: Identity

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            HStack(spacing: CU.S.md) {
                ZStack {
                    Circle().fill(CU.C.goldTint)
                    Circle().strokeBorder(CU.C.gold.opacity(0.40), lineWidth: 1)
                    Image(systemName: progress.rank.symbol)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(CU.C.gold)
                }
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("TRAVELLER RANK")
                        .font(.cuMicro)
                        .tracking(1.2)
                        .foregroundStyle(CU.C.textFaint)
                    Text(progress.rank.title)
                        .font(.cuTitle)
                        .foregroundStyle(CU.C.text)
                    Text(memberSinceLine)
                        .font(.cuCaption)
                        .foregroundStyle(CU.C.textFaint)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Traveller rank: \(progress.rank.title). \(memberSinceLine)")

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Level \(progress.level)")
                        .font(.cuLabel)
                        .foregroundStyle(CU.C.text)
                    Spacer(minLength: CU.S.xs)
                    Text(levelLine)
                        .font(.cuCaption)
                        .foregroundStyle(CU.C.textSoft)
                        .multilineTextAlignment(.trailing)
                }
                XPBar(progress: progress.levelProgress)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Level \(progress.level). \(levelLine)")

            if let line = nextRankLine {
                HStack(spacing: 7) {
                    Image(systemName: "arrow.up.right.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(CU.C.brand)
                    Text(line)
                        .font(.cuCaption)
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CU.S.sm)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(CU.C.brandTint)
                )
            }
        }
        .padding(CU.S.md)
        .cuCard()
        .cuScrollReveal()
    }

    private var levelLine: String {
        guard progress.level < Levels.cap else { return "Level \(Levels.cap), the top of the ladder" }
        let into = Levels.milesIntoLevel(progress.data.miles)
        let span = Levels.milesForLevelSpan(progress.data.miles)
        return "\(into) / \(span) miles to level \(progress.level + 1)"
    }

    private var memberSinceLine: String {
        guard let first = progress.data.history.map(\.day).min() else {
            return "Your first miles are still ahead of you"
        }
        let date = DayIndex.date(from: first)
        return "Travelling with Etiqo since \(date.formatted(.dateTime.month(.abbreviated).year()))"
    }

    private var nextRankLine: String? {
        guard let next = TravellerRank.next(after: progress.rank) else { return nil }
        let stampsToGo = max(0, next.stampsNeeded - progress.stampedIds.count)
        let regionsToGo = max(0, next.regionsNeeded - progress.regionsCovered.count)
        var parts: [String] = []
        if stampsToGo > 0 { parts.append("\(stampsToGo) more stamp\(stampsToGo == 1 ? "" : "s")") }
        if regionsToGo > 0 { parts.append("\(regionsToGo) more continent\(regionsToGo == 1 ? "" : "s")") }
        guard !parts.isEmpty else { return "\(next.title) is within reach, finish a destination to claim it." }
        return "\(parts.joined(separator: " and ")) to reach \(next.title)."
    }

    // MARK: Stats

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "The numbers", subtitle: nil)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: CU.S.sm),
                                GridItem(.flexible(), spacing: CU.S.sm)],
                      spacing: CU.S.sm) {
                StatTile(value: progress.data.miles.formatted(), label: "Miles",
                         symbol: "airplane", tint: CU.C.brand,
                         hint: "Earned by reading rules and answering questions.")
                StatTile(value: "\(stampedCount)", label: "Stamped",
                         symbol: "checkmark.seal.fill", tint: CU.C.jade,
                         hint: "You finished all 8 modules and passed the quiz.")
                StatTile(value: "\(sealedCount)", label: "Sealed",
                         symbol: "seal.fill", tint: CU.C.gold,
                         hint: "You still remembered it two weeks later.")
                StatTile(value: "\(progress.data.currentStreak)", label: "Day streak",
                         symbol: "flame.fill", tint: CU.C.coral,
                         hint: "Days in a row you've learned something.")
                StatTile(value: "\(progress.data.bestCombo)", label: "Best run",
                         symbol: "bolt.fill", tint: CU.C.brand,
                         hint: "Most correct answers in a row.")
                StatTile(value: accuracyText, label: "Accuracy",
                         symbol: "target", tint: CU.C.jade,
                         hint: "Share of quiz questions you got right.")
                StatTile(value: rulesReadCount.formatted(), label: "Rules read",
                         symbol: "text.book.closed.fill", tint: CU.C.brand,
                         hint: "Customs you've worked through, across all destinations.")
                StatTile(value: phrasesLearnedCount.formatted(), label: "Phrases saved",
                         symbol: "text.bubble.fill", tint: CU.C.brand,
                         hint: "Phrases you've marked as learned in a Brief.")
            }
        }
        .cuScrollReveal()
    }

    // MARK: Week

    private var weekSection: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "This week")
            HStack(spacing: CU.S.md) {
                WeeklyRing(activeDays: progress.activeDaysThisWeek,
                           target: ProgressStore.weeklyTarget,
                           size: 58)
                VStack(alignment: .leading, spacing: 3) {
                    Text(weekHeadline)
                        .font(.cuSubhead)
                        .foregroundStyle(CU.C.text)
                    Text(weekDetail)
                        .font(.cuCallout)
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(CU.S.md)
            .cuCard()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("This week. \(progress.activeDaysThisWeek) of \(ProgressStore.weeklyTarget) days active. \(weekHeadline). \(weekDetail)")
        }
        .cuScrollReveal()
    }

    private var weekHeadline: String {
        let days = progress.activeDaysThisWeek
        let target = ProgressStore.weeklyTarget
        if days >= target { return "Ring complete" }
        if days == 0 { return "A fresh week" }
        return "\(days) of \(target) days in"
    }

    private var weekDetail: String {
        let days = progress.activeDaysThisWeek
        let target = ProgressStore.weeklyTarget
        let best = progress.data.longestStreak
        if days >= target {
            // The number on its own. It used to add "is still yours", which reassured against a
            // loss nobody had imagined, and a record you have to be told you still hold reads as
            // one somebody was thinking about taking.
            return best > 0
                ? "Anything else this week is a bonus. Your best is \(best) days."
                : "Anything else this week is a bonus."
        }
        if days == 0 {
            return "One question counts as a day. That's the whole bar."
        }
        let left = target - days
        return "\(left) more day\(left == 1 ? "" : "s") completes the ring. One question counts as a day."
    }

    // MARK: Activity

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Last 12 weeks", subtitle: "Miles earned, one square per day")
            ProfileActivityHeatmap(history: progress.data.history)
                .padding(CU.S.md)
                .cuCard()
        }
        .cuScrollReveal()
    }

    // MARK: Badges

    /// The one section that runs to both screen edges, so it is laid out at full width and the
    /// gutter is carried by its header and by the row of medallions instead.
    private var badgesSection: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Badges",
                              subtitle: "\(earnedBadges.count) of \(Badge.all.count) earned")
                NavigationLink(value: Route.badges) {
                    HStack(spacing: 3) {
                        Text("See all").font(.cuLabel)
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(CU.C.brand)
                }
                .accessibilityLabel("See all badges")
            }
            .cuGutter()

            if earnedBadges.isEmpty {
                EmptyStateView(
                    symbol: "rosette",
                    title: "None yet, and none to chase",
                    message: "Badges turn up on their own while you read, quiz and collect stamps. Have a look at what's out there."
                )
                .cuCard()
                .cuGutter()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CU.S.sm) {
                        ForEach(earnedBadges.prefix(8), id: \.badge.id) { item in
                            ProfileBadgeMedallion(badge: item.badge, earnedAt: item.date)
                        }
                    }
                    .padding(.horizontal, CU.S.gutter)
                    .padding(.vertical, 4)
                }
            }
        }
        .cuScrollReveal()
    }

    // MARK: Passport

    /// The passport used to be a tab. It reads better here, next to the rank and the badges it
    /// prints, than as a fifth surface competing with the ones you use while travelling.
    private var passportRow: some View {
        NavigationLink(value: Route.passport) {
            HStack(spacing: CU.S.sm) {
                rowIcon("book.closed.fill")
                VStack(alignment: .leading, spacing: 1) {
                    Text("Passport").font(.cuSubhead).foregroundStyle(CU.C.text)
                    Text(passportSubtitle)
                        .font(.cuCaption)
                        .foregroundStyle(CU.C.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(CU.C.textFaint)
            }
            .padding(CU.S.md)
            .contentShape(Rectangle())
        }
        .cuPressable()
        .cuCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Passport. \(passportSubtitle)")
        .accessibilityAddTraits(.isButton)
        .cuScrollReveal()
    }

    private var passportSubtitle: String {
        guard stampedCount > 0 else {
            return "Your travel document, waiting on its first stamp"
        }
        let stamps = "\(stampedCount) stamp\(stampedCount == 1 ? "" : "s")"
        guard sealedCount > 0 else {
            return "\(stamps) inked in, page by page"
        }
        return "\(stamps), \(sealedCount) sealed, bound like the real thing"
    }

    // MARK: Destinations + settings

    private var destinationsCard: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Your setup")
            VStack(spacing: 0) {
                countryRow(
                    title: "Home country",
                    subtitle: homeCountry?.name ?? "Not set",
                    symbol: "house.fill",
                    country: homeCountry
                ) {
                    homeDraft = progress.data.homeCountryId
                    showHomePicker = true
                }

                rowDivider

                countryRow(
                    title: "Focus destination",
                    subtitle: focusCountry?.name ?? "Not set",
                    symbol: "airplane.departure",
                    country: focusCountry
                ) {
                    focusDraft = progress.data.focusCountryId
                    showFocusPicker = true
                }

                rowDivider

                NavigationLink(value: Route.settings) {
                    HStack(spacing: CU.S.sm) {
                        rowIcon("gearshape.fill")
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Settings").font(.cuSubhead).foregroundStyle(CU.C.text)
                            Text("Reminders, haptics, sound and your data")
                                .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(CU.C.textFaint)
                    }
                    .padding(CU.S.md)
                    .contentShape(Rectangle())
                }
                .cuPressable()
            }
            .cuCard()
        }
        .cuScrollReveal()
    }

    private func countryRow(title: String, subtitle: String, symbol: String,
                            country: Country?, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: CU.S.sm) {
                rowIcon(symbol)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.cuSubhead).foregroundStyle(CU.C.text)
                    Text(subtitle).font(.cuCaption).foregroundStyle(CU.C.textFaint)
                }
                Spacer(minLength: 0)
                if let country {
                    FlagView(id: country.id, width: 34)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(CU.C.textFaint)
            }
            .padding(CU.S.md)
            .contentShape(Rectangle())
        }
        .cuPressable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(subtitle)")
        .accessibilityHint("Opens the \(title.lowercased()) picker")
        .accessibilityAddTraits(.isButton)
    }

    private func rowIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(CU.C.brand)
            .frame(width: 34, height: 34)
            .background(Circle().fill(CU.C.brandTint))
            .accessibilityHidden(true)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(CU.C.hairline)
            .frame(height: 1)
            .padding(.leading, CU.S.md + 34 + CU.S.sm)
    }
}

// MARK: - Recent badge medallion

private struct ProfileBadgeMedallion: View {
    let badge: Badge
    let earnedAt: Date

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                Circle().fill(badge.rarity.tint.opacity(0.14))
                Circle().strokeBorder(badge.rarity.tint.opacity(0.45), lineWidth: 1)
                Image(systemName: badge.symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(badge.rarity.tint)
            }
            .frame(width: 58, height: 58)

            Text(badge.title)
                .font(.cuMicro)
                .foregroundStyle(CU.C.text)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .frame(width: 78)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(badge.title). \(badge.rarity.label). Earned \(earnedAt.formatted(date: .abbreviated, time: .omitted)).")
    }
}

// MARK: - 12-week activity heatmap

private struct ProfileActivityHeatmap: View {
    let history: [DailyRecord]

    private let weeks = 12
    private let spacing: CGFloat = 3
    /// Width : height of the finished grid. Stays effectively constant across cell sizes.
    private let gridAspect: CGFloat = 273.0 / 158.0

    private var today: Int { DayIndex.today() }

    private var milesByDay: [Int: Int] {
        Dictionary(history.map { ($0.day, $0.miles) }, uniquingKeysWith: +)
    }

    /// 1 January 1970 was a Thursday, so this returns a Sunday-based weekday index.
    private func weekday(_ day: Int) -> Int { (((day + 4) % 7) + 7) % 7 }

    private var startDay: Int { today - weekday(today) - 7 * (weeks - 1) }

    private var daysCovered: Int { today - startDay + 1 }

    private var activeDays: Int {
        (startDay...today).filter { (milesByDay[$0] ?? 0) > 0 }.count
    }

    private var totalMiles: Int {
        (startDay...today).reduce(0) { $0 + (milesByDay[$1] ?? 0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            GeometryReader { geo in
                let cell = max(6, (geo.size.width - CGFloat(weeks - 1) * spacing) / CGFloat(weeks))
                VStack(spacing: spacing) {
                    ForEach(0..<7, id: \.self) { row in
                        HStack(spacing: spacing) {
                            ForEach(0..<weeks, id: \.self) { col in
                                let day = startDay + col * 7 + row
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(fill(for: day))
                                    .frame(width: cell, height: cell)
                            }
                        }
                    }
                }
                .frame(width: geo.size.width, alignment: .leading)
            }
            .aspectRatio(gridAspect, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(summary)

            HStack(spacing: 6) {
                Text(activeDays == 0 ? "Nothing here yet" : "\(activeDays) active day\(activeDays == 1 ? "" : "s")")
                    .font(.cuCaption)
                    .foregroundStyle(CU.C.textFaint)
                Spacer(minLength: CU.S.xs)
                Text("Less").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                ForEach(Array(steps.enumerated()), id: \.offset) { _, value in
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(swatch(value))
                        .frame(width: 11, height: 11)
                }
                Text("More").font(.cuMicro).foregroundStyle(CU.C.textFaint)
            }
            .accessibilityHidden(true)
        }
    }

    private var summary: String {
        guard activeDays > 0 else {
            return "Activity for the last 12 weeks. No days logged yet."
        }
        return "Activity for the last 12 weeks. Active on \(activeDays) of \(daysCovered) days, \(totalMiles) miles in total."
    }

    private let steps: [Double] = [0, 0.28, 0.5, 0.75, 1]

    private func swatch(_ value: Double) -> Color {
        value == 0 ? CU.C.surface2 : CU.C.jade.opacity(value)
    }

    private func fill(for day: Int) -> Color {
        guard day <= today else { return CU.C.surface2.opacity(0.35) }
        return swatch(intensity(milesByDay[day] ?? 0))
    }

    private func intensity(_ miles: Int) -> Double {
        switch miles {
        case ..<1:    return 0
        case 1..<20:  return 0.28
        case 20..<50: return 0.5
        case 50..<100: return 0.75
        default:      return 1
        }
    }
}

// MARK: - Country picker sheet

private struct ProfileCountryChoiceSheet: View {
    @Environment(ContentStore.self) private var content
    @Environment(\.dismiss) private var dismiss

    let title: String
    let hint: String
    @Binding var selection: String?
    let onSave: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                if content.countries.isEmpty {
                    EmptyStateView(
                        symbol: "globe.desk",
                        title: "The library is still landing",
                        message: "Give it a second and open this again, all 200 destinations live inside the app."
                    )
                } else {
                    VStack(alignment: .leading, spacing: CU.S.sm) {
                        Text(hint)
                            .font(.cuCallout)
                            .foregroundStyle(CU.C.textSoft)
                            .fixedSize(horizontal: false, vertical: true)
                            .cuGutter()
                            .padding(.top, CU.S.xs)

                        CountryPickerList(selection: $selection)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CU.C.surface0)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(CU.C.textSoft)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Haptics.success()
                        onSave()
                        dismiss()
                    }
                    .font(.cuLabel)
                    .foregroundStyle(CU.C.brand)
                }
            }
        }
    }
}

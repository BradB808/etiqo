import SwiftUI

// MARK: - Cover inks
//
// The passport cover is always dark, whatever the system appearance, so it uses fixed
// inks rather than the adaptive tokens — foil has to read as foil on violet in both schemes.
private enum PassportInk {
    static let foil       = Color(hex: "#E9C766")   // CU.C.gold, dark-scheme value
    static let foilBright = Color(hex: "#F7E3B0")
    static let jade       = Color(hex: "#35D6BE")   // CU.C.jade, dark-scheme value
    static let paper      = Color(hex: "#F8F5F2")
}

// MARK: - Passport

struct PassportView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    // MARK: Derived

    private var stampedSet: Set<String> { Set(progress.stampedIds) }
    private var sealedSet: Set<String> { Set(progress.sealedIds) }

    private var stampCount: Int { progress.stampedIds.count }
    private var sealedCount: Int { progress.sealedIds.count }
    private var regionCount: Int { progress.regionsCovered.count }
    private var regionTotal: Int { ContentStore.continentOrder.count }
    private var totalCountries: Int { content.countries.count }

    /// Every stamped country, most recent first, paired with the day it was earned.
    private var recentStamps: [(country: Country, date: Date)] {
        progress.data.countries
            .compactMap { (id, p) -> (Country, Date)? in
                guard let earned = p.stampedAt, let c = content.country(id) else { return nil }
                return (c, earned)
            }
            .sorted { $0.1 > $1.1 }
            .prefix(10)
            .map { (country: $0.0, date: $0.1) }
    }

    /// The country we nudge a brand-new traveller toward — a deep-tier one, rotating daily.
    private var suggestion: Country? {
        let pool = content.featured.isEmpty ? content.countries : content.featured
        guard !pool.isEmpty else { return nil }
        return content.countryOfTheDay(for: DayIndex.today()) ?? pool.first
    }

    // MARK: Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.xl) {
                PassportCoverCard(
                    rank: progress.rank,
                    stamps: stampCount,
                    sealed: sealedCount,
                    regions: regionCount,
                    regionTotal: regionTotal,
                    total: totalCountries
                )
                .cuScrollReveal()

                rankSection

                if stampCount == 0 {
                    emptyCollection
                } else {
                    coverageSection
                    recentSection
                    previewSection
                }

                Color.clear.frame(height: CU.S.xs)
            }
            .cuGutter()
            .padding(.top, CU.S.xs)
        }
        .background(CU.C.surface0)
        .navigationTitle("Passport")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.badges) {
                    Image(systemName: "rosette")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(CU.C.text)
                }
                .accessibilityLabel("Badges")
            }
        }
        .etiqoDestinations()
    }

    // MARK: Rank progress

    @ViewBuilder
    private var rankSection: some View {
        if let next = TravellerRank.next(after: progress.rank) {
            PassportNextRankCard(next: next, stamps: stampCount, regions: regionCount)
        } else {
            HStack(spacing: CU.S.sm) {
                Image(systemName: progress.rank.symbol)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(CU.C.gold)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(CU.C.goldTint))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Top of the ladder")
                        .font(.cuSubhead).foregroundStyle(CU.C.text)
                    Text("Ambassador. There is no higher class, now go and seal them.")
                        .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(CU.S.md)
            .cuCard(radius: CU.R.md)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: World coverage

    private var coverageSection: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "World coverage",
                          subtitle: "\(regionCount) of \(regionTotal) continents opened")
            VStack(spacing: CU.S.md) {
                ForEach(content.continents, id: \.self) { name in
                    let all = content.byContinent[name] ?? []
                    let stamped = all.filter { stampedSet.contains($0.id) }.count
                    let sealed = all.filter { sealedSet.contains($0.id) }.count
                    PassportCoverageRow(name: name, stamped: stamped, sealed: sealed, total: all.count)
                }
            }
            .padding(CU.S.md)
            .cuCard()
        }
        .cuScrollReveal()
    }

    // MARK: Recent stamps

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Recent stamps", subtitle: "Freshly inked")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CU.S.md) {
                    ForEach(recentStamps, id: \.country.id) { entry in
                        NavigationLink(value: Route.country(entry.country.id)) {
                            VStack(spacing: 7) {
                                PassportStamp(country: entry.country,
                                              state: progress.state(of: entry.country),
                                              size: 104)
                                Text(entry.date.formatted(.dateTime.day().month(.abbreviated)))
                                    .font(.cuMicro)
                                    .foregroundStyle(CU.C.textFaint)
                            }
                            .frame(width: 112)
                            .contentShape(Rectangle())
                        }
                        .cuPressable()
                        .accessibilityLabel("\(entry.country.name), \(progress.state(of: entry.country).label) on \(entry.date.formatted(.dateTime.day().month(.wide)))")
                    }
                }
                .padding(.horizontal, CU.S.gutter)
                .padding(.vertical, 6)
            }
            .padding(.horizontal, -CU.S.gutter)
        }
    }

    // MARK: Collection preview

    private var previewSection: some View {
        let shown = Array(recentStamps.prefix(6).map(\.country))
        let ghostCount = max(3, 9 - shown.count)
        let remaining = max(0, totalCountries - stampCount)

        return VStack(alignment: .leading, spacing: CU.S.md) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "The collection",
                              subtitle: "\(stampCount) of \(totalCountries) countries")
                NavigationLink(value: Route.stamps) {
                    HStack(spacing: 3) {
                        Text("See all")
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                    }
                    .font(.cuLabel)
                    .foregroundStyle(CU.C.brand)
                }
                .accessibilityLabel("See all stamps")
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CU.S.sm), count: 3),
                      spacing: CU.S.md) {
                ForEach(shown) { c in
                    NavigationLink(value: Route.country(c.id)) {
                        PassportStamp(country: c, state: progress.state(of: c), size: 92)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .cuPressable()
                }
                ForEach(0..<ghostCount, id: \.self) { _ in
                    EmptyStampSlot(size: 92)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
            }

            if remaining > 0 {
                Text("\(remaining) more waiting to be earned.")
                    .font(.cuCaption)
                    .foregroundStyle(CU.C.textFaint)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(CU.S.md)
        .cuCard()
        .cuScrollReveal()
    }

    // MARK: Empty

    private var emptyCollection: some View {
        VStack(spacing: CU.S.md) {
            HStack(spacing: CU.S.sm) {
                ForEach(0..<4, id: \.self) { _ in
                    EmptyStampSlot(size: 72)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)

            EmptyStateView(
                symbol: "book.closed",
                title: "Blank pages, for now",
                message: "Work through a country's eight modules, then score 70% or better on its quiz. That's a stamp, and once it's in the book, it stays."
            )
            .padding(.top, -CU.S.md)

            if let pick = suggestion {
                NavigationLink(value: Route.country(pick.id)) {
                    HStack(spacing: CU.S.sm) {
                        FlagView(id: pick.id, width: 46, corner: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Start with \(pick.name)")
                                .font(.cuSubhead).foregroundStyle(CU.C.text)
                            Text(pick.tagline)
                                .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(CU.C.textFaint)
                    }
                    .padding(CU.S.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cuCard(radius: CU.R.md, fill: CU.C.brandTint, stroke: CU.C.brand.opacity(0.22))
                    .contentShape(Rectangle())
                }
                .cuPressable()
                .accessibilityLabel("Start with \(pick.name). \(pick.tagline)")
            }
        }
    }
}

// MARK: - Cover

private struct PassportCoverCard: View {
    let rank: TravellerRank
    let stamps: Int
    let sealed: Int
    let regions: Int
    let regionTotal: Int
    let total: Int

    private var fill: Double {
        total > 0 ? min(1, Double(stamps) / Double(total)) : 0
    }

    private var foilFill: LinearGradient {
        LinearGradient(colors: [PassportInk.foilBright, PassportInk.foil],
                       startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.lg) {
            eyebrow
            insigniaRow
            countRow
            statsRow
        }
        .padding(CU.S.lg)
        .background(cover)
        .clipShape(RoundedRectangle(cornerRadius: CU.R.xl, style: .continuous))
        .overlay(
            // Embossed edge: light catches the top-left, the bottom-right falls away.
            RoundedRectangle(cornerRadius: CU.R.xl, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [PassportInk.foil.opacity(0.55), PassportInk.foil.opacity(0.08)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: CU.R.xl - 3, style: .continuous)
                .strokeBorder(PassportInk.foil.opacity(0.16), lineWidth: 0.6)
                .padding(5)
        )
        .shadow(color: CU.C.brandDeep.opacity(0.45), radius: 24, y: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Traveller rank \(rank.title). \(stamps) of \(total) countries stamped, \(sealed) sealed, \(regions) of \(regionTotal) continents covered.")
    }

    // MARK: Pieces

    private var eyebrow: some View {
        HStack {
            Text("ETIQO")
                .font(.cuMicro).tracking(3.0)
                .foregroundStyle(foilFill)
            Spacer(minLength: CU.S.sm)
            Text("TRAVEL DOCUMENT")
                .font(.cuMicro).tracking(1.8)
                .foregroundStyle(PassportInk.paper.opacity(0.5))
        }
    }

    private var insigniaRow: some View {
        HStack(alignment: .center, spacing: CU.S.md) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [PassportInk.foil.opacity(0.30), PassportInk.foil.opacity(0.04)],
                                         center: .topLeading, startRadius: 2, endRadius: 74))
                Circle()
                    .strokeBorder(
                        LinearGradient(colors: [PassportInk.foilBright.opacity(0.9), PassportInk.foil.opacity(0.25)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.4
                    )
                Circle()
                    .strokeBorder(PassportInk.foil.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    .padding(6)
                Image(systemName: rank.symbol)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(foilFill)
            }
            .frame(width: 70, height: 70)

            VStack(alignment: .leading, spacing: 3) {
                Text("CLASS")
                    .font(.cuMicro).tracking(1.4)
                    .foregroundStyle(PassportInk.paper.opacity(0.5))
                Text(rank.title)
                    .font(.system(size: 27, weight: .heavy, design: .rounded))
                    .foregroundStyle(foilFill)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(subtitle)
                    .font(.cuCaption)
                    .foregroundStyle(PassportInk.paper.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var subtitle: String {
        if stamps == 0 { return "Every passport starts this way." }
        let countries = stamps == 1 ? "1 country" : "\(stamps) countries"
        let places = regions == 1 ? "1 continent" : "\(regions) continents"
        return "\(countries) across \(places)"
    }

    private var countRow: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(stamps)")
                    .font(.cuStat(36))
                    .foregroundStyle(PassportInk.paper)
                Text("/ \(total)")
                    .font(.cuStat(15))
                    .foregroundStyle(PassportInk.paper.opacity(0.5))
                Spacer(minLength: CU.S.sm)
                Text("STAMPED")
                    .font(.cuMicro).tracking(1.6)
                    .foregroundStyle(PassportInk.paper.opacity(0.45))
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(PassportInk.paper.opacity(0.14))
                    Capsule()
                        .fill(LinearGradient(colors: [PassportInk.jade.opacity(0.8), PassportInk.jade],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: fill > 0 ? max(6, geo.size.width * fill) : 0)
                        .cuAnimation(CU.A.smooth, value: fill)
                }
            }
            .frame(height: 4)
        }
    }

    private var statsRow: some View {
        HStack(spacing: 0) {
            coverStat("checkmark.seal.fill", "\(stamps)", "Stamps", PassportInk.paper)
            rule
            coverStat("seal.fill", "\(sealed)", "Sealed", PassportInk.foil)
            rule
            coverStat("globe.europe.africa.fill", "\(regions)/\(regionTotal)", "Continents", PassportInk.paper)
        }
        .padding(.top, 2)
    }

    private var rule: some View {
        Rectangle()
            .fill(PassportInk.paper.opacity(0.14))
            .frame(width: 1, height: 34)
    }

    private func coverStat(_ symbol: String, _ value: String, _ label: String, _ tint: Color) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(tint.opacity(0.85))
                Text(value)
                    .font(.cuStat(18))
                    .foregroundStyle(tint)
            }
            Text(label.uppercased())
                .font(.cuMicro).tracking(0.9)
                .foregroundStyle(PassportInk.paper.opacity(0.45))
        }
        .frame(maxWidth: .infinity)
    }

    private var cover: some View {
        ZStack {
            LinearGradient(colors: [CU.C.brandMid.opacity(0.9), CU.C.brandDeep, Color(hex: "#241009")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)

            RadialGradient(colors: [PassportInk.foil.opacity(0.16), .clear],
                           center: .topTrailing, startRadius: 6, endRadius: 300)

            // Guilloché line-work — the security-print texture that makes it read as an object.
            GuillocheRosette(petals: 13)
                .stroke(PassportInk.foil.opacity(0.14), lineWidth: 0.5)
                .frame(width: 300, height: 300)
                .offset(x: 118, y: 66)

            GuillocheRosette(petals: 9, innerRatio: 0.42)
                .stroke(PassportInk.paper.opacity(0.05), lineWidth: 0.5)
                .frame(width: 190, height: 190)
                .offset(x: -128, y: -58)

            LinearGradient(colors: [.clear, .black.opacity(0.28)], startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
    }
}

/// Spirograph rosette used as the cover's security print.
private struct GuillocheRosette: Shape {
    var petals: Int = 12
    var innerRatio: CGFloat = 0.34

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = max(1, petals)
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let ring = radius * (1 - innerRatio)

        for i in 0..<count {
            let angle = (Double(i) / Double(count)) * 2 * .pi
            let cx = centre.x + radius * innerRatio * CGFloat(cos(angle))
            let cy = centre.y + radius * innerRatio * CGFloat(sin(angle))
            path.addEllipse(in: CGRect(x: cx - ring, y: cy - ring, width: ring * 2, height: ring * 2))
        }
        path.addEllipse(in: CGRect(x: centre.x - radius * 0.44, y: centre.y - radius * 0.44,
                                   width: radius * 0.88, height: radius * 0.88))
        return path
    }
}

// MARK: - Next rank

private struct PassportNextRankCard: View {
    let next: TravellerRank
    let stamps: Int
    let regions: Int

    private var stampsShort: Int { max(0, next.stampsNeeded - stamps) }
    private var regionsShort: Int { max(0, next.regionsNeeded - regions) }

    private var fraction: Double {
        let s = next.stampsNeeded > 0 ? min(1, Double(stamps) / Double(next.stampsNeeded)) : 1
        let r = next.regionsNeeded > 0 ? min(1, Double(regions) / Double(next.regionsNeeded)) : 1
        return min(s, r)
    }

    private var line: String {
        let stampWord = stampsShort == 1 ? "stamp" : "stamps"
        switch (stampsShort, regionsShort) {
        case (0, 0):
            return "Everything's in place, \(next.title) lands with your next stamp."
        case (let s, 0):
            return "\(s) more \(stampWord) and the \(next.title) insignia is yours."
        case (0, let r):
            return r == 1
                ? "Stamp a country on one new continent and you're a \(next.title)."
                : "Stamp countries on \(r) more continents and you're a \(next.title)."
        default:
            return regionsShort == 1
                ? "\(stampsShort) more \(stampWord), one of them on a new continent, and you're a \(next.title)."
                : "\(stampsShort) more \(stampWord), spread over \(regionsShort) new continents, and you're a \(next.title)."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            HStack(spacing: CU.S.sm) {
                Image(systemName: next.symbol)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(CU.C.gold)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(CU.C.goldTint))
                    .overlay(Circle().strokeBorder(CU.C.gold.opacity(0.28), lineWidth: 1))

                VStack(alignment: .leading, spacing: 2) {
                    Text("NEXT CLASS")
                        .font(.cuMicro).tracking(1.2)
                        .foregroundStyle(CU.C.textFaint)
                    Text(next.title)
                        .font(.cuSubhead)
                        .foregroundStyle(CU.C.text)
                }
                Spacer(minLength: 0)
                Text("\(Int((fraction * 100).rounded()))%")
                    .font(.cuStat(17))
                    .foregroundStyle(CU.C.jade)
            }

            Text(line)
                .font(.cuCallout)
                .foregroundStyle(CU.C.textSoft)
                .fixedSize(horizontal: false, vertical: true)

            XPBar(
                progress: fraction,
                height: 8,
                tint: LinearGradient(colors: [CU.C.jade.opacity(0.7), CU.C.jade],
                                     startPoint: .leading, endPoint: .trailing)
            )
            .padding(.top, 2)

            HStack(spacing: CU.S.xs) {
                Chip(text: "Stamps \(min(stamps, next.stampsNeeded))/\(next.stampsNeeded)",
                     symbol: stampsShort == 0 ? "checkmark" : "checkmark.seal",
                     tint: stampsShort == 0 ? CU.C.jade : CU.C.textSoft,
                     background: stampsShort == 0 ? CU.C.jadeTint : CU.C.surface2)
                if next.regionsNeeded > 0 {
                    Chip(text: "Continents \(min(regions, next.regionsNeeded))/\(next.regionsNeeded)",
                         symbol: regionsShort == 0 ? "checkmark" : "globe.europe.africa",
                         tint: regionsShort == 0 ? CU.C.jade : CU.C.textSoft,
                         background: regionsShort == 0 ? CU.C.jadeTint : CU.C.surface2)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(CU.S.md)
        .cuCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Next class \(next.title), \(Int((fraction * 100).rounded()))% of the way there. \(line)")
    }
}

// MARK: - Continent coverage

private struct PassportCoverageRow: View {
    let name: String
    let stamped: Int
    let sealed: Int
    let total: Int

    private var fraction: Double {
        total > 0 ? min(1, Double(stamped) / Double(total)) : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: CU.S.xs) {
                Text(name)
                    .font(.cuLabel)
                    .foregroundStyle(CU.C.text)
                if sealed > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "seal.fill").font(.system(size: 9, weight: .bold))
                        Text("\(sealed)").font(.cuMicro)
                    }
                    .foregroundStyle(CU.C.gold)
                }
                Spacer(minLength: CU.S.xs)
                Text("\(stamped)/\(total)")
                    .font(.cuCaption)
                    .foregroundStyle(stamped > 0 ? CU.C.textSoft : CU.C.textFaint)
                    .monospacedDigit()
            }

            XPBar(
                progress: fraction,
                height: 7,
                tint: LinearGradient(colors: [CU.C.jade.opacity(0.65), CU.C.jade],
                                     startPoint: .leading, endPoint: .trailing)
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sealed > 0
            ? "\(name): \(stamped) of \(total) stamped, \(sealed) sealed"
            : "\(name): \(stamped) of \(total) stamped")
    }
}

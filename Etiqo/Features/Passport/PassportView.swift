import SwiftUI

// MARK: - Passport
//
// The passport is the one screen in the app that is an object rather than a document. It is a
// book you hold and turn, not a scroll of cards: a hard cover, a data page, endorsements, then
// a spread of inked entries, one leaf per continent.
//
// Everything on the printed pages uses PassportInk rather than the app's adaptive tokens. Paper
// is paper in both appearances, so adaptive text would come out white-on-ivory at night.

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

    /// The day the passport was issued: the first day with any recorded activity.
    private var issueDate: Date? {
        progress.data.history.map(\.day).min().map(DayIndex.date(from:))
    }

    private func stampDate(_ id: String) -> Date? {
        progress.data.countries[id]?.stampedAt
    }

    /// Every stamped country grouped by continent, in the app's continent order.
    private var entriesByContinent: [(continent: String, countries: [Country])] {
        content.continents.compactMap { name in
            let items = (content.byContinent[name] ?? [])
                .filter { stampedSet.contains($0.id) }
                .sorted { (stampDate($0.id) ?? .distantPast) < (stampDate($1.id) ?? .distantPast) }
            return items.isEmpty ? nil : (continent: name, countries: items)
        }
    }

    /// The country we nudge a brand-new traveller toward, rotating daily.
    private var suggestion: Country? {
        let pool = content.featured.isEmpty ? content.countries : content.featured
        guard !pool.isEmpty else { return nil }
        return content.countryOfTheDay(for: DayIndex.today()) ?? pool.first
    }

    // MARK: Leaves

    private enum Leaf: Identifiable {
        case cover
        case identity
        case endorsements
        case territories
        case entries(continent: String, countries: [Country], part: Int, parts: Int)
        case unstamped
        case visas

        var id: String {
            switch self {
            case .cover:        return "cover"
            case .identity:     return "identity"
            case .endorsements: return "endorsements"
            case .territories:  return "territories"
            case .unstamped:    return "unstamped"
            case .visas:        return "visas"
            case .entries(let c, _, let part, _): return "entries-\(c)-\(part)"
            }
        }

        var title: String {
            switch self {
            case .cover:        return "Cover"
            case .identity:     return "Holder"
            case .endorsements: return "Endorsements"
            case .territories:  return "Territories"
            case .unstamped:    return "Entries"
            case .visas:        return "Awards"
            case .entries(let c, _, let part, let parts):
                return parts > 1 ? "\(c) \(part + 1)/\(parts)" : c
            }
        }
    }

    private var leaves: [Leaf] {
        var out: [Leaf] = [.cover, .identity, .endorsements]
        if stampCount == 0 {
            out.append(.unstamped)
        } else {
            out.append(.territories)
            for group in entriesByContinent {
                let pages = chunk(group.countries, 6)
                for (i, page) in pages.enumerated() {
                    out.append(.entries(continent: group.continent, countries: page,
                                        part: i, parts: pages.count))
                }
            }
        }
        out.append(.visas)
        return out
    }

    private func chunk<T>(_ items: [T], _ n: Int) -> [[T]] {
        stride(from: 0, to: items.count, by: n).map { Array(items[$0..<min($0 + n, items.count)]) }
    }

    // MARK: Body

    var body: some View {
        let pages = leaves

        return GeometryReader { geo in
            let size = bookSize(in: geo.size)
            PageTurner(pageCount: pages.count, size: size) { i in
                leafView(pages[min(i, pages.count - 1)], folio: i)
            } controls: { c in
                controlBar(c, pages: pages)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(desk)
        .navigationTitle("Passport")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.badges) {
                    Image(systemName: "rosette")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(CU.C.text)
                }
                .accessibilityLabel("All badges")
            }
        }
        // No `etiqoDestinations()` here. The passport is always pushed now, so the stack that
        // pushed it has already registered Route, and a second registration in the same stack
        // is ignored with a runtime warning.
    }

    /// Passports are roughly 125 × 88mm. Keep that ratio, then shrink to whatever the phone
    /// actually has left after the nav bar, the control strip and the tab bar.
    private func bookSize(in available: CGSize) -> CGSize {
        let maxWidth = min(available.width - 40, 358)
        let maxHeight = available.height - 96
        let width = max(200, min(maxWidth, maxHeight / 1.42))
        return CGSize(width: width, height: width * 1.42)
    }

    /// The surface the book is lying on.
    private var desk: some View {
        ZStack {
            CU.C.surface0
            RadialGradient(colors: [CU.C.brand.opacity(0.10), .clear],
                           center: .top, startRadius: 20, endRadius: 460)
        }
        .ignoresSafeArea()
    }

    // MARK: Control strip

    private func controlBar(_ c: PageTurnControls, pages: [Leaf]) -> some View {
        HStack(spacing: CU.S.sm) {
            turnButton("chevron.left", "Previous page", enabled: c.canGoBack, action: c.back)

            Menu {
                ForEach(Array(pages.enumerated()), id: \.element.id) { index, leaf in
                    Button {
                        c.jump(index)
                    } label: {
                        Label(leaf.title, systemImage: index == c.index ? "checkmark" : "book.pages")
                    }
                }
            } label: {
                VStack(spacing: 1) {
                    Text(pages[min(c.index, pages.count - 1)].title)
                        .font(.cuLabel)
                        .foregroundStyle(CU.C.text)
                        .lineLimit(1)
                    Text("PAGE \(c.index + 1) OF \(c.count)")
                        .font(.cuMicro)
                        .tracking(1.0)
                        .foregroundStyle(CU.C.textFaint)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Contents. Page \(c.index + 1) of \(c.count)")

            turnButton("chevron.right", "Next page", enabled: c.canGoForward, action: c.forward)
        }
        .padding(.horizontal, CU.S.lg)
        .padding(.bottom, CU.S.xs)
    }

    private func turnButton(_ symbol: String, _ label: String,
                            enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(enabled ? CU.C.text : CU.C.textFaint.opacity(0.4))
                .frame(width: 42, height: 42)
                .background(Circle().fill(CU.C.surface2))
                .overlay(Circle().strokeBorder(CU.C.hairline, lineWidth: 1))
        }
        .disabled(!enabled)
        .cuPressable()
        .accessibilityLabel(label)
    }

    // MARK: Leaf routing

    @ViewBuilder
    private func leafView(_ leaf: Leaf, folio: Int) -> some View {
        switch leaf {
        case .cover:
            PassportCoverLeaf(rank: progress.rank, stamps: stampCount, total: totalCountries)

        case .identity:
            PassportPage {
                IdentityLeaf(rank: progress.rank,
                             level: progress.level,
                             stamps: stampCount,
                             sealed: sealedCount,
                             regions: regionCount,
                             regionTotal: regionTotal,
                             total: totalCountries,
                             issued: issueDate,
                             miles: progress.data.miles,
                             streak: progress.data.currentStreak,
                             phrases: progress.data.countries.values.reduce(0) { $0 + $1.phrasesLearned.count })
            }

        case .endorsements:
            PassportPage {
                EndorsementLeaf(rank: progress.rank,
                                next: TravellerRank.next(after: progress.rank),
                                stamps: stampCount,
                                regions: regionCount,
                                folio: folio)
            }

        case .territories:
            PassportPage {
                TerritoriesLeaf(rows: content.continents.map { name in
                    let all = content.byContinent[name] ?? []
                    return TerritoriesLeaf.Row(
                        name: name,
                        stamped: all.filter { stampedSet.contains($0.id) }.count,
                        sealed: all.filter { sealedSet.contains($0.id) }.count,
                        total: all.count
                    )
                }, folio: folio)
            }

        case .entries(let continent, let countries, let part, let parts):
            PassportPage {
                EntriesLeaf(continent: continent,
                            part: part,
                            parts: parts,
                            entries: countries.map {
                                EntriesLeaf.Entry(country: $0,
                                                  sealed: sealedSet.contains($0.id),
                                                  date: stampDate($0.id))
                            },
                            folio: folio)
            }

        case .unstamped:
            PassportPage {
                UnstampedLeaf(suggestion: suggestion, folio: folio)
            }

        case .visas:
            PassportPage {
                // Read the awarded record, not the live predicate. `checkBadges()` is what turns
                // a met condition into an award, and going straight to `isEarned` would show a
                // badge here that Profile and the badge list still consider unearned.
                AwardsLeaf(earned: Badge.all.filter { progress.hasBadge($0.id) },
                           total: Badge.all.count,
                           folio: folio)
            }
        }
    }
}

// MARK: - Cover

private struct PassportCoverLeaf: View {
    let rank: TravellerRank
    let stamps: Int
    let total: Int

    private var foil: LinearGradient {
        LinearGradient(colors: [PassportInk.foilBright, PassportInk.foil],
                       startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("ETIQO")
                .font(.system(size: 12, weight: .black, design: .rounded))
                .tracking(6)
                .foregroundStyle(foil)
                .padding(.top, 34)

            Spacer(minLength: 0)

            crest

            Text("PASSPORT")
                .font(.system(size: 25, weight: .heavy, design: .rounded))
                .tracking(4)
                .foregroundStyle(foil)
                .padding(.top, 20)

            Text("TRAVEL DOCUMENT")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(2.6)
                .foregroundStyle(PassportInk.coverText.opacity(0.45))
                .padding(.top, 6)

            Spacer(minLength: 0)

            VStack(spacing: 5) {
                Text(rank.title.uppercased())
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .tracking(2.4)
                    .foregroundStyle(PassportInk.coverText.opacity(0.82))
                Text(stamps == 0 ? "No entries yet" : "\(stamps) of \(total) destinations")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(PassportInk.coverText.opacity(0.42))
            }

            // The chip on a modern biometric passport, and the only hint about how to open it.
            HStack(spacing: 7) {
                Image(systemName: "dot.radiowaves.right")
                    .font(.system(size: 11, weight: .bold))
                Text("SWIPE TO OPEN")
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .tracking(1.8)
            }
            .foregroundStyle(PassportInk.foil.opacity(0.62))
            .padding(.top, 20)
            .padding(.bottom, 30)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(material)
        .clipShape(PassportPage<EmptyView>.shape)
        .overlay(
            PassportPage<EmptyView>.shape
                .strokeBorder(LinearGradient(colors: [PassportInk.foil.opacity(0.5),
                                                      PassportInk.foil.opacity(0.06)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing),
                              lineWidth: 1)
        )
        .overlay(
            // Inner blind-embossed rule, 5pt in from the edge, as on a real cover.
            PassportPage<EmptyView>.shape
                .strokeBorder(PassportInk.foil.opacity(0.16), lineWidth: 0.7)
                .padding(7)
        )
        .shadow(color: .black.opacity(0.42), radius: 22, x: 4, y: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Passport cover. Class \(rank.title). \(stamps) of \(total) destinations stamped. Swipe left to open.")
    }

    private var crest: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [PassportInk.foil.opacity(0.26), PassportInk.foil.opacity(0.03)],
                                     center: .topLeading, startRadius: 2, endRadius: 90))
            Circle()
                .strokeBorder(LinearGradient(colors: [PassportInk.foilBright.opacity(0.9),
                                                      PassportInk.foil.opacity(0.22)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing),
                              lineWidth: 1.5)
            Circle()
                .strokeBorder(PassportInk.foil.opacity(0.34), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                .padding(8)
            Image(systemName: rank.symbol)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(foil)
        }
        .frame(width: 104, height: 104)
    }

    private var material: some View {
        ZStack {
            LinearGradient(colors: [CU.C.brandMid.opacity(0.85), CU.C.brandDeep, Color(hex: "#1F0D06")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)

            RadialGradient(colors: [PassportInk.foil.opacity(0.14), .clear],
                           center: .topTrailing, startRadius: 6, endRadius: 320)

            GuillocheRosette(petals: 13)
                .stroke(PassportInk.foil.opacity(0.10), lineWidth: 0.5)
                .frame(width: 320, height: 320)
                .offset(x: 96, y: 130)

            GuillocheRosette(petals: 9, innerRatio: 0.42)
                .stroke(PassportInk.coverText.opacity(0.04), lineWidth: 0.5)
                .frame(width: 210, height: 210)
                .offset(x: -110, y: -150)

            LinearGradient(colors: [.clear, .black.opacity(0.3)], startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Data page

private struct IdentityLeaf: View {
    let rank: TravellerRank
    let level: Int
    let stamps: Int
    let sealed: Int
    let regions: Int
    let regionTotal: Int
    let total: Int
    let issued: Date?
    let miles: Int
    let streak: Int
    let phrases: Int

    /// Deterministic and derived only from progress. There is no personal data in this app and
    /// there is none printed here either.
    private var documentNumber: String {
        let day = issued.map { DayIndex.today($0) } ?? 0
        return "ETQ" + String(format: "%06d", (day % 900_000) + 100_000)
    }

    private var issuedText: String {
        guard let issued else { return "PENDING" }
        return issued.formatted(.dateTime.day(.twoDigits).month(.abbreviated).year()).uppercased()
    }

    var body: some View {
        PassportPageChrome(title: "Etiqo · Travel Document", subtitle: "Holder", folio: 1) {
            VStack(alignment: .leading, spacing: 13) {
                HStack(alignment: .top, spacing: 14) {
                    portrait
                    VStack(alignment: .leading, spacing: 9) {
                        field("TYPE / CODE", "P / ETQ")
                        field("DOCUMENT NO.", documentNumber)
                        field("CLASS", rank.title.uppercased())
                        field("LEVEL", "\(level)")
                    }
                    Spacer(minLength: 0)
                }

                Rectangle().fill(PassportInk.rule).frame(height: 1)

                HStack(alignment: .top, spacing: 0) {
                    stat("\(stamps)", "STAMPS")
                    divider
                    stat("\(sealed)", "SEALED")
                    divider
                    stat("\(regions)/\(regionTotal)", "REGIONS")
                    divider
                    stat("\(total)", "ISSUED FOR")
                }

                Rectangle().fill(PassportInk.rule).frame(height: 1)

                HStack(alignment: .top, spacing: 18) {
                    field("DATE OF ISSUE", issuedText)
                    field("MILES FLOWN", miles.formatted())
                    Spacer(minLength: 0)
                }

                observations

                Spacer(minLength: 0)

                mrz
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Holder page. Class \(rank.title), level \(level). \(stamps) stamps, \(sealed) sealed, \(regions) of \(regionTotal) regions. Issued \(issuedText).")
    }

    private var portrait: some View {
        ZStack {
            Rectangle().fill(PassportInk.ink.opacity(0.05))
            Rectangle().strokeBorder(PassportInk.ink.opacity(0.22), lineWidth: 1)
            // Security hatching behind the insignia, as on a printed portrait panel.
            GuillocheRosette(petals: 8, innerRatio: 0.4)
                .stroke(PassportInk.ink.opacity(0.10), lineWidth: 0.5)
                .frame(width: 96, height: 96)
            Image(systemName: rank.symbol)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(PassportInk.ink.opacity(0.72))
        }
        .frame(width: 82, height: 104)
    }

    private func field(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 7.5, weight: .bold, design: .rounded))
                .tracking(1.1)
                .foregroundStyle(PassportInk.inkFaint)
            Text(value)
                .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(PassportInk.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(PassportInk.ink)
            Text(label)
                .font(.system(size: 7, weight: .bold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(PassportInk.inkFaint)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle().fill(PassportInk.rule).frame(width: 1, height: 26)
    }

    /// Real data pages carry an observations panel. Ours holds the numbers that don't fit the
    /// stat strip, written out rather than abbreviated, on ruled lines that fill the sheet.
    private var observations: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("OBSERVATIONS")
                .font(.system(size: 7.5, weight: .bold, design: .rounded))
                .tracking(1.1)
                .foregroundStyle(PassportInk.inkFaint)
                .padding(.bottom, 5)

            observation("Day streak", streak == 0 ? "None running" : "\(streak) \(streak == 1 ? "day" : "days")")
            observation("Phrases saved", phrases == 0 ? "None yet" : phrases.formatted())
            observation("Seal check", sealed > 0 ? "Passed on \(sealed)" : "Two weeks after a stamp")

            // Blank ruled lines carry the page down to the machine-readable zone, the way an
            // unused observations panel does on a real document.
            ForEach(0..<3, id: \.self) { _ in
                Rectangle().fill(PassportInk.rule).frame(height: 1).padding(.top, 17)
            }
        }
    }

    private func observation(_ label: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(label)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(PassportInk.inkSoft)
                Spacer(minLength: 4)
                Text(value)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(PassportInk.ink.opacity(0.8))
            }
            Rectangle().fill(PassportInk.rule).frame(height: 1)
        }
        .padding(.top, 5)
    }

    /// The machine-readable zone. Two fixed-width lines is what makes a data page read as one.
    private var mrz: some View {
        let name = "TRAVELLER"
        let l1 = pad("P<ETQ\(slug(rank.title))<<\(name)", 40)
        let l2 = pad("\(documentNumber)<ETQ\(String(format: "%03d", min(999, stamps)))\(String(format: "%03d", min(999, sealed)))\(regions)", 40)

        return VStack(alignment: .leading, spacing: 3) {
            Text(l1)
            Text(l2)
        }
        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
        .tracking(0.4)
        .foregroundStyle(PassportInk.ink.opacity(0.72))
        .lineLimit(1)
        .minimumScaleFactor(0.55)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(PassportInk.rule).frame(height: 1) }
        .accessibilityHidden(true)
    }

    private func slug(_ s: String) -> String {
        s.uppercased().filter { $0.isLetter }
    }

    private func pad(_ s: String, _ n: Int) -> String {
        s.count >= n ? String(s.prefix(n)) : s + String(repeating: "<", count: n - s.count)
    }
}

// MARK: - Endorsements

private struct EndorsementLeaf: View {
    let rank: TravellerRank
    let next: TravellerRank?
    let stamps: Int
    let regions: Int
    let folio: Int

    private var stampsShort: Int { max(0, (next?.stampsNeeded ?? 0) - stamps) }
    private var regionsShort: Int { max(0, (next?.regionsNeeded ?? 0) - regions) }

    private var fraction: Double {
        guard let next else { return 1 }
        let s = next.stampsNeeded > 0 ? min(1, Double(stamps) / Double(next.stampsNeeded)) : 1
        let r = next.regionsNeeded > 0 ? min(1, Double(regions) / Double(next.regionsNeeded)) : 1
        return min(s, r)
    }

    private var line: String {
        guard let next else {
            return "Ambassador. There is no higher class, so go and seal what you have."
        }
        let word = stampsShort == 1 ? "stamp" : "stamps"
        switch (stampsShort, regionsShort) {
        case (0, 0):  return "Everything is in place. \(next.title) lands with your next stamp."
        case (let s, 0): return "\(s) more \(word) and the \(next.title) insignia is yours."
        case (0, let r): return r == 1
            ? "Stamp a destination on one new continent and you are a \(next.title)."
            : "Stamp destinations on \(r) more continents and you are a \(next.title)."
        default: return regionsShort == 1
            ? "\(stampsShort) more \(word), one on a new continent, and you are a \(next.title)."
            : "\(stampsShort) more \(word) across \(regionsShort) new continents, and you are a \(next.title)."
        }
    }

    var body: some View {
        PassportPageChrome(title: "Official endorsements", subtitle: "Class and standing", folio: folio) {
            VStack(alignment: .leading, spacing: 15) {
                HStack(spacing: 12) {
                    RubberStamp(text: rank.title.uppercased(),
                                caption: "CURRENT CLASS",
                                symbol: rank.symbol,
                                tint: Color(hex: "#8C6A12"),
                                rotation: -7)
                    Spacer(minLength: 0)
                }

                if let next {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("NEXT CLASS")
                            .font(.system(size: 7.5, weight: .bold, design: .rounded))
                            .tracking(1.1)
                            .foregroundStyle(PassportInk.inkFaint)

                        HStack(alignment: .firstTextBaseline) {
                            Text(next.title)
                                .font(.system(size: 19, weight: .heavy, design: .rounded))
                                .foregroundStyle(PassportInk.ink)
                            Spacer(minLength: 0)
                            Text("\(Int((fraction * 100).rounded()))%")
                                .font(.system(size: 15, weight: .heavy, design: .monospaced))
                                .foregroundStyle(PassportInk.ink.opacity(0.6))
                        }

                        InkBar(fraction: fraction)

                        Text(line)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundStyle(PassportInk.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 8) {
                            requirement("STAMPS", min(stamps, next.stampsNeeded), next.stampsNeeded)
                            if next.regionsNeeded > 0 {
                                requirement("REGIONS", min(regions, next.regionsNeeded), next.regionsNeeded)
                            }
                        }
                        .padding(.top, 2)
                    }
                } else {
                    Text(line)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(PassportInk.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ladder

                Spacer(minLength: 0)

                Text("Classes are earned by breadth, not by volume. A stamp on a new continent is worth more than a fifth one on a continent you already know.")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(PassportInk.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Endorsements. Current class \(rank.title). \(line)")
    }

    /// The whole ladder, printed. Seeing all ten classes is the point of an endorsements page,
    /// and it is what tells you the grind has an end.
    private var ladder: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("CLASSES")
                .font(.system(size: 7.5, weight: .bold, design: .rounded))
                .tracking(1.1)
                .foregroundStyle(PassportInk.inkFaint)
                .padding(.bottom, 4)

            ForEach(Array(TravellerRank.ladder.enumerated()), id: \.element.title) { _, r in
                let earned = stamps >= r.stampsNeeded && regions >= r.regionsNeeded
                let isCurrent = r.title == rank.title
                HStack(spacing: 7) {
                    Image(systemName: earned ? "checkmark.seal.fill" : "circle.dotted")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(earned ? Color(hex: "#8C6A12") : PassportInk.inkFaint.opacity(0.7))
                        .frame(width: 12)
                    Text(r.title)
                        .font(.system(size: 10.5, weight: isCurrent ? .black : .medium, design: .rounded))
                        .foregroundStyle(earned ? PassportInk.ink : PassportInk.inkFaint)
                    Spacer(minLength: 4)
                    Text(r.stampsNeeded == 0 ? "start" : "\(r.stampsNeeded) · \(r.regionsNeeded)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(PassportInk.inkFaint)
                }
                .padding(.vertical, 2.5)
                .background(alignment: .leading) {
                    if isCurrent {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color(hex: "#8C6A12").opacity(0.09))
                            .padding(.horizontal, -5)
                    }
                }
            }

            Text("STAMPS · CONTINENTS REQUIRED")
                .font(.system(size: 6.5, weight: .bold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(PassportInk.inkFaint.opacity(0.8))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 4)
        }
    }

    private func requirement(_ label: String, _ have: Int, _ need: Int) -> some View {
        let done = have >= need
        return HStack(spacing: 5) {
            Image(systemName: done ? "checkmark.seal.fill" : "circle.dotted")
                .font(.system(size: 9, weight: .bold))
            Text("\(label) \(have)/\(need)")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
        }
        .foregroundStyle(done ? Color(hex: "#0E7A5F") : PassportInk.inkSoft)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .overlay(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder((done ? Color(hex: "#0E7A5F") : PassportInk.inkFaint).opacity(0.4),
                              lineWidth: 1)
        )
    }
}

// MARK: - Territories

private struct TerritoriesLeaf: View {
    struct Row: Identifiable {
        let name: String
        let stamped: Int
        let sealed: Int
        let total: Int
        var id: String { name }
    }

    let rows: [Row]
    let folio: Int

    private var stamped: Int { rows.reduce(0) { $0 + $1.stamped } }
    private var total: Int { rows.reduce(0) { $0 + $1.total } }
    private var opened: Int { rows.filter { $0.stamped > 0 }.count }

    var body: some View {
        PassportPageChrome(title: "Territories", subtitle: "Where the book has been", folio: folio) {
            VStack(spacing: 11) {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(row.name)
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .foregroundStyle(row.stamped > 0 ? PassportInk.ink : PassportInk.inkFaint)
                            if row.sealed > 0 {
                                Image(systemName: "seal.fill")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(Color(hex: "#8C6A12"))
                                Text("\(row.sealed)")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(Color(hex: "#8C6A12"))
                            }
                            Spacer(minLength: 4)
                            Text("\(row.stamped)/\(row.total)")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(PassportInk.inkSoft)
                        }
                        InkBar(fraction: row.total > 0 ? Double(row.stamped) / Double(row.total) : 0)
                    }
                }

                Rectangle().fill(PassportInk.rule).frame(height: 1).padding(.top, 3)

                HStack(alignment: .firstTextBaseline) {
                    Text("TOTAL")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(PassportInk.inkFaint)
                    Spacer(minLength: 4)
                    Text("\(stamped) of \(total) · \(opened)/\(rows.count) continents")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(PassportInk.ink.opacity(0.75))
                }

                // Ruled to the foot of the sheet, as an official record page is.
                VStack(spacing: 17) {
                    ForEach(0..<9, id: \.self) { _ in
                        Rectangle().fill(PassportInk.rule).frame(height: 1)
                    }
                }
                .padding(.top, 6)

                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - Entries

private struct EntriesLeaf: View {
    struct Entry: Identifiable {
        let country: Country
        let sealed: Bool
        let date: Date?
        var id: String { country.id }
    }

    let continent: String
    let part: Int
    let parts: Int
    let entries: [Entry]
    let folio: Int

    private let columns = [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)]

    var body: some View {
        PassportPageChrome(
            title: "Entries and exits",
            subtitle: parts > 1 ? "\(continent) · sheet \(part + 1) of \(parts)" : continent,
            folio: folio
        ) {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(entries) { entry in
                    NavigationLink(value: Route.country(entry.country.id)) {
                        InkStamp(country: entry.country, sealed: entry.sealed, date: entry.date)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                // Keep the sheet's geometry stable so a half-full page still reads as a page.
                ForEach(0..<max(0, 6 - entries.count), id: \.self) { _ in
                    Color.clear.frame(height: 104)
                }
            }
        }
    }
}

/// A single inked entry. Real passport stamps are one colour of ink, so each country stamps in
/// its own flag's primary rather than in the app's palette.
private struct InkStamp: View {
    let country: Country
    let sealed: Bool
    let date: Date?

    private var ink: Color { sealed ? Color(hex: "#8C6A12") : country.palette.primary }

    /// Deterministic per country. Swift seeds String.hashValue per process, so hashing here
    /// would re-tilt every stamp on each launch: the same book would look different every time
    /// you opened it.
    private var tilt: Double {
        let h = country.id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 997 }
        return Double(h % 13) - 6
    }

    private var dateText: String {
        guard let date else { return "" }
        return date.formatted(.dateTime.day(.twoDigits).month(.abbreviated).year(.twoDigits)).uppercased()
    }

    var body: some View {
        ZStack {
            Circle().strokeBorder(ink.opacity(0.62), lineWidth: 2)
            Circle().strokeBorder(ink.opacity(0.34), lineWidth: 0.8).padding(5)

            VStack(spacing: 2) {
                Text(country.name.uppercased())
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .tracking(0.4)
                    .foregroundStyle(ink.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 10)

                FlagView(id: country.id, width: 30, corner: 3)
                    .opacity(0.92)

                Text(dateText)
                    .font(.system(size: 6.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(ink.opacity(0.7))

                Text(sealed ? "SEALED" : "ENTRY")
                    .font(.system(size: 6, weight: .black, design: .rounded))
                    .tracking(1.0)
                    .foregroundStyle(ink.opacity(0.6))
            }
        }
        .frame(width: 96, height: 96)
        .rotationEffect(.degrees(tilt))
        // Ink soaks unevenly into paper; a perfectly opaque stamp looks printed, not stamped.
        .opacity(0.94)
        .frame(height: 104)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(country.name), \(sealed ? "sealed" : "stamped")\(date == nil ? "" : " on \(dateText)")")
    }
}

// MARK: - Empty book

private struct UnstampedLeaf: View {
    let suggestion: Country?
    let folio: Int

    var body: some View {
        PassportPageChrome(title: "Entries and exits", subtitle: "No entries yet", folio: folio) {
            VStack(alignment: .leading, spacing: 14) {
                // Ruled, waiting lines. An empty passport page is not blank, it is ruled.
                VStack(spacing: 17) {
                    ForEach(0..<5, id: \.self) { _ in
                        Rectangle().fill(PassportInk.rule).frame(height: 1)
                    }
                }
                .padding(.top, 4)

                Text("Work through a destination's eight modules, then score 70% or better on its quiz. That is a stamp, and once it is in the book it stays.")
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundStyle(PassportInk.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)

                if let suggestion {
                    NavigationLink(value: Route.country(suggestion.id)) {
                        HStack(spacing: 10) {
                            FlagView(id: suggestion.id, width: 38, corner: 6)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Start with \(suggestion.name)")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(PassportInk.ink)
                                Text(suggestion.tagline)
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundStyle(PassportInk.inkSoft)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(PassportInk.inkFaint)
                        }
                        .padding(11)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(PassportInk.ink.opacity(0.2),
                                              style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                // An unused passport page is ruled, not blank. Carrying the rules to the foot of
                // the sheet is what makes it read as waiting rather than broken.
                VStack(spacing: 17) {
                    ForEach(0..<8, id: \.self) { _ in
                        Rectangle().fill(PassportInk.rule).frame(height: 1)
                    }
                }
                .padding(.top, 4)

                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - Awards

private struct AwardsLeaf: View {
    let earned: [Badge]
    let total: Int
    let folio: Int

    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        PassportPageChrome(title: "Awards and citations",
                           subtitle: "\(earned.count) of \(total) earned",
                           folio: folio) {
            VStack(alignment: .leading, spacing: 12) {
                if earned.isEmpty {
                    Text("Nothing certified yet. Badges are awarded for reading, remembering and coming back, and they land here as you earn them.")
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundStyle(PassportInk.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(earned.prefix(12)) { badge in
                            visa(badge)
                        }
                    }
                    if earned.count > 12 {
                        Text("and \(earned.count - 12) more")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundStyle(PassportInk.inkFaint)
                    }
                }

                Spacer(minLength: 0)

                NavigationLink(value: Route.badges) {
                    HStack(spacing: 5) {
                        Text("SEE ALL \(total) BADGES")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .tracking(1.2)
                        Image(systemName: "chevron.right").font(.system(size: 8, weight: .black))
                    }
                    .foregroundStyle(PassportInk.ink.opacity(0.7))
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(PassportInk.ink.opacity(0.25),
                                          style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// A visa sticker: rectangular, tinted, and stuck on slightly crooked.
    private func visa(_ badge: Badge) -> some View {
        let tint = rarityInk(badge.rarity)
        return HStack(spacing: 7) {
            Image(systemName: badge.symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
                .background(Circle().fill(tint.opacity(0.12)))
            Text(badge.title)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundStyle(PassportInk.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(tint.opacity(0.07)))
        .overlay(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1)
        )
        .rotationEffect(.degrees(Double(badge.id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 997 } % 5) - 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(badge.title). \(badge.detail)")
    }

    /// Paper-safe rarity inks. The app's adaptive rarity tints would invert on ivory at night.
    private func rarityInk(_ r: Badge.Rarity) -> Color {
        switch r {
        case .common:    return Color(hex: "#6A5C4C")
        case .rare:      return Color(hex: "#BC521F")
        case .epic:      return Color(hex: "#0E7A5F")
        case .legendary: return Color(hex: "#8C6A12")
        }
    }
}

// MARK: - Shared bits

/// A printed progress rule. Flat ink, no gradients: this is a page, not a dashboard.
private struct InkBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(PassportInk.ink.opacity(0.10))
                Capsule()
                    .fill(PassportInk.ink.opacity(0.55))
                    .frame(width: fraction > 0 ? max(4, geo.size.width * min(1, fraction)) : 0)
            }
        }
        .frame(height: 5)
    }
}

/// The rubber-stamped class mark on the endorsements page.
private struct RubberStamp: View {
    let text: String
    let caption: String
    let symbol: String
    let tint: Color
    let rotation: Double

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
            Text(text)
                .font(.system(size: 12, weight: .black, design: .rounded))
                .tracking(1.4)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(.system(size: 6.5, weight: .bold, design: .rounded))
                .tracking(1.0)
                .opacity(0.75)
        }
        .foregroundStyle(tint.opacity(0.8))
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(tint.opacity(0.65), lineWidth: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(tint.opacity(0.3), lineWidth: 0.8)
                .padding(3)
        )
        .rotationEffect(.degrees(rotation))
        .opacity(0.93)
    }
}

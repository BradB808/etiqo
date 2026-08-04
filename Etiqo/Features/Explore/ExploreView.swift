import SwiftUI

// MARK: - Explore
//
// The country browser. 200 destinations have to read as a world worth wandering, so the
// screen is built as: a live search, a filter rail, a strip of deep-dive countries, then
// every country grouped by continent.
//
// Performance note: all filtering, sorting and progress lookups happen exactly once per
// body pass inside `ExploreModel`. Cards receive flat value types and never touch a store,
// so scrolling 200 cells never re-runs a filter.
//
// That "once per body pass" is only cheap if body passes are rare, and typing made them
// anything but. The field drove the model directly, so every keystroke lowercased 200 country
// names in `ContentStore.search`, rebuilt an item for every survivor and re-sorted the lot,
// between one letter and the next. The search field is the one control that fires a state
// change per keypress, so it is the one that has to be damped. `RuleSearchView` already
// learned this and its comment says the same thing.

struct ExploreView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var query = ""
    /// What the model actually reads. Trails `query` by one short pause so a burst of typing
    /// costs one rebuild rather than one per letter.
    @State private var debouncedQuery = ""
    @State private var filter: ExploreFilter = .all
    @State private var sort: ExploreSort = .alphabetical

    /// Two columns normally; one at accessibility text sizes, where a 169pt card can't hold a sentence.
    private var columns: [GridItem] {
        typeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: CU.S.sm)]
            : [GridItem(.flexible(), spacing: CU.S.sm), GridItem(.flexible(), spacing: CU.S.sm)]
    }

    private var trimmedQuery: String { debouncedQuery }

    /// Clearing is not typing. The x button and "Clear" expect the list back at once, and waiting
    /// out a debounce there reads as the tap having missed.
    private var searchDebounce: Duration {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .zero : .milliseconds(180)
    }

    var body: some View {
        let model = ExploreModel(
            content: content,
            progressData: progress.data,
            query: trimmedQuery,
            filter: filter,
            sort: sort,
            now: Date(),
            day: DayIndex.today()
        )

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: CU.S.xl) {
                results(model)
                Color.clear.frame(height: CU.S.lg)
            }
            .padding(.top, CU.S.md)
        }
        .background(CU.C.surface0)
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("Explore")
        // Inline: the pinned search/filter inset collapses a large title into an empty band.
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .top, spacing: 0) { controls }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { sortMenu }
        }
        .onChange(of: sort) { _, _ in Haptics.select() }
        .task(id: query) {
            let wait = searchDebounce
            if wait > .zero {
                guard (try? await Task.sleep(for: wait)) != nil else { return }
            }
            debouncedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        .etiqoDestinations()
    }

    // MARK: Pinned controls

    private var controls: some View {
        VStack(spacing: CU.S.xs) {
            SearchField(text: $query, placeholder: "Search destinations, capitals, languages")
                .cuGutter()
            filterRail
        }
        .padding(.top, CU.S.xs)
        .padding(.bottom, CU.S.xs)
        .background(CU.C.surface0)
        .overlay(alignment: .bottom) {
            Rectangle().fill(CU.C.hairline).frame(height: 0.6)
        }
    }

    private var filterRail: some View {
        ScrollView(.horizontal) {
            HStack(spacing: CU.S.xs) {
                // Saved and In progress sit ahead of the continents on purpose. They are the
                // two rails a returning user actually wants, and parked behind six continent
                // chips they scroll off the right edge and may as well not exist.
                filterChip(.all)
                filterChip(.saved)
                filterChip(.inProgress)
                ForEach(content.continents, id: \.self) { region in
                    filterChip(.continent(region))
                }
            }
            .padding(.horizontal, CU.S.gutter)
        }
        .scrollIndicators(.hidden)
    }

    private func filterChip(_ candidate: ExploreFilter) -> some View {
        let selected = (filter == candidate)
        return Button {
            guard filter != candidate else { return }
            Haptics.select()
            withAnimation(CU.A.quick) { filter = candidate }
        } label: {
            Chip(text: candidate.chipLabel.uppercased(),
                 symbol: candidate.symbol,
                 tint: selected ? CU.C.brand : CU.C.textSoft,
                 background: CU.C.surface2,
                 prominent: selected)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
        }
        .cuPressable()
        .accessibilityLabel(candidate.chipLabel)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort", selection: $sort) {
                ForEach(ExploreSort.allCases) { option in
                    Label(option.label, systemImage: option.symbol).tag(option)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "arrow.up.arrow.down.circle")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(CU.C.text)
        }
        .accessibilityLabel("Sort destinations. Currently \(sort.label)")
    }

    // MARK: Content

    @ViewBuilder
    private func results(_ model: ExploreModel) -> some View {
        if model.items.isEmpty {
            emptyState(model).cuGutter()
        } else if model.isBrowsing {
            if !model.featured.isEmpty {
                featuredSection(model.featured)
            }
            ForEach(model.groups) { group in
                VStack(alignment: .leading, spacing: CU.S.sm) {
                    SectionHeader(title: group.id,
                                  subtitle: "\(group.items.count) \(group.items.count == 1 ? "destination" : "destinations")")
                        .cuGutter()
                    grid(group.items).cuGutter()
                }
            }
        } else {
            VStack(alignment: .leading, spacing: CU.S.sm) {
                resultsHeader(model).cuGutter()
                grid(model.items).cuGutter()
            }
        }
    }

    private func resultsHeader(_ model: ExploreModel) -> some View {
        let count = model.items.count
        var title = filter.title
        var bits: [String] = []

        if model.isSearching {
            title = count == 1 ? "1 match" : "\(count) matches"
            bits.append("for “\(trimmedQuery)”")
            if filter != .all { bits.append("in \(filter.title.lowercased())") }
        } else {
            bits.append(count == 1 ? "1 destination" : "\(count) destinations")
        }
        bits.append(sort.caption)

        return SectionHeader(title: title, subtitle: bits.joined(separator: " · "))
    }

    private func grid(_ items: [ExploreCountryItem]) -> some View {
        LazyVGrid(columns: columns, spacing: CU.S.sm) {
            ForEach(items) { item in
                cell(item)
            }
        }
    }

    /// The heart lives as a sibling above the link rather than inside it. Nesting a button
    /// inside a NavigationLink label swallows one of the two taps.
    private func cell(_ item: ExploreCountryItem) -> some View {
        ZStack(alignment: .topTrailing) {
            NavigationLink(value: Route.country(item.id)) {
                ExploreCountryCard(item: item)
            }
            .cuPressable()

            favouriteButton(item, onGradient: false)
                .padding(9)
        }
    }

    private func favouriteButton(_ item: ExploreCountryItem, onGradient: Bool) -> some View {
        Button {
            Haptics.tap()
            progress.toggleFavourite(item.id)
        } label: {
            Image(systemName: item.isFavourite ? "heart.fill" : "heart")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(
                    onGradient
                        ? (item.isFavourite ? Color.white : Color.white.opacity(0.85))
                        : (item.isFavourite ? CU.C.brand : CU.C.textFaint)
                )
                .frame(width: 30, height: 30)
                .background(
                    Circle().fill(onGradient ? Color.black.opacity(0.26) : CU.C.surface1.opacity(0.92))
                )
                .overlay(
                    Circle().strokeBorder(onGradient ? Color.white.opacity(0.28) : CU.C.hairline, lineWidth: 0.8)
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.isFavourite ? "Remove \(item.name) from saved" : "Save \(item.name)")
    }

    // MARK: Featured

    private func featuredSection(_ items: [ExploreCountryItem]) -> some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            // Not "Explore", even though that is the obvious word: it is the name of the tab this
            // section is already inside, and a heading that repeats the screen it sits on tells a
            // reader nothing. This says what the cards are for instead.
            SectionHeader(title: "Learn a culture",
                          subtitle: "How people actually behave, and what they will expect of you")
                .cuGutter()

            ScrollView(.horizontal) {
                HStack(spacing: CU.S.sm) {
                    ForEach(items) { item in
                        ZStack(alignment: .topTrailing) {
                            NavigationLink(value: Route.country(item.id)) {
                                ExploreFeatureCard(item: item)
                            }
                            .cuPressable()

                            favouriteButton(item, onGradient: true)
                                .padding(10)
                        }
                    }
                }
                .padding(.horizontal, CU.S.gutter)
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
        }
    }

    // MARK: Empty states

    @ViewBuilder
    private func emptyState(_ model: ExploreModel) -> some View {
        if content.countries.isEmpty {
            EmptyStateView(
                symbol: "globe.badge.chevron.backward",
                title: "The library is still boarding",
                message: "No destinations have loaded yet. Give it a moment and they'll all be here."
            )
        } else if model.isSearching {
            EmptyStateView(
                symbol: "magnifyingglass",
                title: "Nothing matches “\(trimmedQuery)”",
                message: "Try a destination, a capital, a language or a region, “Japan”, “Lisbon”, “Swahili”, “Caribbean”.",
                actionTitle: "Clear search",
                action: {
                    Haptics.tap()
                    query = ""
                }
            )
        } else {
            switch filter {
            case .saved:
                EmptyStateView(
                    symbol: "heart",
                    title: "No saved destinations yet",
                    message: "Tap the heart on any destination and it lands here. Handy for the shortlist of places you're actually going.",
                    actionTitle: "Browse all destinations",
                    action: { withAnimation(CU.A.quick) { filter = .all } }
                )
            case .inProgress:
                EmptyStateView(
                    symbol: "book.pages",
                    title: "Nothing on the go",
                    message: "Open any destination and the first module takes about two minutes. Start wherever you're curious.",
                    actionTitle: "Browse all destinations",
                    action: { withAnimation(CU.A.quick) { filter = .all } }
                )
            case .continent(let region):
                EmptyStateView(
                    symbol: "map",
                    title: "Nothing in \(region) yet",
                    message: "This continent hasn't been packed into the library. The rest of the world is waiting.",
                    actionTitle: "Browse all destinations",
                    action: { withAnimation(CU.A.quick) { filter = .all } }
                )
            case .all:
                EmptyStateView(
                    symbol: "globe.badge.chevron.backward",
                    title: "No destinations to show",
                    message: "The library came up empty. Reopening Etiqo usually sorts it out."
                )
            }
        }
    }
}

// MARK: - Filter & sort

private enum ExploreFilter: Hashable {
    case all
    case continent(String)
    case inProgress
    case saved

    /// Used in the results header, so it reads as a heading.
    var title: String {
        switch self {
        case .all:              return "All destinations"
        case .continent(let r): return r
        case .inProgress:       return "In progress"
        case .saved:            return "Saved"
        }
    }

    var chipLabel: String {
        switch self {
        case .all:              return "All"
        case .continent(let r): return r
        case .inProgress:       return "In progress"
        case .saved:            return "Saved"
        }
    }

    var symbol: String? {
        switch self {
        case .all:        return "globe"
        case .continent:  return nil
        case .inProgress: return "book.pages"
        case .saved:      return "heart.fill"
        }
    }
}

private enum ExploreSort: String, CaseIterable, Identifiable, Hashable {
    case alphabetical
    case mastery

    var id: String { rawValue }

    var label: String {
        switch self {
        case .alphabetical: return "A–Z"
        case .mastery:      return "Mastery"
        }
    }

    var caption: String {
        switch self {
        case .alphabetical: return "A to Z"
        case .mastery:      return "most familiar first"
        }
    }

    var symbol: String {
        switch self {
        case .alphabetical: return "textformat.abc"
        case .mastery:      return "chart.bar.fill"
        }
    }
}

// MARK: - Row model
//
// Cards render from this flat value type, never from Country or the stores. That keeps
// each of the 200 cells cheap and free of observation.

private struct ExploreCountryItem: Identifiable {
    let id: String
    let name: String
    let capital: String
    let tagline: String
    let region: String
    let ruleCount: Int
    let isDeep: Bool
    let wash: LinearGradient
    let hero: LinearGradient
    let state: CountryState
    let mastery: Double
    let isFavourite: Bool
    let hasStarted: Bool

    var masteryPercent: Int { Int((mastery * 100).rounded()) }

    /// A country that's been stamped but has faded gets a warning ring, never a red one.
    var masteryTint: Color {
        state >= .stamped && mastery < 0.6 ? CU.C.warning : CU.C.jade
    }

    var accessibilityDescription: String {
        var parts = [name, capital, tagline]
        if state != .unvisited { parts.append(state.label) }
        if mastery > 0 { parts.append("\(masteryPercent) percent remembered") }
        if isDeep && state == .unvisited { parts.append("Deep dive briefing") }
        if isFavourite { parts.append("Saved") }
        return parts.joined(separator: ". ")
    }
}

private struct ExploreGroup: Identifiable {
    let id: String
    let items: [ExploreCountryItem]
}

private struct ExploreModel {
    var items: [ExploreCountryItem] = []
    var groups: [ExploreGroup] = []
    var featured: [ExploreCountryItem] = []
    var isSearching = false
    var isBrowsing = false

    init(content: ContentStore,
         progressData: UserProgress,
         query: String,
         filter: ExploreFilter,
         sort: ExploreSort,
         now: Date,
         day: Int) {

        isSearching = !query.isEmpty
        isBrowsing = !isSearching && filter == .all

        // content.search already ranks name-prefix > name-contains > metadata, and sorts
        // alphabetically inside each tier, so "A–Z" needs no extra pass in either mode.
        let base = isSearching ? content.search(query) : content.countries

        var out: [ExploreCountryItem] = []
        out.reserveCapacity(base.count)

        for country in base {
            let record = progressData.countries[country.id]

            switch filter {
            case .all:
                break
            case .continent(let region):
                if country.continent != region { continue }
            case .inProgress:
                // Started, and not finished: Sealed countries have graduated to the passport.
                guard let record, record.sealedAt == nil,
                      !record.modulesOpened.isEmpty || !record.rulesRead.isEmpty || record.quizAttempts > 0
                else { continue }
            case .saved:
                guard let record, record.isFavourite else { continue }
            }

            out.append(Self.item(country, record, now: now))
        }

        if sort == .mastery {
            out.sort { a, b in
                a.mastery == b.mastery
                    ? a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
                    : a.mastery > b.mastery
            }
        }

        items = out

        guard isBrowsing else { return }

        // Continent groups, in the store's display order, preserving the sort within each.
        var buckets: [String: [ExploreCountryItem]] = [:]
        for item in out { buckets[item.region, default: []].append(item) }

        var built: [ExploreGroup] = []
        for region in content.continents {
            if let list = buckets.removeValue(forKey: region) {
                built.append(ExploreGroup(id: region, items: list))
            }
        }
        for (region, list) in buckets.sorted(by: { $0.key < $1.key }) {
            built.append(ExploreGroup(id: region, items: list))
        }
        groups = built

        // The strip rotates by day so the same ten deep dives aren't the whole world.
        let deep = content.featured
        if !deep.isEmpty {
            let start = ((day % deep.count) + deep.count) % deep.count
            let rotated = Array(deep[start...]) + Array(deep[..<start])
            featured = rotated.prefix(10).map { Self.item($0, progressData.countries[$0.id], now: now) }
        }
    }

    private static func item(_ country: Country, _ record: CountryProgress?, now: Date) -> ExploreCountryItem {
        let palette = country.palette
        return ExploreCountryItem(
            id: country.id,
            name: country.name,
            capital: country.capital,
            tagline: country.tagline,
            region: country.continent,
            ruleCount: country.ruleCount,
            isDeep: country.isDeep,
            wash: palette.wash,
            hero: palette.heroRich,
            state: record?.state(at: now) ?? .unvisited,
            mastery: record?.mastery(at: now) ?? 0,
            isFavourite: record?.isFavourite ?? false,
            hasStarted: !(record?.modulesOpened.isEmpty ?? true)
        )
    }
}

// MARK: - Grid card

private struct ExploreCountryCard: View {
    let item: ExploreCountryItem

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            FlagView(id: item.id, width: 44, corner: 9)
                .padding(.trailing, 30)          // keeps the flag clear of the heart

            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(.cuSubhead)
                    .foregroundStyle(CU.C.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(item.capital)
                    .font(.cuCaption)
                    .foregroundStyle(CU.C.textFaint)
                    .lineLimit(1)
            }

            Text(item.tagline)
                .font(.cuCaption)
                .foregroundStyle(CU.C.textSoft)
                .multilineTextAlignment(.leading)
                .lineLimit(2, reservesSpace: true)

            Spacer(minLength: 2)

            footer
        }
        .padding(CU.S.sm + 2)
        .frame(maxWidth: .infinity, minHeight: 186, alignment: .top)
        .background {
            shape.fill(CU.C.surface1)
                .overlay(shape.fill(item.wash))
        }
        .overlay(
            shape.strokeBorder(item.state == .sealed ? CU.C.gold.opacity(0.55) : CU.C.hairline, lineWidth: 1)
        )
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilityDescription)
    }

    @ViewBuilder
    private var footer: some View {
        HStack(spacing: 6) {
            if item.state == .unvisited && item.mastery <= 0 {
                HStack(spacing: 4) {
                    Text("\(item.ruleCount) rules")
                        .font(.cuMicro)
                        .foregroundStyle(CU.C.textFaint)
                    if item.isDeep {
                        Image(systemName: "sparkles")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(CU.C.brand)
                    }
                }
                Spacer(minLength: 0)
            } else {
                HStack(spacing: 5) {
                    ProgressRing(progress: item.mastery, size: 16, lineWidth: 3, tint: item.masteryTint)
                    Text("\(item.masteryPercent)%")
                        .font(.cuMicro)
                        .foregroundStyle(CU.C.textSoft)
                }
                Spacer(minLength: 0)
                if item.state != .unvisited {
                    StateChip(state: item.state, started: item.hasStarted)
                }
            }
        }
    }
}

// MARK: - Featured card

private struct ExploreFeatureCard: View {
    let item: ExploreCountryItem

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            item.hero

            LinearGradient(colors: [.clear, .black.opacity(0.55)],
                           startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top, spacing: CU.S.xs) {
                    FlagView(id: item.id, width: 46, corner: 9, shadow: true)
                    Spacer(minLength: 34)        // keeps clear of the heart
                }

                Spacer(minLength: 0)

                Text(item.name)
                    .font(.system(size: 23, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)

                Text(item.tagline)
                    .font(.cuCaption)
                    .foregroundStyle(.white.opacity(0.92))
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Label("\(item.ruleCount) rules", systemImage: "text.book.closed.fill")
                        .font(.cuMicro)
                        .labelStyle(.titleAndIcon)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(.white.opacity(0.22)))

                    if item.state != .unvisited {
                        StateChip(state: item.state, started: item.hasStarted)
                            .background(Capsule().fill(CU.C.surface1))
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(CU.S.md)
        }
        .frame(width: 268, height: 196)
        .clipShape(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Deep dive. " + item.accessibilityDescription)
    }
}

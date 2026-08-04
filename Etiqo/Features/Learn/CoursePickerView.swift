import SwiftUI

// MARK: - Picking a language
//
// Three bands. "For your trip" is absent rather than empty when there is no history, because a
// band with nothing in it is worse than no band at all.

struct CoursePickerView: View {
    /// Codes already in flight, drawn with a progress hint rather than hidden.
    let started: Set<String>
    /// The whole row, not its code. The caller needs the depth and the flag the instant a language
    /// is chosen, to open the start moment on it, and it already has them here.
    let onPick: (CourseSummary) -> Void

    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var summaries: [CourseSummary] = []

    private var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }
    private var results: [CourseSummary] { LanguageCatalog.search(summaries, query: query) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CU.S.lg) {
                    SearchField(text: $query, placeholder: "Search \(summaries.count) languages")
                        .cuGutter()

                    if searching {
                        band(title: "Results",
                             subtitle: results.isEmpty ? nil : "\(results.count) match",
                             rows: results)
                        if results.isEmpty {
                            EmptyStateView(symbol: "magnifyingglass",
                                           title: "No match",
                                           message: "Nothing matches that language, destination or demonym.",
                                           actionTitle: "Clear", action: { query = "" })
                        }
                    } else {
                        let trip = LanguageCatalog.forYourTrip(summaries, content: content, progress: progress)
                        if !trip.isEmpty {
                            band(title: "For your trip",
                                 subtitle: "Where you have been looking",
                                 rows: trip)
                        }
                        band(title: "Most useful",
                             subtitle: "The languages that open the most borders",
                             rows: LanguageCatalog.mostUseful(summaries))
                        ForEach(LanguageCatalog.grouped(summaries), id: \.continent) { group in
                            band(title: group.continent, subtitle: nil, rows: group.rows)
                        }
                    }

                    Color.clear.frame(height: CU.S.lg)
                }
                .padding(.top, CU.S.sm)
            }
            .background(CU.C.surface0)
            .navigationTitle("Choose a language")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.immediately)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }.font(.cuLabel)
                }
            }
        }
        .task { if summaries.isEmpty { summaries = LanguageCatalog.summaries(content) } }
    }

    private func band(title: String, subtitle: String?, rows: [CourseSummary]) -> some View {
        VStack(alignment: .leading, spacing: CU.S.xs) {
            if !rows.isEmpty {
                SectionHeader(title: title, subtitle: subtitle).cuGutter()
                ForEach(rows) { summary in
                    CourseRow(summary: summary,
                              started: started.contains(summary.code),
                              progress: courseFill(summary.code)) {
                        onPick(summary)
                    }
                    .cuGutter()
                }
            }
        }
    }

    /// A thin bar on courses already in flight. Stops, not memory, because on the picker the
    /// honest question is how far through you are.
    private func courseFill(_ code: String) -> Double? {
        guard started.contains(code) else { return nil }
        let record = progress.courseProgress(code)
        let played = record.stops.values.filter { $0.completions > 0 }.count
        guard played > 0 else { return 0 }
        return min(1, Double(played) / Double(max(20, record.stops.count)))
    }
}

struct CourseRow: View {
    let summary: CourseSummary
    let started: Bool
    let progress: Double?
    let action: () -> Void

    @Environment(ContentStore.self) private var content

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: CU.S.sm) {
                if let id = summary.representativeCountryId {
                    FlagView(id: id, width: 40)
                } else {
                    Image(systemName: "globe")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(CU.C.textFaint)
                        .frame(width: 40, height: 30)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(summary.name)
                        .font(.cuSubhead)
                        .foregroundStyle(CU.C.text)
                        .lineLimit(1)
                    // The reach line is the reason to pick a course and it has to survive whole:
                    // "opens 25 destinations" is long enough that a shared row clipped it to
                    // "opens 25" and lost the noun. So the script's own name is what gives way,
                    // dropped outright rather than truncated, because half of an Arabic or kana
                    // word is a stray mark rather than a shorter word.
                    ViewThatFits(in: .horizontal) {
                        scriptRow(showsNativeName: true, rigid: true)
                        scriptRow(showsNativeName: false, rigid: true)
                        scriptRow(showsNativeName: false, rigid: false)
                    }
                    depthLine
                    if let progress {
                        XPBar(progress: progress, height: 4,
                              tint: LinearGradient(colors: [CU.C.jade, CU.C.jade],
                                                   startPoint: .leading, endPoint: .trailing))
                            .frame(maxWidth: 120)
                            .padding(.top, 2)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: started ? "arrow.right.circle.fill" : "chevron.right")
                    .font(.system(size: started ? 20 : 13, weight: .bold))
                    .foregroundStyle(started ? CU.C.jade : CU.C.textFaint)
            }
            .padding(CU.S.sm)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(CU.C.surface1))
            .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                .strokeBorder(CU.C.hairline, lineWidth: 1))
        }
        .cuPressable()
        .accessibilityLabel("\(summary.name), \(summary.reachLine), \(spokenDepth)\(started ? ", in progress" : "")")
    }

    // MARK: What kind of course this is

    /// The one thing the row was not saying: whether there is a real course behind this flag.
    ///
    /// It gets its own line rather than a fourth item in the script row. That row already spends
    /// the whole width at the largest accessibility sizes, and the last thing added to it clipped
    /// three rows the day "opens 25 countries" became "opens 25 destinations". A line of its own
    /// can wrap, and a chip that will not wrap is given a stacked layout to fall back to.
    @ViewBuilder private var depthLine: some View {
        if summary.depth != nil {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CU.S.xxs) { courseChip; sizeText }
                VStack(alignment: .leading, spacing: CU.S.xxs) { courseChip; sizeText }
            }
        } else {
            // Nothing here may read as a course. A language with no authored file is the fifty
            // word phrasebook, which is worth choosing and is not worth dressing up: that is the
            // honest labelling rule in LEARN-ROADMAP.md, and this row is where it is kept.
            Text(essentialsLabel)
                .font(.cuCaption)
                .foregroundStyle(CU.C.textFaint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var courseChip: some View {
        if let depth = summary.depth {
            Chip(text: depth.label.uppercased(), tint: CU.C.brand, background: CU.C.brandTint)
        }
    }

    /// "12 units, 297 words". Two numbers, no jargon, and both of them checkable by the learner
    /// once they are inside. It says how far the course goes without asking anyone to know what a
    /// CEFR band is, and it cannot quietly overpromise the way an adjective could.
    @ViewBuilder private var sizeText: some View {
        if let line = sizeLine {
            Text(line)
                .font(.cuCaption)
                .foregroundStyle(CU.C.textFaint)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    private var sizeLine: String? {
        var parts: [String] = []
        if let units = summary.unitCount, units > 0 {
            parts.append("\(units) unit\(units == 1 ? "" : "s")")
        }
        if let words = summary.wordCount, words > 0 { parts.append("\(words) words") }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// Counted from the phrasebook this language actually has, for the same reason the header
    /// counts: a written-down fifty would outlive the day a lexicon changed length, and would go
    /// on being printed on 116 rows without anyone noticing.
    private var essentialsLabel: String {
        guard let words = content.lexicon(summary.code)?.words.count, words > 0 else {
            return "Traveller essentials"
        }
        return "Traveller essentials, \(words) words"
    }

    private var spokenDepth: String {
        guard let depth = summary.depth else { return essentialsLabel }
        guard let line = sizeLine else { return depth.label }
        return "\(depth.label), \(line)"
    }

    /// The script's own name sits in this row rather than beside the language name: it is the
    /// writing system's name for itself, not the language's endonym.
    /// `rigid` is what makes `ViewThatFits` able to reject a candidate: a Text that is allowed to
    /// truncate always "fits". The last candidate is the one that gives up and truncates, which is
    /// the only thing left to do at the largest accessibility sizes.
    private func scriptRow(showsNativeName: Bool, rigid: Bool) -> some View {
        HStack(spacing: 5) {
            Chip(text: summary.scriptChip, tint: CU.C.textSoft, background: CU.C.surface2)
            if showsNativeName, let script = summary.scriptNativeName {
                Text(script)
                    .font(.nativeText(13, .regular))
                    .foregroundStyle(CU.C.textFaint)
                    .lineLimit(1)
                    .fixedSize(horizontal: rigid, vertical: false)
            }
            Text(summary.reachLine)
                .font(.cuCaption)
                .foregroundStyle(CU.C.textFaint)
                .lineLimit(1)
                .fixedSize(horizontal: rigid, vertical: false)
        }
    }
}

// MARK: - Placement
//
// Three buttons, no scoring anxiety. Even a perfect run leaves the last three legs and every
// checkpoint to play: an expert opening a finished-looking course is the worst first session
// this feature could give anyone.

struct PlacementView: View {
    let course: Course
    let palette: CountryPalette
    let onChoose: (CourseBuilder.PlacementDepth) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CU.S.lg) {
                    header

                    VStack(spacing: CU.S.sm) {
                        ForEach(CourseBuilder.PlacementDepth.allCases, id: \.self) { depth in
                            choiceCard(depth)
                        }
                    }

                    Text("No timer, no lives. You can skip any question, and even a perfect run leaves the last three legs to play.")
                        .font(.cuCaption)
                        .foregroundStyle(CU.C.textFaint)
                        .fixedSize(horizontal: false, vertical: true)

                    Color.clear.frame(height: CU.S.md)
                }
                .cuGutter()
                .padding(.top, CU.S.sm)
            }
            .background(CU.C.surface0)
            .navigationTitle("Where to start")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }.font(.cuLabel)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            HStack(spacing: CU.S.sm) {
                if let id = course.representativeCountryId {
                    FlagView(id: id, width: 48)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(course.language).font(.cuTitle).foregroundStyle(CU.C.text)
                    // Named as a writing system. ひらがな is not what Japanese calls itself.
                    if let name = course.scriptName, let native = course.scriptNativeName {
                        Text("Written in \(name), \(native)")
                            .font(.cuCaption)
                            .foregroundStyle(CU.C.textSoft)
                    }
                }
                Spacer(minLength: 0)
            }
            Text(course.headline)
                .font(.cuCallout)
                .foregroundStyle(CU.C.textSoft)
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).fill(palette.wash))
    }

    private func choiceCard(_ depth: CourseBuilder.PlacementDepth) -> some View {
        Button {
            Haptics.tap()
            onChoose(depth)
        } label: {
            HStack(spacing: CU.S.sm) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(depth.title).font(.cuSubhead).foregroundStyle(CU.C.text)
                    Text(depth.copy)
                        .font(.cuCallout)
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(CU.C.textFaint)
            }
            .padding(CU.S.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(CU.C.surface1))
            .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                .strokeBorder(depth == .none ? palette.primary.opacity(0.5) : CU.C.hairline,
                              lineWidth: depth == .none ? 1.8 : 1))
        }
        .cuPressable()
        .accessibilityLabel("\(depth.title). \(depth.copy)")
    }
}

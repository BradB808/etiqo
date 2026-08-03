import SwiftUI

/// One row in the 119 language picker. Everything the picker needs, computed once.
struct CourseSummary: Identifiable, Hashable {
    let code: String
    let name: String
    /// The writing system's name for itself, ひらがな and not 日本語. It is the script's name,
    /// never the language's, so it is only ever shown next to something that says so.
    let scriptNativeName: String?
    let scriptIds: [String]
    let latinKey: String?
    /// Countries where this language is official, most representative first.
    let countryIds: [String]
    let representativeCountryId: String?
    let continent: String
    let demonyms: [String]

    var id: String { code }
    var countryCount: Int { countryIds.count }
    var usesLatin: Bool { scriptIds.isEmpty }

    /// "opens 61 destinations". The strongest honest reason to choose a course that we can give.
    var reachLine: String {
        countryCount == 1 ? "1 destination" : "opens \(countryCount) destinations"
    }

    /// ARABIC SCRIPT, NEW ALPHABET, LATIN. Short enough for a `Chip`.
    var scriptChip: String {
        guard let first = scriptIds.first else { return "LATIN" }
        switch first {
        case "hiragana", "katakana", "kanji": return "JAPANESE SCRIPT"
        case "hanzi":       return "CHINESE CHARACTERS"
        case "hangul":      return "HANGUL"
        case "arabic":      return "ARABIC SCRIPT"
        case "cyrillic_ru", "mongolian_cyr": return "CYRILLIC"
        default:            return "NEW ALPHABET"
        }
    }

    func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return true }
        if name.lowercased().contains(q) { return true }
        if let scriptNativeName, scriptNativeName.lowercased().contains(q) { return true }
        if demonyms.contains(where: { $0.lowercased().contains(q) }) { return true }
        return searchHaystack.contains(q)
    }

    fileprivate var searchHaystack: String = ""
}

/// Builds the picker's data from `ContentStore`. Read only, no state of its own.
enum LanguageCatalog {

    /// Every language that has a lexicon, so every language we can actually teach.
    /// The four codes referenced by countries but missing a lexicon (aramaic, hiri-motu,
    /// kalanga, New Zealand Sign Language) are simply not offered.
    static func summaries(_ content: ContentStore) -> [CourseSummary] {
        guard !content.countries.isEmpty else { return [] }

        var refsByCode: [String: LanguageRef] = [:]
        var countriesByCode: [String: [Country]] = [:]
        var firstListedByCode: [String: [Country]] = [:]

        for country in content.countries {
            for (i, ref) in country.languageList.enumerated() {
                if refsByCode[ref.code] == nil { refsByCode[ref.code] = ref }
                countriesByCode[ref.code, default: []].append(country)
                if i == 0 { firstListedByCode[ref.code, default: []].append(country) }
            }
        }

        return content.lexicons.keys.sorted().compactMap { code -> CourseSummary? in
            guard let lex = content.lexicon(code) else { return nil }
            let ref = refsByCode[code]
            let all = countriesByCode[code] ?? []
            guard !all.isEmpty else { return nil }

            // A course whose words are already English teaches an English speaker nothing, and
            // every exercise in it would be "what does *no* mean?" with the answer "no". English
            // is 50 of 50; the circular guard would strip the course to nothing anyway, so it is
            // cleaner never to offer it than to offer an empty one. Partly circular languages,
            // Jamaican Patois at 26 of 50 and the other English creoles, stay: the words that do
            // differ are worth teaching, and the guard drops the rest question by question.
            let identical = lex.words.filter {
                AnswerChecker.normalise($0.native) == AnswerChecker.normalise($0.english)
            }.count
            guard identical < lex.words.count else { return nil }

            let rep = representative(for: code,
                                     firstListed: firstListedByCode[code] ?? [],
                                     all: all)
            let scriptIds = ref?.scriptIds ?? []
            let scriptNativeName = scriptIds.compactMap { content.script($0)?.nativeName }.first
            let ordered = all.sorted { a, b in
                if a.id == rep?.id { return true }
                if b.id == rep?.id { return false }
                if a.isDeep != b.isDeep { return a.isDeep }
                return a.name < b.name
            }

            var summary = CourseSummary(code: code,
                                        name: lex.language,
                                        scriptNativeName: scriptNativeName,
                                        scriptIds: scriptIds,
                                        latinKey: ref?.latinKey,
                                        countryIds: ordered.map(\.id),
                                        representativeCountryId: rep?.id,
                                        continent: rep?.continent ?? ordered.first?.continent ?? "",
                                        demonyms: ordered.prefix(6).map(\.demonym))
            summary.searchHaystack = ([lex.language, scriptNativeName ?? ""]
                                      + ordered.prefix(8).map(\.name)
                                      + ordered.prefix(8).map(\.demonym))
                .joined(separator: " ").lowercased()
            return summary
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// The country whose flag stands for the course. Prefer one that lists the language first
    /// and is a deep tier country. 93 of 119 have one, the rest fall back to any country at all.
    static func representative(for code: String, firstListed: [Country], all: [Country]) -> Country? {
        let pool = firstListed.isEmpty ? all : firstListed
        return pool.sorted { a, b in
            if a.isDeep != b.isDeep { return a.isDeep }
            return a.name < b.name
        }.first
    }

    // MARK: Picker bands

    /// Languages of the focus country, then of any country the user has studied. Absent, never
    /// empty: a band with nothing in it is worse than no band.
    static func forYourTrip(_ summaries: [CourseSummary],
                            content: ContentStore,
                            progress: ProgressStore) -> [CourseSummary] {
        var wanted: [String] = []
        var seenCountry = Set<String>()

        func add(_ id: String?) {
            guard let id, seenCountry.insert(id).inserted, let c = content.country(id) else { return }
            wanted += c.languageList.map(\.code)
        }

        add(progress.data.focusCountryId)
        let studied = progress.data.countries
            .filter { $0.value.lastStudied != nil || $0.value.stampedAt != nil }
            .sorted { ($0.value.lastStudied ?? .distantPast) > ($1.value.lastStudied ?? .distantPast) }
            .map(\.key)
        for id in studied.prefix(6) { add(id) }

        var seen = Set<String>()
        return wanted.compactMap { code in
            guard seen.insert(code).inserted else { return nil }
            return summaries.first { $0.code == code }
        }
    }

    /// The twelve languages that open the most countries, with the honest number.
    static func mostUseful(_ summaries: [CourseSummary], limit: Int = 12) -> [CourseSummary] {
        summaries.sorted {
            $0.countryCount != $1.countryCount ? $0.countryCount > $1.countryCount : $0.name < $1.name
        }
        .prefix(limit)
        .map { $0 }
    }

    static func grouped(_ summaries: [CourseSummary]) -> [(continent: String, rows: [CourseSummary])] {
        let byContinent = Dictionary(grouping: summaries, by: \.continent)
        let order = ContentStore.continentOrder.filter { byContinent[$0] != nil }
            + byContinent.keys.filter { !ContentStore.continentOrder.contains($0) && !$0.isEmpty }.sorted()
        return order.compactMap { key in
            guard let rows = byContinent[key] else { return nil }
            return (key, rows.sorted { $0.name < $1.name })
        }
    }

    static func search(_ summaries: [CourseSummary], query: String) -> [CourseSummary] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return summaries }
        return summaries.filter { $0.matches(q) }
    }

    // MARK: Course construction

    /// The one call the UI needs. Builds a full course from bundled content, or nil when the
    /// language has no lexicon (four codes in the dataset, none of them offered as courses).
    static func course(for code: String, content: ContentStore) -> Course? {
        guard let lexicon = content.lexicon(code) else { return nil }

        var ref: LanguageRef?
        var countries: [Country] = []
        var firstListed: [Country] = []
        for country in content.countries {
            for (i, r) in country.languageList.enumerated() where r.code == code {
                if ref == nil { ref = r }
                countries.append(country)
                if i == 0 { firstListed.append(country) }
            }
        }
        guard !countries.isEmpty else { return nil }

        let scriptIds = ref?.scriptIds ?? []
        let scripts = scriptIds.compactMap { content.script($0) }
        let latinKey = ref?.latinKey
        let phrases = PhraseAttribution.pool(for: code,
                                             countries: countries,
                                             lexicon: lexicon,
                                             scriptIds: scriptIds)
        let rep = representative(for: code, firstListed: firstListed, all: countries)
        let ordered = countries.sorted { a, b in
            if a.id == rep?.id { return true }
            if b.id == rep?.id { return false }
            if a.isDeep != b.isDeep { return a.isDeep }
            return a.name < b.name
        }

        return CourseBuilder.build(code: code,
                                   languageName: lexicon.language,
                                   lexicon: lexicon,
                                   scripts: scripts,
                                   latinVariant: content.latinVariant(latinKey),
                                   latinKey: latinKey,
                                   phrases: phrases,
                                   countryIds: ordered.map(\.id),
                                   representativeCountryId: rep?.id,
                                   rawPack: content.grammarPack(code),
                                   foreignNotes: content.foreignNotes(excluding: code))
    }

    /// Course accent colour: the representative country's palette. A Japanese course is Japan's
    /// red, a Brazilian Portuguese course is Brazil's green. Free theming, already in the app.
    static func palette(for course: Course, content: ContentStore) -> CountryPalette {
        guard let id = course.representativeCountryId, let c = content.country(id) else {
            return .neutral
        }
        return c.palette
    }
}

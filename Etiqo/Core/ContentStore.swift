import SwiftUI
import Observation
import OSLog

/// Course loading talks in the log rather than in `state`, because a course failing is not the
/// library failing. It still has to be audible: see `decodeBundled`.
private let courseLog = Logger(subsystem: "com.etiqo.content", category: "courses")

/// Loads and indexes the bundled country content. All content ships with the app,
/// so Etiqo works with no network at all.
@Observable
final class ContentStore {

    enum LoadState: Equatable {
        case loading
        case ready
        case failed(String)
    }

    private(set) var state: LoadState = .loading
    private(set) var countries: [Country] = []
    private(set) var byId: [String: Country] = [:]

    /// Continents in the order we want them shown, filtered to those we actually have.
    private(set) var continents: [String] = []
    private(set) var byContinent: [String: [Country]] = [:]

    /// Writing systems and word lists are bundled once and shared across countries.
    private(set) var scriptBundle: ScriptBundle?
    private(set) var lexicons: [String: Lexicon] = [:]
    /// Hand authored, human reviewed grammar for a handful of languages. Absent for most of
    /// them, and a missing file, a missing language or a missing section all degrade to the
    /// sentence work every course gets. Nothing here is required for a course to build.
    private(set) var grammarPacks: [String: RawGrammarPack] = [:]

    /// The Learn tab's index of authored courses, read at launch because it is small. The courses
    /// themselves are not: see `authoredCourse`.
    private(set) var courseManifest: CourseManifest?

    /// Decoded course files, kept only while they are in use. String heavy JSON costs roughly 2 to
    /// 5 times its byte size once it is an object graph, so holding every course would add 50 to
    /// 120 MB resident for content nobody is reading. A learner opens one course, occasionally two.
    ///
    /// Ignored by observation on purpose. A view body that asks for a course both reads and fills
    /// this cache in the same pass, and an observed cache would turn that into an extra
    /// invalidation for a value that is a memo rather than state anybody renders.
    @ObservationIgnored private var courseCache: [String: CourseFile] = [:]
    @ObservationIgnored private var courseCacheOrder: [String] = []
    private static let courseCacheLimit = 3

    /// Codes whose file the manifest promised and the bundle did not deliver. Remembered so the
    /// complaint is made once rather than on every redraw that asks for the course again.
    @ObservationIgnored private var courseLoadFailures: Set<String> = []

    /// Pre-lowercased search index. Built once at load rather than lowercasing ~6,000 rules
    /// on every keystroke, which is what a naive scan over 200 countries costs.
    private struct RuleEntry {
        let countryIndex: Int
        let moduleIndex: Int
        let ruleIndex: Int
        let haystack: String
    }
    private var ruleIndex: [RuleEntry] = []

    static let continentOrder = ["Europe", "Asia", "Africa", "Americas", "Oceania"]

    init(loadImmediately: Bool = true) {
        if loadImmediately { load() }
    }

    func load() {
        state = .loading
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            guard let url = Bundle.main.url(forResource: "countries", withExtension: "json") else {
                await MainActor.run { self.state = .failed("countries.json is missing from the app bundle.") }
                return
            }
            do {
                let data = try Data(contentsOf: url)
                let decoded = try JSONDecoder().decode([Country].self, from: data)
                let sorted = decoded.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                let index = Dictionary(uniqueKeysWithValues: sorted.map { ($0.id, $0) })
                let grouped = Dictionary(grouping: sorted, by: \.continent)
                let order = Self.continentOrder.filter { grouped[$0] != nil }
                    + grouped.keys.filter { !Self.continentOrder.contains($0) }.sorted()

                // Shared language data. Missing or malformed files degrade to "not available"
                // rather than taking the whole library down with them.
                let bundle: ScriptBundle? = Bundle.main.url(forResource: "scripts", withExtension: "json")
                    .flatMap { try? Data(contentsOf: $0) }
                    .flatMap { try? JSONDecoder().decode(ScriptBundle.self, from: $0) }
                let lex: [String: Lexicon] = Bundle.main.url(forResource: "lexicons", withExtension: "json")
                    .flatMap { try? Data(contentsOf: $0) }
                    .flatMap { try? JSONDecoder().decode([String: Lexicon].self, from: $0) } ?? [:]
                let packs: [String: RawGrammarPack] = Bundle.main.url(forResource: "grammar", withExtension: "json")
                    .flatMap { try? Data(contentsOf: $0) }
                    .flatMap { try? JSONDecoder().decode(GrammarBundle.self, from: $0) }?
                    .packs ?? [:]

                // The Learn index. Loud where the three files above are quiet, because those are
                // allowed to be absent and this one is not: a silent nil here is an empty Learn
                // tab with nothing in the log to say why.
                let manifest = Self.decodeBundled("courses-manifest", as: CourseManifest.self)

                // Built as a let so it crosses the actor boundary without a mutable capture.
                let entries: [RuleEntry] = sorted.enumerated().flatMap { country in
                    country.element.modules.enumerated().flatMap { module in
                        module.element.rules.enumerated().map { rule in
                            RuleEntry(countryIndex: country.offset,
                                      moduleIndex: module.offset,
                                      ruleIndex: rule.offset,
                                      haystack: (rule.element.title + " " + rule.element.body).lowercased())
                        }
                    }
                }

                await MainActor.run {
                    self.ruleIndex = entries
                    self.scriptBundle = bundle
                    self.lexicons = lex
                    self.grammarPacks = packs
                    self.courseManifest = manifest
                    self.countries = sorted
                    self.byId = index
                    self.byContinent = grouped
                    self.continents = order
                    self.state = .ready
                }
                #if DEBUG
                // The route on its own, without the three tier walk. Answers "what order does this
                // course teach in" in a second rather than in minutes:
                //   SIMCTL_CHILD_ETIQO_ROUTE_DUMP=japanese,greek xcrun simctl launch --console-pty ...
                let routes = ProcessInfo.processInfo.environment["ETIQO_ROUTE_DUMP"]?
                    .split(separator: ",").map(String.init) ?? []
                if !routes.isEmpty {
                    var text = ""
                    for code in routes {
                        text += (await MainActor.run { GameSelfTest.route(code: code, content: self) }) + "\n\n"
                    }
                    print(text)
                    if let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                        try? text.write(to: dir.appendingPathComponent("game-routes.txt"),
                                        atomically: true, encoding: .utf8)
                    }
                }

                // Opt in only. The harness builds every course three times over, which is minutes
                // of work, so it may never run on a normal launch:
                //   SIMCTL_CHILD_ETIQO_GAME_SELFTEST=1 xcrun simctl launch --console-pty ...
                // ETIQO_GAME_SELFTEST_CODES narrows it to a subset, ETIQO_GAME_SELFTEST_DUMP
                // appends one stop's running order item by item.
                if ProcessInfo.processInfo.environment["ETIQO_GAME_SELFTEST"] == "1" {
                    let env = ProcessInfo.processInfo.environment
                    let codes = env["ETIQO_GAME_SELFTEST_CODES"]?.split(separator: ",").map(String.init)
                    let report = await MainActor.run { GameSelfTest.run(content: self, codes: codes) }
                    var text = GameSelfTest.summary(report)
                    for stopId in (env["ETIQO_GAME_SELFTEST_DUMP"]?.split(separator: ",").map(String.init) ?? []) {
                        for tier in ExerciseTier.allCases {
                            text += "\n\n" + (await MainActor.run {
                                GameSelfTest.dump(stopId: stopId, content: self, tier: tier)
                            })
                        }
                    }
                    print(text)
                    // Also to disk: a simulator run's stdout is not reliably readable from a
                    // script, and the per language pass/fail list is the whole point.
                    if let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                        try? text.write(to: dir.appendingPathComponent("game-selftest.txt"),
                                        atomically: true, encoding: .utf8)
                    }
                }
                #endif
            } catch {
                await MainActor.run { self.state = .failed("Couldn't read the culture library: \(error.localizedDescription)") }
            }
        }
    }

    // MARK: - Lookup

    func country(_ id: String) -> Country? { byId[id] }

    func script(_ id: String) -> WritingScript? { scriptBundle?.scripts[id] }
    func latinVariant(_ key: String?) -> LatinVariant? {
        guard let key else { return nil }
        return scriptBundle?.latinExtras[key]
    }
    var latinBase: [ScriptChar] { scriptBundle?.latinBase ?? [] }
    func lexicon(_ code: String) -> Lexicon? { lexicons[code] }
    func grammarPack(_ code: String) -> RawGrammarPack? { grammarPacks[code] }

    /// Notes from other languages, for the "which of these is true of X" question. They have to
    /// come from elsewhere: two notes about the same language are both true.
    func foreignNotes(excluding code: String, limit: Int = 8) -> [String] {
        var rng = GameRandom("\(code)|notes")
        return lexicons.keys.filter { $0 != code }.sorted()
            .sampled(limit, using: &rng)
            .compactMap { lexicons[$0]?.note.nonEmpty }
    }

    /// True when we have something worth showing on the Language screen for this country.
    func hasLanguageData(_ country: Country) -> Bool {
        country.languageList.contains { ref in
            lexicon(ref.code) != nil || !ref.scriptIds.isEmpty || ref.latinKey != nil || !ref.note.isEmpty
        }
    }

    var featured: [Country] { countries.filter(\.isDeep) }

    /// Deterministic "destination of the day": same for the whole day, different each day.
    func countryOfTheDay(for day: Int) -> Country? {
        guard !countries.isEmpty else { return nil }
        let pool = featured.isEmpty ? countries : featured
        // A large odd multiplier keeps consecutive days far apart in the list.
        return pool[(day &* 7919) % pool.count]
    }

    func search(_ query: String) -> [Country] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        // Rank: name prefix > name contains > any metadata contains.
        var scored: [(Country, Int)] = []
        for c in countries {
            let name = c.name.lowercased()
            if name.hasPrefix(q) { scored.append((c, 0)) }
            else if name.contains(q) { scored.append((c, 1)) }
            else if c.searchHaystack.contains(q) { scored.append((c, 2)) }
        }
        return scored.sorted {
            $0.1 != $1.1 ? $0.1 < $1.1 : $0.0.name < $1.0.name
        }.map(\.0)
    }

    /// Free-text search across every rule in every country, the "look it up fast" path.
    /// Runs against the pre-lowercased index so typing stays smooth at full catalogue size.
    func searchRules(_ query: String, limit: Int = 40) -> [(country: Country, module: Module, rule: Rule)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard q.count >= 2 else { return [] }
        var out: [(Country, Module, Rule)] = []
        out.reserveCapacity(limit)
        for e in ruleIndex where e.haystack.contains(q) {
            let c = countries[e.countryIndex]
            let m = c.modules[e.moduleIndex]
            out.append((c, m, m.rules[e.ruleIndex]))
            if out.count >= limit { return out }
        }
        return out
    }

    /// Countries whose culture profile is most different from the given one,
    /// used for the "biggest adjustment" suggestions.
    func mostContrasting(to country: Country, limit: Int = 6) -> [Country] {
        let a = country.cultureProfile
        return countries
            .filter { $0.id != country.id }
            .map { c -> (Country, Int) in
                let b = c.cultureProfile
                let d = abs(a.formality - b.formality) + abs(a.punctuality - b.punctuality)
                    + abs(a.directness - b.directness) + abs(a.personalSpace - b.personalSpace)
                    + abs(a.hierarchy - b.hierarchy) + abs(a.expressiveness - b.expressiveness)
                return (c, d)
            }
            .sorted { $0.1 > $1.1 }
            .prefix(limit)
            .map(\.0)
    }

    // MARK: - Authored courses

    /// The authored course for a language code, decoded the first time it is asked for.
    ///
    /// Nil quietly when nobody has written a course for this code, which is the normal case for
    /// most of the 119 languages and is what keeps them at traveller depth. Nil loudly when the
    /// manifest named a file the bundle does not have or cannot decode.
    func authoredCourse(_ code: String) -> CourseFile? {
        if let cached = courseCache[code] { return cached }
        guard let entry = courseManifest?.entry(code), !courseLoadFailures.contains(code) else { return nil }

        guard let file = Self.decodeBundled(entry.file, as: CourseFile.self) else {
            courseLoadFailures.insert(code)
            return nil
        }

        #if DEBUG
        // The third net, after the authoring linter and before `GameSelfTest`. It logs rather than
        // asserts: a course with a gate hole should be stopped by the linter at authoring time,
        // and trapping here would end a play session over content that mostly still teaches.
        var problems = file.validate()
        // COURSES.md section 3: `scriptIds` and `latinKey` are repeated in the course file for
        // exactly this comparison. A course whose script ids disagree with the country data loses
        // its alphabet prologue silently, which nobody notices until a learner does.
        if let ref = countries.lazy.flatMap({ $0.languageList }).first(where: { $0.code == code }) {
            if Set(ref.scriptIds) != Set(file.scriptIds) {
                problems.append("scriptIds \(file.scriptIds) disagree with countries.json, which says \(ref.scriptIds)")
            }
            if ref.latinKey != file.latinKey {
                problems.append("latinKey \(file.latinKey ?? "nil") disagrees with countries.json, which says \(ref.latinKey ?? "nil")")
            }
        }
        if !problems.isEmpty {
            courseLog.error("\(entry.file, privacy: .public).json has \(problems.count) problems: \(problems.joined(separator: " // "), privacy: .public)")
        }
        #endif

        courseCache[code] = file
        courseCacheOrder.append(code)
        if courseCacheOrder.count > Self.courseCacheLimit {
            courseCache[courseCacheOrder.removeFirst()] = nil
        }
        return file
    }

    /// Reads a bundled JSON file by basename and decodes it, complaining in the open when the file
    /// is there and wrong.
    ///
    /// **No `subdirectory:` argument, deliberately.** The project's
    /// `PBXFileSystemSynchronizedRootGroup` copies every non-Swift file under `Etiqo/` into the
    /// bundle *root*, so the folder is not a namespace: `Etiqo/Resources/Fixtures/progress-v0.json`
    /// ships as `Etiqo.app/progress-v0.json`, which is how `GameSelfTest` finds it. Asking for
    /// `subdirectory: "Resources"` returns nil. See COURSES.md section 1.
    ///
    /// The three shared files in `load()` use `try?` and `?? [:]`, which is right for content the
    /// library survives without. Course content is not that: a schema mistake would present as an
    /// empty Learn tab with no error and no log, which is the failure COURSES.md section 6.3
    /// exists to prevent. `assertionFailure` compiles out of a release build, so the log line is
    /// the half that ships and the trap is the half that stops a developer from missing it.
    private static func decodeBundled<T: Decodable>(_ basename: String, as type: T.Type) -> T? {
        guard let url = Bundle.main.url(forResource: basename, withExtension: "json") else {
            courseLog.error("\(basename, privacy: .public).json is not in the app bundle")
            assertionFailure("\(basename).json is not in the app bundle")
            return nil
        }
        do {
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        } catch {
            courseLog.error("\(basename, privacy: .public).json did not decode: \(String(describing: error), privacy: .public)")
            assertionFailure("\(basename).json did not decode: \(error)")
            return nil
        }
    }
}

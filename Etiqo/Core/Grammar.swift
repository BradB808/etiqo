import Foundation

// MARK: - Grammar packs
//
// A pack is a hand authored, human reviewed file per language. It lets the game ask a small
// number of grammar questions whose answers are *stated in the pack*, never derived by code.
//
// The rule the whole feature rests on: every native string the app shows as correct either
// already exists in the bundle, or comes from a pack entry carrying a `source` and a
// `verifiedBy`. There is no third case. Nothing below concatenates, inflects or otherwise
// constructs a native string, and the validation in `GrammarPack.validated` refuses any entry
// that would let it. A hallucinated conjugation shipped to someone about to speak to a stranger
// is worse than teaching nothing, and it is worse in a way they cannot detect.
//
// A missing file, a missing language, or a missing section all degrade to Tier A sentences with
// no code path change. 105 of the 119 courses have no pack at all and that is the normal case.

/// Closed vocabulary. A pack claiming to cover something outside this list does not load, because
/// an unrecognised scope is a scope the UI cannot honestly print on the course header.
enum GrammarCover: String, Codable, Hashable, CaseIterable {
    case address, gender, number, classifier, particle, wordOrder, politeness, negation

    var title: String {
        switch self {
        case .address:    return "who you are talking to"
        case .gender:     return "gender"
        case .number:     return "numbers and plurals"
        case .classifier: return "measure words"
        case .particle:   return "the small words"
        case .wordOrder:  return "word order"
        case .politeness: return "politeness"
        case .negation:   return "saying no"
        }
    }
}

struct GrammarPoint: Hashable, Identifiable {
    let id: String
    let dimension: String
    let title: String
    /// The teaching line, in the app's voice, shown verbatim. Never paraphrased at runtime.
    let teach: String
    let source: String
    let verifiedBy: String
    let legHint: LexCategory?

    var itemKey: String { ItemKey.grammar(id) }
}

struct GrammarVariant: Hashable {
    let native: String
    let roman: String?
    let label: String
    /// Situation tags the pack itself supplies. The exercise picks a tag and asks for the form,
    /// so the situation line and the correct answer come from the same reviewed row.
    let correctWhen: [String]
}

struct GrammarForm: Hashable, Identifiable {
    let id: String
    let pointId: String
    let dimension: String
    let gloss: String
    let variants: [GrammarVariant]
    let source: String
    let verifiedBy: String
}

struct GrammarPattern: Hashable, Identifiable {
    let id: String
    let pointId: String
    /// Contains the literal `{slot}`. The frame is authored once and never rebuilt.
    let frame: String
    let gloss: String
    let roman: String?
    let slotLabel: String
    /// `LexWord.id` values, all of them verified to resolve against this language's lexicon.
    let wordIds: [String]
    let source: String
    let verifiedBy: String

    static let slotToken = "{slot}"

    /// The frame with one filler in it. Substitution into an authored frame with a filler the
    /// course itself teaches is the only string building this app does, and it is safe precisely
    /// because both halves were reviewed: the frame by a person, the filler by the lexicon.
    func filled(_ text: String) -> String {
        frame.replacingOccurrences(of: Self.slotToken, with: text)
    }

    func filledGloss(_ text: String) -> String {
        gloss.replacingOccurrences(of: Self.slotToken, with: text)
    }

    /// The frame split into display tokens with the slot removed, for tile assembly.
    var frameTokens: [String] {
        frame.split(separator: " ").map(String.init)
    }
}

struct GrammarParticle: Hashable, Identifiable {
    let id: String
    let token: String
    /// What it does, never a rule. "the, in front of a masculine noun".
    let job: String
    /// `UsableString.id` values, already verified to resolve.
    let seenIn: [String]
    let source: String
    let verifiedBy: String
}

struct GrammarPack: Hashable, Identifiable {
    let code: String
    let language: String
    let version: Int
    let covers: [GrammarCover]
    let headline: String
    /// What the pack deliberately leaves out, in the author's words. Shown, not hidden.
    let scopeNote: String?
    let reviewedBy: String
    let reviewedAt: String
    let points: [GrammarPoint]
    let forms: [GrammarForm]
    let patterns: [GrammarPattern]
    /// `UsableString.id` values whose token order a reviewer has confirmed is fixed. Only these
    /// can carry an `orderFix` question: asking a Russian or Turkish learner to "fix" an order
    /// that is in fact grammatical would be teaching a falsehood.
    let orderFixed: [String]
    let particles: [GrammarParticle]

    var id: String { code }

    func point(_ id: String) -> GrammarPoint? { points.first { $0.id == id } }
    func forms(for pointId: String) -> [GrammarForm] { forms.filter { $0.pointId == pointId } }
    func patterns(for pointId: String) -> [GrammarPattern] { patterns.filter { $0.pointId == pointId } }

    /// Points that have something askable behind them, in a stable order.
    var teachablePointIds: [String] { points.map(\.id) }
}

// MARK: - Decoding
//
// The raw shapes are separate from the validated ones on purpose. Decoding must never fail the
// whole file because one entry is malformed, and the validated types are the ones the factory
// sees, so a value that reached the factory is a value that passed every rule below.

struct GrammarBundle: Decodable {
    let version: Int
    let packs: [String: RawGrammarPack]

    enum CodingKeys: String, CodingKey { case version, packs }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        packs = try c.decodeIfPresent([String: RawGrammarPack].self, forKey: .packs) ?? [:]
    }
}

struct RawGrammarPack: Decodable {
    var code: String = ""
    var language: String = ""
    var version: Int = 1
    var covers: [String] = []
    var headline: String = ""
    var scopeNote: String? = nil
    var reviewedBy: String = ""
    var reviewedAt: String = ""
    var points: [RawPoint] = []
    var forms: [RawForm] = []
    var patterns: [RawPattern] = []
    var orderFixed: [String] = []
    var particles: [RawParticle] = []

    enum CodingKeys: String, CodingKey {
        case code, language, version, covers, headline, scopeNote, reviewedBy, reviewedAt
        case points, forms, patterns, orderFixed, particles
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code) ?? ""
        language = try c.decodeIfPresent(String.self, forKey: .language) ?? ""
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        covers = try c.decodeIfPresent([String].self, forKey: .covers) ?? []
        headline = try c.decodeIfPresent(String.self, forKey: .headline) ?? ""
        scopeNote = try c.decodeIfPresent(String.self, forKey: .scopeNote)
        reviewedBy = try c.decodeIfPresent(String.self, forKey: .reviewedBy) ?? ""
        reviewedAt = try c.decodeIfPresent(String.self, forKey: .reviewedAt) ?? ""
        points = try c.decodeIfPresent([RawPoint].self, forKey: .points) ?? []
        forms = try c.decodeIfPresent([RawForm].self, forKey: .forms) ?? []
        patterns = try c.decodeIfPresent([RawPattern].self, forKey: .patterns) ?? []
        orderFixed = try c.decodeIfPresent([String].self, forKey: .orderFixed) ?? []
        particles = try c.decodeIfPresent([RawParticle].self, forKey: .particles) ?? []
    }

    struct RawPoint: Decodable {
        var id = "", dimension = "", title = "", teach = "", source = "", verifiedBy = ""
        var legHint: String? = nil

        enum CodingKeys: String, CodingKey { case id, dimension, title, teach, source, verifiedBy, legHint }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
            dimension = try c.decodeIfPresent(String.self, forKey: .dimension) ?? ""
            title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
            teach = try c.decodeIfPresent(String.self, forKey: .teach) ?? ""
            source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
            verifiedBy = try c.decodeIfPresent(String.self, forKey: .verifiedBy) ?? ""
            legHint = try c.decodeIfPresent(String.self, forKey: .legHint)
        }
    }

    struct RawVariant: Decodable {
        var native = "", label = ""
        var roman: String? = nil
        var correctWhen: [String] = []

        enum CodingKeys: String, CodingKey { case native, roman, label, correctWhen }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            native = try c.decodeIfPresent(String.self, forKey: .native) ?? ""
            roman = try c.decodeIfPresent(String.self, forKey: .roman)
            label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
            correctWhen = try c.decodeIfPresent([String].self, forKey: .correctWhen) ?? []
        }
    }

    struct RawForm: Decodable {
        var id = "", pointId = "", dimension = "", gloss = "", source = "", verifiedBy = ""
        var variants: [RawVariant] = []

        enum CodingKeys: String, CodingKey { case id, pointId, dimension, gloss, variants, source, verifiedBy }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
            pointId = try c.decodeIfPresent(String.self, forKey: .pointId) ?? ""
            dimension = try c.decodeIfPresent(String.self, forKey: .dimension) ?? ""
            gloss = try c.decodeIfPresent(String.self, forKey: .gloss) ?? ""
            variants = try c.decodeIfPresent([RawVariant].self, forKey: .variants) ?? []
            source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
            verifiedBy = try c.decodeIfPresent(String.self, forKey: .verifiedBy) ?? ""
        }
    }

    struct RawSlot: Decodable {
        var label = ""
        var wordIds: [String] = []

        enum CodingKeys: String, CodingKey { case label, wordIds }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
            wordIds = try c.decodeIfPresent([String].self, forKey: .wordIds) ?? []
        }
    }

    struct RawPattern: Decodable {
        var id = "", pointId = "", frame = "", gloss = "", source = "", verifiedBy = ""
        var roman: String? = nil
        var slot: RawSlot? = nil

        enum CodingKeys: String, CodingKey { case id, pointId, frame, gloss, roman, slot, source, verifiedBy }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
            pointId = try c.decodeIfPresent(String.self, forKey: .pointId) ?? ""
            frame = try c.decodeIfPresent(String.self, forKey: .frame) ?? ""
            gloss = try c.decodeIfPresent(String.self, forKey: .gloss) ?? ""
            roman = try c.decodeIfPresent(String.self, forKey: .roman)
            slot = try c.decodeIfPresent(RawSlot.self, forKey: .slot)
            source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
            verifiedBy = try c.decodeIfPresent(String.self, forKey: .verifiedBy) ?? ""
        }
    }

    struct RawParticle: Decodable {
        var id = "", token = "", job = "", source = "", verifiedBy = ""
        var seenIn: [String] = []

        enum CodingKeys: String, CodingKey { case id, token, job, seenIn, source, verifiedBy }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
            token = try c.decodeIfPresent(String.self, forKey: .token) ?? ""
            job = try c.decodeIfPresent(String.self, forKey: .job) ?? ""
            seenIn = try c.decodeIfPresent([String].self, forKey: .seenIn) ?? []
            source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
            verifiedBy = try c.decodeIfPresent(String.self, forKey: .verifiedBy) ?? ""
        }
    }
}

// MARK: - Validation

extension GrammarPack {

    /// What the loader threw away and why. Printed by the DEBUG self check so drift between the
    /// pack file and the lexicon is visible rather than silently reducing the course.
    struct LoadReport: Hashable {
        var code: String = ""
        var loaded = false
        var dropped: [String] = []
    }

    /// Turns a decoded pack into one the factory may use, or into nothing.
    ///
    /// Every rule here exists to keep a wrong string off the screen. A pattern that names a word
    /// we do not ship cannot be filled, a form with one variant is not a choice, and an entry
    /// with no `source` and no `verifiedBy` has nobody standing behind it.
    static func validated(_ raw: RawGrammarPack,
                          lexicon: Lexicon,
                          strings: [UsableString],
                          report: inout LoadReport) -> GrammarPack? {
        report.code = raw.code.isEmpty ? lexicon.code : raw.code

        // Closed vocabulary, enforced hard. An unrecognised scope is a scope the header cannot
        // print honestly, and printing nothing while still asking pack questions is worse.
        var covers: [GrammarCover] = []
        for value in raw.covers {
            guard let cover = GrammarCover(rawValue: value) else {
                report.dropped.append("pack: covers contains \"\(value)\", which is not in the closed vocabulary")
                return nil
            }
            covers.append(cover)
        }

        let points: [GrammarPoint] = raw.points.compactMap { p in
            guard !p.id.isEmpty, !p.teach.isEmpty else {
                report.dropped.append("point \(p.id): empty id or teach line")
                return nil
            }
            guard !p.source.isEmpty, !p.verifiedBy.isEmpty else {
                report.dropped.append("point \(p.id): missing source or verifiedBy")
                return nil
            }
            return GrammarPoint(id: p.id,
                                dimension: p.dimension,
                                title: p.title,
                                teach: p.teach,
                                source: p.source,
                                verifiedBy: p.verifiedBy,
                                legHint: p.legHint.flatMap(LexCategory.init(rawValue:)))
        }
        // A pack with nothing to teach is treated as absent rather than as an empty section.
        guard !points.isEmpty else {
            report.dropped.append("pack: no loadable points")
            return nil
        }
        let pointIds = Set(points.map(\.id))

        let forms: [GrammarForm] = raw.forms.compactMap { f in
            guard pointIds.contains(f.pointId) else {
                report.dropped.append("form \(f.id): pointId \(f.pointId) does not resolve")
                return nil
            }
            guard !f.source.isEmpty, !f.verifiedBy.isEmpty else {
                report.dropped.append("form \(f.id): missing source or verifiedBy")
                return nil
            }
            let variants = f.variants
                .filter { !$0.native.isEmpty && !$0.label.isEmpty }
                .map { GrammarVariant(native: $0.native,
                                      roman: $0.roman?.nonEmpty,
                                      label: $0.label,
                                      correctWhen: $0.correctWhen) }
            guard variants.count >= 2 else {
                report.dropped.append("form \(f.id): fewer than two usable variants")
                return nil
            }
            return GrammarForm(id: f.id, pointId: f.pointId, dimension: f.dimension,
                               gloss: f.gloss, variants: variants,
                               source: f.source, verifiedBy: f.verifiedBy)
        }

        let wordIds = Set(lexicon.words.map(\.id))
        let patterns: [GrammarPattern] = raw.patterns.compactMap { p in
            guard pointIds.contains(p.pointId) else {
                report.dropped.append("pattern \(p.id): pointId \(p.pointId) does not resolve")
                return nil
            }
            guard p.frame.contains(GrammarPattern.slotToken) else {
                report.dropped.append("pattern \(p.id): frame carries no \(GrammarPattern.slotToken)")
                return nil
            }
            guard !p.source.isEmpty, !p.verifiedBy.isEmpty else {
                report.dropped.append("pattern \(p.id): missing source or verifiedBy")
                return nil
            }
            // Whole pattern, not just the offending filler. A frame whose fillers were chosen for
            // one grammatical reason (all masculine, all places) stops being that frame once an
            // arbitrary subset of it goes missing.
            let fillers = p.slot?.wordIds ?? []
            let missing = fillers.filter { !wordIds.contains($0) }
            guard missing.isEmpty else {
                report.dropped.append("pattern \(p.id): wordIds do not resolve: \(missing.joined(separator: ", "))")
                return nil
            }
            guard fillers.count >= 2 else {
                report.dropped.append("pattern \(p.id): needs two fillers to swap between")
                return nil
            }
            return GrammarPattern(id: p.id, pointId: p.pointId, frame: p.frame, gloss: p.gloss,
                                  roman: p.roman?.nonEmpty, slotLabel: p.slot?.label ?? "",
                                  wordIds: fillers, source: p.source, verifiedBy: p.verifiedBy)
        }

        let stringIds = Set(strings.map(\.id))
        var orderFixed: [String] = []
        for id in raw.orderFixed {
            if stringIds.contains(id) { orderFixed.append(id) }
            else { report.dropped.append("orderFixed \(id): no such string in the pool") }
        }

        let particles: [GrammarParticle] = raw.particles.compactMap { p in
            guard !p.token.isEmpty, !p.job.isEmpty else { return nil }
            guard !p.source.isEmpty, !p.verifiedBy.isEmpty else {
                report.dropped.append("particle \(p.id): missing source or verifiedBy")
                return nil
            }
            let seen = p.seenIn.filter { stringIds.contains($0) }
            guard !seen.isEmpty else {
                report.dropped.append("particle \(p.id): none of its seenIn strings resolve")
                return nil
            }
            return GrammarParticle(id: p.id, token: p.token, job: p.job, seenIn: seen,
                                   source: p.source, verifiedBy: p.verifiedBy)
        }

        report.loaded = true
        return GrammarPack(code: raw.code.isEmpty ? lexicon.code : raw.code,
                           language: raw.language.isEmpty ? lexicon.language : raw.language,
                           version: raw.version,
                           covers: covers,
                           headline: raw.headline,
                           scopeNote: raw.scopeNote?.nonEmpty,
                           reviewedBy: raw.reviewedBy,
                           reviewedAt: raw.reviewedAt,
                           points: points,
                           forms: forms,
                           patterns: patterns,
                           orderFixed: orderFixed,
                           particles: particles)
    }
}

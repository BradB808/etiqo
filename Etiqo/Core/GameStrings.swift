import Foundation

// MARK: - Usable strings
//
// Tier A never asserts a grammar rule. It asserts, four ways, that *this string is written like
// this*, which is true because the string is in the bundle and was authored and reviewed as part
// of the existing content. The learner induces the grammar. We do not state it.
//
// Everything downstream is a rearrangement of, a removal from, or a choice between strings we
// ship. None of it builds a new one.

struct UsableString: Identifiable, Hashable {
    enum Source: Hashable {
        case lexicon(String)     // LexWord.id
        case phrase(String)      // AttributedPhrase.id
        case authored(String)    // AuthoredSentence.id
    }

    /// Already carries its `s:` prefix, and is the memory key as well as the id. The grammar
    /// packs reference strings in exactly this form.
    let id: String
    let source: Source
    /// The display tokens, in the shipped order.
    let tokens: [String]
    /// The shipped string, verbatim.
    let display: String
    let gloss: String
    /// True when the tokens came from `roman` rather than `native`, which is the case for
    /// Japanese, Thai, Chinese, Khmer, Lao, Burmese and Dzongkha. The exercise has to say so:
    /// implying that Japanese puts spaces there would be dishonest.
    let isRomanised: Bool
    /// The native form, when the tokens are a romanisation. Shown on the reveal.
    let native: String?
    /// A phrase's own context line, verbatim, or nil.
    let context: String?
    let category: LexCategory?
    /// The tokens the course file says may be blanked, verbatim and in the authored order.
    /// Empty for the phrasebook pool, which has nobody to ask: 116 courses are still assembled
    /// from a lexicon and a phrasebook, and for those the app keeps choosing the gap itself.
    let clozeTargets: [String]

    /// Hand written only so `clozeTargets` can default to empty. A `let` that carries its own
    /// default value is dropped from the synthesised memberwise init altogether, which would
    /// leave no way to set it, and giving it a default is what keeps every phrasebook caller
    /// unchanged.
    init(id: String,
         source: Source,
         tokens: [String],
         display: String,
         gloss: String,
         isRomanised: Bool,
         native: String?,
         context: String?,
         category: LexCategory?,
         clozeTargets: [String] = []) {
        self.id = id
        self.source = source
        self.tokens = tokens
        self.display = display
        self.gloss = gloss
        self.isRomanised = isRomanised
        self.native = native
        self.context = context
        self.category = category
        self.clozeTargets = clozeTargets
    }

    var wordId: String? {
        if case .lexicon(let id) = source { return id }
        return nil
    }
    var phraseId: String? {
        if case .phrase(let id) = source { return id }
        return nil
    }
    var sentenceId: String? {
        if case .authored(let id) = source { return id }
        return nil
    }
    var itemKey: String { id }
}

enum GameStrings {

    /// Below 2 tokens there is no order to learn. Above 6 the number of orderings that are also
    /// grammatical rises fast and marking one of them wrong becomes a lie.
    static let minTokens = 2
    static let maxTokens = 6

    // MARK: The pool

    /// Built once per course, alongside the capability set.
    ///
    /// Lexicon words come first and in lexicon order, then phrases in attribution order, so the
    /// pool is deterministic and a course rebuilt on a later launch is byte identical.
    static func pool(lexicon: Lexicon, phrases: [AttributedPhrase]) -> [UsableString] {
        var out: [UsableString] = []
        var seenDisplay = Set<String>()

        for word in lexicon.words {
            guard let (tokens, romanised) = tokenise(native: word.native, roman: word.roman) else { continue }
            let display = romanised ? word.roman : word.native
            guard seenDisplay.insert(AnswerChecker.normalise(display)).inserted else { continue }
            out.append(UsableString(id: "s:\(word.id)",
                                    source: .lexicon(word.id),
                                    tokens: tokens,
                                    display: display,
                                    gloss: word.english,
                                    isRomanised: romanised,
                                    native: romanised ? word.native : nil,
                                    context: nil,
                                    category: word.category))
        }

        for phrase in phrases {
            guard let (tokens, romanised) = tokenise(native: phrase.phrase.native,
                                                     roman: phrase.phrase.roman) else { continue }
            let display = romanised ? phrase.phrase.roman : phrase.phrase.native
            guard seenDisplay.insert(AnswerChecker.normalise(display)).inserted else { continue }
            out.append(UsableString(id: "s:\(phrase.id)",
                                    source: .phrase(phrase.id),
                                    tokens: tokens,
                                    display: display,
                                    gloss: phrase.phrase.english,
                                    isRomanised: romanised,
                                    native: romanised ? phrase.phrase.native : nil,
                                    context: phrase.phrase.context.nonEmpty,
                                    category: category(for: phrase.intent)))
        }
        return out
    }

    /// One authored sentence as a `UsableString`, so that everything downstream of `Course` keeps
    /// working on the single string type it already knows.
    ///
    /// Unlike the phrasebook pool this splits nothing. `tokens` is authored, because the seven
    /// languages that write without spaces would otherwise give up a single tile holding the whole
    /// sentence, so the tokens map straight across and `tokensAreRomanised` is taken at its word.
    ///
    /// Nil only when the file gave nothing to work with: no id is no memory key, and no tokens is
    /// no exercise. `CourseFile.validate()` reports both, so this is the second net, not the first.
    static func usable(_ sentence: AuthoredSentence, category: LexCategory? = nil) -> UsableString? {
        guard !sentence.id.isEmpty, !sentence.tokens.isEmpty else { return nil }
        let romanised = sentence.tokensAreRomanised
        // `display` follows the tokens rather than always taking the native form, because every
        // consumer reads the two as the same string: `blanked` joins the tokens and shows the
        // result, and `clozeDistractors` rejects a substitution by looking the joined tokens up
        // among the pool's displays. Native script in `display` beside romanised tokens would
        // defeat that lookup silently and let a cloze ship with two right answers. The native form
        // is not lost, it moves to `native` and is shown on the reveal, as the phrasebook does.
        return UsableString(id: "s:\(sentence.id)",
                            source: .authored(sentence.id),
                            tokens: sentence.tokens,
                            display: romanised ? sentence.roman : sentence.native,
                            gloss: sentence.english,
                            isRomanised: romanised,
                            native: romanised ? sentence.native : nil,
                            // `literal` is a word by word reading, and `context` is where a
                            // phrase's note on *when to say it* is shown. Putting one in the
                            // other's place mislabels it. The source carries the id, so anything
                            // that wants the literal line can fetch the sentence back.
                            context: nil,
                            category: category,
                            // Carried, not consulted here: the file was validated against the
                            // tokens by `CourseFile.validate()`, and `clozeIndex` is the one
                            // place that decides which of the author's gaps is used.
                            clozeTargets: sentence.clozeTargets)
    }

    /// Native first, romanisation second. Allowing the romanisation is what rescues the languages
    /// that do not put spaces between words, and it is why 118 of 119 courses get sentences.
    private static func tokenise(native: String, roman: String) -> (tokens: [String], romanised: Bool)? {
        if let tokens = split(native) { return (tokens, false) }
        // Only worth falling back when the romanisation is genuinely a different string. A Latin
        // script language repeats the word in `roman`, and splitting it twice would double the pool
        // with the same content.
        guard !roman.isEmpty, roman.compare(native, options: .caseInsensitive) != .orderedSame,
              let tokens = split(roman) else { return nil }
        return (tokens, true)
    }

    private static func split(_ s: String) -> [String]? {
        let tokens = s.split(whereSeparator: { $0 == " " || $0 == "\u{00A0}" }).map(String.init)
        guard tokens.count >= minTokens, tokens.count <= maxTokens else { return nil }
        // A repeated token makes tile assembly ambiguous and makes the cloze answer non unique,
        // so the whole string is refused rather than the exercise silently accepting two answers.
        var seen = Set<String>()
        for t in tokens {
            guard seen.insert(AnswerChecker.normalise(t)).inserted else { return nil }
        }
        return tokens
    }

    private static func category(for intent: PhraseIntent) -> LexCategory? {
        switch intent {
        case .greeting, .farewell: return .greetings
        case .thanks, .apology, .request: return .survival
        case .money:    return .shopping
        case .question: return .directions
        case .food:     return .food
        case .other:    return nil
        }
    }

    // MARK: Token inventory

    /// Every distinct token across the pool, and how many strings it appears in. A token that
    /// turns up in several strings is a function word in most of these languages, which is what
    /// makes it worth drilling and what makes it a plausible distractor.
    static func inventory(_ strings: [UsableString]) -> [String: Int] {
        var counts: [String: Int] = [:]
        for s in strings {
            for token in Set(s.tokens) { counts[token, default: 0] += 1 }
        }
        return counts
    }

    // MARK: Cloze

    /// Which token to take out. The author's choice when the course file made one, and otherwise
    /// shortest first, because function words are short in most of these languages and are the
    /// ones worth drilling; then the token that occurs in the most other strings; then the first.
    /// Deterministic either way, so a replayed stop asks the same gap.
    ///
    /// A token with no letters in it is never the gap. Nine of the 119 languages write a two form
    /// word as "this / that", and since the ranking is shortest first the slash won every time:
    /// "alstublieft ____ alsjeblieft" with four punctuation marks to choose between.
    static func clozeIndex(for string: UsableString, inventory: [String: Int]) -> Int? {
        guard string.tokens.count >= 3 else { return nil }
        if let authored = authoredClozeIndex(for: string) { return authored }
        let ranked = string.tokens.enumerated()
            .filter { !AnswerChecker.normalise($0.element).isEmpty }
            .sorted { a, b in
            if a.element.count != b.element.count { return a.element.count < b.element.count }
            let ca = inventory[a.element] ?? 0, cb = inventory[b.element] ?? 0
            if ca != cb { return ca > cb }
            return a.offset < b.offset
        }
        return ranked.first?.offset
    }

    /// The gap the author asked for, or nil when the file named none and the ranking above should
    /// decide instead.
    ///
    /// Authored targets win outright rather than being a tie break, because the ranking cannot see
    /// the thing that makes a gap wrong. Blanking a token that a second token could also fill
    /// leaves a question with two right answers and no way for the app to know which one it just
    /// marked wrong. The author read the sentence; shortest token first did not.
    ///
    /// Nil when nothing matches, which sends the caller back to today's behaviour rather than
    /// dropping the exercise: a target that is not one of the tokens is a file bug, and
    /// `CourseFile.validate()` already reports it by name.
    private static func authoredClozeIndex(for string: UsableString) -> Int? {
        // Matched on `normaliseToken`, the fold written for a word inside a sentence: it ignores
        // case and the punctuation an author leaves on a token ("¿Dónde"), and it keeps accents,
        // so "el" cannot capture "él". `normalise` would strip a leading article and swallow the
        // difference between "el baño" and "baño".
        let wanted = Set(string.clozeTargets.map(AnswerChecker.normaliseToken)).subtracting([""])
        guard !wanted.isEmpty else { return nil }

        // The same letters rule the ranking below obeys. An author naming a punctuation only token
        // would otherwise reopen "alstublieft ____ alsjeblieft" through the front door.
        let candidates = string.tokens.enumerated()
            .filter { !AnswerChecker.normalise($0.element).isEmpty }
            .filter { wanted.contains(AnswerChecker.normaliseToken($0.element)) }
            .map(\.offset)

        guard let only = candidates.first else { return nil }
        guard candidates.count > 1 else { return only }
        // Several permitted gaps, so pick one the way the rest of the game picks anything: a
        // GameRandom seeded from a stable string. Seeded on the string id alone, so the same
        // sentence asks the same gap on every rebuild, on every later launch and in every stop it
        // appears in, while different sentences spread across their authors' alternatives instead
        // of all defaulting to the leftmost one. `GameSeed.hash` is FNV-1a rather than `Hasher`
        // for exactly that reason: a per process seed would make the gap move after a restart.
        var rng = GameRandom(seed: GameSeed.combine("cloze", string.id))
        return candidates.sampled(1, using: &rng).first ?? only
    }

    /// The string with one token replaced by a ruled gap.
    static func blanked(_ string: UsableString, at index: Int, blank: String = "____") -> String {
        var tokens = string.tokens
        guard tokens.indices.contains(index) else { return string.display }
        tokens[index] = blank
        return tokens.joined(separator: " ")
    }

    /// Candidate distractor tokens for a cloze, ranked by how easily they could belong here.
    ///
    /// Never a token from the same string, and never one that would also produce a string we
    /// ship when substituted: two right answers is a broken question, and the pool is small
    /// enough that checking every substitution costs nothing.
    static func clozeDistractors(for string: UsableString,
                                 at index: Int,
                                 pool: [UsableString],
                                 rng: inout GameRandom,
                                 limit: Int = 3) -> [String] {
        guard string.tokens.indices.contains(index) else { return [] }
        let answer = string.tokens[index]
        let own = Set(string.tokens.map(AnswerChecker.normalise))
        let shipped = Set(pool.map { AnswerChecker.normalise($0.display) })
        let sameCategory = Set(pool.filter { $0.category == string.category }.flatMap(\.tokens))

        var candidates: [(token: String, score: Int)] = []
        var seen = Set<String>()
        for other in pool where other.id != string.id {
            for token in other.tokens {
                let key = AnswerChecker.normalise(token)
                guard !key.isEmpty, !own.contains(key), seen.insert(key).inserted else { continue }
                var replaced = string.tokens
                replaced[index] = token
                guard !shipped.contains(AnswerChecker.normalise(replaced.joined(separator: " "))) else { continue }
                var score = 0
                if token.count == answer.count { score += 2 }
                if token.first == answer.first { score += 2 }
                if sameCategory.contains(token) { score += 1 }
                candidates.append((token, score))
            }
        }
        guard !candidates.isEmpty else { return [] }
        candidates.sort { $0.score != $1.score ? $0.score > $1.score : $0.token < $1.token }
        // Top scorer always, the rest sampled from the near band so a replay does not show the
        // same three every time.
        let head = candidates.prefix(1).map(\.token)
        let band = candidates.dropFirst().prefix(8).map(\.token)
        return Array((head + band.sampled(max(0, limit - head.count), using: &rng)).prefix(limit))
    }

    // MARK: Order fix

    /// The string with one adjacent pair swapped, and the index of the first token of that pair.
    /// Deterministic per string and salt.
    static func swapped(_ string: UsableString, rng: inout GameRandom) -> (tokens: [String], index: Int)? {
        guard string.tokens.count >= 3 else { return nil }
        let pairs = Array(0..<(string.tokens.count - 1))
        guard let i = pairs.sampled(1, using: &rng).first else { return nil }
        var tokens = string.tokens
        tokens.swapAt(i, i + 1)
        return (tokens, i)
    }
}

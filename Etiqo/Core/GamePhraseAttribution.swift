import Foundation

/// A country phrase that we are confident belongs to a given language.
///
/// This matters more than it looks. Belgium's phrase list is literally "Goedendag / Bonjour",
/// South Africa's mixes Zulu, English and Afrikaans, and Sri Lanka's Sinhala list ends with a
/// Tamil phrase. Handing a Dutch learner a French phrase would be worse than shipping nothing.
struct AttributedPhrase: Identifiable, Hashable {
    enum Confidence: String, Hashable, Comparable {
        case monolingual, script, token

        private var order: Int {
            switch self {
            case .monolingual: return 0
            case .script:      return 1
            case .token:       return 2
            }
        }
        static func < (a: Confidence, b: Confidence) -> Bool { a.order < b.order }
    }

    let phrase: Phrase
    let countryId: String
    let countryName: String
    let emojiFlag: String
    let confidence: Confidence

    var id: String { ItemKey.phrase(country: countryId, native: phrase.native) }

    var card: CustomsCard {
        CustomsCard(id: id,
                    native: phrase.native,
                    roman: phrase.roman,
                    english: phrase.english,
                    context: phrase.context,
                    countryId: countryId,
                    emojiFlag: emojiFlag)
    }

    /// Rough intent, used to pick distractors that are right somewhere else rather than nowhere.
    var intent: PhraseIntent { PhraseIntent.of(phrase) }
}

/// Coarse buckets over the English gloss. Good enough to make a farewell a plausible wrong
/// answer to a greeting, which is the whole point of the Read the room distractor rule.
enum PhraseIntent: String, Hashable, CaseIterable {
    case greeting, farewell, thanks, apology, request, question, money, food, other

    static func of(_ phrase: Phrase) -> PhraseIntent {
        let s = (phrase.english + " " + phrase.context).lowercased()
        if s.contains("goodbye") || s.contains("farewell") || s.contains("good night") || s.contains("leaving") { return .farewell }
        if s.contains("thank") { return .thanks }
        if s.contains("sorry") || s.contains("excuse") || s.contains("apolog") { return .apology }
        if s.contains("how much") || s.contains("price") || s.contains("bill") || s.contains("pay") || s.contains("cost") { return .money }
        if s.contains("hello") || s.contains("good morning") || s.contains("good afternoon") || s.contains("greeting") || s.contains("welcome") { return .greeting }
        if s.contains("please") || s.contains("help") || s.contains("could you") || s.contains("i would like") { return .request }
        if s.contains("where") || s.contains("what") || s.contains("do you speak") || s.hasSuffix("?") { return .question }
        if s.contains("eat") || s.contains("water") || s.contains("delicious") || s.contains("menu") { return .food }
        return .other
    }
}

enum PhraseAttribution {

    // MARK: Unicode blocks
    //
    // Hard-coded on purpose. `scripts.json` samples only 19 to 51 characters per system, so
    // deriving the ranges from the sampled `chars` would reject most real text.
    private static let blocks: [String: [ClosedRange<UInt32>]] = [
        "hiragana":      [0x3040...0x309F],
        "katakana":      [0x30A0...0x30FF],
        "kanji":         [0x4E00...0x9FFF, 0x3400...0x4DBF],
        "hanzi":         [0x4E00...0x9FFF, 0x3400...0x4DBF],
        "hangul":        [0xAC00...0xD7AF, 0x1100...0x11FF, 0x3130...0x318F],
        "cyrillic_ru":   [0x0400...0x04FF],
        "mongolian_cyr": [0x0400...0x04FF],
        "greek":         [0x0370...0x03FF],
        "arabic":        [0x0600...0x06FF, 0x0750...0x077F, 0xFB50...0xFDFF],
        "hebrew":        [0x0590...0x05FF],
        "thai":          [0x0E00...0x0E7F],
        "lao":           [0x0E80...0x0EFF],
        "devanagari":    [0x0900...0x097F],
        "bengali":       [0x0980...0x09FF],
        "tamil":         [0x0B80...0x0BFF],
        "sinhala":       [0x0D80...0x0DFF],
        "khmer":         [0x1780...0x17FF],
        "burmese":       [0x1000...0x109F],
        "amharic":       [0x1200...0x137F],
        "georgian":      [0x10A0...0x10FF, 0x1C90...0x1CBF],
        "armenian":      [0x0530...0x058F],
    ]

    static func ranges(for scriptId: String) -> [ClosedRange<UInt32>] { blocks[scriptId] ?? [] }

    static func contains(_ text: String, scriptId: String) -> Bool {
        let rs = ranges(for: scriptId)
        guard !rs.isEmpty else { return false }
        for scalar in text.unicodeScalars where rs.contains(where: { $0.contains(scalar.value) }) {
            return true
        }
        return false
    }

    // MARK: Tokens

    /// Tokens of three characters or more, case folded, punctuation stripped.
    static func tokens(_ text: String) -> Set<String> {
        let cleaned = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        let parts = cleaned.split { !$0.isLetter && !$0.isNumber }
        return Set(parts.map(String.init).filter { $0.count >= 3 })
    }

    static func lexiconTokens(_ lexicon: Lexicon) -> Set<String> {
        var set = Set<String>()
        for w in lexicon.words {
            set.formUnion(tokens(w.native))
            set.formUnion(tokens(w.roman))
        }
        return set
    }

    // MARK: The pool

    /// Three rules, in order: monolingual country, script match, lexicon token overlap.
    /// Deterministic and pure, so the self check can assert on it.
    static func pool(for code: String,
                     countries: [Country],
                     lexicon: Lexicon?,
                     scriptIds: [String]) -> [AttributedPhrase] {
        let lexTokens = lexicon.map(lexiconTokens) ?? []
        var out: [AttributedPhrase] = []
        var seen = Set<String>()

        for country in countries {
            let refs = country.languageList
            guard refs.contains(where: { $0.code == code }) else { continue }
            let monolingual = refs.count == 1

            for phrase in country.phrases {
                var confidence: AttributedPhrase.Confidence?
                if monolingual {
                    confidence = .monolingual
                } else if scriptIds.contains(where: { contains(phrase.native, scriptId: $0) }) {
                    confidence = .script
                } else if !lexTokens.isEmpty, scriptIds.isEmpty || !phraseIsAnotherScript(phrase, refs: refs, own: scriptIds) {
                    let phraseTokens = tokens(phrase.native).union(tokens(phrase.roman))
                    if !phraseTokens.isDisjoint(with: lexTokens) { confidence = .token }
                }
                guard let confidence else { continue }
                let id = ItemKey.phrase(country: country.id, native: phrase.native)
                guard seen.insert(id).inserted else { continue }
                out.append(AttributedPhrase(phrase: phrase,
                                            countryId: country.id,
                                            countryName: country.name,
                                            emojiFlag: country.emojiFlag,
                                            confidence: confidence))
            }
        }
        // Stable order: confidence first, then country, then the phrase itself. No Set iteration,
        // because Set order is not stable between launches and this feeds a seeded builder.
        return out.sorted {
            if $0.confidence != $1.confidence { return $0.confidence < $1.confidence }
            if $0.countryId != $1.countryId { return $0.countryId < $1.countryId }
            return $0.phrase.native < $1.phrase.native
        }
    }

    /// A phrase written in a sibling language's script is never ours, whatever its tokens say.
    private static func phraseIsAnotherScript(_ phrase: Phrase, refs: [LanguageRef], own: [String]) -> Bool {
        let others = refs.flatMap(\.scriptIds).filter { !own.contains($0) }
        return others.contains { contains(phrase.native, scriptId: $0) }
    }
}

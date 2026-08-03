import Foundation

// MARK: - Interference
//
// Distractors used to be "three other words from the same category, at random". That makes
// "left / water / seven / sorry" as likely as "left / right / straight on / where is", and only
// the second of those is a real question. A four way whose wrong answers are obviously wrong is
// a one way with decoration.
//
// The score below ranks how easily one item could be mistaken for another. Normal questions take
// the top scorer plus two sampled from the near band, so a stop does not always show the same
// three. Closers take from the bottom half, deliberately: the tail of a stop is the one place in
// the game where the distractors are meant to be easy.

enum Confusion {

    // MARK: Words, on the native form

    /// How easily `b` could be mistaken for `a`. Higher is more confusable.
    static func score(_ a: LexWord, _ b: LexWord) -> Int {
        var s = 0
        if a.category == b.category { s += 3 }
        if a.native.first == b.native.first { s += 2 }
        if a.native.count == b.native.count { s += 1 }
        let ra = AnswerChecker.normalise(a.roman), rb = AnswerChecker.normalise(b.roman)
        if !ra.isEmpty && !rb.isEmpty {
            switch AnswerChecker.levenshtein(ra, rb) {
            case 0...1: s += 4
            case 2:     s += 3
            case 3:     s += 1
            default:    break
            }
        }
        if syllables(a) == syllables(b) { s += 1 }
        return s
    }

    /// Options that are glosses are confusable for different reasons than options that are native
    /// forms. "left" against "right" is a real question; "left" against "seven" is not, however
    /// close the two native words happen to look.
    static func glossScore(_ a: LexWord, _ b: LexWord) -> Int {
        var s = 0
        if a.category == b.category { s += 3 }
        // Both single words, or both phrases. "water" against "where is the bathroom" is not a
        // question anybody gets wrong.
        if isPhrase(a.english) == isPhrase(b.english) { s += 2 }
        if a.english.first == b.english.first { s += 1 }
        let la = AnswerChecker.normalise(a.english), lb = AnswerChecker.normalise(b.english)
        if !la.isEmpty && !lb.isEmpty && AnswerChecker.levenshtein(la, lb) <= 2 { s += 2 }
        return s
    }

    private static func isPhrase(_ s: String) -> Bool { s.contains(" ") }

    private static func syllables(_ w: LexWord) -> Int {
        w.roman.split(whereSeparator: { $0 == "-" || $0 == " " }).count
    }

    // MARK: Selection

    /// The score a top distractor should reach for the question to be worth asking. Where nothing
    /// in the pool reaches it the question is still emitted, because refusing it would cost a slot
    /// for no gain.
    static let nearFloor = 4

    /// Near set: the top scorer, then two sampled from ranks 2 to 8.
    static func near(_ word: LexWord,
                     in pool: [LexWord],
                     scoring: (LexWord, LexWord) -> Int = score,
                     excluding excluded: Set<String> = [],
                     count: Int = 3,
                     rng: inout GameRandom) -> [LexWord] {
        let ranked = rank(word, in: pool, scoring: scoring, excluding: excluded)
        guard !ranked.isEmpty else { return [] }
        var out = [ranked[0]]
        let band = Array(ranked.dropFirst().prefix(8))
        out += band.sampled(max(0, count - 1), using: &rng)
        return Array(out.prefix(count))
    }

    /// Far set: sampled from the bottom half of the ranking. Closers only.
    static func far(_ word: LexWord,
                    in pool: [LexWord],
                    scoring: (LexWord, LexWord) -> Int = score,
                    excluding excluded: Set<String> = [],
                    count: Int = 3,
                    rng: inout GameRandom) -> [LexWord] {
        let ranked = rank(word, in: pool, scoring: scoring, excluding: excluded)
        guard !ranked.isEmpty else { return [] }
        let half = ranked.suffix(max(count, ranked.count / 2))
        return Array(half).sampled(count, using: &rng)
    }

    /// Recency is a preference, not a constraint. A word that was the correct answer two questions
    /// ago goes to the back of the ranking rather than out of the pool, which is what `assemble`
    /// already does with the same set. Dropping it costs the question outright, and under the
    /// curriculum gate the first teaching stop of a course has exactly three other words in it:
    /// excluding two of them left one distractor and the stop lost half its questions.
    private static func rank(_ word: LexWord,
                             in pool: [LexWord],
                             scoring: (LexWord, LexWord) -> Int,
                             excluding excluded: Set<String>) -> [LexWord] {
        let scored = pool.filter { $0.id != word.id }
            .map { (word: $0, score: scoring(word, $0), recent: excluded.contains($0.id)) }
            // Deterministic tie break on id, so the ranking is stable between launches.
            .sorted {
                if $0.recent != $1.recent { return !$0.recent }
                return $0.score != $1.score ? $0.score > $1.score : $0.word.id < $1.word.id
            }
        return scored.map(\.word)
    }

    // MARK: Characters

    /// Same row is most of it, and the existing duplicate reading guard still applies on top:
    /// two letters both romanised "hä" make a question with two right answers.
    static func charScore(_ a: ScriptChar, _ b: ScriptChar, sameRow: Bool) -> Int {
        var s = 0
        if sameRow { s += 4 }
        if a.r.first?.lowercased() == b.r.first?.lowercased() { s += 2 }
        if a.c.count == b.c.count { s += 1 }
        return s
    }

    static func nearChars(_ char: ScriptChar,
                          rowChars: [ScriptChar],
                          allChars: [ScriptChar],
                          count: Int = 3,
                          rng: inout GameRandom) -> [ScriptChar] {
        let rowIds = Set(rowChars.map(\.id))
        var seenChars: Set<String> = [char.c]
        var seenReadings: Set<String> = [char.r.lowercased()]
        let admitted = allChars.filter { candidate in
            guard seenChars.insert(candidate.c).inserted else { return false }
            return seenReadings.insert(candidate.r.lowercased()).inserted
        }
        let ranked = admitted
            .map { (char: $0, score: charScore(char, $0, sameRow: rowIds.contains($0.id))) }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.char.id < $1.char.id }
            .map(\.char)
        guard !ranked.isEmpty else { return [] }
        var out = [ranked[0]]
        out += Array(ranked.dropFirst().prefix(8)).sampled(max(0, count - 1), using: &rng)
        return Array(out.prefix(count))
    }

    // MARK: Position bias
    //
    // Over a twelve slot stop, a fair shuffle produces runs of three or four consecutive "it is
    // the second one" as a normal outcome, and learners find that pattern faster than they find
    // the vocabulary.

    /// Shuffles until the correct answer does not land on the index the last two correct answers
    /// landed on. Four attempts, then accept: this must never fail to build a question.
    static func shuffle(_ options: [ChoiceOption],
                        correctId: String,
                        recentIndices: [Int],
                        rng: inout GameRandom) -> (options: [ChoiceOption], index: Int)? {
        var best: ([ChoiceOption], Int)?
        let banned: Int? = recentIndices.count >= 2 && recentIndices.suffix(2).allSatisfy({ $0 == recentIndices[recentIndices.count - 1] })
            ? recentIndices[recentIndices.count - 1]
            : nil
        for _ in 0..<4 {
            var shuffled = options
            shuffled.shuffle(using: &rng)
            guard let index = shuffled.firstIndex(where: { $0.id == correctId }) else { return nil }
            if best == nil { best = (shuffled, index) }
            if index != banned { return (shuffled, index) }
        }
        return best
    }
}

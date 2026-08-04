import SwiftUI

// MARK: - Writing systems

struct ScriptChar: Codable, Hashable, Identifiable {
    let c: String
    let r: String
    var id: String { c + r }
}

struct ScriptRow: Codable, Hashable, Identifiable {
    let label: String
    let note: String
    let chars: [ScriptChar]
    /// The stable id `scripts.json` now carries, "hiragana.dakuten", which a course file names in
    /// `prologueScriptRows` and `teachesScriptRows` to say when this row is taught.
    ///
    /// Separate from `id`, which is the label and is what the UI has always keyed on. Falls back
    /// to the label so a row without one still decodes, though every row in the shipped file has
    /// had one since the scripts were extended.
    let rowId: String

    var id: String { label }

    enum CodingKeys: String, CodingKey {
        case label, note, chars
        case rowId = "id"
    }

    // Hand written because a synthesized decoder throws on a missing key rather than applying the
    // property default, which is the trap this project has fallen into five times.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        chars = try c.decodeIfPresent([ScriptChar].self, forKey: .chars) ?? []
        rowId = try c.decodeIfPresent(String.self, forKey: .rowId)?.nonEmpty ?? label
    }
}

struct WritingScript: Codable, Hashable, Identifiable {
    let id: String
    let name: String
    let nativeName: String
    let kind: String
    let direction: String
    let summary: String
    let learnFirst: String
    let rows: [ScriptRow]

    var isRightToLeft: Bool { direction == "rtl" }
    var characterCount: Int { rows.reduce(0) { $0 + $1.chars.count } }
}

struct LatinVariant: Codable, Hashable {
    let name: String
    let note: String
    let chars: [ScriptChar]
}

struct ScriptBundle: Codable {
    let scripts: [String: WritingScript]
    let latinBase: [ScriptChar]
    let latinExtras: [String: LatinVariant]
}

/// One official language of a country, with the writing system(s) it uses.
struct LanguageRef: Codable, Hashable, Identifiable {
    let name: String
    let code: String
    let scriptIds: [String]
    let latinKey: String?
    let note: String

    var id: String { code }
    var usesLatin: Bool { scriptIds.isEmpty && latinKey != nil }
    /// No script and no Latin fallback means the language has no written form at all, which in
    /// this dataset means a signed language. It needs different copy, not an empty word list.
    var isUnwritten: Bool { scriptIds.isEmpty && latinKey == nil }
}

// MARK: - Vocabulary

/// The display taxonomy a stop shows on its card. It is not the curriculum: an authored course
/// carries a CEFR unit as a second, orthogonal axis, and this stays the thing the learner reads.
///
/// The first eight are the phrasebook's own categories and every word in `lexicons.json` is in one
/// of them. The rest exist because a closed eight-case enum cannot express an A1 syllabus, and they
/// are only ever produced by an authored course file's `topic`.
///
/// **Why adding cases here is safe**, written down because it looks like the kind of change that
/// breaks a shipped app and is not: `LexCategory` is decoded from exactly one file, `lexicons.json`,
/// which never contains the new values, so no decode can start failing. And it is not persisted in
/// any save file, so no learner's progress is keyed on it and none can be affected. Removing or
/// renaming one of the original eight would break both of those things, which is why nothing above
/// the fold is touched: the eight raw values are frozen.
enum LexCategory: String, Codable, CaseIterable, Identifiable {
    case greetings, survival, numbers, directions, food, shopping, time, emergency
    case family, people, home, work, travel, health, weather, colours, verbs, describing, smalltalk

    var id: String { rawValue }

    /// The eight the phrasebook uses, and the only ones `lexicons.json` can produce.
    ///
    /// Anything walking categories to find real words wants this rather than `allCases`. In a
    /// phrasebook course the eleven course-only cases hold no words at all, so a distractor drawn
    /// from one of them comes back empty and the exercise that asked for it is silently dropped.
    static let phrasebook: [LexCategory] = [
        .greetings, .survival, .numbers, .directions, .food, .shopping, .time, .emergency,
    ]

    var title: String {
        switch self {
        case .greetings:  return "Greetings"
        case .survival:   return "Survival"
        case .numbers:    return "Numbers"
        case .directions: return "Getting around"
        case .food:       return "Eating out"
        case .shopping:   return "Money & shops"
        case .time:       return "Time"
        case .emergency:  return "Emergency"
        case .family:     return "Family"
        case .people:     return "People"
        case .home:       return "At home"
        case .work:       return "Work & study"
        case .travel:     return "Travel"
        case .health:     return "Health"
        case .weather:    return "Weather"
        case .colours:    return "Colours"
        case .verbs:      return "Everyday verbs"
        case .describing: return "Describing things"
        case .smalltalk:  return "Small talk"
        }
    }

    var symbol: String {
        switch self {
        case .greetings:  return "hand.wave.fill"
        case .survival:   return "lifepreserver.fill"
        case .numbers:    return "number"
        case .directions: return "signpost.right.fill"
        case .food:       return "fork.knife"
        case .shopping:   return "creditcard.fill"
        case .time:       return "clock.fill"
        case .emergency:  return "cross.case.fill"
        case .family:     return "figure.2.and.child.holdinghands"
        case .people:     return "person.2.fill"
        case .home:       return "house.fill"
        case .work:       return "briefcase.fill"
        case .travel:     return "airplane"
        case .health:     return "stethoscope"
        case .weather:    return "cloud.sun.fill"
        case .colours:    return "paintpalette.fill"
        case .verbs:      return "figure.walk"
        case .describing: return "ruler.fill"
        case .smalltalk:  return "bubble.left.and.bubble.right.fill"
        }
    }

    var tint: Color {
        switch self {
        case .emergency: return CU.C.danger
        case .survival:  return CU.C.warning
        case .greetings: return CU.C.jade
        default:         return CU.C.brand
        }
    }
}

struct LexWord: Codable, Hashable, Identifiable {
    let native: String
    let roman: String
    let english: String
    let category: LexCategory

    var id: String { "\(native)|\(english)" }
    /// Latin-script languages repeat the word in `roman`; no need to show it twice.
    var showsRoman: Bool {
        !roman.isEmpty && roman.compare(native, options: .caseInsensitive) != .orderedSame
    }
}

struct Lexicon: Codable, Hashable {
    let code: String
    let language: String
    let note: String
    let pronunciationTips: [String]
    let words: [LexWord]

    func words(in category: LexCategory) -> [LexWord] { words.filter { $0.category == category } }
}

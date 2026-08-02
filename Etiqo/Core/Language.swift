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
    var id: String { label }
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

enum LexCategory: String, Codable, CaseIterable, Identifiable {
    case greetings, survival, numbers, directions, food, shopping, time, emergency

    var id: String { rawValue }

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

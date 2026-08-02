import SwiftUI

// MARK: - Module categories

enum ModuleCategory: String, Codable, CaseIterable, Identifiable, Hashable {
    case greetings
    case dining
    case giftsHospitality
    case communication
    case dressAppearance
    case businessWork
    case publicLife
    case beliefsTaboos

    var id: String { rawValue }

    var title: String {
        switch self {
        case .greetings:        return "Greetings"
        case .dining:           return "Dining"
        case .giftsHospitality: return "Gifts & Hosting"
        case .communication:    return "Communication"
        case .dressAppearance:  return "Dress"
        case .businessWork:     return "Business"
        case .publicLife:       return "Public Life"
        case .beliefsTaboos:    return "Beliefs & Taboos"
        }
    }

    /// Longer form used on the module detail header.
    var subtitle: String {
        switch self {
        case .greetings:        return "How to say hello without getting it wrong"
        case .dining:           return "Table manners, meal times and paying"
        case .giftsHospitality: return "Visiting homes and giving gifts"
        case .communication:    return "Directness, silence, humour and eye contact"
        case .dressAppearance:  return "What to wear, and where it matters"
        case .businessWork:     return "Meetings, hierarchy and working norms"
        case .publicLife:       return "Transport, queues, tipping and space"
        case .beliefsTaboos:    return "Religion, sensitivities and hard don'ts"
        }
    }

    var symbol: String {
        switch self {
        case .greetings:        return "hand.wave.fill"
        case .dining:           return "fork.knife"
        case .giftsHospitality: return "gift.fill"
        case .communication:    return "bubble.left.and.bubble.right.fill"
        case .dressAppearance:  return "tshirt.fill"
        case .businessWork:     return "briefcase.fill"
        case .publicLife:       return "tram.fill"
        case .beliefsTaboos:    return "exclamationmark.triangle.fill"
        }
    }
}

// MARK: - Severity

enum Severity: String, Codable, Hashable {
    case essential
    case important
    case goodToKnow = "good-to-know"

    var label: String {
        switch self {
        case .essential:  return "Essential"
        case .important:  return "Important"
        case .goodToKnow: return "Good to know"
        }
    }

    var symbol: String {
        switch self {
        case .essential:  return "exclamationmark.circle.fill"
        case .important:  return "star.circle.fill"
        case .goodToKnow: return "lightbulb.circle.fill"
        }
    }

    /// Sorting weight — essentials surface first.
    var rank: Int {
        switch self {
        case .essential:  return 0
        case .important:  return 1
        case .goodToKnow: return 2
        }
    }
}

// MARK: - Content

struct CountryTheme: Codable, Hashable {
    let primary: String
    let secondary: String
    let accent: String
    let deep: String
    let onPrimary: String
}

struct CultureProfile: Codable, Hashable {
    let formality: Int
    let punctuality: Int
    let directness: Int
    let personalSpace: Int
    let hierarchy: Int
    let expressiveness: Int

    /// Ordered for radar/bar display, with the labels shown to the user at each pole.
    var dimensions: [(name: String, value: Int, low: String, high: String)] {
        [
            ("Formality",     formality,      "Casual",    "Formal"),
            ("Punctuality",   punctuality,    "Flexible",  "To the minute"),
            ("Directness",    directness,     "Indirect",  "Blunt"),
            ("Personal space", personalSpace, "Close",     "Roomy"),
            ("Hierarchy",     hierarchy,      "Flat",      "Rank-based"),
            ("Expressiveness", expressiveness, "Reserved", "Animated"),
        ]
    }
}

struct Greeting: Codable, Hashable {
    let native: String
    let roman: String
    let english: String
    let note: String
}

struct Rule: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let body: String
    let severity: Severity
    let doThis: String
    let dontDo: String
}

struct Module: Codable, Hashable, Identifiable {
    let id: String
    let category: ModuleCategory
    let intro: String
    let rules: [Rule]
}

struct QuizQuestion: Codable, Hashable, Identifiable {
    let id: String
    let question: String
    let options: [String]
    let answer: Int
    let explanation: String
    let difficulty: Int
    let category: ModuleCategory

    var isValid: Bool { options.count == 4 && options.indices.contains(answer) }
}

struct Phrase: Codable, Hashable {
    let native: String
    let roman: String
    let english: String
    let context: String

    /// True when the language is written in Latin script, so we can avoid showing
    /// an identical romanisation twice.
    var showsRomanization: Bool {
        roman.caseInsensitiveCompare(native) != .orderedSame && !roman.isEmpty
    }
}

struct Taboo: Codable, Hashable, Identifiable {
    let title: String
    let why: String
    var id: String { title }
}

struct Gesture: Codable, Hashable, Identifiable {
    let gesture: String
    let meaning: String
    let warning: Bool
    var id: String { gesture }
}

struct Tipping: Codable, Hashable {
    let summary: String
    let restaurant: String
    let taxi: String
    let hotel: String
    let cafeBar: String

    var rows: [(String, String, String)] {
        [
            ("Restaurant", restaurant, "fork.knife"),
            ("Taxi",       taxi,       "car.fill"),
            ("Hotel",      hotel,      "bed.double.fill"),
            ("Café / bar", cafeBar,    "cup.and.saucer.fill"),
        ].filter { !$0.1.isEmpty }
    }
}

struct Country: Codable, Hashable, Identifiable {
    let id: String
    let name: String
    let officialName: String
    let capital: String
    let region: String
    let subregion: String
    let languages: [String]
    let languageRefs: [LanguageRef]?
    let currencyCode: String
    let currencyName: String
    let currencySymbol: String
    let demonym: String
    let emojiFlag: String
    let callingCode: String
    let tier: String
    let latitude: Double
    let longitude: Double
    let tagline: String
    let overview: String
    let bestPhrase: String
    let theme: CountryTheme
    let cultureProfile: CultureProfile
    let greeting: Greeting
    let modules: [Module]
    let quiz: [QuizQuestion]
    let phrases: [Phrase]
    let etiquetteChecklist: [String]
    let taboos: [Taboo]
    let gestures: [Gesture]
    let funFacts: [String]
    let tipping: Tipping

    // MARK: Derived

    var isDeep: Bool { tier == "deep" }
    var flagAsset: String { "Flags/\(id)" }
    var ruleCount: Int { modules.reduce(0) { $0 + $1.rules.count } }
    var validQuiz: [QuizQuestion] { quiz.filter(\.isValid) }
    var essentialRules: [Rule] { modules.flatMap(\.rules).filter { $0.severity == .essential } }
    var primaryLanguage: String { languages.first ?? "" }
    /// Official languages with their writing systems. Falls back to bare names if the
    /// bundle predates language data.
    var languageList: [LanguageRef] {
        languageRefs ?? languages.prefix(3).map {
            LanguageRef(name: $0, code: $0.lowercased(), scriptIds: [], latinKey: nil, note: "")
        }
    }

    /// Every rule in a stable order, used for "all rules" browsing and search.
    var allRules: [(module: Module, rule: Rule)] {
        modules.flatMap { m in m.rules.map { (m, $0) } }
    }

    func module(_ category: ModuleCategory) -> Module? {
        modules.first { $0.category == category }
    }

    /// Continent bucket used for grouping in Explore.
    var continent: String { region }

    var searchHaystack: String {
        "\(name) \(officialName) \(capital) \(demonym) \(languages.joined(separator: " ")) \(region) \(subregion)".lowercased()
    }
}

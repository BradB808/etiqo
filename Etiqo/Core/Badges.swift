import SwiftUI

struct Badge: Identifiable, Equatable {

    enum Rarity: Int, Comparable, CaseIterable {
        case common, rare, epic, legendary
        static func < (a: Rarity, b: Rarity) -> Bool { a.rawValue < b.rawValue }

        var label: String {
            switch self {
            case .common: return "Common"
            case .rare: return "Rare"
            case .epic: return "Epic"
            case .legendary: return "Legendary"
            }
        }
        var tint: Color {
            switch self {
            case .common:    return CU.C.textSoft
            case .rare:      return CU.C.brand
            case .epic:      return CU.C.jade
            case .legendary: return CU.C.gold
            }
        }
    }

    enum Family: String, CaseIterable {
        case journey = "Journey"
        case collection = "Collection"
        case mastery = "Mastery"
        case curiosity = "Curiosity"
        case consistency = "Consistency"
    }

    let id: String
    let title: String
    let detail: String
    let symbol: String
    let rarity: Rarity
    let family: Family
    let isEarned: (ProgressStore) -> Bool
    /// 0…1 toward unlocking, shown on the locked tile.
    let progress: (ProgressStore) -> Double

    static func == (a: Badge, b: Badge) -> Bool { a.id == b.id }

    // Helpers
    private static func ratio(_ n: Int, _ d: Int) -> Double { d <= 0 ? 1 : min(1, Double(n) / Double(d)) }
    private static func stamps(_ s: ProgressStore) -> Int { s.stampedIds.count }
    private static func seals(_ s: ProgressStore) -> Int { s.sealedIds.count }
    private static func regions(_ s: ProgressStore) -> Int { s.regionsCovered.count }

    private static func count(_ id: String, _ title: String, _ detail: String, _ symbol: String,
                              _ rarity: Rarity, _ family: Family, _ target: Int,
                              _ value: @escaping (ProgressStore) -> Int) -> Badge {
        Badge(id: id, title: title, detail: detail, symbol: symbol, rarity: rarity, family: family,
              isEarned: { value($0) >= target },
              progress: { ratio(value($0), target) })
    }

    // MARK: Catalog

    static let all: [Badge] = [

        // Journey
        count("first-rule", "First Steps", "Read your first cultural rule.", "shoeprints.fill", .common, .journey, 1,
              { $0.data.countries.values.reduce(0) { $0 + $1.rulesRead.count } }),
        count("first-module", "Briefing Complete", "Finish your first module.", "checkmark.rectangle.stack.fill", .common, .journey, 1,
              { $0.data.countries.values.reduce(0) { $0 + $1.memory.count } }),
        count("first-quiz", "Pop Quiz", "Complete your first quiz.", "questionmark.circle.fill", .common, .journey, 1,
              { $0.data.countries.values.reduce(0) { $0 + $1.quizAttempts } }),
        count("briefed-5", "Well Briefed", "Open every module in 5 destinations.", "book.pages.fill", .rare, .journey, 5,
              { $0.data.countries.values.filter(\.allModulesOpened).count }),
        count("started-15", "Itchy Feet", "Start learning 15 destinations.", "figure.walk.motion", .rare, .journey, 15,
              { $0.startedCountryIds.count }),
        count("started-40", "Perpetual Departure", "Start learning 40 destinations.", "airplane.departure", .epic, .journey, 40,
              { $0.startedCountryIds.count }),

        // Collection
        count("stamp-1", "Stamped", "Earn your first passport stamp.", "checkmark.seal.fill", .common, .collection, 1, stamps),
        count("stamp-5", "Filling Up", "Earn 5 passport stamps.", "book.closed.fill", .rare, .collection, 5, stamps),
        count("stamp-20", "Seasoned", "Earn 20 passport stamps.", "books.vertical.fill", .epic, .collection, 20, stamps),
        count("stamp-50", "World Citizen", "Earn 50 passport stamps.", "globe.desk.fill", .epic, .collection, 50, stamps),
        count("stamp-100", "Century Club", "Earn 100 passport stamps.", "trophy.fill", .legendary, .collection, 100, stamps),
        count("stamp-200", "The Whole World", "Stamp every destination in Etiqo.", "globe", .legendary, .collection, 200, stamps),

        count("region-2", "Crossing Over", "Stamp destinations on 2 continents.", "arrow.left.arrow.right.circle.fill", .common, .collection, 2, regions),
        count("region-3", "Three Continents", "Stamp destinations on 3 continents.", "globe.americas.fill", .rare, .collection, 3, regions),
        count("region-5", "Every Corner", "Stamp destinations on all 5 continents.", "globe.central.south.asia.fill", .legendary, .collection, 5, regions),

        // Mastery
        count("seal-1", "Sealed", "Seal your first destination, proof it stuck two weeks later.", "seal.fill", .rare, .mastery, 1, seals),
        count("seal-5", "It Stuck", "Seal 5 destinations.", "rosette", .epic, .mastery, 5, seals),
        count("seal-25", "Deep Knowledge", "Seal 25 destinations.", "medal.fill", .legendary, .mastery, 25, seals),
        count("perfect-1", "Flawless", "Score 100% on a quiz.", "star.circle.fill", .rare, .mastery, 1, { $0.data.perfectQuizzes }),
        count("perfect-10", "Perfectionist", "Score 100% on ten quizzes.", "sparkles", .epic, .mastery, 10, { $0.data.perfectQuizzes }),
        count("combo-8", "On a Roll", "Answer 8 in a row correctly.", "flame.circle.fill", .rare, .mastery, 8, { $0.data.bestCombo }),
        count("combo-20", "Unstoppable", "Answer 20 in a row correctly.", "bolt.circle.fill", .epic, .mastery, 20, { $0.data.bestCombo }),
        count("correct-100", "Sharp Eye", "Get 100 questions right.", "target", .rare, .mastery, 100, { $0.data.totalCorrect }),
        count("correct-500", "Encyclopedic", "Get 500 questions right.", "brain.head.profile", .legendary, .mastery, 500, { $0.data.totalCorrect }),
        Badge(id: "accuracy-90", title: "Well Read", detail: "Hold 90% accuracy over 100+ questions.",
              symbol: "scope", rarity: .epic, family: .mastery,
              isEarned: { $0.data.totalAnswered >= 100 && $0.data.accuracy >= 0.9 },
              progress: { min(1, Double($0.data.totalAnswered) / 100) }),

        // Curiosity
        count("phrases-25", "Phrasebook", "Learn 25 phrases.", "text.bubble.fill", .rare, .curiosity, 25,
              { $0.data.countries.values.reduce(0) { $0 + $1.phrasesLearned.count } }),
        count("phrases-100", "Polyglot", "Learn 100 phrases.", "character.bubble.fill", .epic, .curiosity, 100,
              { $0.data.countries.values.reduce(0) { $0 + $1.phrasesLearned.count } }),
        count("rules-250", "Student of the World", "Read 250 rules.", "text.book.closed.fill", .rare, .curiosity, 250,
              { $0.data.countries.values.reduce(0) { $0 + $1.rulesRead.count } }),
        count("rules-1000", "Scholar", "Read 1,000 rules.", "graduationcap.fill", .legendary, .curiosity, 1000,
              { $0.data.countries.values.reduce(0) { $0 + $1.rulesRead.count } }),
        count("favourites-10", "Shortlist", "Save 10 destinations to your list.", "heart.fill", .common, .curiosity, 10,
              { $0.data.countries.values.filter(\.isFavourite).count }),

        // Consistency
        count("daily-1", "Daily Habit", "Complete your first Today's Five.", "sun.max.fill", .common, .consistency, 1,
              { $0.data.history.filter(\.challengeDone).count }),
        count("daily-25", "Ritual", "Complete 25 daily challenges.", "checklist", .epic, .consistency, 25,
              { $0.data.history.filter(\.challengeDone).count }),
        count("streak-3", "Warming Up", "Reach a 3-day streak.", "flame.fill", .common, .consistency, 3, { $0.data.longestStreak }),
        count("streak-7", "Week Abroad", "Reach a 7-day streak.", "calendar.badge.checkmark", .rare, .consistency, 7, { $0.data.longestStreak }),
        count("streak-30", "Long Haul", "Reach a 30-day streak.", "calendar.badge.clock", .epic, .consistency, 30, { $0.data.longestStreak }),
        count("week-ring", "Full Week", "Hit the weekly ring target.", "circle.circle.fill", .rare, .consistency, ProgressStore.weeklyTarget,
              { $0.activeDaysThisWeek }),
        count("level-10", "Frequent Flyer", "Reach level 10.", "chart.line.uptrend.xyaxis", .rare, .consistency, 10, { $0.level }),
        count("level-25", "Mile High", "Reach level 25.", "airplane.circle.fill", .epic, .consistency, 25, { $0.level }),
    ]

    static func byId(_ id: String) -> Badge? { all.first { $0.id == id } }
    static func family(_ f: Family) -> [Badge] { all.filter { $0.family == f } }
}

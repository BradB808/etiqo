import Foundation

// MARK: - What the planner exists to fix
//
// Nothing in the factory used to track what had already been asked. `Context` carried the course,
// the stop, the tier, memory, countries, tips, an rng and a counter, and every template loop was
// free to re-emit anything at any distance. That is why a present card showing ありがとう /
// a-ri-ga-toh / thank you was followed immediately by "ありがとう (a-ri-ga-toh) means?" with the
// romanisation still on screen: a gap of zero.
//
// The planner is the record that was missing. Templates stop being `while graded < target` loops
// and become declarations of intent, and the planner schedules them under two hard rules:
//
//   R1  No two graded slots sharing any item key sit closer than `minGap` apart.
//   R2  The nth graded touch of an item is at a strictly higher demand than the (n-1)th.
//
// Neither rule is ever relaxed. When a stop cannot honour them it is shortened. A short stop is
// fine. A stop that asks the same thing twice in a row is not.

/// What a slot is about. `set` is `matchPairs` and `oddOneOut`, which grade several keys at once
/// and therefore hold the gap ledger for every one of them.
indirect enum PlanTarget: Hashable {
    case word(String)                                  // LexWord.id
    case character(scriptId: String, char: String)
    case string(String)                                // UsableString.id
    case grammarPoint(String)                          // GrammarPoint.id
    case phrase(String)                                // AttributedPhrase.id
    case tip(Int)                                      // pronunciation tip index
    case note                                          // the lexicon note, one per course
    case set([PlanTarget])

    var itemKeys: [String] {
        switch self {
        case .word(let id):                    return [ItemKey.word(id)]
        case .character(let script, let char):  return [ItemKey.character(script: script, char: char)]
        case .string(let id):                  return [ItemKey.string(id)]
        case .grammarPoint(let id):            return [ItemKey.grammar(id)]
        case .phrase(let id):                  return [id]
        case .tip:                             return []
        // Not a memory key, and never written to a save file. The planner needs *something* to
        // pair the note card with its own question by, and the note exercises carry no keys of
        // their own precisely because a note is not an item that decays.
        case .note:                            return ["n:note"]
        case .set(let members):                return members.flatMap(\.itemKeys)
        }
    }

    /// Stable, human readable, and the last tie break in every ordering decision the planner
    /// makes, so a course rebuilt on a later launch schedules identically.
    var id: String {
        switch self {
        case .word(let id):                    return "w|\(id)"
        case .character(let script, let char):  return "c|\(script)|\(char)"
        case .string(let id):                  return "s|\(id)"
        case .grammarPoint(let id):            return "g|\(id)"
        case .phrase(let id):                  return "p|\(id)"
        case .tip(let i):                      return "t|\(i)"
        case .note:                            return "n|note"
        case .set(let members):                return "set|" + members.map(\.id).sorted().joined(separator: ",")
        }
    }

    var isSet: Bool { if case .set = self { return true }; return false }

    var wordId: String? { if case .word(let id) = self { return id }; return nil }
}

/// One graded slot, before the factory turns it into a concrete exercise.
struct PlanSlot: Hashable {
    var target: PlanTarget
    var demand: Demand
    /// Ordered preferences inside the demand level. The factory walks these and falls back
    /// within the same level, never to an easier one.
    var prefs: [ExerciseKind]
    /// Set for the reserved tail, where distractors are chosen far rather than near.
    var isCloser: Bool = false
}

enum PlanItem: Hashable {
    case present(PlanTarget)
    case graded(PlanSlot)
}

struct SessionPlan: Hashable {
    var items: [PlanItem] = []
    /// Touches the planner had to drop to keep R1. Non zero is normal on a short stop and is
    /// reported by the DEBUG self check rather than hidden.
    var dropped: Int = 0

    var slots: [PlanSlot] {
        items.compactMap { if case .graded(let s) = $0 { return s }; return nil }
    }
    var presents: [PlanTarget] {
        items.compactMap { if case .present(let t) = $0 { return t }; return nil }
    }
}

// MARK: - The bill

/// One line of a stop's declaration of intent: this target, this many times, entering here.
struct DemandBillEntry: Hashable {
    var target: PlanTarget
    var touches: Int
    var mastery: Double
    /// The hardest level this course can actually build for this item. Per item, never per
    /// language: a Chinese word with no tile split reaches D2 and the planner spends the freed
    /// slot on a different item rather than repeating the D2 question.
    var ceiling: Demand
    /// Set items sit at a fixed level and never advance an item's ladder. A match up does not
    /// test a word harder than the drill before it, and odd one out tests the category.
    var fixedDemand: Demand? = nil
    /// An explicit ladder, for targets whose levels are not consecutive. A grammar point goes
    /// from its note card at D1 straight to a form choice at D3, because the game has no D2
    /// grammar kind and inventing one would mean inventing content.
    var explicitDemands: [Demand]? = nil

    init(target: PlanTarget,
         touches: Int = 1,
         mastery: Double = 0,
         ceiling: Demand = .d3,
         fixedDemand: Demand? = nil,
         explicitDemands: [Demand]? = nil) {
        self.target = target
        self.touches = touches
        self.mastery = mastery
        self.ceiling = ceiling
        self.fixedDemand = fixedDemand
        self.explicitDemands = explicitDemands
    }
}

enum SessionPlanner {

    /// Three other graded items between any two touches of the same item. Present cards count as
    /// slots, so "present then question" is a gap of 1 and is illegal.
    static let minGap = 4

    /// Schedules a bill into a legal running order.
    ///
    /// `prefs` is supplied by the factory because only the factory knows which kinds this course
    /// can build. Keeping it a closure keeps the planner pure and testable, and keeps the kind
    /// knowledge in one place.
    /// `filler` is material the stop does not need but can use. A bill of two grammar points at
    /// two touches each wants slots 0, 1, 4, 5 and has nothing legal for 2 and 3, so without
    /// something to put there the scheduler would drop the second touches and the stop would
    /// lose exactly the part that made it worth playing. Filler is only ever reached for when
    /// nothing in the bill is legal.
    static func plan(bill: [DemandBillEntry],
                     slotCount: Int,
                     filler: [DemandBillEntry] = [],
                     presents: [PlanTarget] = [],
                     gap: Int = minGap,
                     prefs: (PlanTarget, Demand) -> [ExerciseKind]) -> SessionPlan {
        var pending = expand(bill)
        var spare = expand(filler)
        var dropped = 0

        // Cap to the slots we actually have, then to what the gap can carry. Both trims take the
        // hardest touch off the busiest target, which is the one causing the congestion.
        //
        // Capacity counts the filler, because the sequence the gap has to fit into is as long as
        // the bill plus whatever the planner can legally put between its touches. Measuring the
        // bill against itself is what made a two point grammar stop drop both of its second
        // touches: four slots cannot hold a gap of four, but the seven slot stop can.
        dropped += trim(&pending) { total($0) > slotCount }
        dropped += trim(&pending) {
            !isFeasible($0, gap: gap, capacity: min(slotCount, total($0) + total(spare)))
        }

        var placed: [PlanSlot] = []
        var lastPlaced: [String: Int] = [:]

        while !pending.isEmpty {
            let index = placed.count
            // How many slots still want each key. A match up counts toward every word it
            // carries, which is what makes the busiest key visible.
            var remainingByKey: [String: Int] = [:]
            for p in pending {
                for key in p.target.itemKeys { remainingByKey[key, default: 0] += p.demands.count }
            }
            func urgency(_ p: Pending) -> Int {
                p.target.itemKeys.compactMap { remainingByKey[$0] }.max() ?? p.demands.count
            }

            let eligible = pending.indices.filter { i in
                pending[i].target.itemKeys.allSatisfy { key in
                    guard let last = lastPlaced[key] else { return true }
                    return index - last >= gap
                }
            }
            guard let chosen = eligible.max(by: { a, b in
                let x = pending[a], y = pending[b]
                // Most constrained first, measured on the busiest key rather than on the target's
                // own touch count. A match up over four new words has one touch of its own and
                // blocks four keys for the next four slots, so leaving it until last means it can
                // never be placed at all and the stop quietly loses it.
                let ux = urgency(x), uy = urgency(y)
                if ux != uy { return ux < uy }
                // Then the target that blocks the least, which means a set item goes late rather
                // than early. Placing it first was measurably worse than losing it: a match up
                // over five characters at slot 0 makes every one of them illegal until slot 4,
                // and a script stop has nothing else to put in between, so the loop below dropped
                // the whole bill one touch at a time. Every script stop in all 21 non Latin
                // courses was shipping as a row card and a single match up. If the set item
                // cannot be placed at the end it is dropped instead, which costs one slot rather
                // than eight.
                if x.target.itemKeys.count != y.target.itemKeys.count {
                    return x.target.itemKeys.count > y.target.itemKeys.count
                }
                if x.demands.count != y.demands.count { return x.demands.count < y.demands.count }
                // Weakest first, so a stop spends its slots where they are worth spending.
                if x.mastery != y.mastery { return x.mastery > y.mastery }
                return x.target.id > y.target.id
            }) else {
                // Nothing in the bill can legally go here. Reach for filler before giving up,
                // and only then shorten. R1 is never relaxed either way.
                if placed.count < slotCount,
                   let f = spare.indices.first(where: { i in
                       spare[i].target.itemKeys.allSatisfy { key in
                           guard let last = lastPlaced[key] else { return true }
                           return index - last >= gap
                       }
                   }) {
                    let demand = spare[f].demands.removeFirst()
                    let slot = PlanSlot(target: spare[f].target,
                                        demand: demand,
                                        prefs: prefs(spare[f].target, demand))
                    for key in slot.target.itemKeys { lastPlaced[key] = index }
                    placed.append(slot)
                    if spare[f].demands.isEmpty { spare.remove(at: f) }
                    continue
                }
                dropped += 1
                dropBusiest(&pending)
                continue
            }

            let demand = pending[chosen].demands.removeFirst()
            let slot = PlanSlot(target: pending[chosen].target,
                                demand: demand,
                                prefs: prefs(pending[chosen].target, demand))
            for key in slot.target.itemKeys { lastPlaced[key] = index }
            placed.append(slot)
            if pending[chosen].demands.isEmpty { pending.remove(at: chosen) }
        }

        var plan = SessionPlan(items: placed.map { .graded($0) }, dropped: dropped)
        insertPresents(presents, into: &plan)
        return plan
    }

    // MARK: Bill expansion

    private struct Pending {
        let target: PlanTarget
        var demands: [Demand]
        let mastery: Double
    }

    /// Turns touch counts into an ordered list of demands per target, applying R2 and the
    /// per item ceiling. A touch whose demand would exceed the ceiling is not emitted at all,
    /// which is what frees the slot for a different item.
    private static func expand(_ bill: [DemandBillEntry]) -> [Pending] {
        bill.compactMap { entry in
            var demands: [Demand] = []
            if let fixed = entry.fixedDemand {
                // A set item is one slot. Repeating it inside a stop would repeat five keys.
                demands = [fixed]
            } else if let explicit = entry.explicitDemands {
                var last: Demand? = nil
                for d in explicit where d <= entry.ceiling {
                    guard last == nil || d > last! else { continue }
                    demands.append(d)
                    last = d
                }
            } else {
                // Enter at the level this item's own strength has earned, but never above what
                // the course can actually build for it. A well remembered character floors at D3
                // and tops out at D2, and taking the entry level literally emitted nothing at
                // all: at Polished and Fluent that left the script stops as a row card and a
                // match up. The hardest question available is the honest answer, not silence.
                var d = min(Demand.floor(mastery: entry.mastery), entry.ceiling)
                for n in 0..<max(0, entry.touches) {
                    if n > 0 { d = d.next }
                    if d > entry.ceiling { break }
                    demands.append(d)
                }
            }
            guard !demands.isEmpty else { return nil }
            return Pending(target: entry.target, demands: demands, mastery: entry.mastery)
        }
    }

    private static func total(_ pending: [Pending]) -> Int {
        pending.reduce(0) { $0 + $1.demands.count }
    }

    /// `(m - 1) * gap + 1 <= total`, where m is the largest touch count of any one key. This is
    /// the classic task-scheduler-with-cooldown bound.
    ///
    /// The tighter form of that bound adds the number of keys tied at m rather than 1, and it is
    /// deliberately not used here: a match up occupies one slot while touching five keys, so
    /// counting each of those keys separately makes a legal script stop look infeasible and
    /// trims it down to nothing. The placement loop refuses an illegal position outright, so an
    /// optimistic pre-trim costs a slot at worst and never breaks R1.
    private static func isFeasible(_ pending: [Pending], gap: Int, capacity: Int) -> Bool {
        var counts: [String: Int] = [:]
        for p in pending {
            for key in p.target.itemKeys { counts[key, default: 0] += p.demands.count }
        }
        guard let m = counts.values.max(), m > 1 else { return true }
        return (m - 1) * gap + 1 <= capacity
    }

    private static func trim(_ pending: inout [Pending], while condition: ([Pending]) -> Bool) -> Int {
        var dropped = 0
        while condition(pending) && !pending.isEmpty {
            dropBusiest(&pending)
            dropped += 1
        }
        return dropped
    }

    /// Drops the highest demand touch of whichever target is loading the most congested key.
    ///
    /// It used to drop from the target with the most touches full stop, which is not the same
    /// thing once a set item is in the bill: a match up puts a third count on one word, the
    /// feasibility test fails on that word, and the trim then took touches off unrelated words
    /// while the congestion stayed exactly where it was. A twelve slot teaching stop came out at
    /// five that way. Deterministic tie breaks throughout, so the same course trims identically
    /// on every launch.
    private static func dropBusiest(_ pending: inout [Pending]) {
        var counts: [String: Int] = [:]
        for p in pending {
            for key in p.target.itemKeys { counts[key, default: 0] += p.demands.count }
        }
        let worst = counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.first?.key
        var candidates = pending.indices.filter { i in
            guard let worst else { return true }
            return pending[i].target.itemKeys.contains(worst)
        }
        if candidates.isEmpty { candidates = Array(pending.indices) }

        guard let i = candidates.max(by: { a, b in
            let x = pending[a], y = pending[b]
            if x.demands.count != y.demands.count { return x.demands.count < y.demands.count }
            return x.target.id > y.target.id
        }) else { return }
        pending[i].demands.removeLast()
        if pending[i].demands.isEmpty { pending.remove(at: i) }
    }

    // MARK: Present cards

    /// Cards go in in pairs: card A, card B, first touch of A, first touch of B. The minimum
    /// distance from a card to its own first graded touch is therefore 2 slots, and the item in
    /// between is about a different word. The face rule and the contrast rule in the factory do
    /// the rest of the work that a gap of 2 alone cannot.
    private static func insertPresents(_ cards: [PlanTarget], into plan: inout SessionPlan) {
        guard !cards.isEmpty else { return }
        let slots = plan.slots
        func firstTouch(_ target: PlanTarget) -> Int? {
            let keys = Set(target.itemKeys)
            guard !keys.isEmpty else { return nil }
            return slots.firstIndex { !keys.isDisjoint(with: $0.target.itemKeys) }
        }

        var insertions: [(at: Int, targets: [PlanTarget])] = []
        var i = 0
        while i < cards.count {
            let pair = Array(cards[i..<min(i + 2, cards.count)])
            let touches = pair.compactMap(firstTouch)
            let at: Int
            if pair.count == 2 {
                at = touches.min() ?? slots.count
            } else {
                // A lone card would sit one slot from its own touch, so it goes one earlier.
                at = max(0, (touches.min() ?? slots.count) - 1)
            }
            insertions.append((at, pair))
            i += 2
        }
        // Swift's sort is not stable, and two pairs landing on the same slot must keep the order
        // the course teaches them in.
        insertions = insertions.enumerated()
            .sorted { $0.element.at != $1.element.at ? $0.element.at < $1.element.at : $0.offset < $1.offset }
            .map(\.element)

        var items: [PlanItem] = []
        var cursor = 0
        for slotIndex in 0..<slots.count {
            while cursor < insertions.count && insertions[cursor].at <= slotIndex {
                items += insertions[cursor].targets.map { PlanItem.present($0) }
                cursor += 1
            }
            items.append(.graded(slots[slotIndex]))
        }
        while cursor < insertions.count {
            items += insertions[cursor].targets.map { PlanItem.present($0) }
            cursor += 1
        }
        plan.items = items
    }
}

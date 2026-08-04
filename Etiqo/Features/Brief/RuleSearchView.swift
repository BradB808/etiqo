import SwiftUI

// MARK: - Search across every rule in the app

struct RuleSearchView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    @State private var query = ""
    @State private var debounced = ""

    private static let suggestions = [
        "tipping", "shoes", "handshake", "chopsticks", "photography",
        "alcohol", "dress code", "punctuality", "gifts", "queue",
    ]

    private var countryHits: [Country] {
        debounced.count >= 2 ? Array(content.search(debounced).prefix(8)) : []
    }
    private var ruleHits: [(country: Country, module: Module, rule: Rule)] {
        debounced.count >= 2 ? content.searchRules(debounced, limit: 60) : []
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.lg) {
                SearchField(text: $query, placeholder: "Search every rule")
                    .cuGutter()

                if debounced.count < 2 {
                    idleState
                } else if countryHits.isEmpty && ruleHits.isEmpty {
                    EmptyStateView(
                        symbol: "text.magnifyingglass",
                        title: "No matches",
                        message: "Try a broader word, “shoes”, “tipping”, “greeting”, or a destination name.",
                        actionTitle: "Clear", action: { query = "" }
                    )
                    .cuGutter()
                } else {
                    if !countryHits.isEmpty {
                        VStack(alignment: .leading, spacing: CU.S.xs) {
                            SectionHeader(title: "Destinations")
                            ForEach(countryHits) { c in
                                NavigationLink(value: Route.country(c.id)) {
                                    HStack(spacing: CU.S.sm) {
                                        FlagView(id: c.id, width: 40)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(c.name).font(.cuSubhead).foregroundStyle(CU.C.text)
                                            Text("\(c.capital) · \(c.region)")
                                                .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                                        }
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12, weight: .bold)).foregroundStyle(CU.C.textFaint)
                                    }
                                    .padding(CU.S.sm)
                                    .cuCard(radius: CU.R.md)
                                }
                                .cuPressable()
                            }
                        }
                        .cuGutter()
                    }

                    if !ruleHits.isEmpty {
                        VStack(alignment: .leading, spacing: CU.S.xs) {
                            SectionHeader(title: "Rules", subtitle: "\(ruleHits.count) found")
                            ForEach(Array(ruleHits.enumerated()), id: \.offset) { _, hit in
                                NavigationLink(value: Route.country(hit.country.id)) {
                                    RuleHitRow(hit: hit, highlight: debounced)
                                }
                                .cuPressable()
                            }
                        }
                        .cuGutter()
                    }
                }

                Color.clear.frame(height: 16)
            }
            .padding(.top, CU.S.xs)
        }
        .background(CU.C.surface0)
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.large)
        .scrollDismissesKeyboard(.immediately)
        .etiqoDestinations()
        .task(id: query) {
            // Cheap debounce: searching 200 destinations synchronously on every keystroke stutters.
            try? await Task.sleep(nanoseconds: 220_000_000)
            guard !Task.isCancelled else { return }
            debounced = query.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// The chips are the instruction. A sentence above them repeated the field's own placeholder
    /// and then added "all offline", which is a fact about how the app is built rather than
    /// anything the person holding it came here to find out.
    private var idleState: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            VStack(alignment: .leading, spacing: CU.S.xs) {
                Text("TRY").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                FlowChips(items: Self.suggestions) { s in
                    Haptics.select()
                    query = s
                }
            }
        }
        .cuGutter()
        .padding(.top, CU.S.sm)
    }
}

/// Simple wrapping chip row.
struct FlowChips: View {
    let items: [String]
    let onTap: (String) -> Void

    var body: some View {
        // Two balanced rows keeps layout predictable without a full flow layout.
        let mid = (items.count + 1) / 2
        VStack(alignment: .leading, spacing: 7) {
            ForEach([Array(items.prefix(mid)), Array(items.suffix(from: mid))], id: \.self) { row in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(row, id: \.self) { s in
                            Button { onTap(s) } label: {
                                Chip(text: s, symbol: "magnifyingglass",
                                     tint: CU.C.brand, background: CU.C.brandTint)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollClipDisabled()
            }
        }
    }
}

struct RuleHitRow: View {
    let hit: (country: Country, module: Module, rule: Rule)
    let highlight: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                FlagView(id: hit.country.id, width: 24, corner: 4)
                Text(hit.country.name).font(.cuCaption).foregroundStyle(CU.C.textSoft)
                Image(systemName: hit.module.category.symbol)
                    .font(.system(size: 9, weight: .bold)).foregroundStyle(CU.C.textFaint)
                Text(hit.module.category.title).font(.cuMicro).foregroundStyle(CU.C.textFaint)
                Spacer(minLength: 0)
                SeverityChip(severity: hit.rule.severity)
            }
            Text(highlighted(hit.rule.title))
                .font(.cuSubhead).foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(highlighted(snippet(hit.rule.body)))
                .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.md)
    }

    /// Trims the body to the region around the match so the hit is visible without scrolling.
    private func snippet(_ text: String) -> String {
        guard let r = text.range(of: highlight, options: .caseInsensitive) else {
            return String(text.prefix(150))
        }
        let start = text.index(r.lowerBound, offsetBy: -60, limitedBy: text.startIndex) ?? text.startIndex
        let end = text.index(r.upperBound, offsetBy: 110, limitedBy: text.endIndex) ?? text.endIndex
        let prefix = start == text.startIndex ? "" : "…"
        let suffix = end == text.endIndex ? "" : "…"
        return prefix + String(text[start..<end]) + suffix
    }

    private func highlighted(_ text: String) -> AttributedString {
        var out = AttributedString(text)
        guard !highlight.isEmpty else { return out }
        var search = out.startIndex
        while search < out.endIndex,
              let r = out[search...].range(of: highlight, options: .caseInsensitive) {
            out[r].foregroundColor = CU.C.brand
            out[r].font = .system(size: 15, weight: .bold)
            search = r.upperBound
        }
        return out
    }
}

// MARK: - Every rule for one country

struct AllRulesView: View {
    let country: Country

    @Environment(ProgressStore.self) private var progress
    @State private var essentialsOnly = false

    private func rules(_ m: Module) -> [Rule] {
        essentialsOnly ? m.rules.filter { $0.severity == .essential } : m.rules
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.lg) {
                header

                ForEach(country.modules) { module in
                    let list = rules(module)
                    if !list.isEmpty {
                        VStack(alignment: .leading, spacing: CU.S.xs) {
                            HStack(spacing: 7) {
                                Image(systemName: module.category.symbol)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(country.palette.primary)
                                Text(module.category.title)
                                    .font(.cuHeading).foregroundStyle(CU.C.text)
                                Spacer(minLength: 0)
                                Text("\(list.count)")
                                    .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                            }
                            .padding(.bottom, 2)

                            ForEach(list) { rule in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(rule.title).font(.cuSubhead).foregroundStyle(CU.C.text)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: CU.S.xs)
                                        SeverityChip(severity: rule.severity)
                                    }
                                    Text(rule.body)
                                        .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                                        .fixedSize(horizontal: false, vertical: true)
                                    if !rule.doThis.isEmpty {
                                        miniRow("checkmark.circle.fill", rule.doThis, CU.C.jade)
                                    }
                                    if !rule.dontDo.isEmpty {
                                        miniRow("xmark.circle.fill", rule.dontDo, CU.C.danger)
                                    }
                                }
                                .padding(CU.S.sm)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .cuCard(radius: CU.R.md)
                            }
                        }
                        .cuGutter()
                    }
                }

                Color.clear.frame(height: 16)
            }
            .padding(.top, CU.S.xs)
        }
        .background(CU.C.surface0)
        .navigationTitle("\(country.name) rules")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        HStack(spacing: CU.S.sm) {
            FlagView(id: country.id, width: 44, corner: 7)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(country.ruleCount) rules").font(.cuSubhead).foregroundStyle(CU.C.text)
                Text("Everything, in one place").font(.cuCaption).foregroundStyle(CU.C.textFaint)
            }
            Spacer(minLength: 0)
            Button {
                Haptics.select()
                withAnimation(CU.A.snappy) { essentialsOnly.toggle() }
            } label: {
                Chip(text: "Essentials only", symbol: Severity.essential.displaySymbol,
                     tint: CU.C.danger, background: CU.C.dangerTint, prominent: essentialsOnly)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(essentialsOnly ? "Showing essentials only. Tap to show all rules." : "Show essentials only")
        }
        .padding(CU.S.sm)
        .cuCard(radius: CU.R.md)
        .cuGutter()
    }

    private func miniRow(_ symbol: String, _ text: String, _ tint: Color) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: symbol).font(.system(size: 12, weight: .bold)).foregroundStyle(tint).padding(.top, 2)
            Text(text).font(.cuCaption).foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

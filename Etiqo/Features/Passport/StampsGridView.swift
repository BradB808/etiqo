import SwiftUI

/// The full collection. Deliberately shows a few empty slots so the passport feels
/// like something you're filling, not a list you've finished.
struct StampsGridView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    enum Scope: String, CaseIterable { case all = "All", stamped = "Stamped", sealed = "Sealed" }
    @State private var scope: Scope = .all

    private let columns = [
        GridItem(.adaptive(minimum: 96, maximum: 140), spacing: CU.S.md)
    ]

    private var collected: [Country] {
        let ids: [String]
        switch scope {
        case .all:     ids = progress.stampedIds
        case .stamped: ids = progress.stampedIds.filter { !progress.sealedIds.contains($0) }
        case .sealed:  ids = progress.sealedIds
        }
        return ids.compactMap { content.country($0) }
            .sorted { $0.name < $1.name }
    }

    /// A handful of nearby destinations to hint at what's still out there.
    private var teasers: [Country] {
        let have = Set(progress.stampedIds)
        return content.featured.filter { !have.contains($0.id) }.prefix(6).map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.lg) {
                scopePicker

                if collected.isEmpty {
                    EmptyStateView(
                        symbol: "seal",
                        title: scope == .sealed ? "No seals yet" : "Your passport is blank",
                        message: scope == .sealed
                            ? "Seals come two weeks after a stamp, when you prove it stuck. Worth the wait."
                            : "Read all 8 modules for a destination and score 70% on its quiz to earn your first stamp."
                    )
                    .cuGutter()
                } else {
                    ForEach(groupedContinents, id: \.self) { continent in
                        let list = collected.filter { $0.continent == continent }
                        VStack(alignment: .leading, spacing: CU.S.sm) {
                            SectionHeader(title: continent, subtitle: "\(list.count) collected")
                            LazyVGrid(columns: columns, spacing: CU.S.md) {
                                ForEach(list) { c in
                                    NavigationLink(value: Route.country(c.id)) {
                                        PassportStamp(country: c, state: progress.state(of: c), size: 104)
                                    }
                                    .cuPressable()
                                }
                            }
                        }
                        .cuGutter()
                    }
                }

                if !teasers.isEmpty {
                    VStack(alignment: .leading, spacing: CU.S.sm) {
                        SectionHeader(title: "Still out there", subtitle: "Places worth collecting next")
                        LazyVGrid(columns: columns, spacing: CU.S.md) {
                            ForEach(teasers) { c in
                                NavigationLink(value: Route.country(c.id)) {
                                    VStack(spacing: 6) {
                                        ZStack {
                                            EmptyStampSlot(size: 104)
                                            FlagView(id: c.id, width: 40, corner: 6)
                                                .opacity(0.35)
                                                .grayscale(0.9)
                                        }
                                        Text(c.name)
                                            .font(.cuMicro).foregroundStyle(CU.C.textFaint)
                                            .lineLimit(1)
                                    }
                                }
                                .cuPressable()
                                .accessibilityLabel("\(c.name), not yet collected")
                            }
                        }
                    }
                    .cuGutter()
                }

                Color.clear.frame(height: 16)
            }
            .padding(.top, CU.S.xs)
        }
        .background(CU.C.surface0)
        .navigationTitle("Collection")
        .navigationBarTitleDisplayMode(.inline)
        .etiqoDestinations()
    }

    private var groupedContinents: [String] {
        content.continents.filter { c in collected.contains { $0.continent == c } }
    }

    private var scopePicker: some View {
        HStack(spacing: 7) {
            ForEach(Scope.allCases, id: \.self) { s in
                Button {
                    Haptics.select()
                    withAnimation(CU.A.snappy) { scope = s }
                } label: {
                    Chip(text: s.rawValue,
                         symbol: s == .sealed ? "seal.fill" : (s == .stamped ? "checkmark.seal.fill" : nil),
                         tint: s == .sealed ? CU.C.gold : CU.C.brand,
                         background: CU.C.surface2,
                         prominent: scope == s)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            Text("\(progress.stampedIds.count) of \(content.countries.count)")
                .font(.cuCaption).foregroundStyle(CU.C.textFaint)
        }
        .cuGutter()
    }
}

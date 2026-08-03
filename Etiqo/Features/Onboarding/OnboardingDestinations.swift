import SwiftUI

/// Step three: the places they are curious about. A grid rather than a list, because the answer
/// to "where do you fancy" is a picture, not a row of text.
struct OnboardingDestinations: View {
    @Environment(ContentStore.self) private var content

    @Binding var chosen: [String]
    let minimum: Int

    @State private var query = ""

    /// The shortlist offered before anyone reaches for search. Recognisable places with the
    /// deepest briefings, so the first tap lands on something worth having.
    private var suggested: [Country] {
        let wanted = ["jp", "it", "fr", "es", "th", "mx", "in", "ma", "br", "kr", "tr", "vn"]
        var out = wanted.compactMap { content.byId[$0] }
        if out.count < 8 {
            let extra = (content.featured.isEmpty ? content.countries : content.featured)
                .filter { c in !out.contains { $0.id == c.id } }
            out += extra
        }
        return Array(out.prefix(10))
    }

    private var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }
    private var results: [Country] { searching ? content.search(query) : suggested }

    private var chosenCountries: [Country] { chosen.compactMap { content.byId[$0] } }

    private var countLabel: String {
        if chosen.isEmpty { return "Choose at least \(minimum)" }
        if chosen.count < minimum { return "\(chosen.count) of \(minimum) chosen" }
        if chosen.count == minimum { return "\(minimum) of \(minimum) chosen" }
        return "\(chosen.count) chosen"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            header
            if !chosenCountries.isEmpty { chosenStrip }
            SearchField(text: $query, placeholder: "Search every destination")
                .cuGutter()
            grid
        }
    }

    // MARK: Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "airplane.departure")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(CU.C.brand)
                .frame(width: 42, height: 42)
                .background(Circle().fill(CU.C.brandSoft))

            HStack(alignment: .firstTextBaseline, spacing: CU.S.xs) {
                Text("Where are you curious about?")
                    .font(.cuTitle).foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            Text("Pick two or more. Real plans or pure curiosity.")
                .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                Image(systemName: chosen.count >= minimum ? "checkmark.circle.fill" : "circle.dotted")
                    .font(.system(size: 12, weight: .bold))
                Text(countLabel).font(.cuLabel)
            }
            .foregroundStyle(chosen.count >= minimum ? CU.C.jade : CU.C.textFaint)
            .cuAnimation(CU.A.snappy, value: chosen.count)
            .padding(.top, 2)
            .accessibilityLabel(countLabel)
        }
        .padding(.top, CU.S.xs)
        .cuGutter()
    }

    /// Picks made from search would otherwise scroll out of sight the moment the query changes.
    private var chosenStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: CU.S.xs) {
                ForEach(chosenCountries) { c in
                    Button {
                        toggle(c.id)
                    } label: {
                        HStack(spacing: 6) {
                            FlagView(id: c.id, width: 22, corner: 4)
                            Text(c.name).font(.cuCaption).foregroundStyle(CU.C.text).lineLimit(1)
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(CU.C.textFaint)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(CU.C.brandSoft))
                        .overlay(Capsule().strokeBorder(CU.C.brand.opacity(0.35), lineWidth: 1))
                        .contentShape(Capsule())
                    }
                    .cuPressable()
                    .accessibilityLabel("Remove \(c.name)")
                }
            }
            .cuGutter()
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: CU.S.sm), GridItem(.flexible(), spacing: CU.S.sm)],
                spacing: CU.S.sm
            ) {
                ForEach(results) { c in
                    DestinationCard(country: c, selected: chosen.contains(c.id)) { toggle(c.id) }
                }
            }
            .cuGutter()
            .padding(.top, 2)
            .padding(.bottom, CU.S.lg)

            if searching && results.isEmpty {
                EmptyStateView(
                    symbol: "magnifyingglass",
                    title: "Nothing matched",
                    message: "Try a destination, a capital or a language."
                )
            }
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func toggle(_ id: String) {
        Haptics.select()
        withAnimation(CU.A.snappy) {
            if let i = chosen.firstIndex(of: id) { chosen.remove(at: i) } else { chosen.append(id) }
        }
    }
}

// MARK: - Card

private struct DestinationCard: View {
    let country: Country
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top, spacing: CU.S.xs) {
                    FlagView(id: country.id, width: 46, corner: 9, shadow: true)
                    Spacer(minLength: 0)
                    Image(systemName: selected ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(selected ? CU.C.brand : CU.C.textFaint.opacity(0.55))
                        .cuAnimation(CU.A.snappy, value: selected)
                }
                Text(country.name)
                    .font(.cuSubhead).foregroundStyle(CU.C.text)
                    .lineLimit(1).minimumScaleFactor(0.75)
                Text(country.tagline)
                    .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(CU.S.sm)
            .frame(maxWidth: .infinity, minHeight: 138, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(country.palette.wash)
            )
            .background(
                RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(CU.C.surface1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                    .strokeBorder(selected ? CU.C.brand : CU.C.hairline, lineWidth: selected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous))
        }
        .cuPressable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(country.name)
        .accessibilityValue(selected ? "Chosen" : "Not chosen")
        .accessibilityHint(country.tagline)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

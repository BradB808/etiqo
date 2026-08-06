import SwiftUI
import UIKit

// MARK: - Brief
//
// The "I'm standing in the restaurant right now" surface. Everything here is reference,
// never gated behind lesson progress, and ordered by how fast you need it:
// say something → don't do the unforgivable thing → tipping → gestures → taboos → packing.
// Type is deliberately large and the chrome deliberately quiet: this gets read in dim rooms,
// one-handed, while someone is waiting for an answer.

struct BriefView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    @State private var showSwitcher = false
    @State private var pickerSelection: String?
    @State private var showAllPhrases = false
    @State private var ticked: Set<String> = []
    @State private var toast: BriefToastMessage?

    private let phrasePreview = 6

    private var focusCountry: Country? {
        progress.data.focusCountryId.flatMap { content.country($0) }
    }

    var body: some View {
        Group {
            if let country = focusCountry {
                brief(for: country)
            } else {
                noDestinationState
            }
        }
        .background(CU.C.surface0)
        .navigationTitle("Brief")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { switcherChip }
        }
        .etiqoDestinations()
        .sheet(isPresented: $showSwitcher) { switcherSheet }
        .overlay(alignment: .bottom) { toastLayer }
        .task(id: toast?.id) { await dismissToastAfterPause() }
    }

    // MARK: - Country switcher

    private var switcherChip: some View {
        Button {
            Haptics.tap()
            pickerSelection = progress.data.focusCountryId
            showSwitcher = true
        } label: {
            HStack(spacing: 7) {
                if let c = focusCountry {
                    FlagView(id: c.id, width: 24, corner: 5)
                    Text(c.name)
                        .font(.cuLabel)
                        .foregroundStyle(CU.C.text)
                        .lineLimit(1)
                        .frame(maxWidth: 130, alignment: .leading)
                } else {
                    Image(systemName: "airplane.departure")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(CU.C.brand)
                    Text("Choose").font(.cuLabel).foregroundStyle(CU.C.text)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(CU.C.textFaint)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(CU.C.surface1))
            .overlay(Capsule().strokeBorder(CU.C.hairline, lineWidth: 1))
        }
        .cuPressable()
        .accessibilityLabel(focusCountry.map { "Destination: \($0.name). Change destination." }
                            ?? "Choose a destination")
    }

    private var switcherSheet: some View {
        NavigationStack {
            CountryPickerList(selection: $pickerSelection)
                .padding(.top, CU.S.xs)
                .background(CU.C.surface0)
                .navigationTitle("Where are you?")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { showSwitcher = false }
                            .font(.cuLabel)
                            .foregroundStyle(CU.C.brand)
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onChange(of: pickerSelection) { _, new in
            if let new {
                progress.setFocus(new)
                showAllPhrases = false
            }
            showSwitcher = false
        }
    }

    // MARK: - Empty state

    private var noDestinationState: some View {
        ScrollView {
            EmptyStateView(
                symbol: "list.clipboard",
                title: "Pick a destination",
                message: "Your brief is the cheat sheet you open at the table, phrases, tipping, and the things you really shouldn't do. Choose where you're headed and it fills in.",
                actionTitle: "Choose a destination",
                action: {
                    Haptics.tap()
                    pickerSelection = nil
                    showSwitcher = true
                }
            )
            .cuGutter()
            .padding(.top, CU.S.xl)
        }
    }

    // MARK: - Body

    private func brief(for country: Country) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.xl) {
                header(country)
                languageLink(country)
                sayThisSection(country)
                neverDoSection(country)
                tippingSection(country)
                gesturesSection(country)
                taboosSection(country)
                checklistSection(country)
                allRulesLink(country)
                Color.clear.frame(height: 24)
            }
            .cuGutter()
            .padding(.top, CU.S.xs)
        }
    }

    /// The full alphabet and word list, one tap from the cheat sheet.
    @ViewBuilder
    private func languageLink(_ country: Country) -> some View {
        if let ref = country.languageList.first {
            NavigationLink(value: Route.language(countryId: country.id)) {
                HStack(spacing: CU.S.sm) {
                    Image(systemName: "character.book.closed.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(country.palette.primary)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(country.palette.primary.opacity(0.13)))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(languageLinkTitle(country))
                            .font(.cuSubhead).foregroundStyle(CU.C.text)
                        Text(content.lexicon(ref.code) == nil
                             ? "The alphabet, letter by letter"
                             : "The alphabet and 50 words to know")
                            .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold)).foregroundStyle(CU.C.textFaint)
                }
                .padding(CU.S.sm)
                .cuCard(radius: CU.R.md)
                .contentShape(Rectangle())
            }
            .cuPressable()
            .cuGutter()
        }
    }

    private func languageLinkTitle(_ country: Country) -> String {
        let names = country.languageList.prefix(2).map(\.name)
        return names.isEmpty ? "Language" : names.joined(separator: " & ")
    }

    private func header(_ country: Country) -> some View {
        HStack(spacing: CU.S.sm) {
            FlagView(id: country.id, width: 56, corner: 10)
            VStack(alignment: .leading, spacing: 3) {
                Text(country.name)
                    .font(.cuTitle)
                    .foregroundStyle(CU.C.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("\(country.capital) · \(country.primaryLanguage)")
                    .font(.cuCaption)
                    .foregroundStyle(CU.C.textFaint)
                    .lineLimit(1)
            }
            Spacer(minLength: CU.S.xs)
            StateChip(state: progress.state(of: country),
                      started: !progress.progress(for: country.id).modulesOpened.isEmpty)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Say this

    private func sayThisSection(_ country: Country) -> some View {
        // One lookup for the whole section. nil means this destination's phrases are in a language
        // iOS cannot speak, and every speaker below quietly disappears.
        let code = Speech.code(for: country, content: content)

        return VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Say this",
                          subtitle: code == nil ? "Tap to save it · hold to copy"
                                                : "Tap to save it · hold to copy · speaker to hear it")

            // Say WHY there is no speaker, once, rather than letting the controls vanish without
            // explanation. A tester reported "some of the places don't have the spoken translation",
            // having reasonably read the silence as a gap in the app rather than a limit of the
            // phone. iOS ships voices for about 40 of the 119 languages here, and Etiqo will not
            // hand a phrase to the wrong voice to fill the space, so the honest move is to name it.
            //
            // Deliberately not per row: eight repetitions of the same sentence is noise, and the
            // fact belongs to the language rather than to any one phrase.
            if code == nil, let language = Speech.phraseLanguageName(for: country, content: content) {
                quietNote("No iPhone voice speaks \(language), so these are written only. Reading them aloud would mean handing \(language) to another language's voice, which comes out wrong.")
            }

            greetingCard(country, code: Speech.code(for: country, text: country.greeting.native, content: content))

            if !country.bestPhrase.isEmpty {
                bestPhraseCard(country)
            }

            if country.phrases.isEmpty {
                quietNote("No phrasebook for \(country.name) yet, the greeting above still does most of the work.")
            } else {
                let learned = progress.progress(for: country.id).phrasesLearned
                let visible = showAllPhrases ? country.phrases : Array(country.phrases.prefix(phrasePreview))

                VStack(spacing: CU.S.xs) {
                    ForEach(visible, id: \.native) { phrase in
                        BriefPhraseRow(
                            phrase: phrase,
                            learned: learned.contains(phrase.native),
                            accent: country.palette.primary,
                            // Per phrase, not per section: Singapore's list runs Malay, Mandarin
                            // and Tamil, and each one deserves its own voice or none.
                            languageCode: Speech.code(for: country, text: phrase.native, content: content),
                            onTap: { save(phrase, in: country) },
                            onCopy: { copy(phrase.native) }
                        )
                    }
                }

                if country.phrases.count > phrasePreview {
                    Button {
                        Haptics.tap()
                        withAnimation(CU.A.smooth) { showAllPhrases.toggle() }
                    } label: {
                        HStack(spacing: 5) {
                            Text(showAllPhrases
                                 ? "Show fewer"
                                 : "Show all \(country.phrases.count) phrases")
                            Image(systemName: showAllPhrases ? "chevron.up" : "chevron.down")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .font(.cuLabel)
                        .foregroundStyle(CU.C.brand)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .cuPressable()
                }
            }
        }
    }

    private func greetingCard(_ country: Country, code: String?) -> some View {
        let g = country.greeting
        return HStack(alignment: .top, spacing: 0) {
            Rectangle()
                .fill(country.palette.primary)
                .frame(width: 5)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: CU.S.xs) {
                Text("START WITH")
                    .font(.cuMicro)
                    .foregroundStyle(CU.C.textFaint)

                Text(g.native)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)

                if !g.roman.isEmpty, g.roman.caseInsensitiveCompare(g.native) != .orderedSame {
                    Text(g.roman)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(g.english)
                    .font(.cuBody)
                    .foregroundStyle(CU.C.textFaint)
                    .fixedSize(horizontal: false, vertical: true)

                if !g.note.isEmpty {
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: "hand.wave.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(country.palette.primary)
                            .padding(.top, 2)
                        Text(g.note)
                            .font(.cuCallout)
                            .foregroundStyle(CU.C.textSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CU.S.md)

            VStack(spacing: CU.S.xs) {
                SpeakButton(text: g.native, languageCode: code, size: 34, tint: country.palette.primary)
                Button {
                    copy(g.native)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(CU.C.textSoft)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(CU.C.surface2))
                }
                .cuPressable()
                .accessibilityLabel("Copy the greeting")
                Spacer(minLength: 0)
            }
            .padding(.trailing, CU.S.sm)
            .padding(.top, CU.S.md)
        }
        .background(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).fill(CU.C.surface1))
        .clipShape(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                .strokeBorder(CU.C.hairline, lineWidth: 1)
        )
    }

    private func bestPhraseCard(_ country: Country) -> some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: "sparkles")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(CU.C.brand)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("THE ONE TO LEARN FIRST")
                    .font(.cuMicro)
                    .foregroundStyle(CU.C.textFaint)
                Text(country.bestPhrase)
                    .font(.cuBodyMedium)
                    .foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.md, fill: CU.C.brandTint, stroke: CU.C.brand.opacity(0.22))
        .accessibilityElement(children: .combine)
    }

    // MARK: Never do this

    private func neverDoSection(_ country: Country) -> some View {
        let rules = country.essentialRules
        return VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Never do this",
                          subtitle: rules.isEmpty ? nil : "\(rules.count) essential\(rules.count == 1 ? "" : "s")")

            if rules.isEmpty {
                quietNote("Nothing here is flagged essential for \(country.name). Skim the full rule list when you have a minute.")
            } else {
                VStack(spacing: CU.S.xs) {
                    ForEach(rules) { rule in
                        HStack(alignment: .top, spacing: CU.S.sm) {
                            Image(systemName: Severity.essential.displaySymbol)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(CU.C.severity(.essential))
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(rule.title)
                                    .font(.cuSubhead)
                                    .foregroundStyle(CU.C.text)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(rule.dontDo.isEmpty ? rule.body : rule.dontDo)
                                    .font(.cuBody)
                                    .foregroundStyle(CU.C.textSoft)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(CU.S.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cuCard(radius: CU.R.md,
                                fill: CU.C.severityTint(.essential),
                                stroke: CU.C.severity(.essential).opacity(0.22))
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Essential. \(rule.title). \(rule.dontDo.isEmpty ? rule.body : rule.dontDo)")
                    }
                }
            }
        }
    }

    // MARK: Tipping

    private func tippingSection(_ country: Country) -> some View {
        let rows = country.tipping.rows.map { BriefTipRow(label: $0.0, text: $0.1, symbol: $0.2) }
        return VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Tipping", subtitle: "In \(country.currencyName.isEmpty ? country.name : country.currencyName)")

            if rows.isEmpty && country.tipping.summary.isEmpty {
                quietNote("No tipping guidance for \(country.name) yet. When in doubt, ask what's usual, nobody minds the question.")
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    if !country.tipping.summary.isEmpty {
                        Text(country.tipping.summary)
                            .font(.cuBodyMedium)
                            .foregroundStyle(CU.C.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(CU.S.md)
                            .background(CU.C.jadeTint)
                    }
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        HStack(alignment: .top, spacing: CU.S.sm) {
                            Image(systemName: row.symbol)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(CU.C.jade)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(CU.C.jade.opacity(0.14)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.label)
                                    .font(.cuLabel)
                                    .foregroundStyle(CU.C.text)
                                Text(row.text)
                                    .font(.cuBody)
                                    .foregroundStyle(CU.C.textSoft)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(CU.S.md)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(row.label): \(row.text)")

                        if index < rows.count - 1 {
                            Rectangle()
                                .fill(CU.C.hairline)
                                .frame(height: 1)
                                .padding(.leading, CU.S.md + 30 + CU.S.sm)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).fill(CU.C.surface1))
                .clipShape(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                        .strokeBorder(CU.C.hairline, lineWidth: 1)
                )
            }
        }
    }

    // MARK: Gestures

    private func gesturesSection(_ country: Country) -> some View {
        // Warnings first: if you only read one line, read the one that gets you in trouble.
        let items = country.gestures.sorted { a, b in
            a.warning == b.warning ? a.gesture < b.gesture : a.warning && !b.warning
        }
        return VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Gestures", subtitle: items.isEmpty ? nil : "What your hands are saying")

            if items.isEmpty {
                quietNote("Nothing unusual to watch for with your hands in \(country.name).")
            } else {
                VStack(spacing: CU.S.xs) {
                    ForEach(items) { item in
                        BriefGestureRow(gesture: item.gesture, meaning: item.meaning, warning: item.warning)
                    }
                }
            }
        }
    }

    // MARK: Taboos

    private func taboosSection(_ country: Country) -> some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(title: "Taboos", subtitle: country.taboos.isEmpty ? nil : "The lines locals don't cross")

            if country.taboos.isEmpty {
                quietNote("No hard taboos recorded for \(country.name), read the essentials above and you're in good shape.")
            } else {
                VStack(spacing: CU.S.xs) {
                    ForEach(country.taboos) { taboo in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .top, spacing: CU.S.xs) {
                                Image(systemName: "hand.raised.fill")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(CU.C.warning)
                                    .padding(.top, 2)
                                Text(taboo.title)
                                    .font(.cuSubhead)
                                    .foregroundStyle(CU.C.text)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Text(taboo.why)
                                .font(.cuBody)
                                .foregroundStyle(CU.C.textSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CU.S.md)
                        .cuCard(radius: CU.R.md)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Taboo. \(taboo.title). \(taboo.why)")
                    }
                }
            }
        }
    }

    // MARK: Before you go

    private func checklistSection(_ country: Country) -> some View {
        let items = country.etiquetteChecklist
        let done = tickedCount(country)
        return VStack(alignment: .leading, spacing: CU.S.sm) {
            SectionHeader(
                title: "Before you go",
                subtitle: items.isEmpty ? nil : "\(done) of \(items.count) ticked",
                actionTitle: done > 0 ? "Reset" : nil,
                action: done > 0 ? { clearTicks(country) } : nil
            )

            if items.isEmpty {
                quietNote("No packing-list notes for \(country.name) yet.")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { index, line in
                        let key = tickKey(country, index)
                        let on = ticked.contains(key)
                        Button {
                            Haptics.select()
                            withAnimation(CU.A.snappy) {
                                if on { ticked.remove(key) } else { ticked.insert(key) }
                            }
                        } label: {
                            HStack(alignment: .top, spacing: CU.S.sm) {
                                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 21, weight: on ? .bold : .regular))
                                    .foregroundStyle(on ? CU.C.jade : CU.C.strokeStrong)
                                Text(line)
                                    .font(.cuBody)
                                    .foregroundStyle(on ? CU.C.textFaint : CU.C.text)
                                    .strikethrough(on, color: CU.C.textFaint)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 13)
                            .padding(.horizontal, CU.S.md)
                            .contentShape(Rectangle())
                        }
                        .cuPressable()
                        .accessibilityLabel(line)
                        .accessibilityValue(on ? "Ticked" : "Not ticked")
                        .accessibilityHint("Double tap to tick this off")

                        if index < items.count - 1 {
                            Rectangle()
                                .fill(CU.C.hairline)
                                .frame(height: 1)
                                .padding(.leading, CU.S.md + 21 + CU.S.sm)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).fill(CU.C.surface1))
                .clipShape(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                        .strokeBorder(CU.C.hairline, lineWidth: 1)
                )
            }
        }
    }

    private func allRulesLink(_ country: Country) -> some View {
        NavigationLink(value: Route.allRules(countryId: country.id)) {
            HStack(spacing: CU.S.sm) {
                Image(systemName: "list.bullet.rectangle.portrait.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(CU.C.brand)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(CU.C.brandTint))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Every rule for \(country.name)")
                        .font(.cuSubhead)
                        .foregroundStyle(CU.C.text)
                        .lineLimit(1)
                    Text("\(country.ruleCount) rules across \(country.modules.count) modules")
                        .font(.cuCaption)
                        .foregroundStyle(CU.C.textSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(CU.C.textFaint)
            }
            .padding(CU.S.md)
            .cuCard(radius: CU.R.md)
        }
        .cuPressable()
        .accessibilityLabel("Every rule for \(country.name), \(country.ruleCount) rules")
    }

    // MARK: - Shared bits

    private func quietNote(_ text: String) -> some View {
        Text(text)
            .font(.cuCallout)
            .foregroundStyle(CU.C.textSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CU.S.md)
            .cuCard(radius: CU.R.md, fill: CU.C.surface2, stroke: CU.C.hairline)
    }

    private var toastLayer: some View {
        Group {
            if let toast {
                HStack(spacing: 8) {
                    Image(systemName: toast.symbol)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(CU.C.jade)
                    Text(toast.text)
                        .font(.cuLabel)
                        .foregroundStyle(CU.C.text)
                }
                .padding(.horizontal, CU.S.md)
                .padding(.vertical, 11)
                .cuGlass()
                .padding(.bottom, CU.S.lg)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityAddTraits(.isStaticText)
            }
        }
        .animation(CU.A.snappy, value: toast)
    }

    // MARK: - Actions

    private func tickKey(_ country: Country, _ index: Int) -> String { "\(country.id)#\(index)" }

    private func tickedCount(_ country: Country) -> Int {
        country.etiquetteChecklist.indices.reduce(0) { $0 + (ticked.contains(tickKey(country, $1)) ? 1 : 0) }
    }

    private func clearTicks(_ country: Country) {
        Haptics.tap()
        withAnimation(CU.A.smooth) {
            for i in country.etiquetteChecklist.indices { ticked.remove(tickKey(country, i)) }
        }
    }

    private func save(_ phrase: Phrase, in country: Country) {
        if progress.progress(for: country.id).phrasesLearned.contains(phrase.native) {
            Haptics.tap()
            flash("Already in your phrasebook", symbol: "checkmark.circle.fill")
        } else {
            progress.markPhraseLearned(country: country, phrase: phrase)
            Haptics.success()
            flash("Saved · +\(Miles.phrase) miles", symbol: "checkmark.circle.fill")
        }
    }

    private func copy(_ value: String) {
        UIPasteboard.general.string = value
        Haptics.soft()
        flash("Copied to the clipboard", symbol: "doc.on.clipboard.fill")
    }

    private func flash(_ text: String, symbol: String) {
        withAnimation(CU.A.snappy) { toast = BriefToastMessage(text: text, symbol: symbol) }
    }

    private func dismissToastAfterPause() async {
        guard toast != nil else { return }
        try? await Task.sleep(for: .seconds(1.9))
        guard !Task.isCancelled else { return }
        withAnimation(CU.A.smooth) { toast = nil }
    }
}

// MARK: - Toast payload

private struct BriefToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let symbol: String
}

// MARK: - Tipping row payload

private struct BriefTipRow: Identifiable {
    let label: String
    let text: String
    let symbol: String
    var id: String { label }
}

// MARK: - Phrase row
//
// Native script leads at 26pt because that's the bit you show someone. Romanisation sits
// underneath at reading size, English below that. Tap saves it, hold copies it.

private struct BriefPhraseRow: View {
    let phrase: Phrase
    let learned: Bool
    let accent: Color
    /// nil when this destination has no voice. The strip below then never appears.
    let languageCode: String?
    let onTap: () -> Void
    let onCopy: () -> Void

    var body: some View {
        // The speakers live outside the save button rather than inside its label, because a button
        // nested in another button's label does not reliably get the tap.
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onTap) {
                HStack(alignment: .top, spacing: CU.S.sm) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(phrase.native)
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(CU.C.text)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        if phrase.showsRomanization {
                            Text(phrase.roman)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(CU.C.textSoft)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Text(phrase.english)
                            .font(.cuBody)
                            .foregroundStyle(CU.C.textFaint)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        if !phrase.context.isEmpty {
                            Text(phrase.context)
                                .font(.cuCaption)
                                .foregroundStyle(CU.C.textFaint)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }
                    }

                    Spacer(minLength: 0)

                    Image(systemName: learned ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 21, weight: learned ? .bold : .regular))
                        .foregroundStyle(learned ? CU.C.jade : CU.C.strokeStrong)
                        .padding(.top, 3)
                }
                .contentShape(Rectangle())
            }
            .cuPressable()
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.45).onEnded { _ in onCopy() }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(phrase.native). \(phrase.showsRomanization ? phrase.roman + ". " : "")\(phrase.english)")
            .accessibilityValue(learned ? "Saved to your phrasebook" : "Not saved")
            .accessibilityHint("Double tap to save this phrase")
            .accessibilityAction(named: "Copy") { onCopy() }

            if Speech.canSpeak(phrase.native, in: languageCode) {
                HStack(spacing: CU.S.xs) {
                    SpeakButton(text: phrase.native, languageCode: languageCode, size: 34, tint: accent)
                    SpeakButton(text: phrase.native, languageCode: languageCode, slow: true, size: 34, tint: accent)
                    Text("Normal · slow")
                        .font(.cuMicro)
                        .foregroundStyle(CU.C.textFaint)
                        .accessibilityHidden(true)
                }
                .padding(.top, CU.S.sm)
            }
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 72, alignment: .top)
        .cuCard(radius: CU.R.md,
                fill: CU.C.surface1,
                stroke: learned ? CU.C.jade.opacity(0.35) : CU.C.hairline)
    }
}

// MARK: - Gesture row

private struct BriefGestureRow: View {
    let gesture: String
    let meaning: String
    let warning: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: CU.S.xs) {
                Image(systemName: warning ? "hand.raised.fill" : "hand.point.up.left.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(warning ? CU.C.severity(.essential) : CU.C.brand)
                    .padding(.top, 2)
                Text(gesture)
                    .font(.cuSubhead)
                    .foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CU.S.xs)
                if warning { SeverityChip(severity: .essential) }
            }
            Text(meaning)
                .font(.cuBody)
                .foregroundStyle(CU.C.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CU.S.md)
        .cuCard(radius: CU.R.md,
                fill: warning ? CU.C.severityTint(.essential) : CU.C.surface1,
                stroke: warning ? CU.C.severity(.essential).opacity(0.22) : CU.C.hairline)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(warning ? "Careful. " : "")\(gesture). \(meaning)")
    }
}

import SwiftUI

/// The alphabet and the fifty words worth knowing, for each of a country's official languages.
struct LanguageView: View {
    let country: Country

    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    enum Mode: String, CaseIterable { case alphabet = "Alphabet", words = "Words" }

    @State private var mode: Mode = .alphabet
    @State private var languageIndex = 0
    @State private var query = ""

    private var languages: [LanguageRef] { country.languageList }
    private var language: LanguageRef? {
        languages.indices.contains(languageIndex) ? languages[languageIndex] : languages.first
    }
    private var lexicon: Lexicon? { language.flatMap { content.lexicon($0.code) } }
    private var palette: CountryPalette { country.palette }
    /// nil for the languages iOS has no voice for, which is most of them. Everything downstream
    /// treats nil as "this screen has no audio" and simply draws no speakers.
    private var speechCode: String? {
        language.flatMap { Speech.code(slug: $0.code, country: country.id) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.lg) {
                if languages.count > 1 { languagePicker }
                modePicker

                switch mode {
                case .alphabet: alphabetSection
                case .words:    wordsSection
                }

                Color.clear.frame(height: 20)
            }
            .padding(.top, CU.S.sm)
        }
        .background(CU.C.surface0)
        .navigationTitle(language.map { "\($0.name)" } ?? "Language")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.immediately)
    }

    // MARK: Pickers

    private var languagePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(Array(languages.enumerated()), id: \.element.id) { i, ref in
                    Button {
                        Haptics.select()
                        withAnimation(CU.A.snappy) { languageIndex = i }
                    } label: {
                        Chip(text: ref.name, tint: palette.primary,
                             background: CU.C.surface2, prominent: languageIndex == i)
                    }
                    .buttonStyle(.plain)
                }
            }
            .cuGutter()
        }
    }

    private var modePicker: some View {
        Picker("View", selection: $mode) {
            ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .cuGutter()
        .onChange(of: mode) { _, _ in Haptics.select() }
    }

    // MARK: Alphabet

    @ViewBuilder
    private var alphabetSection: some View {
        if let ref = language {
            VStack(alignment: .leading, spacing: CU.S.lg) {
                if !ref.note.isEmpty {
                    calloutCard(symbol: "info.circle.fill", text: ref.note, tint: palette.primary)
                        .cuGutter()
                }

                let scripts = ref.scriptIds.compactMap { content.script($0) }

                if !scripts.isEmpty {
                    ForEach(scripts) { script in
                        scriptCard(script)
                    }
                } else if let latin = content.latinVariant(ref.latinKey) {
                    latinCard(latin)
                } else {
                    EmptyStateView(
                        symbol: "character.book.closed",
                        title: "No alphabet to show",
                        message: "\(ref.name) doesn't have a written alphabet we can lay out here."
                    )
                    .cuGutter()
                }
            }
        }
    }

    private func scriptCard(_ script: WritingScript) -> some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            // Header
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: CU.S.xs) {
                    Text(script.name).font(.cuHeading).foregroundStyle(CU.C.text)
                    Text(script.nativeName).font(.cuCallout).foregroundStyle(CU.C.textFaint)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 6) {
                    Chip(text: script.kind.uppercased(), tint: palette.primary, background: palette.primary.opacity(0.12))
                    Chip(text: "\(script.characterCount) SHOWN", tint: CU.C.textSoft, background: CU.C.surface2)
                    if script.isRightToLeft {
                        Chip(text: "RIGHT TO LEFT", symbol: "arrow.left", tint: CU.C.warning, background: CU.C.warningTint)
                    }
                }
                Text(script.summary)
                    .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .cuGutter()

            if !script.learnFirst.isEmpty {
                calloutCard(symbol: "lightbulb.fill", text: script.learnFirst, tint: CU.C.warning)
                    .cuGutter()
            }

            ForEach(script.rows) { row in
                VStack(alignment: .leading, spacing: 6) {
                    Text(row.label.uppercased())
                        .font(.cuMicro).foregroundStyle(CU.C.textFaint)
                        .cuGutter()
                    charGrid(row.chars, wide: row.chars.contains { $0.c.count > 2 })
                }
            }
        }
        .padding(.bottom, CU.S.xs)
    }

    private func latinCard(_ latin: LatinVariant) -> some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: CU.S.xs) {
                    Text("Latin alphabet").font(.cuHeading).foregroundStyle(CU.C.text)
                    Spacer(minLength: 0)
                }
                Text(latin.chars.isEmpty
                     ? "\(latin.name) uses the same 26 letters as English."
                     : "\(latin.name) uses the 26 Latin letters plus \(latin.chars.count) of its own.")
                    .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .cuGutter()

            if !latin.note.isEmpty {
                calloutCard(symbol: "lightbulb.fill", text: latin.note, tint: CU.C.warning)
                    .cuGutter()
            }

            if !latin.chars.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("LETTERS \(latin.name.uppercased()) ADDS")
                        .font(.cuMicro).foregroundStyle(CU.C.textFaint)
                        .cuGutter()
                    charGrid(latin.chars, wide: true)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("THE SHARED 26").font(.cuMicro).foregroundStyle(CU.C.textFaint).cuGutter()
                charGrid(content.latinBase, wide: false, compact: true)
            }
        }
    }

    private func charGrid(_ chars: [ScriptChar], wide: Bool, compact: Bool = false) -> some View {
        // Fixed columns for character tables: the Japanese gojūon and similar grids are
        // learned as rows of five, so reflowing them to four defeats the point.
        let columns: [GridItem] = {
            if wide { return [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: CU.S.xs)] }
            let count = compact ? 6 : 5
            return Array(repeating: GridItem(.flexible(), spacing: CU.S.xs), count: count)
        }()
        return LazyVGrid(columns: columns, spacing: CU.S.xs) {
            ForEach(chars) { ch in
                VStack(spacing: 2) {
                    Text(ch.c)
                        .font(.system(size: compact ? 19 : 26, weight: .semibold))
                        .foregroundStyle(CU.C.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    if !compact || ch.r != ch.c.lowercased() {
                        Text(ch.r)
                            .font(.cuMicro)
                            .foregroundStyle(CU.C.textFaint)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: compact ? 46 : 62)
                .padding(.horizontal, 4)
                .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(CU.C.surface1))
                .overlay(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).strokeBorder(CU.C.hairline, lineWidth: 1))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(ch.c), \(ch.r)")
                .speakable(ch.c, languageCode: speechCode, tint: palette.primary)
            }
        }
        .cuGutter()
    }

    // MARK: Words

    @ViewBuilder
    private var wordsSection: some View {
        if let lex = lexicon {
            let filtered = filteredWords(lex)
            VStack(alignment: .leading, spacing: CU.S.md) {
                SearchField(text: $query, placeholder: "Search \(lex.words.count) words")
                    .cuGutter()

                if !lex.pronunciationTips.isEmpty && query.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("SAYING IT RIGHT").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                        ForEach(Array(lex.pronunciationTips.enumerated()), id: \.offset) { _, tip in
                            HStack(alignment: .top, spacing: 7) {
                                Image(systemName: "waveform")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(palette.primary)
                                    .padding(.top, 3)
                                Text(tip).font(.cuCallout).foregroundStyle(CU.C.textSoft)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                        }
                        if !lex.note.isEmpty {
                            Text(lex.note).font(.cuCaption).foregroundStyle(CU.C.textFaint)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }
                    }
                    .padding(CU.S.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cuCard(radius: CU.R.md)
                    .cuGutter()
                }

                if filtered.isEmpty {
                    EmptyStateView(symbol: "magnifyingglass", title: "No match",
                                   message: "Nothing in the \(lex.language) list matches that.",
                                   actionTitle: "Clear", action: { query = "" })
                        .cuGutter()
                } else {
                    ForEach(LexCategory.allCases) { cat in
                        let words = filtered.filter { $0.category == cat }
                        if !words.isEmpty {
                            VStack(alignment: .leading, spacing: CU.S.xs) {
                                HStack(spacing: 7) {
                                    Image(systemName: cat.symbol)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(cat.tint)
                                    Text(cat.title).font(.cuSubhead).foregroundStyle(CU.C.text)
                                    Spacer(minLength: 0)
                                    Text("\(words.count)").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                                }
                                ForEach(words) { word in
                                    wordRow(word)
                                }
                            }
                            .cuGutter()
                        }
                    }
                }
            }
        } else if let lang = language, lang.isUnwritten {
            // A signed language has no word list to be "on the way". Saying it is coming soon
            // would be a promise we can never keep, and it misrepresents the language.
            EmptyStateView(
                symbol: "hands.sparkles",
                title: "\(lang.name) is a signed language",
                message: lang.note.isEmpty
                    ? "It has no written form, so there is no alphabet or word list to show. It is learned in person, from its community."
                    : lang.note
            )
            .cuGutter()
        } else {
            EmptyStateView(
                symbol: "text.book.closed",
                title: "Word list on the way",
                message: language.map { "The \($0.name) essentials are still being written. The alphabet is ready now." }
                    ?? "This word list is still being written."
            )
            .cuGutter()
        }
    }

    private func filteredWords(_ lex: Lexicon) -> [LexWord] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return lex.words }
        return lex.words.filter {
            $0.english.lowercased().contains(q) || $0.roman.lowercased().contains(q) || $0.native.contains(q)
        }
    }

    // The speaker sits outside the save button rather than inside its label: a button nested in
    // another button's label does not reliably get the tap.
    private func wordRow(_ word: LexWord) -> some View {
        let learned = progress.progress(for: country.id).phrasesLearned.contains(word.native)
        return HStack(spacing: CU.S.xs) {
            Button {
                Haptics.soft()
                progress.markPhraseLearned(
                    country: country,
                    phrase: Phrase(native: word.native, roman: word.roman, english: word.english, context: "")
                )
            } label: {
                HStack(spacing: CU.S.sm) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(word.native)
                            .font(.system(size: 19, weight: .semibold, design: .rounded))
                            .foregroundStyle(CU.C.text)
                            .fixedSize(horizontal: false, vertical: true)
                        if word.showsRoman {
                            Text(word.roman).font(.cuCaption).foregroundStyle(CU.C.textFaint)
                        }
                    }
                    Spacer(minLength: CU.S.sm)
                    Text(word.english)
                        .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                        .multilineTextAlignment(.trailing)
                    Image(systemName: learned ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 18))
                        .foregroundStyle(learned ? CU.C.jade : palette.primary.opacity(0.55))
                }
                .contentShape(Rectangle())
            }
            .cuPressable()
            .accessibilityLabel("\(word.native), \(word.english). \(learned ? "Saved" : "Tap to save")")

            SpeakButton(text: word.native, languageCode: speechCode, size: 30, tint: palette.primary)
        }
        .padding(.horizontal, CU.S.sm)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(CU.C.surface1))
        .overlay(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).strokeBorder(CU.C.hairline, lineWidth: 1))
    }

    // MARK: Shared

    private func calloutCard(symbol: String, text: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
                .padding(.top, 2)
            Text(text)
                .font(.cuCallout).foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(tint.opacity(0.10)))
    }
}

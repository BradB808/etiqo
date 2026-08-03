import SwiftUI

// MARK: - Sentences and grammar
//
// Eight new kinds, and not one of them puts a native string on screen that the bundle did not
// already ship. The views here rearrange, blank out and quote; they never compose.
//
// They all answer through payloads the player already understands, so a kind that loses its
// dedicated view still plays on the generic one rather than leaving the game unrunnable.

// MARK: Shared furniture

/// One token of a sentence. Paper, not a button: a chip with a heavy border reads as a control
/// and these are the parts of a sentence being read.
struct SentenceToken: View {
    let text: String
    var isNative: Bool = true
    var rightToLeft: Bool = false
    /// Colours the border. The text only follows it once the answer is settled, because a word
    /// in the accent colour while it is still being moved around reads as an error.
    var tint: Color? = nil
    var tintsText: Bool = false
    var size: CGFloat = 20
    /// Drops to zero when the sentence closes into one line.
    var chrome: Double = 1
    var horizontalPadding: CGFloat = 11

    var body: some View {
        Text(text)
            .font(isNative ? .nativeText(size, .semibold) : .cuBodyMedium)
            .foregroundStyle(tintsText ? (tint ?? CU.C.text) : CU.C.text)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .environment(\.layoutDirection, rightToLeft ? .rightToLeft : .leftToRight)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: 46)
            .background(
                RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                    .fill(CU.C.surface1.opacity(chrome))
            )
            .overlay(
                RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                    .strokeBorder((tint ?? CU.C.hairlineStrong).opacity(chrome * 0.55), lineWidth: 1)
            )
    }
}

/// A straight rule, used as the base of a ruled gap.
private struct RuleLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

/// The gap in a cloze. A dotted rule on paper rather than a grey box, and it inks in from the
/// left as the chosen token settles into it.
struct RuledBlank: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Sizes the gap, and is never shown while it is still a gap.
    let placeholder: String
    let filled: String?
    var tint: Color = CU.C.text
    var isNative: Bool = true
    var size: CGFloat = 20

    @State private var inked: CGFloat = 0

    var body: some View {
        ZStack {
            Text(placeholder)
                .font(isNative ? .nativeText(size, .semibold) : .cuBodyMedium)
                .opacity(0)
                .accessibilityHidden(true)
            if let filled {
                Text(filled)
                    .font(isNative ? .nativeText(size, .semibold) : .cuBodyMedium)
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .padding(.horizontal, 8)
        // A one character answer would otherwise leave a gap narrower than the space either side
        // of it, and the sentence would read as having no hole in it at all.
        .frame(minWidth: 44, minHeight: 46)
        .overlay(alignment: .bottom) { rule }
        .accessibilityLabel(filled ?? "blank")
        .onAppear { settle() }
        .onChange(of: filled) { _, _ in settle() }
    }

    private var rule: some View {
        ZStack(alignment: .leading) {
            RuleLine()
                .stroke(CU.C.hairlineStrong, style: StrokeStyle(lineWidth: 2, dash: [4, 3.5]))
            GeometryReader { geo in
                Capsule()
                    .fill(tint)
                    .frame(width: geo.size.width * inked, height: 2.4)
                    .frame(maxHeight: .infinity, alignment: .center)
            }
        }
        .frame(height: 4)
        .padding(.bottom, 6)
    }

    private func settle() {
        guard filled != nil else { inked = 0; return }
        if reduceMotion {
            inked = 1
        } else {
            inked = 0
            withAnimation(.easeOut(duration: 0.20)) { inked = 1 }
        }
    }
}

/// The one line setup a form or register question opens with. Shared so "You have never met this
/// person before." looks the same wherever it is asked.
struct SituationStrip: View {
    let line: String
    let palette: CountryPalette

    var body: some View {
        HStack(alignment: .top, spacing: CU.S.xs) {
            Image(systemName: "person.fill.viewfinder")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(palette.primary)
                .padding(.top, 1)
            Text(line)
                .font(.cuCallout)
                .foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
            .fill(palette.primary.opacity(0.09)))
        .accessibilityElement(children: .combine)
    }
}

/// The line a grammar pack teaches with, quoted rather than paraphrased. Every appearance of a
/// pack sentence in this feature goes through here so none of them can drift.
struct TeachingQuote: View {
    let text: String
    var symbol: String = "quote.opening"
    var tint: Color = CU.C.warning
    var background: Color = CU.C.warningTint

    var body: some View {
        HStack(alignment: .top, spacing: CU.S.xs) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(tint)
                .padding(.top, 2)
            Text(text)
                .font(.cuCallout)
                .foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(background))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The teaching card
//
// A pattern has to be taught before it is tested. This is that card, and it is deliberately built
// like the culture feature's rule card: a chip, a short title, one paragraph, and a footer that
// says who checked it. Nothing on it is generated.

struct GrammarNoteCardView: View {
    let card: PresentCard
    /// Present for a sentence card, nil for a note or a point.
    let sentence: SentenceDetail?
    let palette: CountryPalette
    let speechCode: String?
    /// Only for the footer. Absent for 105 of the 119 courses, which is the normal case.
    let pack: GrammarPack?

    /// The engine builds three shapes of note card and the symbol is what tells them apart.
    /// Keying on it beats adding a fourth `ExerciseContent` case for a card that is not graded.
    private var isPackPoint: Bool { card.symbol == "puzzlepiece.fill" }
    private var isSentence: Bool { sentence != nil }

    private var chipText: String {
        if isSentence { return "PUTTING IT TOGETHER" }
        return isPackPoint ? "HOW IT WORKS" : "WORTH KNOWING"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            HStack(spacing: CU.S.xs) {
                Chip(text: chipText, symbol: card.symbol,
                     tint: palette.primary, background: palette.primary.opacity(0.14))
                Spacer(minLength: 0)
            }

            if let sentence {
                sentenceBody(sentence)
            } else {
                ruleBody
            }
        }
        .padding(CU.S.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.lg)
    }

    // MARK: A rule, or the language's own note

    @ViewBuilder
    private var ruleBody: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            // A pack point ships a title of its own. The lexicon note does not, and inventing one
            // would be writing a claim about the language that nobody reviewed.
            if isPackPoint, let title = card.categoryTitle, !title.isEmpty {
                Text(title)
                    .font(.cuTitle)
                    .foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(card.english)
                .font(.cuBody)
                .foregroundStyle(CU.C.textSoft)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            // The pack's own review field, verbatim and unglossed. Every pack currently ships as
            // "pending native speaker review", so a line reading "checked by" would be claiming
            // the one thing this feature is not allowed to claim.
            if isPackPoint, let pack, !pack.reviewedBy.isEmpty {
                Divider().overlay(CU.C.hairline)
                HStack(alignment: .top, spacing: 5) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.top, 1)
                    Text("Review: \(pack.reviewedBy)")
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .font(.cuMicro)
                .foregroundStyle(CU.C.textFaint)
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: A sentence, shown in its pieces before it is asked for in order

    @ViewBuilder
    private func sentenceBody(_ s: SentenceDetail) -> some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            FlowLayout(spacing: 5, lineSpacing: 5, alignment: .leading) {
                ForEach(Array(s.tokens.enumerated()), id: \.offset) { _, token in
                    SentenceToken(text: token,
                                  isNative: !s.isRomanised,
                                  rightToLeft: card.isRightToLeft,
                                  size: 19)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(s.display)

            // The script under a romanisation, because implying that Japanese puts spaces where
            // the tiles do would be teaching something false.
            if let native = s.nativeReveal, !native.isEmpty, s.isRomanised {
                HStack(spacing: CU.S.xs) {
                    NativeText(text: native, size: 22, weight: .semibold,
                               rightToLeft: card.isRightToLeft, color: CU.C.text)
                    SpeakButton(text: native, languageCode: speechCode, size: 28, tint: palette.primary)
                    Spacer(minLength: 0)
                }
            } else if !s.display.isEmpty {
                HStack(spacing: CU.S.xs) {
                    SpeakButton(text: s.display, languageCode: speechCode, size: 28, tint: palette.primary)
                    Spacer(minLength: 0)
                }
            }

            Text(s.gloss)
                .font(.cuHeading)
                .foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)

            if let context = s.context, !context.isEmpty {
                TeachingQuote(text: context, tint: palette.primary,
                              background: palette.primary.opacity(0.09))
            }
        }
    }
}

// MARK: - Fill the gap

struct ClozeExerciseView: View {
    let choice: ChoiceExercise
    let cloze: ClozeDetail
    let palette: CountryPalette
    let selected: Int?
    let revealed: Bool
    let onSelect: (Int) -> Void

    private var chosen: String? {
        guard let selected, choice.options.indices.contains(selected) else { return nil }
        return choice.options[selected].text
    }

    private var correct: Bool { selected == choice.correctIndex }

    private var fullText: String { cloze.tokens.joined(separator: " ") }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.lg) {
            VStack(alignment: .leading, spacing: CU.S.sm) {
                Text("WHICH WORD IS MISSING?")
                    .font(.cuMicro)
                    .foregroundStyle(CU.C.textFaint)

                FlowLayout(spacing: 5, lineSpacing: 5, alignment: .leading) {
                    ForEach(Array(cloze.tokens.enumerated()), id: \.offset) { i, token in
                        if i == cloze.blankIndex {
                            RuledBlank(placeholder: cloze.answer,
                                       filled: chosen,
                                       tint: revealed ? (correct ? CU.C.success : CU.C.warning) : palette.primary,
                                       isNative: !cloze.isRomanised)
                        } else {
                            SentenceToken(text: token,
                                          isNative: !cloze.isRomanised,
                                          rightToLeft: choice.isRightToLeft,
                                          size: 19)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.layoutDirection, choice.isRightToLeft ? .rightToLeft : .leftToRight)

                if let gloss = choice.prompt.displaySecondary, !gloss.isEmpty {
                    Text(gloss)
                        .font(.cuCallout)
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ChoiceOptionsGrid(choice: choice,
                              palette: palette,
                              selected: selected,
                              revealed: revealed,
                              onSelect: onSelect)

            if revealed {
                VStack(alignment: .leading, spacing: 3) {
                    Text("IT IS WRITTEN")
                        .font(.cuMicro).foregroundStyle(CU.C.textFaint)
                    Text(fullText)
                        .font(.nativeText(18, .semibold))
                        .foregroundStyle(CU.C.text)
                        .environment(\.layoutDirection, choice.isRightToLeft ? .rightToLeft : .leftToRight)
                        .fixedSize(horizontal: false, vertical: true)
                    if let native = cloze.nativeReveal, !native.isEmpty, cloze.isRomanised {
                        Text(native)
                            .font(.nativeText(18, .semibold))
                            .foregroundStyle(CU.C.textSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(.opacity)
            }
        }
    }
}

// MARK: - What is out of place

struct OrderFixView: View {
    let choice: ChoiceExercise
    let fix: OrderFixDetail
    let palette: CountryPalette
    let selected: Int?
    let revealed: Bool
    let onSelect: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var snapped = false

    private struct Token: Identifiable, Hashable {
        let id: Int
        let text: String
    }

    /// Ids stay with the token rather than with the position, so putting the pair back is a move
    /// rather than two words swapping their text.
    private var tokens: [Token] {
        var out = fix.tokens.enumerated().map { Token(id: $0.offset, text: $0.element) }
        if snapped, out.indices.contains(fix.swappedIndex + 1) {
            out.swapAt(fix.swappedIndex, fix.swappedIndex + 1)
        }
        return out
    }

    /// Which pair the learner has their finger on, from the option's own id.
    private var highlighted: Int? {
        guard let selected, choice.options.indices.contains(selected) else { return nil }
        return pairIndex(choice.options[selected].id)
    }

    private var correctPair: Int? {
        guard choice.options.indices.contains(choice.correctIndex) else { return nil }
        return pairIndex(choice.options[choice.correctIndex].id)
    }

    private func pairIndex(_ id: String) -> Int? {
        Int(id.split(separator: ":").last.map(String.init) ?? "")
    }

    private func tint(for position: Int) -> Color? {
        // After the reveal the pair that was wrong is the one worth looking at, whether or not it
        // is the one that was tapped.
        let pair = revealed ? correctPair : highlighted
        guard let pair else { return nil }
        guard position == pair || position == pair + 1 else { return nil }
        if !revealed { return palette.primary }
        return snapped ? CU.C.success : CU.C.warning
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.lg) {
            VStack(alignment: .leading, spacing: CU.S.sm) {
                Text("TWO OF THESE WORDS ARE THE WRONG WAY ROUND")
                    .font(.cuMicro)
                    .foregroundStyle(CU.C.textFaint)
                    .fixedSize(horizontal: false, vertical: true)

                FlowLayout(spacing: 5, lineSpacing: 5, alignment: .leading) {
                    ForEach(Array(tokens.enumerated()), id: \.element.id) { position, token in
                        SentenceToken(text: token.text,
                                      isNative: choice.options.first?.isNative ?? true,
                                      rightToLeft: choice.isRightToLeft,
                                      tint: tint(for: position),
                                      tintsText: tint(for: position) != nil,
                                      size: 19)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.layoutDirection, choice.isRightToLeft ? .rightToLeft : .leftToRight)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tokens.map(\.text).joined(separator: " "))

                if let gloss = choice.prompt.displaySecondary, !gloss.isEmpty {
                    Text(gloss)
                        .font(.cuCallout)
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ChoiceOptionsGrid(choice: choice,
                              palette: palette,
                              selected: selected,
                              revealed: revealed,
                              onSelect: onSelect)
        }
        // The snap is the reveal: right or wrong, the pair goes back where the bundle has it and
        // the learner sees the written order rather than only reading about it.
        .onChange(of: revealed) { _, isRevealed in
            guard isRevealed else { return }
            withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : CU.A.settle) { snapped = true }
        }
    }
}

// MARK: - Which form

struct FormChoiceView: View {
    let choice: ChoiceExercise
    let palette: CountryPalette
    let selected: Int?
    let revealed: Bool
    let onSelect: (Int) -> Void

    // The pack's `teach` line is the reveal, and the player's feedback banner already prints it
    // verbatim. Repeating it here put the same paragraph on screen twice, so this view stops at
    // the options and lets the banner do the teaching.
    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.lg) {
            if !choice.prompt.instruction.isEmpty {
                SituationStrip(line: choice.prompt.instruction, palette: palette)
            }

            Text(choice.prompt.display)
                .font(.cuDisplay(23))
                .foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)

            ChoiceOptionsGrid(choice: choice,
                              palette: palette,
                              selected: selected,
                              revealed: revealed,
                              onSelect: onSelect)
        }
    }
}

// MARK: - Build the sentence
//
// The signature screen of the new content. Tiles travel into their slots and settle, and when the
// sentence is right the gaps between the slots close so the pieces visibly become one line.

struct SentenceBuildView: View {
    let exercise: Exercise
    let tile: TileExercise
    let palette: CountryPalette
    @Binding var placed: [String]
    let revealed: Bool
    let wasCorrect: Bool
    let speechCode: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tray

    @State private var closed = false

    private var detail: SentenceDetail? { exercise.sentence }
    private var direction: LayoutDirection { tile.isRightToLeft ? .rightToLeft : .leftToRight }

    private func text(_ id: String) -> String { tile.tiles.first { $0.id == id }?.text ?? "" }

    /// Short instructions are a label. The pattern swap's is a sentence ("You know X. Now ask
    /// about Y."), and shouting it in caps makes it unreadable.
    private var instructionIsLabel: Bool { tile.instruction.count <= 34 }

    private var gap: CGFloat { closed ? 3 : 6 }
    private var chrome: Double { closed ? 0 : 1 }
    private var tokenPadding: CGFloat { closed ? 1 : 11 }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.lg) {
            header
            slots
            if !closed { trayRow }
            if revealed { reveal }
        }
        .onChange(of: revealed) { _, isRevealed in
            guard isRevealed, wasCorrect else { return }
            // Only a correct build closes. Closing a wrong order would show it as a sentence.
            if reduceMotion {
                closed = true
            } else {
                withAnimation(.easeInOut(duration: 0.22)) { closed = true }
            }
        }
    }

    // MARK: Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: CU.S.xs) {
            if instructionIsLabel {
                Text(tile.instruction.uppercased())
                    .font(.cuMicro)
                    .foregroundStyle(CU.C.textFaint)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(tile.instruction)
                    .font(.cuCallout)
                    .foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(tile.gloss)
                .font(.cuDisplay(23))
                .foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var slots: some View {
        FlowLayout(spacing: gap, lineSpacing: gap, alignment: .leading) {
            ForEach(0..<tile.slotCount, id: \.self) { i in
                let id = placed.indices.contains(i) ? placed[i] : nil
                Button {
                    guard let id, !revealed else { return }
                    Haptics.soft()
                    withAnimation(reduceMotion ? .easeInOut(duration: 0.12) : CU.A.settle) {
                        placed.removeAll { $0 == id }
                    }
                } label: {
                    if let id {
                        SentenceToken(text: text(id),
                                      isNative: true,
                                      rightToLeft: tile.isRightToLeft,
                                      tint: revealed ? (wasCorrect ? CU.C.success : CU.C.warning) : palette.primary,
                                      tintsText: revealed,
                                      chrome: chrome,
                                      horizontalPadding: tokenPadding)
                            .matchedGeometryEffect(id: id, in: tray)
                    } else {
                        emptySlot
                    }
                }
                .buttonStyle(.plain)
                .disabled(revealed)
                .accessibilityLabel(id == nil ? "Empty slot \(i + 1)"
                                    : "Slot \(i + 1), \(text(id!)), tap to take it back")
            }
        }
        .environment(\.layoutDirection, direction)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, closed ? 0 : CU.S.xs)
        .padding(.vertical, CU.S.sm)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
            .fill(CU.C.surface2.opacity(closed ? 0 : 0.6)))
    }

    /// The same ruled outline the word builder already uses. A thin underline alone measured as
    /// almost invisible next to it, and two builders in one game should not draw slots two ways.
    private var emptySlot: some View {
        Color.clear
            .frame(minWidth: 62, minHeight: 46)
            .overlay(
                RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                    .strokeBorder(CU.C.hairlineStrong,
                                  style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            )
    }

    private var trayRow: some View {
        FlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(tile.tiles) { t in
                let used = placed.contains(t.id)
                Button {
                    guard !used, !revealed, placed.count < tile.slotCount else { return }
                    Haptics.soft()
                    withAnimation(reduceMotion ? .easeInOut(duration: 0.12) : CU.A.settle) {
                        placed.append(t.id)
                    }
                } label: {
                    if used {
                        // Holds the tray's shape while the tile is away, so nothing reflows under
                        // the finger between two taps.
                        SentenceToken(text: t.text, rightToLeft: tile.isRightToLeft)
                            .opacity(0.18)
                    } else {
                        SentenceToken(text: t.text, rightToLeft: tile.isRightToLeft)
                            .matchedGeometryEffect(id: t.id, in: tray)
                    }
                }
                .cuPressable()
                .disabled(used || revealed)
                .accessibilityLabel("\(t.text), tile")
                .accessibilityHint(used ? "Already placed" : "Places it in the next slot")
            }
        }
        .environment(\.layoutDirection, direction)
        .transition(.opacity)
    }

    @ViewBuilder
    private var reveal: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(wasCorrect ? "IT READS" : "HERE IT IS THE WAY IT IS WRITTEN")
                .font(.cuMicro)
                .foregroundStyle(CU.C.textFaint)
            HStack(spacing: CU.S.xs) {
                Text(tile.answer)
                    .font(.nativeText(18, .semibold))
                    .foregroundStyle(CU.C.text)
                    .environment(\.layoutDirection, direction)
                    .fixedSize(horizontal: false, vertical: true)
                SpeakButton(text: detail?.nativeReveal ?? tile.answer,
                            languageCode: speechCode, size: 26, tint: palette.primary)
                Spacer(minLength: 0)
            }
            if let native = detail?.nativeReveal, !native.isEmpty, detail?.isRomanised == true {
                Text(native)
                    .font(.nativeText(18, .semibold))
                    .foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .transition(.opacity)
    }
}

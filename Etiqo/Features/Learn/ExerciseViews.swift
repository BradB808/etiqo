import SwiftUI

// MARK: - Choice family
//
// Eight of the graded kinds are "read the prompt, tap one of four". They share one view so the
// glyph drill, the numeral plate and the odd one out all feel like the same game.

struct ChoiceExerciseView: View {
    let exercise: Exercise
    let choice: ChoiceExercise
    let palette: CountryPalette
    let selected: Int?
    let revealed: Bool
    let speechCode: String?
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.lg) {
            prompt
            ChoiceOptionsGrid(choice: choice,
                              palette: palette,
                              selected: selected,
                              revealed: revealed,
                              onSelect: onSelect)
        }
    }

    // MARK: Prompt

    @ViewBuilder
    private var prompt: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            Text(choice.prompt.instruction.uppercased())
                .font(.cuMicro)
                .foregroundStyle(CU.C.textFaint)
                .fixedSize(horizontal: false, vertical: true)

            if choice.prompt.isNumeral {
                numeralPlate
            } else if choice.prompt.isNativeDisplay {
                VStack(spacing: 6) {
                    HStack(spacing: CU.S.xs) {
                        Spacer(minLength: 0)
                        NativeText(text: choice.prompt.display,
                                   size: choice.prompt.display.count > 10 ? 30 : 42,
                                   weight: .semibold,
                                   rightToLeft: choice.isRightToLeft,
                                   roman: choice.prompt.displaySecondary)
                        if exercise.kind.promptCanBeSpoken {
                            SpeakButton(text: choice.prompt.display, languageCode: speechCode,
                                        size: 30, tint: palette.primary)
                        }
                        Spacer(minLength: 0)
                    }
                    if let secondary = choice.prompt.displaySecondary {
                        Text(secondary)
                            .font(.cuCallout)
                            .foregroundStyle(CU.C.textSoft)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, CU.S.md)
            } else {
                Text(choice.prompt.display)
                    .font(.cuDisplay(24))
                    .foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let secondary = choice.prompt.displaySecondary {
                    Text(secondary)
                        .font(.cuCallout)
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var numeralPlate: some View {
        Text(choice.prompt.display)
            .font(.cuStat(64))
            .foregroundStyle(palette.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 118)
            .background(
                RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                    .fill(palette.primary.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                    .strokeBorder(palette.primary.opacity(0.25), lineWidth: 1)
            )
            .accessibilityLabel("The number \(choice.prompt.display)")
    }
}

// MARK: - Option set
//
// Split out from the prompt so the sentence and grammar kinds can put their own thing above four
// options and still be answered by exactly the same rows the rest of the game uses.

struct ChoiceOptionsGrid: View {
    let choice: ChoiceExercise
    let palette: CountryPalette
    let selected: Int?
    let revealed: Bool
    let onSelect: (Int) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    /// Four single characters do not want four full-width rows. Anything short goes in a grid.
    private var usesGrid: Bool {
        guard typeSize < .accessibility1 else { return false }
        return choice.options.allSatisfy { $0.text.count <= 12 && ($0.secondary?.count ?? 0) <= 14 }
    }

    /// The correction mark is drawn under the right answer only when the learner picked another
    /// one. Nothing is marked when they were right: the ink is the whole feedback.
    private var missed: Bool {
        revealed && selected != nil && selected != choice.correctIndex
    }

    var body: some View {
        if usesGrid {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: CU.S.xs),
                                GridItem(.flexible(), spacing: CU.S.xs)],
                      spacing: CU.S.xs) {
                ForEach(Array(choice.options.enumerated()), id: \.element.id) { i, option in
                    optionRow(i, option, centred: true)
                }
            }
        } else {
            VStack(spacing: CU.S.xs) {
                ForEach(Array(choice.options.enumerated()), id: \.element.id) { i, option in
                    optionRow(i, option, centred: false)
                }
            }
        }
    }

    private func optionRow(_ i: Int, _ option: ChoiceOption, centred: Bool) -> some View {
        ChoiceOptionRow(option: option,
                        state: state(of: i),
                        accent: palette.primary,
                        centred: centred,
                        rightToLeft: choice.isRightToLeft && option.isNative,
                        correction: missed && i == choice.correctIndex,
                        onTap: { onSelect(i) })
        .disabled(revealed)
    }

    private func state(of i: Int) -> ChoiceOptionRow.State {
        guard revealed else { return selected == i ? .selected : .idle }
        if i == choice.correctIndex { return .correct }
        if i == selected { return .incorrect }
        return .dimmed
    }
}

// MARK: - Option row

struct ChoiceOptionRow: View {
    enum State { case idle, selected, correct, incorrect, dimmed }

    let option: ChoiceOption
    let state: State
    var accent: Color = CU.C.brand
    var centred: Bool = false
    var rightToLeft: Bool = false
    /// Draw a correction mark under this row. Set on the right answer when another was chosen.
    var correction: Bool = false
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Where the finger landed, so the ink has a source. Centre until something is tapped, which
    /// is also the right answer for the row the learner never touched.
    ///
    /// Fully qualified because this view already has a nested `State` enum, and an unqualified
    /// `@State` here resolves to that enum rather than to the property wrapper.
    @SwiftUI.State private var touch: UnitPoint = .center

    private var tint: Color {
        switch state {
        case .idle, .dimmed: return CU.C.hairline
        case .selected:      return accent
        case .correct:       return CU.C.success
        case .incorrect:     return CU.C.warning
        }
    }

    /// The correct row's fill arrives as ink rather than as a colour swap, so this stays neutral
    /// underneath it. Everything else keeps the plain crossfade it always had.
    private var background: Color {
        switch state {
        case .incorrect: return CU.C.warningTint
        default:         return CU.C.surface1
        }
    }

    private var symbol: String? {
        switch state {
        case .correct:   return "checkmark.circle.fill"
        case .incorrect: return "info.circle.fill"
        default:         return nil
        }
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: CU.S.sm) {
                VStack(alignment: centred ? .center : .leading, spacing: 2) {
                    if option.isNative {
                        Text(option.text)
                            .font(.nativeText(option.text.count <= 3 ? 30 : 20, .semibold))
                            .environment(\.layoutDirection, rightToLeft ? .rightToLeft : .leftToRight)
                            .minimumScaleFactor(0.55)
                    } else {
                        Text(option.text)
                            .font(.cuBodyMedium)
                    }
                    if let secondary = option.secondary {
                        Text(secondary)
                            .font(.cuCaption)
                            .foregroundStyle(CU.C.textFaint)
                    }
                }
                .foregroundStyle(state == .dimmed ? CU.C.textFaint : CU.C.text)
                .multilineTextAlignment(centred ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: centred ? .infinity : nil, alignment: centred ? .center : .leading)

                if !centred { Spacer(minLength: 0) }
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(state == .correct ? CU.C.success : CU.C.warning)
                        // The one bouncy thing in the interaction, and it is a glyph rather than
                        // the whole row: a row that springs pushes the options under it around.
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                }
            }
            .padding(.horizontal, CU.S.md)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity, minHeight: centred ? 74 : 0, alignment: centred ? .center : .leading)
            .cuInk(state == .correct, origin: touch, color: CU.C.successTint,
                   base: background, cornerRadius: CU.R.md)
            // The ink layer does not take touches, and the row's fill now lives inside it, so
            // without this the only tappable part of a four option row is the glyphs themselves.
            .contentShape(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                    .strokeBorder(tint, lineWidth: state == .idle || state == .dimmed ? 1 : 1.8)
            )
            .overlay(alignment: .bottom) {
                if correction {
                    CorrectionMark(isActive: true)
                        .padding(.horizontal, CU.S.sm)
                        .offset(y: 5)
                }
            }
            .opacity(state == .dimmed ? 0.5 : 1)
            // No shake and no wobble. A wrong answer lifts a little and dims, which is a page
            // being set aside rather than a telling off.
            .offset(y: reduceMotion ? 0 : (state == .incorrect ? -2 : 0))
            .opacity(state == .incorrect ? 0.88 : 1)
        }
        .cuPressable()
        .cuTouchPoint($touch)
        .cuAnimation(CU.A.bouncy, value: state == .correct)
        .cuAnimation(CU.A.quick, value: state == .incorrect)
        .accessibilityLabel(option.secondary.map { "\(option.text), \($0)" } ?? option.text)
        .accessibilityHint(state == .correct ? "Correct answer"
                           : state == .incorrect ? "Your answer, not correct" : "")
    }
}

// MARK: - Present card
//
// Not graded. It is the moment a word is introduced, so it gets room and a speaker where the
// device has a voice for the language.

struct PresentCardView: View {
    let card: PresentCard
    let palette: CountryPalette
    let speechCode: String?

    var body: some View {
        // No greedy spacers: the player centres this card in whatever room is left, and a card
        // that stretches turns a two line Latin letter into a sheet of white.
        VStack(spacing: CU.S.md) {
            if let title = card.categoryTitle {
                Chip(text: title.uppercased(), symbol: card.symbol,
                     tint: palette.primary, background: palette.primary.opacity(0.14))
            }

            if !card.native.isEmpty {
                VStack(spacing: CU.S.xs) {
                    NativeText(text: card.native,
                               size: card.native.count > 14 ? 30 : 40,
                               weight: .bold,
                               rightToLeft: card.isRightToLeft,
                               roman: card.roman)
                    if let roman = card.roman {
                        Text(roman)
                            .font(.cuSubhead)
                            .foregroundStyle(CU.C.textSoft)
                            .multilineTextAlignment(.center)
                    }
                    SpeakButton(text: card.native, languageCode: speechCode, size: 34, tint: palette.primary)
                        .padding(.top, 2)
                }
            }

            Text(card.english)
                .font(card.native.isEmpty ? .cuTitle : .cuHeading)
                .foregroundStyle(CU.C.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let note = card.note {
                HStack(alignment: .top, spacing: CU.S.xs) {
                    Image(systemName: "waveform")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(palette.primary)
                        .padding(.top, 2)
                    Text(note)
                        .font(.cuCallout)
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CU.S.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                    .fill(palette.primary.opacity(0.09)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CU.S.lg)
        .cuCard(radius: CU.R.lg)
    }
}

// MARK: - Script row card

struct ScriptRowCardView: View {
    let card: ScriptRowCard
    let palette: CountryPalette
    let speechCode: String?

    @Environment(\.dynamicTypeSize) private var typeSize

    private var columns: [GridItem] {
        // Character grids are learned in rows of five. They drop to three rather than reflowing
        // to something the eye cannot group.
        let count = typeSize >= .accessibility1 ? 3 : 5
        return Array(repeating: GridItem(.flexible(), spacing: CU.S.xs), count: count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: CU.S.xs) {
                    Text(card.scriptName).font(.cuHeading).foregroundStyle(CU.C.text)
                    Spacer(minLength: 0)
                    Chip(text: card.label.uppercased(), tint: palette.primary,
                         background: palette.primary.opacity(0.14))
                }
                if !card.note.isEmpty {
                    Text(card.note)
                        .font(.cuCallout)
                        .foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let learnFirst = card.learnFirst, !learnFirst.isEmpty {
                HStack(alignment: .top, spacing: CU.S.xs) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(CU.C.warning)
                        .padding(.top, 2)
                    Text(learnFirst)
                        .font(.cuCallout)
                        .foregroundStyle(CU.C.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CU.S.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                    .fill(CU.C.warningTint))
            }

            LazyVGrid(columns: columns, spacing: CU.S.xs) {
                ForEach(card.chars) { ch in
                    VStack(spacing: 3) {
                        Text(ch.c)
                            .font(.nativeText(26, .semibold))
                            .foregroundStyle(CU.C.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Text(ch.r)
                            .font(.cuMicro)
                            .foregroundStyle(CU.C.textFaint)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 64)
                    .padding(.horizontal, 4)
                    .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(CU.C.surface2))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(ch.c), \(ch.r)")
                    .speakable(ch.c, languageCode: speechCode, tint: palette.primary)
                }
            }
            .environment(\.layoutDirection, card.isRightToLeft ? .rightToLeft : .leftToRight)
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cuCard(radius: CU.R.lg)
    }
}

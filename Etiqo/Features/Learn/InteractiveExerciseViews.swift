import SwiftUI

// MARK: - Flow layout
//
// Tiles are words, so they are all different widths and there is no sensible column count.

struct FlowLayout: Layout {
    var spacing: CGFloat = CU.S.xs
    var lineSpacing: CGFloat = CU.S.xs
    var alignment: HorizontalAlignment = .center

    /// Spacing is animatable so the assembled sentence can close its own gaps: the tiles slide
    /// together into one line rather than the line being swapped for a Text.
    var animatableData: CGFloat {
        get { spacing }
        set { spacing = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 0)).width
        let rows = layout(subviews: subviews, width: width)
        let height = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let rows = layout(subviews: subviews, width: bounds.width)
        var y = bounds.minY
        for row in rows {
            let rowWidth = row.items.reduce(0) { $0 + $1.size.width } + spacing * CGFloat(max(0, row.items.count - 1))
            var x: CGFloat
            switch alignment {
            case .leading: x = bounds.minX
            case .trailing: x = bounds.maxX - rowWidth
            default: x = bounds.minX + (bounds.width - rowWidth) / 2
            }
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: x, y: y + (row.height - item.size.height) / 2),
                                           proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var items: [(index: Int, size: CGSize)] = []
        var height: CGFloat = 0
    }

    private func layout(subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        var x: CGFloat = 0
        for (i, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width, !current.items.isEmpty {
                rows.append(current)
                current = Row()
                x = 0
            }
            current.items.append((i, size))
            current.height = max(current.height, size.height)
            x += size.width + spacing
        }
        if !current.items.isEmpty { rows.append(current) }
        return rows
    }
}

// MARK: - Match up
//
// Five native words, five English, tap one then its partner. It cannot be failed and there is no
// countdown: the stopwatch can only earn a small new-best bonus, never take anything away.

struct MatchGridView: View {
    let match: MatchExercise
    let palette: CountryPalette
    let hideTimer: Bool
    let onFinish: (_ cleanKeys: Set<String>, _ misTaps: Int, _ seconds: Double) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedLeft: String?
    @State private var selectedRight: String?
    @State private var matched: Set<String> = []
    @State private var dirty: Set<String> = []
    @State private var wrongFlash: Set<String> = []
    @State private var misTaps = 0
    @State private var startedAt = Date()
    @State private var reported = false

    private func pair(_ id: String) -> MatchPair? { match.pairs.first { $0.id == id } }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            HStack {
                Text(match.instruction.uppercased())
                    .font(.cuMicro)
                    .foregroundStyle(CU.C.textFaint)
                Spacer(minLength: CU.S.xs)
                if !hideTimer {
                    TimelineView(.periodic(from: startedAt, by: 1)) { context in
                        let elapsed = Int(context.date.timeIntervalSince(startedAt))
                        Text("\(elapsed / 60):\(String(format: "%02d", elapsed % 60))")
                            .font(.cuStat(13))
                            .foregroundStyle(CU.C.textFaint)
                    }
                    .accessibilityHidden(true)
                }
            }

            HStack(alignment: .top, spacing: CU.S.xs) {
                column(ids: match.leftOrder, native: true)
                column(ids: match.rightOrder, native: false)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityHint("Select a word, then select its meaning")
        .onAppear { startedAt = Date() }
    }

    private func column(ids: [String], native: Bool) -> some View {
        VStack(spacing: CU.S.xs) {
            ForEach(ids, id: \.self) { id in
                if let p = pair(id) {
                    cell(p, native: native)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func cell(_ p: MatchPair, native: Bool) -> some View {
        let isMatched = matched.contains(p.id)
        let isSelected = native ? selectedLeft == p.id : selectedRight == p.id
        let isWrong = wrongFlash.contains(p.id)
        let border: Color = isMatched ? CU.C.success
            : isWrong ? CU.C.warning
            : isSelected ? palette.primary
            : CU.C.hairline

        return Button {
            tap(p, native: native)
        } label: {
            VStack(spacing: 2) {
                if native {
                    Text(p.native)
                        .font(.nativeText(17, .semibold))
                        .environment(\.layoutDirection, match.isRightToLeft ? .rightToLeft : .leftToRight)
                    if let roman = p.roman {
                        Text(roman).font(.cuMicro).foregroundStyle(CU.C.textFaint)
                    }
                } else {
                    Text(p.english).font(.cuCallout)
                }
            }
            .foregroundStyle(CU.C.text)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.6)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 58)
            .padding(.horizontal, CU.S.xs)
            .padding(.vertical, CU.S.xs)
            .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                .fill(isMatched ? CU.C.successTint : (isWrong ? CU.C.warningTint : CU.C.surface1)))
            .overlay(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                .strokeBorder(border, lineWidth: isMatched || isSelected || isWrong ? 1.8 : 1))
            .opacity(isMatched ? 0.55 : 1)
            .scaleEffect(reduceMotion ? 1 : (isSelected ? 1.03 : 1))
        }
        .cuPressable()
        .disabled(isMatched)
        .cuAnimation(CU.A.snappy, value: isSelected)
        .cuAnimation(CU.A.smooth, value: isMatched)
        .accessibilityLabel(native ? (p.roman.map { "\(p.native), \($0)" } ?? p.native) : p.english)
        .accessibilityAddTraits(isMatched ? .isSelected : [])
    }

    private func tap(_ p: MatchPair, native: Bool) {
        guard !matched.contains(p.id) else { return }
        Haptics.select()
        if native { selectedLeft = p.id } else { selectedRight = p.id }
        guard let left = selectedLeft, let right = selectedRight else { return }

        if left == right {
            matched.insert(p.id)
            Haptics.success()
            selectedLeft = nil
            selectedRight = nil
            if matched.count == match.pairs.count { finish() }
        } else {
            // Amber flash, both deselect. Nothing is lost, the pair simply comes round again.
            misTaps += 1
            dirty.insert(left)
            dirty.insert(right)
            Haptics.warning()
            let flashed: Set<String> = [left, right]
            wrongFlash = flashed
            selectedLeft = nil
            selectedRight = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                wrongFlash.subtract(flashed)
            }
        }
    }

    private func finish() {
        guard !reported else { return }
        reported = true
        let clean = Set(match.pairs.filter { !dirty.contains($0.id) }.map(\.itemKey))
        let seconds = Date().timeIntervalSince(startedAt)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            onFinish(clean, misTaps, seconds)
        }
    }
}

// MARK: - Build the word
//
// Slot count equals the true tile count, so the two decoys are visible as leftovers. That is the
// puzzle, not a trick.

struct TileAssemblyView: View {
    let tile: TileExercise
    let palette: CountryPalette
    @Binding var placed: [String]
    let revealed: Bool
    let wasWrong: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shake = false

    private var direction: LayoutDirection { tile.isRightToLeft ? .rightToLeft : .leftToRight }

    private func text(_ id: String) -> String { tile.tiles.first { $0.id == id }?.text ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.lg) {
            VStack(alignment: .leading, spacing: CU.S.xs) {
                Text(tile.instruction.uppercased())
                    .font(.cuMicro)
                    .foregroundStyle(CU.C.textFaint)
                Text(tile.gloss)
                    .font(.cuDisplay(24))
                    .foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Slots
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(0..<tile.slotCount, id: \.self) { i in
                    let id = placed.indices.contains(i) ? placed[i] : nil
                    Button {
                        guard let id, !revealed else { return }
                        Haptics.soft()
                        placed.removeAll { $0 == id }
                    } label: {
                        Text(id.map(text) ?? " ")
                            .font(.nativeText(20, .semibold))
                            .foregroundStyle(CU.C.text)
                            .frame(minWidth: 46, minHeight: 48)
                            .padding(.horizontal, 12)
                            .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                                .fill(id == nil ? Color.clear : CU.C.surface1))
                            .overlay(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                                .strokeBorder(id == nil ? CU.C.hairlineStrong : palette.primary.opacity(0.5),
                                              style: StrokeStyle(lineWidth: id == nil ? 1.5 : 1.5,
                                                                 dash: id == nil ? [5, 4] : [])))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(id == nil ? "Empty slot \(i + 1)" : "Slot \(i + 1), \(text(id!)), tap to take it back")
                }
            }
            .environment(\.layoutDirection, direction)
            .frame(maxWidth: .infinity)
            .padding(.vertical, CU.S.sm)
            .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(CU.C.surface2.opacity(0.6)))
            .offset(x: shake && !reduceMotion ? -8 : 0)
            .overlay {
                if shake && reduceMotion {
                    RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                        .strokeBorder(CU.C.warning, lineWidth: 2)
                }
            }

            // Tray
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(tile.tiles) { t in
                    let used = placed.contains(t.id)
                    Button {
                        guard !used, !revealed, placed.count < tile.slotCount else { return }
                        Haptics.soft()
                        placed.append(t.id)
                    } label: {
                        Text(t.text)
                            .font(.nativeText(20, .semibold))
                            .foregroundStyle(used ? CU.C.textFaint.opacity(0.4) : CU.C.text)
                            .frame(minWidth: 46, minHeight: 48)
                            .padding(.horizontal, 12)
                            .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                                .fill(used ? CU.C.surface2 : CU.C.surface1))
                            .overlay(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                                .strokeBorder(used ? .clear : CU.C.hairline, lineWidth: 1))
                    }
                    .cuPressable()
                    .disabled(used || revealed)
                    .accessibilityLabel("\(t.text), tile")
                }
            }
            .environment(\.layoutDirection, direction)

            if revealed {
                HStack(spacing: CU.S.xs) {
                    Text("It reads")
                        .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                    Text(tile.answer)
                        .font(.nativeText(17, .semibold))
                        .foregroundStyle(CU.C.text)
                        .environment(\.layoutDirection, direction)
                    Spacer(minLength: 0)
                }
            }
        }
        .onChange(of: wasWrong) { _, isWrong in
            guard isWrong else { return }
            withAnimation(.default.speed(4).repeatCount(3, autoreverses: true)) { shake = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { shake = false }
        }
    }
}

// MARK: - Type it
//
// Latin courses type the word itself, everything else types the romanisation. Nobody is asked to
// find a Devanagari keyboard.

struct TypedRecallView: View {
    let typed: TypedExercise
    let palette: CountryPalette
    @Binding var text: String
    let revealed: Bool
    let wasCorrect: Bool
    let hintUsed: Bool
    let onHint: () -> Void
    let onSubmit: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            Text(typed.instruction.uppercased())
                .font(.cuMicro)
                .foregroundStyle(CU.C.textFaint)

            Text(typed.gloss)
                .font(.cuDisplay(26))
                .foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)

            TextField("Type it", text: $text)
                .font(.nativeText(22, .semibold))
                .foregroundStyle(CU.C.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .focused($focused)
                .disabled(revealed)
                .onSubmit(onSubmit)
                .padding(.horizontal, CU.S.md)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(CU.C.surface1))
                .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                    .strokeBorder(revealed ? (wasCorrect ? CU.C.success : CU.C.warning) : palette.primary.opacity(0.4),
                                  lineWidth: 1.6))

            HStack(spacing: CU.S.xs) {
                if !revealed {
                    Button {
                        Haptics.tap()
                        onHint()
                    } label: {
                        Chip(text: hintUsed ? "STARTS \(typed.hint.uppercased())" : "SHOW ME THE FIRST LETTER",
                             symbol: "lightbulb",
                             tint: CU.C.warning, background: CU.C.warningTint)
                    }
                    .buttonStyle(.plain)
                    .disabled(hintUsed)
                    .accessibilityLabel(hintUsed ? "It starts with \(typed.hint)" : "Show the first letter")
                }
                Spacer(minLength: 0)
            }

            if revealed {
                HStack(spacing: CU.S.xs) {
                    Text("Answer")
                        .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                    Text(typed.answer)
                        .font(.nativeText(18, .semibold))
                        .foregroundStyle(CU.C.text)
                    if !typed.native.isEmpty && typed.native != typed.answer {
                        Text(typed.native)
                            .font(.nativeText(18, .semibold))
                            .foregroundStyle(CU.C.textSoft)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .onAppear { focused = true }
    }
}

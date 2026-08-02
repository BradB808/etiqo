import SwiftUI

// MARK: - Flags

/// A bundled vector flag. The asset is a PDF with vector data preserved, so it stays
/// crisp at any size — from a 22pt list glyph to a full-bleed header.
struct FlagView: View {
    let id: String
    var width: CGFloat = 44
    var corner: CGFloat? = nil
    var showsEdge: Bool = true
    var shadow: Bool = false

    private var height: CGFloat { width * 0.75 }
    private var radius: CGFloat { corner ?? max(4, width * 0.14) }

    var body: some View {
        Image("Flags/\(id)")
            .resizable()
            .aspectRatio(4.0 / 3.0, contentMode: .fill)
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                if showsEdge {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.7)
                }
            }
            .shadow(color: shadow ? .black.opacity(0.28) : .clear, radius: shadow ? 10 : 0, y: shadow ? 5 : 0)
            .accessibilityHidden(true)
    }
}

/// Circular crop used for passport stamps and avatars.
struct FlagCircle: View {
    let id: String
    var size: CGFloat = 56
    var ringColor: Color = .white.opacity(0.55)
    var ringWidth: CGFloat = 2

    var body: some View {
        Image("Flags/\(id)")
            .resizable()
            .aspectRatio(4.0 / 3.0, contentMode: .fill)
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(ringColor, lineWidth: ringWidth))
            .accessibilityHidden(true)
    }
}

// MARK: - Progress

struct ProgressRing: View {
    var progress: Double
    var size: CGFloat = 44
    var lineWidth: CGFloat = 5
    var tint: Color = CU.C.brand
    var track: Color = CU.C.surface2

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.0001, min(1, progress)))
                .stroke(
                    AngularGradient(colors: [tint.opacity(0.65), tint], center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(CU.A.smooth, value: progress)
        }
        .frame(width: size, height: size)
    }
}

struct XPBar: View {
    var progress: Double
    var height: CGFloat = 10
    var tint: LinearGradient = LinearGradient(colors: [CU.C.brand, CU.C.amber], startPoint: .leading, endPoint: .trailing)

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CU.C.surface2)
                if progress > 0.001 {
                    Capsule()
                        .fill(tint)
                        .frame(width: max(height, geo.size.width * min(1, progress)))
                        .animation(CU.A.smooth, value: progress)
                }
            }
        }
        .frame(height: height)
    }
}

/// Thin segmented bar used at the top of the lesson and quiz players.
struct StepBar: View {
    let total: Int
    let current: Int
    var tint: Color = .white

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(total, 1), id: \.self) { i in
                Capsule()
                    .fill(i <= current ? tint : tint.opacity(0.22))
                    .frame(height: 4)
            }
        }
        .animation(CU.A.smooth, value: current)
        .accessibilityLabel("Step \(current + 1) of \(total)")
    }
}

// MARK: - Small chrome

struct Chip: View {
    let text: String
    var symbol: String? = nil
    var tint: Color = CU.C.textSoft
    var background: Color = CU.C.surface2
    var prominent: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10.5, weight: .bold)) }
            Text(text).font(.cuMicro)
        }
        .foregroundStyle(prominent ? .white : tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(prominent ? tint : background))
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct SeverityChip: View {
    let severity: Severity
    var body: some View {
        // Always icon + word + colour — never colour alone.
        Chip(text: severity.label.uppercased(), symbol: severity.displaySymbol,
             tint: CU.C.severity(severity), background: CU.C.severityTint(severity))
    }
}

struct StateChip: View {
    let state: CountryState
    /// Some modules are open but not all of them yet. `CountryState` has no rung between
    /// unvisited and briefed, so without this the chip reads NOT STARTED sitting directly
    /// beside a mastery ring showing 12%.
    var started: Bool = false

    private var inProgress: Bool { state == .unvisited && started }
    private var text: String { inProgress ? "In progress" : state.label }
    private var symbol: String { inProgress ? "book.pages" : state.symbol }
    private var tint: Color { inProgress ? CU.C.brand : state.tint }

    var body: some View {
        Chip(text: text.uppercased(), symbol: symbol,
             tint: tint, background: tint.opacity(0.14))
    }
}

/// Eight arcs, one per module — the country's memory at a glance.
struct MasteryRing: View {
    /// 0…1 per module, in ModuleCategory.allCases order.
    let segments: [Double]
    var size: CGFloat = 64
    var lineWidth: CGFloat = 6
    var tint: Color = CU.C.jade

    private let gap: Double = 0.018

    var body: some View {
        ZStack {
            ForEach(Array(segments.enumerated()), id: \.offset) { i, value in
                let span = 1.0 / Double(max(1, segments.count))
                let start = Double(i) * span
                Circle()
                    .trim(from: start + gap, to: start + span - gap)
                    .stroke(CU.C.surface2, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                Circle()
                    .trim(from: start + gap, to: start + gap + max(0, (span - gap * 2) * value))
                    .stroke(value < 0.4 && value > 0 ? CU.C.warning : tint,
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .cuAnimation(CU.A.smooth, value: value)
            }
        }
        .rotationEffect(.degrees(-90))
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The collectible itself. Deliberately looks like something you'd be pleased to own.
struct PassportStamp: View {
    let country: Country
    var state: CountryState = .stamped
    var size: CGFloat = 96

    private var isSealed: Bool { state == .sealed }

    var body: some View {
        let ring = isSealed ? CU.C.gold : CU.C.jade
        return ZStack {
            Circle()
                .fill(country.palette.primary.opacity(0.10))
            Circle()
                .strokeBorder(ring.opacity(0.75), style: StrokeStyle(lineWidth: 2.5, dash: [5, 4]))
            Circle()
                .strokeBorder(ring.opacity(0.35), lineWidth: 1)
                .padding(7)

            VStack(spacing: 3) {
                FlagView(id: country.id, width: size * 0.42, corner: size * 0.06)
                Text(country.name.uppercased())
                    .font(.system(size: max(6.5, size * 0.088), weight: .heavy, design: .rounded))
                    .foregroundStyle(CU.C.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 6)
                if isSealed {
                    Image(systemName: "seal.fill")
                        .font(.system(size: size * 0.10, weight: .bold))
                        .foregroundStyle(CU.C.gold)
                }
            }
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(isSealed ? -5 : -2.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(country.name), \(state.label)")
    }
}

/// Locked slot in the passport grid.
struct EmptyStampSlot: View {
    var size: CGFloat = 96
    var body: some View {
        Circle()
            .strokeBorder(CU.C.hairlineStrong, style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: "questionmark")
                    .font(.system(size: size * 0.24, weight: .bold))
                    .foregroundStyle(CU.C.textFaint.opacity(0.5))
            )
    }
}

/// The weekly ring — 7 segments, one per day. Coral is reserved for exactly this.
struct WeeklyRing: View {
    let activeDays: Int
    let target: Int
    var size: CGFloat = 52

    var body: some View {
        ZStack {
            ForEach(0..<7, id: \.self) { i in
                let span = 1.0 / 7.0
                Circle()
                    .trim(from: Double(i) * span + 0.006, to: Double(i + 1) * span - 0.006)
                    .stroke(i < activeDays ? CU.C.coral : CU.C.surface2,
                            style: StrokeStyle(lineWidth: 5, lineCap: .round))
            }
        }
        .rotationEffect(.degrees(-90))
        .frame(width: size, height: size)
        .overlay(
            Text("\(activeDays)/\(target)")
                .font(.cuStat(12))
                .foregroundStyle(CU.C.text)
        )
        .accessibilityLabel("\(activeDays) of \(target) active days this week")
    }
}

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.cuHeading).foregroundStyle(CU.C.text)
                if let subtitle {
                    Text(subtitle).font(.cuCaption).foregroundStyle(CU.C.textFaint)
                }
            }
            Spacer(minLength: CU.S.sm)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.cuLabel)
                    .foregroundStyle(CU.C.brand)
            }
        }
    }
}

struct StatTile: View {
    let value: String
    let label: String
    let symbol: String
    var tint: Color = CU.C.brand
    /// One short line saying what the number actually means. A bare figure like
    /// "Total miles" tells a new user nothing.
    var hint: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(tint.opacity(0.14)))
            Text(value).font(.cuStat(23)).foregroundStyle(CU.C.text).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.cuLabel).foregroundStyle(CU.C.text).lineLimit(2)
            if let hint {
                Text(hint)
                    .font(.cuCaption)
                    .foregroundStyle(CU.C.textFaint)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .padding(CU.S.md)
        .cuCard(radius: CU.R.md)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(hint == nil ? "\(label): \(value)" : "\(label): \(value). \(hint!)")
    }
}

/// The compact streak + XP header used across the app.
struct StreakPill: View {
    let days: Int
    var frozen: Int = 0

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: days > 0 ? "flame.fill" : "flame")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(days > 0 ? CU.C.coral : CU.C.textFaint)
            Text("\(days)").font(.cuStat(15)).foregroundStyle(CU.C.text)
            if frozen > 0 {
                Image(systemName: "snowflake")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(CU.C.sky)
            }
        }
        .padding(.horizontal, 11).padding(.vertical, 7)
        .background(Capsule().fill(CU.C.surface1))
        .overlay(Capsule().strokeBorder(CU.C.hairline, lineWidth: 1))
        .accessibilityLabel("\(days) day streak")
    }
}

// MARK: - Buttons

struct PrimaryButton: View {
    let title: String
    var symbol: String? = nil
    var tint: Color = CU.C.brand
    var foreground: Color = .white
    var fullWidth: Bool = true
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).font(.system(size: 16, weight: .bold)) }
                Text(title).font(.cuSubhead)
            }
            // The disabled fill is a pale warm grey, so the caller's foreground goes with it:
            // "Check" in white on surface4 measured 1.49:1, and that is the one word the user
            // needs in order to know what the button is for.
            .foregroundStyle(enabled ? foreground : CU.C.textFaint)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.horizontal, fullWidth ? 0 : 22)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: CU.R.md, style: .continuous)
                    .fill(enabled ? tint : CU.C.surface4)
            )
            .shadow(color: enabled ? tint.opacity(0.35) : .clear, radius: 14, y: 6)
        }
        .disabled(!enabled)
        .cuPressable()
    }
}

struct SecondaryButton: View {
    let title: String
    var symbol: String? = nil
    var tint: Color = CU.C.brand
    var fullWidth: Bool = true
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).font(.system(size: 15, weight: .bold)) }
                Text(title).font(.cuSubhead)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.horizontal, fullWidth ? 0 : 20)
            .padding(.vertical, 15)
            .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(tint.opacity(0.12)))
        }
        .cuPressable()
    }
}

/// Circular icon button used in headers and player chrome.
struct IconButton: View {
    let symbol: String
    var size: CGFloat = 36
    var tint: Color = CU.C.text
    var background: Color = CU.C.surface1
    var accessibilityTitle: String = ""
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(Circle().fill(background))
                .overlay(Circle().strokeBorder(CU.C.hairline, lineWidth: 1))
        }
        .cuPressable()
        .accessibilityLabel(accessibilityTitle.isEmpty ? symbol : accessibilityTitle)
    }
}

// MARK: - Empty / loading

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: CU.S.sm) {
            Image(systemName: symbol)
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(CU.C.textFaint)
                .padding(.bottom, 2)
            Text(title).font(.cuHeading).foregroundStyle(CU.C.text)
            Text(message)
                .font(.cuCallout)
                .foregroundStyle(CU.C.textSoft)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)
            if let actionTitle, let action {
                SecondaryButton(title: actionTitle, fullWidth: false, action: action)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CU.S.xxl)
    }
}

// MARK: - Culture profile bars

struct ProfileBar: View {
    let name: String
    let value: Int
    let low: String
    let high: String
    var tint: Color = CU.C.brand
    /// Optional comparison value drawn as a marker (the user's home country).
    var compare: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name).font(.cuLabel).foregroundStyle(CU.C.text)
                Spacer()
                Text("\(value)/5").font(.cuCaption).foregroundStyle(CU.C.textFaint)
            }
            GeometryReader { geo in
                let step = geo.size.width / 5
                ZStack(alignment: .leading) {
                    Capsule().fill(CU.C.surface2).frame(height: 8)
                    Capsule()
                        .fill(LinearGradient(colors: [tint.opacity(0.65), tint], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, step * CGFloat(value)), height: 8)
                    if let compare {
                        Capsule()
                            .fill(CU.C.text)
                            .frame(width: 3, height: 16)
                            .offset(x: max(0, min(geo.size.width - 3, step * CGFloat(compare) - 1.5)))
                    }
                }
                .frame(height: 16)
            }
            .frame(height: 16)
            HStack {
                Text(low).font(.cuMicro).foregroundStyle(CU.C.textFaint)
                Spacer()
                Text(high).font(.cuMicro).foregroundStyle(CU.C.textFaint)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(value) out of 5, where 1 is \(low) and 5 is \(high)")
    }
}

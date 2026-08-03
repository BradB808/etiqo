import SwiftUI

// MARK: - The four primitives
//
// Etiqo is stamps, ink, paper and travel, so the game moves like those things rather than like a
// cartoon. There are exactly four primitives and every animation in the Learn feature is built
// from one of them. Naming them here is the point: it stops the next screen inventing a fifth.
//
//   Ink     colour floods outward from a point, never a uniform fade
//   Press   lift, small rotation, firm downward settle
//   Draw    a line reveals along its own length
//   Settle  a short travel into final place with no overshoot
//
// Reduce Motion is answered inside each primitive, not at the call site. That is the same
// contract `cuAnimation(_:value:)` already keeps, and it is why no view in this feature reads
// `accessibilityReduceMotion` in order to decide whether to animate at all.

// MARK: - Ink

/// Colour running outward from the point the finger landed on, clipped to the row it belongs to.
/// Reduce Motion keeps the colour and drops the travel: the fill crossfades in place.
struct InkFlood: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isActive: Bool
    var origin: UnitPoint = .center
    var color: Color
    /// What the ink lands on. It has to be drawn by this modifier rather than by a `.background`
    /// at the call site, because a later background sits behind an earlier one and the row's own
    /// fill would then cover the ink completely.
    var base: Color = .clear
    var cornerRadius: CGFloat = CU.R.md

    /// Not zero: a zero scale on a circle occasionally renders as a one pixel dot on the first
    /// frame, which reads as a speck of dirt on the row.
    @State private var spread: CGFloat = 0.001

    func body(content: Content) -> some View {
        content.background {
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(base)
                flood
            }
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var flood: some View {
        if reduceMotion {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(color)
                .opacity(isActive ? 1 : 0)
                .animation(.easeInOut(duration: 0.15), value: isActive)
        } else {
            GeometryReader { geo in
                let point = CGPoint(x: geo.size.width * origin.x, y: geo.size.height * origin.y)
                let radius = Self.reach(from: point, in: geo.size)
                Circle()
                    .fill(color)
                    .frame(width: radius * 2, height: radius * 2)
                    .scaleEffect(spread)
                    .position(point)
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .onChange(of: isActive) { _, active in
                withAnimation(active ? CU.A.ink : nil) { spread = active ? 1 : 0.001 }
            }
            .onAppear { if isActive { spread = 1 } }
        }
    }

    /// The farthest corner, so ink poured near an edge still covers the whole row.
    private static func reach(from p: CGPoint, in size: CGSize) -> CGFloat {
        max(hypot(p.x, p.y), hypot(size.width - p.x, p.y),
            hypot(p.x, size.height - p.y), hypot(size.width - p.x, size.height - p.y))
    }
}

/// Records where a tap landed, in unit coordinates, so ink has somewhere to start from.
/// A spatial tap rather than a zero distance drag: a drag gesture on a row inside a scroll view
/// competes with the scroll and the list stops moving under the finger.
struct TouchPointReader: ViewModifier {
    @Binding var point: UnitPoint
    @State private var size: CGSize = .zero

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .simultaneousGesture(SpatialTapGesture().onEnded { value in
                guard size.width > 1, size.height > 1 else { return }
                point = UnitPoint(x: min(max(0, value.location.x / size.width), 1),
                                  y: min(max(0, value.location.y / size.height), 1))
            })
    }
}

// MARK: - Press

/// Lift, tilt, then a firm settle. The country stamp's own gesture at a smaller scale, because a
/// stop is not a country. Reduce Motion drops the lift, the tilt and the scale entirely.
struct StampPress: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isActive: Bool
    var angle: Double = -3
    var from: CGFloat = 0.86
    var lift: CGFloat = 6

    @State private var scale: CGFloat = 1
    @State private var rotation: Double = 0
    @State private var offset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .rotationEffect(.degrees(rotation))
            .offset(y: offset)
            .onChange(of: isActive) { _, active in play(active) }
            .onAppear { if isActive { play(true) } }
    }

    private func play(_ active: Bool) {
        guard active, !reduceMotion else {
            scale = 1; rotation = 0; offset = 0
            return
        }
        scale = from
        rotation = angle
        offset = -lift
        withAnimation(.spring(response: 0.26, dampingFraction: 0.66)) {
            scale = 1; rotation = 0; offset = 0
        }
    }
}

// MARK: - Draw

/// A pen stroke that reveals along its own length. Used for the correction mark under the right
/// answer, which is what a person does in a margin rather than a border appearing all at once.
struct MarginRule: Shape {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let y = rect.midY
        p.move(to: CGPoint(x: rect.minX, y: y + 1.5))
        p.addCurve(to: CGPoint(x: rect.maxX, y: y),
                   control1: CGPoint(x: rect.width * 0.32, y: y - 2.6),
                   control2: CGPoint(x: rect.width * 0.68, y: y + 2.6))
        return p.trimmedPath(from: 0, to: max(0.0001, min(1, progress)))
    }
}

/// The correction mark itself. It appears at full length under Reduce Motion, which keeps the
/// meaning and drops the travel.
struct CorrectionMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isActive: Bool
    var tint: Color = CU.C.warning

    @State private var drawn: CGFloat = 0

    var body: some View {
        MarginRule(progress: drawn)
            .stroke(tint, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            .frame(height: 7)
            .opacity(reduceMotion ? (isActive ? 1 : 0) : 1)
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : nil, value: isActive)
            .onAppear { start() }
            .onChange(of: isActive) { _, _ in start() }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func start() {
        guard isActive else { drawn = 0; return }
        if reduceMotion {
            drawn = 1
        } else {
            drawn = 0
            withAnimation(.easeOut(duration: 0.26)) { drawn = 1 }
        }
    }
}

// MARK: - Sheen

/// One gold pass across a fill. Spent once, at five right in a row, and it never loops.
struct SheenSweep: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isActive: Bool
    var tint: Color = CU.C.gold

    @State private var travel: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay { sheen.allowsHitTesting(false) }
            .onChange(of: isActive) { _, active in
                guard active, !reduceMotion else { return }
                travel = -1
                withAnimation(.easeInOut(duration: 0.6)) { travel = 1 }
            }
    }

    @ViewBuilder
    private var sheen: some View {
        if reduceMotion {
            // A tint step rather than a pass. Same event, no travel.
            Capsule().fill(tint.opacity(isActive ? 0.35 : 0))
                .animation(.easeInOut(duration: 0.15), value: isActive)
        } else {
            GeometryReader { geo in
                LinearGradient(colors: [.clear, tint.opacity(0.85), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: max(40, geo.size.width * 0.35))
                    .offset(x: travel * geo.size.width * 0.9 + geo.size.width * 0.5 - geo.size.width * 0.175)
                    .opacity(isActive && travel < 1 ? 1 : 0)
            }
            .clipped()
        }
    }
}

// MARK: - Between exercises

/// The page turn. The card leaves left, the next enters from the right, both by 24pt. No curl,
/// no 3D: this is paper being turned over, not a book being animated at you.
struct PageShift: ViewModifier {
    let dx: CGFloat
    let faded: Bool

    func body(content: Content) -> some View {
        content.offset(x: dx).opacity(faded ? 0 : 1)
    }
}

extension AnyTransition {
    static func cuPage(reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .modifier(active: PageShift(dx: 24, faded: true),
                                 identity: PageShift(dx: 0, faded: false)),
            removal: .modifier(active: PageShift(dx: -24, faded: true),
                               identity: PageShift(dx: 0, faded: false))
        )
    }
}

// MARK: - Call sites

extension View {
    /// Ink. Colour running out from where the finger landed.
    func cuInk(_ isActive: Bool,
               origin: UnitPoint = .center,
               color: Color,
               base: Color = .clear,
               cornerRadius: CGFloat = CU.R.md) -> some View {
        modifier(InkFlood(isActive: isActive, origin: origin, color: color,
                          base: base, cornerRadius: cornerRadius))
    }

    /// Press. The stamp's own gesture.
    func cuPress(_ isActive: Bool, angle: Double = -3, from: CGFloat = 0.86, lift: CGFloat = 6) -> some View {
        modifier(StampPress(isActive: isActive, angle: angle, from: from, lift: lift))
    }

    /// One gold pass, never looping.
    func cuSheen(_ isActive: Bool, tint: Color = CU.C.gold) -> some View {
        modifier(SheenSweep(isActive: isActive, tint: tint))
    }

    func cuTouchPoint(_ point: Binding<UnitPoint>) -> some View {
        modifier(TouchPointReader(point: point))
    }
}

// MARK: - The streak stamp

/// Pressed into the corner of the step bar at three right in a row, once. Nothing at four, and
/// nothing again until five, where the step bar takes a single gold pass instead. The moments are
/// rare so that they mean something.
struct StreakStamp: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(.cuMicro)
            .foregroundStyle(CU.C.coral)
            .frame(width: 26, height: 26)
            .background(Circle().fill(CU.C.coralTint))
            .overlay(
                Circle().strokeBorder(CU.C.coral.opacity(0.75),
                                      style: StrokeStyle(lineWidth: 1.4, dash: [3.5, 2.5]))
            )
            .rotationEffect(.degrees(-4))
            .accessibilityLabel("\(count) right in a row")
    }
}

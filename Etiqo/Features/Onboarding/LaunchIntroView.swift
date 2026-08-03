import SwiftUI

/// The first thing anyone sees. Plays once, on first launch, then hands over to onboarding.
/// A globe draws itself, flags fly out into orbit, and the wordmark resolves.
/// Tapping anywhere skips it, and Reduce Motion collapses it to a still frame.
struct LaunchIntroView: View {
    var onFinish: () -> Void

    @Environment(ContentStore.self) private var content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Staged so each element can be timed independently rather than fighting one animation.
    @State private var glow = false
    @State private var globeDraw: CGFloat = 0
    @State private var globeIn = false
    @State private var flagsOut = false
    @State private var wordmark = false
    @State private var tagline = false
    @State private var sweep: CGFloat = -1
    @State private var finished = false
    /// Ignore taps until the intro has actually drawn something worth looking at.
    @State private var skippable = false

    private let ringRadius: CGFloat = 138

    /// Eight recognisable flags, falling back to whatever is bundled.
    private var flagIds: [String] {
        let wanted = ["jp", "br", "fr", "in", "ma", "it", "mx", "za"]
        let have = wanted.filter { content.byId[$0] != nil }
        if have.count == 8 { return have }
        return Array(content.countries.shuffled().prefix(8).map(\.id))
    }

    var body: some View {
        ZStack {
            background

            ZStack {
                orbGlow
                orbitingFlags
                globe
            }
            .frame(height: 320)
            .offset(y: -40)

            VStack(spacing: 10) {
                Spacer()
                wordmarkView
                Text("Travel like you belong there")
                    .font(.cuSubhead)
                    .foregroundStyle(.white.opacity(0.72))
                    .opacity(tagline ? 1 : 0)
                    .offset(y: tagline ? 0 : 8)
                Spacer().frame(height: 96)
            }
        }
        .contentShape(Rectangle())
        // Skippable, but not for the first moment. You arrive here straight off a tap: the
        // TestFlight Open button, the Home Screen icon, the notification. A finger still on the
        // glass when the first frame lands would dismiss the intro before it drew anything.
        .onTapGesture { if skippable { finish() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Etiqo. Travel like you belong there.")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double tap to continue")
        .task { await run() }
    }

    // MARK: Sequence

    private func run() async {
        if reduceMotion {
            glow = true; globeDraw = 1; globeIn = true
            flagsOut = true; wordmark = true; tagline = true; sweep = 1
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            finish()
            return
        }

        withAnimation(.easeOut(duration: 0.7)) { glow = true }
        Task { try? await Task.sleep(nanoseconds: 600_000_000); skippable = true }

        try? await Task.sleep(nanoseconds: 180_000_000)
        withAnimation(.spring(response: 0.7, dampingFraction: 0.62)) { globeIn = true }
        withAnimation(.easeInOut(duration: 1.0)) { globeDraw = 1 }

        try? await Task.sleep(nanoseconds: 520_000_000)
        withAnimation(.spring(response: 0.85, dampingFraction: 0.66)) { flagsOut = true }

        try? await Task.sleep(nanoseconds: 700_000_000)
        withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) { wordmark = true }
        withAnimation(.easeInOut(duration: 1.1).delay(0.15)) { sweep = 1 }

        try? await Task.sleep(nanoseconds: 260_000_000)
        withAnimation(.easeOut(duration: 0.5)) { tagline = true }

        try? await Task.sleep(nanoseconds: 1_250_000_000)
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        Haptics.soft()
        onFinish()
    }

    // MARK: Pieces

    private var background: some View {
        ZStack {
            Color(hex: "#140803").ignoresSafeArea()
            RadialGradient(
                colors: [CU.C.brandMid.opacity(glow ? 0.42 : 0), .clear],
                center: .init(x: 0.5, y: 0.38), startRadius: 10, endRadius: 420
            )
            .ignoresSafeArea()
            LinearGradient(
                colors: [.clear, Color(hex: "#3A1508").opacity(glow ? 0.55 : 0)],
                startPoint: .center, endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private var orbGlow: some View {
        Circle()
            .fill(RadialGradient(colors: [CU.C.brand.opacity(0.5), .clear],
                                 center: .center, startRadius: 2, endRadius: 150))
            .frame(width: 300, height: 300)
            .scaleEffect(glow ? 1 : 0.7)
            .opacity(glow ? 1 : 0)
    }

    /// Drawn rather than an SF Symbol so the meridians can stroke on.
    private var globe: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(colors: [Color(hex: "#FFF7F0"), Color(hex: "#FBDCC4")],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: 116, height: 116)
                .shadow(color: CU.C.brand.opacity(0.55), radius: 26, y: 6)

            GlobeLines()
                .trim(from: 0, to: globeDraw)
                .stroke(CU.C.brand, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                .frame(width: 116, height: 116)
                .clipShape(Circle())
        }
        .scaleEffect(globeIn ? 1 : 0.2)
        .opacity(globeIn ? 1 : 0)
    }

    private var orbitingFlags: some View {
        ForEach(Array(flagIds.enumerated()), id: \.element) { i, id in
            let angle = Angle.degrees(Double(i) / Double(max(1, flagIds.count)) * 360 - 90)
            FlagView(id: id, width: 46, corner: 8, shadow: true)
                .rotationEffect(.degrees(flagsOut ? Double(i) * 4 - 14 : 0))
                .offset(
                    x: flagsOut ? cos(angle.radians) * ringRadius : 0,
                    y: flagsOut ? sin(angle.radians) * ringRadius : 0
                )
                .scaleEffect(flagsOut ? 1 : 0.3)
                .opacity(flagsOut ? 1 : 0)
                .animation(
                    .spring(response: 0.8, dampingFraction: 0.66).delay(Double(i) * 0.055),
                    value: flagsOut
                )
        }
    }

    private var wordmarkView: some View {
        Text("Etiqo")
            .font(.system(size: 52, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .overlay {
                // A single light sweep across the letters as they land.
                LinearGradient(
                    colors: [.clear, CU.C.brand.opacity(0.95), Color(hex: "#FFD3A8"), .clear],
                    startPoint: .leading, endPoint: .trailing
                )
                .frame(width: 150)
                .offset(x: sweep * 220)
                .blendMode(.plusLighter)
                .mask(
                    Text("Etiqo")
                        .font(.system(size: 52, weight: .heavy, design: .rounded))
                )
            }
            .scaleEffect(wordmark ? 1 : 0.86)
            .opacity(wordmark ? 1 : 0)
    }
}

/// Meridian and latitude lines, as one continuous trimmable path.
private struct GlobeLines: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        let cx = rect.midX

        // vertical meridian ellipse
        p.addEllipse(in: CGRect(x: cx - w * 0.21, y: rect.minY, width: w * 0.42, height: h))
        // centre meridian
        p.move(to: CGPoint(x: cx, y: rect.minY))
        p.addLine(to: CGPoint(x: cx, y: rect.maxY))
        // latitudes
        for f in [0.30, 0.70] {
            p.move(to: CGPoint(x: rect.minX, y: rect.minY + h * f))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + h * f))
        }
        return p
    }
}

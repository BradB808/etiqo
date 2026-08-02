import SwiftUI

// MARK: - Passport inks
//
// A passport is a physical object, so it doesn't get a dark mode in the usual sense. The cover
// is always dark and the pages are always paper. Dark mode only takes the glare off the paper,
// because a 340pt sheet of white on a near-black canvas at night is genuinely unpleasant.

enum PassportInk {
    static let foil       = Color(hex: "#E9C766")
    static let foilBright = Color(hex: "#F7E3B0")
    static let jade       = Color(hex: "#35D6BE")

    /// Cover lettering. Always light, because the cover is always dark.
    static let coverText  = Color(hex: "#F8F5F2")

    /// Page substrate and its printing.
    static let paper      = Color.adaptive(light: "#F8F3E9", dark: "#D9D2C4")
    static let paperEdge  = Color.adaptive(light: "#E5DBC7", dark: "#B4AA98")
    static let ink        = Color(hex: "#241C15")
    static let inkSoft    = Color(hex: "#6A5C4C")
    static let inkFaint   = Color(hex: "#9C8F7C")
    static let rule       = Color(hex: "#241C15").opacity(0.12)
}

// MARK: - Controls handed back to the caller

struct PageTurnControls {
    let index: Int
    let count: Int
    let canGoBack: Bool
    let canGoForward: Bool
    let back: () -> Void
    let forward: () -> Void
    let jump: (Int) -> Void
}

// MARK: - Page turner
//
// A book, not a carousel. The leaf rotates about the spine with real perspective, darkens as it
// turns away from the light, and casts a moving shadow on the page beneath.
//
// Rotation runs 0 → -180 for a forward turn. Past -90 the leaf is edge-on, so we swap in the
// blank reverse, mirrored: a real leaf has two sides and only one of them is printed.
//
// Sizing is passed in rather than measured here, so the drag can be normalised against the page
// width without a GeometryReader wrapping the gesture.

struct PageTurner<Page: View, Controls: View>: View {
    let pageCount: Int
    let size: CGSize
    let page: (Int) -> Page
    let controls: (PageTurnControls) -> Controls

    init(pageCount: Int,
         size: CGSize,
         @ViewBuilder page: @escaping (Int) -> Page,
         @ViewBuilder controls: @escaping (PageTurnControls) -> Controls) {
        self.pageCount = pageCount
        self.size = size
        self.page = page
        self.controls = controls
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var index = 0
    /// -1 is a completed forward turn, +1 a completed backward turn, 0 is at rest.
    @State private var turn: CGFloat = 0
    @State private var isTurning = false

    private var canGoForward: Bool { index < pageCount - 1 }
    private var canGoBack: Bool { index > 0 }

    /// The leaf in flight. Turning forward lifts the current page; turning back brings the
    /// previous one down on top of it.
    private var movingIndex: Int? {
        if turn < 0 { return canGoForward ? index : nil }
        if turn > 0 { return canGoBack ? index - 1 : nil }
        return nil
    }

    /// Whatever sits still underneath the leaf in flight.
    private var baseIndex: Int {
        (turn < 0 && canGoForward) ? min(index + 1, pageCount - 1) : index
    }

    private var angle: Double {
        guard movingIndex != nil else { return 0 }
        let p = Double(min(1, abs(turn)))
        return turn < 0 ? -180 * p : -180 * (1 - p)
    }

    /// How far through the turn we are, 0…1, peaking when the leaf is edge-on.
    private var lift: Double {
        guard movingIndex != nil else { return 0 }
        return 1 - abs(abs(angle) - 90) / 90
    }

    var body: some View {
        VStack(spacing: CU.S.md) {
            book
            controls(PageTurnControls(
                index: index,
                count: pageCount,
                canGoBack: canGoBack,
                canGoForward: canGoForward,
                back: { advance(forward: false) },
                forward: { advance(forward: true) },
                jump: { jump(to: $0) }
            ))
        }
        .onChange(of: pageCount) { _, new in
            // Earning a stamp can insert pages. Never leave the reader past the end.
            if index >= new { index = max(0, new - 1) }
        }
    }

    private var book: some View {
        ZStack {
            page(baseIndex)
                .overlay(alignment: .leading) { spineShadow }
                // At the ends there is nothing to turn, so the whole book gives a little.
                .offset(x: movingIndex == nil ? turn * 24 : 0)

            if let m = movingIndex {
                leaf(m)
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        // High priority, not plain: pages contain NavigationLinks, and a link that has taken the
        // drag will swallow the turn and navigate instead. A 14pt threshold still lets taps
        // through to the link underneath.
        .highPriorityGesture(
            DragGesture(minimumDistance: 14)
                .onChanged { value in
                    guard !isTurning, !reduceMotion else { return }
                    var p = value.translation.width / size.width
                    if p < 0 && !canGoForward { p *= 0.16 }
                    if p > 0 && !canGoBack { p *= 0.16 }
                    turn = max(-1, min(1, p))
                }
                .onEnded { value in
                    guard !isTurning else { return }
                    let projected = (value.translation.width + value.velocity.width * 0.15) / size.width
                    if projected < -0.3 && canGoForward {
                        advance(forward: true)
                    } else if projected > 0.3 && canGoBack {
                        advance(forward: false)
                    } else {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { turn = 0 }
                    }
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Next page") { advance(forward: true) }
        .accessibilityAction(named: "Previous page") { advance(forward: false) }
    }

    // MARK: Leaf

    private func leaf(_ i: Int) -> some View {
        let flipped = angle < -90
        return ZStack {
            page(i).opacity(flipped ? 0 : 1)
            PassportPageBack().opacity(flipped ? 1 : 0).scaleEffect(x: -1, y: 1)
        }
        .frame(width: size.width, height: size.height)
        .overlay {
            // The leaf turns away from the light, so the free edge falls into shadow first.
            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.5)],
                           startPoint: .leading, endPoint: .trailing)
                .opacity(min(1, abs(angle) / 150) * 0.75)
                .allowsHitTesting(false)
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0),
                          anchor: .leading, perspective: 0.5)
    }

    /// Cast by the lifted leaf onto the page below. Widest when the leaf is edge-on.
    private var spineShadow: some View {
        LinearGradient(colors: [.black.opacity(0.34), .clear], startPoint: .leading, endPoint: .trailing)
            .frame(width: size.width * 0.55)
            .opacity(lift * 0.9)
            .allowsHitTesting(false)
    }

    // MARK: Turning

    private func advance(forward: Bool) {
        guard !isTurning, forward ? canGoForward : canGoBack else {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { turn = 0 }
            return
        }
        Haptics.tap()

        guard !reduceMotion else {
            withAnimation(.easeInOut(duration: 0.24)) {
                index += forward ? 1 : -1
                turn = 0
            }
            return
        }

        isTurning = true
        withAnimation(.easeInOut(duration: 0.44), completionCriteria: .logicallyComplete) {
            turn = forward ? -1 : 1
        } completion: {
            // Land the new page without animating: the leaf has already arrived, and animating
            // the index swap would replay the whole turn backwards.
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                index += forward ? 1 : -1
                turn = 0
            }
            isTurning = false
        }
    }

    /// Used by the contents menu. Adjacent jumps get the real turn; distant ones would mean
    /// animating twenty leaves, so they cut.
    private func jump(to target: Int) {
        let clamped = max(0, min(pageCount - 1, target))
        guard clamped != index, !isTurning else { return }
        if abs(clamped - index) == 1 {
            advance(forward: clamped > index)
        } else {
            Haptics.select()
            withAnimation(.easeInOut(duration: 0.22)) {
                index = clamped
                turn = 0
            }
        }
    }
}

// MARK: - Paper

/// The page substrate: warm stock, a guilloché watermark, and a stitched spine down the left.
struct PassportPage<Content: View>: View {
    var showsSpine: Bool = true
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(paper)
            .clipShape(Self.shape)
            .overlay(Self.shape.strokeBorder(PassportInk.paperEdge, lineWidth: 1))
            .shadow(color: .black.opacity(0.3), radius: 18, x: 6, y: 10)
    }

    static var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 4,
                               bottomTrailingRadius: 16, topTrailingRadius: 16,
                               style: .continuous)
    }

    private var paper: some View {
        ZStack {
            PassportInk.paper

            // Watermark. Barely there, which is the point of a watermark: at any weight where
            // you can actually read the line-work it stops being security print and starts
            // being scribble behind the text.
            GuillocheRosette(petals: 11, innerRatio: 0.38)
                .stroke(PassportInk.ink.opacity(0.018), lineWidth: 0.5)
                .frame(width: 250, height: 250)
                .offset(y: 40)

            // The paper is not flat: it is grubbier and darker toward the spine.
            LinearGradient(colors: [PassportInk.ink.opacity(0.10), .clear, PassportInk.ink.opacity(0.03)],
                           startPoint: .leading, endPoint: .trailing)

            if showsSpine { spine }
        }
        .allowsHitTesting(false)
    }

    private var spine: some View {
        HStack(spacing: 0) {
            ZStack {
                LinearGradient(colors: [PassportInk.ink.opacity(0.14), .clear],
                               startPoint: .leading, endPoint: .trailing)
                VStack(spacing: 11) {
                    ForEach(0..<26, id: \.self) { _ in
                        Capsule()
                            .fill(PassportInk.ink.opacity(0.16))
                            .frame(width: 1.4, height: 5)
                    }
                }
                .offset(x: -2)
            }
            .frame(width: 16)
            Spacer(minLength: 0)
        }
    }
}

/// The unprinted reverse of a leaf, seen mid-turn.
struct PassportPageBack: View {
    var body: some View {
        PassportPage(showsSpine: false) {
            Color.clear.overlay {
                GuillocheRosette(petals: 7, innerRatio: 0.44)
                    .stroke(PassportInk.ink.opacity(0.05), lineWidth: 0.6)
                    .frame(width: 220, height: 220)
            }
        }
    }
}

/// Spirograph rosette used for security print on the cover and as the page watermark.
struct GuillocheRosette: Shape {
    var petals: Int = 12
    var innerRatio: CGFloat = 0.34

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = max(1, petals)
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let ring = radius * (1 - innerRatio)

        for i in 0..<count {
            let angle = (Double(i) / Double(count)) * 2 * .pi
            let cx = centre.x + radius * innerRatio * CGFloat(cos(angle))
            let cy = centre.y + radius * innerRatio * CGFloat(sin(angle))
            path.addEllipse(in: CGRect(x: cx - ring, y: cy - ring, width: ring * 2, height: ring * 2))
        }
        path.addEllipse(in: CGRect(x: centre.x - radius * 0.44, y: centre.y - radius * 0.44,
                                   width: radius * 0.88, height: radius * 0.88))
        return path
    }
}

// MARK: - Page furniture

/// Every printed page carries the same header rule and the same page number.
struct PassportPageChrome<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var folio: Int? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(2.0)
                    .foregroundStyle(PassportInk.inkSoft)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(PassportInk.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)

            Rectangle()
                .fill(PassportInk.rule)
                .frame(height: 1)
                .padding(.leading, 24)
                .padding(.trailing, 18)
                .padding(.top, 9)

            content
                .padding(.horizontal, 24)
                .padding(.top, 13)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            HStack {
                Spacer(minLength: 0)
                if let folio {
                    Text(String(format: "%02d", folio))
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(PassportInk.inkFaint)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 11)
        }
    }
}

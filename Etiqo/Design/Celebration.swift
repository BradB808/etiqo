import SwiftUI
import StoreKit

// MARK: - Confetti

private struct Particle {
    var x: Double, y: Double
    var vx: Double, vy: Double
    var rotation: Double, spin: Double
    var size: Double
    var hueIndex: Int
    var square: Bool
}

/// A lightweight, GPU-cheap confetti burst drawn in a single Canvas.
struct ConfettiBurst: View {
    var count: Int = 70
    var colors: [Color] = [CU.C.brand, CU.C.amber, CU.C.mint, CU.C.coral, CU.C.sky]
    var duration: Double = 2.4

    @State private var particles: [Particle] = []
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSince(start)
                guard t < duration else { return }
                let fade = t > duration - 0.7 ? max(0, (duration - t) / 0.7) : 1

                for p in particles {
                    // Simple ballistic motion with drag.
                    let drag = 1.0 - min(0.6, t * 0.22)
                    let px = size.width * 0.5 + p.x + p.vx * t * 120 * drag
                    let py = size.height * 0.34 + p.y + p.vy * t * 120 + 240 * t * t
                    guard py < size.height + 40 else { continue }

                    let angle = p.rotation + p.spin * t
                    let w = p.size, h = p.size * (p.square ? 1 : 0.45)
                    var path = Path(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerRadius: 1.5)
                    path = path.applying(CGAffineTransform(rotationAngle: angle).concatenating(.init(translationX: px, y: py)))
                    ctx.fill(path, with: .color(colors[p.hueIndex % colors.count].opacity(fade)))
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            start = Date()
            particles = (0..<count).map { i in
                let a = Double.random(in: -Double.pi * 0.92 ... -Double.pi * 0.08)
                let speed = Double.random(in: 0.6...1.9)
                return Particle(
                    x: Double.random(in: -30...30), y: Double.random(in: -10...10),
                    vx: cos(a) * speed, vy: sin(a) * speed * 1.15,
                    rotation: Double.random(in: 0...(.pi * 2)), spin: Double.random(in: -7...7),
                    size: Double.random(in: 6...12),
                    hueIndex: i, square: Bool.random()
                )
            }
        }
    }
}

// MARK: - Celebration toasts

struct CelebrationLayer: View {
    @Environment(ProgressStore.self) private var progress
    @State private var showing: ProgressStore.Celebration?
    @State private var confettiKey = 0
    @State private var wantsConfetti = false

    var body: some View {
        ZStack(alignment: .top) {
            if wantsConfetti {
                ConfettiBurst()
                    .id(confettiKey)
                    .ignoresSafeArea()
            }
            if let showing {
                toast(for: showing)
                    .padding(.horizontal, CU.S.gutter)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(CU.A.bouncy, value: showing?.id)
        .onChange(of: progress.pendingCelebrations.count) { _, _ in pump() }
        .onAppear { pump() }
    }

    private func pump() {
        guard showing == nil, !progress.pendingCelebrations.isEmpty else { return }
        guard let next = progress.consumeCelebration() else { return }
        showing = next

        var hold: Double = 1.6
        switch next.kind {
        // Confetti is country-stamp only. Firing it on every module completion would
        // go off ~1,600 times across the catalogue and stop meaning anything.
        case .stamp, .seal:
            hold = 3.0
            if !progress.data.reduceCelebration {
                wantsConfetti = true
                confettiKey += 1
            }
            Haptics.celebrate()
        case .rank:
            hold = 2.8
            Haptics.celebrate()
        case .levelUp, .badge:
            hold = 2.4
            Haptics.success()
        case .streak:
            hold = 1.8
            Haptics.soft()
        case .miles:
            hold = 1.2
        }

        // Whether THIS celebration was one of the two that mean real work was finished. Captured
        // before the async hop, because `showing` is nil by the time it lands.
        let earned: Bool
        switch next.kind {
        case .stamp, .seal: earned = true
        default:            earned = false
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + hold) {
            showing = nil
            wantsConfetti = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                pump()
                // Only once the queue has drained. Asking between two celebrations would put a
                // system sheet on top of the next toast, and a rating prompt covering the thing
                // being celebrated is the exact moment somebody decides the app is pushy.
                if earned, progress.pendingCelebrations.isEmpty { askForReviewIfEarned() }
            }
        }
    }

    /// Hands the decision to `ReviewPrompt`, then to iOS, which may show nothing at all.
    ///
    /// The delay lets the confetti and the toast finish leaving. Apple's own guidance is to ask
    /// after a moment of delight and never in the middle of a task, and a sheet that slides up
    /// while the celebration is still animating out reads as an interruption rather than a moment.
    ///
    /// The timestamp is written whether or not iOS actually displays anything, because we cannot
    /// tell, and treating a silent no-op as "not asked yet" is how an app burns its three prompts a
    /// year in one sitting.
    private func askForReviewIfEarned() {
        guard ReviewPrompt.shouldAsk(progress.data) else { return }
        progress.recordReviewRequest()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            if let scene = UIApplication.shared.connectedScenes
                .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
                AppStore.requestReview(in: scene)
            }
        }
    }

    @ViewBuilder
    private func toast(for c: ProgressStore.Celebration) -> some View {
        switch c.kind {
        case .miles(let amount):
            toastShell(symbol: "arrow.up.forward", tint: CU.C.brand, title: "+\(amount) miles", subtitle: nil, compact: true)
        case .levelUp(let level):
            toastShell(symbol: "chart.line.uptrend.xyaxis", tint: CU.C.brand,
                       title: "Level \(level)", subtitle: "Your miles are adding up")
        case .badge(let badge):
            toastShell(symbol: badge.symbol, tint: badge.rarity.tint,
                       title: badge.title, subtitle: "\(badge.rarity.label) badge unlocked")
        case .stamp(let id):
            toastShell(symbol: "checkmark.seal.fill", tint: CU.C.jade,
                       title: "Passport stamped", subtitle: "That one's yours for good", flagId: id)
        case .seal(let id):
            toastShell(symbol: "seal.fill", tint: CU.C.gold,
                       title: "Sealed", subtitle: "You still knew it two weeks later", flagId: id)
        case .rank(let title):
            toastShell(symbol: "rosette", tint: CU.C.gold,
                       title: title, subtitle: "New traveller rank")
        case .streak(let days):
            toastShell(symbol: "flame.fill", tint: CU.C.coral,
                       title: "\(days)-day streak", subtitle: "Nice run")
        }
    }

    private func toastShell(symbol: String, tint: Color, title: String, subtitle: String?, compact: Bool = false, flagId: String? = nil) -> some View {
        HStack(spacing: CU.S.sm) {
            if let flagId {
                FlagCircle(id: flagId, size: 34, ringColor: tint.opacity(0.8), ringWidth: 2)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: compact ? 15 : 18, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: compact ? 30 : 38, height: compact ? 30 : 38)
                    .background(Circle().fill(tint))
                    .shadow(color: tint.opacity(0.5), radius: 10, y: 3)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(compact ? .cuSubhead : .cuHeading).foregroundStyle(CU.C.text)
                if let subtitle {
                    Text(subtitle).font(.cuCaption).foregroundStyle(CU.C.textSoft).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CU.S.md)
        .padding(.vertical, compact ? 10 : 13)
        .background(
            RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 22, y: 10)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Count-up number

/// Animates an integer upward, used for XP totals and scores.
struct CountingNumber: View, Animatable {
    var value: Double
    var font: Font = .cuStat(28)
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }
    var body: some View {
        Text("\(Int(value.rounded()))").font(font).contentTransition(.numericText())
    }
}

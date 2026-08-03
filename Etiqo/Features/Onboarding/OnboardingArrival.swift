import SwiftUI

/// The handoff. Finishing setup should read as landing somewhere, so the last thing before the
/// tabs appear is a stamp coming down on the first destination and a line naming what is waiting.
struct OnboardingArrival: View {
    let countries: [Country]
    let celebrate: Bool
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pressed = false
    @State private var lines = false
    @State private var done = false

    /// Where they are going, not what the app filed away. "Two destinations saved, Japan is your
    /// first brief" describes plumbing, and the user should never have to think about it.
    private var summary: String {
        guard let first = countries.first else {
            return "Your passport is open. Pick a destination whenever you're ready."
        }
        guard countries.count > 1 else { return "\(first.name) is waiting for you." }
        let rest = countries.dropFirst().map(\.name)
        let others = rest.count == 1
            ? rest[0]
            : rest.dropLast().joined(separator: ", ") + " and " + (rest.last ?? "")
        return "\(first.name) first, then \(others)."
    }

    var body: some View {
        ZStack {
            // Opaque first. The gradient's end stops are translucent, and this sits over the
            // acknowledgement step, which would otherwise read straight through the celebration.
            CU.C.surface0.ignoresSafeArea()
            LinearGradient(
                colors: [CU.C.brand.opacity(0.34), CU.C.surface0, CU.C.amber.opacity(0.14)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            if celebrate {
                ConfettiBurst(colors: [CU.C.brand, CU.C.amber, CU.C.jade, CU.C.coral, CU.C.gold])
                    .ignoresSafeArea()
            }

            VStack(spacing: CU.S.lg) {
                Spacer(minLength: 0)

                arrivalStamp

                VStack(spacing: CU.S.xs) {
                    Text("You're all set")
                        .font(.cuHero).foregroundStyle(CU.C.text)
                    Text(summary)
                        .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 320)
                    otherFlags.padding(.top, CU.S.xs)
                }
                .opacity(lines ? 1 : 0)
                .offset(y: lines ? 0 : 10)

                Spacer(minLength: 0)

                Text("Tap to begin")
                    .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                    .opacity(lines ? 1 : 0)
            }
            .cuGutter()
            .padding(.vertical, CU.S.xxl)
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("You're all set. \(summary)")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double tap to begin")
        .task { await run() }
    }

    // MARK: Pieces

    private var arrivalStamp: some View {
        ZStack {
            Circle().fill(CU.C.surface1)
            Circle().strokeBorder(CU.C.jade.opacity(0.75), style: StrokeStyle(lineWidth: 3, dash: [6, 5]))
            Circle().strokeBorder(CU.C.jade.opacity(0.3), lineWidth: 1).padding(9)

            if let first = countries.first {
                VStack(spacing: 5) {
                    FlagCircle(id: first.id, size: 56, ringColor: CU.C.jade.opacity(0.55), ringWidth: 2)
                    Text("ARRIVED")
                        .font(.cuMicro).foregroundStyle(CU.C.jade)
                }
            } else {
                Image(systemName: "globe.europe.africa.fill")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(CU.C.brand)
            }
        }
        .frame(width: 150, height: 150)
        .rotationEffect(.degrees(reduceMotion ? 0 : -5))
        .shadow(color: CU.C.jade.opacity(0.25), radius: 22, y: 10)
        .cuPress(pressed, angle: -16, from: 1.55, lift: 14)
        .opacity(pressed ? 1 : 0)
    }

    /// The picks that are not the first brief, so "two destinations" is visible as well as stated.
    @ViewBuilder
    private var otherFlags: some View {
        let extras = Array(countries.dropFirst().prefix(4))
        if !extras.isEmpty {
            HStack(spacing: -8) {
                ForEach(extras) { c in
                    FlagCircle(id: c.id, size: 30, ringColor: CU.C.surface0, ringWidth: 2.5)
                }
            }
            .accessibilityHidden(true)
        }
    }

    // MARK: Sequence

    private func run() async {
        withAnimation(CU.A.hero) { pressed = true }
        Haptics.celebrate()

        try? await Task.sleep(for: .seconds(0.4))
        if Task.isCancelled { return }
        withAnimation(CU.A.smooth) { lines = true }

        try? await Task.sleep(for: .seconds(reduceMotion ? 1.9 : 2.7))
        if Task.isCancelled { return }
        finish()
    }

    private func finish() {
        guard !done else { return }
        done = true
        onDone()
    }
}

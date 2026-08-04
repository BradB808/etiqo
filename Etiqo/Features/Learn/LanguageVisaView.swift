import SwiftUI

// MARK: - The visa
//
// Passing Departure is the same weight of event as sealing a country, so it borrows the app's
// hero treatment rather than inventing a second one. A visa rather than a round stamp, because
// a language opens borders instead of recording one.

struct LanguageVisaCard: View {
    let course: Course
    let palette: CountryPalette
    let issued: Date
    /// Every leg reached Fluent. Gold is spent here and on Fluent legs, nowhere else in Learn.
    let sealed: Bool
    var countryNames: [String] = []

    private var reach: String {
        let n = course.countryIds.count
        return n == 1 ? "Good in one destination" : "Good in \(n) destinations"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("LANGUAGE VISA")
                        .font(.cuMicro)
                        .foregroundStyle(palette.onPrimary.opacity(0.7))
                    Text(course.language)
                        .font(.cuTitle)
                        .foregroundStyle(palette.onPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: CU.S.sm)
                Image(systemName: sealed ? "seal.fill" : "checkmark.seal.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(sealed ? CU.C.gold : palette.onPrimary.opacity(0.9))
            }

            // The script, labelled as the script. The big characters used to sit here unlabelled
            // and read as the language's own name for itself, which they are not.
            if let native = course.scriptNativeName {
                VStack(alignment: .leading, spacing: 2) {
                    Text((course.scriptName ?? "Script").uppercased())
                        .font(.cuMicro)
                        .foregroundStyle(palette.onPrimary.opacity(0.7))
                    Text(native)
                        .font(.nativeText(36, .bold))
                        .foregroundStyle(palette.onPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                        .environment(\.layoutDirection, course.isRightToLeft ? .rightToLeft : .leftToRight)
                }
            }

            Divider().overlay(palette.onPrimary.opacity(0.3))

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ISSUED").font(.cuMicro).foregroundStyle(palette.onPrimary.opacity(0.7))
                    Text(issued.formatted(date: .abbreviated, time: .omitted))
                        .font(.cuLabel).foregroundStyle(palette.onPrimary)
                }
                Spacer(minLength: CU.S.sm)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("WORDS").font(.cuMicro).foregroundStyle(palette.onPrimary.opacity(0.7))
                    Text("\(course.wordCount)").font(.cuStat(17)).foregroundStyle(palette.onPrimary)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(reach.uppercased())
                    .font(.cuMicro)
                    .foregroundStyle(palette.onPrimary.opacity(0.7))
                FlowLayout(spacing: 5, lineSpacing: 5, alignment: .leading) {
                    ForEach(course.countryIds.prefix(24), id: \.self) { id in
                        FlagView(id: id, width: 26, corner: 4)
                    }
                }
            }
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                .fill(palette.heroRich)
        )
        .overlay(
            RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous)
                .strokeBorder(sealed ? CU.C.gold : palette.onPrimary.opacity(0.25),
                              lineWidth: sealed ? 2.5 : 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Language visa, \(course.language). \(reach).")
    }
}

/// The ceremony. Fires once, when Departure is first passed.
struct LanguageVisaView: View {
    let course: Course
    let palette: CountryPalette
    let onClose: () -> Void

    @Environment(ProgressStore.self) private var progress
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pressed = false

    private var record: CourseProgress { progress.courseProgress(course.code) }

    var body: some View {
        ZStack {
            palette.deep.ignoresSafeArea()
            RadialGradient(colors: [palette.primary.opacity(0.55), .clear],
                           center: .top, startRadius: 10, endRadius: 420)
                .ignoresSafeArea()

            if !progress.data.reduceCelebration && !reduceMotion {
                ConfettiBurst(colors: [palette.primary, palette.accent, CU.C.gold, CU.C.brand])
                    .ignoresSafeArea()
            }

            ScrollView {
                VStack(spacing: CU.S.lg) {
                    Spacer(minLength: CU.S.xl)

                    Text("DEPARTURE CLEARED")
                        .font(.cuMicro)
                        .foregroundStyle(palette.onPrimary.opacity(0.75))

                    LanguageVisaCard(course: course,
                                     palette: palette,
                                     issued: record.departureAt ?? Date(),
                                     sealed: record.fluentAt != nil)
                    .scaleEffect(pressed ? 1 : (reduceMotion ? 1 : 0.86))
                    .rotationEffect(.degrees(pressed || reduceMotion ? 0 : -3))
                    .shadow(color: .black.opacity(0.4), radius: 26, y: 14)

                    VStack(spacing: 6) {
                        // Counted, because "fifty" stopped being true. It was written when every
                        // course was the fifty word phrasebook, and telling somebody who has just
                        // finished 357 words of English that they know fifty reads as the app not
                        // having noticed what they did.
                        Text("You land knowing your \(course.lexicon.words.count) words cold")
                            .font(.cuHeading)
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                        Text("The visa is in your passport for good. The words fade, so the warm-up keeps them.")
                            .font(.cuCallout)
                            .foregroundStyle(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    PrimaryButton(title: "Keep it", tint: .white, foreground: palette.deep) {
                        onClose()
                    }
                    Spacer(minLength: CU.S.lg)
                }
                .cuGutter()
            }
        }
        .onAppear {
            Haptics.celebrate()
            withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : CU.A.hero.delay(0.15)) {
                pressed = true
            }
        }
    }
}

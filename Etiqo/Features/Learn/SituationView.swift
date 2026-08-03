import SwiftUI

// MARK: - Read the room
//
// The signature exercise. Two beats share one scene, so the card stays up between them and the
// screen reads as a place you are standing in rather than two unrelated questions.

struct SituationSceneCard: View {
    let scene: SituationScene
    let palette: CountryPalette
    /// The user has a stamp for this country, so they have already been briefed on it.
    let briefed: Bool
    let showsReveal: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            HStack(spacing: CU.S.xs) {
                FlagView(id: scene.countryId, width: 26, corner: 5)
                Text(scene.countryName)
                    .font(.cuLabel)
                    .foregroundStyle(palette.onPrimary)
                Spacer(minLength: 0)
                if briefed {
                    // On its own surface: this chip sits at the right-hand end of `heroRich`,
                    // which resolves to the flag's `secondary` and can be a pale yellow.
                    Chip(text: "BRIEFED", symbol: "checkmark.seal.fill",
                         tint: CU.C.text, background: CU.C.surface1.opacity(0.92))
                }
            }

            Text(scene.setting)
                .font(.cuHeading)
                .foregroundStyle(palette.onPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(scene.moment)
                .font(.cuCallout)
                .foregroundStyle(palette.onPrimary.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            if showsReveal, !scene.reveal.isEmpty {
                HStack(alignment: .top, spacing: CU.S.xs) {
                    Image(systemName: "quote.opening")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.onPrimary.opacity(0.8))
                        .padding(.top, 3)
                    Text(scene.reveal)
                        .font(.cuCallout)
                        .foregroundStyle(palette.onPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CU.S.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                    .fill(palette.onPrimary.opacity(0.15)))
                .transition(.opacity)
            }
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).fill(palette.heroRich))
        .accessibilityElement(children: .combine)
    }
}

/// Scene card plus whichever beat is being asked. Beat two is worth the same as beat one: the
/// behaviour matters as much as the word, and the economy should say so.
struct SituationExerciseView: View {
    let exercise: Exercise
    let scene: SituationScene
    let choice: ChoiceExercise
    let palette: CountryPalette
    let briefed: Bool
    let selected: Int?
    let revealed: Bool
    let speechCode: String?
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CU.S.lg) {
            // Register choice reveals the same way Read the room does: the phrase's own context
            // line, verbatim. A register rule is never paraphrased in this app.
            SituationSceneCard(scene: scene,
                               palette: palette,
                               briefed: briefed,
                               showsReveal: revealed
                                   && (exercise.kind == .situationSay || exercise.kind == .registerChoice))

            ChoiceExerciseView(exercise: exercise,
                               choice: choice,
                               palette: palette,
                               selected: selected,
                               revealed: revealed,
                               speechCode: speechCode,
                               onSelect: onSelect)

            if revealed, exercise.kind == .situationDo {
                HStack(spacing: CU.S.xs) {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(palette.primary)
                    Text("Added to your Customs deck")
                        .font(.cuCaption)
                        .foregroundStyle(CU.C.textSoft)
                    Spacer(minLength: 0)
                }
                .transition(.opacity)
            }
        }
    }
}

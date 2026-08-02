import SwiftUI

// MARK: - Speaker control
//
// The one pronunciation control in the app. It draws nothing at all when the language has no
// verified voice on this device, so the roughly 79 silent languages keep exactly the screens they
// had before: no greyed out button, no explaining, nothing to tap and be let down by.

struct SpeakButton: View {
    let text: String
    /// Resolved by the screen, from `Speech.code(...)`. nil means no honest voice, and then this
    /// control draws nothing.
    let languageCode: String?
    var slow: Bool = false
    var size: CGFloat = 32
    var tint: Color = CU.C.brand

    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1

    private var side: CGFloat { size * min(typeScale, 1.6) }
    /// Never below the 44pt minimum, whatever the disc is drawn at.
    private var target: CGFloat { max(44, side) }

    var body: some View {
        if let code = languageCode, Speech.canSpeak(text, in: code) {
            let active = Speaker.shared.isSpeaking(text, languageCode: code, slow: slow)
            Button {
                Haptics.tap()
                if active {
                    Speaker.shared.stop()
                } else {
                    Speaker.shared.speak(text, languageCode: code, slow: slow)
                }
            } label: {
                // A filled disc, not a tinted glyph on a wash. The tint is a flag colour, a fixed
                // hex that does not adapt: 27 of the 200 palettes are a navy that measures 1.6:1
                // on the dark card, so the old treatment left nothing to tell the user that
                // pronunciation exists. Filled, the glyph takes whichever of the two on-colours
                // the disc can actually hold and the shape itself carries the affordance.
                Image(systemName: slow ? "tortoise.fill" : "speaker.wave.2.fill")
                    .font(.system(size: side * 0.42, weight: .semibold))
                    .foregroundStyle(onTint)
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: active && !slow)
                    .frame(width: side, height: side)
                    .background(Circle().fill(tint))
                    .overlay(Circle().strokeBorder(onTint.opacity(active ? 0.9 : 0), lineWidth: 2).padding(2))
                    .animation(CU.A.quick, value: active)
                    .frame(width: target, height: target)
                    .contentShape(Circle())
            }
            .cuPressable()
            .accessibilityLabel(active ? "Stop" : label)
            .accessibilityAddTraits(.startsMediaSession)
        }
    }

    /// The disc is a flag colour and the interface style has no say in it, so the glyph picks its
    /// own contrast rather than using an adaptive token that would go black on a navy in the dark.
    private var onTint: Color {
        tint.cuLuminance > 0.4 ? CU.C.onColorDark : CU.C.onColorLight
    }

    private var label: String {
        let name = languageCode.flatMap(Speech.languageName)
        if slow { return name.map { "Hear it slowly in \($0)" } ?? "Hear it slowly" }
        return name.map { "Hear it in \($0)" } ?? "Hear it out loud"
    }
}

// MARK: - Speakable tiles
//
// Same control, different shape. An alphabet grid has no room for a 32pt circle in every cell, so
// the cell itself becomes the target and carries a small mark to say so.

extension View {
    func speakable(_ text: String, languageCode: String?, tint: Color = CU.C.brand,
                   radius: CGFloat = CU.R.sm) -> some View {
        modifier(SpeakableTile(text: text, languageCode: languageCode, tint: tint, radius: radius))
    }
}

private struct SpeakableTile: ViewModifier {
    let text: String
    let languageCode: String?
    let tint: Color
    let radius: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if let code = languageCode, Speech.canSpeak(text, in: code) {
            let active = Speaker.shared.isSpeaking(text, languageCode: code, slow: false)
            Button {
                Haptics.tap()
                if active {
                    Speaker.shared.stop()
                } else {
                    Speaker.shared.speak(text, languageCode: code, slow: false)
                }
            } label: {
                content
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(active ? tint : tint.opacity(0.5))
                            .padding(4)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(active ? tint : .clear, lineWidth: 1.5)
                    }
                    .animation(CU.A.quick, value: active)
            }
            .cuPressable()
            .accessibilityHint(active ? "Double tap to stop" : "Double tap to hear it")
            .accessibilityAddTraits(.startsMediaSession)
        } else {
            content
        }
    }
}

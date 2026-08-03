import SwiftUI

/// The step that earns the iOS permission dialog.
///
/// The system alert says nothing except the app's name and offers no second chance, so the deal
/// is spelled out here first, in the same words Settings uses: one a day at most, nothing on a
/// day you have already been here, nothing overnight. Declining costs this one step and nothing
/// else, which the closing line says out loud rather than leaving to be discovered.
struct OnboardingReminders: View {
    /// The first destination they picked, so the promise can name somewhere real.
    let destination: Country?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.sm) {
                heading

                rule(symbol: "1.circle.fill", tint: CU.C.brand,
                     title: "One a day, at the very most",
                     body: "Several can be due at once. You get the most useful one, the rest are dropped.")

                rule(symbol: "checkmark.circle.fill", tint: CU.C.jade,
                     title: "Never on a day you turn up",
                     body: "Open Etiqo and anything waiting for today is torn down on the spot.")

                rule(symbol: "moon.stars.fill", tint: CU.C.gold,
                     title: "Nothing between 10pm and 8am",
                     body: "Otherwise it goes by the hour you actually learn at, not a fixed evening slot.")

                offline
                closing

                Spacer(minLength: CU.S.xs)
            }
            .cuGutter()
            .padding(.top, CU.S.xs)
            .padding(.bottom, CU.S.md)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    // MARK: Pieces

    private var heading: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(CU.C.brand)
                .frame(width: 42, height: 42)
                .background(Circle().fill(CU.C.brandSoft))
            Text("Can Etiqo remind you?")
                .font(.cuTitle).foregroundStyle(CU.C.text)
            Text("Three rules, and we hold ourselves to them.")
                .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, CU.S.xxs)
    }

    private func rule(symbol: String, tint: Color, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.cuSubhead).foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(body).font(.cuCallout).foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(tint.opacity(0.09)))
        .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).strokeBorder(tint.opacity(0.22), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    /// The same claim the privacy section makes, at the one moment somebody is deciding whether to
    /// hand over a permission.
    private var offline: some View {
        HStack(alignment: .center, spacing: CU.S.sm) {
            Image(systemName: "iphone.and.arrow.forward")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(CU.C.jade)
                .frame(width: 34, height: 34)
                .background(Circle().fill(CU.C.jadeTint))
            Text("Worked out and scheduled on this iPhone. There is no server to send anything to.")
                .font(.cuCallout).foregroundStyle(CU.C.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.top, CU.S.xxs)
        .accessibilityElement(children: .combine)
    }

    private var closing: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let destination {
                // True by construction: nothing is eligible to be sent until there is a streak, a
                // review queue or something finished, none of which exist yet.
                Text("Nothing arrives until you have something to come back to, like your first stamp in \(destination.name).")
                    .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("iOS asks next. Say no and nothing else changes.")
                .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

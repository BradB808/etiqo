import SwiftUI

struct OnboardingView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    @State private var step = 0
    @State private var home: String?
    @State private var focus: String?

    private let totalSteps = 4

    var body: some View {
        ZStack {
            // A slow, calm gradient wash behind everything.
            LinearGradient(
                colors: [CU.C.brand.opacity(0.30), CU.C.surface0, CU.C.amber.opacity(0.12)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                header

                TabView(selection: $step) {
                    welcomePage.tag(0)
                    pickerPage(
                        title: "Where are you from?",
                        subtitle: "We'll show you how each destination differs from home.",
                        symbol: "house.fill",
                        selection: $home
                    ).tag(1)
                    pickerPage(
                        title: "Where are you headed?",
                        subtitle: "Pick a destination to focus on. You can change this any time.",
                        symbol: "airplane.departure",
                        selection: $focus
                    ).tag(2)
                    disclaimerPage.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(CU.A.smooth, value: step)

                footer
            }
        }
    }

    // MARK: Chrome

    private var header: some View {
        HStack(spacing: 6) {
            ForEach(0..<totalSteps, id: \.self) { i in
                Capsule()
                    .fill(i <= step ? CU.C.brand : CU.C.strokeStrong.opacity(0.6))
                    .frame(width: i == step ? 26 : 8, height: 8)
                    .animation(CU.A.snappy, value: step)
            }
            Spacer()
            if step > 0 && step < totalSteps - 1 {
                Button("Skip") {
                    withAnimation(CU.A.smooth) { step = totalSteps - 1 }
                }
                .font(.cuLabel)
                .foregroundStyle(CU.C.textFaint)
            }
        }
        .cuGutter()
        .padding(.top, CU.S.md)
    }

    private var footer: some View {
        VStack(spacing: CU.S.sm) {
            PrimaryButton(title: step == totalSteps - 1 ? "I understand, let's go" : "Continue",
                          symbol: step == totalSteps - 1 ? "checkmark" : nil) {
                if step < totalSteps - 1 {
                    withAnimation(CU.A.smooth) { step += 1 }
                } else {
                    finish()
                }
            }
            if step == 1 && home == nil {
                Text("Optional, you can set this later")
                    .font(.cuCaption).foregroundStyle(CU.C.textFaint)
            }
        }
        .cuGutter()
        .padding(.bottom, CU.S.lg)
    }

    private func finish() {
        Haptics.success()
        progress.completeOnboarding(home: home, focus: focus)
    }

    // MARK: Pages

    private var welcomePage: some View {
        ScrollView {
            VStack(spacing: CU.S.lg) {
                Spacer(minLength: 20)

                FlagFan()
                    .frame(height: 150)
                    .padding(.bottom, CU.S.xs)

                VStack(spacing: CU.S.xs) {
                    Text("Etiqo")
                        .font(.system(size: 44, weight: .heavy, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(colors: [CU.C.text, CU.C.brand], startPoint: .top, endPoint: .bottom)
                        )
                    Text("Travel like you belong there")
                        .font(.cuSubhead)
                        .foregroundStyle(CU.C.textSoft)
                }

                VStack(spacing: CU.S.sm) {
                    valueRow("book.pages.fill", "\(content.countries.count) destinations",
                             "Real cultural rules, greetings, dining, dress, taboos and the things that quietly cause offence.")
                    valueRow("gamecontroller.fill", "Learn by playing",
                             "Bite-size lesson cards and scenario quizzes. Earn miles, keep a streak, collect passport stamps.")
                    valueRow("wifi.slash", "Works on the plane",
                             "Everything is bundled in the app. No signal required, anywhere in the world.")
                }
                .padding(.top, CU.S.xs)

                Spacer(minLength: 20)
            }
            .cuGutter()
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// An explicit acknowledgement, not an "accept by using" footnote. This is the single
    /// highest-value protection for an app that tells people what is illegal where.
    private var disclaimerPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.lg) {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(CU.C.brand)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(CU.C.brandTint))
                    Text("Two things before you start")
                        .font(.cuTitle).foregroundStyle(CU.C.text)
                }
                .padding(.top, CU.S.md)

                disclaimerCard(
                    symbol: "person.2.fill",
                    tint: CU.C.brand,
                    title: "These are patterns, not people",
                    body: "Etiqo describes what is commonly expected in a country. Cultures vary by region, city, generation, family and faith, and they change over time. Nothing here tells you what any individual will do or believe."
                )

                disclaimerCard(
                    symbol: "exclamationmark.triangle.fill",
                    tint: CU.C.danger,
                    title: "Not legal or safety advice",
                    body: "Etiqo mentions laws, fines and legal status because travellers genuinely need to know. That information is educational, may be out of date, and may not apply to your nationality or situation. Always check official government guidance for your destination before you travel."
                )

                HStack(alignment: .top, spacing: CU.S.sm) {
                    Image(systemName: "iphone")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(CU.C.textFaint)
                        .padding(.top, 2)
                    Text("Everything you do stays on this iPhone. Etiqo has no account and no server, and nothing is ever transmitted.")
                        .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.top, CU.S.xs)

                Spacer(minLength: 20)
            }
            .cuGutter()
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func disclaimerCard(symbol: String, tint: Color, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.cuSubhead).foregroundStyle(CU.C.text)
                Text(body).font(.cuCallout).foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(tint.opacity(0.09)))
        .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).strokeBorder(tint.opacity(0.22), lineWidth: 1))
    }

    private func valueRow(_ symbol: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(CU.C.brand)
                .frame(width: 38, height: 38)
                .background(Circle().fill(CU.C.brandSoft))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.cuSubhead).foregroundStyle(CU.C.text)
                Text(body).font(.cuCallout).foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.md)
        .cuCard(radius: CU.R.md, fill: CU.C.surface.opacity(0.85))
    }

    private func pickerPage(title: String, subtitle: String, symbol: String, selection: Binding<String?>) -> some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(CU.C.brand)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(CU.C.brandSoft))
                Text(title).font(.cuTitle).foregroundStyle(CU.C.text)
                Text(subtitle).font(.cuCallout).foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, CU.S.md)
            .cuGutter()

            CountryPickerList(selection: selection)
        }
    }
}

// MARK: - Decorative fan of flags on the welcome screen

private struct FlagFan: View {
    @Environment(ContentStore.self) private var content
    @State private var appeared = false

    private var ids: [String] {
        let wanted = ["jp", "br", "fr", "ma", "in", "it", "mx"]
        let available = wanted.filter { content.byId[$0] != nil }
        if available.count >= 5 { return available }
        return Array(content.countries.prefix(7).map(\.id))
    }

    var body: some View {
        ZStack {
            ForEach(Array(ids.enumerated()), id: \.element) { i, id in
                let mid = Double(ids.count - 1) / 2
                let offset = Double(i) - mid
                FlagView(id: id, width: 92, corner: 14, shadow: true)
                    .rotationEffect(.degrees(appeared ? offset * 9 : 0))
                    .offset(x: appeared ? offset * 46 : 0, y: appeared ? abs(offset) * 9 : 0)
                    .zIndex(-abs(offset))
                    .opacity(appeared ? 1 : 0)
                    .animation(CU.A.hero.delay(Double(i) * 0.06), value: appeared)
            }
        }
        .onAppear { appeared = true }
        .accessibilityHidden(true)
    }
}

// MARK: - Reusable country picker

struct CountryPickerList: View {
    @Environment(ContentStore.self) private var content
    @Binding var selection: String?
    var showsSearch: Bool = true

    @State private var query = ""

    private var results: [Country] {
        query.isEmpty ? content.countries : content.search(query)
    }

    var body: some View {
        VStack(spacing: CU.S.xs) {
            if showsSearch {
                SearchField(text: $query, placeholder: "Search countries")
                    .cuGutter()
            }
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(results) { c in
                        Button {
                            Haptics.select()
                            withAnimation(CU.A.snappy) {
                                selection = (selection == c.id) ? nil : c.id
                            }
                        } label: {
                            HStack(spacing: CU.S.sm) {
                                FlagView(id: c.id, width: 40)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(c.name).font(.cuBodyMedium).foregroundStyle(CU.C.text)
                                    Text(c.region).font(.cuCaption).foregroundStyle(CU.C.textFaint)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: selection == c.id ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20))
                                    .foregroundStyle(selection == c.id ? CU.C.brand : CU.C.strokeStrong)
                            }
                            .padding(.horizontal, CU.S.sm)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                                    .fill(selection == c.id ? CU.C.brandSoft : Color.clear)
                            )
                            // Without this the row only hit-tests on its opaque subviews,
                            // so taps in the gap between the label and the radio do nothing.
                            .contentShape(Rectangle())
                        }
                        .cuPressable()
                    }
                }
                .cuGutter()
                .padding(.bottom, CU.S.lg)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }
}

// MARK: - Search field

struct SearchField: View {
    @Binding var text: String
    var placeholder: String = "Search"
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(CU.C.textFaint)
            TextField(placeholder, text: $text)
                .font(.cuBody)
                .foregroundStyle(CU.C.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focused)
                .submitLabel(.search)
            if !text.isEmpty {
                Button {
                    text = ""
                    Haptics.tap()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(CU.C.textFaint)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, CU.S.sm)
        .padding(.vertical, 11)
        .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(CU.C.well))
        .overlay(
            RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous)
                .strokeBorder(focused ? CU.C.brand.opacity(0.6) : CU.C.stroke, lineWidth: 1)
        )
        .animation(CU.A.quick, value: focused)
    }
}

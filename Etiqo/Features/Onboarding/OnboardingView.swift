import SwiftUI

struct OnboardingView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(NotificationScheduler.self) private var notifications
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The acknowledgement is a compliance requirement and is always the last thing before the
    /// arrival, so anything new goes in front of it.
    private enum Step: Hashable {
        case explainer, home, destinations, reminders, acknowledgement
    }

    @State private var step = 0
    @State private var home: String?
    @State private var destinations: [String] = []
    @State private var arriving = false
    /// Decided once and then frozen. Asking iOS sets `hasAsked`, and a page list recomputed from
    /// it mid-flow would pull a step out from under the index the flow is standing on.
    @State private var includesReminders: Bool?
    @State private var askingForReminders = false

    /// The picker is a plural question, so one answer is not an answer.
    private let minimumDestinations = 2

    private var steps: [Step] {
        // Somebody who has already answered iOS, on this build or the one that asked after a
        // finished lesson, is never asked again and never sees the step that leads to the ask.
        let asks = includesReminders ?? !notifications.state.hasAsked
        return asks
            ? [.explainer, .home, .destinations, .reminders, .acknowledgement]
            : [.explainer, .home, .destinations, .acknowledgement]
    }

    private var totalSteps: Int { steps.count }
    private var current: Step { steps[min(step, steps.count - 1)] }
    private var chosenCountries: [Country] { destinations.compactMap { content.byId[$0] } }
    private var isLastStep: Bool { step == totalSteps - 1 }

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
                pages
                footer
            }

            if arriving {
                OnboardingArrival(
                    countries: chosenCountries,
                    celebrate: !progress.data.reduceCelebration && !reduceMotion,
                    onDone: finish
                )
                .transition(.opacity)
                .zIndex(2)
            }
        }
        .animation(CU.A.smooth, value: arriving)
        .task {
            guard includesReminders == nil else { return }
            // iOS is the authority on whether the question is still open. `hasAsked` alone would
            // put the step in front of somebody who granted or denied it outside the app.
            await notifications.refreshAuthorization()
            includesReminders = !notifications.state.hasAsked && notifications.isUndecided
        }
    }

    // MARK: Chrome

    private var header: some View {
        HStack(spacing: CU.S.sm) {
            Button {
                Haptics.tap()
                withAnimation(CU.A.smooth) { step = max(0, step - 1) }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(CU.C.textSoft)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(CU.C.surface1.opacity(0.75)))
                    .overlay(Circle().strokeBorder(CU.C.hairline, lineWidth: 1))
                    .contentShape(Circle())
            }
            .cuPressable()
            .opacity(step > 0 ? 1 : 0)
            .disabled(step == 0)
            .accessibilityLabel("Back")

            HStack(spacing: 6) {
                ForEach(0..<totalSteps, id: \.self) { i in
                    Capsule()
                        .fill(i <= step ? CU.C.brand : CU.C.strokeStrong.opacity(0.6))
                        .frame(width: i == step ? 26 : 8, height: 8)
                        .cuAnimation(CU.A.snappy, value: step)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(step + 1) of \(totalSteps)")

            Spacer(minLength: 0)

            if !isLastStep {
                // Skip lands *on* the acknowledgement, never past it.
                Button("Skip") {
                    Haptics.tap()
                    withAnimation(CU.A.smooth) { step = totalSteps - 1 }
                }
                .font(.cuLabel)
                .foregroundStyle(CU.C.textFaint)
                .accessibilityHint("Jumps to the last step")
            }
        }
        .cuGutter()
        .padding(.top, CU.S.md)
        .padding(.bottom, CU.S.xs)
    }

    private var pages: some View {
        ZStack(alignment: .top) {
            Group {
                switch current {
                case .explainer:       OnboardingExplainer()
                case .home:            homePage
                case .destinations:    OnboardingDestinations(chosen: $destinations, minimum: minimumDestinations)
                case .reminders:       OnboardingReminders(destination: chosenCountries.first)
                case .acknowledgement: disclaimerPage
                }
            }
            .id(step)
            .transition(.cuPage(reduceMotion: reduceMotion))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        VStack(spacing: CU.S.xs) {
            PrimaryButton(title: primaryTitle, symbol: primarySymbol, enabled: canAdvance) {
                advance()
            }
            if current == .reminders && !reminderAnswered {
                // The decline has to be as easy to reach as the accept, and it must not look like
                // the end of the flow. Nothing here is allowed to be a wall.
                Button("Not now") {
                    Haptics.tap()
                    goToNextStep()
                }
                .font(.cuLabel)
                .foregroundStyle(CU.C.textFaint)
                .disabled(askingForReminders)
                .accessibilityHint("Continues without reminders. You can turn them on later in Settings.")
            } else if current == .home && home == nil {
                Text("Optional, you can set this later")
                    .font(.cuCaption).foregroundStyle(CU.C.textFaint)
            }
        }
        .cuGutter()
        .padding(.top, CU.S.xs)
        .padding(.bottom, CU.S.lg)
    }

    /// Whether iOS has already been put in front of the user and is done. Coming back with the
    /// back button must not offer to ask a second time, because the answer is already given and
    /// permanent. `hasAsked` is written before the system sheet is shown rather than after, so
    /// the in-flight case is excluded here to stop the footer rearranging itself underneath it.
    private var reminderAnswered: Bool { notifications.state.hasAsked && !askingForReminders }

    private var primaryTitle: String {
        switch current {
        case .reminders:       return reminderAnswered ? "Continue" : "Allow reminders"
        case .acknowledgement: return "I understand, let's go"
        default:               return "Continue"
        }
    }

    private var primarySymbol: String? {
        switch current {
        case .reminders:       return reminderAnswered ? nil : "bell.fill"
        case .acknowledgement: return "checkmark"
        default:               return nil
        }
    }

    private var canAdvance: Bool {
        switch current {
        case .destinations: return destinations.count >= minimumDestinations
        case .reminders:    return !askingForReminders
        default:            return true
        }
    }

    private func advance() {
        switch current {
        case .reminders:
            guard !askingForReminders else { return }
            askingForReminders = true
            Task {
                // The iOS dialog is modal, so this waits for an answer and then moves on
                // regardless of which one it was.
                await notifications.askDuringOnboarding()
                askingForReminders = false
                goToNextStep()
            }
        case .acknowledgement:
            commit()
        default:
            goToNextStep()
        }
    }

    private func goToNextStep() {
        withAnimation(CU.A.smooth) { step = min(step + 1, totalSteps - 1) }
    }

    /// Applied before the celebration rather than after it, so the tabs behind the arrival screen
    /// are already populated by the time it fades.
    private func commit() {
        for id in destinations where !progress.isFavourite(id) {
            progress.toggleFavourite(id)
        }
        withAnimation(CU.A.smooth) { arriving = true }
    }

    private func finish() {
        progress.completeOnboarding(home: home, focus: destinations.first)
    }

    // MARK: Pages

    private var homePage: some View {
        VStack(alignment: .leading, spacing: CU.S.md) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "house.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(CU.C.brand)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(CU.C.brandSoft))
                Text("Where do you call home?")
                    .font(.cuTitle).foregroundStyle(CU.C.text)
                Text("Etiqo holds every destination up against home, so what you read is the difference rather than a list of facts.")
                    .font(.cuCallout).foregroundStyle(CU.C.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, CU.S.xs)
            .cuGutter()

            if let id = home, let c = content.byId[id] {
                homeBanner(c)
                    .cuGutter()
                    .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            }

            CountryPickerList(selection: $home)
        }
        .cuAnimation(CU.A.snappy, value: home)
    }

    private func homeBanner(_ c: Country) -> some View {
        HStack(spacing: CU.S.sm) {
            FlagCircle(id: c.id, size: 42, ringColor: CU.C.brand.opacity(0.45))
            VStack(alignment: .leading, spacing: 1) {
                Text("Home").font(.cuMicro).foregroundStyle(CU.C.textFaint)
                Text(c.name).font(.cuSubhead).foregroundStyle(CU.C.text).lineLimit(1)
            }
            Spacer(minLength: 0)
            Chip(text: "YOUR BASELINE", symbol: "checkmark", tint: CU.C.jade, background: CU.C.jadeTint)
        }
        .padding(CU.S.sm)
        .cuCard(radius: CU.R.md)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Home is \(c.name), your baseline")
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
                    body: "Etiqo describes what is commonly expected in a destination. Cultures vary by region, city, generation, family and faith, and they change over time. Nothing here tells you what any individual will do or believe."
                )

                disclaimerCard(
                    symbol: "exclamationmark.triangle.fill",
                    tint: CU.C.danger,
                    title: "Not legal or safety advice",
                    body: "Etiqo mentions laws, fines and legal status because travellers genuinely need to know. That information is educational, may be out of date, and may not apply to your nationality or situation. Always check official government guidance for your destination before you travel."
                )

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
                SearchField(text: $query, placeholder: "Search destinations")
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

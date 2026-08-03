import SwiftUI

struct LessonPlayerView: View {
    let country: Country
    let module: Module

    @Environment(ProgressStore.self) private var progress
    @Environment(\.dismiss) private var dismiss

    @State private var index = 0
    @State private var milesThisSession = 0
    @State private var showQuiz = false

    private var palette: CountryPalette { country.palette }
    private var cp: CountryProgress { progress.progress(for: country.id) }
    /// One page per rule, plus a closing summary page.
    private var pageCount: Int { module.rules.count + 1 }
    private var isSummary: Bool { index >= module.rules.count }

    var body: some View {
        ZStack {
            palette.deep.ignoresSafeArea()
            LinearGradient(colors: [palette.primary.opacity(0.55), palette.secondary.opacity(0.30), .clear],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                chrome

                TabView(selection: $index) {
                    ForEach(Array(module.rules.enumerated()), id: \.element.id) { i, rule in
                        RuleCard(rule: rule, module: module, country: country, position: i + 1, total: module.rules.count)
                            .padding(.horizontal, CU.S.gutter)
                            .padding(.bottom, CU.S.md)
                            .tag(i)
                    }
                    summaryPage.tag(module.rules.count)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                footer
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            progress.openModule(country: country, category: module.category)
            markRead(at: 0)
        }
        .onChange(of: index) { _, new in
            Haptics.soft()
            markRead(at: new)
        }
        .fullScreenCover(isPresented: $showQuiz) { QuizView(country: country) }
    }

    private func markRead(at i: Int) {
        guard module.rules.indices.contains(i) else { return }
        let before = progress.data.miles
        progress.markRuleRead(country: country, rule: module.rules[i], module: module)
        milesThisSession += max(0, progress.data.miles - before)
    }

    // MARK: Chrome

    private var chrome: some View {
        VStack(spacing: CU.S.sm) {
            HStack(spacing: CU.S.sm) {
                Button {
                    Haptics.tap()
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(.white.opacity(0.18)))
                }
                .accessibilityLabel("Close lesson")

                VStack(alignment: .leading, spacing: 1) {
                    Text(module.category.title)
                        .font(.cuSubhead).foregroundStyle(.white)
                    Text(country.name)
                        .font(.cuMicro).foregroundStyle(.white.opacity(0.7))
                }
                Spacer(minLength: 0)
                if milesThisSession > 0 {
                    Chip(text: "+\(milesThisSession) mi", symbol: "arrow.up.forward",
                         tint: .white, background: .white.opacity(0.20))
                    .transition(.scale.combined(with: .opacity))
                }
            }
            StepBar(total: pageCount, current: index, tint: .white)
        }
        .cuGutter()
        .padding(.top, CU.S.xs)
        .padding(.bottom, CU.S.md)
        .animation(CU.A.snappy, value: milesThisSession)
    }

    private var footer: some View {
        HStack(spacing: CU.S.sm) {
            if index > 0 {
                Button {
                    Haptics.tap()
                    withAnimation(CU.A.smooth) { index -= 1 }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 50, height: 52)
                        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(.white.opacity(0.16)))
                }
                .accessibilityLabel("Previous rule")
            }

            Button {
                Haptics.tap()
                if isSummary {
                    dismiss()
                } else {
                    withAnimation(CU.A.smooth) { index += 1 }
                }
            } label: {
                HStack(spacing: 8) {
                    Text(isSummary ? "Done" : (index == module.rules.count - 1 ? "Finish module" : "Got it"))
                        .font(.cuSubhead)
                    Image(systemName: isSummary ? "checkmark" : "arrow.right")
                        .font(.system(size: 15, weight: .bold))
                }
                .foregroundStyle(palette.deep)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(.white))
            }
            .cuPressable()
        }
        .cuGutter()
        .padding(.bottom, CU.S.md)
    }

    // MARK: Summary

    private var summaryPage: some View {
        ScrollView {
            VStack(spacing: CU.S.lg) {
                ZStack {
                    Circle().fill(.white.opacity(0.16)).frame(width: 96, height: 96)
                    Image(systemName: module.category.symbol)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(.white)
                }
                .padding(.top, CU.S.lg)

                VStack(spacing: 6) {
                    Text("\(module.category.title) done")
                        .font(.cuTitle).foregroundStyle(.white)
                    Text("You've read all \(module.rules.count) rules for \(country.name).")
                        .font(.cuCallout).foregroundStyle(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                }

                if milesThisSession > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.forward").font(.system(size: 13, weight: .bold))
                        Text("+\(milesThisSession) miles earned").font(.cuLabel)
                    }
                    .foregroundStyle(palette.deep)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(Capsule().fill(.white))
                }

                // The one thing to actually remember from this module.
                if let key = module.rules.first(where: { $0.severity == .essential }) ?? module.rules.first {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("IF YOU REMEMBER ONE THING")
                            .font(.cuMicro).foregroundStyle(.white.opacity(0.65))
                        Text(key.title).font(.cuHeading).foregroundStyle(.white)
                        Text(key.doThis.isEmpty ? key.body : key.doThis)
                            .font(.cuCallout).foregroundStyle(.white.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(CU.S.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).fill(.white.opacity(0.13)))
                    .overlay(RoundedRectangle(cornerRadius: CU.R.lg, style: .continuous).strokeBorder(.white.opacity(0.2), lineWidth: 1))
                }

                // The same gate as the country screen. This button opens the country quiz, not a
                // module one, so leaving it live here would have made the lock decorative.
                if cp.quizUnlocked {
                    Button {
                        Haptics.tap()
                        showQuiz = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checklist").font(.system(size: 15, weight: .bold))
                            Text("Test yourself on \(country.name)").font(.cuSubhead)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(.white.opacity(0.18)))
                        .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).strokeBorder(.white.opacity(0.28), lineWidth: 1))
                    }
                    .cuPressable()
                } else {
                    quizLockedNote
                }

                Spacer(minLength: 20)
            }
            .cuGutter()
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// Sits where the quiz button would be, so finishing a module still ends on the next step
    /// rather than on a gap where a button used to be.
    private var quizLockedNote: some View {
        HStack(spacing: CU.S.sm) {
            Image(systemName: "lock.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white.opacity(0.75))
            Text(cp.quizLockReason)
                .font(.cuCallout)
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(CU.S.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).fill(.white.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: CU.R.md, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Quiz locked. \(cp.quizLockReason)")
    }
}

// MARK: - Rule card

struct RuleCard: View {
    let rule: Rule
    let module: Module
    let country: Country
    let position: Int
    let total: Int

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.md) {
                HStack {
                    SeverityChip(severity: rule.severity)
                    Spacer(minLength: 0)
                    Text("\(position) of \(total)")
                        .font(.cuMicro).foregroundStyle(CU.C.textFaint)
                }

                Text(rule.title)
                    .font(.system(size: 27, weight: .heavy, design: .rounded))
                    .foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)

                Text(rule.body)
                    .font(.system(size: 17))
                    .foregroundStyle(CU.C.textSoft)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                if !rule.doThis.isEmpty || !rule.dontDo.isEmpty {
                    VStack(spacing: CU.S.xs) {
                        if !rule.doThis.isEmpty {
                            actionRow("checkmark.circle.fill", "DO", rule.doThis, CU.C.jade, CU.C.jadeTint)
                        }
                        if !rule.dontDo.isEmpty {
                            actionRow("xmark.circle.fill", "DON'T", rule.dontDo, CU.C.danger, CU.C.dangerTint)
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(CU.S.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(RoundedRectangle(cornerRadius: CU.R.xl, style: .continuous).fill(CU.C.surface1))
        .overlay(RoundedRectangle(cornerRadius: CU.R.xl, style: .continuous).strokeBorder(CU.C.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(0.22), radius: 26, y: 12)
        .accessibilityElement(children: .contain)
    }

    private func actionRow(_ symbol: String, _ label: String, _ text: String, _ tint: Color, _ bg: Color) -> some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.cuMicro).foregroundStyle(tint)
                Text(text).font(.cuCallout).foregroundStyle(CU.C.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CU.S.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CU.R.sm, style: .continuous).fill(bg))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(text)")
    }
}

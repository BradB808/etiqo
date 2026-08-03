import SwiftUI

struct SettingsView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(NotificationScheduler.self) private var notifications
    @Environment(\.openURL) private var openURL

    @State private var pickingHome = false
    @State private var pickingFocus = false
    @State private var draftCountry: String?
    @State private var confirmReset = false
    @State private var deleted = false
    /// The course the user has asked to start over, held until they confirm.
    @State private var resetting: CourseSummary?

    private var startedCourses: [CourseSummary] {
        let started = Set(progress.startedCourseCodes)
        return LanguageCatalog.summaries(content).filter { started.contains($0.code) }
    }

    private var notificationSnapshot: NotificationSnapshot {
        NotificationSnapshot.make(progress: progress, content: content)
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        List {
            Section {
                Toggle(isOn: Binding(
                    get: { progress.data.hapticsEnabled },
                    set: { progress.setHaptics($0) }
                )) {
                    settingLabel("iphone.radiowaves.left.and.right", "Haptics", "Taps and nudges as you learn")
                }
                Toggle(isOn: Binding(
                    get: { progress.data.soundEnabled },
                    set: { progress.setSound($0) }
                )) {
                    settingLabel("speaker.wave.2.fill", "Sound", "Audio cues in quizzes")
                }
                Toggle(isOn: Binding(
                    get: { Speaker.shared.isEnabled },
                    set: { Speaker.shared.isEnabled = $0 }
                )) {
                    settingLabel("waveform", "Pronunciation", "Speakers on words and phrases you can tap to hear")
                }
                Toggle(isOn: Binding(
                    get: { progress.data.reduceCelebration },
                    set: { progress.setReduceCelebration($0) }
                )) {
                    settingLabel("sparkles", "Calmer celebrations", "Skip the confetti when you earn a stamp")
                }
            } header: {
                Text("Feel")
            } footer: {
                Text("Pronunciation uses the voices built into iOS, on your device and offline. Some of Etiqo's 119 languages have no voice on iOS, and those simply show no speaker.")
            }

            Section {
                if notifications.isDenied {
                    // Dead switches are worse than no switches: they read as a bug in Etiqo when
                    // the setting that matters is one screen away in iOS.
                    deniedNotice
                } else {
                    // The ask now happens once, during setup. Somebody who said not now there has
                    // never seen the iOS dialog, and the master switch below is already on, so
                    // flicking it is not the way back. This is.
                    if notifications.isUndecided { undecidedNotice }
                    Toggle(isOn: Binding(
                        get: { notifications.state.enabled },
                        set: { notifications.setEnabled($0, snapshot: notificationSnapshot) }
                    )) {
                        settingLabel("bell.fill", "Send reminders",
                                     "One a day at the very most, and only when there is a reason to send one.")
                    }
                    if notifications.state.enabled {
                        ForEach(NotificationKind.allCases) { kind in
                            Toggle(isOn: Binding(
                                get: { notifications.isOn(kind) },
                                set: { notifications.setKind(kind, on: $0, snapshot: notificationSnapshot) }
                            )) {
                                settingLabel(kind.symbol, kind.settingsTitle, kind.settingsDetail)
                            }
                        }
                    }
                }
            } header: {
                Text("Reminders")
            } footer: {
                Text(reminderFooter)
            }

            Section("Learning") {
                Button {
                    draftCountry = progress.data.homeCountryId
                    pickingHome = true
                } label: {
                    countryRow("house.fill", "Home country", progress.data.homeCountryId,
                               "Used to compare cultural profiles")
                }
                Button {
                    draftCountry = progress.data.focusCountryId
                    pickingFocus = true
                } label: {
                    countryRow("airplane.departure", "Focus destination", progress.data.focusCountryId,
                               "Shown on Today and in your Brief")
                }
                Toggle(isOn: Binding(
                    get: { progress.language.hideTimers },
                    set: { progress.setHideTimers($0) }
                )) {
                    settingLabel("stopwatch", "Hide the stopwatch",
                                 "Match up still cannot be failed. This just removes the readout.")
                }
            }

            if !startedCourses.isEmpty {
                Section {
                    ForEach(startedCourses, id: \.code) { summary in
                        Button(role: .destructive) {
                            resetting = summary
                        } label: {
                            settingLabel("arrow.counterclockwise", summary.name,
                                         "Back to stop one. Your miles and badges stay.")
                            .foregroundStyle(CU.C.danger)
                        }
                    }
                } header: {
                    Text("Start a course over")
                } footer: {
                    Text("Only that course's path and word memory are cleared. Everything else on this iPhone is untouched.")
                }
            }

            Section("Legal") {
                ForEach(LegalDoc.allCases) { doc in
                    NavigationLink(value: Route.legal(doc)) {
                        settingLabel(doc.symbol, doc.title, doc.subtitle)
                    }
                }
            }

            Section {
                settingLabel("iphone.and.arrow.forward", "Everything stays on this iPhone",
                             "Etiqo has no account and no server. Your progress is a single file in the app's own storage. It is never uploaded, never shared, and never sold.")
                settingLabel("wifi.slash", "Works offline",
                             "All \(content.countries.count) destinations are bundled inside the app. Nothing is fetched, so it works on the plane and in the queue at passport control.")
                settingLabel("person.2.fill", "About the content",
                             "Cultural norms vary within every destination, by region, generation, city and family. Etiqo describes common expectations to help you arrive respectful and prepared. It never describes what any individual will do, and it is not legal or safety advice.")
            } header: {
                Text("Privacy")
            } footer: {
                Text("Because nothing leaves your device, there is no account to close and no data for us to hand over or erase on our side. Deleting the app removes everything.")
            }

            Section("About") {
                LabeledContent {
                    Text(appVersion).font(.cuCallout).foregroundStyle(CU.C.textFaint)
                } label: {
                    settingLabel("info.circle.fill", "Version", nil)
                }
            }

            #if DEBUG
            // Debug builds only. A reminder cannot be waited for, so the thing worth looking at
            // is the queue it would produce.
            Section("Debug") {
                Button {
                    Task { await notifications.dumpPending("live queue") }
                } label: {
                    settingLabel("list.bullet.rectangle", "Print the scheduled reminders",
                                 "Writes the pending queue to the console.")
                }
                Button {
                    Task { await notifications.runSelfTest() }
                } label: {
                    settingLabel("ladybug.fill", "Run the reminder self test",
                                 "Schedules a set of fabricated states and prints what each one produced.")
                }
            }
            #endif

            Section {
                Button(role: .destructive) {
                    confirmReset = true
                } label: {
                    settingLabel("trash.fill", "Delete all my data",
                                 "Removes your miles, level, streak, stamps, badges, saved phrases, language courses and destination choices from this iPhone.")
                    .foregroundStyle(CU.C.danger)
                }
            } header: {
                Text("Your data")
            } footer: {
                Text("This happens entirely on your device and takes effect immediately. It cannot be undone.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(CU.C.surface0)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        // Permission can be changed in iOS while Etiqo is backgrounded, so the section is only
        // honest if it re-reads the status every time it is opened.
        .task { await notifications.refreshAuthorization() }
        .sheet(isPresented: $pickingHome) {
            countryPicker(title: "Home country") { progress.setHome($0) }
        }
        .sheet(isPresented: $pickingFocus) {
            countryPicker(title: "Focus destination") { progress.setFocus($0) }
        }
        .confirmationDialog("Delete all your data?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) {
                Haptics.warning()
                progress.resetEverything()
                // Reminders are derived from progress. Leaving them queued would have the app
                // telling somebody about a streak that no longer exists.
                notifications.forgetEverything()
                deleted = true
            }
            Button("Keep my data", role: .cancel) {}
        } message: {
            Text("Your miles, level, streak, stamps, badges, saved phrases, language courses and destination choices will be erased from this iPhone. This can't be undone.")
        }
        .confirmationDialog("Start \(resetting?.name ?? "this course") over?",
                            isPresented: Binding(get: { resetting != nil },
                                                 set: { if !$0 { resetting = nil } }),
                            titleVisibility: .visible) {
            Button("Start over", role: .destructive) {
                guard let code = resetting?.code else { return }
                Haptics.warning()
                progress.resetCourse(code)
                resetting = nil
            }
            Button("Keep my progress", role: .cancel) { resetting = nil }
        } message: {
            Text("The path goes back to stop one and the words this course remembers are forgotten. Your miles, level and badges are not touched.")
        }
        .alert("Data deleted", isPresented: $deleted) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Everything Etiqo had stored on this iPhone is gone. You're starting fresh.")
        }
    }

    // MARK: Reminders

    private var deniedNotice: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            settingLabel("bell.slash.fill", "Notifications are off for Etiqo",
                         "iOS is blocking them, so nothing can be scheduled. Turn them back on for Etiqo and these settings come back.")
            SecondaryButton(title: "Open iOS Settings", symbol: "arrow.up.forward.app") {
                if let url = NotificationScheduler.systemSettingsURL { openURL(url) }
            }
        }
        .padding(.vertical, CU.S.xxs)
    }

    private var undecidedNotice: some View {
        VStack(alignment: .leading, spacing: CU.S.sm) {
            settingLabel("bell.badge", "iOS hasn't been asked yet",
                         "Your choices below are ready to go, but nothing can be delivered until iOS allows it.")
            SecondaryButton(title: "Allow reminders", symbol: "bell.fill") {
                Task { await notifications.requestFromSettings(snapshot: notificationSnapshot) }
            }
        }
        .padding(.vertical, CU.S.xxs)
    }

    private var reminderFooter: String {
        let rules = "At most one a day, never between 10pm and 8am, and never on a day you have already opened Etiqo. The time comes from when you usually learn, not a fixed evening slot. Ignore three of one kind in a row and that kind goes quiet for ten days."
        if notifications.isDenied {
            return "Your choices are remembered for when notifications are allowed again. \(rules)"
        }
        if notifications.isUndecided {
            return "Nothing is scheduled until iOS has been asked to allow it. \(rules)"
        }
        return "\(rules) Every one is worked out and scheduled on this iPhone. Nothing is sent to a server, because there isn't one."
    }

    // MARK: Pieces

    private func settingLabel(_ symbol: String, _ title: String, _ subtitle: String?) -> some View {
        HStack(alignment: .top, spacing: CU.S.sm) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(CU.C.brand)
                .frame(width: 28, height: 28)
                .background(Circle().fill(CU.C.brandTint))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.cuBodyMedium).foregroundStyle(CU.C.text)
                if let subtitle {
                    Text(subtitle).font(.cuCaption).foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func countryRow(_ symbol: String, _ title: String, _ id: String?, _ hint: String) -> some View {
        HStack(spacing: CU.S.sm) {
            settingLabel(symbol, title, hint)
            Spacer(minLength: 0)
            if let id, let c = content.country(id) {
                FlagView(id: c.id, width: 32, corner: 5)
            } else {
                Text("Not set").font(.cuCaption).foregroundStyle(CU.C.textFaint)
            }
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(CU.C.textFaint)
        }
    }

    private func countryPicker(title: String, commit: @escaping (String?) -> Void) -> some View {
        NavigationStack {
            CountryPickerList(selection: $draftCountry)
                .background(CU.C.surface0)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { pickingHome = false; pickingFocus = false }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Save") {
                            commit(draftCountry)
                            Haptics.success()
                            pickingHome = false; pickingFocus = false
                        }
                        .font(.cuLabel)
                    }
                }
        }
        .presentationDetents([.large])
    }
}

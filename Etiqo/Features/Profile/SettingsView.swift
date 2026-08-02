import SwiftUI

struct SettingsView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    @State private var pickingHome = false
    @State private var pickingFocus = false
    @State private var draftCountry: String?
    @State private var confirmReset = false
    @State private var deleted = false

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        List {
            Section("Feel") {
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
                    get: { progress.data.reduceCelebration },
                    set: { progress.setReduceCelebration($0) }
                )) {
                    settingLabel("sparkles", "Calmer celebrations", "Skip the confetti when you earn a stamp")
                }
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
                             "Cultural norms vary within every country, by region, generation, city and family. Etiqo describes common expectations to help you arrive respectful and prepared. It never describes what any individual will do, and it is not legal or safety advice.")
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

            Section {
                Button(role: .destructive) {
                    confirmReset = true
                } label: {
                    settingLabel("trash.fill", "Delete all my data",
                                 "Removes your miles, level, streak, stamps, badges, saved phrases and country choices from this iPhone.")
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
                deleted = true
            }
            Button("Keep my data", role: .cancel) {}
        } message: {
            Text("Your miles, level, streak, stamps, badges, saved phrases and country choices will be erased from this iPhone. This can't be undone.")
        }
        .alert("Data deleted", isPresented: $deleted) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Everything Etiqo had stored on this iPhone is gone. You're starting fresh.")
        }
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

import SwiftUI

@main
struct EtiqoApp: App {
    @State private var content = ContentStore()
    @State private var progress = ProgressStore()
    // Built here so its `UNUserNotificationCenter` delegate is installed while the app is still
    // launching, which is the only way a tap that opened the app cold is heard at all.
    @State private var notifications = NotificationScheduler()
    @State private var router = NotificationRouter()
    // Built at launch, not on first paywall: its init starts the `Transaction.updates` listener,
    // and a listener that only exists while a sheet is on screen would miss an Ask to Buy approval
    // or a cross device purchase entirely.
    @State private var entitlement = EntitlementStore()

    init() {
        let store = EntitlementStore()
        _entitlement = State(initialValue: store)
        // Installed here rather than in an `onAppear`, because the first body SwiftUI evaluates is
        // already allowed to ask `canPlay`, and a hook still holding its permissive default at that
        // moment renders one frame of a free app.
        //
        // The closure reads the store live rather than mirroring a Bool: called from inside a view
        // body it registers `EntitlementStore` as an Observation dependency of that body, so the
        // course path redraws in the same pass a purchase lands in. A stored mirror is invisible to
        // Observation and would leave the most important frame in the app stale.
        //
        // `ProgressStore` is not `@MainActor`, so this hook has no isolation guarantee of its own.
        // Off the main thread it answers permissively instead of trapping: every real caller is a
        // view body, and a hypothetical background reader must not be able to crash the app over a
        // question whose wrong answer costs one tap.
        Paywall.entitlement = {
            guard Thread.isMainThread else { return true }
            return MainActor.assumeIsolated { store.isUnlocked }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(content)
                .environment(progress)
                .environment(notifications)
                .environment(router)
                .environment(entitlement)
                .tint(CU.C.brand)
        }
    }
}

struct RootView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(NotificationScheduler.self) private var notifications
    @Environment(NotificationRouter.self) private var router
    @Environment(EntitlementStore.self) private var entitlement
    @Environment(\.scenePhase) private var scenePhase

    private var notificationSnapshot: NotificationSnapshot {
        NotificationSnapshot.make(progress: progress, content: content)
    }

    var body: some View {
        ZStack {
            CU.C.surface0.ignoresSafeArea()

            switch content.state {
            case .loading:
                SplashView().transition(.opacity)

            case .failed(let message):
                EmptyStateView(
                    symbol: "exclamationmark.icloud",
                    title: "Couldn't load the library",
                    message: message,
                    actionTitle: "Try again",
                    action: { content.load() }
                )
                .cuGutter()

            case .ready:
                if !progress.data.hasSeenIntro {
                    LaunchIntroView { progress.markIntroSeen() }
                        .transition(.opacity)
                } else if progress.data.hasOnboarded {
                    MainTabView().transition(.opacity)
                } else {
                    OnboardingView().transition(.opacity)
                }
            }
        }
        .animation(CU.A.smooth, value: content.state)
        .animation(CU.A.smooth, value: progress.data.hasOnboarded)
        .animation(.easeInOut(duration: 0.45), value: progress.data.hasSeenIntro)
        .overlay(alignment: .top) { CelebrationLayer() }
        .onAppear { Haptics.enabled = progress.data.hapticsEnabled }
        .onChange(of: content.state) { _, new in
            guard new == .ready else { return }
            // Rank requires region breadth, so the store needs the country → region map.
            ProgressStore.regionIndex = Dictionary(uniqueKeysWithValues: content.countries.map { ($0.id, $0.continent) })
        }
        .task {
            notifications.start { destination in router.pending = destination }
            // `scenePhase` starts at active and never reports that first transition, so the
            // foreground tear-down has to happen here as well as in `onChange`.
            await notifications.appDidBecomeActive(snapshot: notificationSnapshot)
            #if DEBUG
            if ProcessInfo.processInfo.environment["ETIQO_NOTIF_SELFTEST"] == "1" {
                await notifications.runSelfTest()
            }
            #endif
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await notifications.appDidBecomeActive(snapshot: notificationSnapshot) }
                // A refund or a family revocation processed while the app sat backgrounded for days
                // arrives with no `Transaction.updates` event this process ever heard.
                Task { await entitlement.refreshEntitlements() }
            case .background:
                Task { await notifications.appDidEnterBackground(snapshot: notificationSnapshot) }
            default:
                break
            }
        }
    }
}

// MARK: - Splash

struct SplashView: View {
    @State private var pulse = false

    var body: some View {
        VStack(spacing: CU.S.lg) {
            Spacer()
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [CU.C.brand.opacity(0.4), .clear], center: .center, startRadius: 4, endRadius: 120))
                    .frame(width: 240, height: 240)
                    .scaleEffect(pulse ? 1.06 : 0.94)
                Image(systemName: "globe.europe.africa.fill")
                    .font(.system(size: 74, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: [CU.C.brand, CU.C.brandMid], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .rotationEffect(.degrees(pulse ? 5 : -5))
            }
            VStack(spacing: 6) {
                Text("Etiqo").font(.cuHero).foregroundStyle(CU.C.text)
                Text("Travel like you belong there").font(.cuCallout).foregroundStyle(CU.C.textSoft)
            }
            Spacer()
            ProgressView().tint(CU.C.textFaint)
            Spacer().frame(height: 60)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

// MARK: - Tabs

enum EtiqoTab: Hashable {
    case today, explore, brief, learn, search
}

struct MainTabView: View {
    @Environment(NotificationRouter.self) private var router
    @State private var selection: EtiqoTab = .today

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack { TodayView() }
                .tabItem { Label("Today", systemImage: "sun.max.fill") }
                .tag(EtiqoTab.today)

            NavigationStack { ExploreView() }
                .tabItem { Label("Explore", systemImage: "globe.europe.africa.fill") }
                .tag(EtiqoTab.explore)

            // Brief is top-level on purpose: it's the "I'm standing in the restaurant
            // right now" surface and must be one tap away from anywhere.
            NavigationStack { BriefView() }
                .tabItem { Label("Brief", systemImage: "list.clipboard.fill") }
                .tag(EtiqoTab.brief)

            // The passport moved into Profile: it is a keepsake you visit, not a surface you
            // need one tap away. This slot goes to the thing you come back to daily.
            NavigationStack { LearnHomeView() }
                .tabItem { Label("Learn", systemImage: "gamecontroller.fill") }
                .tag(EtiqoTab.learn)

            NavigationStack { RuleSearchView() }
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
                .tag(EtiqoTab.search)
        }
        .cuMinimizingTabBar()
        .onChange(of: selection) { _, _ in Haptics.select() }
        .onAppear { follow(router.pending) }
        .onChange(of: router.pending) { _, destination in follow(destination) }
    }

    /// Where a tapped notification lands. The challenge is a cover presented from Today, so this
    /// only gets the tab right and leaves `TodayView` to clear the route when it opens the sheet.
    private func follow(_ destination: NotificationDestination?) {
        guard let destination else { return }
        switch destination {
        case .today:
            selection = .today
            router.pending = nil
        case .learn:
            selection = .learn
            router.pending = nil
        case .challenge:
            selection = .today
        }
    }
}

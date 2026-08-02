import SwiftUI

enum Route: Hashable {
    case country(String)
    case module(countryId: String, category: ModuleCategory)
    case quiz(countryId: String)
    case allRules(countryId: String)
    case language(countryId: String)
    case legal(LegalDoc)
    case badges
    case ruleSearch
    case settings
    case stamps
    case profile
    case passport
}

/// Registered once per NavigationStack so any screen can push by value.
struct EtiqoDestinations: ViewModifier {
    @Environment(ContentStore.self) private var content

    func body(content view: Content) -> some View {
        view.navigationDestination(for: Route.self) { route in
            switch route {
            case .country(let id):
                if let c = content.country(id) { CountryDetailView(country: c) } else { missing }

            case .module(let id, let cat):
                if let c = content.country(id), let m = c.module(cat) {
                    LessonPlayerView(country: c, module: m)
                } else { missing }

            case .quiz(let id):
                if let c = content.country(id) { QuizView(country: c) } else { missing }

            case .allRules(let id):
                if let c = content.country(id) { AllRulesView(country: c) } else { missing }

            case .language(let id):
                if let c = content.country(id) { LanguageView(country: c) } else { missing }

            case .legal(let doc): LegalDocumentView(doc: doc)

            case .badges:     BadgesView()
            case .ruleSearch: RuleSearchView()
            case .settings:   SettingsView()
            case .stamps:     StampsGridView()
            case .profile:    ProfileView()
            case .passport:   PassportView()
            }
        }
    }

    private var missing: some View {
        EmptyStateView(symbol: "questionmark.folder", title: "Not found",
                       message: "That destination isn't in the library yet.")
    }
}

extension View {
    func etiqoDestinations() -> some View { modifier(EtiqoDestinations()) }
}

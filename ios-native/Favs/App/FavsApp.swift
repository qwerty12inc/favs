import FirebaseCore
import GoogleSignIn
import SwiftUI

@main
struct FavsApp: App {
    @State private var catalog = CatalogStore()
    @State private var favorites = FavoritesStore()
    @State private var location = LocationProvider()
    @State private var preferences = PreferencesStore()
    @State private var trips = TripsStore()
    @State private var visits = VisitsStore()
    @State private var photoVisits = PhotoVisitsStore()
    @State private var community = CommunityStore()
    @State private var auth: AuthStore

    init() {
        FirebaseApp.configure()
        if let clientID = FirebaseApp.app()?.options.clientID {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        }
        _auth = State(initialValue: AuthStore())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(catalog)
                .environment(visits)
                .environment(photoVisits)
                .environment(community)
                .environment(favorites)
                .environment(location)
                .environment(auth)
                .environment(preferences)
                .environment(trips)
                .task { await catalog.refresh() }
                // Pick up new photos once a day if the user already allowed photo access.
                .task(id: catalog.allPlaces.count) { await photoVisits.refreshIfAllowed(places: catalog.allPlaces) }
                .task(id: auth.uid) { favorites.bind(uid: auth.uid) }
                .task(id: auth.uid) { await community.bind(uid: auth.uid) }
        }
    }
}

struct RootView: View {
    @Environment(CatalogStore.self) private var catalog
    @AppStorage("root.tab") private var tab = "guides"
    @AppStorage("welcome.seen") private var welcomeSeen = false
    @State private var sharedList: SharedList?

    var body: some View {
        Group {
            if welcomeSeen {
                // A list opened from a link before the welcome was finished shows up right after it.
                tabs.sheet(item: $sharedList) { list in
                    SharedListView(list: list) { tab = "saved" }
                }
            } else {
                WelcomeView { withAnimation { welcomeSeen = true } }
            }
        }
        .tint(.favsAccent)
        .onAppear { if tab == "about" { tab = "profile" } }
        .onOpenURL { url in
            // A shared list (Universal Link or favs://), otherwise Google Sign-In coming back.
            if let list = SharedList(url: url) { sharedList = list } else { GIDSignIn.sharedInstance.handle(url) }
        }
    }

    /// Design 01–07: Guides (home), Map, Saved, Profile, and Ask as the
    /// search tab. On iOS 26 the bar is Liquid Glass, floats, and shrinks while scrolling.
    @ViewBuilder private var tabs: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $tab) {
                Tab("Guides", systemImage: "book", value: "guides") { GuidesView() }
                Tab("Map", systemImage: "map", value: "explore") { ExploreView() }
                Tab("My places", systemImage: "bookmark", value: "saved") { SavedView() }
                Tab("Profile", systemImage: "person.crop.circle", value: "profile") { ProfileView() }
                Tab("Ask", systemImage: "sparkles", value: "ask", role: .search) { AskView() }
            }
            .minimizingTabBar()
        } else {
            TabView(selection: $tab) {
                GuidesView()
                    .tabItem { Label("Guides", systemImage: "book") }
                    .tag("guides")
                ExploreView()
                    .tabItem { Label("Map", systemImage: "map") }
                    .tag("explore")
                SavedView()
                    .tabItem { Label("My places", systemImage: "bookmark") }
                    .tag("saved")
                ProfileView()
                    .tabItem { Label("Profile", systemImage: "person.crop.circle") }
                    .tag("profile")
                AskView()
                    .tabItem { Label("Ask", systemImage: "sparkles") }
                    .tag("ask")
            }
        }
    }
}

private extension View {
    @ViewBuilder func minimizingTabBar() -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}

/// Screens with the bar hidden (place, guide) keep the swipe from the left edge to go back.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
